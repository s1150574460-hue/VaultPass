param(
  [Parameter(Mandatory = $true)]
  [ValidateSet('dispatch-apple', 'fetch-apple', 'publish')]
  [string]$Action,
  [string]$Repo = 's1150574460-hue/VaultPass',
  [string]$Ref = 'main',
  [string]$MacosRunner = 'macos-15-intel',
  [string]$FlutterVersion = '3.50.1',
  [string]$RunId = '',
  [string]$Version = '',
  [string]$NotesFile = ''
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..\..')).Path
Set-Location $repoRoot

if ([string]::IsNullOrWhiteSpace($Version)) {
  $pubspec = Get-Content (Join-Path $repoRoot 'pubspec.yaml') -Raw
  if ($pubspec -notmatch '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)\s*$') {
    throw 'Failed to parse version: <ver>+<build> from pubspec.yaml'
  }
  $Version = $matches[1]
  $buildNum = $matches[2]
} else {
  $buildNum = ''
}

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$tmpCredIn = Join-Path $env:TEMP ('vp_git_cred_in_' + [guid]::NewGuid().ToString('N') + '.txt')
$tmpCredOut = Join-Path $env:TEMP ('vp_git_cred_out_' + [guid]::NewGuid().ToString('N') + '.txt')
try {
  [System.IO.File]::WriteAllText($tmpCredIn, "protocol=https`nhost=github.com`n`n", $utf8NoBom)
  $proc = Start-Process -FilePath 'git' -ArgumentList 'credential','fill' `
    -RedirectStandardInput $tmpCredIn -RedirectStandardOutput $tmpCredOut `
    -NoNewWindow -Wait -PassThru
  if ($proc.ExitCode -ne 0 -or -not (Test-Path $tmpCredOut)) {
    $credLines = @()
  } else {
    $credLines = Get-Content -Path $tmpCredOut
  }
} finally {
  Remove-Item -Force $tmpCredIn,$tmpCredOut -ErrorAction SilentlyContinue
}
$token = ($credLines | Where-Object { $_ -like 'password=*' } | Select-Object -First 1) -replace '^password=',''
if ([string]::IsNullOrEmpty($token)) {
  throw 'GitHub token not available from git credential fill (host=github.com)'
}

$headers = @{
  'Authorization' = "Bearer $token"
  'User-Agent'    = 'VaultPass-Release'
  'Accept'        = 'application/vnd.github+json'
}

switch ($Action) {
  'dispatch-apple' {
    $headSha = (git rev-parse HEAD).Trim()
    $payload = @{
      ref    = $Ref
      inputs = @{
        target          = 'both'
        macos_runner    = $MacosRunner
        flutter_version = $FlutterVersion
        create_release  = 'false'
      }
    } | ConvertTo-Json -Depth 5

    Invoke-RestMethod -Method Post `
      -Uri "https://api.github.com/repos/$Repo/actions/workflows/apple-build.yml/dispatches" `
      -Headers $headers `
      -ContentType 'application/json' `
      -Body $payload | Out-Null

    Write-Output 'APPLE_WORKFLOW_DISPATCHED=true'
    Write-Output "HEAD_SHA=$headSha"
    Start-Sleep -Seconds 5

    $runs = Invoke-RestMethod `
      -Uri "https://api.github.com/repos/$Repo/actions/workflows/apple-build.yml/runs?per_page=5" `
      -Headers $headers
    $matched = $runs.workflow_runs | Where-Object { $_.head_sha -eq $headSha } | Select-Object -First 1
    if ($matched) {
      Write-Output "APPLE_RUN_ID=$($matched.id)"
      Write-Output "STATUS=$($matched.status)"
      Write-Output "URL=$($matched.html_url)"
    } else {
      Write-Output 'APPLE_RUN_ID=PENDING_LOOKUP'
      $runs.workflow_runs | Select-Object -First 3 | ForEach-Object {
        Write-Output "RECENT_RUN_ID=$($_.id) SHA=$($_.head_sha) STATUS=$($_.status)"
      }
    }
  }

  'fetch-apple' {
    if ([string]::IsNullOrWhiteSpace($RunId)) {
      throw '-RunId is required for -Action fetch-apple'
    }
    $run = Invoke-RestMethod `
      -Uri "https://api.github.com/repos/$Repo/actions/runs/$RunId" `
      -Headers $headers
    Write-Output "RUN_STATUS=$($run.status) CONCLUSION=$($run.conclusion)"

    $jobs = Invoke-RestMethod `
      -Uri "https://api.github.com/repos/$Repo/actions/runs/$RunId/jobs" `
      -Headers $headers
    $jobs.jobs | ForEach-Object {
      $activeStep = ($_.steps | Where-Object { $_.status -eq 'in_progress' } | Select-Object -First 1).name
      Write-Output "  JOB=$($_.name) STATUS=$($_.status) CONC=$($_.conclusion) STEP=$activeStep"
    }

    if ($run.status -ne 'completed') {
      exit 0
    }
    if ($run.conclusion -ne 'success') {
      throw "Apple workflow run $RunId finished with conclusion=$($run.conclusion)"
    }

    $artifacts = Invoke-RestMethod `
      -Uri "https://api.github.com/repos/$Repo/actions/runs/$RunId/artifacts" `
      -Headers $headers
    $distApple = Join-Path $repoRoot 'dist\apple'
    if (Test-Path $distApple) { Remove-Item -Recurse -Force $distApple }
    New-Item -ItemType Directory -Force -Path $distApple | Out-Null

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    foreach ($art in $artifacts.artifacts) {
      $zipPath = Join-Path $env:TEMP ('vp_art_' + $art.name + '.zip')
      if (Test-Path $zipPath) { Remove-Item -Force $zipPath }
      try {
        Invoke-WebRequest -Uri $art.archive_download_url -Headers $headers -OutFile $zipPath -UseBasicParsing
        [System.IO.Compression.ZipFile]::ExtractToDirectory($zipPath, $distApple)
        Write-Output "EXTRACTED=$($art.name)"
      } finally {
        Remove-Item -Force $zipPath -ErrorAction SilentlyContinue
      }
    }

    $shaFiles = Get-ChildItem $distApple -Filter '*.sha256'
    if ($shaFiles.Count -eq 0) {
      throw 'No .sha256 files extracted into dist\apple'
    }
    foreach ($shaFile in $shaFiles) {
      $content = (Get-Content $shaFile.FullName -Raw).Trim()
      $targetName = $shaFile.Name -replace '\.sha256$',''
      $targetPath = Join-Path $distApple $targetName
      if (-not (Test-Path $targetPath)) { throw "Missing artifact for checksum: $targetPath" }
      $actual = (Get-FileHash -Path $targetPath -Algorithm SHA256).Hash.ToLowerInvariant()
      $expected = ($content -split '\s+')[0].ToLowerInvariant()
      $ok = ($actual -eq $expected)
      Write-Output "VERIFY $targetName => match=$ok sha256=$actual"
      if (-not $ok) { throw "SHA-256 mismatch for $targetName" }
    }
    Write-Output '[PASS] Apple artifacts downloaded and verified'
  }

  'publish' {
    $tag = "v$Version"
    $guideZhName = [regex]::Unescape('\u6D4F\u89C8\u5668\u52A9\u624B\u6269\u5C55\u5B89\u88C5\u8BF4\u660E.md')
    $assets = @(
      @{ Path = (Join-Path $repoRoot "dist\windows\VaultPass-$Version-Setup-x64.exe"); Name = "VaultPass-$Version-Setup-x64.exe"; Type = 'application/octet-stream' },
      @{ Path = (Join-Path $repoRoot "dist\windows\VaultPass-$Version-Windows-x64-Portable.zip"); Name = "VaultPass-$Version-Windows-x64-Portable.zip"; Type = 'application/zip' },
      @{ Path = (Join-Path $repoRoot "dist\windows\VaultPass-$Version-Browser-Extension.zip"); Name = "VaultPass-$Version-Browser-Extension.zip"; Type = 'application/zip' },
      @{ Path = (Join-Path $repoRoot "dist\windows\VaultPass-$Version-Browser-Extension-Firefox.zip"); Name = "VaultPass-$Version-Browser-Extension-Firefox.zip"; Type = 'application/zip' },
      @{ Path = (Join-Path $repoRoot "dist\windows\$guideZhName"); Name = 'Browser-Extension-Install-Guide-zh.md'; Type = 'text/markdown; charset=utf-8' },
      @{ Path = (Join-Path $repoRoot "dist\android\VaultPass-$Version-arm64-v8a-release.apk"); Name = "VaultPass-$Version-arm64-v8a-release.apk"; Type = 'application/vnd.android.package-archive' },
      @{ Path = (Join-Path $repoRoot "dist\android\VaultPass-$Version-armeabi-v7a-release.apk"); Name = "VaultPass-$Version-armeabi-v7a-release.apk"; Type = 'application/vnd.android.package-archive' },
      @{ Path = (Join-Path $repoRoot "dist\android\VaultPass-$Version-release.aab"); Name = "VaultPass-$Version-release.aab"; Type = 'application/octet-stream' },
      @{ Path = (Join-Path $repoRoot "dist\apple\VaultPass-v$Version-ios-unsigned.ipa"); Name = "VaultPass-v$Version-ios-unsigned.ipa"; Type = 'application/octet-stream' },
      @{ Path = (Join-Path $repoRoot "dist\apple\VaultPass-v$Version-ios-unsigned.ipa.sha256"); Name = "VaultPass-v$Version-ios-unsigned.ipa.sha256"; Type = 'text/plain; charset=utf-8' },
      @{ Path = (Join-Path $repoRoot "dist\apple\VaultPass-v$Version-macos-universal-adhoc.dmg"); Name = "VaultPass-v$Version-macos-universal-adhoc.dmg"; Type = 'application/x-apple-diskimage' },
      @{ Path = (Join-Path $repoRoot "dist\apple\VaultPass-v$Version-macos-universal-adhoc.dmg.sha256"); Name = "VaultPass-v$Version-macos-universal-adhoc.dmg.sha256"; Type = 'text/plain; charset=utf-8' }
    )

    $sumLines = New-Object System.Collections.Generic.List[string]
    foreach ($a in $assets) {
      if (-not (Test-Path $a.Path)) { throw "Missing deliverable: $($a.Path)" }
      $item = Get-Item $a.Path
      $hash = (Get-FileHash -Path $a.Path -Algorithm SHA256).Hash.ToLowerInvariant()
      $a.Size = $item.Length
      $a.Sha256 = $hash
      $sumLines.Add("$hash  $($a.Name)")
    }

    $sumsPath = Join-Path $repoRoot 'dist\SHA256SUMS.txt'
    [System.IO.File]::WriteAllText($sumsPath, (($sumLines -join "`n") + "`n"), $utf8NoBom)
    $sumsItem = Get-Item $sumsPath
    $sumsHash = (Get-FileHash -Path $sumsPath -Algorithm SHA256).Hash.ToLowerInvariant()
    $allUploads = $assets + @(@{
      Path   = $sumsPath
      Name   = 'SHA256SUMS.txt'
      Type   = 'text/plain; charset=utf-8'
      Size   = $sumsItem.Length
      Sha256 = $sumsHash
    })

    if (-not [string]::IsNullOrWhiteSpace($NotesFile)) {
      if (-not (Test-Path $NotesFile)) { throw "NotesFile not found: $NotesFile" }
      $bodyText = [System.IO.File]::ReadAllText((Resolve-Path $NotesFile).Path, $utf8NoBom)
    } else {
      $verLabel = if ($buildNum) { "$tag (build $buildNum)" } else { $tag }
      $bodyText = "VaultPass $verLabel cross-platform release."
    }

    $release = $null
    try {
      $release = Invoke-RestMethod -Method Get `
        -Uri "https://api.github.com/repos/$Repo/releases/tags/$tag" `
        -Headers $headers
      Write-Output "REUSING_RELEASE_ID=$($release.id)"
    } catch {
      $releasePayload = @{
        tag_name         = $tag
        target_commitish = $Ref
        name             = "VaultPass $tag"
        body             = $bodyText
        draft            = $false
        prerelease       = $false
      } | ConvertTo-Json -Depth 5
      $releaseBytes = $utf8NoBom.GetBytes($releasePayload)
      $release = Invoke-RestMethod -Method Post `
        -Uri "https://api.github.com/repos/$Repo/releases" `
        -Headers $headers `
        -ContentType 'application/json; charset=utf-8' `
        -Body $releaseBytes
      Write-Output "CREATED_RELEASE_ID=$($release.id)"
    }

    $existingByName = @{}
    foreach ($ea in $release.assets) { $existingByName[$ea.name] = $ea }

    foreach ($a in $allUploads) {
      if ($existingByName.ContainsKey($a.Name)) {
        Invoke-RestMethod -Method Delete `
          -Uri "https://api.github.com/repos/$Repo/releases/assets/$($existingByName[$a.Name].id)" `
          -Headers $headers | Out-Null
      }
      $encodedName = [System.Uri]::EscapeDataString($a.Name)
      $uploadUrl = "https://uploads.github.com/repos/$Repo/releases/$($release.id)/assets?name=$encodedName"
      $uploadHeaders = @{
        'Authorization' = "Bearer $token"
        'User-Agent'    = 'VaultPass-Release'
        'Accept'        = 'application/vnd.github+json'
        'Content-Type'  = $a.Type
      }
      $resp = Invoke-RestMethod -Method Post -Uri $uploadUrl -Headers $uploadHeaders -InFile $a.Path -TimeoutSec 300
      Write-Output "UPLOADED=$($resp.name) STATE=$($resp.state) SIZE=$($resp.size) MATCH=$($resp.size -eq $a.Size)"
    }

    $verified = Invoke-RestMethod -Method Get `
      -Uri "https://api.github.com/repos/$Repo/releases/tags/$tag" `
      -Headers $headers
    Write-Output "RELEASE_URL=$($verified.html_url)"
    Write-Output "TOTAL_ASSETS=$($verified.assets.Count)"
    if ($verified.assets.Count -ne $allUploads.Count) {
      throw "Expected $($allUploads.Count) assets, found $($verified.assets.Count)"
    }

    $remoteByName = @{}
    foreach ($ra in $verified.assets) { $remoteByName[$ra.name] = $ra }
    foreach ($a in $allUploads) {
      $ra = $remoteByName[$a.Name]
      if ($null -eq $ra -or $ra.state -ne 'uploaded' -or $ra.size -ne $a.Size) {
        throw "Asset verification failed: $($a.Name)"
      }
      Write-Output "VERIFIED  $($a.Name)  $($a.Size)  $($a.Sha256)"
    }
    Write-Output "[PASS] GitHub Release $tag published and verified"
  }
}
