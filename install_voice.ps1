param(
  [switch]$NoStart
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$whisper = Join-Path $here 'whisper'
$cli = Join-Path $whisper 'whisper-cli.exe'
$model = Join-Path $whisper 'ggml-base.bin'
$zipUrl = 'https://github.com/ggml-org/whisper.cpp/releases/download/b5907/whisper-bin-x64.zip'
$modelUrl = 'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin'

function Get-RemoteFile([string]$url, [string]$dest) {
  $tmp = $dest + '.part'
  try {
    $curl = Get-Command curl.exe -ErrorAction SilentlyContinue
    if ($curl) {
      & $curl.Source -L --fail --retry 3 --connect-timeout 30 --output $tmp $url
      if ($LASTEXITCODE -ne 0) { throw "curl failed with exit code $LASTEXITCODE" }
    } else {
      Invoke-WebRequest -Uri $url -OutFile $tmp -UseBasicParsing
    }
    Move-Item -LiteralPath $tmp -Destination $dest -Force
  } catch {
    Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
    throw
  }
}

try {
  New-Item -ItemType Directory -Force -Path $whisper | Out-Null
  if (-not (Test-Path -LiteralPath $cli) -or -not (Test-Path -LiteralPath (Join-Path $whisper 'ggml.dll'))) {
    Write-Host '[1/3] Downloading whisper.cpp (about 9 MB)...'
    $zip = Join-Path $env:TEMP ('simplycalc-whisper-' + [Guid]::NewGuid().ToString('N') + '.zip')
    $extract = Join-Path $env:TEMP ('simplycalc-whisper-' + [Guid]::NewGuid().ToString('N'))
    try {
      Get-RemoteFile $zipUrl $zip
      Write-Host '[2/3] Extracting whisper.cpp...'
      Expand-Archive -LiteralPath $zip -DestinationPath $extract -Force
      $release = Join-Path $extract 'Release'
      if (-not (Test-Path -LiteralPath $release)) { $release = $extract }
      Copy-Item -Path (Join-Path $release '*') -Destination $whisper -Recurse -Force
    } finally {
      Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue
      Remove-Item -LiteralPath $extract -Recurse -Force -ErrorAction SilentlyContinue
    }
  } else {
    Write-Host '[1/3] whisper.cpp already installed.'
  }

  if (-not (Test-Path -LiteralPath $cli)) { throw 'whisper-cli.exe was not extracted.' }
  if (-not (Test-Path -LiteralPath $model) -or ((Get-Item -LiteralPath $model).Length -lt 100MB)) {
    Write-Host '[2/3] Downloading Whisper base model (about 141 MB)...'
    Get-RemoteFile $modelUrl $model
  } else {
    Write-Host '[2/3] Whisper model already installed.'
  }
  if (-not (Test-Path -LiteralPath $model) -or ((Get-Item -LiteralPath $model).Length -lt 100MB)) { throw 'Whisper model download failed.' }
  if (-not (Test-Path -LiteralPath (Join-Path $here 'voice_words.json'))) { throw 'voice_words.json is missing.' }

  Write-Host '[3/3] Installing tray + autorun...'
  $tray = Join-Path $here 'tray_windows.ps1'
  $trayProcs = Get-CimInstance Win32_Process | Where-Object {
    $_.Name -eq 'powershell.exe' -and $_.CommandLine -like ('*' + $tray + '*') -and $_.CommandLine -like '*-File*'
  }
  foreach ($p in $trayProcs) { Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue }
  & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $tray -InstallAutorun | Out-Null
  if (-not $NoStart) {
    $vbs = Join-Path $here 'tray_windows.vbs'
    if (Test-Path -LiteralPath $vbs) {
      Start-Process -FilePath 'wscript.exe' -ArgumentList ('"' + $vbs + '"') -WindowStyle Hidden
    } else {
      Start-Process -FilePath 'powershell.exe' -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $tray + '"') -WindowStyle Hidden
    }
    Start-Sleep -Seconds 2
  }
  Write-Host ''
  Write-Host 'Done. Simply Calc now uses local Whisper for voice input (UK/EN).'
  Write-Host 'Voice hotkey: Alt+Ctrl+C. Autorun is enabled.'
} catch {
  Write-Host ''
  Write-Host ('ERROR: ' + $_.Exception.Message)
  exit 1
}
