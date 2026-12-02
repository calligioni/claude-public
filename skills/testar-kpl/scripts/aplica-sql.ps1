# Aplica os .sql alterados no banco LOCAL de teste (nunca base de cliente)
param(
  [Parameter(Mandatory=$true)][string]$Worktree,
  [string]$Server = 'localhost\DESENV',
  [string]$Database = 'ABACOS_344B79D',
  [string[]]$Files,  # lista relativa ao worktree; se vazio, usa o diff contra -Base
  [string]$Base = 'origin/baseline'  # mesmo default do detecta-alteracoes (Fix_* sobre tag: passe -Base <TAG>)
)
$ErrorActionPreference = 'Stop'
if (-not $Files -or $Files.Count -eq 0) {
  Push-Location $Worktree
  try {
    $mb = git merge-base $Base HEAD
    $Files = @(git diff --name-only --diff-filter=ACRM $mb HEAD) + @(git diff --name-only --diff-filter=ACRM HEAD) |
             Where-Object { $_ -match '^(Aplicacoes/SQLBackOffice/|Scripts/BackOffice/).*\.(sql|SQL)$' } | Sort-Object -Unique
  } finally { Pop-Location }
}
if (-not $Files) { Write-Host "nenhum .sql para aplicar"; return }

$tmpDir = "C:\Users\$env:USERNAME\_sqltmp"
New-Item -ItemType Directory -Force $tmpDir | Out-Null
$falhas = 0
foreach ($f in $Files) {
  $src = Join-Path $Worktree $f
  if (-not (Test-Path $src)) { Write-Warning "ausente: $f"; continue }
  $tmp = Join-Path $tmpDir ([IO.Path]::GetFileName($f))
  Copy-Item $src $tmp -Force   # sqlcmd -i falha com paths longos/especiais
  $out = sqlcmd -S $Server -d $Database -E -i $tmp
  $erros = $out | Where-Object { $_ -match '^Msg \d+|FALHA' }
  if ($erros) { $falhas++; Write-Host "ERRO $f"; $erros | Select-Object -First 4 | ForEach-Object { Write-Host "   $_" } }
  else { $ok = ($out | Where-Object { $_ -match '<<<' }) -join ' | '; Write-Host "OK   $f  $ok" }
  Remove-Item $tmp -Force
}
Write-Host ("=== {0} arquivo(s), {1} falha(s) em {2}\{3} ===" -f $Files.Count, $falhas, $Server, $Database)
if ($falhas -gt 0) { exit 1 }
