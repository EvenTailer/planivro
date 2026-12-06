param([string]$RuntimeRoot = 'D:/program/progrmming/cache/planivro-development')

$ErrorActionPreference = 'Stop'
$statePath = Join-Path $RuntimeRoot 'processes.json'
if (!(Test-Path -LiteralPath $statePath)) { Write-Output 'No local development processes recorded.'; exit 0 }
$state = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
$markers = @{
    'mail-worker'='local-mail-worker.ps1';'api'='127.0.0.1:18765'
    'mailpit'='mailpit.sqlite';'database'='--port=33317'
}
foreach ($name in @('mail-worker','api','mailpit','database')) {
    $entry = $state.$name
    if (!$entry) { continue }
    $running = Get-Process -Id $entry.pid -ErrorAction SilentlyContinue
    if (!$running) { continue }
    $details = Get-CimInstance Win32_Process -Filter "ProcessId = $($entry.pid)"
    if ([IO.Path]::GetFullPath($running.Path) -ne [IO.Path]::GetFullPath($entry.executable) -or
        !$details.CommandLine.Contains($markers[$name])) {
        throw "Recorded $name process no longer matches; it was preserved."
    }
    if ($name -eq 'database') {
        $php = $state.api.executable
        & $php (Join-Path (Split-Path -Parent $PSScriptRoot) 'server/bin/local-stop.php')
        if ($LASTEXITCODE -ne 0) { throw 'Local database could not shut down cleanly.' }
    } else {
        Stop-Process -Id $entry.pid
    }
    Write-Output "Stopped local $name."
}
