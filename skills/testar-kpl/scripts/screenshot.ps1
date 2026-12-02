# Captura a tela inteira (ou a janela em primeiro plano) em PNG para o Claude ler
param(
  [Parameter(Mandatory=$true)][string]$OutFile,
  [switch]$ActiveWindow
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

if ($ActiveWindow) {
  Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Win32SS {
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  public struct RECT { public int Left, Top, Right, Bottom; }
}
"@ -ErrorAction SilentlyContinue
  $h = [Win32SS]::GetForegroundWindow()
  $r = New-Object Win32SS+RECT
  [Win32SS]::GetWindowRect($h, [ref]$r) | Out-Null
  $bounds = New-Object System.Drawing.Rectangle($r.Left, $r.Top, ($r.Right - $r.Left), ($r.Bottom - $r.Top))
} else {
  $bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
}

$bmp = New-Object System.Drawing.Bitmap($bounds.Width, $bounds.Height)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($bounds.Location, [System.Drawing.Point]::Empty, $bounds.Size)
$g.Dispose()
$dir = Split-Path $OutFile -Parent
if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Force $dir | Out-Null }
$bmp.Save($OutFile, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host "screenshot: $OutFile ($($bounds.Width)x$($bounds.Height))"
