param(
    [Parameter(Mandatory = $true)][string]$ApkPath,
    [Parameter(Mandatory = $true)][string]$BuildToolsDirectory,
    [Parameter(Mandatory = $true)][string]$OutputZip,
    [string]$BaseApkPath,
    [string]$Notes = 'Улучшения и исправления Planivro.'
)

$ErrorActionPreference = 'Stop'
$apk = (Resolve-Path -LiteralPath $ApkPath).Path
$aapt = Join-Path $BuildToolsDirectory 'aapt.exe'
$signer = Join-Path $BuildToolsDirectory 'apksigner.bat'
if (-not (Test-Path -LiteralPath $aapt) -or -not (Test-Path -LiteralPath $signer)) {
    throw 'Provide the installed Android build-tools directory.'
}
function Get-VerifiedApk([string]$Path) {
    $signature = (& $signer verify --print-certs $Path 2>&1) -join "`n"
    if ($LASTEXITCODE -ne 0) { throw 'APK signature verification failed.' }
    $certificates = @([regex]::Matches($signature, '(?m)^Signer #\d+ certificate SHA-256 digest: ([a-f0-9]{64})') |
        ForEach-Object { $_.Groups[1].Value } | Sort-Object)
    if ($certificates.Count -eq 0) { throw 'Cannot read APK signer certificates.' }
    Push-Location -LiteralPath (Split-Path -Parent $Path)
    try {
        # aapt on Windows cannot read absolute paths containing Cyrillic characters.
        $badging = (& $aapt dump badging ([IO.Path]::GetFileName($Path))) -join "`n"
        if ($LASTEXITCODE -ne 0) { throw 'Cannot read APK metadata.' }
    } finally { Pop-Location }
    $package = [regex]::Match($badging, "package: name='([^']+)' versionCode='(\d+)' versionName='([^']+)'")
    $sdk = [regex]::Match($badging, "(?m)^sdkVersion:'(\d+)'")
    if (-not $package.Success -or $package.Groups[1].Value -ne 'com.eventailer.planivro' -or -not $sdk.Success) {
        throw 'Only the Planivro Android package can be published.'
    }
    $size = (Get-Item -LiteralPath $Path).Length
    if ($size -lt 1 -or $size -gt 300MB) { throw 'APK exceeds the supported size.' }
    [pscustomobject]@{
        Build = [int]$package.Groups[2].Value
        Version = $package.Groups[3].Value
        MinimumSdk = [int]$sdk.Groups[1].Value
        Certificates = $certificates -join ','
        Bytes = $size
        Sha256 = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
    }
}
if ($Notes.Length -gt 2000) { throw 'Release notes must contain at most 2000 characters.' }
$targetApk = Get-VerifiedApk $apk
$build = $targetApk.Build
$version = $targetApk.Version
if ($build -lt 1 -or $version -notmatch '^\d+\.\d+\.\d+(?:[-+][A-Za-z0-9.-]+)?$') {
    throw 'Invalid APK version.'
}
$size = $targetApk.Bytes
$baseApk = $null
if ($BaseApkPath) {
    $basePath = (Resolve-Path -LiteralPath $BaseApkPath).Path
    $baseApk = Get-VerifiedApk $basePath
    if ($baseApk.Build -lt 1 -or $baseApk.Build -ge $build -or $baseApk.Certificates -ne $targetApk.Certificates) {
        throw 'The delta base must be an older Planivro APK with the same signer certificates.'
    }
}
$manifest = [ordered]@{
    format = 1
    packageName = 'com.eventailer.planivro'
    version = $version
    versionCode = $build
    minimumSdk = $targetApk.MinimumSdk
    file = "planivro-$build.apk"
    sizeBytes = $size
    sha256 = $targetApk.Sha256
    notes = $Notes
}
$output = [IO.Path]::GetFullPath($OutputZip)
if (Test-Path -LiteralPath $output) { throw 'Output ZIP exists; choose a new path.' }
New-Item -ItemType Directory -Path (Split-Path -Parent $output) -Force | Out-Null
$stageParent = [IO.Path]::GetFullPath((Split-Path -Parent $output))
$stage = [IO.Path]::GetFullPath((Join-Path $stageParent ('planivro-update-' + [Guid]::NewGuid().ToString('N'))))
try {
    $release = Join-Path $stage 'updates/android'
    New-Item -ItemType Directory -Path $release -Force | Out-Null
    Copy-Item -LiteralPath $apk -Destination (Join-Path $release $manifest.file)
    $headers = Join-Path (Split-Path -Parent $PSScriptRoot) 'server/public/updates/android/.htaccess'
    Copy-Item -LiteralPath $headers -Destination (Join-Path $release '.htaccess')
    if ($baseApk) {
        $deltaFile = "planivro-$($baseApk.Build)-to-$build.delta"
        $deltaPath = Join-Path $release $deltaFile
        Push-Location -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'app')
        try {
            & dart --packages=.dart_tool/package_config.json tool/create_apk_delta.dart $basePath $apk $deltaPath
            if ($LASTEXITCODE -ne 0) { throw 'APK patch generation or verification failed.' }
        } finally { Pop-Location }
        if (Test-Path -LiteralPath $deltaPath) {
            $manifest.delta = [ordered]@{
                fromVersionCode = $baseApk.Build
                baseSha256 = $baseApk.Sha256
                file = $deltaFile
                sizeBytes = (Get-Item -LiteralPath $deltaPath).Length
                sha256 = (Get-FileHash -LiteralPath $deltaPath -Algorithm SHA256).Hash.ToLowerInvariant()
            }
        }
    }
    [IO.File]::WriteAllText((Join-Path $release 'latest.json'),
        ($manifest | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
    [IO.Compression.ZipFile]::CreateFromDirectory($stage, $output)
    $archive = [IO.Compression.ZipFile]::OpenRead($output)
    try {
        $names = @($archive.Entries | ForEach-Object { $_.FullName.Replace('\', '/') })
        $requiredEntries = @('updates/android/latest.json', 'updates/android/.htaccess', "updates/android/$($manifest.file)")
        if ($manifest.delta) { $requiredEntries += "updates/android/$($manifest.delta.file)" }
        foreach ($required in $requiredEntries) {
            if ($required -notin $names) { throw "Missing archive entry: $required" }
        }
    } finally { $archive.Dispose() }
    [pscustomobject]@{Package=$output;Version=$version;Build=$build;Bytes=$size;DeltaBytes=$manifest.delta.sizeBytes}
} finally {
    $resolvedStage = [IO.Path]::GetFullPath($stage)
    if (-not [String]::Equals([IO.Path]::GetDirectoryName($resolvedStage), $stageParent, [StringComparison]::OrdinalIgnoreCase) -or
        [IO.Path]::GetFileName($resolvedStage) -notmatch '^planivro-update-[a-f0-9]{32}$') {
        throw 'Refusing cleanup outside the named update staging directory.'
    }
    if (Test-Path -LiteralPath $resolvedStage) {
        if ((Get-Item -LiteralPath $resolvedStage).Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw 'Refusing cleanup of a staging link.'
        }
        Remove-Item -LiteralPath $resolvedStage -Recurse -Force
    }
}
