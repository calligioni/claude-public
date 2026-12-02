# Reproduz TKCSys.GeraSenhaDiario (IntEspecial.pas) - senha diaria de KPL.ROOT/KPL.SUPORTE/KPL.OPERACOES
param(
  [string]$Usuario = 'KPL.ROOT',
  [datetime]$Data = (Get-Date)
)
$ErrorActionPreference = 'Stop'

# Segredos do algoritmo ficam FORA do repositorio: variaveis de ambiente do usuario.
$ChaveRsn = $env:KPL_SENHA_DIARIA_CHAVE
$Cod36Rsn = $env:KPL_SENHA_DIARIA_COD36
if (-not $ChaveRsn -or -not $Cod36Rsn) { throw "defina as variaveis de ambiente KPL_SENHA_DIARIA_CHAVE e KPL_SENHA_DIARIA_COD36" }
if ($Cod36Rsn.Length -ne 36) { throw "KPL_SENHA_DIARIA_COD36 precisa ter 36 caracteres" }

function DateToWeek([datetime]$d) {
  # Apesar do nome, retorna o dia-do-ano (com ajustes de borda 0/53 herdados do codigo original)
  $y = $d.Year
  $janF = New-Object datetime($y,1,1)
  $fday = [int]$janF.DayOfWeek + 1          # Delphi DayOfWeek: 1=Dom..7=Sab
  $r = [int]([math]::Truncate(($d.Date - $janF).TotalDays)) + 1
  if ($r -eq 0) {
    $prevJan = New-Object datetime(($y-1),1,1)
    $prevDez = New-Object datetime(($y-1),12,31)
    if ((([int]$prevJan.DayOfWeek + 1) -gt 5) -or (([int]$prevDez.DayOfWeek + 1) -lt 5)) { $r = 52 } else { $r = 53 }
  } elseif ($r -eq 53) {
    $dez31 = New-Object datetime($y,12,31)
    if (($fday -gt 5) -or (([int]$dez31.DayOfWeek + 1) -lt 5)) { $r = 1 }
  }
  return $r
}

function RsnKpl([string]$cad) {
  $chave = $ChaveRsn
  $cod = ''
  for ($x = 1; $x -le 26; $x++) { $cod += [char](64 + $x); $cod += [char](123 - $x) }
  $cod = $chave + $cod + $cad
  $psc = New-Object int[] 101
  for ($y = 1; $y -le $cad.Length; $y++) {
    $psc[$y] = $cod.IndexOf($cad[$y-1]) + 1   # Pos() do Delphi: 1-based, 0 se ausente
  }
  $sm = 0; $res = ''
  $y = $cad.Length
  $cod36 = $Cod36Rsn
  for ($x = 1; $x -le 2; $x++) {
    for ($w = 1; $w -le $y; $w++) { $sm += $psc[$w] * ($y - $w + 2) }
    $sm = ($sm % 36) + 1
    $res += $cod36[$sm - 1]
    $y++
    $psc[$y] = $sm
    $sm = 0
  }
  return $res
}

$str = [string](DateToWeek $Data) + $Data.ToString('MMyy') + $Usuario.ToUpper()
$r = RsnKpl $str
$r = $r + (RsnKpl $r)
$r = $r + (RsnKpl $r)
Write-Output $r
