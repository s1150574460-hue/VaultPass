param(
  [switch]$SkipPreChecks,
  [switch]$SkipWindows,
  [switch]$SkipAndroid,
  [string]$CrtDir = 'E:\DevTools\VisualStudioBuildTools\VC\Redist\MSVC\14.44.35112\x64\Microsoft.VC143.CRT',
  [string]$IsccPath = 'E:\DevTools\InnoSetup\ISCC.exe'
)

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..\..')).Path
Set-Location $repoRoot

$env:JAVA_HOME = 'E:\DevTools\jdk-17'
$env:ANDROID_HOME = 'E:\DevTools\android-sdk'
$env:ANDROID_SDK_ROOT = 'E:\DevTools\android-sdk'
$env:RUSTUP_HOME = 'E:\DevTools\rust\rustup'
$env:CARGO_HOME = 'E:\DevTools\rust\cargo'
$env:PATH = "E:\DevTools\flutter\bin;E:\DevTools\jdk-17\bin;E:\DevTools\android-sdk\platform-tools;$env:CARGO_HOME\bin;$env:PATH"

$pubspec = Get-Content (Join-Path $repoRoot 'pubspec.yaml') -Raw
if ($pubspec -notmatch '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)\s*$') {
  throw 'Failed to parse version: <ver>+<build> from pubspec.yaml'
}
$ver = $matches[1]
$buildNum = $matches[2]
$guideZhName = [regex]::Unescape('\u6D4F\u89C8\u5668\u52A9\u624B\u6269\u5C55\u5B89\u88C5\u8BF4\u660E.md')
Write-Output "=== VaultPass Local Release Packaging ($ver+$buildNum) ==="

if (-not $SkipPreChecks) {
  Write-Output '--- [1/3] Pre-release checks ---'
  node scripts/cloudbuild/check_versions.mjs
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

  foreach ($js in 'browser_extension\crypto_ipc.js','browser_extension\background.js','browser_extension\content.js','browser_extension\popup.js') {
    node --check $js
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    Write-Output "[PASS] node --check $js"
  }

  $manifestScript = @'
const fs = require('fs');
for (const p of ['browser_extension/manifest.json', 'browser_extension/manifest.firefox.json']) {
  const data = JSON.parse(fs.readFileSync(p, 'utf8'));
  console.log('[PASS] JSON ' + p + ' version=' + data.version);
}
'@
  $manifestScript | node
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

  cargo test --manifest-path rust\vaultpass_crypto\Cargo.toml
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
  cargo test --manifest-path rust\vaultpass_nmh\Cargo.toml
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

  flutter analyze --no-fatal-infos
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
  flutter test
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

$deliverables = New-Object System.Collections.Generic.List[string]

if (-not $SkipWindows) {
  Write-Output '--- [2/3] Windows x64 + Browser Extensions ---'
  $distWin = Join-Path $repoRoot 'dist\windows'
  if (Test-Path $distWin) { Remove-Item -Recurse -Force $distWin }
  New-Item -ItemType Directory -Force -Path $distWin | Out-Null

  flutter build windows --release --split-debug-info=build\windows\x64\symbols
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

  $stage = Join-Path $repoRoot 'build\windows\x64\package_stage'
  if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
  New-Item -ItemType Directory -Force -Path $stage | Out-Null
  Copy-Item -Recurse -Force (Join-Path $repoRoot 'build\windows\x64\runner\Release\*') $stage

  foreach ($dll in 'msvcp140.dll','vcruntime140.dll','vcruntime140_1.dll') {
    Copy-Item -Force (Join-Path $CrtDir $dll) (Join-Path $stage $dll)
  }

  foreach ($req in 'vaultpass.exe','vaultpass-nmh.exe','vaultpass_crypto.dll','sqlite3mc.dll','browser_extension\manifest.json','browser_extension\README.md') {
    $p = Join-Path $stage $req
    if (-not (Test-Path $p)) { throw "Missing required staged file: $p" }
  }

  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $portableZip = Join-Path $distWin "VaultPass-$ver-Windows-x64-Portable.zip"
  [System.IO.Compression.ZipFile]::CreateFromDirectory($stage, $portableZip, [System.IO.Compression.CompressionLevel]::Optimal, $false)

  $zip = [System.IO.Compression.ZipFile]::OpenRead($portableZip)
  try {
    $entries = $zip.Entries | ForEach-Object { $_.FullName -replace '\\','/' }
    foreach ($req in 'vaultpass.exe','vaultpass-nmh.exe','vaultpass_crypto.dll','sqlite3mc.dll','browser_extension/README.md') {
      if ($entries -notcontains $req) { throw "Missing entry in Portable ZIP: $req" }
    }
  } finally {
    $zip.Dispose()
  }
  $deliverables.Add($portableZip)

  & $IsccPath (Join-Path $repoRoot 'packaging\windows\vaultpass.iss')
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
  $setupExe = Join-Path $distWin "VaultPass-$ver-Setup-x64.exe"
  if (-not (Test-Path $setupExe)) { throw "Missing installer output: $setupExe" }
  $deliverables.Add($setupExe)

  $extDist = Join-Path $distWin 'browser_extension'
  New-Item -ItemType Directory -Force -Path $extDist | Out-Null
  Copy-Item -Recurse -Force (Join-Path $repoRoot 'browser_extension\*') $extDist

  $chromeZip = Join-Path $distWin "VaultPass-$ver-Browser-Extension.zip"
  [System.IO.Compression.ZipFile]::CreateFromDirectory($extDist, $chromeZip, [System.IO.Compression.CompressionLevel]::Optimal, $false)
  $deliverables.Add($chromeZip)

  $ffStage = Join-Path $env:TEMP ('vp_ff_stage_' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Force -Path $ffStage | Out-Null
  try {
    Copy-Item -Recurse -Force (Join-Path $extDist '*') $ffStage
    Copy-Item -Force (Join-Path $ffStage 'manifest.firefox.json') (Join-Path $ffStage 'manifest.json')
    Remove-Item -Force (Join-Path $ffStage 'manifest.firefox.json')
    $ffZip = Join-Path $distWin "VaultPass-$ver-Browser-Extension-Firefox.zip"
    [System.IO.Compression.ZipFile]::CreateFromDirectory($ffStage, $ffZip, [System.IO.Compression.CompressionLevel]::Optimal, $false)
    $deliverables.Add($ffZip)
  } finally {
    Remove-Item -Recurse -Force $ffStage -ErrorAction SilentlyContinue
  }

  $guideDst = Join-Path $distWin $guideZhName
  Copy-Item -Force (Join-Path $repoRoot 'browser_extension\README.md') $guideDst
  $deliverables.Add($guideDst)
}

if (-not $SkipAndroid) {
  Write-Output '--- [3/3] Android APKs + AAB ---'
  $distAndroid = Join-Path $repoRoot 'dist\android'
  if (Test-Path $distAndroid) { Remove-Item -Recurse -Force $distAndroid }
  New-Item -ItemType Directory -Force -Path $distAndroid | Out-Null

  try {
    $env:VP_COMPRESS_NATIVE_LIBS = 'true'
    flutter build apk --release --split-per-abi --split-debug-info=build\app\symbols
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

    $arm64Dst = Join-Path $distAndroid "VaultPass-$ver-arm64-v8a-release.apk"
    $armv7Dst = Join-Path $distAndroid "VaultPass-$ver-armeabi-v7a-release.apk"
    Copy-Item -Force (Join-Path $repoRoot 'build\app\outputs\flutter-apk\app-arm64-v8a-release.apk') $arm64Dst
    Copy-Item -Force (Join-Path $repoRoot 'build\app\outputs\flutter-apk\app-armeabi-v7a-release.apk') $armv7Dst
    $deliverables.Add($arm64Dst)
    $deliverables.Add($armv7Dst)

    $env:VP_COMPRESS_NATIVE_LIBS = 'false'
    flutter build appbundle --release --split-debug-info=build\app\symbols
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

    $aabDst = Join-Path $distAndroid "VaultPass-$ver-release.aab"
    Copy-Item -Force (Join-Path $repoRoot 'build\app\outputs\bundle\release\app-release.aab') $aabDst
    $deliverables.Add($aabDst)
  } finally {
    Remove-Item Env:VP_COMPRESS_NATIVE_LIBS -ErrorAction SilentlyContinue
  }
}

Write-Output '--- Local Deliverables (Size & SHA-256) ---'
foreach ($file in $deliverables) {
  $item = Get-Item $file
  $hash = (Get-FileHash -Path $file -Algorithm SHA256).Hash.ToLowerInvariant()
  Write-Output ("$($item.Name)  $($item.Length)  $hash")
}
Write-Output '[PASS] Local release packaging completed'
