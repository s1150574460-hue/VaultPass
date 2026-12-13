$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot
$CrateDir = Join-Path $RepoRoot 'rust\vaultpass_crypto'
$JniLibsDir = Join-Path $RepoRoot 'android\app\src\main\jniLibs'

$env:RUSTUP_HOME = 'E:\DevTools\rust\rustup'
$env:CARGO_HOME = 'E:\DevTools\rust\cargo'
$env:PATH = "$env:CARGO_HOME\bin;$env:PATH"

$NdkDir = 'E:\DevTools\android-sdk\ndk\28.2.13676358'
$NdkBin = Join-Path $NdkDir 'toolchains\llvm\prebuilt\windows-x86_64\bin'

if (-not (Test-Path $NdkBin)) {
  throw "Android NDK LLVM bin not found at $NdkBin"
}

Push-Location $CrateDir
try {
  Write-Host '=== Building Windows x64 Release DLL ==='
  Remove-Item Env:RUSTFLAGS -ErrorAction SilentlyContinue
  cargo build --release
  if ($LASTEXITCODE -ne 0) { throw 'Windows cargo build failed' }

  $WinDll = Join-Path $CrateDir 'target\release\vaultpass_crypto.dll'
  if (-not (Test-Path $WinDll)) { throw "Missing $WinDll" }
  Write-Host "Built: $WinDll ($((Get-Item $WinDll).Length) bytes)"

  $env:CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER = Join-Path $NdkBin 'aarch64-linux-android26-clang.cmd'
  $env:CARGO_TARGET_ARMV7_LINUX_ANDROIDEABI_LINKER = Join-Path $NdkBin 'armv7a-linux-androideabi26-clang.cmd'
  $env:CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER = Join-Path $NdkBin 'x86_64-linux-android26-clang.cmd'
  $env:CARGO_TARGET_AARCH64_LINUX_ANDROID_RUSTFLAGS = '--cfg aes_armv8 --cfg polyval_armv8 -C link-arg=-Wl,-z,max-page-size=16384 -C link-arg=-Wl,--gc-sections -C link-arg=-Wl,--as-needed'
  $env:CARGO_TARGET_ARMV7_LINUX_ANDROIDEABI_RUSTFLAGS = '-C link-arg=-Wl,-z,max-page-size=16384 -C link-arg=-Wl,--gc-sections -C link-arg=-Wl,--as-needed'
  $env:CARGO_TARGET_X86_64_LINUX_ANDROID_RUSTFLAGS = '-C link-arg=-Wl,-z,max-page-size=16384 -C link-arg=-Wl,--gc-sections -C link-arg=-Wl,--as-needed'

  $Targets = @(
    @{ Triple = 'aarch64-linux-android'; Abi = 'arm64-v8a' },
    @{ Triple = 'armv7-linux-androideabi'; Abi = 'armeabi-v7a' },
    @{ Triple = 'x86_64-linux-android'; Abi = 'x86_64' }
  )

  foreach ($t in $Targets) {
    Write-Host "=== Building Android $($t.Abi) ($($t.Triple)) ==="
    cargo build --release --target $t.Triple
    if ($LASTEXITCODE -ne 0) { throw "Android cargo build failed for $($t.Triple)" }

    $OutDir = Join-Path $JniLibsDir $t.Abi
    New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
    $SrcSo = Join-Path $CrateDir "target\$($t.Triple)\release\libvaultpass_crypto.so"
    $DstSo = Join-Path $OutDir 'libvaultpass_crypto.so'
    Copy-Item -Force $SrcSo $DstSo
    Write-Host "Copied: $DstSo ($((Get-Item $DstSo).Length) bytes)"
  }
} finally {
  Remove-Item Env:RUSTFLAGS -ErrorAction SilentlyContinue
  Remove-Item Env:CARGO_TARGET_AARCH64_LINUX_ANDROID_RUSTFLAGS -ErrorAction SilentlyContinue
  Remove-Item Env:CARGO_TARGET_ARMV7_LINUX_ANDROIDEABI_RUSTFLAGS -ErrorAction SilentlyContinue
  Remove-Item Env:CARGO_TARGET_X86_64_LINUX_ANDROID_RUSTFLAGS -ErrorAction SilentlyContinue
  Pop-Location
}
