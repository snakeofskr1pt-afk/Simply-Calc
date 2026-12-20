# Same as launch.ps1, but also forces the window to be always-on-top (Win32).
param(
  [int]$Width = 340,
  [int]$Height = 620,
  [int]$Margin = 16
)

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$index = Join-Path $here 'index.html'
$uri = ([System.Uri](Resolve-Path -LiteralPath $index).Path).AbsoluteUri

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
if (-not $browser) { Start-Process $index; exit 0 }

$profile = Join-Path $env:LOCALAPPDATA 'SimplyCalc\app-profile'
New-Item -ItemType Directory -Force -Path $profile | Out-Null
$args = @(
  "--app=$uri",
  "--window-size=$Width,$Height",
  "--window-position=$x,$y",
  "--user-data-dir=$profile",
  "--no-first-run",
  "--no-default-browser-check"
)
$proc = Start-Process -FilePath $browser -ArgumentList $args -PassThru

# Wait for window and pin it on top
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class WinTop {
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X,int Y,int cx,int cy, uint uFlags);
  public static readonly IntPtr HWND_TOPMOST = new IntPtr(-1);
}
"@
for ($i=0; $i -lt 40; $i++) {
  Start-Sleep -Milliseconds 150
  try { $proc.Refresh() } catch {}
  if ($proc.MainWindowHandle -ne 0) {
    [WinTop]::SetWindowPos($proc.MainWindowHandle, [WinTop]::HWND_TOPMOST, $x, $y, $Width, $Height, 0x0040) | Out-Null
    break
  }
}
