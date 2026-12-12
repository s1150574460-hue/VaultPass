param(
  [Parameter(Position = 0)]
  [ValidateSet('status', 'start', 'stop', 'ssh', 'sync', 'pull-dist', 'init-log', 'keep-awake', 'auto-shutdown')]
  [string]$Action = 'status',

  [string]$Project = 'ceshi-517007',
  [string]$Instance = 'vaultpass-dev',
  [string]$Zone = ''
)

$ErrorActionPreference = 'Continue'
$env:CLOUDSDK_PYTHON = $null

$Gcloud = 'E:\DevTools\google-cloud-sdk\bin\gcloud.cmd'
if (-not (Test-Path $Gcloud)) {
  $cmd = Get-Command gcloud.cmd -ErrorAction SilentlyContinue
  if (-not $cmd) { $cmd = Get-Command gcloud -ErrorAction SilentlyContinue }
  if (-not $cmd) { throw "gcloud CLI not found. Expected at $Gcloud" }
  $Gcloud = $cmd.Source
}

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path

function Get-VmInfo {
  if ($Zone) {
    $raw = & $Gcloud compute instances describe $Instance --project=$Project --zone=$Zone --format=json 2>$null
    if ($LASTEXITCODE -eq 0 -and $raw) {
      return ($raw | ConvertFrom-Json)
    }
    throw "Instance '$Instance' not found in zone '$Zone' (project '$Project')."
  }

  $rawList = & $Gcloud compute instances list --project=$Project --filter="name=($Instance)" --format=json
  if ($LASTEXITCODE -ne 0) {
    throw "Failed to query instances in project '$Project'."
  }
  $items = @($rawList | ConvertFrom-Json)
  if ($items.Count -eq 0) {
    throw "Instance '$Instance' not found in project '$Project'."
  }
  return $items[0]
}

function Get-ShortName([string]$ResourceUrl) {
  if (-not $ResourceUrl) { return '' }
  return ($ResourceUrl -split '/')[-1]
}

function Get-ExternalIp($Vm) {
  if ($Vm.networkInterfaces -and $Vm.networkInterfaces.Count -gt 0) {
    $configs = $Vm.networkInterfaces[0].accessConfigs
    if ($configs -and $configs.Count -gt 0) {
      return $configs[0].natIP
    }
  }
  return $null
}

function Update-SshConfig($Vm) {
  $vmZone = Get-ShortName $Vm.zone
  $ip = Get-ExternalIp $Vm
  if (-not $ip) { return }

  & $Gcloud compute config-ssh --project=$Project --quiet | Out-Null

  $sshDir = Join-Path $env:USERPROFILE '.ssh'
  if (-not (Test-Path $sshDir)) {
    New-Item -ItemType Directory -Force -Path $sshDir | Out-Null
  }
  $sshConfigPath = Join-Path $sshDir 'config'
  $gcloudHost = "$Instance.$vmZone.$Project"

  $sshUser = $env:USERNAME
  $identityFile = Join-Path $sshDir 'google_compute_engine'
  $sshG = & ssh -G $gcloudHost 2>$null
  if ($LASTEXITCODE -eq 0 -and $sshG) {
    foreach ($line in $sshG) {
      if ($line -match '^user\s+(.+)$') { $sshUser = $matches[1].Trim() }
      elseif ($line -match '^identityfile\s+(.+)$') {
        $cand = $matches[1].Trim()
        if ($cand -match 'google_compute_engine') { $identityFile = $cand }
      }
    }
  }

  $startMarker = "# >>> $Instance-alias >>>"
  $endMarker = "# <<< $Instance-alias <<<"
  $block = @"
$startMarker
Host $Instance
    HostName $ip
    User $sshUser
    IdentityFile $identityFile
    IdentitiesOnly yes
    StrictHostKeyChecking accept-new
$endMarker
"@

  $existing = ''
  if (Test-Path $sshConfigPath) {
    $existing = Get-Content -Path $sshConfigPath -Raw -Encoding UTF8
  }
  $pattern = "(?ms)$([regex]::Escape($startMarker)).*?$([regex]::Escape($endMarker))\r?\n?"
  if ($existing -match $pattern) {
    $updated = [regex]::Replace($existing, $pattern, ($block.TrimEnd() + "`r`n"))
  } else {
    $prefix = if ($existing -and -not $existing.EndsWith("`n")) { "`r`n" } else { '' }
    $updated = $existing + $prefix + $block.TrimEnd() + "`r`n"
  }
  [System.IO.File]::WriteAllText($sshConfigPath, $updated, (New-Object System.Text.UTF8Encoding($false)))
  Write-Host "SSH alias '$Instance' updated -> $sshUser@$ip"
}

function Ensure-VmRunning {
  $vm = Get-VmInfo
  $vmZone = Get-ShortName $vm.zone
  if ($vm.status -ne 'RUNNING') {
    Write-Host "Starting $Instance in $vmZone ..."
    & $Gcloud compute instances start $Instance --project=$Project --zone=$vmZone
    if ($LASTEXITCODE -ne 0) {
      throw "Failed to start $Instance."
    }
    $vm = Get-VmInfo
  }

  Write-Host "Waiting for SSH on $Instance ($vmZone) ..."
  $ready = $false
  for ($i = 1; $i -le 30; $i++) {
    & $Gcloud compute ssh $Instance --project=$Project --zone=$vmZone --quiet --command="true" 2>$null
    if ($LASTEXITCODE -eq 0) {
      $ready = $true
      break
    }
    Start-Sleep -Seconds 5
  }
  if (-not $ready) {
    throw "Timed out waiting for SSH on $Instance."
  }

  $vm = Get-VmInfo
  Update-SshConfig $vm
  return $vm
}

switch ($Action) {
  'status' {
    $vm = Get-VmInfo
    $vmZone = Get-ShortName $vm.zone
    $machineType = Get-ShortName $vm.machineType
    $ip = Get-ExternalIp $vm
    $policies = @()
    if ($vm.resourcePolicies) {
      $policies = @($vm.resourcePolicies | ForEach-Object { Get-ShortName $_ })
    }
    [PSCustomObject]@{
      Name             = $vm.name
      Status           = $vm.status
      Zone             = $vmZone
      MachineType      = $machineType
      ExternalIP       = if ($ip) { $ip } else { '(none - stopped)' }
      ResourcePolicies = if ($policies.Count -gt 0) { $policies -join ', ' } else { '(none)' }
    } | Format-List
  }

  'start' {
    $vm = Ensure-VmRunning
    $ip = Get-ExternalIp $vm
    Write-Host "Ready: $Instance is RUNNING (IP: $ip). Connect with 'ssh $Instance' or VS Code / Antigravity Remote SSH host '$Instance'."
  }

  'stop' {
    $vm = Get-VmInfo
    $vmZone = Get-ShortName $vm.zone
    if ($vm.status -eq 'TERMINATED') {
      Write-Host "$Instance is already TERMINATED."
      break
    }
    Write-Host "Stopping $Instance in $vmZone ..."
    & $Gcloud compute instances stop $Instance --project=$Project --zone=$vmZone
    if ($LASTEXITCODE -ne 0) {
      throw "Failed to stop $Instance."
    }
    $vm = Get-VmInfo
    Write-Host "$Instance status: $($vm.status)"
  }

  'ssh' {
    $vm = Ensure-VmRunning
    $vmZone = Get-ShortName $vm.zone
    & $Gcloud compute ssh $Instance --project=$Project --zone=$vmZone
  }

  'sync' {
    $vm = Ensure-VmRunning
    $vmZone = Get-ShortName $vm.zone
    $tarExe = Get-Command tar.exe -ErrorAction SilentlyContinue
    if (-not $tarExe) { throw 'tar.exe not found on Windows.' }

    $tmpTar = Join-Path $env:TEMP "vaultpass-sync-$PID.tar.gz"
    try {
      Write-Host "Packing workspace from $RepoRoot ..."
      & $tarExe.Source -C $RepoRoot `
        --exclude='.git' `
        --exclude='build' `
        --exclude='dist' `
        --exclude='.dart_tool' `
        --exclude='android/.gradle' `
        --exclude='android/.kotlin' `
        --exclude='android/.cxx' `
        --exclude='rust/vaultpass_crypto/target' `
        --exclude='rust/vaultpass_nmh/target' `
        --exclude='windows/flutter/ephemeral' `
        --exclude='linux/flutter/ephemeral' `
        --exclude='.agents' `
        --exclude='.idea' `
        --exclude='android/key.properties' `
        --exclude='*.jks' `
        --exclude='*.keystore' `
        -czf $tmpTar .
      if ($LASTEXITCODE -ne 0) { throw 'tar.exe failed.' }

      $sizeMb = [Math]::Round((Get-Item $tmpTar).Length / 1MB, 2)
      Write-Host "Uploading $sizeMb MiB to ${Instance}:/tmp/vaultpass-sync.tar.gz ..."
      & $Gcloud compute scp $tmpTar "${Instance}:/tmp/vaultpass-sync.tar.gz" --project=$Project --zone=$vmZone --quiet
      if ($LASTEXITCODE -ne 0) { throw 'gcloud compute scp failed.' }

      Write-Host 'Extracting into ~/workspace/vaultpass on VM ...'
      & $Gcloud compute ssh $Instance --project=$Project --zone=$vmZone --quiet --command="mkdir -p ~/workspace/vaultpass && tar -xzf /tmp/vaultpass-sync.tar.gz -C ~/workspace/vaultpass && rm -f /tmp/vaultpass-sync.tar.gz"
      if ($LASTEXITCODE -ne 0) { throw 'Remote extract failed.' }

      Write-Host 'Sync complete -> ~/workspace/vaultpass'
    } finally {
      Remove-Item -Force -ErrorAction SilentlyContinue $tmpTar
    }
  }

  'pull-dist' {
    $vm = Ensure-VmRunning
    $vmZone = Get-ShortName $vm.zone
    $distDir = Join-Path $RepoRoot 'dist\cloud'
    New-Item -ItemType Directory -Force -Path $distDir | Out-Null
    Write-Host "Downloading ~/workspace/vaultpass/dist/cloud/* to $distDir ..."
    & $Gcloud compute scp --recurse "${Instance}:~/workspace/vaultpass/dist/cloud/*" "$distDir\" --project=$Project --zone=$vmZone --quiet
    if ($LASTEXITCODE -ne 0) { throw 'Failed to download dist/cloud artifacts.' }
    Get-ChildItem -Path $distDir | Format-Table Name, Length, LastWriteTime -AutoSize
  }

  'init-log' {
    $vm = Get-VmInfo
    $vmZone = Get-ShortName $vm.zone
    if ($vm.status -ne 'RUNNING') { throw "$Instance is $($vm.status). Start it first." }
    & $Gcloud compute ssh $Instance --project=$Project --zone=$vmZone --quiet --command="cat /var/log/vaultpass-startup.log"
  }

  'keep-awake' {
    $vm = Get-VmInfo
    $vmZone = Get-ShortName $vm.zone
    if ($vm.status -ne 'RUNNING') { throw "$Instance is $($vm.status). Start it first." }
    & $Gcloud compute ssh $Instance --project=$Project --zone=$vmZone --quiet --command="sudo touch /etc/vaultpass-no-autoshutdown && echo 'Auto-shutdown paused (/etc/vaultpass-no-autoshutdown present).'"
  }

  'auto-shutdown' {
    $vm = Get-VmInfo
    $vmZone = Get-ShortName $vm.zone
    if ($vm.status -ne 'RUNNING') { throw "$Instance is $($vm.status). Start it first." }
    & $Gcloud compute ssh $Instance --project=$Project --zone=$vmZone --quiet --command="sudo rm -f /etc/vaultpass-no-autoshutdown && echo 'Auto-shutdown re-enabled.'"
  }
}
