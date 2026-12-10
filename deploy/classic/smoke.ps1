$bindings = @(Get-WebBinding -Name $site -Protocol http)
if ($bindings.Count -ne 2 -or '127.0.0.1:8080:' -notin $bindings.bindingInformation -or
    '[::1]:8080:' -notin $bindings.bindingInformation) {
    throw 'The bookstore must bind only to IPv4 and IPv6 loopback'
}
$sqlService = Get-CimInstance Win32_Service -Filter 'Name="MSSQL$SQLEXPRESS"'
if (!$sqlService.ProcessId -or (Get-NetTCPConnection -State Listen -OwningProcess $sqlService.ProcessId -ErrorAction SilentlyContinue)) {
    throw 'SQL Server must be running without any TCP listeners'
}
$catalog = Invoke-WebRequest -UseBasicParsing 'http://127.0.0.1:8080/Search' -TimeoutSec 120
if ($catalog.StatusCode -ne 200 -or $catalog.Content -notmatch 'Apocalypse') { throw 'Catalog smoke check failed' }
$null = Invoke-WebRequest -UseBasicParsing 'http://127.0.0.1:8080/Authentication/Login' -SessionVariable demo -TimeoutSec 60
$admin = Invoke-WebRequest -UseBasicParsing 'http://127.0.0.1:8080/Admin/Dashboard' -WebSession $demo -TimeoutSec 60
if ($admin.StatusCode -ne 200 -or $admin.BaseResponse.ResponseUri.AbsolutePath -notlike '/Admin*') { throw 'Demo admin smoke check failed' }
Use-Database 'BookStoreClassic' {
    param($connection)
    $check = $connection.CreateCommand()
    try {
        $check.CommandText = "SELECT COUNT(*) FROM dbo.Customer WHERE Sub = 'FB6135C7-1464-4A72-B74E-4B63D343DD09'"
        if ($check.ExecuteScalar() -ne 1) { throw 'Demo login did not persist its customer record' }
    } finally { $check.Dispose() }
}
Write-Output 'Catalog, demo administration, and SQL Server write smoke checks passed.'
