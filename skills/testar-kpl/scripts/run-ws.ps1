# Hospeda o wsUnificado localmente com IIS Express e faz smoke test
# -Stop encerra. -Soap invoca um metodo (POST SOAP 1.1) e imprime a resposta.
param(
  [string]$Stage,                 # pasta wsUnificado montada pelo build-ws
  [int]$Port = 8088,
  [switch]$Stop,
  [string]$Soap,                  # nome do metodo, ex.: ClientesFornecedoresDisponiveis
  [string]$Asmx = 'AbacosWSERP.asmx',
  [string]$Ns = 'http://www.kplsolucoes.com.br/ABACOSWebService',   # namespace dos WS do KPL (nao e tempuri)
  [string]$BodyXml                # conteudo interno do metodo, ex.: '<ChaveIdentificacao>GUID</ChaveIdentificacao>'
)
$ErrorActionPreference = 'Stop'

if ($Stop) {
  $p = Get-Process iisexpress -ErrorAction SilentlyContinue
  if ($p) { $p | Stop-Process -Force -Confirm:$false; Write-Host "iisexpress encerrado" } else { Write-Host "iisexpress nao esta em execucao" }
  return
}

if ($Soap) {
  $envelope = @"
<?xml version="1.0" encoding="utf-8"?>
<soap:Envelope xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xsd="http://www.w3.org/2001/XMLSchema" xmlns:soap="http://schemas.xmlsoap.org/soap/envelope/">
  <soap:Body>
    <$Soap xmlns="$Ns">
      $BodyXml
    </$Soap>
  </soap:Body>
</soap:Envelope>
"@
  $r = Invoke-WebRequest -Uri "http://localhost:$Port/$Asmx" -Method Post -ContentType 'text/xml; charset=utf-8' -Headers @{ SOAPAction = "`"$Ns/$Soap`"" } -Body $envelope -UseBasicParsing
  Write-Host "HTTP $($r.StatusCode)"
  Write-Output $r.Content
  return
}

if (-not $Stage) { throw "-Stage obrigatorio para iniciar" }
$iis = 'C:\Program Files\IIS Express\iisexpress.exe'
if (-not (Test-Path $iis)) { $iis = 'C:\Program Files (x86)\IIS Express\iisexpress.exe' }
$proc = Start-Process -FilePath $iis -ArgumentList "/path:`"$Stage`"","/port:$Port","/clr:v4.0" -PassThru -WindowStyle Minimized
Start-Sleep -Seconds 4
$proc.Refresh()
if ($proc.HasExited) { throw "iisexpress encerrou (exit=$($proc.ExitCode))" }
try {
  $r = Invoke-WebRequest -Uri "http://localhost:$Port/AbacosWSERP.asmx?WSDL" -UseBasicParsing -TimeoutSec 30
  Write-Host "smoke WSDL: HTTP $($r.StatusCode), $($r.Content.Length) bytes"
} catch { Write-Warning "smoke WSDL falhou: $($_.Exception.Message)" }
Write-Host "wsUnificado em http://localhost:$Port/ (pid=$($proc.Id))"
Write-Output $proc.Id
