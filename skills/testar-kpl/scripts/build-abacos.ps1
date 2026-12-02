# Compila o ABACOS.exe do worktree.
# Padrao: dcc32 em linha de comando, o mesmo caminho do CI/CD (ProcessosKPL\kpl-devops\tools\prepararDcc32.js)
#         via compila-dcc32.js - sem IDE, sem dialogs de CnPack/BDE travando o build.
# -UseIde: volta ao caminho antigo (delphi32 -ns -m), so se o dcc32 nao servir.
param(
  [Parameter(Mandatory=$true)][string]$Worktree,
  [string]$Build,                 # ex.: 106 (ON local) - so durante a compilacao, restaurado no fim
  [string]$Revisao,               # ex.: 94
  [string]$GovexpFixRepo,         # Cloud: repo principal de onde sai o GOVEXP_NFEGER_L.pas corrigido (branch 98182)
  [switch]$UseIde
)
$ErrorActionPreference = 'Stop'
$Worktree = (Resolve-Path $Worktree).Path   # dcc32/prepararDcc32 esperam caminho Windows com barras invertidas
$principal = Join-Path $Worktree 'Aplicacoes\BackOfficeDelphi\Principal'
$dpr = Join-Path $principal 'ABACOS.dpr'
$exe = Join-Path $principal 'Abacos.exe'
if (-not (Test-Path $dpr)) { throw "ABACOS.dpr nao encontrado em $principal" }
if (Test-Path $exe) { Remove-Item $exe -Force }

if (-not $UseIde) {
  $a = @((Join-Path $PSScriptRoot 'compila-dcc32.js'), $Worktree)
  if ($Build) { $a += @($Build, $Revisao) }
  if ($GovexpFixRepo) { $a += @('--govexp-fix', $GovexpFixRepo) }
  & node @a
  $code = $LASTEXITCODE
} else {
  $delphiBin = 'C:\Program Files (x86)\Borland\Delphi5\Bin'
  Set-Location $principal
  $p = Start-Process -FilePath "$delphiBin\delphi32.exe" -ArgumentList '-ns','-m',"`"$dpr`"" -PassThru -Wait
  $code = $p.ExitCode
  Write-Host "delphi32 -ns -m exit=$code"
}

if (Test-Path $exe) {
  Get-Item $exe | Select-Object FullName, Length, LastWriteTime | Format-List
  Write-Host "BUILD OK"
} else {
  throw "Abacos.exe NAO gerado (exit=$code) - ver as linhas Fatal/Error acima"
}
