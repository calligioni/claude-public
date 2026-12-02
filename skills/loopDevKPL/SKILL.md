---
name: loopDevKPL
description: Roda o loop de desenvolvimento KPL de um conjunto de work items (sprint/quadro do DevOps) — monta a fila, corrige no Cloud e no OnPremise, testa nas bases locais, finaliza cada WI no DevOps e deixa os PRs abertos na baseline. Uma vez iniciado, vai até o fim da leva sem parar e sem perguntar se segue. Uso: /loopDevKPL <sprint/quadro ou lista de WIs> [--analise | --exec]
---

# Loop de desenvolvimento KPL

## 🎯 Objetivo da skill: uma vez iniciado, o loop vai até o fim sozinho

**Depois que o loop começa, ele não para, não pergunta se segue e não devolve a vez ao usuário para
pedir autorização de continuidade.** Entregar a leva inteira é o objetivo — não entregar o primeiro
item e perguntar o que fazer. Terminou um item, começa o próximo **na mesma resposta**, sem
"Sigo?", "Posso continuar?", "Quer que eu faça o próximo?" ou qualquer variação disso.

A diferença que importa: **pedir permissão para continuar não é a mesma coisa que estar bloqueado.**

- **Pedir permissão → nunca.** Acabou um item, emenda no próximo. Dúvida que dá para resolver lendo
  o código, resolve. Estimativa estourou, registra e segue. Um item falhou, registra o estado real e
  continua pelos outros.
- **Bloqueio real → para, e só nos quatro casos da seção "Quando parar e chamar o usuário"**, no fim
  deste arquivo. Mesmo aí, parar é parar *naquele ponto*: havendo outro item que ande sozinho, anda.

O usuário interrompe quando quiser — mensagem dele tem prioridade sobre tudo isto. Mas o silêncio
dele **não** é motivo para parar.

**Relato:** informar o progresso ao terminar cada item é esperado e desejável. O que não se faz é
transformar o relato em pedido de permissão. Relata e emenda no próximo.

---

Esteira de ponta a ponta de uma leva de work items. Duas fases: **análise** (planos + perguntas, sem tocar em nada)
e **execução** (corrigir, testar, finalizar, fechar PRs). Cada fase é retomável: o estado vive no arquivo do loop,
não na conversa — depois de um `/clear` ou de uma compactação, basta reler `planos/LOOP_<ID>.md` e continuar.

Skills usadas dentro do loop: `/testar-kpl` (build + teste) e `/finalizar-atividade-kpl` (DevOps).

## Argumentos
- `/loopDevKPL Sustentação Sprint 3` ou `/loopDevKPL Features Sprint 3` → monta a fila pelo quadro/sprint.
- `/loopDevKPL 93601 96663 99445` → fila só com esses WIs.
- `--analise` → só a fase 1. `--exec` → pula para a fase 2 (planos já existem).
  **Sem flag: roda as duas fases, direto, sem perguntar qual.**

## Constantes
- Org `onclickbr`. Work items no projeto **"Onclick - Produtos"** (`Onclick%20-%20Produtos`).
  Quadros: `Onclick - Produtos\Onclick - Sustentacao\Sprint N` e `Onclick - Produtos\Onclick - Features\Sprint N`.
  Sprint atual do quadro: `GET .../Onclick%20-%20Produtos/<Team>/_apis/work/teamsettings/iterations?$timeframe=current`
  (times: `Onclick%20-%20Sustentacao%20Team`, `Onclick%20-%20Features%20Team`).
- Repos: **Cloud** `F:\DEV\adriano.calligioni\KPL` (repoId `0b67e1f6-21ee-482a-98f3-2a99787266f3`),
  **OnPremise** `F:\DEV\adriano.calligioni\KPLOnPremise` (repoId `8e38e17b-99ba-4144-b907-bc11018c6229`).
  Branches nascem da `baseline`; PR → `baseline`, título `[SPRINT N] <branch>`.
- Worktrees em `F:\DEV\adriano.calligioni\wt\<WI>_cloud` e `<WI>_on`.
- **PAT**: ler o cifrado (DPAPI) com `PAT="$(powershell -NoProfile -File "$LOCALAPPDATA/orca-autoswitch-devops/ler-pat.ps1")"`
  no próprio comando, sem exibir nem ecoar. Só se não houver (sai 1, vazio), pedir ao usuário na conversa.
  **Nunca gravar o PAT em texto puro em disco nem na memória.** Trocar o PAT: `salvar-pat.ps1` na mesma pasta.

## Regras invioláveis (valem nas duas fases)
1. **Base de cliente é SOMENTE LEITURA.** Só `SELECT`, sempre com `SET NOCOUNT ON; SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;`.
   Nada de INSERT/UPDATE/DELETE/EXEC/DDL/XEvents/`-i`. Análise de performance em produção: **só DMVs e plano em cache**
   (uma consulta de comparação queimou 55 s de CPU na produção em 05/10/2026).
2. **Teste só em base local** `.\DESENV`: ON = `ABACOS`, Cloud = `ABACOS_344B79D`. Fixture com `BEGIN TRAN`/`ROLLBACK` e limpeza.
3. **Alteração de tela = abrir a tela no exe** e evidenciar com screenshot. Compilar não basta.
4. **Reimplementar em cada repo**, nunca copiar arquivo de um para o outro (Cloud e ON divergem).
5. **SQL é ISO-8859-1 (CRLF)** — conferir `file --mime-encoding` antes e depois; editar com `sed`/python bytes, nunca Edit/Write.
   `.cs` é UTF-8 com BOM.
6. **Webservice ativo = o que a `Aplicacoes/Webservices/BuildWebService.Net45.sln` DAQUELE repo compila** (usuário, 25/11/2026).
   **Cloud**: os `*_unificado` (ERP_unificado, PlataformaML_unificado…); nunca alterar `ERP/`, `ExportacaoDados/`,
   `ExportacaoDados_unificado/`. **OnPremise**: os **não-unificados** (`ERP/`, `Plataforma/`, `PlataformaML/`, `WMS/`,
   `ExportacaoDados/`, `TaxOne/`); nunca alterar os `*_unificado` (têm `NAO_ALTERAR.md`). Na dúvida, abrir a `.sln`.
7. **Nunca** commitar ajuste de versão do `IntMainDtm` nem artefato de build (`.dcu`, exe, bin/obj).
8. **Script para produção**: eu preparo, quem executa é o processo oficial. Entregar travado no banco (`USE` + guarda) e idempotente.
9. **Versão nos cabeçalhos = última versão GERADA de cada repo** (usuário, 25/11/2026), confirmada no passo 2.0:
   Cloud = última tag `V50B0106Rxxxx` (sem sufixo); ON = última tag `*_ONPREMISE`, sem o sufixo. Os dois códigos
   **são diferentes** (ex. 25/11/2026: Cloud R0140, ON R0124). Vale para o `Versão : …` de procs/scripts de chamado **e**
   para a linha nova no histórico (`<TABLE>…</TABLE>`) do cabeçalho de **todo `.pas` alterado** — mesmas colunas das
   linhas anteriores. Nunca copiar o número de cabeçalho de outro WI nem usar "a próxima" versão.

---

# FASE 1 — Análise (sem alterar nada)

### 1.1 Montar a fila
Pelo WIQL, os itens do quadro/sprint atribuídos ao usuário, fora de Done/Removed/Closed.
**Mostrar a lista e seguir** — sem esperar confirmação; se algo não devia estar ali, o usuário
interrompe. Conferir contra o print do quadro quando ele mandar um — WI que voltou para sprint
anterior não aparece no quadro atual e sai da fila.

### 1.2 Dossiês
Um `planos/<loop>/dossies/NN_<WI>.md` por item: todos os campos, descrição/repro/critério de aceite em texto,
comentários em ordem, relações, e os anexos baixados em `dossies/anexos/`. Ler também os WIs **pai/filho e os citados**
nos comentários (um "já foi feito no WI X" muda o veredito).
**Dossiê tem dado de cliente: não commitar.**

### 1.3 Instruções da rodada
Gerar `planos/<loop>/_INSTRUCOES_ANALISE.md` com: fontes, regras de banco, formato de saída e as particularidades da leva
(ex.: PBI pede desenho de solução e regras de negócio em aberto; Bug pede causa raiz).

### 1.4 Rodar um agente por item, em paralelo
Cada agente: só leitura, gera `planos/<loop>/NN_<WI>_plano.md` no formato
**Entendimento → Evidências e causa (com `arquivo:linha` nos 2 repos) → Plano de correção → Plano de teste → Perguntas → Riscos**,
e responde com veredito, estimativa revisada e perguntas.
Vereditos: `CÓDIGO (Cloud+ON | só Cloud | só ON)`, `SEM CÓDIGO`, `DEPENDE`.
Sempre conferir se a correção **já está na baseline** (outro WI pode ter resolvido) antes de planejar código.

### 1.5 Consolidar
- `planos/<loop>/00_RESUMO_E_PERGUNTAS.md`: placar (veredito, horas WI → revisada, observação-chave) + achados que afetam outros itens.
- `planos/<loop>/RESPOSTAS_LOOP.md`: **o arquivo que o usuário preenche.** Cada pergunta em linguagem de negócio:
  situação em 2-4 linhas → opções A/B/C → recomendação com o porquê → linha `RESPOSTA:` em branco.
  Nada de jargão sem explicação. No chat, entregar só o resumo e apontar o arquivo.
  ⚠️ Marcar quais perguntas são **bloqueantes** (sem elas a entrega sairia errada) e quais não.
  As bloqueantes são o caso legítimo de parar e esperar. Nas demais, seguir a recomendação e
  registrar a pendência. **Respondidas as bloqueantes, a fase 2 roda inteira sem perguntar mais
  nada** — se o usuário responder algo no meio, reaplicar nos itens que ainda não começaram e
  corrigir o que já saiu.

---

# FASE 2 — Execução

### 2.0 Preparar
1. Ler as respostas e aplicar nos planos. Em branco ou "não sei" → segue a recomendação e **registra como pendência**.
2. Conferir que o PAT cifrado existe (`ler-pat.ps1` sai 0); pedir na conversa só se não houver.
3. Criar `planos/LOOP_<ID>.md`: fila com uma linha por item (WI, tipo, quadro/sprint, estado, h, ticket, cliente,
   descrição, **status no loop**, branch ON, branch Cloud, PRs), o processo, as decisões do usuário e os gotchas.
   **Esse arquivo é atualizado a cada item** — é o que permite retomar o loop.
4. `git fetch` nos 2 repos; registrar o commit da `baseline` de cada um e conferir se master e baseline batem.
   **Confirmar o código de versão dos cabeçalhos (regra 9) em todo início de loop** e registrar no `LOOP_<ID>.md`:
   ```bash
   git -C F:/DEV/adriano.calligioni/KPL fetch --tags -q && git -C F:/DEV/adriano.calligioni/KPL tag --list "V50B0106R*" | grep -v ONPREMISE | sort -V | tail -1        # Cloud
   git -C F:/DEV/adriano.calligioni/KPLOnPremise fetch --tags -q && git -C F:/DEV/adriano.calligioni/KPLOnPremise tag --list "*_ONPREMISE" | sort -V | tail -1  # ON (tirar o sufixo)
   ```
   Mostrar os dois no relato do início do loop ("Versão dos cabeçalhos: Cloud R0140 · ON R0124") — se o usuário
   corrigir, vale a correção dele.
5. **Fechar primeiro os itens sem código** (SEM CÓDIGO / já na baseline): campo técnico, comentário ao Renan, task, estado.

### 2.1 Por item com código
1. **Worktree + branch** da `baseline` nos repos que o plano indicar:
   `KPL_Feature|Fix_<Descricao>_CLOUD|ON_<WI>`.
2. **Implementar** conforme o plano. Delphi: ler `.pas` **e** `.dfm` juntos e a base em `~/.claude/delphi-knowledge/index.md`.
   Mudança de proc com parâmetro novo: **conferir todos os chamadores** e manter o comportamento antigo quando o parâmetro não vier (default).
3. **Testar com `/testar-kpl` — GATE OBRIGATÓRIO (usuário, 20/11/2026: "todo desenv tem que testar telas, banco,
   AbacosService e webservice se foi alterado").** Rodar `detecta-alteracoes.ps1` nos DOIS worktrees e montar a matriz
   componente × repo no `planos/LOOP_<ID>.md`. **Cada componente alterado, em cada repo, precisa de evidência própria:**

   | Alterou | Teste obrigatório | Evidência |
   |---|---|---|
   | `.sql` (banco) | aplicar na base local do repo (Cloud `ABACOS_344B79D`, ON `ABACOS`) + T1..Tn + regressão do comportamento antigo | saída dos testes (antes × depois) |
   | `.pas`/`.dfm` (tela) | compilar o exe **e abrir a tela no exe** pelo loop de GUI, exercitar o que mudou | screenshots + efeito no banco |
   | `Aplicacoes/Abacos.Net/**` (AbacosService) | build + **xAbacosService em console** com só a interface em teste ligada, fluxo real | log do serviço + efeito no banco/arquivos |
   | `Aplicacoes/Webservices/**` (WS) | build + **IIS Express local**, chamada SOAP/REST real | XML/JSON da resposta + efeito no banco |

   - **Processos auxiliares (usuário, 25/11/2026):** para cada objeto **existente** que foi alterado (proc, função,
     dataset/tela, classe .NET), mapear **todos os chamadores** nos 2 repos (`git grep` em `.sql`, `.pas`/`.dfm`, `.cs`,
     scripts) com `arquivo:linha`, registrar a lista no `LOOP_<ID>.md` e **testar cada processo que passa pelo objeto**
     (ex.: alterou `PFAT_P_FATURA` → testar todos os faturamentos que a chamam), não só o fluxo do WI.
   - "Compilou" não é teste. Teste de componente que **não** foi alterado não substitui o do alterado.
   - Componente que não deu para testar num repo (ex.: dado local que impede) = registrar o motivo, cobrir o máximo
     por outro caminho e **avisar no relato**; nunca omitir.
   - Sem a matriz preenchida, **não** chamar a `/finalizar-atividade-kpl`. Os prints da tela vão para o guia PDF.
   Confirmar o efeito **no banco**, não só o visual.
4. **Mostrar ao usuário** o que mudou e as evidências antes de finalizar.
5. **`/finalizar-atividade-kpl`**: push, branch no WI, PR → baseline `[SPRINT N]`, campo técnico, guia PDF,
   **POP na base de conhecimento do Desk** (só operadores, PDF anexo, passo 5b da skill), comentário ao Renan
   citando o guia e o nº do POP, task de horas em Done, **Effort no PBI/Bug** se estiver vazio, WI na sprint corrente.
   Registrar o nº do POP na linha do item no `LOOP_<ID>.md`.
6. **Atualizar `planos/LOOP_<ID>.md`** e passar ao próximo.

### 2.2 Fechamento da leva (só quando o usuário mandar)

Esta é a **única** etapa que espera ordem — e não é parada do loop: o loop termina com todos os
itens entregues e os PRs abertos na baseline. Completar PR e levar baseline → master é ato
irreversível sobre o repositório comum, então sai por ordem explícita do usuário.
0. **Se a leva tocou reserva/estoque/faturamento**: rodar
   `Scripts/BackOffice/Testes/ReservaRegressao/RodaRegressaoReserva.ps1` nas DUAS bases locais
   (com as procs da leva aplicadas). Exit 1 = nao fechar (DEVOPS-102304, 64 asserts/base).
1. Completar os PRs na `baseline`: **Cloud primeiro, depois ON**, um a um, resolvendo conflito. `transitionWorkItems=false`.
2. Levar `baseline` → `master` nos 2 repos e conferir que o conteúdo ficou igual.
3. Limpar os worktrees dos PRs fechados.
4. Conferir que todo WI terminou no nome do usuário, na sprint certa e no estado combinado.

---

## Quando parar e chamar o usuário

Esta lista é **curta e fechada** — é a exceção ao Objetivo do topo. Fora destes quatro casos, o loop
não para e não pergunta se segue:

- Decisão não respondida no arquivo de respostas.
- Item marcado `DEPENDE` cujo bloqueio não foi resolvido (ex.: cliente não respondeu) — **não começar**.
- Qualquer escrita em base de cliente ou deploy.
- Conflito de PR que exija decisão de negócio.

Parar aqui é parar **naquele ponto**, não abandonar a leva: se der para seguir pelos outros itens
enquanto o usuário responde, seguir e deixar o bloqueado registrado no arquivo do loop.

Casos que **não** estão na lista e portanto não param o loop:

- **Estimativa estourando** → registrar o número novo no arquivo do loop e continuar; avisar no
  relato, não pedir aval.
- **Item que falhou ou travou** → registrar o estado real (sem maquiar), seguir pelos demais e
  relatar no fim da leva.
- **Dúvida que eu mesmo consigo resolver lendo o código** → resolver e registrar o que foi assumido.

## Gotchas acumulados
- **Compilar o Delphi**: `scratchpad/compila-wt.js <wt> [build rev]` (dcc32 do kpl-devops, `-Q` obrigatório — a saída
  detalhada estoura access violation no Cloud). ~45 s, sem IDE.
- Exe compilado do worktree nasce com versão 0/0; a base local está em 106/94 (ON) — ajustar `FAbacosBuild/Revisao`
  **só localmente** antes do build e reverter depois.
- **GUI**: formulário modal só recebe teclado quando a janela é ativada pelo título dele; sempre `-ActivatePid`;
  itens de menu abrem com **duplo clique**; combo DevExpress precisa dos 2 cliques na mesma ativação.
- **Task do WI**: reusar a filha que já existir (não criar outra); `Custom.Reprova` é obrigatório;
  `RemainingWork` tem de ficar vazio no Done; `Horasefetivas` é exigido para mover para Done.
- **Effort fica no Bug/PBI**, não na Task — sempre preencher se estiver vazio.
- **`workItemRefs` no POST do PR já cria o link** — não adicionar `ArtifactLink` de PR depois (o PATCH é atômico e falha inteiro).
- Git Bash `sed` normaliza CRLF→LF: restaurar com `sed 's/$/\r/'` e validar com `git ls-files --eol` = `w/crlf`.
- `sqlcmd` com path do scratchpad falha: copiar para path simples e usar `MSYS_NO_PATHCONV=1`.
- Assertiva em mensagem de erro do KPL tem de ser acento-insensível (`COLLATE Latin1_General_CI_AI`).
- Chamar proc com assinatura errada dá **falso PASSOU** ("is not a parameter for procedure" satisfaz um "não deu o erro X") —
  conferir `sys.parameters` antes.

## Checklist final da leva
- [ ] Todos os itens com status final em `planos/LOOP_<ID>.md`
- [ ] PRs completados na baseline (Cloud e ON), sem conflito pendente
- [ ] baseline → master nos 2 repos, conteúdo igual
- [ ] Worktrees limpos
- [ ] WIs no nome do usuário, na sprint certa, no estado combinado, com Effort e task em Done
- [ ] Pendências (itens adiados, respostas "não sei", scripts aguardando deploy) listadas no arquivo do loop
