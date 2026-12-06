param(
    [string]$Root = (Split-Path -Parent $PSScriptRoot),
    [ValidateRange(1, 500)][int]$MaxLines = 500
)

$ErrorActionPreference = 'Stop'
$repositoryRoot = (Resolve-Path -LiteralPath $Root).Path.TrimEnd('\', '/')
$sourceLocations = @(
    'app/lib', 'app/test', 'server/src', 'server/tests', 'server/public',
    'server/migrations', 'server/bin', 'server/config', 'server/bootstrap.php', 'scripts',
    'app/windows/runner', 'app/android/app/src',
    'app/ios/Runner', 'app/macos/Runner', 'app/linux/runner'
)
$extensions = @('.dart', '.php', '.sql', '.ps1', '.cpp', '.cc', '.c', '.h', '.java', '.kt', '.swift', '.m', '.mm', '.js', '.ts')
$generatedNames = '(\.g\.dart|\.freezed\.dart|\.gr\.dart)$|^generated_plugin_registrant\.(cc|h|dart)$|^GeneratedPluginRegistrant\.(java|swift|h|m)$'
$sources = @($sourceLocations | ForEach-Object {
    $candidate = Join-Path $repositoryRoot $_
    if (Test-Path -LiteralPath $candidate) { $candidate }
})
if ($sources.Count -eq 0) { throw "No source locations found under $repositoryRoot" }

$results = @(foreach ($source in $sources) {
    $files = if (Test-Path -LiteralPath $source -PathType Leaf) {
        Get-Item -LiteralPath $source -Force
    } else {
        Get-ChildItem -LiteralPath $source -Recurse -File -Force
    }
    foreach ($file in $files) {
        if ($file.Extension -notin $extensions -or $file.Name -match $generatedNames) { continue }
        [PSCustomObject]@{
            File = $file.FullName.Substring($repositoryRoot.Length + 1)
            Lines = [IO.File]::ReadAllLines($file.FullName).Length
        }
    }
})
$violations = @($results | Where-Object Lines -gt $MaxLines | Sort-Object File)
if ($violations.Count -gt 0) {
    $violations | Format-Table -AutoSize | Out-String | Write-Output
    Write-Output "FAIL: $($violations.Count) source file(s) exceed $MaxLines physical lines. Split by responsibility; do not compress formatting."
    exit 1
}
$largest = $results | Sort-Object Lines -Descending | Select-Object -First 1
Write-Output "PASS: $($results.Count) handwritten source files; limit $MaxLines lines including comments and blank lines."
if ($null -ne $largest) { Write-Output "Largest: $($largest.File) ($($largest.Lines) lines)." }
exit 0
