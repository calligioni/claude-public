---
name: paridade-kpl-nord
description: Migra uma tela do KPL (Delphi) pro Nord com paridade total para APOSENTAR a tela. Analisa .pas/.dfm, uso real por tenant, SPs nativas, cria views+Functions, aplica o padrão shell de cadastro e o padrão de grid (todas as colunas + lupa). Trigger: /paridade-kpl-nord <item do menu KPL>
---

# Paridade KPL → Nord

**Objetivo de toda paridade: APOSENTAR a tela do KPL.** Não é "trazer o principal" — é
garantir que tudo que a tela expõe *nos tenants ativos* exista no Nord, e documentar
explicitamente o que ficou de fora (e por quê). Referência viva de execução completa:
cadastro de produto (`COMCAD_PROSER` → commit 39b03bb, `sql/113-115`).

Contexto fixo do projeto: repo Nord em `F:\DEV\adriano.calligioni\NORD`, fonte KPL em
`F:\dev\adriano.calligioni\kpl\Aplicacoes\` (Delphi em `BackOfficeDelphi\`, SPs em
`SQLBackOffice\`). Tenants: SANDBOX (SRVDBSKPL06/ABACOS_344B79D), MIESS
(SRVDBSKPL01/ABACOS_4376CE1), VIVARA (SRVDBSKPL02/ABACOS_369ADFF), RIEDE
(SRVDBSKPL01/ABACOS_406373B). SSOC em 10.250.240.9. Ler também o `CLAUDE.md` do repo
(padrão obrigatório de tela de cadastro) e a memória do projeto.

## Entrada: o ID do inventário (set/2026)

O argumento é o **ID da folha** no inventário do menu do KPL —
`docs/kpl-inventario/menu-kpl.json` (ex.: `MNIFINCADBCOCTA`). Antes de qualquer coisa:

```
node tools/kpl-inventario/status.mjs --next [FIN]    # próxima da fila, se não veio ID
node -e "const i=require('./docs/kpl-inventario/menu-kpl.json');console.log(JSON.stringify(i.folhas.find(f=>f.id==='<ID>'),null,2))"
node tools/kpl-inventario/mark.mjs <ID> --status em-andamento
```

A folha já traz caption, caminho no menu, `formClass`, `unit`, `abre` (forms que a tela
abre — TODOS precisam estar cobertos para a paridade fechar), `permissaoSugerida`, uso e
permissão por tenant. **Isso substitui as fases 1 e 2 abaixo** — só volte a elas para o que
o JSON não tem (sub-abas, botões, filtros, `TabVisible`). Menu do Nord: o módulo é a
sigla do KPL (`fin`, `com`…) em `Front/src/config/menu.ts`; seção = grupo do KPL
("Movimentações · Contas a pagar"); permissão = `permissaoSugerida` (`screen.fin.cad.bcocta`).

Ao fechar (fase 8), a folha é marcada e a **documentação de uso é obrigatória**:

```
node tools/kpl-inventario/doc.mjs <ID>          # cria docs/telas/<mod>/<tela>.md — escrever as seções "(escrever)"
node tools/kpl-inventario/mark.mjs <ID> --status entregue --rota /... --permissao screen.... \
     --sql NNN,NNN+1 --commit <hash> --doc docs/telas/<mod>/<tela>.md [--lacuna "..."]...
node tools/kpl-inventario/status.mjs            # regenera STATUS.md/STATUS.html (commitar junto)
```

Lupa/diálogo que virou `LookupField`/componente: `--status absorvida --absorvida-por "..."`.
O que a paridade não cobriu vai em `--lacuna` (uma por item), nunca só no texto do commit.

**Lacunas padrão de toda tela de lista** (a barra do grid do KPL, `TFrmIntPesquisa`/`IntLocaliza`,
tem mais do que o `DataTable` implementa — registrar SEMPRE, senão o revisor reprova):
- `--lacuna "Exportar por e-mail: a janela 'Opcoes de exportacao' do KPL (TFrmIntExportAux) tambem envia a grade por e-mail (TFrmIntEmail); no Nord a exportacao gera so arquivo (XLSX/CSV) e impressao"`
- `--lacuna "Salvar como (mxAcSaveAs, layouts de colunas nomeados no menu Layouts do grid do KPL) nao existe: o DataTable guarda uma unica visao de colunas por tela no navegador"`
- e os bullets correspondentes em "Diferenças em relação ao KPL" da doc. Exportar/Imprimir em
  si já vêm do `DataTable` (`exportTitle`/`exportFetchAll`) — não reimplementar.

**Gate de revisão** (`tools/kpl-inventario/REVISAO.md`): `entregue` só conta na meta depois
que **outro agente (Fable)** revisa com o checklist e grava `mark.mjs <ID> --revisao aprovada`.
Reprovada vem com `--achado` por item → corrigir na mesma volta, marcar de novo, pedir nova
revisão. Quem entregou não se revisa. O relatório final da entrega precisa conter o que o
revisor vai conferir: onde testou, qual linha do banco conferiu, contagem do typecheck
antes/depois, lista de forms em `abre` e como cada um foi coberto.

**Teste de escrita só em massa própria** (set/2026): toda chamada que grava — inclusive a que
existe só para **provar que a recusa funciona** — vai em registro que você mesmo criou. Nunca
num pré-existente, mesmo no SANDBOX: uma dessas "recusas" passou e avançou o `DOCP_DAT_ALT`
de um documento real, e isso não se desfaz. Crie o registro, exercite tudo nele, remova.

**NUNCA apagar com curinga** (set/2026): `rm *.png`, `rm -rf <dir>` e afins na raiz do repo
são proibidos — a raiz tem dezenas de arquivos NÃO rastreados do usuário (screenshots,
`.zip`, anotações) e o `rm` do Git Bash não passa pela lixeira: um `rm -f *.png` já apagou
~55 imagens dele, sem recuperação. Apague só o que você criou, **pelo nome exato**, e
prefira salvar imagem/temporário no diretório de scratch da sessão, não na raiz.

**Um executor por vez** (set/2026): dois agentes entregando telas ao mesmo tempo no mesmo
working tree se atrapalham — browser compartilhado (um renomeia a massa de teste do outro)
e índice do git compartilhado (um `git reset` apaga arquivo ainda não commitado do outro).
**SÉRIE ESTRITA** (decisão do usuário, 08/09/2026): **um agente por vez** — o executor
termina, o gate dele roda, e só então a próxima folha. Nem revisor em paralelo. O que
motivou: mesmo com revisor sendo "só leitura + commit de 3 arquivos", a convivência
produziu três incidentes reais — um `commit -F` que levou 7 arquivos do executor no índice
compartilhado, abas do navegador roubadas no meio de um fluxo (gerando **achado falso** numa
revisão) e um autostash que deixou conflito nos arquivos gerados do painel. Custo aceito:
cai de ~5 para ~3 folhas por dia. Para paralelizar de verdade um dia, cada agente precisa
de worktree, vite em porta própria (`npm run dev -- --port 5175`) e faixa própria de massa
de teste — sem os três, não vale.

**Commite de WORKTREE PRÓPRIO** (set/2026, o que de fato resolve): o índice do git é do
repositório, não do agente — `--only` reduz o risco e não o elimina. Foi assim que a
revisão de `MNIFINMOVRECLAN` gravou o veredito enquanto um executor tinha os MESMOS três
arquivos do inventário modificados e sem commit no tree principal. Procedimento, testado:

1. `git fetch` e crie o worktree **detached, com base em `origin/master`**, debaixo de
   `.claude/worktrees/` (fora do repo, em caminho com `~1` do Temp, o `add` falha):
   `git worktree add --detach .claude/worktrees/<papel>-<ID> origin/master`
2. Lá dentro: rode `mark.mjs`/`status.mjs`, depois
   `git commit --only <os 3 arquivos do inventário> -F msg.txt`. O `mark.mjs` também
   regenera `ajuda.ts`, `.order` e `README.md` só por fim de linha — **não commite isso**.
3. `git fetch` de novo; se `origin/master` andou, `git rebase origin/master` ali.
4. **`git push origin HEAD:master`** — a `master` local do tree compartilhado não é tocada
   e alcança no próximo `pull --rebase --autostash` de quem estiver nele.
5. `git worktree remove --force <caminho>` + `git worktree prune`. Pasta apagada à mão:
   o `prune` limpa o registro.

Consequência a lembrar: enquanto o tree principal não fizer `pull`, a `auditoria.mjs`
rodada lá mostra folha já carimbada — ela lê o `origin/master` quando existe, mas o
`menu-kpl.json` do disco é o local.

**`git commit --only <caminhos>`, nunca `commit -F` seco** — quando não usar worktree, é o
mínimo. O índice é compartilhado. Um revisor adicionou só os 3 arquivos do inventário e commitou; o índice já
tinha 7 arquivos de um executor (tela, SQL, doc, `CLAUDE.md`) e **tudo foi junto, com a
mensagem errada, e o push saiu**. Nada se perdeu, mas o histórico passou a mentir e o
`--commit` do `mark.mjs` apontava para o commit de outra folha. Commite com
`git commit --only <caminho> <caminho>` ou confira `git diff --cached --stat` antes.
Nunca conserte isso com `--amend` nem force-push: outro agente pode ter feito rebase sobre
o commit — faça commit novo por cima.

**MCP do Playwright fora do ar não dispensa o teste de tela** (set/2026): o
`@playwright/test` está instalado em `Front/` — escreva um script no diretório de scratch da
sessão e dirija o Chromium direto (`http://localhost:5174`, `kpl.root`, senha diária). Foi
assim que a entrega das lacunas transversais verificou 9 de 9 no fluxo de layout **e**
provou uma corrida atrasando a Function de propósito com `page.route` (8 s) — coisa que o
MCP não faz. Nunca escreva "testado" sem ter testado; e nunca deixe o teste de tela de fora
alegando ferramenta indisponível sem antes tentar este caminho.

**Aba própria, re-selecionada antes de cada ação** (set/2026): mesmo com `newPage()`, o
`browser_navigate` do outro agente leva a aba CORRENTE — que pode ser a sua. Guarde a
referência da sua página e re-selecione (`browser_tabs`) antes de cada interação; se a URL
mudar sozinha no meio de um fluxo, volte para a sua aba em vez de continuar no que
apareceu. Isso já produziu **achado falso em revisão**: o botão "Excluir" de um documento
"não abria confirmação" — a aba tinha sido levada para outra rota, o clique caiu noutra
página, e a revisão quase registrou defeito inexistente numa tela que funciona. Antes de
escrever "o botão X não funciona", confirme a URL da aba e repita o passo.

## Checklist (criar uma task por fase)

### 1. Inventário da tela KPL (Explore agent)
- Localizar os forms do item: sufixos `_M` (manutenção/abas), `_D` (DataModule com os
  TMxDataSet/SQL/SPs), `_P` (pesquisa/lista + ações em lote), `_L` (consulta), `_B`/`_V`
  (auxiliares). DFMs usam `TdxPageControl`/`TdxTabSheet` (DevExpress) — grep por
  `TTabSheet` puro retorna vazio.
- Produzir tabela: **cada aba** (Caption, condição de `TabVisible`, tabelas TCOM_*/TEST_*/
  TGEN_*, SPs `P***_C_*`, grid/campos, botões). Não esquecer: sub-abas aninhadas, abas
  duplicadas mutuamente exclusivas por config, e check-grids (fdr sem FormClassName —
  editam `CHCK_CHR_SN` via SP de Update com pACAO S/N).
- **Ações fora das abas**: toolbar do M (2-state Ativar/Desativar, atributos estendidos),
  toolbar do P (copiar, lote, históricos, gerar filhos, exportar), form L (etiquetas,
  preview) e **filtros de pesquisa** do P/L (método `DoAplicarFiltro` monta o WHERE).

### 2. Uso real por tenant (decide o escopo)
- Contagem de linhas por tabela nos 4 tenants via `sys.partitions` (linked servers) —
  NUNCA `SELECT COUNT(*)` em UNION gigante (o MCP bloqueia).
- Flags de visibilidade: `TCOM_CFCEMP` (colunas `CFCE_CHR_SN_*` — schemas variam por
  tenant, conferir colunas antes), `TGEN_TAGESP` (tags `MODCOM-CFG-*`, `PROCFG-*`),
  módulos (`CheckModule`).
- Classificar: **migra** (tem dados OU aba incondicional) vs **fora de escopo** (flag/tag
  OFF em TODOS os tenants — a aba nem aparece no KPL deles; paridade não exige).
  O usuário decide casos-limite; documentar a lista de fora no commit e no arquivo de lição do módulo (`docs/kpl-inventario/licoes/<assunto>.md`).

### 3. Assinaturas das SPs nativas (Explore agent)
- Fonte em `SQLBackOffice\<Área>\<NOME>.sql` (mesmo as `WITH ENCRYPTION` têm fonte no
  repo). Extrair params exatos + convenção de `@pACAO` — **duas convenções convivem**:
  I/A/E (+D toggle ativar/desativar, +V validar) na maioria, e **S/N** nos check-grids
  (ex.: `PCOM_C_FLGPRO`, `PCOM_C_DEP*PR`).
- Gotchas conhecidos: log de alteração exige cabeçalho (`PCOM_C_PLGCAB` → `@pPLGC_COD`);
  lote usa GUID de `tmp.TabelaLigacao` (criar wrapper `WRAP_*` aceitando lista `;` —
  molde: `WRAP_PROLOTFIM` no sql/113); params OUTPUT têm valor inicial ignorado pelo
  Dapper (enviar como INPUT quando for chave de localização); `value:''` em INT vira 0.

### 4. SQL (3 scripts, sempre nos 4 tenants + SSOC)
- `sql/NNN_<item>_paridade_tenant.sql` (USE SANDBOX; idempotente `IF OBJECT_ID...DROP` +
  CREATE): views de leitura com `CAST(NULL AS INT) AS EMPR_COD`, nomes resolvidos por
  JOIN (nunca expor só código), views `vw_Lkp*` pros LookupFields, wrappers `WRAP_*` se
  necessário. Views de UNION multi-nível: colunas genéricas + coluna NIVEL (o front
  mapeia pro nome por nível antes do SubTabCRUD).
- `sql/NNN+1_<item>_paridade_nordfunction.sql` (USE SSOC; MERGE por Label, molde do 105):
  `get*` para as views (whitelist `Parameters` COMPLETA — ela alimenta a lupa) e `put*`
  apontando pras SPs NATIVAS (`Parameters NULL`). Nas colunas de FK, expor o `X_COD` com
  **`IN`** e, na Function da FONTE do lookup, **`LIKE` no campo de nome + `IN` no
  código** — é o que faz o seletor de descrições da lupa funcionar (fase 6).
- `sql/NNN+2_permissao_*.sql` se houver tela nova (MERGE em `SSOC.dbo.Permission`,
  molde do 106). Lembrar o usuário de vincular aos perfis via Admin > Usuários.
- Aplicar: `sql\_deploy_tenant.ps1 -TargetDb <db> -LinkedServer <srv> -Account <conta>
  -Only NNN[,NNN+1 -IncludeSsoc]` — SSOC roda 1x, tenant roda 4x.

### 5. Front — padrão obrigatório (ver CLAUDE.md do repo)
- Tela de cadastro: `CadastroShell` + `CadastroSection` + `FieldGrid`/`useMasterForm` +
  `LookupField` (todo "(cod)" → registrar fonte em `config/cadastros/lookups.ts`) +
  `SubTabCRUD` (emptyConsequence nas sub-tabelas críticas) + `CheckListGrid` (relações
  N:N marcáveis, pACAO S/N). Config declarativa em `config/cadastros/<entidade>.ts`.
  **A config não serve só ao cadastro**: a chave canônica `p<SIGLA>_COD` no `LOOKUPS` e
  as `options` de `type: 'select'` alimentam também o filtro da grid (ver fase 6) — chave
  fora do padrão ou domínio incompleto vira campo sem seletor lá na frente.
- Master save: a proc nativa grava TODAS as colunas — reenviar valores atuais dos campos
  não editáveis (expor na view; molde `handleSalvar` do `CadastroProduto.tsx`).
- Ações de header em outline (nunca sólido): Ativar/Desativar 2-estados com AlertDialog,
  Histórico (modal read-only), ações específicas da tela.
- Rota em `router/index.tsx`, chave em `lib/permissions/catalog.ts` e **UMA entrada
  na árvore `config/menu.ts`** (módulo → seção → tela) — o trilho, o painel e a busca
  ⌘K derivam dela; NUNCA tocar em ModuleRail/ModulePanel/CommandPalette pra tela nova.

### 6. Grid da lista — padrão "todas as colunas + lupa" (OBRIGATÓRIO na paridade)
A tela `_L`/`_P` do KPL tem dezenas de filtros e colunas; no Nord isso vira:
- **View da lista** expõe TODAS as colunas úteis com nomes resolvidos (JOIN marca,
  família, etc.) — versão nova da view, aditiva no final.
- **Whitelist `Parameters` da Function** cobre TODAS as colunas da view → a **lupa**
  (`useFunctionFields` + `GridFilterButton`) oferece qualquer campo automaticamente,
  server-side, com chips pinados. Campo novo filtrável = só ampliar a whitelist.
  Gotchas: usar chaves **"Name"/"Value"/"Condition" com maiúscula** em TODAS as
  entradas (inclusive Offset/Limit — minúscula quebrava o parser; hoje normaliza,
  mas mantenha o padrão); os filtros do KPL viram operadores da whitelist
  (LIKE p/ nome, IN p/ multi-seleção, </>/BETWEEN vira <= + >= pinados juntos).
  Molde completo: `sql/116` (vw_Produtos v4) + `sql/117` (whitelist getProdutos).
- **DataTable**: declarar TODAS as colunas como `ColumnDef` + `defaultHiddenColumns`
  com as que NÃO ficam visíveis por padrão (visíveis = as que a tela já mostrava). O
  botão **Colunas** vira o catálogo completo. `FIELD_LABELS` amigáveis pra tudo.
- Filtros especiais do KPL que não são coluna (ex.: marcador via EXISTS): componente
  próprio na toolbar (`components/grid/MarcadorFilter.tsx` é o molde) + interseção
  client-side ou `PROS_COD IN`.
- Ações em lote da tela P: seleção múltipla por checkbox + barra de lote + wrapper SP.

**Valor do filtro é LISTA, nunca código digitado** (ago/2026). Campo que é FK ou domínio
fixo não pode exigir que o operador saiba o código: a lupa mostra as **descrições** com
busca e multi-seleção (`components/grid/FilterValueSelect.tsx`). Isso é **automático** —
`GridFilterButton` vive dentro do `DataTable`, então toda grid herda. Na paridade você
não escreve componente: garante que a **fonte esteja registrada**.

- Registro central: **`Front/src/config/grid-lookups.ts`**, chaveado pelo **nome da
  coluna da view** (`MARP_COD`), não pelo param da proc. No KPL a sigla é global, então
  registrar uma vez vale pra toda grid, presente e futura.
- Ele é **derivado**: FK sai do `LOOKUPS` (`config/cadastros/lookups.ts`, chaves
  canônicas `p<SIGLA>_COD`) e domínio sai dos `type: 'select'` das configs de cadastro;
  `_CHR_SN` vira Sim/Não por regra de nome. **Consequência pra paridade: registrar bem o
  lookup e o domínio da TELA DE CADASTRO já entrega o filtro da grid de graça.** Só
  precisa de linha explícita a coluna sem par no cadastro (`GRUP_COD`) ou com sufixo, que
  a derivação corta (`PROS_COD_PAI`, `CFOG_COD_CTE`, `CLIF_COD_PAGPRE`).
- O par `X_COD`/`X_NOM` **colapsa num campo só** quando há fonte — "Marca (cód)" + "Marca"
  viram "Marca". Sem fonte registrada nada muda (texto livre), então a degradação é segura.
- **Efeito colateral a conferir na tela**: com o colapso, dois campos podem terminar com o
  MESMO rótulo (`ESTF_COD` "UF (cód)" → "UF" colidiu com `ESTF_SIG` "UF"). Ao migrar,
  abrir a lupa e ler a lista inteira — rótulo repetido se resolve no `FIELD_LABELS`
  ("UF (sigla)").
- Reflexo na whitelist (fase 4): pra o seletor funcionar, expor o **`X_COD` com `IN`**
  (não basta `X_NOM` com LIKE), e a **Function da FONTE** precisa aceitar `LIKE` no campo
  de nome. Fonte sem isso (`getRegioesVenda` só tem Offset/Limit) cai no fallback
  client-side de 500 linhas — funciona, mas **nunca mande condição que a Function não
  declara: o gateway a descarta em silêncio** e a lista parece completa sem filtrar.

### 7. Verificação (browser + banco, sem exceção)

**Em tela de MOVIMENTO, o teste obrigatório INCLUI um registro pela própria tela.** Não
basta abrir, filtrar, usar a lupa e editar: gravar qualquer documento pela tela de
Lançamentos de contas a pagar dava **HTTP 400** desde a entrega original, e passou por
revisão E pelo gate porque toda a massa de teste era criada chamando a proc por SQL. Criar
massa por SQL é bom para VOLUME; provar que a tela grava exige usar a tela. (E o
`gitStatus` do prompt é um retrato antigo: os ~55 PNGs da raiz foram perdidos em 04/09/2026
por outro agente — não investigue de novo, está em [[nunca-apagar-com-curinga]].)
- `npx tsc --noEmit` + `npx vitest run` (atualizar testes de integração se a anatomia
  mudou; falhas pré-existentes: useAuth, KPICard×2, Sidebar suite) + `npm run build`.
- Playwright no SANDBOX (localhost:5174; senha diária kpl.root =
  `SELECT dbo.FGEN_S_GERSEN('KPL.ROOT')` no tenant): cada CRUD novo grava? conferir a
  LINHA NO BANCO via linked server, não só o toast. Toggle 2-estados: ida E volta.
  Log de alteração aparece no histórico.
- Validar num tenant com VOLUME real (ex.: RIEDE) as seções de catálogo grande.
- Restaurar o estado dos dados de teste (desmarcar/reativar o que mexeu).

#### 7.1 Roteiro obrigatório de CADA tela (o que já escapou — ago/2026)
Testar só "abrir um registro existente e salvar" NÃO é suficiente. Percorrer:

1. **CRIAR DO ZERO pela UI** (`/novo` sem `?copyFrom`) — foi o furo do produto e do
   cliente: a tela renderizava VAZIA porque todo grupo era `const grp = registro && (…)`
   e no cadastro novo não existe registro. Regra: o "novo do zero" precisa de um grupo
   próprio (só o master: identificação + classificação + o que for NOT NULL) e de um
   botão **Criar** com `pACAO='I'`; sub-tabelas só depois de existir a chave.
2. **Antes de codar o insert**, listar as colunas obrigatórias da tabela e cruzar com os
   params da proc — evita descobrir uma a uma pelo erro 400:
   ```sql
   SELECT COLUMN_NAME, DATA_TYPE FROM <tenant>.INFORMATION_SCHEMA.COLUMNS
   WHERE TABLE_NAME='<TABELA>' AND IS_NULLABLE='NO' AND COLUMN_DEFAULT IS NULL
   ```
   Numéricos NOT NULL (peso, estoque min/max, qtd por embalagem, cód. pai) precisam de
   **default explícito** ('0'/'1') — campo vazio vira NULL e o INSERT quebra. Lookups
   NOT NULL (marca, família, classe, sub-classe, unidade) viram **validação com
   mensagem** antes de chamar a proc, não erro cru do banco.
3. **Campos OUTPUT que o usuário precisa informar** (EAN/EXT_COD do produto, CGC do
   cliente): Dapper ignora valor inicial de OUTPUT — mandar como INPUT quando preenchido
   e deixar como OUTPUT quando em branco (o KPL gera).
4. **Editar** um registro existente e salvar; **duplicar**; **ativar/desativar** ida e volta.
5. **Grid**: filtro de texto + filtro de relação (marcador) + lupa, aplicados e
   REMOVIDOS em ordens diferentes — o estado não pode "se perder" (lista some ou
   ignora o filtro restante).
5.1 **Lupa, campo a campo**: abrir e LER a lista inteira de campos — nenhum rótulo
   repetido, nenhum "(cód)" sobrando onde já existe seletor. Filtrar por uma FK
   marcando **dois** valores (é o caso de uso do `IN`), conferir na aba de rede que
   saiu `{"condition":"IN","value":"6;12"}` **sem o `display`**, que o chip mostra os
   NOMES e que a contagem bate com o mesmo `IN` rodado na view. Repetir num campo de
   domínio (deve oferecer "Produto/Serviço/Kit", nunca P/S/K) e numa FK cuja fonte não
   aceita LIKE (o fallback client-side não pode mandar `LIKE`).
6. **Listas/combos em ordem alfabética** — as views `vw_Lkp*` saem por código por
   padrão; ordenar por nome.
7. **Telas pequenas** (1366×768 e 1100px): dropdown de marcadores/lupa não pode cortar —
   `max-height` + scroll próprio, e sempre `createPortal` pro body.

Sem esse roteiro, a paridade "passa" e o usuário encontra o erro no primeiro uso real.

#### 7.2 Teste de PREENCHIMENTO TOTAL — obrigatório em TODA tela
Não basta criar o registro com o mínimo. Para cada tela migrada, **preencher
TODOS os campos da tela** (master E cada sub-tabela: endereço, contato, preço,
código, unidade…), salvar, e conferir **campo a campo no banco**. Foi assim que
apareceram, num único teste de cliente+produto (ago/2026), 6 defeitos que o
teste "mínimo" não pegava:

1. **Lookup com linha órfã** — view com LEFT JOIN devolvia código NULL; com a
   ordenação alfabética essas linhas ("—") foram pro TOPO da lista.
   → `runLookup` descarta linha sem código e joga nome vazio pro fim.
2. **View de lookup inexistente** — a Function `getState` apontava pra
   `vw_Global_State`, que nunca foi criada: todo campo de UF respondia 400.
   → Conferir que TODA Function usada pela tela resolve (`OBJECT_ID` da view
   em cada tenant), não só as que você criou.
3. **`SubTabCRUD` não enviava o `prefill`** no insert/update (só no delete):
   a chave do pai (`pENTB_COD`) sumia e a proc recusava. E com `pkAsInput` a
   PK digitada pelo usuário era descartada no insert.
4. **Proc exigindo params que a tela não tinha** (`@pENTE_END_REF`): listar os
   params da proc (`sys.parameters`) e cruzar com os campos da tela ANTES.
5. **Vazio ≠ ausente**: o gateway manda `''` e o INT vira 0 — a proc entende
   "informado" e recusa (`pNOTF_COD`, cidade/estado do exterior). Campo que
   não se aplica ao caso deve ficar FORA do payload, não ir vazio.
6. **Default inventado**: País era input numérico com default 1058 (código
   IBGE) enquanto o `PAIS_COD` do KPL é sequencial (BRASIL = 1) → "país não
   cadastrado". Todo código de domínio vem de lookup, nunca digitado.
7. **Domínio incompleto no select**: `ENTB_CHR_SEX` tem 'E' (Empresa) usado em
   PJ, e o select só tinha M/F → cliente PJ abria com o campo em branco.
   → Conferir os valores REAIS no banco (`GROUP BY` na coluna) antes de fechar
   a lista de opções.
8. **Lookup dependente**: município tem que filtrar pela UF escolhida (a proc
   valida "municipio X não localizado na UF informada"). Toda relação
   pai→filho da tela do KPL precisa do mesmo encadeamento aqui.
9. **Data/hora vazia vira 1900-01-01** (irmão do nº 5, mas o sintoma engana):
   `''` num param `datetime` não é NULL — o SQL converte pra 1900-01-01 e a
   proc lê como preenchido (a `PCOM_C_PROLIS` caía em "Período de promoção
   inválido" porque início == fim). O Delphi manda Null. → `SubTabCRUD` OMITE
   param de `type: 'date' | 'time'` em branco.
10. **Campo da proc fora da whitelist é DESCARTADO em silêncio**: a tela mandava
   o período da promoção, mas o `Parameters` da Function não listava
   `pPROL_DAT_INIPRO`… e o gateway jogava fora — nada gravava e nenhum erro
   aparecia. → Ao ligar campo novo, ampliar a whitelist ANTES de testar
   (conferir `SSOC.dbo.Functions.Parameters` × `sys.parameters` da proc).

#### 7.2.2 Auditoria ESTÁTICA antes de clicar (pega o que o teste manual não vê)
Clicar em 20 sub-tabelas é caro e ainda assim escapa coisa. Antes do browser,
cruze **o que a tela manda** × **os params reais da proc** (`sys.parameters` do
tenant) × **a whitelist da Function**. Três classes de defeito aparecem sem
abrir o navegador — todas encontradas assim no produto/cliente (ago/2026):

1. **Nome de param que a proc não tem** → o campo nunca grava e ninguém percebe.
   A tela mandava `pPROF_QTT_PRAENT` (coluna legada da TCPR_PROFOR) enquanto a
   `PCPR_C_PROFOR` só aceita `@pPROF_QTD_ENTDIA` — o "prazo de entrega" do
   fornecedor era puro enfeite.
2. **Param INPUT da proc que a tela não expõe** → candidato a lacuna de
   paridade; confirme no `.dfm` antes de sair adicionando (a `PCOM_C_PROLIS`
   aceita `pPROL_OBS`/`pPROL_PER`, mas a aba de preço do KPL não mostra
   nenhum dos dois — não era lacuna). Já Fornecedor tinha 4 campos reais
   faltando (Tempo Reposição, Processamento Interno, Qualificado?, Qtd
   conversão) e Contato tinha 2 (Fax, Nascimento).
3. **Param sem DEFAULT que a tela não manda** → o insert nem chega na proc
   ("espera o parâmetro '@pDES1_COD'"). Cuidado: params OUTPUT também contam
   (a `PCOM_C_ASSPRO` exige `@pASSP_NRS_ORD`), então não filtre por direção.

Depois disso, um probe barato fecha a última classe: chamar cada `put*` com
`pACAO='I'` e olhar só a MENSAGEM. "Procedure não preparada para realizar a
ação informada" = a proc é **check-grid (S/N)** e a tela está mandando I —
o registro nunca foi criado. Qualquer outro erro (FK, param faltando) já prova
que a ação é válida. Achados assim: `PCOM_C_PROUNI` (Unidades de negócio, que
é REQUISITO DE COMPLETUDE da tela), `PCOM_C_ATRCLI` e `PCOM_C_PROHIE`.

**PK de sub-tabela vai como INPUT em alteração e exclusão.** O Dapper ignora o
valor inicial de parâmetro OUTPUT (ver a memória do projeto), então mandar a PK
como OUTPUT na edição faz a proc receber NULL e responder "[X] não
encontrado(a)" — isso quebrava a edição de TODAS as sub-tabelas com PK
surrogate (preço, imagem, contato, fornecedor…) e só aparece se você testar
EDITAR, não só incluir. OUTPUT só no insert, pra receber o código gerado.

**Coluna binária (imagem, anexo) precisa de wrapper base64.** O gateway só
trafega parâmetro escalar como texto; a proc nativa quer IMAGE/VARBINARY. Molde:
`WRAP_IMGPRO_B64` (sql/134) — recebe `VARCHAR(MAX)`, converte com
`CAST(N'' AS XML).value('xs:base64Binary(...)','VARBINARY(MAX)')` e, em
alteração sem arquivo novo, **relê o binário atual** pra editar a descrição não
apagar a imagem. No front, `type: 'file'` do `SubTabCRUD` (base64 +
`fileExtField` pro campo de tipo). Conferir no banco por `DATALENGTH` e pela
assinatura do arquivo (PNG = 0x89504E47), não só pelo toast.
Pra MOSTRAR o arquivo já gravado ao editar (o KPL mostra), criar uma view
separada que devolve o binário em base64 (`vw_ProdutoImagemArquivo`, sql/136) e
buscá-la **sob demanda** ao abrir o modal (`filePreview` no FieldDef) — nunca
trazer binário na view da lista, que roda a cada render da tela.

Sub-tabela check-grid no `SubTabCRUD` precisa de **três** coisas juntas:
`insertAction="S"` + `deleteAction="N"` + `pkAsInput` — ela não tem PK
surrogate, a chave é o par (pai, item). Sem `pkAsInput` o componente manda a
chave do pai como OUTPUT com valor 0; e no delete é preciso mandar também a
coluna do ITEM, senão a proc reclama do param que falta. Testar o toggle **ida
e volta** (marcar e desmarcar) — foi na volta que esse último apareceu.

#### 7.2.1 O gateway injeta `pEMPR_COD` e FILTRA todo SELECT por `EMPR_COD`
Dois comportamentos do `FunctionBusiness` que **não aparecem no payload** e
custam horas se você procurar o bug só na proc:

- **Write**: se a proc tem `@pEMPR_COD`, o gateway injeta o valor resolvido do
  JWT. Para o super-usuário `kpl.root` isso era **0**, que não é empresa: a
  proc não acha a config por empresa, devolve NULL nos OUTPUTs e grava NULL em
  coluna NOT NULL. Sintoma clássico → mensagem genérica do CATCH
  ("Erro ao inserir informações de [X]") com o erro real engolido.
- **Read**: todo `vw_*` que não começa com `vw_Global_` era filtrado por
  `ISNULL([EMPR_COD],0) = @EMPR_COD`. Com 0, o Nord só enxergava o que ele
  mesmo gravou — no SANDBOX, 57 produtos e 190 preços vindos do KPL ficavam
  **invisíveis na tela** (a aba parecia vazia com o dado no banco).

Regras que saíram disso: view de leitura SEMPRE expõe `CAST(NULL AS INT) AS
EMPR_COD` (nunca `SELECT *` de tabela do KPL, que vaza o EMPR_COD real); e sem
empresa no JWT o gateway usa a empresa real do tenant no write e não filtra no
read. Ao investigar "gravou pela proc mas falha pela tela", **rode a proc com o
usuário de aplicação do tenant** (`ProductAccountConnection` no SSOC dá host,
DbApplicationUser e senha) e replique os params EXATOS do payload + os
injetados — foi o que isolou o `pEMPR_COD=0`.

#### 7.3 A tela do KPL é a REFERÊNCIA de toda correção (não invente)
Ao corrigir qualquer defeito destes, a resposta não sai da cabeça nem do banco
sozinho: **abrir o `.dfm`/`.pas` da tela original e copiar o comportamento**.
O `.dfm` responde exatamente o que costuma faltar:

- **Ordem e agrupamento dos campos** — a sequência do KPL é a que o operador já
  tem na mão (ex.: UF ANTES do município; foi corrigido nessa ordem).
- **Rótulo real** do campo (o `Caption`, não o nome da coluna).
- **Valores de combo** — os `Items.Strings` ou a query do `TMxDBLookupCombo`
  dão o domínio COMPLETO (foi assim que se descobre um 'E' que faltava).
- **Campo condicional** — `Visible`/`Enabled` amarrado a outro campo diz quando
  esconder (cidade/estado do exterior só com país ≠ Brasil; sexo não se aplica
  a pessoa jurídica).
- **Lookup dependente** — o `MasterSource`/`DataSource` do combo filho mostra a
  dependência (município filtrado pela UF).
- **Obrigatoriedade** — o que o KPL valida antes de gravar.

Fluxo ao achar um bug: erro na tela → params da proc (`sys.parameters`) →
**`.dfm` da tela do KPL** → corrigir no Nord no mesmo comportamento → retestar
pela UI → conferir a linha no banco. Pular o passo do `.dfm` é o que gera
default inventado (o 1058 do país) e combo com domínio pela metade.

### 8. Entrega
- **Documentação de uso** (`doc.mjs <ID>` → preencher `docs/telas/<mod>/<tela>.md`): para
  que serve, onde fica, antes de começar, passo a passo, campos, mensagens, diferenças em
  relação ao KPL. Escrita para o operador, na linguagem da tela. Sem ela o `mark.mjs`
  recusa `entregue`.
- `mark.mjs <ID> --status entregue …` + `status.mjs` (ver "Entrada" no topo). O JSON, o
  STATUS e a doc entram **no mesmo commit** da tela.
- Commit único descritivo (o que entrou, SQL aplicado onde, o que ficou fora e por quê)
  na `master` + push (pipeline). Mensagem via arquivo (`git commit -F`) — aspas na `-m`
  quebram no PS 5.1.
- Registrar a lição da folha no arquivo do assunto em `docs/kpl-inventario/licoes/` (integracao, financeiro, cnab, padroes-de-tela, processo-e-verificacao…) — **NÃO no `CLAUDE.md`**, que é carregado em todo agente e foi enxugado em 03/10/2026 de 935 KB para 24 KB. No `CLAUDE.md` só entra regra TRANSVERSAL nova, em uma ou duas linhas, apontando para o arquivo de lição. Atualize também a memória do projeto (gotchas de SP descobertos).
- Avisar o usuário: vincular permissões novas aos perfis e conferir o pipeline no Azure
  DevOps (PAT local expirado); a tela do KPL só pode ser desligada depois disso.
