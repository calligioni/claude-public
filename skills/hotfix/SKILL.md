# Hotfix KPL — pacote de correção sobre uma versão já liberada

Monta e publica o pacote `F:\buildProcess\Fix_<TAG>` para os clientes que **já estão** numa versão
liberada, sem esperar a próxima release. Cobre os quatro artefatos do produto: **banco**,
**executável**, **webservice** e **AbacosService**.

Usado depois que as atividades já foram corrigidas e testadas (normalmente ao final de um `/loopDevKPL`).

## Argumentos
- `/hotfix 101319 101321 101322 101324 101326` → WIs que entram no pacote.
- `/hotfix` sem argumento → usa os itens finalizados do `planos/LOOP_<ID>.md` mais recente.

---

## Cloud ou OnPremise? — decida antes de tudo

O texto abaixo das seções 1-6 descreve o **Cloud** (repo `KPL`). Para o **OnPremise** (repo
`KPL OnPremise`, worktree `KPLOnPremise`) a compilação do exe é a mesma, mas base, validação,
pacote e entrega mudam — siga a seção **OnPremise** no fim deste arquivo, que substitui os
pontos marcados com **[ON]**.

## Os quatro artefatos — descubra cedo quais entram

🔴 **O erro mais caro desta esteira é entregar só parte.** Em 08/10/2026 o pacote saiu com banco e
executável, o WI foi dado como entregue, e a correção do webservice ficou sem publicar — o P.O.
precisou segurar o chamado no dia seguinte. Classifique o diff **antes** de montar o pacote:

| Mudou em… | Artefato | Pasta no fix | Script | Destino |
|---|---|---|---|---|
| `Aplicacoes/SQLBackOffice/**`, `Scripts/BackOffice/**` | **Banco** | `SQL\` | `PublishSQL.ps1` | toda base `ABACOS%` em SRVDBSKPL01/02/06 |
| `Aplicacoes/BackOfficeDelphi/**` (`.pas`/`.dfm`) | **Executável** | `Abacos\` | `Copy_abacos.ps1` | `\\srvfskpl\App\<cliente>\Abacos\Aplicacao` |
| `Aplicacoes/Webservices/**` | **Webservice** | `wsUnificado\bin\` | `UpdateWebService.ps1` | `\\SRVWSKPL04,05,06\c$\wsUnificado\bin` |
| `Aplicacoes/Abacos.Net/**` | **AbacosService** | `AbacosService\` | `Copy_service_<srv>.ps1` | `\\<srv>\C$\KPL\<tenant>\AbacosService\Servicos` |

`Aplicacoes/Abacos.Net/{Abacos.Net.Essentials,Abacos.Net.Data,KplUtil}` entram em **AbacosService e
webservice** — as duas .sln referenciam esses projetos.

---

## 1. Versão e branch

```bash
git -C <repo> fetch --tags --quiet
git tag --list "V50B0106R*" | sort -V | tail -1        # ex.: V50B0106R0139
```

Confirme que é a versão que os clientes rodam: `CC.Version` no CENTRAL (`ClientConfigurations`) e a
pasta `F:\buildProcess\CLOUD_outputBuild_<TAG>`. **[ON]** não há CENTRAL: a base é o que o cliente
roda — ver "OnPremise → 1".

Branch `Fix_<TAG>` **a partir da tag**, nunca da baseline (**[ON]** a partir do que o cliente roda):

```bash
git worktree add -b Fix_<TAG> <worktree> <TAG>     # ou: git worktree add <worktree> Fix_<TAG>
```

**Antes de copiar qualquer arquivo**, veja o que mudou entre a tag e a baseline em cada um — é assim
que se descobre carona indesejada de outras entregas da sprint:

```bash
git log --oneline <TAG>..origin/baseline -- <arquivo>
```

## 2. Banco

Copie o **arquivo inteiro** da proc (é `CREATE PROCEDURE` completo, não diff) para
`Fix_<TAG>\SQL\DEVOPS-<WI>_<n>_<OBJETO>.sql`.

- `PublishSQL.ps1` aplica **em ordem alfabética do nome**, em toda base `ABACOS%`. O `<n>` é
  cosmético; havendo dependência real, garanta pelo nome inteiro.
- Confira `file --mime-encoding` = **iso-8859-1** e CRLF sem LF solto.
- Aplicados migram para `SQLAPLICADOS\`. Se um arquivo "sumir" de `SQL\`, procure lá.
- Mesma proc tocada por dois WIs: leve **uma** cópia com as correções juntas.

## 3. Executável — só se mudou `.pas`/`.dfm`

🔴 **O exe dos clientes vem do pipeline oficial.** Compilar só com `dcc32` produz binário **4,5 MB
menor** e com versão errada. A sequência oficial (`index.js: compileDelphi`, linhas 224-235) tem
**três** passos, e os dois `brcc32` não são opcionais:

```
brcc32 KPLVERSION.RC              # recurso de versão do Windows
brcc32 Resources\Templates.RC     # embute ImportacaoProdutos.xls (~4,4 MB)
delphi32.exe -ns -m ABACOS.dpr    # build pela IDE, não pelo dcc32
```

Antes, carimbe a versão (`ajustarVersao` + `ajustarVersaoResource`, encoding **latin1**):

| Arquivo | De | Para |
|---|---|---|
| `Interface\IntMainDtm.pas` | `  FAbacosBuild     := 0;` | `:= <build>;` |
| `Interface\IntMainDtm.pas` | `  FAbacosRevisao   := 0;` | `:= <revisao>;` |
| `Principal\KPLVERSION.RC` | `#VER#` / `#MAJOR#` | `0` / `50` |
| `Principal\KPLVERSION.RC` | `#BUILD#` / `#REV#` | build com 4 dígitos / revisão |
| `Principal\KPLVERSION.RC` | `#TAG#` | a tag inteira |

`build` e `revisao` saem da tag como no index.js: `tag.substr(4,4)` e `tag.substr(9,4)`.
Script: `scripts/carimbar_versao.py <worktree> <TAG>` e `... --restaurar`.

**Validação obrigatória** contra `CLOUD_outputBuild_<TAG>\Abacos\Abacos.exe`: tamanho na mesma ordem
(diferença de poucos KB); `FileVersion` idêntica (ex.: `0.50.0106.139` — se sair `0.5.99.79`, o
`.RC` não foi carimbado); `ABACOS.err` sem `[Fatal` nem `[Error`.

**Depois**: restaure `IntMainDtm.pas`, `KPLVERSION.RC`, `KPLVERSION.RES`, `Resources\Templates.RES`
e apague `ABACOS.err` e o exe gerado. Publique em `Fix_<TAG>\Abacos\`, guardando o anterior como
`Abacos.exe.anterior_<TAG>_<data>`.

## 4. Webservice — só se mudou `Aplicacoes/Webservices/**`

Carimbe o AssemblyVersion como o pipeline (`ajustarVersaoDLL`) e compile a
`BuildWebService.Net45.sln`:

```bash
python scripts/carimbar_dll.py <worktree>\Aplicacoes\Webservices <TAG>
# build-ws.ps1 -Worktree <worktree> -Ticket <t>
python scripts/carimbar_dll.py <worktree>\Aplicacoes\Webservices --restaurar <worktree>
```

🔴 **A pegadinha do carimbo**: a varredura do pipeline procura `AssemblyInfo.cs`, mas **quando existe
`VersionInfo.cs` na mesma pasta é esse que deve ser carimbado** (`index.js`, linhas 684-691). Nos
projetos de webservice é o `VersionInfo.cs` que carrega o atributo. Carimbar os dois dá
`error CS0579: Duplicate 'AssemblyVersion' attribute`.

**Valide o AssemblyVersion** contra a DLL que está no ar — tem de ser **igual** (ex.: `50.106.139.0`).
Só assim trocar um único arquivo não quebra o binding das demais. Sem carimbo sai `5.99.0.34237`.

Leve para `Fix_<TAG>\wsUnificado\bin\` **apenas as DLLs dos projetos cujo fonte você alterou** — um
hotfix cirúrgico é mais seguro que trocar o conjunto.

Publicação: **`UpdateWebService.ps1` da pasta do fix** (backup → `IISRESET /STOP` → copia →
`IISRESET /START` → confere hash nos três servidores).

🔴 **Não use o `UpdateWebService.ps1` do build oficial**: ele aponta para **SRVWSKPL01, 02 e 03**, que
**não existem mais** (sem ping, sem share — conferido em 09/10/2026). Produção é **04, 05 e 06**.

## 5. AbacosService — só se mudou `Aplicacoes/Abacos.Net/**`

Build: `build-service.ps1 -Worktree <wt> -Ticket <t>` (MSBuild na `Abacos.Net.45.sln`). O
`ajustarVersaoDLL` vale aqui também, sobre `Aplicacoes\Abacos.Net`.

É **um serviço Windows por tenant**, e o padrão da casa (`Copy_service_<srv>.ps1`) repete por tenant:

```powershell
taskkill /s <SERVIDOR> /fi "SERVICES eq AbacosService_<TENANT>" /F
Copy-Item <origem>\AbacosService\*.dll "filesystem::\\<SERVIDOR>\C$\KPL\<TENANT>\AbacosService\Servicos\" -force
Get-Service -Name "AbacosService_<TENANT>" -ComputerName <SERVIDOR> | Set-Service -Status Running
```

Servidores: **SRVASKPL01**, **SRVASKPL06** e alguns tenants em IP próprio (ex.: `10.250.240.26`).
Gere a lista a partir do `CopyFiles` do `CLOUD_outputBuild_<TAG>`, conferindo os tenants contra o
CENTRAL. Depois de subir, confirme que cada serviço voltou a `Running` — `taskkill` derruba, mas o
`Set-Service` pode falhar e deixar cliente sem integração.

---

## 6. Deploy e conferência

### `Copy_abacos.ps1` (executável)
Confira **sempre** o `$sourcePath` — já esteve apontando para a pasta da versão anterior, o que
distribuiria o exe errado (o script pula quando o hash bate, então o engano passa silencioso).
Ele renomeia o exe atual de cada cliente para `Abacos.build{N}` antes de copiar — há volta.

### Lista de clientes
A `$clients` é fixa. **Não troque por enumeração de `\\srvfskpl\App`**: o share tem pastas que não são
cliente (ex.: `344B79D - Copy`) e ambientes com `Enabled = 0`. Audite assim:

```sql
SELECT E.Client_Id FROM dbo.Environments E
  JOIN dbo.Accounts A ON A.Environment_Id = E.Id
 WHERE A.Enabled = 1
```

Todo `Client_Id` ativo tem de estar na lista. Sobrar inativo é inofensivo; **faltar ativo é cliente
sem correção**.

### Conferência independente
O resumo do script não basta. Compare o MD5 de cada destino com o da fonte:
`scripts/verifica_deploy.ps1` (exe). Para webservice, o `UpdateWebService.ps1` já confere.
Para o AbacosService, confirme o estado `Running` de cada serviço.

### Teste funcional
Quando houver um caso concreto, exercite o caminho real. Webservice: dá para chamar o método SOAP em
produção **se ele for somente consulta** — confirme no fonte da proc que não há
`INSERT/UPDATE/DELETE/MERGE` antes, e reconfira o registro depois para provar que nada mudou.

---

## Gotchas acumulados (08-09/10/2026)

- **Delphi 5 é instância única por sessão.** Com uma IDE aberta, `delphi32 -ns -m` devolve na hora e
  não compila. Confira `Get-Process delphi32` antes — e **não encoste em instância de outra sessão**
  (`Win32_Process` → `SessionId`/`GetOwner`), pode ser de outro usuário.
- `delphi32 -ns -m` costuma devolver **exit 1 mesmo quando deu certo**. Valide pelo arquivo: data,
  tamanho e `FileVersion`.
- `Select-Object -Last N` sobre saída longa gera `out-lineoutput ... não está na sequência correta` e
  exit 1 — ruído de formatação, não falha. Vale para `build-ws.ps1` e `Copy_abacos.ps1`.
- O `Templates.RES` versionado tem ~182 KB e **não** contém a planilha; só o `brcc32` a embute.
- `git worktree add` fica `locked` durante o checkout. Mexer no arquivo antes do fim faz o git
  sobrescrever a alteração. Espere sair o `locked` de `git worktree list`.
- Branch de WI antiga pode estar **atrás da baseline**: abrir PR a partir dela reverte o que entrou
  depois. Confira `git diff origin/baseline <branch>` antes.

---

## OnPremise

Validado em 15/10/2026 (WI 101539, Arezzo). O que muda em relação ao Cloud:

### 1. Base = o que o cliente roda, não a tag
Tags ON têm sufixo: `V50B0106R0122_ONPREMISE` (filtre `git tag --list "*_ONPREMISE" | sort -V`).
O nome também existe como **branch** — use `refs/tags/<TAG>` para não cair na branch
(`warning: refname ... is ambiguous`).

Cliente ON costuma rodar **tag + fixes anteriores** entregues por fora. Antes de criar a branch,
descubra exatamente o fonte do exe em uso (o usuário traz uma cópia):
- `FileVersion` `0.50.0106.<rev>` = pipeline/hotfix carimbado; `0.5.99.79` = build local sem carimbo.
- Compare hash/tamanho com `F:\buildProcess\ONPREMISE_outputBuild_<TAG>\Abacos\Abacos.exe`.
- Se não bater, ache o commit: textos fixos de cada commit candidato (`grep -a -F` no exe, em cp1252),
  `git reflog --date=iso` da pasta onde o exe foi gerado (o horário do exe cai num checkout), e
  recompile o candidato comparando seções PE e recursos (todos os DFMs iguais + mesma lista de
  units no `PACKAGEINFO` = mesmo fonte; diferença só de ordem de units/código é ambiente).
- A branch de fix sai da **tag** e recebe por cherry-pick os fixes que o cliente já tem + os novos.
  Conferir com `git diff <commit-do-cliente> <branch-fix>`: só as correções novas podem aparecer.

### 2. Exe
Mesma compilação do Cloud (carimbo + 2×`brcc32` + `delphi32 -ns -m`). Validar contra
`ONPREMISE_outputBuild_<TAG>\Abacos\Abacos.exe` (tamanho na mesma ordem, `FileVersion` igual).
Carimbar faz o exe conferir `TGEN_VERCTR` do cliente (build/revisão): confirme que a base do cliente
está na revisão da tag; exe sem carimbo (0/0) não confere.

### 3. Pacote
Padrão da casa (ver `ON_PREMISE_V50B0106R0120_92023`): `F:\buildProcess\ON_PREMISE_<VER>_<WI>\`
- `Abacos\Abacos.exe`
- `SQL\` — mesmas regras de nome/encoding do Cloud
- `CopyFiles\PublishSQL_<CLIENTE>.ps1` — aplica `SQL\` em ordem alfabética **no servidor do
  cliente** via `System.Data.SqlClient` (sem sqlcmd), log por script. Copie o do pacote anterior do
  mesmo cliente e ajuste nome do pacote/servidor. Só existe se houver SQL.
- `AbacosService\` / webservice só se mudaram, mesmas regras de carimbo do Cloud.

### Gotchas ON (15/10/2026)
- O `KPLVERSION.RC` do repo ON não tem `#VER#` (traz `00,` fixo); o `carimbar_versao.py` já trata
  (`#MAJOR#` é o marcador obrigatório). Restaurar: `carimbar_versao.py <worktree> --restaurar`
  (worktree **antes** do flag) ou `git checkout --` nos 4 arquivos.
- **Nunca** faça o cherry-pick com `-c core.autocrlf=false`: os `.pas` saem com LF no disco e a IDE
  falha com `Line too long (more than 1023 characters)` na linha 1. Se acontecer, apague os arquivos
  do cherry-pick e `git checkout --` com o autocrlf padrão (`git ls-files --eol` deve mostrar `w/crlf`).
- `delphi32` antigo/zumbi que não deixa ser encerrado ("Acesso negado") não impediu o build
  (`delphi32 -ns -m` compilou em ~90 s). Valide sempre pelo arquivo novo, não pelo exit code.
- Nome da pasta do pacote: o usuário pediu `Fix_<TAG>` (ex.: `Fix_V50B0106R0122_ONPREMISE`) — o
  `ON_PREMISE_<VER>_<WI>` dos pacotes antigos é só referência; pergunte.
- Comparação com o oficial: com o fonte certo, **todos** os recursos (DFMs, versão, Templates) saem
  idênticos ao `ONPREMISE_outputBuild_<TAG>`; só o `PACKAGEINFO` difere. Tamanho ±1 KB.

### 4. Entrega
**Nada das seções 4-6 de deploy do Cloud se aplica** (`Copy_abacos.ps1`, `\\srvfskpl`, SRVWSKPL,
SRVASKPL, `$clients` do CENTRAL, `verifica_deploy.ps1`): o pacote é entregue ao cliente. Termine
com o pacote pronto, o MD5 do exe e o que muda em relação ao exe que ele roda hoje.

## Regressao da reserva (obrigatoria quando o fix toca reserva/estoque/faturamento)

Se o diff do pacote tocar `PCOM_P_PDSRES*`, `PCOM_P_*REV*`, `PCOM_P_PDSCANPED`, `PCOM_P_PDSFATPOS`,
`PCOM_P_AJUSEPRES`, `PCOM_P_SEPMER`, `PCOM_C_ITEPDS`, `PCOM_C_RASPDS`, `TCOM_D_RASPDS`,
`PEST_C_MOVPRO`, `PEST_P_ATUSALEST`, `PEST_P_REVRESSAI` ou `PGEN_P_NOTFECSAI`:
aplicar as procs do fix nas DUAS bases locais e rodar
`Scripts/BackOffice/Testes/ReservaRegressao/RodaRegressaoReserva.ps1` (Cloud `ABACOS_344B79D`
e `-Database ABACOS` p/ ON). **Exit 1 (FURO/FALHOU) = pacote nao sai.** Criado no DEVOPS-102304
(64 asserts por base).

## Checklist final
- [ ] **[ON]** Base = fonte exato do exe do cliente; diff cliente↔fix só com as correções novas
- [ ] Diff classificado nos 4 artefatos — nenhum esquecido
- [ ] Branch `Fix_<TAG>` saiu da tag, só com os arquivos das atividades
- [ ] Diferença tag↔baseline conferida arquivo a arquivo
- [ ] SQL em `SQL\`, ISO-8859-1 + CRLF
- [ ] Exe com tamanho e `FileVersion` batendo com o `CLOUD_outputBuild_<TAG>`
- [ ] DLLs com o **mesmo AssemblyVersion** das que estão no ar
- [ ] Carimbos e `.RES`/`AssemblyInfo`/`VersionInfo` restaurados; worktree limpo
- [ ] `$sourcePath` e lista de servidores conferidos em cada script
- [ ] `$clients` cobre todo `Enabled = 1` do CENTRAL
- [ ] Conferência independente: exe por MD5, WS por hash, serviços em `Running`
