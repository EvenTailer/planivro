param([string]$AppPath = (Join-Path $PSScriptRoot '../app'))

$ErrorActionPreference = 'Stop'
$appRoot = [IO.Path]::GetFullPath($AppPath)
$metadataPath = Join-Path $appRoot '.flutter-plugins-dependencies'
if (-not (Test-Path -LiteralPath $metadataPath)) {
    throw 'Run flutter pub get first so Flutter can resolve plugin metadata.'
}
$metadata = Get-Content -LiteralPath $metadataPath -Raw | ConvertFrom-Json
$linkRoot = Join-Path $appRoot 'windows/flutter/ephemeral/.plugin_symlinks'
$cachePath = if ($env:PUB_CACHE) { $env:PUB_CACHE } else { Join-Path $env:LOCALAPPDATA 'Pub/Cache' }
$cacheRoot = [IO.Path]::GetFullPath($cachePath).TrimEnd([IO.Path]::DirectorySeparatorChar) + [IO.Path]::DirectorySeparatorChar
$cacheRoots = @($cacheRoot)
$cacheDirectory = Get-Item -LiteralPath $cachePath -Force
if ($cacheDirectory.LinkType -eq 'Junction') {
    $cacheRoots += [IO.Path]::GetFullPath([string]$cacheDirectory.Target).TrimEnd([IO.Path]::DirectorySeparatorChar) + [IO.Path]::DirectorySeparatorChar
}
New-Item -ItemType Directory -Path $linkRoot -Force | Out-Null
foreach ($plugin in $metadata.plugins.windows) {
    if ($plugin.name -notmatch '^[a-z0-9_]+$') { throw 'Invalid plugin name.' }
    $target = [IO.Path]::GetFullPath($plugin.path)
    if (-not @($cacheRoots | Where-Object { $target.StartsWith($_, [StringComparison]::OrdinalIgnoreCase) }).Count) {
        throw 'This helper only links resolved packages inside the local Pub cache.'
    }
    if (-not (Test-Path -LiteralPath $target -PathType Container)) { throw "Missing package: $($plugin.name)" }
    $linkPath = Join-Path $linkRoot $plugin.name
    if (Test-Path -LiteralPath $linkPath) {
        $existing = Get-Item -LiteralPath $linkPath -Force
        if ($existing.LinkType -notin @('Junction', 'SymbolicLink')) { throw "Unexpected directory: $linkPath" }
        $existingTarget = [string]@($existing.Target)[0]
        if ([IO.Path]::GetFullPath($existingTarget).TrimEnd([IO.Path]::DirectorySeparatorChar) -ne $target.TrimEnd([IO.Path]::DirectorySeparatorChar)) {
            # Delete only the generated link, never its package directory.
            [IO.Directory]::Delete($linkPath)
            New-Item -ItemType Junction -Path $linkPath -Target $target | Out-Null
        }
    } else {
        New-Item -ItemType Junction -Path $linkPath -Target $target | Out-Null
    }
    Write-Output "Ready: $($plugin.name)"
}
