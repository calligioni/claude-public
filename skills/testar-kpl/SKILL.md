---
name: testar-kpl
description: Testa o KPL fim-a-fim a partir de um worktree - detecta o que foi alterado (exe Delphi, banco, AbacosService, webservices), compila os componentes afetados, sobe a versao atualizada (exe/console service/IIS Express) e executa os testes. Substitui e engloba a /testar-tela-kpl. Uso: /testar-kpl <worktree> [ticket]
---

# Testar o KPL fim-a-fim (build seletivo + execução + testes)

Esteira local que replica o pipeline oficial (`buildProcess/project/index.js`) por componente.
Scripts em `scripts/` (PowerShell 5.1). Receita GUI: `~/.claude/delphi-knowledge/gui-test-abacos.md`.

## Regras invioláveis
1. **Nenhuma base de cliente** — só SQL local `.\DESENV` (`ABACOS`, `ABACOS_344B79D`). Fixtures com limpeza.
2. **Nunca** replicar localmente `checkRepository` (RD /S/Q + reset --hard), `cadastrarBuild` (git tag/push), `lerAPILogin` nem os `ajustarVersao*` do index.js — sujam/destroem o worktree e tocam produção (`SRVDBKPL10/ABACOS_VER`).
3. Artefatos de build nunca são commitados; limpar o worktree ao final (`.dcu`, exe, bin/obj ficam fora do git de qualquer forma nos .NET — OutDir vai para o staging).
4. GUI do ABACOS.exe: manter o método atual — screenshots + `ui-acao.ps1 -ActivatePid` (cliques por coordenada/SendKeys). NÃO trocar por UIA/FlaUI.

5. **Tudo o que foi alterado é testado, em cada repo (Cloud e ON)** — banco, tela (no exe, por screenshot), AbacosService
   (xAbacosService console) e webservice (IIS Express). Compilar não conta como teste; o relatório final lista a
   matriz componente × repo com a evidência de cada um (ou o motivo explícito de não ter sido possível).

## Fase 0 — Detectar o que mudou
```powershell
scripts\detecta-alteracoes.ps1 -Worktree <wt> [-Base origin/baseline]   # hotfix Fix_* sobre tag: -Base <TAG>
```
Classifica o diff (commits da branch + working tree) no mapa pasta→componente:

| Padrão | Componente | Ação |
|---|---|---|
| `Aplicacoes/BackOfficeDelphi/**` (.pas/.dfm/.dpr/.RC) | **EXE** | build-abacos + teste de tela |
| `Aplicacoes/SQLBackOffice/**.sql`, `Scripts/BackOffice/**.sql` | **BANCO** | aplica-sql (mesmo filtro do `validarDiff` do index.js) |
| `Aplicacoes/Abacos.Net/**` | **SERVICE** | build-service + run-service |
| `Aplicacoes/Abacos.Net/{Abacos.Net.Essentials,Abacos.Net.Data,KplUtil}/**` | **SERVICE + WS** | as duas .sln referenciam esses projetos |
| `Aplicacoes/Webservices/**` | **WS** | build-ws + run-ws |
| `kpl-core/**` | **LIB (manual)** | compilar `kpl-core\KPL.sln` e copiar as DLLs p/ `Aplicacoes/Abacos.Net/lib/Net45/kpl-core/` antes do build-service |

## Fase 1 — Banco (sempre primeiro)
```powershell
scripts\aplica-sql.ps1 -Worktree <wt> -Database ABACOS_344B79D [-Files <lista do detecta>]
```
Aplica os .sql alterados no banco local do teste (o exe/lic e o `connections.config` do service apontam p/ `ABACOS_344B79D`; testes SQL puros podem usar `ABACOS`). `sqlcmd -i` falha com path do scratchpad — o script copia para path simples. Schema local atrasado → criar coluna/tipo só no LOCAL (padrão dos chamados anteriores).

**Regressao da reserva**: se o diff tocar procs do ciclo de reserva (PDSRES*/REV*/CANPED/FATPOS/
AJUSEPRES/SEPMER/ITEPDS/RASPDS/MOVPRO/ATUSALEST/REVRESSAI/NOTFECSAI), rodar
`Scripts/BackOffice/Testes/ReservaRegressao/RodaRegressaoReserva.ps1` nas duas bases locais
apos o aplica-sql; FURO/FALHOU = corrigir antes de seguir (DEVOPS-102304).

## Fase 2 — Build seletivo
- **EXE**: `scripts\build-abacos.ps1 -Worktree <wt> [-Build 106 -Revisao 94] [-GovexpFixRepo <repo principal Cloud>]` — compila pelo **dcc32 em linha de comando, o mesmo caminho do CI/CD** (`ProcessosKPL\kpl-devops\tools\prepararDcc32.js`: junctions em `C:\DCC32` para encurtar a Library Path + `ABACOS.cfg` git-ignored), via `scripts\compila-dcc32.js`. Sem IDE: nada de diálogo do CnPack/BDE travando o build. ON ~40 s, Cloud ~30 s. `-UseIde` volta ao `delphi32 -ns -m` (último recurso). .RES commitados — não rodar brcc32 no `KPLVERSION.RC` (placeholders `#BUILD#`).
  - **`-Q` obrigatório no dcc32** (o script já passa): com a saída detalhada o dcc32 do Delphi 5 estoura access violation `0xC0000005` no Cloud.
  - **`-Build/-Revisao`**: grava `FAbacosBuild/FAbacosRevisao` no `IntMainDtm.pas` SÓ durante a compilação (o exe ON fecha se a versão não bate com a `TGEN_VERCTR` da base local `ABACOS` → hoje `106 94`) e **restaura byte a byte no fim** — nunca commitar esse ajuste. O Cloud local (`ABACOS_344B79D`) abre com 0.
  - **`-GovexpFixRepo`** (Cloud): enquanto o PR 12786 não estiver na baseline, a baseline Cloud não compila (`GOVEXP_NFEGER_L.pas` usa `IN [204, 539]`; conjunto no Delphi 5 ≤ 255). O script copia o arquivo corrigido da branch `KPL_Fix_CompilacaoConjuntoStatus539_CLOUD_98182` **convertido para CRLF** (com LF o dcc32 dá `Line too long (more than 1023 characters)`) e faz `git checkout` dele no fim.
  - Caminho do worktree sempre no formato Windows (`F:\...\wt\X`): comandos nativos quebram com `/` (`Formato de parâmetro incorreto - "DEV"`).
- **.NET avulso** (PrintTemplate, ImpressaoServiceClient, ferramentas fora das 2 .sln do pipeline): `scripts\build-dotnet.ps1 -Projeto <csproj|sln> -OutDir <staging> [-SolutionDir <pasta com .nuget>] [-DebugDeps <csproj>,...]` — ver os gotchas de `SolutionDir` e `bin\Debug`.
- **SERVICE**: `scripts\build-service.ps1 -Worktree <wt> -Ticket <t>` → MSBuild 14.0 na `Abacos.Net.45.sln` (Release, v4.5, OutDir staging). Sai `KPL.Abacos.AbacosService.exe` + **`xAbacosService.exe`** (host console do mesmo ServiceInitiation) + todas as DLLs de worker.
- **WS**: `scripts\build-ws.ps1 -Worktree <wt> -Ticket <t>` → MSBuild na `BuildWebService.Net45.sln` (OutDir `wsUnificado\bin`) + copia os 5 `.asmx` para a raiz + `Web.config` local (o build NÃO gera Web.config).
- Staging: `F:\DEV\<user>\<ticket>\{Abacos|AbacosService|wsUnificado}`.
- **Credencial SQL**: `build-ws.ps1` e `run-service.ps1` leem a senha da variável de ambiente `KPL_SQL_PWD` (usuário em `KPL_SQL_USER`, padrão `kpl`); sem ela os scripts param com erro. Nunca gravar a senha nos scripts.

## Fase 3 — Executar a versão atualizada
- **EXE**: `stage-exe.ps1` + `senha-diaria.ps1` + **`abre-loga-seguro.ps1`** (KPL.ROOT, Abacos.lic 344b79d; usar este, não o `abre-loga.ps1` — ver gotcha abaixo) → ciclo screenshot→ler→agir (ver seção GUI abaixo).
- **SERVICE**: `scripts\run-service.ps1 -Stage <dir> -Database ABACOS_344B79D [-Stop]` → roda **`xAbacosService.exe` em console** (sem instalar serviço Windows). O MainControl carrega os workers do BANCO: `TINT_INTFAC` com `INTF_DAT_FIM IS NULL` + `FRPL_M_TIPINT` com `AssemblyName`/`FullClassNameService` — ligue SÓ a interface em teste (desligue as demais na base local ou aponte um banco com só ela). Log: `C:\KPL\LOG\AbacosService.log` (o script faz tail). Parar: `-Stop` (envia S+Enter/kill).
- **WS**: `scripts\run-ws.ps1 -Stage <dir> [-Port 8088] [-Stop]` → IIS Express. Banco fixo: `Web.config` SEM `Catalog=CENTRAL` faz o `RedirectBD` usar a connection local (Util.VerificarCloud). Smoke: `http://localhost:8088/AbacosWSERP.asmx?WSDL`; chamada SOAP com `ChaveIdentificacao` = `INTF_GUI` de `TINT_INTFAC` (método leve: `ClientesFornecedoresDisponiveis`).

## Fase 4 — Testar e evidenciar
- Tela: ciclo interativo de GUI (abaixo). Service: fixture no banco → observar o log + efeito nas tabelas via sqlcmd. WS: `Invoke-WebRequest` POST SOAP → validar XML de resposta + efeito no banco.
- Sempre confirmar o efeito no banco além do visual/log. Screenshots/logs de evidência no scratchpad.

## Fase 5 — Encerramento
Parar service/IIS Express (`-Stop`), fechar exe, limpar fixtures, limpar `.dcu`/exe do worktree, reportar com evidências. Gotcha novo → atualizar esta skill + `gui-test-abacos.md`.

---

## GUI do ABACOS.exe (método consolidado — NÃO mudar)
Loop: **screenshot → Claude lê o PNG → decide → age → screenshot**.
```powershell
scripts\screenshot.ps1 -OutFile <scratchpad>\NN-passo.png
scripts\ui-acao.ps1 -ActivatePid <pid> -Keys "..."
scripts\ui-acao.ps1 -ActivatePid <pid> -Click <x>,<y> [-Double]
```
- 🔴 **O `abre-loga.ps1` manda login/senha SEM conferir o foco.** Ele dispara as credenciais assim que o processo sobe; se o Abacos ainda não tem janela (ou se outro app rouba o primeiro plano), o texto cai na janela de outra pessoa. Em 06/10/2026 a senha diária foi digitada dentro de um arquivo aberto no Notepad++ do usuário. **Antes de usar, confirmar que a janela em primeiro plano é do PID que o próprio script iniciou, e abortar (encerrando o processo) se não conseguir o foco** — versão com esse guard em `scripts/abre-loga-seguro.ps1` (mesmos parâmetros do `abre-loga.ps1`). Mesma lição do `-ActivatePid`: nunca mandar tecla sem saber para onde ela vai.
- **SEMPRE `-ActivatePid`** — o script aborta se o Abacos não estiver em primeiro plano (desktop RDP é compartilhado; sem isso as teclas caem em outra janela).
- 🔴 **Chamar os scripts de GUI pelo Bash com `powershell -Command "& 'script' ..."`, nunca `-File`** (01/12/2026): com `-File`, `-Click 27,33` chega como texto único (o `[int[]]` não liga, o bloco de clique nem roda e o script sai sem erro e sem imprimir `click (x,y)`), e os passos do `gui-seq.ps1` (`'c:1,2','k:x'`) viram um argumento só. Sintoma: "o mouse se move, mas a janela não reage". Conferir sempre a linha `click (x,y)` na saída.
- **Aviso/Mensagem do Delphi** (`#32770` com título, ex. "Aviso"): `gui-seq -Titulo 'Aviso'` às vezes não acha; `dlg.ps1 -ProcId <pid> -Keys '{ENTER}'` confirma. Mandar `{ENTER}` por `gui-seq` nesse diálogo abriu o menu de sistema (Mover/Fechar).
- **`C:\DCC32` de outro usuário** (junctions para o worktree dele): não apagar; compilar com `KPL_DCC32_BASE='C:\DCC32_<usuario>'` antes do `build-abacos.ps1`.
- **Pasta do `stage-exe.ps1` sem `Abacos.lic`/`ConfigKPL.ini`** → "Arquivo de licença: API de login indisponível". Copiar os dois de uma preparação anterior (ex.: `F:\DEV\<user>\<ticket>_depois_cloud\`).
- Menu: campo de busca no rodapé esquerdo (~x134,y1307 em 3440x1440); itens abrem com **duplo clique** (ENTER não abre); fluxo seguro: 1 clique → screenshot p/ confirmar highlight → duplo clique. Linhas ~16px; erro de ±1 linha abre outra tela (`^{F4}` fecha).
- Login: `abre-loga.ps1` (seleciona e digita usuário/senha); conferir servidor/banco/usuário na barra de status pós-login.
- Grid TdxDBGrid: clicar na linha, marcar com espaço; diálogos `TMxDialogs.Question`: "Não" é default.
- Toolbars TBX não expõem botões via UIA — clique por coordenada do screenshot (original = exibido × 3440/largura exibida).
- **Combos lookup DevExpress (ex.: série de NF no Faturar)**: abrir pela seta e clicar o item **na MESMA ativação de janela** — o `-ActivatePid` entre dois cliques fecha o dropdown. Fazer os dois `mouse_event` num único bloco após um `AppActivate` (sem reativar no meio). Clique no item não funciona se a lista reabriu por reativação.
- **Fluxo da tela Separar mercadorias**: é 2 passos — botão **Separar** (pergunta "Iniciar separação?" → pedido fica azul "Em separação") e só então **Concluir** (dropdown → "Concluir"); "Concluir" fica inerte enquanto o pedido não foi Separado.
- **Foco compartilhado (RDP)**: se a captura falhar com "Identificador inválido" (secure desktop) ou o SendKeys com "Acesso negado" (sessão bloqueada), rodar `scripts\espera-desktop.ps1` em **background** e retomar quando ele terminar — nunca clicar às cegas.
- **Sequência numa ativação só**: `scripts\gui-seq.ps1 -ProcId <pid> -Titulo '<prefixo do título>' -Passos 'c:x,y','dc:x,y','k:teclas','w:ms','s:arq.png'` — ativa a janela (inclusive modal, pelo título) UMA vez e executa tudo; necessário para dropdown/menu (combo lookup, botão Inserir com seta) que fecham na reativação. O clique passa o mouse por perto antes (abas `TdxPageControl` ignoram clique instantâneo). `Esc` em tela de consulta pode FECHAR o form — para trocar combo use clique no texto + `{DOWN}` + `{ENTER}` na mesma sequência.
- **Diálogos sem título** (`#32770`: caixas de erro do Delphi, "Salvar Saída de Impressão como" do Microsoft Print to PDF) não são achados pelo título e às vezes nem aparecem no screenshot, mas **bloqueiam toda a entrada** (a tela "não reage"). `scripts\dlg.ps1 -ProcId <pid> [-Shot arq.png] [-Keys '{ENTER}']` lista, traz para frente, captura e confirma (ex.: `-Keys 'C:\temp\x.pdf{ENTER}'` no salvar PDF).
- **Dataset filho com `Batch = True` (ex.: tarefas do agendador na Configuração de interfaces)**: o "Salvar" da tela filha só guarda em memória; a gravação (e a validação da proc) acontece no "Salvar" da janela pai, e a janela pai não reage enquanto a filha está aberta. Fechar a filha, salvar o pai, confirmar — e sempre conferir no banco (103512, 21/11/2026).
- **Janela modal muda de lugar na 1ª reativação** (e outro app pode ficar por cima): ative uma vez só com screenshot, leia a posição, e só então clique na sequência seguinte. Se o `gui-seq` avisar "foreground não é a janela alvo", não mande teclas — confira a tela antes (o desktop pode estar sendo usado ao mesmo tempo).
- **Login lembra o último usuário**: o campo vem preenchido (ex.: "ADRIANO") e digitar concatena → "Senha incorreta". O `abre-loga.ps1` já seleciona o conteúdo (`{HOME}+{END}`) de usuário e senha antes de digitar (Ctrl+A não funciona no TEdit do D5).
- **Dataset da tela com dados velhos** depois de mexer na fixture: refazer o filtro (Filtrar) antes de marcar/imprimir.
- **Tela Faturar (COMMOV_PEDFAT_L)**: o botão "Filtro" só mostra/esconde o painel; o filtro é aplicado com **Shift+Enter** (`+{ENTER}`) — ENTER sozinho só muda de campo. Marcar o pedido = **clicar na linha + espaço** (clicar na caixa não marca). A janela "Faturamento" continua aberta depois de processar; erro de regra aparece em "Críticas no faturamento" (botão Críticas), não como caixa de erro (trazido do Rodolpho, 102999, 25/11/2026).
- **Sessão RDP desconectada** (`quser` mostra `Disco` na própria sessão; captura falha com "Identificador inválido"): **pausar e aguardar** — rodar `scripts\espera-desktop.ps1` em background e retomar a GUI quando a sessão voltar. Se a espera der erro ou estourar, seguir com o que der (banco/serviço) e deixar as telas pendentes no relato; se a sessão voltar, continuar as telas de onde parou.
- **Abacos fechado ou janela sem foco**: se `ui-acao -ActivatePid` abortar, conferir primeiro se o processo ainda existe (`Get-Process Abacos`) — o usuário pode ter fechado; se fechou, reabrir com `abre-loga.ps1`. Se existe mas não vem para frente (bloqueio de foreground do Windows no `AppActivate`), **reativar a janela antes de agir** com `AttachThreadInput` + `SetForegroundWindow` (sem enviar teclas) e só então mandar a ação.
- **SendKeys perde as maiúsculas na sessão RDP** (Rodolpho, 30/11/2026, WI 99334; provável causa do "KPL.ROOT não funciona" do 103288): `KPL.ROOT` chega como `kpl.root` e a senha diária, em maiúsculas, é recusada com "Senha incorreta"; `+{END}` (Shift) também falha e o `abre-loga-seguro.ps1` não loga. Login que funciona: `Start-Process` do exe e, para cada campo, `[Windows.Forms.Clipboard]::SetText(valor)` + `ui-acao.ps1 -ActivatePid <pid> -Keys ('{HOME}' + '{DEL}'*24 + '^v')` (`{TAB}` depois do usuário, `{ENTER}` depois da senha) e `[Windows.Forms.Clipboard]::Clear()` no fim — a senha nunca fica na área de transferência. Minúsculas e números digitam normalmente.

- **Configuração de interfaces — editor de tag**: duplo clique na linha da tag (grade de baixo) abre o form modal
  `TFrmRPLCFG_INTCFG_M` "Configuração". Ele pode abrir **fora da área visível** (tela com DPI virtualizado: coordenadas de
  janela ≈ metade das do screenshot) e a janela principal fica desabilitada, sem reagir a clique ou tecla e sem aparecer
  no `dlg.ps1` (não é `#32770`). Listar as janelas do PID (`EnumWindows`), trazer com `SetWindowPos` e ativar pelo título
  'Configura'. `Esc` fecha o combo E o editor, sem gravar. O botão **Abrir** abre outro modal ("Interface", cadastro), que
  também bloqueia a principal até ser fechado pelo título dele (103741, 27/11/2026).
- **Dois Abacos.exe na mesma sessão (Cloud + ON)**: o segundo para em "Driver de acesso ao banco de dados (BDE) não está
  instalado" (`dbiInit` falha). Fechar um antes de abrir o outro (103288, 30/11/2026).
- **Senha de procedimento** (ex.: [83] Permitir reenviar NF-e): KPL.ROOT não é aceito; usar um usuário real da base local
  (ADRIANO). Se um aviso de erro roubar o foco no meio da digitação, o resto cai em outra janela (em 30/11 parte da senha
  diária foi parar no terminal) — digitar em passos curtos e conferir a tela antes (103288).
- **Gerenciar NF-e**: `Esc` fecha a tela; o filtro "Notas não finalizadas com críticas" esconde status sem problema
  (ex.: 58) — desmarcar para ver essas notas.

## Gotchas de build/execução (aprendidos do index.js e validados em 01/09/2026)
- **AbacosService NF-e — "recuperação automática"**: o NFe_V4, ao subir, devolve para a fila notas paradas em 11
  ("separada sem envio" → 12) e em 20 ("aguardando autorização" com lote em erro → 45) — inclusive notas antigas de
  outras pessoas — e as manda para a SEFAZ (homologação). Isolar a fila não é só 10/12/45/57: estacionar também 11 e 20
  das UNIN/séries da interface (ou não incluir a série na tag) e, depois da execução, conferir `TGEN_NFEHIS` do período
  para notas fora das fixtures. Em 30/11/2026 isso tocou 33 notas alheias na base ON (restauradas; cópia em `ZZ_103288_BKP_*`).
- **`C:\DCC32` com junctions de outra worktree/usuário**: o `prepararDcc32.js` não troca junction existente (o `rmdirSync`
  falha calado) e o `mklink` dá "Não é possível criar um arquivo já existente". Apagar os links numerados com
  `cmd /c rmdir C:\DCC32\NN` (remove só o link) antes de compilar, principalmente ao alternar Cloud/ON (listas diferentes).
- **`build-abacos.ps1` no PowerShell 5.1** aborta (`$ErrorActionPreference='Stop'` + stderr do node) — chamar
  `node scripts\compila-dcc32.js <wt> [build rev]` direto.
- **NuGet.targets / SolutionDir**: compilar um `.csproj` isolado com `EnsureNuGetPackageBuildImports` falha com "The missing file is ..\.nuget\NuGet.targets" — passar `/p:SolutionDir=<pasta que contém .nuget>\` (ex.: `Aplicacoes\AbacosCloud\` para o PrintTemplate) e `/p:RestorePackages=false` (`packages\` é versionado).
- **HintPath para `bin\Debug` de outro projeto**: ex. `ImpressaoServiceClient` referencia `KplUtil`, `Abacos.Net.ImpressaoService.Interfaces` e `Abacos.Net.DanfeWPF` em `bin\Debug` — sem compilá-los em Debug antes dá CS0246 (`IImpressaoService`, `Danfe`, `ConteudoImpressaoUPSResponse`) até na baseline. `build-dotnet.ps1 -DebugDeps` resolve.
- **Harness .NET** para testar uma DLL sem subir o produto: console compilado com `C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe` referenciando as DLLs do build e executado de dentro do OutDir. Via PowerShell `LoadFrom` os tipos carregam duplicados ("não é possível converter X para X") — prefira o console.
- MSBuild do pipeline: `C:\Program Files (x86)\MSBuild\14.0\Bin\MSBuild.exe` (existe nesta máquina; targeting pack v4.5 instalado). Flags oficiais: `/t:Build /p:Configuration=Release /p:TargetFramework=v4.5 /p:PostBuildEvent="" /p:DebugSymbols=false /p:DebugType=None`.
- **MAX_PATH**: MSBuild 14 estoura 260 chars com os subcaminhos fundos dos projetos (`MSB3491`) — os build-scripts compilam via junction curta `C:\w\<ticket>` automaticamente (o path do worktree em si já basta para estourar).
- **Retry obrigatório**: projetos com `<Reference HintPath=..\bin\Debug\...>` (ex.: NFe_V4 → MailUtils) só resolvem quando a DLL já está no OutDir compartilhado (fallback `{OutDir}` do ResolveAssemblyReference) — por isso o index.js e os build-scripts rodam o MSBuild com 1 retry.
- **Namespace SOAP dos WS**: `http://www.kplsolucoes.com.br/ABACOSWebService` (NÃO é tempuri — SOAPAction errada dá "servidor não reconheceu o valor do cabeçalho"). O run-ws.ps1 já usa o correto.
- **Evidência de que o service está vivo**: não confie só no `C:\KPL\LOG\AbacosService.log` (pode ter histórico antigo/buffer) — confirme via `sys.dm_exec_sessions WHERE program_name LIKE '%AbacosService%'` (mostra as sessões e o banco) e pelos efeitos nas tabelas.
- **Smoke SOAP**: resposta `300022 "chave não autorizada para essa ação"` já PROVA a pilha inteira (IIS→ASMX→RedirectBD→banco→regra de negócio); para teste funcional, use a `ChaveIdentificacao` (INTF_GUI) de uma interface autorizada ao método.
- `packages\` está versionado — sem nuget restore.
- **WS no ONPREMISE: o `.asmx` do staging vem do projeto errado.** O `build-ws.ps1` copia os `.asmx` dos projetos `*_unificado` (correto no CLOUD). No **OnPremise** o projeto vivo do WSPlataforma é o **não-unificado** (`Plataforma\DotNet\AbacosWSApp\AbacosWSAppPlataforma`, único na `BuildWebService.Net45.sln`; o `Plataforma_unificado` está no commit inicial de 2019). Sintoma: HTTP 500 "Não foi possível criar o tipo 'AbacosWSAppPlataformaUnificado.AbacosWSPlataforma'". Correção: após o build, copiar o `.asmx` do projeto não-unificado por cima do staging.
- **Web.config do staging pode vir apontando para produção** (`Data Source=MSSQL.KPL.COM.BR;Initial Catalog=CENTRAL`). Trocar para `.\DESENV` + base local ANTES de qualquer chamada — nunca base de cliente. Sem isso toda chamada SOAP falha.
- **`GetVersion` não funciona local**: `Util.RetornaID` usa Amazon ElastiCache (Memcached) e estoura `TimeoutException: Could not resolve hostname`. Não serve de smoke no OnPremise — usar um método que não chame `RetornaID`.
- **Worker NFe (Abacos.Net.NFe_V4) exige certificado A1 VIGENTE**: a thread de envio falha no `Initialize` (silenciosamente — sem log na pasta `Interface_70`) se o certificado em `TGEN_CERDIG` (por UNIN) estiver vencido; as demais interfaces sobem normalmente. Conferir vigência com `SELECT CERD_DAT_DE, CERD_DAT_ATE FROM TGEN_CERDIG WHERE UNIN_COD=<unin>`. Evidência de que a thread subiu = pasta `C:\KPL\LOG\ABACOS\Interface_70\<data>__EnvioNFE_Normal.log` com registro do dia; NF pendente fica em `TGEN_NFESEF.NFES_COD_STA=10`.
- **Fluxo E2E de pedido de venda** (validado 01/09/2026): WS `AbacosWSPlataforma.InserirPedido` (namespace `www.kplsolucoes.com.br/ABACOSWebService`) → pedido nasce e o `plt.pFecharPedido` roda o fluxo até 17/8/10 conforme config da comercialização. Gotchas de payload: enum `BooleanNull`=`tbneNenhum` (não `bnl*`); de-para de transportadora é `Transportadora [- Servico]` (mandar só `Transportadora` se o `TINT_DEPTRA.DEPT_NMV` for o nome puro); se a interface tiver `REGI_COD>1` (regra de troca de UNIN/lote, ex. "Por Lote"), o lote default pode não bater com a UNIN — desativar temporariamente (`REGI_COD=1`) e restaurar. Fluxo GUI: **Liberar pedidos pagos** (17→13) → **Separar mercadorias** (Separar+Concluir, 13→10) → **Faturar** (série NF-e, 10→11 + gera `TGEN_NOTFIS`/`TGEN_NFESEF`).
- **build-ws.ps1 regenera o Web.config do staging a cada build** e a regex só troca `Data Source=...;user id=...;pwd=...`; o Web.config do ERP_unificado usa `Integrated Security=SSPI` com `Initial Catalog=CENTRAL` (produção!) e NÃO é trocado. Após TODO build-ws, conferir/ajustar a connection para `Data Source=.\DESENV;Initial Catalog=ABACOS_344B79D;Integrated Security=SSPI` e reiniciar o IIS Express (validado 02/09/2026, atividade 99263).
- **`LogFileOn=True` derruba tudo com Memcached**: o `TraceExtension` chama `Util.RetornaID` → ElastiCache AWS ao gravar log → HTTP 500 `TimeoutException: Could not resolve hostname` em qualquer método. No staging local usar `LogFileOn=False`. Mesmo assim os WS `*_unificado` (ERP/Plataforma) chamam `Util.RetornaID` dentro dos métodos e não rodam local; testar E2E pelo projeto não-unificado (copiar o `.asmx` dele para o staging, ex.: `ERP\...\AbacosWSERP.asmx`, `WMS\...\AbacosWSWMS.asmx`) e validar o unificado por build + WSDL.
- **`aplica-sql.ps1` roda `sqlcmd` sem `-I`**: procedures que fazem INSERT em tabela com índice filtrado/view indexada (ex.: `erp.pNotasFiscaisDisponiveis`) falham em runtime com "SET options have incorrect settings: QUOTED_IDENTIFIER". Reaplicar com `sqlcmd -I` (o pipeline aplica com QUOTED_IDENTIFIER ON).
- **Autorização dos métodos é por TIPO da interface** (`FRPL_ValidarAcessoOrigemWS`: `FRPL_M_TIPINT(...).Prefixo` = `[WSAbacos("EWS")]` do WS). Erro `300022 "chave não AUTORIZADA"` = interface de outro tipo; para o WS ERP usar uma interface com Prefixo `EWS` e, para os métodos de despacho, com a tag `INTLGT_USUSIS` (`TINT_INTCFG`/`TINT_TAGINT`). `NotasFiscaisDisponiveis` só lista notas com registro em `rpl.NotaFiscal` (`CodigoInterface`, `DataConfirmacao IS NULL`) — fixture: inserir a linha e apagar depois. Lista `Volumes` depende da tag `EXPNOT_VOLNFE='S'`.
- **O guard do tool PowerShell bloqueia `Remove-Item` em comandos que contenham regex/escapes** (ex.: `\s`); fazer a limpeza de temporários num comando separado ou via bash.
- **Base do diff = `origin/baseline`** (corrigido em 01/12/2026, vindo da copia do Rodolpho): `detecta-alteracoes.ps1` e `aplica-sql.ps1` comparavam com `origin/master`, que fica parado entre fechamentos de sprint (24/10 -> ...) - o detector listava como "alterado" tudo que entrou na baseline depois e o `aplica-sql` aplicava arquivos a mais (5 x 12 no 99263). Os dois aceitam `-Base`; em hotfix `Fix_*` (que nasce da tag) passe `-Base <TAG>` nos dois. Para aplicar exatamente o seu conjunto, `-Files`.
- **Assertiva em mensagem de erro do KPL tem de ser acento-insensivel**: o mesmo texto existe acentuado (`erp.pIncluirPedidoLoteDespachoERP`: "Usuário de integração") e sem acento (`PCOM_C_LOTDESAUT`: "Usuario de integracao"). Um `LIKE '%suario de integra%'` em ASCII puro da **falso negativo** no acentuado. Usar `@msg COLLATE Latin1_General_CI_AI LIKE '%usuario de integracao%'`. Validado 03/09/2026, atividade 99263.
- **Chamar a proc com a assinatura errada da falso PASSOU**: se o teste afirma "nao voltou o erro X", um `is not a parameter for procedure` ou `expects parameter` satisfaz a assertiva sem a proc ter executado. Conferir a assinatura em `sys.parameters` antes, e tratar esses dois textos como FALHOU explicitamente.
- `xAbacosService.exe.config` usa `connections.config` (configSource) — o run-service gera um local apontando o banco do teste. Multi-connection = 1 MainControl por connection string.
- Web.configs de PlataformaML e ExportacaoDados no repo ainda apontam p/ servidores remotos — usar o do ERP (localhost) como base do staging.
- ABACOS.exe: `IntMainDtm` valida build/revisão contra `TGEN_VERCTR` quando ≠ 0 — no fonte do worktree vale 0, ok em base local.
- Serviço Windows real (se necessário): `ServiceName.<TENANT>` (arquivo vazio) ao lado do exe define `AbacosService_<TENANT>`; InstallUtil instala. Preferir SEMPRE o console.
- **`SRVI_IMG` e `image`: `CONVERT(varchar(max), ...)` nele da Msg 529 e ABORTA O BATCH INTEIRO.** Mordeu em 24/09/2026 (99845): a limpeza do fixture ficava no mesmo batch que um `DELETE ... WHERE CONVERT(varchar(max),SRVI_IMG) LIKE '%TESTE%'`; o erro e de compilacao, entao o batch nao roda NADA - inclusive o `UPDATE` de restauracao que vinha antes - e os originais salvos na `#tabela` se perdem quando a conexao fecha. Para casar conteudo em coluna `image`/`text` use `DATALENGTH()` ou guarde o `SRVI_COD` gerado; e ponha a restauracao num batch separado do resto da limpeza, nunca junto de algo que possa nao compilar.
- **Fixture SQL com restore no mesmo batch pode NAO restaurar**: um erro de compilacao adiado (ex.: coluna ambigua num SELECT que referencia tabela temporaria criada no batch, ou alias com palavra reservada como `Restore`) aborta o batch inteiro DEPOIS de os UPDATEs do fixture ja terem rodado, e o bloco de restore fora do TRY/CATCH nao executa. Padrao: guardar os originais numa `#tabela`, e colocar o restore num batch separado (`GO`) dirigido pela `#tabela` (ela sobrevive ao `GO` na mesma conexao do sqlcmd). Validado 16/09/2026 (99760): precisou recuperar os originais lendo o tenant de origem.
