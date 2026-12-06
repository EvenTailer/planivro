param(
    [string]$ToolsRoot = 'D:/program/progrmming/tools',
    [string]$RuntimeRoot = 'D:/program/progrmming/cache/planivro-development'
)

$ErrorActionPreference = 'Stop'
$repository = Split-Path -Parent $PSScriptRoot
$php = Join-Path $ToolsRoot 'php-8.4.28/php.exe'
$maria = Join-Path $ToolsRoot 'mariadb-11.4.14-winx64/bin'
$mailpit = Join-Path $ToolsRoot 'mailpit-v1.34.1/mailpit.exe'
foreach ($file in @($php, "$maria/mariadbd.exe", "$maria/mariadb-install-db.exe", $mailpit)) {
    if (!(Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing local tool: $file" }
}
New-Item -ItemType Directory -Force -Path $RuntimeRoot | Out-Null
$RuntimeRoot = (Resolve-Path -LiteralPath $RuntimeRoot).Path
function New-LocalPassword {
    $bytes = New-Object byte[] 16
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    return 'Local-' + ([BitConverter]::ToString($bytes)).Replace('-', '')
}
$privatePath = Join-Path $RuntimeRoot 'database-private.json'
if (!(Test-Path -LiteralPath $privatePath)) {
    @{password=(New-LocalPassword)} | ConvertTo-Json | Set-Content -LiteralPath $privatePath
}
$private = Get-Content -LiteralPath $privatePath -Raw | ConvertFrom-Json
$accountsPath = Join-Path $RuntimeRoot 'local-accounts.json'
if (!(Test-Path -LiteralPath $accountsPath)) {
    @{ownerEmail='owner@planivro.test';ownerPassword=(New-LocalPassword);users=@(
        @{email='tester@planivro.test';password=(New-LocalPassword)},
        @{email='second@planivro.test';password=(New-LocalPassword)}
    )} | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $accountsPath
}
$configPath = Join-Path $RuntimeRoot 'server-config.json'
if (!(Test-Path -LiteralPath $configPath)) {
    $key = New-Object byte[] 32
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($key)
    @{
        PLANIVRO_APP_KEY=[Convert]::ToBase64String($key)
        PLANIVRO_DB_DSN='mysql:host=127.0.0.1;port=33317;dbname=planivro_development;charset=utf8mb4'
        PLANIVRO_DB_USER='root';PLANIVRO_DB_PASSWORD=$private.password
        PLANIVRO_ENV='local';PLANIVRO_APP_URL='http://127.0.0.1:8025'
        PLANIVRO_API_BASE_PATH='/v1';PLANIVRO_MAIL_FROM='no-reply@planivro.test'
        PLANIVRO_MAIL_DELIVERY_VERIFIED='1';PLANIVRO_REGISTRATION_ENABLED='1'
    } | ConvertTo-Json | Set-Content -LiteralPath $configPath
}
$localConfig = Join-Path $repository 'server/config/local.php'
$marker = '// Planivro local development configuration'
if (Test-Path -LiteralPath $localConfig) {
    if (!(Get-Content -LiteralPath $localConfig -Raw).Contains($marker)) {
        throw 'Existing private server configuration preserved. Use a separate checkout or configure it explicitly.'
    }
}
$encodedPath = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($configPath))
[IO.File]::WriteAllText($localConfig, "<?php`n$marker`nreturn json_decode(file_get_contents(base64_decode('$encodedPath')), true, 32, JSON_THROW_ON_ERROR);`n", [Text.UTF8Encoding]::new($false))
$data = Join-Path $RuntimeRoot 'mysql'
if (!(Test-Path -LiteralPath "$data/mysql")) {
    & "$maria/mariadb-install-db.exe" "--datadir=$data" "--password=$($private.password)" --port=33317 --silent
    if ($LASTEXITCODE -ne 0) { throw 'Development database initialization failed' }
}
$statePath = Join-Path $RuntimeRoot 'processes.json'
$state = @{}
if (Test-Path -LiteralPath $statePath) {
    $saved = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
    foreach ($entry in $saved.PSObject.Properties) { $state[$entry.Name] = $entry.Value }
}
function Start-LocalProcess($Name, $Executable, $Arguments, $Directory, $Port = 0) {
    $saved = $state[$Name]
    if ($saved) {
        $running = Get-Process -Id $saved.pid -ErrorAction SilentlyContinue
        if ($running -and [IO.Path]::GetFullPath($running.Path) -eq [IO.Path]::GetFullPath($Executable)) { return }
    }
    if ($Port -gt 0 -and (Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue)) {
        throw "Port $Port is already occupied; existing process preserved."
    }
    $child = Start-Process -FilePath $Executable -ArgumentList $Arguments -WorkingDirectory $Directory -WindowStyle Hidden -PassThru -RedirectStandardOutput "$RuntimeRoot/$Name-out.log" -RedirectStandardError "$RuntimeRoot/$Name-error.log"
    $state[$Name] = @{pid=$child.Id;executable=$Executable;marker=$Name}
    $state | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $statePath
}
Start-LocalProcess 'database' "$maria/mariadbd.exe" @("--defaults-file=$data/my.ini",'--bind-address=127.0.0.1','--port=33317','--skip-log-bin',"--log-error=$RuntimeRoot/database.log") $RuntimeRoot 33317
Start-LocalProcess 'mailpit' $mailpit @('--listen','127.0.0.1:8025','--smtp','127.0.0.1:1025','--allowed-hosts','127.0.0.1,localhost','--disable-version-check','--database',"$RuntimeRoot/mailpit.sqlite") $RuntimeRoot 8025
$env:PLANIVRO_LOCAL_ACCOUNTS_FILE = $accountsPath
for ($attempt = 0; $attempt -lt 40; $attempt++) {
    if (Get-NetTCPConnection -LocalPort 33317 -State Listen -ErrorAction SilentlyContinue) { break }
    Start-Sleep -Milliseconds 200
}
& $php (Join-Path $repository 'server/bin/local-setup.php')
if ($LASTEXITCODE -ne 0) { throw 'Local API setup failed' }
Start-LocalProcess 'api' $php @('-S','127.0.0.1:18765','-t','.','index.php') (Join-Path $repository 'server/public') 18765
$shellPath = 'C:/Windows/System32/WindowsPowerShell/v1.0/powershell.exe'
$worker = Join-Path $PSScriptRoot 'local-mail-worker.ps1'
$console = Join-Path $repository 'server/bin/console.php'
Start-LocalProcess 'mail-worker' $shellPath @('-NoProfile','-ExecutionPolicy','Bypass','-File',('"'+$worker+'"'),'-PhpPath',('"'+$php+'"'),'-ConsolePath',('"'+$console+'"')) $repository
Write-Output 'Local API: http://127.0.0.1:18765/v1'
Write-Output 'Captured mail: http://127.0.0.1:8025 (no outbound delivery)'
Write-Output "Local-only test credentials: $accountsPath"
