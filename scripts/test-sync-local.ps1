param(
    [Parameter(Mandatory = $true)][string]$PhpBinary,
    [string]$FlutterBinary = 'flutter',
    [string]$Dsn = 'mysql:host=127.0.0.1;port=33316;dbname=planivro_test;charset=utf8mb4',
    [string]$DbUser = 'root',
    [int]$Port = 18766
)

$ErrorActionPreference = 'Stop'
if ($Dsn -notmatch '(?:^|;)dbname=planivro_test(?:[_a-zA-Z0-9]*)(?:;|$)') {
    throw 'Only a dedicated planivro_test schema is allowed.'
}
if (-not $env:PLANIVRO_TEST_DB_PASSWORD) { throw 'Set PLANIVRO_TEST_DB_PASSWORD privately before running.' }
$taskRoot = Split-Path $PSScriptRoot
$names = @(
    'PLANIVRO_DB_DSN', 'PLANIVRO_DB_USER', 'PLANIVRO_DB_PASSWORD', 'PLANIVRO_APP_KEY',
    'PLANIVRO_ENV', 'PLANIVRO_APP_URL', 'PLANIVRO_OWNER_MFA_REQUIRED',
    'PLANIVRO_OWNER_EMAIL', 'PLANIVRO_OWNER_PASSWORD', 'PLANIVRO_SYNC_TEST_API',
    'PLANIVRO_SYNC_TEST_EMAIL', 'PLANIVRO_SYNC_OTHER_EMAIL', 'PLANIVRO_SYNC_TEST_PASSWORD'
)
$previous = @{}
foreach ($name in $names) { $previous[$name] = [Environment]::GetEnvironmentVariable($name, 'Process') }
$serverProcess = $null
try {
    $env:PLANIVRO_DB_DSN = $Dsn
    $env:PLANIVRO_DB_USER = $DbUser
    $env:PLANIVRO_DB_PASSWORD = $env:PLANIVRO_TEST_DB_PASSWORD
    $env:PLANIVRO_APP_KEY = [Convert]::ToBase64String([Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
    $env:PLANIVRO_ENV = 'local'
    $env:PLANIVRO_APP_URL = "http://127.0.0.1:$Port"
    $env:PLANIVRO_OWNER_MFA_REQUIRED = '0'
    $env:PLANIVRO_SYNC_TEST_PASSWORD = [Convert]::ToBase64String([Security.Cryptography.RandomNumberGenerator]::GetBytes(24))
    $suffix = [Guid]::NewGuid().ToString('N')
    $env:PLANIVRO_SYNC_TEST_EMAIL = "sync-$suffix@example.com"
    $env:PLANIVRO_SYNC_OTHER_EMAIL = "other-$suffix@example.com"
    $env:PLANIVRO_SYNC_TEST_API = "http://127.0.0.1:$Port/v1"
    $console = Join-Path $taskRoot 'server/bin/console.php'
    & $PhpBinary $console migrate
    if ($LASTEXITCODE -ne 0) { throw 'Test schema migration failed.' }
    foreach ($email in @($env:PLANIVRO_SYNC_TEST_EMAIL, $env:PLANIVRO_SYNC_OTHER_EMAIL)) {
        $env:PLANIVRO_OWNER_EMAIL = $email
        $env:PLANIVRO_OWNER_PASSWORD = $env:PLANIVRO_SYNC_TEST_PASSWORD
        & $PhpBinary $console owner:create
        if ($LASTEXITCODE -ne 0) { throw 'Isolated test identity provisioning failed.' }
    }
    $logDir = Join-Path $taskRoot 'artifacts/sync-verification'
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    $public = Join-Path $taskRoot 'server/public'
    $router = Join-Path $public 'index.php'
    $serverProcess = Start-Process -FilePath $PhpBinary -ArgumentList @(
        '-S', "127.0.0.1:$Port", '-t', "`"$public`"", "`"$router`""
    ) -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $logDir 'php-out.log') -RedirectStandardError (Join-Path $logDir 'php-error.log')
    $ready = $false
    for ($attempt = 0; $attempt -lt 20; $attempt++) {
        if ($serverProcess.HasExited) { throw 'Test server exited before readiness.' }
        try {
            $health = Invoke-RestMethod "$env:PLANIVRO_SYNC_TEST_API/health" -TimeoutSec 1
            if ($health.status -eq 'ok') { $ready = $true; break }
        } catch { Start-Sleep -Milliseconds 200 }
    }
    if (-not $ready) { throw 'Isolated test API did not start.' }
    Push-Location (Join-Path $taskRoot 'app')
    try {
        & $FlutterBinary test --no-pub test/sync_http_integration_test.dart
        if ($LASTEXITCODE -ne 0) { throw 'Two-device HTTP synchronization test failed.' }
    } finally { Pop-Location }
} finally {
    if ($serverProcess -and -not $serverProcess.HasExited) { Stop-Process -Id $serverProcess.Id }
    foreach ($name in $names) { [Environment]::SetEnvironmentVariable($name, $previous[$name], 'Process') }
}
