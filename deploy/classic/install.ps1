param([string]$SourcePath)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$root = 'C:\BookstoreSetup'
$sitePath = 'C:\inetpub\BookstoreClassic'
$site = 'BookstoreClassic'
$poolIdentity = "IIS APPPOOL\$site"
$sqlServer = 'lpc:.\SQLEXPRESS'
$sourceCommit = '5c7c0ae30ac892f8a698eeab222d422f1eabcaca'
New-Item -ItemType Directory -Path $root -Force | Out-Null
$mutex = New-Object Threading.Mutex($false, 'Global\BookstoreClassicInstall')
$lockHeld = $false
try { $lockHeld = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $lockHeld = $true }
if (!$lockHeld) {
    $mutex.Dispose()
    throw 'Another bookstore installation is running on this instance. Retry after it finishes.'
}
Start-Transcript -Path "$root\install.log" -Append

function Get-Installer($uri, $path) {
    if (!(Test-Path $path)) {
        Invoke-WebRequest -UseBasicParsing -Uri $uri -OutFile "$path.tmp"
        Move-Item "$path.tmp" $path -Force
    }
    $signature = Get-AuthenticodeSignature -FilePath $path
    if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'Microsoft Corporation') {
        throw "Invalid Microsoft signature for $path ($($signature.Status))."
    }
}

function Start-Installer($path, $arguments) {
    $process = Start-Process -FilePath $path -ArgumentList $arguments -Wait -PassThru
    if ($process.ExitCode -eq 3010) { Write-Warning "Installer requested a reboot: $path"; return }
    if ($process.ExitCode -ne 0) { throw "$path exited with $($process.ExitCode)" }
}

function Use-Database($name, [scriptblock]$operation) {
    $connection = New-Object System.Data.SqlClient.SqlConnection "Server=$sqlServer;Database=$name;Integrated Security=True;Connect Timeout=15;"
    try {
        $connection.Open()
        & $operation $connection
    } finally { $connection.Dispose() }
}

function Invoke-Database($connection, $sql) {
    $command = $connection.CreateCommand()
    try {
        $command.CommandText = $sql
        $command.CommandTimeout = 120
        $command.ExecuteNonQuery() | Out-Null
    } finally { $command.Dispose() }
}

try {
    Write-Output 'Installing IIS and ASP.NET 4.x features'
    $features = Install-WindowsFeature Web-Server,Web-Asp-Net45,Web-Http-Logging,Web-Scripting-Tools
    if (!$features.Success) { throw 'Windows feature installation failed' }
    Import-Module WebAdministration
    if (Test-Path 'IIS:\Sites\Default Web Site') { Stop-Website 'Default Web Site' -ErrorAction SilentlyContinue; Set-ItemProperty 'IIS:\Sites\Default Web Site' serverAutoStart $false }
    if (!(Test-Path "IIS:\AppPools\$site")) { New-WebAppPool -Name $site | Out-Null }
    Set-ItemProperty "IIS:\AppPools\$site" managedRuntimeVersion 'v4.0'
    Set-ItemProperty "IIS:\AppPools\$site" processModel.identityType 'ApplicationPoolIdentity'

    if (!(Get-Service 'MSSQL$SQLEXPRESS' -ErrorAction SilentlyContinue)) {
        Write-Output 'Installing SQL Server 2022 Express with local Windows authentication'
        $express = "$root\SQLEXPR_x64_ENU.exe"
        Get-Installer 'https://download.microsoft.com/download/3/8/d/38de7036-2433-4207-8eae-06e247e17b25/SQLEXPR_x64_ENU.exe' $express
        New-Item -ItemType Directory -Path "$root\express" -Force | Out-Null
        Start-Installer $express "/Q /X:$root\express"
        $setup = Get-ChildItem "$root\express" -Recurse -Filter setup.exe | Select-Object -First 1
        if (!$setup) { throw 'SQL Server setup.exe was not extracted' }
        Start-Installer $setup.FullName '/Q /ACTION=Install /FEATURES=SQLEngine /INSTANCENAME=SQLEXPRESS /IACCEPTSQLSERVERLICENSETERMS /SQLSYSADMINACCOUNTS="NT AUTHORITY\SYSTEM" /TCPENABLED=0 /NPENABLED=0 /BROWSERSVCSTARTUPTYPE=Disabled /UpdateEnabled=False'
    }
    Start-Service 'MSSQL$SQLEXPRESS'

    $requiredSqlVersion = [version]'16.0.1230.4'
    $installedSqlVersion = Use-Database 'master' {
        param($connection)
        $command = $connection.CreateCommand()
        try {
            $command.CommandText = "SELECT CONVERT(nvarchar(32), SERVERPROPERTY('ProductVersion'))"
            [version]$command.ExecuteScalar()
        } finally { $command.Dispose() }
    }
    if ($installedSqlVersion -lt $requiredSqlVersion) {
        Write-Output 'Applying SQL Server 2022 security update KB5136059'
        $securityUpdate = "$root\SQLServer2022-KB5136059-x64.exe"
        Get-Installer 'https://catalog.s.download.windowsupdate.com/c/msdownload/update/software/secu/2026/12/sqlserver2022-kb5136059-x64_4dcb23867e781f741cd0207f85b3542586d255c5.exe' $securityUpdate
        Start-Installer $securityUpdate '/quiet /action=patch /instancename=SQLEXPRESS /IAcceptSQLServerLicenseTerms'
        Start-Service 'MSSQL$SQLEXPRESS'
    }
    Use-Database 'master' {
        param($connection)
        $command = $connection.CreateCommand()
        try {
            $command.CommandText = "SELECT CONVERT(nvarchar(32), SERVERPROPERTY('ProductVersion'))"
            $version = [version]$command.ExecuteScalar()
            if ($version -lt $requiredSqlVersion) { throw "SQL Server security update has not taken effect ($version)." }
            Write-Output "SQL Server version: $version"
        } finally { $command.Dispose() }
    }

    if ($SourcePath) {
        $source = (Resolve-Path -LiteralPath $SourcePath).Path
    } else {
        $repository = $env:SSM_sourceRepository
        if (!$repository) { $repository = 'aws-samples/bobs-used-bookstore-classic' }
        if ($env:SSM_sourceCommit) { $sourceCommit = $env:SSM_sourceCommit }
        if ($repository -notmatch '^[a-zA-Z0-9-]+/[a-zA-Z0-9._-]+$' -or $sourceCommit -notmatch '^[0-9a-fA-F]{40}$') {
            throw 'Specify a public GitHub owner/repository and a full 40-digit commit SHA.'
        }
        $owner, $repo = $repository -split '/', 2
        $sourceParent = Join-Path $root "sources\$owner"
        $source = Join-Path $sourceParent "$repo-$sourceCommit"
        if (!(Test-Path "$source\BobsBookstoreClassic.sln")) {
            Write-Output "Downloading bookstore GitHub revision $sourceCommit"
            New-Item -ItemType Directory -Path $sourceParent -Force | Out-Null
            Invoke-WebRequest -UseBasicParsing -Uri "https://codeload.github.com/$repository/zip/$sourceCommit" -OutFile "$root\source.zip"
            Expand-Archive "$root\source.zip" -DestinationPath $sourceParent -Force
        }
    }
    if (!(Test-Path "$source\BobsBookstoreClassic.sln")) { throw 'The bookstore solution was not found in the source directory.' }
    $seed = "$source\db-scripts\bobs-used-bookstore-classic-db.sql"
    Use-Database 'master' {
        param($connection)
        $existing = $connection.CreateCommand()
        try {
            $existing.CommandText = "SELECT DB_ID(N'BookStoreClassic')"
            if ($existing.ExecuteScalar() -eq [DBNull]::Value) {
                Write-Output 'Loading the Classic schema and sample rows'
                $sql = [IO.File]::ReadAllText($seed)
                try {
                    foreach ($batch in ($sql -split '(?im)^GO[ \t]*\r?$')) {
                        if ($batch.Trim()) { Invoke-Database $connection $batch }
                    }
                } catch {
                    $connection.ChangeDatabase('master')
                    Invoke-Database $connection "IF DB_ID(N'BookStoreClassic') IS NOT NULL DROP DATABASE BookStoreClassic"
                    throw
                }
            }
        } finally { $existing.Dispose() }
        Invoke-Database $connection "IF SUSER_ID(N'$poolIdentity') IS NULL CREATE LOGIN [$poolIdentity] FROM WINDOWS"
    }
    Use-Database 'BookStoreClassic' {
        param($connection)
        Invoke-Database $connection "IF USER_ID(N'$poolIdentity') IS NULL BEGIN CREATE USER [$poolIdentity] FOR LOGIN [$poolIdentity]; ALTER ROLE db_datareader ADD MEMBER [$poolIdentity]; ALTER ROLE db_datawriter ADD MEMBER [$poolIdentity]; END"
    }

    $buildTools = "$root\BuildTools"
    $msbuild = "$buildTools\MSBuild\Current\Bin\amd64\MSBuild.exe"
    $webTargets = "$buildTools\MSBuild\Microsoft\VisualStudio\v17.0\WebApplications\Microsoft.WebApplication.targets"
    if (!(Test-Path $msbuild) -or !(Test-Path $webTargets)) {
        Write-Output 'Installing Visual Studio 2022 Build Tools'
        # Build Tools OPC packages use this intermediate under the Microsoft root already in Windows.
        $thumbprint = 'D30F05F637E605239C0070D1EA9860D434AC2A94'
        if (!(Test-Path "Cert:\LocalMachine\CA\$thumbprint")) {
            if ($env:SSM_installMicrosoftIntermediate -ne 'true') {
                throw 'The Microsoft Windows Code Signing PCA 2024 intermediate is missing. Review InstallMicrosoftIntermediate in the deployment README.'
            }
            $certificate = "$root\Microsoft-Windows-Code-Signing-PCA-2024.crt"
            $certificateHash = 'FE229EFC927F6D77B738896752A21803A59736BAA17BF5BE9A50C72E219CBCD2'
            Invoke-WebRequest -UseBasicParsing -Uri 'https://www.microsoft.com/pkiops/certs/Microsoft%20Windows%20Code%20Signing%20PCA%202024.crt' -OutFile $certificate
            if ((Get-FileHash $certificate -Algorithm SHA256).Hash -ne $certificateHash) { throw 'Microsoft signing certificate SHA-256 mismatch' }
            Import-Certificate -FilePath $certificate -CertStoreLocation 'Cert:\LocalMachine\CA' | Out-Null
        }
        $bootstrapper = "$root\vs_BuildTools.exe"
        Get-Installer 'https://aka.ms/vs/17/release/vs_BuildTools.exe' $bootstrapper
        Start-Installer $bootstrapper "--quiet --wait --norestart --nocache --installPath $buildTools --add Microsoft.VisualStudio.Workload.WebBuildTools --add Microsoft.Net.Component.4.8.TargetingPack --includeRecommended"
    }
    if (!(Test-Path $webTargets)) { throw 'Visual Studio web build tools are missing' }

    $sdkVersion = '8.0.428'
    $dotnet = "$root\dotnet"
    if (!(Test-Path "$dotnet\sdk\$sdkVersion\Sdks\Microsoft.NET.Sdk\Sdk\Sdk.props")) {
        Write-Output "Installing .NET SDK $sdkVersion for the bookstore build"
        $sdkArchive = "$root\dotnet-sdk-$sdkVersion.zip"
        $sdkHash = 'CCE1DC5CFB2C5B73DDD9D3658F6009DEB85BE3A58DBEC44A6DFE3910BB32B044AD2FC6BB28C77ADED70C73270A204D207FE790DCB82FFCA6C7B42C1335B51C21'
        if (!(Test-Path $sdkArchive)) {
            Invoke-WebRequest -UseBasicParsing -Uri "https://builds.dotnet.microsoft.com/dotnet/Sdk/$sdkVersion/dotnet-sdk-$sdkVersion-win-x64.zip" -OutFile "$sdkArchive.tmp"
            Move-Item "$sdkArchive.tmp" $sdkArchive -Force
        }
        if ((Get-FileHash $sdkArchive -Algorithm SHA512).Hash -ne $sdkHash) { throw '.NET SDK SHA-512 mismatch' }
        Expand-Archive $sdkArchive -DestinationPath "$dotnet-staging" -Force
        if (!(Test-Path "$dotnet-staging\sdk\$sdkVersion\Sdks\Microsoft.NET.Sdk\Sdk\Sdk.props")) { throw '.NET SDK extraction failed' }
        if (Test-Path $dotnet) { Remove-Item $dotnet -Recurse -Force }
        Move-Item "$dotnet-staging" $dotnet
    }
    $env:DOTNET_ROOT = $dotnet
    $env:DOTNET_MSBUILD_SDK_RESOLVER_CLI_DIR = $dotnet
    $env:PATH = "$dotnet;$env:PATH"

    $contextPath = "$source\app\Bookstore.Data\ApplicationDbContext.cs"
    $contextText = [IO.File]::ReadAllText($contextPath)
    $patchedContext = $contextText.Replace('Database.SetInitializer(new BookstoreDbInitializer());','Database.SetInitializer<ApplicationDbContext>(null);')
    if (!$patchedContext.Contains('Database.SetInitializer<ApplicationDbContext>(null);')) { throw 'Could not disable the EF database initializer' }
    [IO.File]::WriteAllText($contextPath, $patchedContext)

    Write-Output 'Restoring and publishing Bookstore.Web'
    $project = "$source\app\Bookstore.Web\Bookstore.Web.csproj"
    $publishPath = "$root\Publish"
    if (Test-Path $publishPath) { Remove-Item -LiteralPath $publishPath -Recurse -Force }
    $previousRevocationMode = $env:NUGET_CERT_REVOCATION_MODE
    try {
        # The private host has HTTPS egress. NuGet still verifies package signatures
        # and uses cached revocation information for signing certificates.
        $env:NUGET_CERT_REVOCATION_MODE = 'offline'
        & $msbuild $project /restore /p:RestorePackagesConfig=true "/p:RestoreRepositoryPath=$source\packages" "/p:SolutionDir=$source\" /p:Configuration=Release /p:DeployOnBuild=true /p:PublishProfile=FolderProfile "/p:PublishUrl=$publishPath" /nologo /v:minimal "/flp:logfile=$root\msbuild.log;verbosity=normal"
        if ($LASTEXITCODE -ne 0) { throw "MSBuild failed with exit code $LASTEXITCODE" }
    } finally { $env:NUGET_CERT_REVOCATION_MODE = $previousRevocationMode }
    # The legacy web publish omits the ValueTuple facade needed by Autofac.
    $valueTuple = "$source\packages\System.ValueTuple.4.6.1\lib\net47\System.ValueTuple.dll"
    Copy-Item $valueTuple "$publishPath\bin" -Force
    $configPath = "$publishPath\Web.config"
    [xml]$config = Get-Content $configPath -Raw
    $assemblyNamespace = New-Object Xml.XmlNamespaceManager($config.NameTable)
    $assemblyNamespace.AddNamespace('asm', 'urn:schemas-microsoft-com:asm.v1')
    $tupleRedirect = $config.SelectSingleNode("//asm:dependentAssembly[asm:assemblyIdentity/@name='System.ValueTuple']/asm:bindingRedirect", $assemblyNamespace)
    $tupleVersion = [Reflection.AssemblyName]::GetAssemblyName($valueTuple).Version.ToString()
    $tupleRedirect.SetAttribute('oldVersion', "0.0.0.0-$tupleVersion")
    $tupleRedirect.SetAttribute('newVersion', $tupleVersion)
    ($config.configuration.connectionStrings.add | Where-Object name -eq 'BookstoreDatabaseConnection').connectionString = "Server=$sqlServer;Initial Catalog=BookStoreClassic;MultipleActiveResultSets=true;Integrated Security=SSPI;"
    ($config.configuration.appSettings.add | Where-Object key -eq 'Environment').value = 'Production'
    $config.configuration.'system.web'.compilation.SetAttribute('debug','false')
    $errors = $config.SelectSingleNode('/configuration/system.web/customErrors')
    if (!$errors) { $errors = $config.configuration.'system.web'.AppendChild($config.CreateElement('customErrors')) }
    $errors.SetAttribute('mode','On')
    $config.Save($configPath)

    $procedures = "$source\db-scripts\bookstore-procedures.sql"
    if (Test-Path $procedures) {
        Write-Output 'Applying bookstore stored procedures'
        Use-Database 'BookStoreClassic' {
            param($connection)
            foreach ($batch in ([IO.File]::ReadAllText($procedures) -split '(?im)^GO[ \t]*\r?$')) {
                if ($batch.Trim()) { Invoke-Database $connection $batch }
            }
            Invoke-Database $connection "IF IS_ROLEMEMBER(N'bookstore_procedure_user', N'$poolIdentity') = 0 ALTER ROLE bookstore_procedure_user ADD MEMBER [$poolIdentity]"
        }
    }

    if (Test-Path "IIS:\Sites\$site") { Stop-Website $site -ErrorAction SilentlyContinue }
    New-Item -ItemType Directory -Path $sitePath -Force | Out-Null
    & robocopy.exe $publishPath $sitePath /E /R:2 /W:2 /NFL /NDL /NP
    if ($LASTEXITCODE -ge 8) { throw "Copying the published site failed ($LASTEXITCODE)" }
    $uploads = Join-Path $sitePath 'Content\images\coverimages'
    New-Item -ItemType Directory -Path $uploads -Force | Out-Null
    & icacls.exe $sitePath /grant "${poolIdentity}:(OI)(CI)(RX)"
    if ($LASTEXITCODE -ne 0) { throw 'Unable to grant IIS site read access' }
    & icacls.exe $uploads /grant "${poolIdentity}:(OI)(CI)(M)"
    if ($LASTEXITCODE -ne 0) { throw 'Unable to grant cover upload access' }
    if (!(Test-Path "IIS:\Sites\$site")) {
        New-Website -Name $site -PhysicalPath $sitePath -ApplicationPool $site -IPAddress '127.0.0.1' -Port 8080 | Out-Null
    }
    if (!(Get-WebBinding -Name $site -Protocol http | Where-Object bindingInformation -eq '[::1]:8080:')) {
        New-WebBinding -Name $site -Protocol http -IPAddress '[::1]' -Port 8080
    }
    Start-Website $site
    # INCLUDE_SMOKE_CHECKS
    exit 0
} catch {
    Write-Error $_ -ErrorAction Continue
    exit 1
} finally {
    try { Stop-Transcript } finally {
        $mutex.ReleaseMutex()
        $mutex.Dispose()
    }
}
