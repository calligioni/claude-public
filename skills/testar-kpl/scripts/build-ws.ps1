# Compila os webservices de entrada (BuildWebService.Net45.sln) e monta o layout do wsUnificado
param(
  [Parameter(Mandatory=$true)][string]$Worktree,
  [Parameter(Mandatory=$true)][string]$Ticket,
  [string]$DevRoot = "F:\DEV\$env:USERNAME",
  [string]$Server = 'localhost\DESENV',
  [string]$Database = 'ABACOS_344B79D',
  [string]$SqlUser = $(if ($env:KPL_SQL_USER) { $env:KPL_SQL_USER } else { 'kpl' }),
  [string]$SqlPwd  = $env:KPL_SQL_PWD
)
$ErrorActionPreference = 'Stop'
if (-not $SqlPwd) { throw "senha do SQL ausente: defina a variavel de ambiente KPL_SQL_PWD (ou passe -SqlPwd)" }
$msb = 'C:\Program Files (x86)\MSBuild\14.0\Bin\MSBuild.exe'
if (-not (Test-Path $msb)) { $msb = (Get-Item 'C:\Program Files (x86)\Microsoft Visual Studio\2019\*\MSBuild\Current\Bin\MSBuild.exe' | Select-Object -First 1).FullName }

# MAX_PATH: MSBuild 14 estoura 260 chars com worktrees fundos -> compilar via junction curta C:\w\<nome>
if ($Worktree.Length -gt 12) {
  New-Item -ItemType Directory -Force 'C:\w' | Out-Null
  $junc = "C:\w\" + ($Ticket -replace '[^A-Za-z0-9_-]','')
  if (Test-Path $junc) { (Get-Item $junc).Delete() }
  New-Item -ItemType Junction -Path $junc -Target $Worktree | Out-Null
  Write-Host "junction: $junc -> $Worktree"
  $Worktree = $junc
}
$sln = Join-Path $Worktree 'Aplicacoes\Webservices\BuildWebService.Net45.sln'
$root = Join-Path (Join-Path $DevRoot $Ticket) 'wsUnificado'
New-Item -ItemType Directory -Force (Join-Path $root 'bin') | Out-Null

# mesmos flags do index.js:237 (nodecompileWS), com retry (refs por HintPath resolvem na 2a passada via OutDir)
$tentativa = 0
do {
  $tentativa++
  & $msb $sln /t:Build /p:Configuration=Release /p:TargetFramework=v4.5 "/p:OutDir=$root\bin\" /nologo /v:minimal /p:PostBuildEvent="" /p:DebugSymbols=false /p:DebugType=None > "$env:TEMP\build_ws.log" 2>&1
  $code = $LASTEXITCODE
  Write-Host "msbuild tentativa $tentativa exit=$code (log: $env:TEMP\build_ws.log)"
} while ($code -ne 0 -and $tentativa -lt 2)
if ($code -ne 0) {
  Get-Content "$env:TEMP\build_ws.log" | Where-Object { $_ -match ': error ' } | Select-Object -First 10
  throw "build dos webservices falhou"
}

# .asmx para a raiz (index.js:246-266)
$ws = Join-Path $Worktree 'Aplicacoes\Webservices'
$asmx = @(
  "$ws\ERP_unificado\DotNet\AbacosWSApp\AbacosWSAppERP_unificado\AbacosWSERP.asmx",
  "$ws\ExportacaoDados_unificado\DotNet\AbacosWSApp\AbacosWSAppExportacaoDados_unificado\AbacosWSExportacaoDados.asmx",
  "$ws\Plataforma_unificado\DotNet\AbacosWSApp\AbacosWSAppPlataforma_unificado\AbacosWSPlataforma.asmx",
  "$ws\PlataformaML_unificado\DotNet\AbacosWSApp\AbacosWSAppPlataformaML_unificado\AbacosWSPlataformaML.asmx",
  "$ws\WMS_unificado\AbacosWSWMS_unificado\AbacosWSWMS.asmx"
)
foreach ($a in $asmx) { if (Test-Path $a) { Copy-Item $a $root -Force } else { Write-Warning "asmx ausente: $a" } }

# Web.config local (o build NAO gera; base = ERP; connection SEM Catalog=CENTRAL => RedirectBD usa o banco fixo)
$cfg = Get-Content "$ws\ERP_unificado\DotNet\AbacosWSApp\AbacosWSAppERP_unificado\Web.config" -Raw
$cfg = $cfg -replace 'Data Source=[^;"]+;Initial Catalog=[^;"]+;user id=[^;"]+;pwd=[^;"]+', "Data Source=$Server;Initial Catalog=$Database;user id=$SqlUser;pwd=$SqlPwd"
Set-Content (Join-Path $root 'Web.config') $cfg -Encoding UTF8

Get-ChildItem $root | Select-Object Name | Format-Table -HideTableHeaders
Write-Host "BUILD WS OK: $root"
