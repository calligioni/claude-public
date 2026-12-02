# Compila o AbacosService (Abacos.Net.45.sln) com os mesmos flags do pipeline oficial
param(
  [Parameter(Mandatory=$true)][string]$Worktree,
  [Parameter(Mandatory=$true)][string]$Ticket,
  [string]$DevRoot = "F:\DEV\$env:USERNAME"
)
$ErrorActionPreference = 'Stop'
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
$sln = Join-Path $Worktree 'Aplicacoes\Abacos.Net\Abacos.Net.45.sln'
$out = Join-Path (Join-Path $DevRoot $Ticket) 'AbacosService'
New-Item -ItemType Directory -Force $out | Out-Null

# mesmos flags do index.js:279 (nodecompileAS), com o MESMO retry do pipeline:
# projetos com <Reference HintPath=bin\Debug> (ex. NFe_V4 -> MailUtils) so resolvem na 2a passada,
# quando a DLL ja esta no OutDir compartilhado (fallback {OutDir} do ResolveAssemblyReference)
$tentativa = 0
do {
  $tentativa++
  & $msb $sln /t:Build /p:Configuration=Release /p:TargetFramework=v4.5 "/p:OutDir=$out\" /nologo /v:minimal /p:PostBuildEvent="" /p:DebugSymbols=false /p:DebugType=None > "$env:TEMP\build_service.log" 2>&1
  $code = $LASTEXITCODE
  Write-Host "msbuild tentativa $tentativa exit=$code (log: $env:TEMP\build_service.log)"
} while ($code -ne 0 -and $tentativa -lt 2)
if ($code -ne 0) {
  Get-Content "$env:TEMP\build_service.log" | Where-Object { $_ -match ': error ' } | Select-Object -First 10
  throw "build do AbacosService falhou"
}
foreach ($f in @('KPL.Abacos.AbacosService.exe','xAbacosService.exe')) {
  $p = Join-Path $out $f
  if (Test-Path $p) { Get-Item $p | Select-Object Name, Length, LastWriteTime | Format-Table -HideTableHeaders } else { Write-Warning "$f NAO gerado" }
}
Write-Host "BUILD SERVICE OK: $out"
