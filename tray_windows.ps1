# Simply Calc tray app (Windows)
# - Tray icon
# - Alt+C: open calculator (small app window, bottom-left)
# - Alt+Shift+C: select a screen region (like Win+Shift+S), OCR it, calculate (and copy result)
# - Alt+Ctrl+C: voice mode - say expression, hear answer
# - Autorun toggle (HKCU\Run)

param(
  [switch]$InstallAutorun,
  [switch]$UninstallAutorun
)

$ErrorActionPreference = 'SilentlyContinue'
$AppName = 'Simply Calc'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$launcher = Join-Path $here 'launch_always_on_top.vbs'
$index = Join-Path $here 'index.html'
$runKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$runValue = 'SimplyCalc'

function Write-DebugLog([string]$line) {
  try {
    $path = Join-Path $here 'tray_debug.log'
    $text = (Get-Date -Format 'HH:mm:ss') + ' ' + $line
    if ((Test-Path $path) -and ((Get-Item $path).Length -gt 20000)) { Clear-Content $path }
    Add-Content -Path $path -Value $text -Encoding UTF8
  } catch { }
}

function Set-Autorun([bool]$enable) {
  if ($enable) {
    $cmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$here\tray_windows.ps1`""
    New-Item -Path $runKey -Force | Out-Null
    Set-ItemProperty -Path $runKey -Name $runValue -Value $cmd
  } else {
    Remove-ItemProperty -Path $runKey -Name $runValue -ErrorAction SilentlyContinue
  }
}
if ($InstallAutorun)   { Set-Autorun $true;  Write-Output 'Autorun enabled';  exit 0 }
if ($UninstallAutorun) { Set-Autorun $false; Write-Output 'Autorun disabled'; exit 0 }

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

Add-Type -ReferencedAssemblies 'System.Windows.Forms','System.Drawing' -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Windows.Forms;

public class HotkeyForm : Form {
  [DllImport("user32.dll", SetLastError=true)]
  private static extern bool RegisterHotKey(IntPtr hWnd, int id, uint fsModifiers, uint vk);
  [DllImport("user32.dll", SetLastError=true)]
  private static extern bool UnregisterHotKey(IntPtr hWnd, int id);
  [DllImport("user32.dll")]
  private static extern short GetAsyncKeyState(int vKey);
  [DllImport("user32.dll")]
  public static extern bool SetProcessDPIAware();

  public static volatile int LastHotkey = 0;

  public HotkeyForm() {
    this.ShowInTaskbar = false;
    this.FormBorderStyle = FormBorderStyle.None;
    this.StartPosition = FormStartPosition.Manual;
    this.Location = new System.Drawing.Point(-32000, -30000);
    this.Size = new System.Drawing.Size(1, 1);
    this.Opacity = 0;
  }
  public bool Register(int id, uint mods, uint vk) {
    return RegisterHotKey(this.Handle, id, mods, vk);
  }
  public void Unregister(int id) {
    UnregisterHotKey(this.Handle, id);
  }
  protected override void WndProc(ref Message m) {
    if (m.Msg == 0x0312) {
      LastHotkey = m.WParam.ToInt32();
      return;
    }
    base.WndProc(ref m);
  }
  public static bool GetKey(int vk) {
    return (GetAsyncKeyState(vk) & 0x8000) != 0;
  }
}
"@

Add-Type -TypeDefinition @"
using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

public static class VoiceRecorder {
  [StructLayout(LayoutKind.Sequential)]
  private struct WAVEFORMATEX {
    public ushort wFormatTag;
    public ushort nChannels;
    public uint nSamplesPerSec;
    public uint nAvgBytesPerSec;
    public ushort nBlockAlign;
    public ushort wBitsPerSample;
    public ushort cbSize;
  }
  [StructLayout(LayoutKind.Sequential)]
  private struct WAVEHDR {
    public IntPtr lpData;
    public uint dwBufferLength;
    public uint dwBytesRecorded;
    public IntPtr dwUser;
    public uint dwFlags;
    public uint dwLoops;
    public IntPtr lpNext;
    public IntPtr reserved;
  }
  [DllImport("winmm.dll")]
  private static extern int waveInGetNumDevs();
  [DllImport("winmm.dll")]
  private static extern int waveInOpen(out IntPtr hwi, uint uDeviceID, ref WAVEFORMATEX pwfx, IntPtr dwCallback, IntPtr dwInstance, uint fdwOpen);
  [DllImport("winmm.dll")]
  private static extern int waveInPrepareHeader(IntPtr hwi, IntPtr pwh, uint cbwh);
  [DllImport("winmm.dll")]
  private static extern int waveInUnprepareHeader(IntPtr hwi, IntPtr pwh, uint cbwh);
  [DllImport("winmm.dll")]
  private static extern int waveInAddBuffer(IntPtr hwi, IntPtr pwh, uint cbwh);
  [DllImport("winmm.dll")]
  private static extern int waveInStart(IntPtr hwi);
  [DllImport("winmm.dll")]
  private static extern int waveInStop(IntPtr hwi);
  [DllImport("winmm.dll")]
  private static extern int waveInReset(IntPtr hwi);
  [DllImport("winmm.dll")]
  private static extern int waveInClose(IntPtr hwi);

  public static string Record(string path, int seconds) {
    try {
      if (waveInGetNumDevs() == 0) return "No microphone recording device found.";
      int rate = 16000, channels = 1, bits = 16;
      short blockAlign = (short)(channels * bits / 8);
      int avg = rate * blockAlign;
      int bytes = rate * blockAlign * seconds;
      WAVEFORMATEX wfx = new WAVEFORMATEX();
      wfx.wFormatTag = 1;
      wfx.nChannels = (ushort)channels;
      wfx.nSamplesPerSec = (uint)rate;
      wfx.nAvgBytesPerSec = (uint)avg;
      wfx.nBlockAlign = (ushort)blockAlign;
      wfx.wBitsPerSample = (ushort)bits;
      IntPtr hwi;
      int res = waveInOpen(out hwi, 0xFFFFFFFFu, ref wfx, IntPtr.Zero, IntPtr.Zero, 0);
      if (res != 0) return "waveInOpen failed: " + res;
      IntPtr mem = Marshal.AllocHGlobal(bytes);
      IntPtr hdrPtr = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(WAVEHDR)));
      try {
        WAVEHDR hdr = new WAVEHDR();
        hdr.lpData = mem;
        hdr.dwBufferLength = (uint)bytes;
        Marshal.StructureToPtr(hdr, hdrPtr, false);
        uint hdrSize = (uint)Marshal.SizeOf(typeof(WAVEHDR));
        res = waveInPrepareHeader(hwi, hdrPtr, hdrSize);
        if (res != 0) return "waveInPrepareHeader failed: " + res;
        res = waveInAddBuffer(hwi, hdrPtr, hdrSize);
        if (res != 0) return "waveInAddBuffer failed: " + res;
        res = waveInStart(hwi);
        if (res != 0) return "waveInStart failed: " + res;
        Thread.Sleep(seconds * 1000);
        waveInStop(hwi);
        waveInReset(hwi);
        for (int i = 0; i < 50; i++) {
          hdr = (WAVEHDR)Marshal.PtrToStructure(hdrPtr, typeof(WAVEHDR));
          if ((hdr.dwFlags & 1) != 0) break;
          Thread.Sleep(20);
        }
        hdr = (WAVEHDR)Marshal.PtrToStructure(hdrPtr, typeof(WAVEHDR));
        int recorded = (int)hdr.dwBytesRecorded;
        if (recorded > bytes) recorded = bytes;
        byte[] data = new byte[recorded];
        if (recorded > 0) Marshal.Copy(mem, data, 0, recorded);
        waveInUnprepareHeader(hwi, hdrPtr, hdrSize);
        waveInClose(hwi);
        hwi = IntPtr.Zero;
        WriteWav(path, data, rate, channels, bits);
        return recorded > 0 ? "OK" : "No audio recorded.";
      } finally {
        if (hwi != IntPtr.Zero) { try { waveInClose(hwi); } catch { } }
        Marshal.FreeHGlobal(hdrPtr);
        Marshal.FreeHGlobal(mem);
      }
    } catch (Exception ex) {
      return "Record error: " + ex.Message;
    }
  }

  private static void WriteWav(string path, byte[] data, int rate, int channels, int bits) {
    using (FileStream fs = new FileStream(path, FileMode.Create, FileAccess.Write)) {
      BinaryWriter bw = new BinaryWriter(fs);
      int byteRate = rate * channels * bits / 8;
      int blockAlign = channels * bits / 8;
      bw.Write(Encoding.ASCII.GetBytes("RIFF"));
      bw.Write(36 + data.Length);
      bw.Write(Encoding.ASCII.GetBytes("WAVE"));
      bw.Write(Encoding.ASCII.GetBytes("fmt "));
      bw.Write(16);
      bw.Write((short)1);
      bw.Write((short)channels);
      bw.Write(rate);
      bw.Write(byteRate);
      bw.Write((short)blockAlign);
      bw.Write((short)bits);
      bw.Write(Encoding.ASCII.GetBytes("data"));
      bw.Write(data.Length);
      bw.Write(data);
      bw.Flush();
    }
  }
}
"@

try { [HotkeyForm]::SetProcessDPIAware() | Out-Null } catch { }

# single instance
$global:trayMutex = New-Object System.Threading.Mutex($false, 'Local\SimplyCalcTrayMutex')
if (-not $global:trayMutex.WaitOne(0, $false)) { exit 0 }

function Reset-ErrorNotice([string]$key) {
  if ($script:errNotify.ContainsKey($key)) { $null = $script:errNotify.Remove($key) }
}

# Rate-limited error notifications: at most once per 60s per error type.
$script:errNotify = @{}
function Notify-Error([string]$key, [string]$text) {
  $now = Get-Date
  if ($script:errNotify.ContainsKey($key)) {
    if (($now - $script:errNotify[$key]).TotalSeconds -lt 60) { return }
  }
  $script:errNotify[$key] = $now
  Write-DebugLog "NOTIFY $key : $text"
  try {
    $script:notify.BalloonTipTitle = $AppName
    $script:notify.BalloonTipText = $text
    $script:notify.ShowBalloonTip(2000)
  } catch { }
  try { Show-MessagePopup $AppName $text 2500 } catch { }
}

function Open-Calc {
  Write-DebugLog 'Open-Calc called'
  $launchPs = Join-Path $here 'launch_always_on_top.ps1'
  if (Test-Path $launchPs) {
    try {
      Start-Process -FilePath 'powershell.exe' -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$launchPs`"" -WindowStyle Hidden
      return
    } catch { }
  }
  if (Test-Path $launcher) {
    Start-Process -FilePath 'wscript.exe' -ArgumentList "`"$launcher`"" -WindowStyle Hidden
  } elseif (Test-Path $index) {
    Start-Process $index
  }
}

function Speak-Text([string]$text) {
  try {
    Add-Type -AssemblyName System.Speech -ErrorAction SilentlyContinue
    $synth = New-Object System.Speech.Synthesis.SpeechSynthesizer
    $synth.SetOutputToDefaultAudioDevice()
    $culture = [System.Globalization.CultureInfo]::CurrentUICulture.Name
    $voice = $synth.GetInstalledVoices() | Where-Object { $_.VoiceInfo.Culture.Name -eq $culture -and $_.Enabled } | Select-Object -First 1
    if (-not $voice) {
      $prefix = $culture.Split('-')[0]
      $voice = $synth.GetInstalledVoices() | Where-Object { $_.VoiceInfo.Culture.Name -like "$prefix*" -and $_.Enabled } | Select-Object -First 1
    }
    if (-not $voice) {
      $voice = $synth.GetInstalledVoices() | Where-Object { $_.Enabled } | Select-Object -First 1
    }
    if ($voice) { $synth.SelectVoice($voice.VoiceInfo.Name) }
    $synth.Rate = 0
    $synth.Speak($text)
    $synth.Dispose()
  } catch {
    Write-DebugLog "SPEAK ERR: $($_.Exception.Message)"
  }
}

function Get-VoiceLexicon {
  if ($script:voiceLexicon) { return $script:voiceLexicon }
  $path = Join-Path $here 'voice_words.json'
  if (-not (Test-Path -LiteralPath $path)) { return $null }
  try {
    $j = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
    $ops = @($j.operators | ForEach-Object { @{ Phrase = [string]$_.phrase; Value = [string]$_.value } } | Sort-Object { $_.Phrase.Length } -Descending)
    $nums = @($j.numbers | ForEach-Object { @{ Phrase = [string]$_.phrase; Value = [string]$_.value } } | Sort-Object { $_.Phrase.Length } -Descending)
    $script:voiceLexicon = @{ Operators = $ops; Numbers = $nums }
    return $script:voiceLexicon
  } catch {
    Write-DebugLog "LEXICON ERR: $($_.Exception.Message)"
    return $null
  }
}

function Normalize-SpokenMath([string]$text) {
  if ([string]::IsNullOrWhiteSpace($text)) { return '' }
  $lex = Get-VoiceLexicon
  if (-not $lex) { return '' }
  $t = $text.ToLowerInvariant()
  foreach ($op in $lex.Operators) {
    if ($op.Phrase) { $t = $t.Replace($op.Phrase, ' ' + $op.Value + ' ') }
  }
  foreach ($num in $lex.Numbers) {
    if (-not $num.Phrase) { continue }
    $pattern = '(?<![\p{L}\p{N}])' + [regex]::Escape($num.Phrase) + '(?![\p{L}\p{N}])'
    $t = [regex]::Replace($t, $pattern, ' ' + $num.Value + ' ')
  }
  $t = $t.Replace([string][char]0x00D7, '*').Replace([string][char]0x00F7, '/').Replace([string][char]0x2212, '-')
  for ($i = 0; $i -lt 4; $i++) {
    $before = $t
    $t = [regex]::Replace($t, '(?<![\d.])([1-9])\s+(100|1000)(?![\d.])', { param($m) [string]([int]$m.Groups[1].Value * [int]$m.Groups[2].Value) })
    $t = [regex]::Replace($t, '(?<![\d.])([1-9]0)\s+([1-9])(?![\d.])', { param($m) [string]([int]$m.Groups[1].Value + [int]$m.Groups[2].Value) })
    $t = [regex]::Replace($t, '(?<![\d.])([1-9]00)\s+([1-9]\d?)(?![\d.])', { param($m) [string]([int]$m.Groups[1].Value + [int]$m.Groups[2].Value) })
    $t = [regex]::Replace($t, '(?<![\d.])(1000)\s+([1-9]\d{0,2})(?![\d.])', { param($m) [string]([int]$m.Groups[1].Value + [int]$m.Groups[2].Value) })
    if ($t -eq $before) { break }
  }
  $t = [regex]::Replace($t, '[^0-9\+\-\*\/\%\(\)\.\s]', ' ')
  $t = [regex]::Replace($t, '\s+', ' ').Trim()
  $t = $t.TrimEnd('.', ',', ';', ':', '!', '?', ' ')
  return $t
}

function Eval-Expression([string]$text) {
  if ($null -eq $text) { return $null }
  $t = $text.Trim()
  if ($t.Length -eq 0 -or $t.Length -gt 200) { return $null }
  $t = $t -replace '[=\?]+$', ''
  $t = $t -replace ',', '.'
  $t = $t -replace [char]0x00D7, '*'  # multiply sign
  $t = $t -replace [char]0x00F7, '/'  # divide sign
  $t = $t -replace [char]0x2212, '-'  # minus sign
  $t = $t -replace ':', '/'
  if ($t -notmatch '^[0-9\s\+\-\*\/\%\(\)\.]+$') { return $null }
  $t2 = [System.Text.RegularExpressions.Regex]::Replace($t, '(\d+(?:\.\d+)?)%', '($1/100)')
  try {
    $dt = New-Object System.Data.DataTable
    $obj = $dt.Compute($t2, $null)
    if ($null -eq $obj) { return $null }
    $val = [double]$obj
    if ([double]::IsNaN($val) -or [double]::IsInfinity($val)) { return $null }
    if ($val -eq [math]::Floor($val) -and [math]::Abs($val) -lt 1000000000000000) { return [string][long]$val }
    $s = [string]([math]::Round($val, 10))
    return $s.Replace(',', '.')
  } catch { return $null }
}

function Show-MessagePopup([string]$title, [string]$message, [int]$ms = 2500) {
  try {
    $f = New-Object System.Windows.Forms.Form
    $f.FormBorderStyle = 'None'
    $f.StartPosition = 'Manual'
    $f.TopMost = $true
    $f.ShowInTaskbar = $false
    $f.BackColor = [System.Drawing.Color]::FromArgb(28,30,36)
    $f.ForeColor = [System.Drawing.Color]::FromArgb(243,244,246)
    $f.Width = 360
    $f.Height = 100
    $screen = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $f.Left = $screen.Left + 18
    $f.Top = $screen.Bottom - $f.Height - 18

    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = $message
    $lbl.AutoSize = $false
    $lbl.Left = 14; $lbl.Top = 14; $lbl.Width = 330; $lbl.Height = 70
    $lbl.ForeColor = [System.Drawing.Color]::FromArgb(243,244,246)
    $lbl.Font = New-Object System.Drawing.Font('Segoe UI', 11)
    $f.Controls.Add($lbl)

    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = $ms
    $timer.Tag = $f
    $f.Tag = $timer
    $timer.Add_Tick({ param($s,$e) $s.Stop(); $form = $s.Tag; if ($form) { $form.Close(); $form.Dispose() } })
    $timer.Start()
    $f.Add_Click({ param($s,$e) $form = $s.FindForm(); if ($form) { $form.Close() } })
    $lbl.Add_Click({ param($s,$e) $form = $s.FindForm(); if ($form) { $form.Close() } })
    $f.Show() | Out-Null
  } catch { }
}

function Show-ResultPopup([string]$expr, [string]$result) {
  try {
    $f = New-Object System.Windows.Forms.Form
    $f.FormBorderStyle = 'None'
    $f.StartPosition = 'Manual'
    $f.TopMost = $true
    $f.ShowInTaskbar = $false
    $f.BackColor = [System.Drawing.Color]::FromArgb(28,30,36)
    $f.ForeColor = [System.Drawing.Color]::FromArgb(243,244,246)
    $f.Width = 340
    $f.Height = 96
    $screen = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $f.Left = $screen.Left + 18
    $f.Top = $screen.Bottom - $f.Height - 18

    $lblExpr = New-Object System.Windows.Forms.Label
    $lblExpr.Text = $expr
    $lblExpr.AutoSize = $false
    $lblExpr.Left = 14; $lblExpr.Top = 12; $lblExpr.Width = 312; $lblExpr.Height = 20
    $lblExpr.ForeColor = [System.Drawing.Color]::FromArgb(154,160,170)
    $lblExpr.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $f.Controls.Add($lblExpr)

    $lblRes = New-Object System.Windows.Forms.Label
    $lblRes.Text = "= $result"
    $lblRes.AutoSize = $false
    $lblRes.Left = 14; $lblRes.Top = 36; $lblRes.Width = 312; $lblRes.Height = 44
    $lblRes.ForeColor = [System.Drawing.Color]::FromArgb(169,240,165)
    $lblRes.Font = New-Object System.Drawing.Font('Segoe UI', 18, [System.Drawing.FontStyle]::Bold)
    $f.Controls.Add($lblRes)

    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 2200
    $timer.Tag = $f
    $f.Tag = $timer
    $timer.Add_Tick({ param($s,$e) $s.Stop(); $form = $s.Tag; if ($form) { $form.Close(); $form.Dispose() } })
    $timer.Start()
    $f.Add_Click({ param($s,$e) $form = $s.FindForm(); if ($form) { $form.Close() } })
    $lblRes.Add_Click({ param($s,$e) $form = $s.FindForm(); if ($form) { $form.Close() } })
    $lblExpr.Add_Click({ param($s,$e) $form = $s.FindForm(); if ($form) { $form.Close() } })
    $f.Show() | Out-Null
  } catch {}
}

function Show-Result([string]$expr, [string]$result) {
  try { Set-Clipboard -Value $result } catch {}
  Show-ResultPopup $expr $result
  try {
    $script:notify.BalloonTipTitle = $AppName
    $script:notify.BalloonTipText = "$expr = $result (copied)"
    $script:notify.ShowBalloonTip(1200)
  } catch {}
}

# --- OCR + screen region selection for Alt+Shift+C ---
$script:winrtAsTask = $null
function Initialize-WinRT {
  Add-Type -AssemblyName System.Runtime.WindowsRuntime
  $null = [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
  $null = [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime]
  $null = [Windows.Graphics.Imaging.BitmapDecoder, Windows.Foundation, ContentType = WindowsRuntime]
  $null = [Windows.Globalization.Language, Windows.Foundation, ContentType = WindowsRuntime]
  $methods = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
  }
  if (-not $methods -or $methods.Count -eq 0) { throw 'AsTask WinRT helper not found' }
  $script:winrtAsTask = $methods[0]
}

function Await-WinRT($WinRtTask, $ResultType) {
  if ($null -eq $script:winrtAsTask) { Initialize-WinRT }
  $asTask = $script:winrtAsTask.MakeGenericMethod($ResultType)
  $netTask = $asTask.Invoke($null, @($WinRtTask))
  $netTask.Wait(-1) | Out-Null
  return $netTask.Result
}

function Read-OcrText([string]$imagePath) {
  try {
    $file = Await-WinRT ([Windows.Storage.StorageFile]::GetFileFromPathAsync($imagePath)) ([Windows.Storage.StorageFile])
    $stream = Await-WinRT ($file.OpenAsync([Windows.Storage.FileAccessMode]::Read)) ([Windows.Storage.Streams.IRandomAccessStream])
    $decoder = Await-WinRT ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($stream)) ([Windows.Graphics.Imaging.BitmapDecoder])
    $bitmap = Await-WinRT ($decoder.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])
    $engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromUserProfileLanguages()
    if ($null -eq $engine) { throw 'Windows OCR engine is not available' }
    $result = Await-WinRT ($engine.RecognizeAsync($bitmap)) ([Windows.Media.Ocr.OcrResult])
    return $result.Text
  } catch {
    Write-DebugLog "OCR ERR: $($_.Exception.Message)"
    return $null
  }
}

function Capture-ScreenRegion([System.Drawing.Rectangle]$rect) {
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList $rect.Width, $rect.Height
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.CopyFromScreen($rect.Left, $rect.Top, 0, 0, $bmp.Size)
  $g.Dispose()

  $scale = 2
  if ($rect.Width -lt 120 -or $rect.Height -lt 40) { $scale = 3 }
  $big = New-Object System.Drawing.Bitmap -ArgumentList ($bmp.Width * $scale), ($bmp.Height * $scale)
  $g2 = [System.Drawing.Graphics]::FromImage($big)
  $g2.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g2.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g2.DrawImage($bmp, 0, 0, $big.Width, $big.Height)
  $g2.Dispose()
  $bmp.Dispose()

  $tmp = [System.IO.Path]::Combine([System.IO.Path]::GetTempPath(), 'simplycalc-ocr-' + [Guid]::NewGuid().ToString('N') + '.png')
  $big.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
  $big.Dispose()
  return $tmp
}

function Get-SelectionRectangle {
  $bounds = [System.Windows.Forms.SystemInformation]::VirtualScreen
  $form = New-Object System.Windows.Forms.Form
  $form.FormBorderStyle = 'None'
  $form.StartPosition = 'Manual'
  $form.Bounds = $bounds
  $form.TopMost = $true
  $form.ShowInTaskbar = $false
  $form.BackColor = [System.Drawing.Color]::Black
  $form.Opacity = 0.25
  $form.Cursor = [System.Windows.Forms.Cursors]::Cross
  $form.KeyPreview = $true

  $script:selStart = $null
  $script:selRect = [System.Drawing.Rectangle]::Empty
  $script:selBounds = $bounds
  $script:selCancelled = $false
  $script:selDragging = $false

  $form.Add_MouseDown({
    param($s, $e)
    if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) {
      $script:selStart = $e.Location
      $script:selRect = [System.Drawing.Rectangle]::Empty
      $script:selDragging = $true
      $s.Invalidate()
    }
  })
  $form.Add_MouseMove({
    param($s, $e)
    if ($script:selDragging -and $script:selStart) {
      $x1 = [Math]::Min($script:selStart.X, $e.X)
      $y1 = [Math]::Min($script:selStart.Y, $e.Y)
      $x2 = [Math]::Max($script:selStart.X, $e.X)
      $y2 = [Math]::Max($script:selStart.Y, $e.Y)
      $script:selRect = [System.Drawing.Rectangle]::FromLTRB($x1, $y1, $x2, $y2)
      $s.Invalidate()
    }
  })
  $form.Add_MouseUp({
    param($s, $e)
    if ($script:selDragging) {
      $script:selDragging = $false
      if ($script:selRect.Width -lt 4 -or $script:selRect.Height -lt 4) {
        $script:selCancelled = $true
      }
      $s.DialogResult = [System.Windows.Forms.DialogResult]::OK
      $s.Close()
    }
  })
  $form.Add_KeyDown({
    param($s, $e)
    if ($e.KeyCode -eq [System.Windows.Forms.Keys]::Escape) {
      $script:selCancelled = $true
      $script:selDragging = $false
      $e.Handled = $true
      $s.Close()
    }
  })
  $form.Add_Paint({
    param($s, $e)
    $g = $e.Graphics
    $b = $script:selBounds
    $r = $script:selRect
    if ($r.Width -gt 0 -and $r.Height -gt 0) {
      $brush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(40, 125, 216, 122))
      $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255, 125, 216, 122), 2)
      $g.FillRectangle($brush, $r)
      $g.DrawRectangle($pen, $r)
      $brush.Dispose(); $pen.Dispose()
    }
    $font = New-Object System.Drawing.Font('Segoe UI', 12)
    $textBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::White)
    $g.DrawString('Drag over a math expression (Esc to cancel)', $font, $textBrush, 20, 20)
    $font.Dispose(); $textBrush.Dispose()
  })
  $form.Add_Shown({ param($s,$e) $s.Activate() })
  $form.ShowDialog() | Out-Null
  $form.Dispose()
  if ($script:selCancelled -or $script:selRect.Width -lt 4 -or $script:selRect.Height -lt 4) { return $null }
  return [System.Drawing.Rectangle]::FromLTRB(
    $bounds.Left + $script:selRect.Left,
    $bounds.Top + $script:selRect.Top,
    $bounds.Left + $script:selRect.Right,
    $bounds.Top + $script:selRect.Bottom
  )
}

function Solve-OcrText([string]$text) {
  if ([string]::IsNullOrWhiteSpace($text)) { return $null }
  $candidates = New-Object System.Collections.Generic.List[string]
  $candidates.Add($text.Trim())
  foreach ($line in ($text -split "`r?`n")) { if ($line.Trim().Length -gt 0) { $candidates.Add($line.Trim()) } }
  foreach ($m in [regex]::Matches($text, '[0-9][0-9\s\+\-\*\/\(\)\.\,\%\u00D7\u00F7\u2212]*')) {
    if ($m.Value.Trim().Length -gt 0) { $candidates.Add($m.Value.Trim()) }
  }
  foreach ($candidate in $candidates) {
    foreach ($test in @($candidate, (Normalize-SpokenMath $candidate))) {
      if ([string]::IsNullOrWhiteSpace($test)) { continue }
      $test = ($test.Trim() -replace '\s*[.,;:!?]+\s*$', '')
      if ([string]::IsNullOrWhiteSpace($test)) { continue }
      $result = Eval-Expression $test
      if ($null -ne $result) { return @{ Expr = $test.Trim(); Result = $result } }
    }
  }
  return $null
}

function Calc-ScreenRegion {
  try {
    Write-DebugLog 'Screen selection called'
    $rect = Get-SelectionRectangle
    if ($null -eq $rect) { Write-DebugLog 'Selection cancelled'; return }
    Write-DebugLog "Rect: $($rect.X),$($rect.Y) $($rect.Width)x$($rect.Height)"
    $tmp = Capture-ScreenRegion $rect
    try { $text = Read-OcrText $tmp } finally { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
    Write-DebugLog "OCR: $text"
    $solved = Solve-OcrText $text
    if ($null -ne $solved) {
      Reset-ErrorNotice 'ocr'
      Show-Result $solved.Expr $solved.Result
    } else {
      Notify-Error 'ocr' 'Could not find a math expression in the selected area.'
    }
  } catch {
    Write-DebugLog "SCREEN ERR: $($_.Exception.Message)"
    Notify-Error 'ocr' 'Screen text recognition failed.'
  }
}

function Calc-Selection {
  try {
    $old = $null
    try { $old = Get-Clipboard -Raw } catch { $old = $null }
    [System.Windows.Forms.SendKeys]::SendWait('^c')
    Start-Sleep -Milliseconds 140
    $sel = $null
    try { $sel = Get-Clipboard -Raw } catch { $sel = $null }
    $sel = if ($null -eq $sel) { '' } else { [string]$sel }
    $result = Eval-Expression $sel
    if ($null -ne $result) {
      Reset-ErrorNotice 'select'
      Show-Result $sel.Trim() $result
    } else {
      Notify-Error 'select' "Select an expression (e.g. 2+2*5), then press Alt+Shift+C"
      if ($null -ne $old) { try { Set-Clipboard -Value $old } catch {} }
    }
  } catch {
    Notify-Error 'select' "Could not read selection."
  }
}

function Get-WhisperInfo {
  $roots = @((Join-Path $here 'whisper'), (Join-Path $here 'whisper\Release'))
  foreach ($root in $roots) {
    $cli = Join-Path $root 'whisper-cli.exe'
    $model = Join-Path $root 'ggml-base.bin'
    if ((Test-Path -LiteralPath $cli) -and (Test-Path -LiteralPath $model)) {
      return @{ Cli = $cli; Model = $model; Dir = $root }
    }
  }
  return $null
}

function Listen-Whisper([int]$seconds = 5) {
  $w = Get-WhisperInfo
  if (-not $w) { $script:lastVoiceError = 'Whisper is not installed'; return $null }
  $wav = Join-Path ([IO.Path]::GetTempPath()) ('simplycalc-voice-' + [Guid]::NewGuid().ToString('N') + '.wav')
  try {
    $rec = [VoiceRecorder]::Record($wav, $seconds)
    if ($rec -ne 'OK') { $script:lastVoiceError = $rec; Write-DebugLog "RECORDER: $rec"; return $null }
    Write-DebugLog "RECORDED: $seconds sec"
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $w.Cli
    $psi.Arguments = "-m `"$($w.Model)`" -f `"$wav`" -l auto -nt -np -t 4 -ng"
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    $psi.WorkingDirectory = $w.Dir
    $p = [System.Diagnostics.Process]::Start($psi)
    $out = $p.StandardOutput.ReadToEnd()
    $err = $p.StandardError.ReadToEnd()
    $p.WaitForExit()
    $text = $out.Trim()
    if ($text) { Write-DebugLog "WHISPER: $text" }
    if ($err.Trim()) { Write-DebugLog "WHISPER stderr: $(($err.Trim() -replace '\s+',' ').Substring(0, [Math]::Min(300, ($err.Trim() -replace '\s+',' ').Length)))" }
    if (-not $text) { $script:lastVoiceError = 'Whisper returned no text'; return $null }
    return $text
  } catch {
    $script:lastVoiceError = $_.Exception.Message
    Write-DebugLog "WHISPER ERR: $($_.Exception.Message)"
    return $null
  } finally {
    Remove-Item -LiteralPath $wav -Force -ErrorAction SilentlyContinue
  }
}

function Listen-Expression([int]$seconds = 6) {
  $script:lastVoiceError = $null
  $whisper = Get-WhisperInfo
  if ($whisper) {
    Write-DebugLog "ENGINE: whisper"
    return Listen-Whisper $seconds
  }
  try {
    Add-Type -AssemblyName System.Speech -ErrorAction Stop
    $recs = @([System.Speech.Recognition.SpeechRecognitionEngine]::InstalledRecognizers())
    Write-DebugLog "RECOGNIZERS: $(($recs | ForEach-Object { $_.Culture.Name }) -join ',')"
    if ($recs.Count -eq 0) { $script:lastVoiceError = 'No speech recognition engines installed'; return $null }
    $info = $recs | Where-Object { $_.Culture.Name -like 'en*' } | Select-Object -First 1
    if (-not $info) { $info = $recs[0] }
    $engine = $null
    try {
      $engine = New-Object System.Speech.Recognition.SpeechRecognitionEngine($info)
    } catch {
      Write-DebugLog "ENGINE(info) failed: $($_.Exception.Message)"
      try { $engine = New-Object System.Speech.Recognition.SpeechRecognitionEngine } catch {
        $script:lastVoiceError = 'Could not create speech engine: ' + $_.Exception.Message
        throw
      }
    }
    try { $engine.SetInputToDefaultAudioDevice() } catch { $script:lastVoiceError = 'Microphone unavailable: ' + $_.Exception.Message; throw }
    # Constrained math grammar gives much better recognition of short expressions
    # than open dictation (which mishears "two plus two" as random words).
    try {
      $numWords = @('zero','one','two','three','four','five','six','seven','eight','nine','ten',
        'eleven','twelve','thirteen','fourteen','fifteen','sixteen','seventeen','eighteen','nineteen',
        'twenty','thirty','forty','fifty','sixty','seventy','eighty','ninety','hundred','thousand')
      $opWords = @('plus','minus','times','multiply','multiplied by','divided by','divide by','over','point','percent')
      $numbers = New-Object System.Speech.Recognition.Choices
      foreach ($w in $numWords) { $numbers.Add($w) }
      foreach ($n in 0..100) { $numbers.Add([string]$n) }
      $operators = New-Object System.Speech.Recognition.Choices
      foreach ($w in $opWords) { $operators.Add($w) }
      $opThenNum = New-Object System.Speech.Recognition.GrammarBuilder
      $opThenNum.Append($operators)
      $opThenNum.Append($numbers)
      $gb = New-Object System.Speech.Recognition.GrammarBuilder
      $grammarCulture = $engine.RecognizerInfo.Culture
      if (-not $grammarCulture -or -not $grammarCulture.Name) { $grammarCulture = $info.Culture }
      if (-not $grammarCulture -or -not $grammarCulture.Name) { $grammarCulture = [System.Globalization.CultureInfo]::CurrentUICulture }
      $gb.Culture = $grammarCulture
      $gb.Append($numbers)
      $gb.Append($opThenNum, 0, 10)
      $g = New-Object System.Speech.Recognition.Grammar($gb)
      $engine.LoadGrammar($g)
      Write-DebugLog 'GRAMMAR: math'
    } catch {
      Write-DebugLog "GRAMMAR fallback: $($_.Exception.Message)"
      try {
        $dict = New-Object System.Speech.Recognition.DictationGrammar
        $engine.LoadGrammar($dict)
      } catch { }
    }
    $engine.InitialSilenceTimeout = [TimeSpan]::FromSeconds($seconds)
    $engine.BabbleTimeout = [TimeSpan]::FromSeconds($seconds)
    $engine.EndSilenceTimeout = [TimeSpan]::FromMilliseconds(800)
    $result = $engine.Recognize([TimeSpan]::FromSeconds($seconds))
    $engine.Dispose()
    if ($null -ne $result) { return $result.Text }
    return $null
  } catch {
    if (-not $script:lastVoiceError) { $script:lastVoiceError = $_.Exception.Message }
    Write-DebugLog "LISTEN ERR: $($_.Exception.Message)"
    return $null
  }
}

function CalcSelectionSpeak {
  try {
    $script:notify.BalloonTipTitle = $AppName
    $script:notify.BalloonTipText = "Listening for 5 seconds... Say an expression (UK/EN)."
    $script:notify.ShowBalloonTip(1500)
    Show-MessagePopup $AppName 'Listening for 5 seconds... say an expression (Ukrainian / English).' 2000

    $heard = Listen-Expression 5
    Write-DebugLog "HEARD: $heard"
    if ($null -eq $heard -or $heard.Trim().Length -eq 0) {
      $detail = if ($script:lastVoiceError) { ' ' + $script:lastVoiceError } else { '' }
      Notify-Error 'voice' ("Did not hear anything. Say e.g. two plus two.$detail")
      return
    }

    $expr = Normalize-SpokenMath $heard
    Write-DebugLog "EXPR: $expr"
    $result = Eval-Expression $expr
    Write-DebugLog "RESULT: $result"
    if ($null -ne $result) {
      Reset-ErrorNotice 'voice'
      Show-Result $expr $result
      $toSpeak = $result.Replace('-', ' minus ')
      Speak-Text $toSpeak
    } else {
      Notify-Error 'voice' "Heard: $heard - could not calculate. Try: '12 plus 5'."
    }
  } catch {
    Write-DebugLog "VOICE ERR: $($_.Exception.Message)"
    Notify-Error 'voice' "Voice input error. Check microphone/permissions."
  }
}

# hidden top-level window / message pump
try {
  $form = New-Object HotkeyForm
  $form.StartPosition = 'Manual'
  $form.Location = New-Object System.Drawing.Point(-32000, -30000)
  $form.Size = New-Object System.Drawing.Size(1, 1)
  $form.Opacity = 0
  $form.ShowInTaskbar = $false
  $form.Show()
  $null = [System.Windows.Forms.Application]::DoEvents()

  $ok1 = $form.Register(1, 0x0001, 0x43)                    # Alt+C
  $ok2 = $form.Register(2, (0x0001 -bor 0x0004), 0x43)     # Alt+Shift+C
  $ok3 = $form.Register(3, (0x0001 -bor 0x0002), 0x43)     # Alt+Ctrl+C
  $script:pollFallback = -not ($ok1 -and $ok2 -and $ok3)
  Write-DebugLog "START register=$ok1,$ok2,$ok3 fallback=$($script:pollFallback)"

  $script:lastFire = [DateTime]::MinValue
  $script:hkPrev1 = $false
  $script:hkPrev2 = $false
  $script:hkPrev3 = $false
  $script:hkBusy = $false

  function Get-Key([int]$vk) { [HotkeyForm]::GetKey($vk) }

  $pollTimer = New-Object System.Windows.Forms.Timer
  $pollTimer.Interval = 80
  $pollTimer.Add_Tick({
    if ($script:hkBusy) { return }
    $id = [HotkeyForm]::LastHotkey
    [HotkeyForm]::LastHotkey = 0

    if ($id -eq 0 -and $script:pollFallback) {
      $alt = Get-Key 0x12
      $ctrl = Get-Key 0x11
      $shift = Get-Key 0x10
      $c = Get-Key 0x43
      $n1 = $alt -and $c -and -not $ctrl -and -not $shift
      $n2 = $alt -and $shift -and $c -and -not $ctrl
      $n3 = $alt -and $ctrl -and $c -and -not $shift
      if ($n1 -and -not $script:hkPrev1) { $id = 1 }
      elseif ($n2 -and -not $script:hkPrev2) { $id = 2 }
      elseif ($n3 -and -not $script:hkPrev3) { $id = 3 }
      $script:hkPrev1 = $n1
      $script:hkPrev2 = $n2
      $script:hkPrev3 = $n3
    } else {
      $script:hkPrev1 = $false
      $script:hkPrev2 = $false
      $script:hkPrev3 = $false
    }

    if ($id -eq 0) { return }
    $now = Get-Date
    if (($now - $script:lastFire).TotalMilliseconds -lt 350) { return }
    $script:lastFire = $now
    Write-DebugLog "HOTKEY id=$id"

    $script:hkBusy = $true
    try {
      if ($id -eq 1) { Open-Calc }
      elseif ($id -eq 2) { Calc-ScreenRegion }
      elseif ($id -eq 3) { CalcSelectionSpeak }
    } catch { Write-DebugLog "HOTKEY ERR: $($_.Exception.Message)" }
    finally { $script:hkBusy = $false }
  })
  $pollTimer.Start()

  # tray icon
  $notify = New-Object System.Windows.Forms.NotifyIcon
  $script:notify = $notify
  $notify.Icon = [System.Drawing.SystemIcons]::Application
  $notify.Text = 'Simply Calc (Alt+C)'
  $notify.Visible = $true

  $menu = New-Object System.Windows.Forms.ContextMenuStrip
  $null = $menu.Items.Add('Open calculator (Alt+C)').Add_Click({ Open-Calc })
  $null = $menu.Items.Add('Calculate from screen (Alt+Shift+C)').Add_Click({ Calc-ScreenRegion })
  $null = $menu.Items.Add('Voice calculate (Alt+Ctrl+C)').Add_Click({ CalcSelectionSpeak })
  $null = $menu.Items.Add('-')

  $autorunEnabled = $false
  $v = (Get-ItemProperty -Path $runKey -Name $runValue -ErrorAction SilentlyContinue).$runValue
  if ($v) { $autorunEnabled = $true }
  $itemAuto = New-Object System.Windows.Forms.ToolStripMenuItem('Autorun with Windows')
  $itemAuto.Checked = $autorunEnabled
  $script:autorunEnabled = $autorunEnabled
  $itemAuto.Add_Click({
    $script:autorunEnabled = -not $script:autorunEnabled
    Set-Autorun $script:autorunEnabled
    $itemAuto.Checked = $script:autorunEnabled
    $notify.BalloonTipTitle = $AppName
    $notify.BalloonTipText = if ($script:autorunEnabled) { 'Autorun enabled' } else { 'Autorun disabled' }
    $notify.ShowBalloonTip(1000)
  })
  $null = $menu.Items.Add($itemAuto)
  $null = $menu.Items.Add('-')
  $null = $menu.Items.Add('Exit').Add_Click({
    $notify.Visible = $false
    $pollTimer.Stop()
    $form.Unregister(1); $form.Unregister(2); $form.Unregister(3)
    $form.Close()
    [System.Windows.Forms.Application]::ExitThread()
  })
  $notify.ContextMenuStrip = $menu
  $notify.Add_DoubleClick({ Open-Calc })

  $msg = "Running in tray. Alt+C open, Alt+Shift+C screen calc, Alt+Ctrl+C voice."
  if ($script:pollFallback) { $msg = "Running in tray (some hotkeys use polling fallback)." }
  $notify.BalloonTipTitle = $AppName
  $notify.BalloonTipText = $msg
  $notify.ShowBalloonTip(2200)

  [System.Windows.Forms.Application]::Run()
  Write-DebugLog 'EXIT'
} catch {
  Write-DebugLog "FATAL: $($_.Exception.ToString())"
}
finally {
  try { $global:trayMutex.ReleaseMutex() | Out-Null } catch {}
}
