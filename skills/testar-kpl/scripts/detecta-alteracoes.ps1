# Detecta o que mudou no worktree e classifica por componente do KPL
param(
  [Parameter(Mandatory=$true)][string]$Worktree,
  [string]$Base = 'origin/baseline'  # branch de WI nasce da baseline; o master fica parado entre fechamentos (Fix_* sobre tag: passe -Base <TAG>)
)
$ErrorActionPreference = 'Stop'
Push-Location $Worktree
try {
  $mergeBase = git merge-base $Base HEAD
  $commits   = git diff --name-only --diff-filter=ACRM $mergeBase HEAD
  $pendentes = git diff --name-only --diff-filter=ACRM HEAD
  $arquivos  = @($commits) + @($pendentes) | Where-Object { $_ } | Sort-Object -Unique
} finally { Pop-Location }

$comp = @{ EXE=@(); BANCO=@(); SERVICE=@(); WS=@(); LIBCORE=@(); OUTROS=@() }
foreach ($f in $arquivos) {
  $p = $f.Replace('\','/')
  if ($p -match '^Aplicacoes/BackOfficeDelphi/') { $comp.EXE += $f }
  elseif ($p -match '^(Aplicacoes/SQLBackOffice/|Scripts/BackOffice/).*\.sql$') { $comp.BANCO += $f }
  elseif ($p -match '^Aplicacoes/Abacos\.Net/(Abacos\.Net\.Essentials|Abacos\.Net\.Data|KplUtil)/') { $comp.SERVICE += $f; $comp.WS += $f }
  elseif ($p -match '^Aplicacoes/Abacos\.Net/') { $comp.SERVICE += $f }
  elseif ($p -match '^Aplicacoes/Webservices/') { $comp.WS += $f }
  elseif ($p -match '^kpl-core/') { $comp.LIBCORE += $f }
  else { $comp.OUTROS += $f }
}

Write-Host "=== Componentes afetados (base: $Base / $mergeBase) ==="
foreach ($k in @('EXE','BANCO','SERVICE','WS','LIBCORE','OUTROS')) {
  if ($comp[$k].Count -gt 0) {
    Write-Host ("[{0}] {1} arquivo(s):" -f $k, $comp[$k].Count)
    $comp[$k] | ForEach-Object { Write-Host "   $_" }
  }
}
if ($comp.LIBCORE.Count -gt 0) { Write-Warning "kpl-core alterado: compilar kpl-core\KPL.sln e copiar DLLs p/ Aplicacoes/Abacos.Net/lib/Net45/kpl-core/ ANTES do build-service" }
Write-Host "=== Plano: BANCO -> builds (EXE/SERVICE/WS) -> execucao -> testes ==="
