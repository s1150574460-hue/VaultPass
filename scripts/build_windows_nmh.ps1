$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot
$CrateDir = Join-Path $RepoRoot 'rust\vaultpass_nmh'

$env:RUSTUP_HOME = 'E:\DevTools\rust\rustup'
$env:CARGO_HOME = 'E:\DevTools\rust\cargo'
$env:PATH = "$env:CARGO_HOME\bin;$env:PATH"

Push-Location $CrateDir
try {
  Write-Host '=== Testing vaultpass-nmh ==='
  cargo test
  if ($LASTEXITCODE -ne 0) { throw 'vaultpass-nmh cargo test failed' }

  Write-Host '=== Building Windows x64 Release vaultpass-nmh.exe ==='
  cargo build --release
  if ($LASTEXITCODE -ne 0) { throw 'vaultpass-nmh cargo build failed' }

  $NmhExe = Join-Path $CrateDir 'target\release\vaultpass-nmh.exe'
  if (-not (Test-Path $NmhExe)) { throw "Missing $NmhExe" }
  Write-Host "Built: $NmhExe ($((Get-Item $NmhExe).Length) bytes)"
} finally {
  Pop-Location
}
