# Build Delphi via MSBuild

## Pré-requisitos

1. Localizar arquivo `.dproj` do projeto
2. Identificar plataforma: `Win32`, `Win64`, `Android`, `iOS`, etc.
3. Identificar configuração: `Debug` ou `Release`
4. Localizar o MSBuild (tipicamente: `C:\Windows\Microsoft.NET\Framework\v4.0.30319\MSBuild.exe`)

## Comando base

```bash
msbuild Projeto.dproj /t:Build /p:Config=Debug /p:Platform=Win32
```

## Variações de comando

```bash
# Build Release
msbuild Projeto.dproj /t:Build /p:Config=Release /p:Platform=Win32

# Clean
msbuild Projeto.dproj /t:Clean /p:Config=Debug /p:Platform=Win32

# Rebuild (Clean + Build)
msbuild Projeto.dproj /t:Rebuild /p:Config=Debug /p:Platform=Win32

# Com log detalhado
msbuild Projeto.dproj /t:Build /p:Config=Debug /p:Platform=Win32 /v:detailed

# Salvar log em arquivo
msbuild Projeto.dproj /t:Build /p:Config=Debug /p:Platform=Win32 /l:FileLogger,Microsoft.Build.Engine;logfile=build.log
```

## KPL — scripts de build existentes

O projeto KPL tem scripts em `buildProcess/project/`:
- `BuildAbacosService.bat` — build do serviço principal
- `BuildwsUnificado.bat` — build dos webservices

Verificar estes scripts antes de rodar MSBuild manualmente.

## Fluxo ao encontrar erro de compilação

1. Identificar **arquivo** com erro (linha `erro no arquivo X.pas`)
2. Identificar **linha** do erro
3. Explicar a **causa** do erro
4. Corrigir o código
5. Recompilar
6. Se erro recorrente: registrar em `error-patterns.md`

## Erros de compilação comuns

| Erro | Causa típica |
|---|---|
| `Undeclared identifier` | Unit não incluída no `uses` ou typo no nome |
| `Type mismatch` | Tipos incompatíveis na atribuição |
| `Unit not found` | Path de units não configurado no `.dproj` |
| `Duplicate identifier` | Mesmo nome declarado duas vezes |
| `Missing BEGIN` | Bloco `begin`/`end` mal formado |
| `Expected ;` | Ponto-e-vírgula faltando |

## Versões do Delphi — MSBuild path

| Delphi | Versão interna | MSBuild típico |
|---|---|---|
| Delphi 5 | 13.0 | Não usa MSBuild — usa DCC32.exe |
| Delphi XE2+ | 16.0+ | MSBuild via .dproj |
| Delphi 10.x | 20.0+ | MSBuild via .dproj |

## Delphi 5 — DCC32

Delphi 5 usa compilador direto `DCC32.exe`:
```bash
DCC32.exe Projeto.dpr
```

## Delphi 5 (KPL/Abacos) — compilar e validar de fato

`dcc32 Projeto.dpr` **sozinho não funciona**: os search paths do Delphi 5 não ficam no
projeto. O `.dof` tem `SearchPath=` vazio — as units resolvem pelo *Library Path* global
da IDE, guardado no registro.

### Onde estão os paths

```powershell
$libs = (Get-ItemProperty 'HKCU:\Software\Borland\Delphi\5.0\Library').'Search Path'
$libs = $libs.Replace('$(DELPHI)', 'C:\Program Files (x86)\Borland\Delphi5')
```

### Compilar UMA unit (validação rápida, ~2s)

É o melhor custo-benefício para conferir uma alteração pontual: valida sintaxe,
identificadores, tipos e `uses` sem depender do build completo.

```powershell
$delphi = "C:\Program Files (x86)\Borland\Delphi5"
$libs = (Get-ItemProperty 'HKCU:\Software\Borland\Delphi\5.0\Library').'Search Path'
$libs = $libs.Replace('$(DELPHI)', $delphi)
$d = "<repo>\Aplicacoes\BackOfficeDelphi"
# IMPORTANTE: prefixar os diretórios do worktree, senão resolve C:\Delphi\ABACOS
$libs = "$d\Financeiro;$d\Interface;$d\Principal;$d\Generico;" + $libs
Set-Location "$d\Financeiro"
& "$delphi\Bin\dcc32.exe" "-U$libs" "-I$libs" "-N<dirTemp>" MinhaUnit.pas > log.txt
$LASTEXITCODE   # 0 = compilou
```

- `-U` = search path de units. **`-I` é obrigatório também** (include path): sem ele
  quebra em `Fatal: File not found: 'dxEdLVer.inc'`.
- **Não passar `-R`**: o `dcc32` do Delphi 5 rejeita e passa a imprimir o texto de ajuda
  intercalado nas mensagens (aparece `-K<addr> = Set image base addr` no meio dos erros),
  produzindo "Illegal character in input file" falso em arquivos íntegros.
- `-N<dir>` joga os `.dcu` para fora do repo — sem isso o worktree fica sujo.

### Comparar hints antes/depois

Para provar que a alteração não introduziu warning novo, compilar também o baseline:

```powershell
git show "HEAD:<caminho>/MinhaUnit.pas" | Out-File "$tmp\MinhaUnit.pas" -Encoding default
Copy-Item "<caminho>\MinhaUnit.dfm" $tmp   # necessário por causa do {$R *.DFM}
```

`Out-File -Encoding default` grava em ANSI/cp1252 = preserva o iso-8859-1 do repo.
Depois basta comparar as linhas `Hint:`/`Warning:` dos dois logs (as linhas deslocam
pelo número de linhas inseridas).

### Build completo — é o pipeline que manda

O build oficial do KPL **não** usa `dcc32`: é a IDE em modo make, conforme
`buildProcess/project/index.js`:

```
C:\"Program Files (x86)"\Borland\Delphi5\Bin\delphi32.exe -ns -m <...>\Principal\ABACOS.dpr
```

Antes disso ele compila os resources com `brcc32.exe` (`KPLVERSION.RC`,
`Resources/Templates.RC`). Reproduzir o build inteiro (1361 units) com `dcc32` ad-hoc
tende a falhar por ordem de units/DCU e **não** é evidência de defeito no código:
confirmar compilando a unit suspeita isoladamente antes de acusar o arquivo.

### `ABACOS.dpr` usa paths relativos

As units entram como `FINMOV_DOCPAR_D in '..\Financeiro\FINMOV_DOCPAR_D.pas'`, então
compilar de dentro do worktree pega os arquivos **do worktree** — não os de
`C:\Delphi\ABACOS`. Confirmar pelo total de linhas no log quando houver dúvida.
