# Compila um projeto/solucao .NET avulso (fora do build-service/build-ws) com o MSBuild 14 do pipeline.
# Uso: build-dotnet.ps1 -Projeto <csproj|sln> -OutDir <pasta> [-SolutionDir <pasta com .nuget>] [-DebugDeps <csproj>,<csproj>]
#  -SolutionDir: projetos com EnsureNuGetPackageBuildImports exigem $(SolutionDir)\.nuget\NuGet.targets
#                (ex.: PrintTemplate -> Aplicacoes\AbacosCloud\ ; ImpressaoServiceClient -> a pasta da propria .sln).
#  -DebugDeps : projetos cujo bin\Debug e referenciado por HintPath (ex.: ImpressaoServiceClient precisa de
#                KplUtil, Abacos.Net.ImpressaoService.Interfaces e Abacos.Net.DanfeWPF compilados em Debug antes).
param(
  [Parameter(Mandatory=$true)][string]$Projeto,
  [Parameter(Mandatory=$true)][string]$OutDir,
  [string]$SolutionDir,
  [string[]]$DebugDeps = @(),
  [string]$Configuration = 'Release'
)
$ErrorActionPreference = 'Stop'
$ms = 'C:\Program Files (x86)\MSBuild\14.0\Bin\MSBuild.exe'
if (-not $OutDir.EndsWith('\')) { $OutDir += '\' }
foreach ($dep in $DebugDeps) {
  $sd = if ($SolutionDir) { $SolutionDir } else { Split-Path $dep }
  if (-not $sd.EndsWith('\')) { $sd += '\' }
  & $ms $dep /t:Build /p:Configuration=Debug "/p:SolutionDir=$sd" /p:PostBuildEvent= /v:minimal /nologo | Select-String ' error |-> ' | Select-Object -Last 3
  if ($LASTEXITCODE -ne 0) { throw "falhou dependencia Debug: $dep" }
}
$a = @($Projeto, '/t:Build', "/p:Configuration=$Configuration", "/p:OutDir=$OutDir", '/p:PostBuildEvent=', '/p:RestorePackages=false', '/v:minimal', '/nologo')
if ($SolutionDir) { if (-not $SolutionDir.EndsWith('\')) { $SolutionDir += '\' }; $a += "/p:SolutionDir=$SolutionDir" }
& $ms @a | Select-String ' error |-> ' | Select-Object -Last 10
if ($LASTEXITCODE -ne 0) { throw "MSBuild falhou: $Projeto" }
Write-Host "BUILD OK -> $OutDir"
