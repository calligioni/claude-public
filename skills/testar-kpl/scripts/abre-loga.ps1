# Inicia o Abacos.exe do staging, aguarda a janela de login e preenche as credenciais
param(
  [Parameter(Mandatory=$true)][string]$ExeDir,
  [string]$Login = 'KPL.ROOT',
  [Parameter(Mandatory=$true)][string]$Senha,
  [string]$Screenshot,
  [int]$TimeoutSec = 90
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms

$exe = Join-Path $ExeDir 'Abacos.exe'
if (-not (Test-Path $exe)) { throw "Abacos.exe nao encontrado em $ExeDir" }

$proc = Start-Process -FilePath $exe -WorkingDirectory $ExeDir -PassThru
Write-Host "processo iniciado: pid=$($proc.Id)"

# aguardar uma janela principal (login) do processo
$deadline = (Get-Date).AddSeconds($TimeoutSec)
$hwnd = [IntPtr]::Zero
while ((Get-Date) -lt $deadline) {
  Start-Sleep -Seconds 2
  $proc.Refresh()
  if ($proc.HasExited) { throw "processo encerrou antes do login (exit=$($proc.ExitCode))" }
  if ($proc.MainWindowHandle -ne [IntPtr]::Zero) { $hwnd = $proc.MainWindowHandle; break }
}
if ($hwnd -eq [IntPtr]::Zero) { Write-Warning "janela nao detectada em $TimeoutSec s - siga com screenshot manual" }
else { Write-Host "janela: '$($proc.MainWindowTitle)'" }

Start-Sleep -Seconds 2
$wsh = New-Object -ComObject WScript.Shell
$wsh.AppActivate($proc.Id) | Out-Null
Start-Sleep -Milliseconds 500

# login e senha (campos do TFrmIntLogin: edtLogin -> TAB -> edtPassword -> ENTER)
# O login lembra o ultimo usuario (ex.: "ADRIANO" ja preenchido): sem selecionar o conteudo antes, o texto e
# concatenado e da "Senha incorreta". {HOME}+{END} seleciona tudo no TEdit (Ctrl+A nao funciona no Delphi 5).
[System.Windows.Forms.SendKeys]::SendWait('{HOME}+{END}')
[System.Windows.Forms.SendKeys]::SendWait($Login)
Start-Sleep -Milliseconds 300
[System.Windows.Forms.SendKeys]::SendWait('{TAB}')
Start-Sleep -Milliseconds 300
[System.Windows.Forms.SendKeys]::SendWait('{HOME}+{END}')
[System.Windows.Forms.SendKeys]::SendWait($Senha)
Start-Sleep -Milliseconds 300
[System.Windows.Forms.SendKeys]::SendWait('{ENTER}')
Write-Host "credenciais enviadas ($Login)"

Start-Sleep -Seconds 5

# Snap: ocupar a metade ESQUERDA da tela (pedido do usuario 01/09/2026)
Add-Type -Name Win32Snap -Namespace KplTest -MemberDefinition @"
[DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr hWnd, int X, int Y, int nWidth, int nHeight, bool bRepaint);
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
"@
$proc.Refresh()
if ($proc.MainWindowHandle -ne [IntPtr]::Zero) {
  $scrW = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds.Width
  $scrH = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea.Height
  [KplTest.Win32Snap]::ShowWindow($proc.MainWindowHandle, 1) | Out-Null   # SW_NORMAL (sai do maximizado)
  [KplTest.Win32Snap]::MoveWindow($proc.MainWindowHandle, 0, 0, [int]($scrW/2), $scrH, $true) | Out-Null
  Write-Host "janela posicionada na metade esquerda ($([int]($scrW/2))x$scrH)"
}

if ($Screenshot) {
  & (Join-Path $PSScriptRoot 'screenshot.ps1') -OutFile $Screenshot
}
Write-Output $proc.Id

