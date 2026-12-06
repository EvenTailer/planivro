param(
    [Parameter(Mandatory = $true)][string]$PhpPath,
    [Parameter(Mandatory = $true)][string]$ConsolePath
)

$ErrorActionPreference = 'Stop'
while ($true) {
    $output = & $PhpPath -d SMTP=127.0.0.1 -d smtp_port=1025 -d sendmail_from=no-reply@planivro.test $ConsolePath mail:work 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Output 'Local mail worker could not complete a batch; it will retry.'
    } else {
        $counts = ($output | Out-String) | ConvertFrom-Json
        if ($counts.sent -gt 0 -or $counts.failed -gt 0) { Write-Output $output }
    }
    Start-Sleep -Seconds 3
}
