param([string]$AppPath = (Join-Path $PSScriptRoot '../app'))

$ErrorActionPreference = 'Stop'
$appRoot = [IO.Path]::GetFullPath($AppPath)
$metadataPath = Join-Path $appRoot '.flutter-plugins-dependencies'
if (-not (Test-Path -LiteralPath $metadataPath)) {
    throw 'Run flutter pub get first so Flutter can resolve plugin metadata.'
}
$metadata = Get-Content -LiteralPath $metadataPath -Raw | ConvertFrom-Json
$linkRoot = Join-Path $appRoot 'windows/flutter/ephemeral/.plugin_symlinks'
$cacheRoot = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'Pub/Cache')) + [IO.Path]::DirectorySeparatorChar
New-Item -ItemType Directory -Path $linkRoot -Force | Out-Null
foreach ($plugin in $metadata.plugins.windows) {
    if ($plugin.name -notmatch '^[a-z0-9_]+$') { throw 'Invalid plugin name.' }
    $target = [IO.Path]::GetFullPath($plugin.path)
    if (-not $target.StartsWith($cacheRoot, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'This helper only links resolved packages inside the local Pub cache.'
    }
    if (-not (Test-Path -LiteralPath $target -PathType Container)) { throw "Missing package: $($plugin.name)" }
    $linkPath = Join-Path $linkRoot $plugin.name
    if (Test-Path -LiteralPath $linkPath) {
        $existing = Get-Item -LiteralPath $linkPath -Force
        if ($existing.LinkType -notin @('Junction', 'SymbolicLink')) { throw "Unexpected directory: $linkPath" }
        $existingTarget = [string]@($existing.Target)[0]
        if ([IO.Path]::GetFullPath($existingTarget).TrimEnd([IO.Path]::DirectorySeparatorChar) -ne $target.TrimEnd([IO.Path]::DirectorySeparatorChar)) {
            throw "Outdated link: $linkPath. Regenerate Flutter's plugin metadata before retrying."
        }
    } else {
        New-Item -ItemType Junction -Path $linkPath -Target $target | Out-Null
    }
    Write-Output "Ready: $($plugin.name)"
}
