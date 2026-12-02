# Verificacao INDEPENDENTE do deploy do Abacos.exe.
# Nao confia no resumo do Copy_abacos.ps1: le a lista de clientes do proprio script,
# calcula o MD5 de cada destino e compara com o do arquivo fonte.
# Trata exe em uso (le por stream compartilhado), como o script de deploy faz.

$scriptDeploy = "F:\buildProcess\Fix_V50B0106R0139\Copy_abacos.ps1"
$sourcePath   = "F:\buildProcess\Fix_V50B0106R0139\Abacos\Abacos.exe"

$sourceHash = (Get-FileHash -Path $sourcePath -Algorithm MD5).Hash
$sourceLen  = (Get-Item $sourcePath).Length
Write-Output "fonte: $sourcePath"
Write-Output "       $sourceLen bytes  MD5=$sourceHash"
Write-Output ""

# Extrai a lista de clientes do bloco $clients = @( ... ) do script de deploy
$texto = Get-Content $scriptDeploy -Raw
$m = [regex]::Match($texto, '\$clients\s*=\s*@\((?<corpo>[\s\S]*?)\n\)')
if (-not $m.Success) { Write-Error "nao consegui ler a lista de clientes"; exit 1 }
$clients = [regex]::Matches($m.Groups['corpo'].Value, '"([^"]+)"') | ForEach-Object { $_.Groups[1].Value }
Write-Output ("clientes na lista: {0}" -f $clients.Count)
Write-Output ""

$ok = @(); $dif = @(); $ausente = @(); $ilegivel = @()

foreach ($c in $clients) {
    $f = "\\srvfskpl\App\$c\Abacos\Aplicacao\Abacos.exe"
    if (-not (Test-Path $f)) { $ausente += $c; continue }
    $h = $null
    try { $h = (Get-FileHash -Path $f -Algorithm MD5).Hash }
    catch {
        try {
            $st = [System.IO.File]::Open($f,[System.IO.FileMode]::Open,[System.IO.FileAccess]::Read,[System.IO.FileShare]::ReadWrite)
            $md5 = [System.Security.Cryptography.MD5]::Create()
            $h = ([BitConverter]::ToString($md5.ComputeHash($st)) -replace '-','')
            $st.Close(); $st.Dispose(); $md5.Dispose()
        } catch { $ilegivel += $c; continue }
    }
    if ($h -eq $sourceHash) { $ok += $c }
    else { $dif += [PSCustomObject]@{ Cliente=$c; Hash=$h; Tamanho=(Get-Item $f).Length; Data=(Get-Item $f).LastWriteTime } }
}

Write-Output "=============================================="
Write-Output (" CONFERIDOS COM O HASH DA FONTE : {0}" -f $ok.Count)
Write-Output (" AINDA DIFERENTES               : {0}" -f $dif.Count)
Write-Output (" DIRETORIO/ARQUIVO AUSENTE      : {0}" -f $ausente.Count)
Write-Output (" NAO FOI POSSIVEL LER           : {0}" -f $ilegivel.Count)
Write-Output "=============================================="

if ($dif.Count -gt 0) {
    Write-Output ""
    Write-Output "--- AINDA DIFERENTES (nao trocaram) ---"
    $dif | Format-Table -AutoSize
}
if ($ausente.Count -gt 0) {
    Write-Output ""
    Write-Output ("--- AUSENTES: {0}" -f ($ausente -join ', '))
}
if ($ilegivel.Count -gt 0) {
    Write-Output ""
    Write-Output ("--- ILEGIVEIS: {0}" -f ($ilegivel -join ', '))
}
if ($dif.Count -eq 0 -and $ausente.Count -eq 0 -and $ilegivel.Count -eq 0) {
    Write-Output ""
    Write-Output "TODOS OS CLIENTES ESTAO COM O EXE NOVO."
}
