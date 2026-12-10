$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$artifactHash = $env:SSM_artifactSha256
if ($artifactHash -notmatch '^[0-9a-f]{64}$') {
    throw 'Missing or invalid artifact checksum. Verify SSM Agent support for ENV_VAR interpolation.'
}

$root = 'C:\BookstoreNet10Setup'
$site = 'BookstoreNet10'
$identity = "IIS APPPOOL\$site"
$sqlServer = 'lpc:.\SQLEXPRESS'
$hostingVersion = '10.0.16'
New-Item -ItemType Directory -Path $root -Force | Out-Null
# Use the Classic installer's mutex to avoid overlapping IIS changes.
$mutex = New-Object Threading.Mutex($false, 'Global\BookstoreClassicInstall')
try { $lockHeld = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $lockHeld = $true }
if (!$lockHeld) { $mutex.Dispose(); throw 'A bookstore installation is already running.' }
$transcribing = $false

function Get-VerifiedDownload($uri, $path, $hash) {
    if (!(Test-Path -LiteralPath $path)) {
        Invoke-WebRequest -UseBasicParsing -Uri $uri -OutFile "$path.tmp"
        Move-Item -LiteralPath "$path.tmp" -Destination $path -Force
    }
    if ((Get-FileHash -LiteralPath $path -Algorithm SHA512).Hash -ne $hash) {
        Remove-Item -LiteralPath $path -Force
        throw "SHA-512 mismatch for $uri"
    }
}

function Assert-Bookstore($port) {
    $page = Invoke-WebRequest -UseBasicParsing -Uri "http://127.0.0.1:$port/Search" -TimeoutSec 90
    if ($page.StatusCode -ne 200 -or $page.Content -notmatch '1001 Jokes') {
        throw "Catalog smoke check failed on port $port. Verify the app's configuration and SQL Server access."
    }
}

try {
    Start-Transcript -Path "$root\install.log" -Append
    $transcribing = $true
    Import-Module WebAdministration
    Assert-Bookstore 8080
    $oldSite = $null
    if (Test-Path "IIS:\Sites\$site") { $oldSite = Get-Website -Name $site }
    if ($oldSite) {
        $bindings = @(Get-WebBinding -Name $site)
        if ($oldSite.applicationPool -ne $site -or $bindings.Count -ne 2 -or
            @($bindings | Where-Object protocol -ne 'http').Count -ne 0 -or
            '127.0.0.1:8081:' -notin $bindings.bindingInformation -or
            '[::1]:8081:' -notin $bindings.bindingInformation) {
            throw 'Existing BookstoreNet10 site does not match the expected private IIS configuration.'
        }
    }

    $download = "$root\downloads\$artifactHash"
    if ((Get-FileHash -LiteralPath $download -Algorithm SHA256).Hash -ne $artifactHash) {
        throw 'SHA-256 mismatch for the .NET 10 deployment artifact.'
    }
    $archive = "$root\publish.zip"
    Copy-Item -LiteralPath $download -Destination $archive -Force
    $publish = "$root\sites\$artifactHash-$([Guid]::NewGuid().ToString('N'))"
    try { Expand-Archive -LiteralPath $archive -DestinationPath $publish } finally { Remove-Item -LiteralPath $archive -Force }

    $webConfig = Join-Path $publish 'web.config'
    [xml]$config = Get-Content -LiteralPath $webConfig -Raw
    $aspNetCore = $config.SelectSingleNode('/configuration/location/system.webServer/aspNetCore | /configuration/system.webServer/aspNetCore')
    if (!$aspNetCore) { throw 'The publish output is missing the IIS ASP.NET Core handler configuration.' }
    # AWS Transform may carry the Classic Web.config into the publish output.
    # Keep the new site's configuration scoped to the ASP.NET Core IIS handler.
    [xml]$iisConfig = '<configuration><location path="." inheritInChildApplications="false" /></configuration>'
    $serverConfig = $iisConfig.ImportNode($aspNetCore.ParentNode, $true)
    $null = $iisConfig.configuration.location.AppendChild($serverConfig)
    $config = $iisConfig
    $aspNetCore = $serverConfig.SelectSingleNode('aspNetCore')
    $variables = $aspNetCore.SelectSingleNode('environmentVariables')
    if (!$variables) { $variables = $aspNetCore.AppendChild($config.CreateElement('environmentVariables')) }
    $settings = @{
        ASPNETCORE_ENVIRONMENT = 'Production'
        DOTNET_ENVIRONMENT = 'Production'
        Database__InitializeOnStartup = 'false'
    }
    $settings["ConnectionStrings__BookstoreDatabaseConnection"] = "Server=$sqlServer;Database=BookStoreClassic;Integrated Security=True;MultipleActiveResultSets=True;Encrypt=True;TrustServerCertificate=True;"
    foreach ($name in $settings.Keys) {
        $variable = $variables.SelectSingleNode("environmentVariable[@name='$name']")
        if (!$variable) { $variable = $variables.AppendChild($config.CreateElement('environmentVariable')) }
        $variable.SetAttribute('name', $name)
        $variable.SetAttribute('value', $settings[$name])
    }
    $config.Save($webConfig)

    $runtime = "$env:ProgramFiles\dotnet\shared\Microsoft.AspNetCore.App\$hostingVersion"
    $hostingMarker = "$root\hosting-$hostingVersion.ready"
    if (!(Test-Path $hostingMarker) -or !(Test-Path $runtime)) {
        $hostingInstaller = "$root\dotnet-hosting-$hostingVersion-win.exe"
        Get-VerifiedDownload "https://builds.dotnet.microsoft.com/dotnet/aspnetcore/Runtime/$hostingVersion/dotnet-hosting-$hostingVersion-win.exe" $hostingInstaller '8b485eb2eee014129b8f622774329b7cccde1ebfce862a7f8a5fd48b3ba37c787e8a19c656915d914dd0522e828ad55d1c175a7756a545a6c4af832107baecee'
        $process = Start-Process -FilePath $hostingInstaller -ArgumentList '/quiet /norestart' -PassThru -Wait
        if ($process.ExitCode -notin 0,3010 -or !(Test-Path $runtime)) { throw "Hosting Bundle installation failed ($($process.ExitCode))." }
        # IIS must reload ANCM and inherit the updated machine PATH.
        Stop-Service WAS -Force
        Start-Service W3SVC
        New-Item -ItemType File -Path $hostingMarker -Force | Out-Null
    }

    if (!(Test-Path "IIS:\AppPools\$site")) { New-WebAppPool $site | Out-Null }
    Set-ItemProperty "IIS:\AppPools\$site" managedRuntimeVersion ''
    Set-ItemProperty "IIS:\AppPools\$site" processModel.identityType 'ApplicationPoolIdentity'
    Set-ItemProperty "IIS:\AppPools\$site" processModel.loadUserProfile $true
    $connection = New-Object System.Data.SqlClient.SqlConnection "Server=$sqlServer;Database=BookStoreClassic;Integrated Security=True;Connect Timeout=15;"
    try {
        $connection.Open()
        $command = $connection.CreateCommand()
        $command.CommandText = @"
IF (SELECT COUNT(*) FROM sys.procedures WHERE schema_id = SCHEMA_ID(N'dbo') AND name IN
    (N'SearchBooks', N'GetAdminDashboard', N'UpdateOfferStatus', N'AdjustInventoryBatch', N'PlaceOrderFromCart')) <> 5
    THROW 50000, 'Apply the five Classic bookstore procedures before deploying the .NET 10 app.', 1;
IF SUSER_ID(N'$identity') IS NULL CREATE LOGIN [$identity] FROM WINDOWS;
IF USER_ID(N'$identity') IS NULL CREATE USER [$identity] FOR LOGIN [$identity];
IF IS_ROLEMEMBER(N'db_datareader', N'$identity') = 0 ALTER ROLE db_datareader ADD MEMBER [$identity];
IF IS_ROLEMEMBER(N'db_datawriter', N'$identity') = 0 ALTER ROLE db_datawriter ADD MEMBER [$identity];
IF IS_ROLEMEMBER(N'bookstore_procedure_user', N'$identity') = 0 ALTER ROLE bookstore_procedure_user ADD MEMBER [$identity];
"@
        $null = $command.ExecuteNonQuery()
    } finally { $connection.Dispose() }

    & icacls.exe $publish /grant "${identity}:(OI)(CI)(RX)" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Unable to grant the IIS app pool read access.' }
    $switched = $false
    try {
        if ($oldSite) {
            $oldPath = $oldSite.physicalPath
            Stop-Website $site
            $switched = $true
            Set-ItemProperty "IIS:\Sites\$site" physicalPath $publish
        } else {
            New-Website -Name $site -PhysicalPath $publish -ApplicationPool $site -IPAddress '127.0.0.1' -Port 8081 | Out-Null
            $switched = $true
            New-WebBinding -Name $site -Protocol http -IPAddress '[::1]' -Port 8081
        }
        Start-Website $site
        Assert-Bookstore 8081
        Assert-Bookstore 8080
        Write-Output 'Classic on 8080 and .NET 10 on 8081 both served the seeded catalog.'
    } catch {
        if ($switched) {
            Stop-Website $site -ErrorAction SilentlyContinue
            if ($oldSite) {
                Set-ItemProperty "IIS:\Sites\$site" physicalPath $oldPath
                Start-Website $site
            } else { Remove-Website $site }
        }
        throw
    }
} finally {
    try { if ($transcribing) { Stop-Transcript } } finally { $mutex.ReleaseMutex(); $mutex.Dispose() }
}
