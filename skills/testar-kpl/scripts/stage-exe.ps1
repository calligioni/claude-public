# Monta a pasta de execucao F:\DEV\<user>\<ticket>\ com exe + lic + ini
param(
  [Parameter(Mandatory=$true)][string]$Ticket,
  [Parameter(Mandatory=$true)][string]$Worktree,
  [string]$MainWorktree = 'F:\DEV\adriano.calligioni\KPL',
  [string]$DevRoot = "F:\DEV\$env:USERNAME"
)
$ErrorActionPreference = 'Stop'
$stage = Join-Path $DevRoot $Ticket
New-Item -ItemType Directory -Force $stage | Out-Null

$exe = Join-Path $Worktree 'Aplicacoes\BackOfficeDelphi\Principal\Abacos.exe'
if (-not (Test-Path $exe)) { throw "Abacos.exe nao encontrado no worktree - rode build-abacos.ps1 antes" }
Copy-Item $exe $stage -Force

$srcPrincipal = Join-Path $MainWorktree 'Aplicacoes\BackOfficeDelphi\Principal'
foreach ($f in @('Abacos.lic','ConfigKPL.ini')) {
  $src = Join-Path $srcPrincipal $f
  if (Test-Path $src) { Copy-Item $src $stage -Force } else { Write-Warning "$f nao encontrado em $srcPrincipal" }
}

Get-ChildItem $stage | Select-Object Name, Length, LastWriteTime
Write-Host "STAGING OK: $stage"
