# Executa uma sequencia de acoes numa UNICA ativacao, focando a janela (inclusive modal) pelo titulo.
# Uso: gui-seq.ps1 -ProcId <pid> -Titulo 'Nota de entrada' -Passos 'c:1698,528','w:600','k:{DOWN}','dc:100,200','s:arquivo.png'
#   c:x,y clique | dc:x,y duplo clique | k:teclas (SendKeys) | w:ms espera | s:screenshot (tela inteira)
# Por que numa unica ativacao: reativar a janela entre dois passos fecha dropdown/menu aberto (combo lookup,
# menu Inserir). O clique passa o mouse por perto antes (hover) - abas TdxPageControl ignoram clique instantaneo.
# Dialogo sem titulo (#32770: mensagens de erro, 'Salvar Saida de Impressao como') -> use dlg.ps1.
param([int]$ProcId, [string]$Titulo, [string[]]$Passos)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @"
using System; using System.Runtime.InteropServices; using System.Text;
public class GS { public delegate bool EP(IntPtr h, IntPtr l);
[DllImport("user32.dll")] static extern bool EnumWindows(EP f, IntPtr l);
[DllImport("user32.dll")] static extern int GetWindowThreadProcessId(IntPtr h, out int p);
[DllImport("user32.dll")] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
[DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
[DllImport("user32.dll")] public static extern void keybd_event(byte b, byte s, int f, int e);
[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
[DllImport("user32.dll")] public static extern void mouse_event(int f, int x, int y, int d, int e);
public static IntPtr Find(int pid, string t){ IntPtr r=IntPtr.Zero; EnumWindows((h,l)=>{ int p; GetWindowThreadProcessId(h,out p); var sb=new StringBuilder(256); GetWindowText(h,sb,256); if(p==pid && IsWindowVisible(h) && sb.ToString().StartsWith(t)) { r=h; return false; } return true;},IntPtr.Zero); return r; } }
"@
$h = [GS]::Find($ProcId, $Titulo)
if ($h -eq [IntPtr]::Zero) { throw "janela '$Titulo' do pid $ProcId nao encontrada" }
[GS]::keybd_event(0x12,0,0,0); [GS]::SetForegroundWindow($h) | Out-Null; [GS]::keybd_event(0x12,0,2,0)
Start-Sleep -Milliseconds 400
if ([GS]::GetForegroundWindow() -ne $h) { Write-Warning "foreground nao e a janela alvo" }
function Clique($x, $y, $dbl) { [GS]::SetCursorPos($x - 12, $y + 4) | Out-Null; Start-Sleep -Milliseconds 250; [GS]::SetCursorPos($x, $y) | Out-Null; Start-Sleep -Milliseconds 350; $n = if ($dbl) {2} else {1}; for ($i=0; $i -lt $n; $i++) { [GS]::mouse_event(2,0,0,0,0); Start-Sleep -Milliseconds 120; [GS]::mouse_event(4,0,0,0,0); Start-Sleep -Milliseconds 80 } }
foreach ($p in $Passos) {
  $tipo, $arg = $p -split ':', 2
  switch ($tipo) {
    'c'  { $xy = $arg -split ','; Clique ([int]$xy[0]) ([int]$xy[1]) $false; Start-Sleep -Milliseconds 300 }
    'dc' { $xy = $arg -split ','; Clique ([int]$xy[0]) ([int]$xy[1]) $true;  Start-Sleep -Milliseconds 300 }
    'k'  { [System.Windows.Forms.SendKeys]::SendWait($arg); Start-Sleep -Milliseconds 300 }
    'w'  { Start-Sleep -Milliseconds ([int]$arg) }
    's'  { $sb = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds; $b = New-Object Drawing.Bitmap $sb.Width,$sb.Height; $g=[Drawing.Graphics]::FromImage($b); $g.CopyFromScreen(0,0,0,0,$b.Size); $b.Save($arg); $g.Dispose(); $b.Dispose(); "screenshot: $arg" }
  }
}
"ok"
