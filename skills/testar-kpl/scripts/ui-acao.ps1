# Acoes de UI: ativar janela (por PID ou titulo), enviar teclas (SendKeys) e clicar por coordenada.
# SEGURANCA: com -ActivatePid, so age se o processo alvo estiver em primeiro plano (evita digitar em outra janela).
# Ex.: ui-acao.ps1 -ActivatePid 1234 -Keys 'texto{ENTER}'
#      ui-acao.ps1 -ActivatePid 1234 -Click 100,200
param(
  [int]$ActivatePid,
  [string]$Activate,
  [string]$Keys,
  [int[]]$Click,
  [switch]$Double,
  [switch]$Right,
  [int]$DelayMs = 300
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Win32UI {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint data, UIntPtr extra);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll", CharSet=CharSet.Auto)] public static extern IntPtr FindWindow(string cls, string title);
  public const uint LEFTDOWN=0x02, LEFTUP=0x04, RIGHTDOWN=0x08, RIGHTUP=0x10;
}
"@ -ErrorAction SilentlyContinue

function Get-ForegroundPid {
  $h = [Win32UI]::GetForegroundWindow()
  $fpid = [uint32]0
  [Win32UI]::GetWindowThreadProcessId($h, [ref]$fpid) | Out-Null
  return [int]$fpid
}

$wsh = New-Object -ComObject WScript.Shell

if ($ActivatePid) {
  $ok = $false
  for ($t = 1; $t -le 5; $t++) {
    try { $wsh.AppActivate($ActivatePid) | Out-Null } catch {}
    Start-Sleep -Milliseconds 400
    if ((Get-ForegroundPid) -eq $ActivatePid) { $ok = $true; break }
  }
  if (-not $ok) { throw "ABORTADO: processo $ActivatePid nao esta em primeiro plano (foreground pid=$(Get-ForegroundPid)) - nada foi enviado" }
} elseif ($Activate) {
  $h = [Win32UI]::FindWindow($null, $Activate)
  if ($h -ne [IntPtr]::Zero) { [Win32UI]::SetForegroundWindow($h) | Out-Null }
  elseif (-not $wsh.AppActivate($Activate)) { throw "ABORTADO: janela '$Activate' nao encontrada - nada foi enviado" }
  Start-Sleep -Milliseconds $DelayMs
}

if ($Click -and $Click.Count -ge 2) {
  [Win32UI]::SetCursorPos($Click[0], $Click[1]) | Out-Null
  Start-Sleep -Milliseconds 150
  if ($Right) {
    [Win32UI]::mouse_event([Win32UI]::RIGHTDOWN,0,0,0,[UIntPtr]::Zero); [Win32UI]::mouse_event([Win32UI]::RIGHTUP,0,0,0,[UIntPtr]::Zero)
  } else {
    [Win32UI]::mouse_event([Win32UI]::LEFTDOWN,0,0,0,[UIntPtr]::Zero); [Win32UI]::mouse_event([Win32UI]::LEFTUP,0,0,0,[UIntPtr]::Zero)
    if ($Double) {
      Start-Sleep -Milliseconds 80
      [Win32UI]::mouse_event([Win32UI]::LEFTDOWN,0,0,0,[UIntPtr]::Zero); [Win32UI]::mouse_event([Win32UI]::LEFTUP,0,0,0,[UIntPtr]::Zero)
    }
  }
  if ($ActivatePid -and ((Get-ForegroundPid) -ne $ActivatePid)) { Write-Warning "apos o clique o foreground mudou (pid=$(Get-ForegroundPid))" }
  Write-Host "click ($($Click[0]),$($Click[1]))$(if($Double){' double'})$(if($Right){' right'})"
  Start-Sleep -Milliseconds $DelayMs
}

if ($Keys) {
  if ($ActivatePid -and ((Get-ForegroundPid) -ne $ActivatePid)) { throw "ABORTADO antes das teclas: processo $ActivatePid perdeu o primeiro plano" }
  [System.Windows.Forms.SendKeys]::SendWait($Keys)
  Write-Host "keys enviadas"
  Start-Sleep -Milliseconds $DelayMs
}
