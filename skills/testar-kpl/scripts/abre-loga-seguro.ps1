# Abre o ABACOS.exe do staging e faz login SO depois de confirmar que a janela em primeiro plano
# e' do processo que ESTE script iniciou. Se nao conseguir o foco, ABORTA sem digitar nada.
#
# Motivo: o abre-loga.ps1 da skill manda login/senha assim que o processo sobe. Se o Abacos ainda
# nao tem janela (ou se outro app rouba o foco), as credenciais caem na janela de outra pessoa.
# Aconteceu em 06/10/2026: a senha diaria foi parar dentro de um arquivo aberto no Notepad++ do usuario.
param(
  [Parameter(Mandatory=$true)][string]$ExeDir,
  [string]$Login = 'KPL.ROOT',
  [Parameter(Mandatory=$true)][string]$Senha,
  [int]$TimeoutSec = 120
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System;using System.Runtime.InteropServices;
public class Fg2 {
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern int GetWindowThreadProcessId(IntPtr h, out int p);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
}
"@
function Fg-Pid { $h=[Fg2]::GetForegroundWindow(); $p=0; [void][Fg2]::GetWindowThreadProcessId($h,[ref]$p); return $p }

$exe = Join-Path $ExeDir 'Abacos.exe'
if (-not (Test-Path $exe)) { throw "Abacos.exe nao encontrado em $ExeDir" }

$proc = Start-Process -FilePath $exe -WorkingDirectory $ExeDir -PassThru
Write-Host "processo iniciado: pid=$($proc.Id)"

# 1) esperar a janela de login EXISTIR
$deadline = (Get-Date).AddSeconds($TimeoutSec)
$hwnd = [IntPtr]::Zero
while ((Get-Date) -lt $deadline) {
  Start-Sleep -Milliseconds 700
  $proc.Refresh()
  if ($proc.HasExited) { throw "o processo encerrou antes do login (exit=$($proc.ExitCode))" }
  if ($proc.MainWindowHandle -ne [IntPtr]::Zero) { $hwnd = $proc.MainWindowHandle; break }
}
if ($hwnd -eq [IntPtr]::Zero) { Stop-Process -Id $proc.Id -Force; throw "janela de login nao apareceu em $TimeoutSec s - processo encerrado, nada foi digitado" }
Write-Host "janela de login detectada"

# 2) trazer para frente e CONFERIR que o primeiro plano e' mesmo o meu processo
$ok = $false
for ($i = 1; $i -le 15; $i++) {
  [void][Fg2]::ShowWindow($hwnd, 9)
  [void][Fg2]::SetForegroundWindow($hwnd)
  Start-Sleep -Milliseconds 500
  if ((Fg-Pid) -eq $proc.Id) { $ok = $true; break }
  Write-Host ("  tentativa " + $i + ": primeiro plano ainda e' do pid " + (Fg-Pid))
  Start-Sleep -Seconds 2
}
if (-not $ok) {
  Stop-Process -Id $proc.Id -Force
  throw "ABORTADO: nao consegui o primeiro plano para o pid $($proc.Id). NADA foi digitado; o Abacos foi encerrado."
}

# 3) agora sim, as credenciais
[System.Windows.Forms.SendKeys]::SendWait("$Login{TAB}$Senha{ENTER}")
Write-Host "credenciais enviadas com o foco confirmado no pid $($proc.Id)"
Start-Sleep -Seconds 6
if ((Fg-Pid) -ne $proc.Id) { Write-Warning "o foco saiu do Abacos logo apos o login - conferir a tela antes de seguir" }
$proc.Id
