# ============================================================================
# UpdateWebService.ps1 - publica as DLLs do fix nos servidores de webservice.
#
# Fluxo por servidor: backup -> IISRESET /STOP -> copia -> IISRESET /START -> confere.
#
# Diferencas em relacao ao UpdateWebService.ps1 do build oficial:
#   1. Aponta para SRVWSKPL04/05/06. O do build oficial aponta para 01/02/03,
#      que NAO EXISTEM MAIS (sem ping, sem share) - conferido em 09/10/2026.
#   2. Copia so o que esta em wsUnificado\bin desta pasta (hotfix cirurgico),
#      nao o conjunto inteiro de DLLs e .asmx.
#   3. Faz backup do arquivo atual antes de trocar.
#   4. Confere o hash depois e avisa se algum servidor nao ficou igual.
#
# Pre-requisito: as DLLs do fix precisam ter o MESMO AssemblyVersion das que
# estao no ar (50.106.139.0 na R139), senao o binding das demais quebra.
# ============================================================================

$ErrorActionPreference = 'Continue'

$origem    = "F:\buildProcess\Fix_V50B0106R0139\wsUnificado\bin"
$servidores = @('SRVWSKPL04', 'SRVWSKPL05', 'SRVWSKPL06')
$carimbo   = Get-Date -Format 'yyyyMMdd_HHmmss'

# ----------------------------------------------------------------- validacao
if (-not (Test-Path $origem)) { Write-Error "Pasta de origem nao encontrada: $origem"; exit 1 }
$arquivos = Get-ChildItem $origem -Filter *.dll
if ($arquivos.Count -eq 0) { Write-Error "Nenhuma DLL em $origem"; exit 1 }

Write-Host "Arquivos a publicar:" -ForegroundColor Cyan
foreach ($a in $arquivos) {
    $v = [System.Reflection.AssemblyName]::GetAssemblyName($a.FullName).Version
    $h = (Get-FileHash $a.FullName -Algorithm MD5).Hash
    Write-Host ("  {0}  {1} bytes  AssemblyVersion={2}  MD5={3}" -f $a.Name, $a.Length, $v, $h)
}
Write-Host ""

$erros = @()

foreach ($srv in $servidores) {
    Write-Host "==================================================" -ForegroundColor Cyan
    Write-Host " $srv" -ForegroundColor Cyan
    Write-Host "=================================================="

    $destino = "\\$srv\c$\wsUnificado\bin"
    if (-not (Test-Path $destino)) {
        Write-Warning "[$srv] destino inacessivel: $destino - PULANDO"
        $erros += "$srv (destino inacessivel)"
        continue
    }

    # --- backup do que esta no ar ---
    foreach ($a in $arquivos) {
        $atual = Join-Path $destino $a.Name
        if (Test-Path $atual) {
            $bk = "$atual.bak_$carimbo"
            try {
                Copy-Item $atual $bk -Force -ErrorAction Stop
                Write-Host ("[{0}]   backup: {1}" -f $srv, (Split-Path $bk -Leaf)) -ForegroundColor DarkGray
            } catch {
                Write-Warning "[$srv] falhou o backup de $($a.Name): $_"
                $erros += "$srv (backup de $($a.Name))"
                continue
            }
        }
    }

    # --- para o IIS ---
    Write-Host "[$srv] IISRESET /STOP ..." -ForegroundColor Yellow
    try { Invoke-Command -ComputerName $srv -ScriptBlock { IISRESET /STOP } -ErrorAction Stop | Out-Null }
    catch { Write-Warning "[$srv] falha no IISRESET /STOP: $_"; $erros += "$srv (stop)"; continue }

    # --- copia ---
    $copiou = $true
    foreach ($a in $arquivos) {
        try {
            Copy-Item $a.FullName $destino -Force -ErrorAction Stop
            Write-Host ("[{0}]   copiado: {1}" -f $srv, $a.Name) -ForegroundColor Green
        } catch {
            Write-Warning "[$srv] falha ao copiar $($a.Name): $_"
            $copiou = $false
        }
    }
    if (-not $copiou) { $erros += "$srv (copia)" }

    # --- sobe o IIS de novo, mesmo se a copia falhou: nao deixar servidor parado ---
    Write-Host "[$srv] IISRESET /START ..." -ForegroundColor Yellow
    try { Invoke-Command -ComputerName $srv -ScriptBlock { IISRESET /START } -ErrorAction Stop | Out-Null }
    catch { Write-Warning "[$srv] FALHA NO IISRESET /START - servidor pode estar parado: $_"; $erros += "$srv (START - VERIFICAR)" }

    # --- confere ---
    foreach ($a in $arquivos) {
        $atual = Join-Path $destino $a.Name
        $ho = (Get-FileHash $a.FullName -Algorithm MD5).Hash
        $hd = if (Test-Path $atual) { (Get-FileHash $atual -Algorithm MD5).Hash } else { $null }
        if ($hd -eq $ho) { Write-Host ("[{0}]   OK {1}" -f $srv, $a.Name) -ForegroundColor Green }
        else {
            Write-Warning "[$srv] $($a.Name) NAO conferiu (destino=$hd)"
            $erros += "$srv ($($a.Name) divergente)"
        }
    }
    Write-Host ""
}

# ----------------------------------------------------------------- resumo
Write-Host "==================================================" -ForegroundColor Cyan
if ($erros.Count -eq 0) {
    Write-Host " TODOS OS SERVIDORES ATUALIZADOS E CONFERIDOS" -ForegroundColor Green
} else {
    Write-Host " OCORRENCIAS:" -ForegroundColor Red
    $erros | Sort-Object -Unique | ForEach-Object { Write-Host "   - $_" -ForegroundColor Red }
}
Write-Host "=================================================="
Write-Host ""
Write-Host "Backups ficaram como *.bak_$carimbo na pasta bin de cada servidor." -ForegroundColor DarkGray
Write-Host "Teste funcional (DEVOPS-101326): chamar PrecosDisponiveis em" -ForegroundColor DarkGray
Write-Host "http://ws.ocikpl.onclick.com.br/AbacosWSplataforma.asmx com a chave da interface 33" -ForegroundColor DarkGray
Write-Host "da CAFE STORE - deve devolver o preco do produto 2446, nao o erro 300001." -ForegroundColor DarkGray
