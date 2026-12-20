# Simply Calc launcher: opens UI as a small always-on-top app window (bottom-left).
# Works with Microsoft Edge or Google Chrome (app mode).
param(
  [int]$Width = 340,
  [int]$Height = 620,
  [int]$Margin = 16
)

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$index = Join-Path $here 'index.html'
$uri = ([System.Uri](Resolve-Path -LiteralPath $index).Path).AbsoluteUri
if (-not (Test-Path $index)) {
  [System.Windows.Forms.MessageBox]::Show("Не знайдено index.html поруч зі скриптом.", "Simply Calc")
  exit 1
}

Add-Type -AssemblyName System.Windows.Forms
$screen = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$x = $screen.Left + $Margin
$y = $screen.Bottom - $Height - $Margin
if ($y -lt $screen.Top) { $y = $screen.Top + $Margin }

$browser = $null
$candidates = @(
  "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
  "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe",
  "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe",
  "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
  "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe"
)
foreach ($c in $candidates) { if (Test-Path $c) { $browser = $c; break } }

if (-not $browser) {
  # fallback: just open in default browser
  Start-Process $index
  exit 0
}

$profile = Join-Path $env:LOCALAPPDATA 'SimplyCalc\app-profile'
New-Item -ItemType Directory -Force -Path $profile | Out-Null

$args = @(
  "--app=$uri",
  "--window-size=$Width,$Height",
  "--window-position=$x,$y",
  "--user-data-dir=$profile",
  "--no-first-run",
  "--no-default-browser-check",
  "--disable-features=Translate,ExtensionsToolbarMenu"
)

Start-Process -FilePath $browser -ArgumentList $args
