---
name: syncKPL
description: Sincroniza o Nord com o que o KPL mudou desde o último commit sincronizado do origin/baseline — varredura (telas novas e alteradas, fora da tela, assinaturas SQL), triagem com prova definida, loop de executores + gate com paridade TESTADA, integração, deploy nos 86 bancos, SSOC, push e avanço do marco. Trigger: /syncKPL [--ate <sha|origin/baseline>] [--so-varredura]
---

# /syncKPL — sincronia KPL → Nord

O Nord aposenta telas do KPL, mas o KPL continua evoluindo. Esta skill repete o ciclo feito em 19–20/11/2026
(ce7995134 → 194d698c0, master 7c83e19ff): **tudo o que o KPL mudou desde o último sync tem de existir no
Nord, inclusive nas telas já aprovadas, com paridade TESTADA**, implantado nos 86 bancos e publicado.

Você é o **COORDENADOR**: não implementa nem revisa; despacha, consolida, integra e publica.

## Âncoras (leia antes de qualquer passo)

- Repo Nord: `F:\DEV\adriano.calligioni\NORD`. A árvore principal fica ATRÁS do origin e é compartilhada —
  trabalhe SEMPRE num worktree do `origin/master` (passo 1). Leia o `CLAUDE.md` do worktree inteiro.
- KPL: `F:\dev\adriano.calligioni\kpl`, ramo `origin/baseline`. **Nunca toque o working tree dele** (é checkout
  de outra pessoa, com mudanças locais): só `git -C <kpl> fetch/log/show/diff/archive` por SHA.
- Estado da sincronia (no repo Nord): `docs/kpl-inventario/sincronia/`
  - `kpl-baseline.json` — `commit` = último SHA do KPL sincronizado; `tecnicos` = regex de commits só técnicos.
  - `estado.json` — por folha: `pendente | tecnico-a-confirmar | bloqueado | herdado | implementado | nao-se-aplica`.
  - `varredura-<B0>-<H>.json`, `fase0-*.md`, `triagem/<ID>.md`, `provas/<ID>.md`, `gate-*.md`.
- Ferramenta: `tools/kpl-inventario/sincronia.mjs [--ate <rev>] [--avancar]` (gera também `SINCRONIA.html`).
- Painéis: 8765 servido de `.claude/worktrees/painel/docs/kpl-inventario`, 8766 de `.claude/worktrees/portais/...`
  (`python -m http.server <porta> --bind 0.0.0.0`). Atualize copiando `STATUS.*` e `SINCRONIA.html`.
- Memória do projeto: `loop-sincronia-kpl.md` (decisões do dono) — leia.
- Modelos de briefing: `briefing-executor.md`, `briefing-gate.md`, `briefing-integrador.md` nesta pasta.

## Decisões do dono que valem sempre (19/11/2026)

1. Mudança que depende de objeto/coluna/parâmetro novo do KPL ainda não nos 86 → **COLUNA-BANDEIRA EM TEMPO DE
   EXECUÇÃO**: o MESMO corpo, aplicado uma vez nos 86, detecta pelo catálogo a cada chamada e funciona antes e
   depois do release, **sem redeploy e sem recusar**. Decisão no deploy (view/IF por versão na instalação) REPROVA.
2. Folhas só técnicas (regex `tecnicos`) fecham **em lote** com um gate único que lê o diff completo.
3. **Paridade TESTADA**: prova que compara com o KPL e confere o banco, com controle positivo e sabotada, **e teste
   pela própria tela** antes do gate. Diff lido não é prova.
4. **PGEN_C_NOTFIS é ignorada** (não levantar o risco do A7 de novo).

## Passos

### 0. Pré-condições
- `git -C <kpl> fetch`; `git -C <NORD> fetch`. Sem processo de outra sessão nas portas que for usar.
- Bloqueadas da sincronia anterior (`estado.json` status `bloqueado`): meça pelo catálogo (só SELECT em sys.*) se
  o objeto do KPL já chegou ao SANDBOX/DEVOPS001; se chegou, volte a folha para `pendente` (entra nesta rodada).

### 1. Worktree e varredura
```bash
cd F:/DEV/adriano.calligioni/NORD
git worktree add .claude/worktrees/sync-<AAAAMMDD> -b sync-<AAAAMMDD> origin/master
```
- Extraia o fonte do KPL nos dois commits para o scratchpad (o `parse-menu.mjs` lê disco):
  `git -C <kpl> archive <rev> Aplicacoes/BackOfficeDelphi Aplicacoes/SQLBackOffice | tar -x -C <SP>/kpl-<rev>`.
- `node tools/kpl-inventario/sincronia.mjs --ate origin/baseline` → itens de menu novos, folhas tocadas, fora da
  tela, SQL, não-Delphi; `estado.json` reabre folha com commit novo.
- Se houver item de menu novo: copie `docs/kpl-inventario/uso-tenants.json` da árvore principal (não versionado)
  e rode `KPL_SRC=<SP>/kpl-<H>/Aplicacoes node tools/kpl-inventario/parse-menu.mjs`; confira por programa que só
  entraram as folhas novas (o resto do `menu-kpl.json` idêntico); restaure `fonte.kplSrc` para o caminho do repo
  (edite com a ferramenta Edit — o Bash colapsa barra invertida) e acrescente `fonte.kplCommit`; apague a cópia do
  `uso-tenants.json`. Commit.
- Confira a ferramenta contra o bruto: contagem de folhas tocadas/técnicas plausível; rode 2x (idempotente).
- `--so-varredura`: pare aqui e relate.

### 2. Fase 0 — dois analistas SÓ LEITURA (paralelos)
- **Fora da tela**: units alteradas que não são form próprio/filho (classes base, DTMs, utilitárias) → folhas por
  herança/uses; .NET, webservices, serviços → fluxo que o Nord usa. Saída `fase0-fora-da-tela.md`.
- **Assinaturas SQL**: para cada objeto nativo alterado que o Nord referencia (refaça a lista no worktree):
  parâmetros e colunas B0×H → QUEBRA / PARIDADE / HERDADO / NEUTRO; destaque "o Nord APAGA dado ao salvar"
  (parâmetro novo com default gravado na 'A'). Saída `fase0-assinaturas-sql.md`.
- Commit dos dois no ramo.

### 3. Fase 1 — triagem (dois analistas, por módulo; um deles mede prontidão nos 86)
Para cada (folha, commit funcional): classe (HERDADO | MUDAR | NAO-SE-APLICA), prontidão (PRONTA | AGUARDA-RELEASE
→ coluna-bandeira), **prova** (oráculo/vitest/transação desfeita, base, o que conferir). Tela nova: só escopo.
Prontidão: por catálogo nos 86 (`SSOC.dbo.ProductAccountConnection` só colunas não-credenciais; OPENQUERY em
sys.parameters/sys.columns; OBJECT_ID de 4 partes mente). Saídas `triagem/<ID>.md`, `triagem-*.json`,
`prontidao-86.csv`. Consolide no `estado.json` (campo `triagem`), commit, atualize os painéis.

### 4. Apresente ao dono e PARE
Resumo curto: telas novas, contagens, o que o Nord já apaga/diverge HOJE (por nº de bases), ondas propostas
(S1 = divergência atual nos 86; S2 = coluna-bandeira dos que apagam dado; S3 = resto; S4 = bloqueadas sem base de
prova), decisões pendentes. **Só siga com o OK do dono**, que inclui as bases de prova (SANDBOX `ABACOS_344B79D`,
DEVOPS001 `ABACOS_21761A8` — cada base só com OK explícito) e, se ele der, deploy nos 86 + push.

### 5. Loop de execução
- Gate em lote (`briefing-gate.md`, modo LOTE) já em paralelo: técnicas + folhas inteiras não-se-aplica.
  Aplique os vereditos no `estado.json`; reprovada volta para MUDAR com o achado.
- Até **2 executores** (`briefing-executor.md`), cada um num worktree próprio do ramo de sync, uma base cada.
  Agrupe por módulo; mantenha juntas as folhas que são o mesmo form em 2 menus e as que partilham motor.
- Executor entregou → confira que teve **teste pela tela** e **bandeira em tempo de execução**; se não, devolva
  antes do gate. Depois, **gate** (`briefing-gate.md`, modo RAMO) na mesma base, com o executor parado.
- Reprovou → correção. **Executor com contexto > 500k tokens: abra um NOVO** com o arquivo do gate como briefing.
  Re-gate pelo mesmo gate (se < 500k). Sem "aprovo com ressalva"; [DIFERENCA] evitável reprova; a diferença
  pré-existente também, se der para igualar ao KPL.
- `mark.mjs --lacuna` volta `nord.revisao` da folha para pendente → o gate tem de reaprovar (`--revisao aprovada`)
  e conferir que nenhuma outra folha mudou de veredito.
- Aprovado → `git merge --no-ff <ramo>` no ramo de sync (você). Consolide `provas/<ID>.md` (linhas `status:` e
  `evidencia:`) no `estado.json`; folha sem prova possível por falta de objeto em qualquer base de prova →
  `bloqueado` com evidência. Rode `sincronia.mjs`, commit, atualize os painéis.

### 6. Integração, deploy e SSOC
Despache o integrador (`briefing-integrador.md`): merge do origin/master, numeração sql sem colisão, typecheck /
vitest / build, deploy nos 86 com foto e conferência por corpo, SSOC na ordem (Function que depende de objeto só
depois dele nos 86; 1 MERGE por Function; 670 só aditivo; `-Conferir` rc 0), varredura Function→objeto nos 86,
STATUS regenerado, commit. Ele NÃO faz push.

### 7. Publicação
- `git fetch`; `git merge-base --is-ancestor origin/master HEAD` → `git push origin HEAD:master` (fast-forward).
  Push = produção: só com a autorização do dono deste ciclo.
- `node tools/kpl-inventario/sincronia.mjs --avancar` (bloqueadas não seguram; ficam no estado), commit e push
  (fast-forward) desse avanço.
- Painéis: copie `STATUS.html/.md` e `SINCRONIA.html` para os worktrees `painel` e `portais` (não faça checkout
  neles se tiverem arquivos gerados modificados); confira por `curl`.
- Memória: acrescente o estado em `loop-sincronia-kpl.md` (SHA, 86/86, placar, bloqueadas).
- Relatório ao dono: SHA, deploy, placar (implementadas / herdadas / não-se-aplica / bloqueadas), o que mudou para
  o operador, pendências.

## Regras que custaram caro no 1º ciclo (não repetir)
- Coluna-bandeira decidida no deploy → em tenant que recebesse o release depois, o cadastro RECUSARIA salvar.
- Executores entregaram sem teste pela tela; o gate achou 4 diferenças que só a tela mostra.
- Script de tela salvou fornecedor REAL (3330): massa sempre marcada, id > foto, limpeza por id exato; replicação
  bloqueada no navegador; nunca cadastro real.
- Prova que "a nativa recusa" desfez a transação inteira e os passos seguintes gravaram fora dela: cada recusa
  da nativa em transação própria.
- `fechar-lacuna.mjs` só fecha [DIVIDA]; para [DIFERENCA]/[DEFEITO DO KPL] use o script do lote (`tools/sinc-b/
  fechar-defeito-kpl.mjs --balde …`) sob o lock do inventário.
- A tela do KPL que o botão abre pode NÃO ser o form que a triagem supôs (Leilão de Frete abria
  `TFrmCOMGEN_PEDSAI_V`): confirme no `.pas` qual form o clique cria.
- `sql/406` inteiro é recusado pela guarda de regressão (outro arquivo é o último criador do WRAP_NFEIMP): deploy
  por objeto (`-OnlyObjects`) quando um arquivo cria vários objetos e só um mudou.
- DEVOPS001 pode estar atrás do master (N4/O14 de impressão): tolerância por base, listada no relatório.
- Commit de prova não sabe o próprio SHA: `evidencia:` cita o commit anterior ou é atualizada no commit seguinte.
- Relatórios de agente ≤ 8 linhas; detalhe em arquivo. No máximo 2 executores + 1 gate.
