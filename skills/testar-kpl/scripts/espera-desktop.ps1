# Espera o desktop (RDP compartilhado) voltar a ser capturavel - rodar em BACKGROUND quando a GUI falhar com
# "Acesso negado" (SendKeys) ou "Identificador invalido" (CopyFromScreen): sessao bloqueada/desconectada.
# Termina quando 2 capturas seguidas (5 s de intervalo) funcionam. Nunca clicar as cegas enquanto isso.
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
$t0 = Get-Date
while ($true) {
  try {
    $b = New-Object System.Drawing.Bitmap 50, 50
    $g = [System.Drawing.Graphics]::FromImage($b); $g.CopyFromScreen(0, 0, 0, 0, $b.Size); $g.Dispose(); $b.Dispose()
    # confirmar 2x seguidas com 5s de intervalo (desktop estavel)
    Start-Sleep -Seconds 5
    $b = New-Object System.Drawing.Bitmap 50, 50
    $g = [System.Drawing.Graphics]::FromImage($b); $g.CopyFromScreen(0, 0, 0, 0, $b.Size); $g.Dispose(); $b.Dispose()
    "desktop disponivel apos $([int]((Get-Date)-$t0).TotalSeconds)s"; break
  } catch { Start-Sleep -Seconds 10 }
}
