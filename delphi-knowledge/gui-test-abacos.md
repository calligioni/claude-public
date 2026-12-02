# Testar telas do ABACOS.exe fim-a-fim (build + execução + automação GUI)

Receita usada pela skill `/testar-kpl` (`~/.claude/skills/testar-kpl/`, ex-/testar-tela-kpl). Validada em 31/08/2026 (DEVOPS-98014, tela COMMOV_ALTTRA_L).

## Build do exe a partir de um worktree

Pipeline oficial (`buildProcess/project/index.js:224-235`):
1. `brcc32.exe KPLVERSION.RC` e `brcc32.exe Resources\Templates.RC` — **desnecessário** se os `.RES` já estão commitados (é o caso do repo atual).
2. `delphi32.exe -ns -m <worktree>\Aplicacoes\BackOfficeDelphi\Principal\ABACOS.dpr` — IDE em modo make; exe sai em `Principal\Abacos.exe` (`.dof` com OutputDir vazio).
- O `.dpr` referencia units por **path relativo** → compila os fontes do worktree; componentes de terceiros vêm do Library Path do registro (`HKCU\Software\Borland\Delphi\5.0\Library`).
- Build completo ~1361 units: minutos na primeira vez. Não commitar `.dcu`/exe.

**Caminho preferido desde 02/10/2026 — dcc32 do CI/CD** (`testar-kpl\scripts\build-abacos.ps1` → `compila-dcc32.js`):
- `ProcessosKPL\kpl-devops\tools\prepararDcc32.js` monta junctions curtas em `C:\DCC32` (a Library Path de 2.398 chars estoura o dcc32 do D5; junction mantém a precedência das duas versões do DevExpress) e gera o `ABACOS.cfg` (git-ignored). Sem IDE → sem diálogos de CnPack/BDE travando.
- `dcc32 -Q ABACOS.dpr`: **`-Q` obrigatório** — com saída detalhada o dcc32 dá access violation 0xC0000005 no Cloud.
- Versão para abrir na base local: `-Build 106 -Revisao 94` grava `FAbacosBuild/FAbacosRevisao` no `IntMainDtm.pas` só durante a compilação e restaura (nunca commitar).
- Baseline Cloud sem o PR 12786: `-GovexpFixRepo` copia o `GOVEXP_NFEGER_L.pas` corrigido (conjunto ≤ 255) **em CRLF** (LF → "Line too long") e restaura com `git checkout`.
- Erros típicos de edição que o dcc32 pega: "Field definition not allowed after methods or properties" (declarar métodos novos depois dos campos, ex. antes de `private`); `StrToFloatDef` não existe no D5.

## Conexão com o banco

- Alias BDE é **dinâmico** (`IntMainDtm.pas:510-540`, `TMxDynamicAlias`), criado em runtime com servidor/banco/login lidos do **`Abacos.lic`** no diretório do exe (cifra XOR, chave em `IntCryptFile.pas`; tags `SERVIDOR/BDABACOS/LOGIN/PASSWORD`).
- Sem `.lic`, o exe pede o "id do Ambiente" (InputBox) e consulta a API cloud (`ConfigKPL.ini [APILOGIN]`).
- **Atalho**: copiar o `Abacos.lic` funcional do worktree principal (`F:\DEV\adriano.calligioni\KPL\...\Principal\`), que aponta p/ ambiente 344b79d → `.\DESENV` / `ABACOS_344B79D` (SQL local).

## Login sem credenciais do banco

`KPL.ROOT` / `KPL.SUPORTE` / `KPL.OPERACOES`: senha **diária** validada no cliente (`IntLogin.pas:309-320` → `TKCSys.GeraSenhaDiario`, `IntEspecial.pas:13053-13126`). Reproduzida em `scripts/senha-diaria.ps1` (validada em 31/08/2026; a chave e o alfabeto do algoritmo ficam nas variáveis de ambiente `KPL_SENHA_DIARIA_CHAVE` e `KPL_SENHA_DIARIA_COD36`). O usuário só precisa **existir** em `TACE_USUSIS` (cod -1/-2/-3) e não estar bloqueado. `KPL.ROOT` tem AcessoGeral → vê todos os menus.

**Gotcha PowerShell**: não nomear função `Rsn` — colide com o alias nativo `rsn` (Remove-PSSession); alias tem precedência sobre função.

## Validação real (31/08/2026 — DEVOPS-98014)

Ciclo completo executado com sucesso: build do worktree `Erros-KPL` (delphi32 -ns -m, exit 0, exe 34,5MB) → staging `F:\DEV\adriano.calligioni\98014` → login KPL.ROOT/senha diária no 344B79D → busca de menu → tela COMMOV_ALTTRA_L → botão novo clicado → diálogo confirmado → `TCOM_ALTTRA.ALTT_CHR_STA` '1'→'0' + log no pedido, verificados via sqlcmd. Fixture e artefatos limpos.

## Execução e automação

- Staging padrão da equipe: `F:\DEV\<user>\<ticket>\` com `Abacos.exe` + `Abacos.lic` + `ConfigKPL.ini`.
- Requer a sessão RDP **ativa** (checar `quser`); as janelas abrem no desktop do usuário.
- Ciclo: screenshot (`scripts/screenshot.ps1`) → Claude lê o PNG → age (`scripts/ui-acao.ps1`: SendKeys/clique por coordenada) → screenshot.
- Toolbars TBX/DevExpress (TMxDBItem) **não expõem botões via UIA** → clicar por coordenada calculada do screenshot.
- Framework FlaUI existente (referência): `F:\DEV\adriano.calligioni\KPL-AutomationTests`.

## Navegação de menu

Descobrir em `ABACOS_MENU.pas` o handler `mni*Click` que chama `CreateFormBase('<TFrmForm>')` e subir a cadeia de parents no `ABACOS_MENU.dfm` para obter os captions. Ex.: `TFrmCOMMOV_ALTTRA_L` = Comercial → Movimentações → Pedidos → Expedição → "Alterar transportadora de pedidos". Em Cloud não há gate de permissão para abrir forms (`ChecarLicenca` só bloqueia On-Premise).

## Banco local para o teste

- Aplicar as procs da branch no `.\DESENV\ABACOS_344B79D` via `sqlcmd -E` (copiar o .sql para path simples — `sqlcmd -i` falha com o path do scratchpad).
- Fixtures identificáveis (texto `FIXTURE-<ticket>`) e limpeza obrigatória ao final.

## Gotchas validados em 09/09/2026 (DEVOPS-94906, tela Check-out por palete)
- **Versao do exe x TGEN_VERCTR**: `TFrmIntMainDtm.CheckVersion` exige igualdade exata de versao/build/revisao com a linha ativa (`VERC_CHR_STA = 9`) de `TGEN_VERCTR`; divergencia mostra aviso e o exe ENCERRA. O fonte do worktree tem `FAbacosBuild := 0; FAbacosRevisao := 0` (IntMainDtm.pas ~503). Para rodar em base local: carimbar os dois valores com os da base (344B79D = 106/53; ABACOS = 106/94), compilar, e `git checkout -- IntMainDtm.pas` ANTES do commit. Nunca commitar o carimbo.
- **Janelas da tela abrem centralizadas na TELA** (nao no MDI) e caem sobre a metade direita, onde o usuario trabalha; sao top-level do processo. Usar um EnumWindows por PID (script `janelas.ps1` no scratchpad: lista classe/titulo/rect e move por titulo) para trazer cada form/dialogo (`TFrmGENLOC_SELREG_L` "Selecao de registros", `TFrmGENBAS_USUPAS_B` "Senha", `#32770` "Responda", `TFrmCOMCAD_PDSANO_P` "ANOTACOES") para a metade esquerda antes de clicar.
- **Desktop compartilhado**: o usuario digitando na outra janela rouba o foreground entre dois cliques; `ui-acao.ps1` aborta (correto). Repetir a acao com `Start-Sleep 2-4s` antes; sempre conferir o efeito no banco depois de cada clique, nao so o screenshot.
- **Check-out por palete**: F2 seleciona o caixa (dialogo de selecao), F6 habilita o campo do palete (`edtCaixa`), ENTER carrega; bipagem = campo "Codigo de barras padrao" (`PROS_BAR`, produto com `PROS_CHR_SN_CHKOUT = 'S'`) + ENTER. O campo NAO limpa sozinho apos a bipagem: mandar `^a{DEL}` antes do proximo codigo. Botao "Liberar faturamento" pede senha gerencial (acesso 100; KPL.ROOT + senha diaria funciona) e abre ANOTACOES (nao modal): selecionar a linha, Liberar, confirmar "Sim" (default e Nao).
- **344B79D atrasado**: `FCOM_M_CARPREPRN` local tinha 3 parametros e o FATIMP_B da master chama com 2 ("insufficient number of arguments") - reaplicar a funcao do repositorio. Nao tinha `CPLP_QTF_CHKFAT`/`PALETEHIS`/`TCOM_CHKVER` (aplicar os scripts do chamado antes).
- Faturamento pelo caixa 02 ("CAIXA 02 - NFE 4.0") sai direto (sem dialogo) para pedidos da UNIN 4.

## Gotchas validados em 02/10/2026 (loop Sprint 3 — itens 8, 11, 22)
- **Helpers da skill testar-kpl**: `gui-seq.ps1` (sequência inteira numa ativação, focando a janela/modal pelo prefixo do título; clique com hover), `dlg.ps1` (diálogos `#32770` sem título: lista/captura/confirma), `espera-desktop.ps1` (background até o desktop voltar a ser capturável).
- **Dropdown/menu fecha na reativação**: abrir a seta e clicar o item (combo lookup, botão "Inserir ▾") no MESMO `gui-seq`. `Esc` numa tela de consulta pode fechar o form; para trocar combo: clique no texto + `{DOWN}` + `{ENTER}` na mesma sequência.
- **Abas TdxPageControl** ignoram clique instantâneo — mover o mouse para perto, esperar e clicar (o gui-seq já faz).
- **Diálogo invisível bloqueando tudo**: caixa de erro do Delphi ou "Salvar Saída de Impressão como" (Microsoft Print to PDF) às vezes não aparece no screenshot e a tela "não reage" (nem Ctrl+F4). Listar as janelas do PID (`dlg.ps1`) antes de concluir que o clique falhou.
- **Login lembra o último usuário** → digitar concatena e dá "Senha incorreta"; selecionar o conteúdo com `{HOME}+{END}` antes (Ctrl+A não funciona no TEdit do D5). Já corrigido no `abre-loga.ps1`.
- **GNRE (Gerenciar lotes da GNRE)**: com agente de impressão (Cloud) "Imprimir Guia" vai para a fila com o template 74 (Gnre.zip), não para o layout Fortes. Sem agente: marcar o lote com espaço, "Imprimir Guia" → "Responda" Sim → PrintDialog → Microsoft Print to PDF → salvar via `dlg.ps1 -Keys 'C:\temp\x.pdf{ENTER}'`. Lote com `GNRE_STR_MESANOREF` vazio dá "Invalid variant type conversion" (BDE devolve '' como NULL no `.Value`). A tela filtra pelo ambiente (`GNRE_CHR_AMB`) configurado.
- **Dataset com dados velhos** após mexer na fixture: refazer o filtro antes de marcar/imprimir.
