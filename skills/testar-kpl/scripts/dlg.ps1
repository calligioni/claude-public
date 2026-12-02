# Lista/captura/confirma dialogos (#32770) de um processo - inclusive os sem titulo que o gui-seq nao acha.
# Uso: dlg.ps1 -ProcId <pid> [-Shot arquivo.png] [-Keys '{ENTER}']
param([int]$ProcId, [string]$Shot, [string]$Keys)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @"
using System; using System.Runtime.InteropServices; using System.Text; using System.Collections.Generic;
public class DL { public delegate bool EP(IntPtr h, IntPtr l);
[DllImport("user32.dll")] static extern bool EnumWindows(EP f, IntPtr l);
[DllImport("user32.dll")] static extern int GetWindowThreadProcessId(IntPtr h, out int p);
[DllImport("user32.dll")] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
[DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
[DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
public struct RECT { public int L,T,R,B; }
public static List<IntPtr> Dialogs(int pid){ var r=new List<IntPtr>(); EnumWindows((h,l)=>{int p; GetWindowThreadProcessId(h,out p); var c=new StringBuilder(64); GetClassName(h,c,64); if(p==pid && IsWindowVisible(h) && c.ToString()=="#32770") r.Add(h); return true;}, IntPtr.Zero); return r; } }
"@
$ds = [DL]::Dialogs($ProcId)
"dialogos: $($ds.Count)"
foreach ($h in $ds) {
  $r = New-Object DL+RECT; [void][DL]::GetWindowRect($h, [ref]$r)
  [void][DL]::BringWindowToTop($h); [void][DL]::SetForegroundWindow($h); Start-Sleep -Milliseconds 500
  if ($Shot) {
    $w = $r.R - $r.L; $hh = $r.B - $r.T
    $b = New-Object System.Drawing.Bitmap $w, $hh; $g = [System.Drawing.Graphics]::FromImage($b)
    $g.CopyFromScreen($r.L, $r.T, 0, 0, $b.Size); $b.Save($Shot); $g.Dispose(); $b.Dispose(); "captura: $Shot"
  }
  if ($Keys) { [System.Windows.Forms.SendKeys]::SendWait($Keys); "teclas enviadas: $Keys" }
  break
}
