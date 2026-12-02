# Roda o AbacosService LOCALMENTE em modo console (xAbacosService.exe), sem instalar servico
# -Stop encerra a instancia em execucao. -Tail mostra o final do log.
param(
  [string]$Stage,                          # pasta com o build (OutDir do build-service)
  [string]$Server = 'localhost\DESENV',
  [string]$Database = 'ABACOS_344B79D',
  [string]$SqlUser = $(if ($env:KPL_SQL_USER) { $env:KPL_SQL_USER } else { 'kpl' }),
  [string]$SqlPwd  = $env:KPL_SQL_PWD,
  [switch]$Stop,
  [int]$Tail = 0
)
$ErrorActionPreference = 'Stop'

if ($Stop) {
  $p = Get-Process xAbacosService -ErrorAction SilentlyContinue
  if ($p) { $p | Stop-Process -Force -Confirm:$false; Write-Host "xAbacosService encerrado (pid $($p.Id -join ','))" }
  else { Write-Host "xAbacosService nao esta em execucao" }
  return
}
if ($Tail -gt 0) {
  $log = 'C:\KPL\LOG\AbacosService.log'
  if (Test-Path $log) { Get-Content $log -Tail $Tail } else { Write-Host "log inexistente: $log" }
  return
}

if (-not $Stage) { throw "-Stage obrigatorio para iniciar" }
if (-not $SqlPwd) { throw "senha do SQL ausente: defina a variavel de ambiente KPL_SQL_PWD (ou passe -SqlPwd)" }
$exe = Join-Path $Stage 'xAbacosService.exe'
if (-not (Test-Path $exe)) { throw "xAbacosService.exe nao encontrado em $Stage (rode build-service.ps1)" }

# connections.config local (configSource do xAbacosService.exe.config)
@"
<?xml version="1.0" encoding="utf-8" ?>
<connectionStrings>
  <clear />
  <add name="ABACOS" connectionString="server=$Server;user id=$SqlUser;pwd=$SqlPwd;database=$Database" providerName="System.Data.SqlClient" />
</connectionStrings>
"@ | Out-File (Join-Path $Stage 'connections.config') -Encoding utf8
New-Item -ItemType Directory -Force 'C:\KPL\LOG' | Out-Null

# interfaces que o MainControl vai carregar (definidas no banco)
Write-Host "Workers habilitados no banco ($Database):"
sqlcmd -S $Server -d $Database -E -Q "SET NOCOUNT ON; SELECT A.INTF_COD, [tipo]=A.INTF_COD_TIP, [nome]=LEFT(A.INTF_NOM,40), [classe]=LEFT(B.FullClassNameService,60) FROM dbo.TINT_INTFAC A INNER JOIN dbo.FRPL_M_TIPINT('ALL') B ON B.Codigo = A.INTF_COD_TIP WHERE A.INTF_DAT_FIM IS NULL AND B.AssemblyName IS NOT NULL AND B.FullClassNameService IS NOT NULL"

$proc = Start-Process -FilePath $exe -WorkingDirectory $Stage -PassThru -WindowStyle Minimized
Start-Sleep -Seconds 5
$proc.Refresh()
if ($proc.HasExited) { throw "xAbacosService encerrou logo apos iniciar (exit=$($proc.ExitCode)) - ver C:\KPL\LOG\AbacosService.log" }
Write-Host "xAbacosService rodando: pid=$($proc.Id) | log: C:\KPL\LOG\AbacosService.log"
Write-Output $proc.Id
