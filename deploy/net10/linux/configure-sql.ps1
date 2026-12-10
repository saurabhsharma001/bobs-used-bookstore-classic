$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
Import-Module AWSPowerShell
$region = $env:AWS_REGION
$secret = Get-SECSecretValue -SecretId $env:BOOKSTORE_SECRET -Region $region
$password = $secret.SecretString
if ($password -cnotmatch '^[a-zA-Z0-9]{48}$') { throw 'Invalid SQL password format.' }
$sha = [Security.Cryptography.SHA256]::Create()
$stackHash = ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($env:BOOKSTORE_STACK)))).Replace('-', '').ToLowerInvariant().Substring(0,12)
$sha.Dispose()
$login = "bookstore_linux_$stackHash"
$sqlAddress = $env:BOOKSTORE_SQL_IP
$linuxAddress = $env:BOOKSTORE_LINUX_IP
$null = [ipaddress]::Parse($sqlAddress)
$null = [ipaddress]::Parse($linuxAddress)
$service = 'MSSQL$SQLEXPRESS'
$instance = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\Instance Names\SQL').SQLEXPRESS
$engine = "HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\$instance\MSSQLServer"
$network = Join-Path $engine 'SuperSocketNetLib'
$tcp = Join-Path $network 'Tcp'
$tcpSettings = Get-ItemProperty $tcp
if ($tcpSettings.ListenOnAllIPs -eq 1 -and $tcpSettings.Enabled -eq 1) {
    throw 'SQL Server is already configured to listen on all IPs. Configure specific IP bindings before deploying.'
}
$addressEntries = Get-ChildItem $tcp | Where-Object { $_.PSChildName -match '^IP[0-9]+$' } | Get-ItemProperty
$listener = $addressEntries | Where-Object { $_.IpAddress -eq $sqlAddress } | Select-Object -First 1
if (!$listener) { throw 'SQL Server Configuration Manager lacks an entry for the Windows host private address.' }

$oldCert = (Get-ItemProperty $network).Certificate
if ($oldCert) {
    $certificate = Get-Item "Cert:\LocalMachine\My\$oldCert"
} else {
    $certificate = New-SelfSignedCertificate -DnsName "$env:COMPUTERNAME" -CertStoreLocation 'Cert:\LocalMachine\My' `
        -Provider 'Microsoft RSA SChannel Cryptographic Provider' -KeySpec KeyExchange `
        -Type SSLServerAuthentication -KeyLength 2048 -NotAfter (Get-Date).AddYears(1)
    $account = (Get-CimInstance Win32_Service | Where-Object Name -eq $service).StartName
    if ($account -ne 'LocalSystem') {
        $keyFile = Join-Path "$env:ProgramData\Microsoft\Crypto\RSA\MachineKeys" $certificate.PrivateKey.CspKeyContainerInfo.UniqueKeyContainerName
        & icacls.exe $keyFile /grant "${account}:R" | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'Could not grant SQL Server access to its TLS key.' }
    }
}

$previousLoginMode = (Get-ItemProperty $engine).LoginMode
$ruleName = "BookstoreLinuxSql-$stackHash"
$existingRule = Get-NetFirewallRule -Name $ruleName -ErrorAction SilentlyContinue
if ($existingRule) {
    $oldRemote = Get-NetFirewallAddressFilter -AssociatedNetFirewallRule $existingRule | Select-Object -ExpandProperty RemoteAddress
    Set-NetFirewallRule -Name $ruleName -RemoteAddress $linuxAddress
} else {
    New-NetFirewallRule -Name $ruleName -DisplayName 'Bookstore Linux SQL Server' -Direction Inbound -Action Allow `
        -Protocol TCP -LocalPort 1433 -LocalAddress $sqlAddress -RemoteAddress $linuxAddress -Service $service | Out-Null
}

$restart = !$oldCert -or $previousLoginMode -ne 2 -or $tcpSettings.Enabled -ne 1 -or
    $tcpSettings.ListenOnAllIPs -ne 0 -or $listener.Enabled -ne 1 -or $listener.TcpPort -ne '1433' -or $listener.TcpDynamicPorts
try {
    if ($restart) {
        Set-ItemProperty $network Certificate $certificate.Thumbprint.ToLowerInvariant()
        Set-ItemProperty $engine LoginMode 2
        Set-ItemProperty $tcp Enabled 1
        Set-ItemProperty $tcp ListenOnAllIPs 0
        Set-ItemProperty $listener.PSPath Enabled 1
        Set-ItemProperty $listener.PSPath TcpDynamicPorts ''
        Set-ItemProperty $listener.PSPath TcpPort '1433'
        Restart-Service $service -Force
    }

    $connection = New-Object System.Data.SqlClient.SqlConnection "Server=lpc:.\SQLEXPRESS;Database=BookStoreClassic;Integrated Security=True;Connect Timeout=15;"
    try {
        $connection.Open()
        $command = $connection.CreateCommand()
        $command.CommandText = @"
IF DATABASE_PRINCIPAL_ID(N'bookstore_procedure_user') IS NULL
    THROW 50000, 'Install the Classic bookstore procedure migration first.', 1;
IF SUSER_ID(N'$login') IS NULL
    CREATE LOGIN [$login] WITH PASSWORD=N'$password', CHECK_POLICY=ON;
ELSE
    ALTER LOGIN [$login] WITH PASSWORD=N'$password';
IF USER_ID(N'$login') IS NULL
    CREATE USER [$login] FOR LOGIN [$login];
IF IS_ROLEMEMBER(N'db_datareader', N'$login') = 0 ALTER ROLE db_datareader ADD MEMBER [$login];
IF IS_ROLEMEMBER(N'db_datawriter', N'$login') = 0 ALTER ROLE db_datawriter ADD MEMBER [$login];
IF IS_ROLEMEMBER(N'bookstore_procedure_user', N'$login') = 0 ALTER ROLE bookstore_procedure_user ADD MEMBER [$login];
"@
        $null = $command.ExecuteNonQuery()
    } finally { $connection.Dispose() }

    $probe = New-Object System.Data.SqlClient.SqlConnection "Server=tcp:$sqlAddress,1433;Database=BookStoreClassic;User ID=$login;Password=$password;Encrypt=True;TrustServerCertificate=True;Connect Timeout=15;"
    try { $probe.Open() } finally { $probe.Dispose() }

    $file = [IO.Path]::GetTempFileName()
    try {
        [IO.File]::WriteAllBytes($file, $certificate.Export([Security.Cryptography.X509Certificates.X509ContentType]::Cert))
        Write-S3Object -BucketName $env:BOOKSTORE_BUCKET -Key "net10-linux/$env:BOOKSTORE_STACK/sql-server.cer" -File $file -Region $region
    } finally { Remove-Item -LiteralPath $file -Force }
} catch {
    if ($existingRule) { Set-NetFirewallRule -Name $ruleName -RemoteAddress $oldRemote }
    else { Remove-NetFirewallRule -Name $ruleName }
    if ($restart) {
        Set-ItemProperty $network Certificate ([string]$oldCert)
        Set-ItemProperty $engine LoginMode $previousLoginMode
        Set-ItemProperty $tcp Enabled $tcpSettings.Enabled
        Set-ItemProperty $tcp ListenOnAllIPs $tcpSettings.ListenOnAllIPs
        foreach ($property in 'Enabled','TcpDynamicPorts','TcpPort') {
            Set-ItemProperty $listener.PSPath $property $listener.$property
        }
        Restart-Service $service -Force
    }
    throw
}
