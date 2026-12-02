---
name: analiseKPL
description: Analisa um work item KPL nos papéis de ARQUITETO e PO — fluxo atual ponta a ponta nos repos Cloud e OnPremise (arquivo:linha), impacto real em todos os clientes (varredura SOMENTE LEITURA nas bases de produção via SSOC), opções de desenho com recomendação, precedência, rollout sem mudança de comportamento, riscos e estimativa — refina com o usuário e, após o "grave", escreve a análise ABAIXO da descrição atual do WI. Use quando o usuário pedir "análise de arquiteto", "análise de PO", "análise de impacto em todos os clientes", "analise o WI X antes de desenvolver" ou /analiseKPL <WI>.
---

# Análise de arquitetura e impacto (Arquiteto + PO) de um WI KPL

Peça que vem **antes** do desenvolvimento. Resultado: uma análise que qualquer dev pega e executa, gravada
**abaixo da descrição** do WI, e um `planos/ANALISE_<WI>.md` que o `/loopDevKPL <WI>` usa no lugar da fase 1.

Origem: análises feitas à mão em 2026 (ex.: WI 103091 — indPres/indIntermed por subcanal). O que deu certo
nelas está aqui; o que deu errado virou gotcha.

## Argumentos
- `/analiseKPL 103091` — um WI.
- `/analiseKPL 103091 "minha ideia: opção padrão em todos os clientes buscando da comercialização…"` — o texto
  após o número é a **hipótese do usuário**: ela é o ponto de partida do desenho, não algo a ser substituído.
  Avaliar com honestidade (concordar quando é boa, apontar o furo quando tem — com evidência).
- `--sem-prod` — pula a varredura em produção (quando o tema não tem dado mensurável).

## Constantes
- Org `onclickbr`, WIs no projeto **"Onclick - Produtos"**. PAT: ler o cifrado com
  `PAT="$(powershell -NoProfile -File "$LOCALAPPDATA/orca-autoswitch-devops/ler-pat.ps1")"` no próprio comando
  (nunca exibir nem ecoar); só se não houver (sai 1, vazio), pedir na conversa. Não gravar o PAT em texto
  puro em disco/memória; passar por variável de ambiente no próprio comando.
- Repos: Cloud `F:\DEV\adriano.calligioni\KPL`, OnPremise `F:\DEV\adriano.calligioni\KPLOnPremise`. Ler sempre
  em `origin/baseline` (`git fetch` antes; `git show origin/baseline:<arquivo>`, `git grep … origin/baseline`).
- Produção (somente leitura): SSOC `10.250.240.9` (`ssocAdmin`) → `OPENQUERY`/`EXEC (…) AT SRVDBSKPL01/02/06`;
  tenant→banco no CENTRAL. Ver memória `acesso-banco-prod-tenants.md`.
- Gravação no WI: `scripts/grava_analise.py` desta skill.

## Regras invioláveis
1. **Base de cliente é SOMENTE LEITURA**: só `SELECT`, com `SET NOCOUNT ON; SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;`.
   Nada de INSERT/UPDATE/DELETE/EXEC de proc/DDL/XEvents. Consulta pesada: limitar (`TOP`, janela de datas, últimos N
   pedidos) e preferir agregados — a varredura roda em ~90 bases.
2. **Nada é alterado no código** nesta skill. Nada de branch, worktree ou commit.
3. **Nada é gravado no WI antes do "grave" explícito do usuário.** Mostrar o resumo primeiro.
4. **Gravar ABAIXO da descrição** (nunca substituir), via `grava_analise.py` (teste de `rev` + marcador idempotente).
5. Cloud e ON divergem: analisar os dois e dizer onde diferem (ex.: proc duplicada no arquivo do ON).
6. **Nunca** ler/usar como referência os WS descontinuados (`Webservices/ERP/`, `ExportacaoDados/`, `ExportacaoDados_unificado/`).
7. Nome de cliente e números de produção vão no WI (é interno), mas **sem dado pessoal** (CPF, e-mail, endereço).

---

## Passo 1 — Dossiê do WI
- `GET …/workitems/<WI>?$expand=all`: título, tipo, tags, estado, sprint, Effort, `rev`.
- **Texto do item: ler todos os campos de texto do tipo**, mesmo que o primeiro pareça suficiente (vindo da cópia
  do Rodolpho, 01/12/2026):

  | Tipo | Campos |
  |---|---|
  | Bug | `Microsoft.VSTS.TCM.ReproSteps` + `Microsoft.VSTS.TCM.SystemInfo` + `Microsoft.VSTS.Common.AcceptanceCriteria` |
  | PBI | `System.Description` + `Microsoft.VSTS.Common.AcceptanceCriteria` |

  Campo vazio também é informação. Um PBI sem critério de aceite vira pergunta em aberto.
- Comentários em ordem (`…/comments?api-version=7.0-preview.3`), anexos (baixar e ler: prints, XML, planilha).
- **WIs pai/filho/relacionados e os citados nos comentários** — "já foi feito no X" muda tudo.
- Ticket Deskmanager (campo `Custom.615f4c84…` ou `##MMYY-NNNNNN` na descrição): ler o chamado e o histórico.
- **Já está na baseline?** `git log origin/baseline --grep <WI>` e pelos objetos citados — nos dois repos.
- Escrever o problema em 3-5 linhas **na língua do usuário do sistema** (o que ele vê/quer), e as perguntas que o
  WI deixa em aberto. Elas viram a seção "Respostas às perguntas do item".

## Passo 2 — Fluxo atual ponta a ponta (visão de arquiteto)
Rastrear o dado do nascimento à saída, nos dois repos, com `arquivo:linha`:
- **Onde nasce**: tela Delphi (`.pas` + `.dfm`: campo, dataset, SQL do dataset, params Insert/Update/Delete),
  integração (WS ativo / OpenAPI / AbacosService), script de configuração.
- **Toda tela citada leva o caminho de menu completo**, conferido no `ABACOS_MENU.dfm`. Os `Caption` dos
  `mni…` são aninhados: siga do item até a raiz e não pule nível. No 102981 o caminho saiu sem o nível
  "Pedidos" e o Renan teve de corrigir antes de mandar ao cliente. O caminho certo era: Comercial e Faturamento ›
  Movimentações › Pedidos › Análise de estoque › Reverter reserva de estoque.
- **Onde é gravado**: proc `P…_C_…` (assinatura, defaults, ramos I/A/E), tabela e coluna, quem mais chama a proc
  (`git grep` em `.pas`, `.cs`, `.sql` — **todos os chamadores**).
- **Onde é consumido**: views/procs de saída (XML NF-e: `PGOV_V_NFE…`), relatórios, WS.
- **Cópias/derivações**: cópia de pedido, back-order, nota de presente, devolução, complementar/ajuste — é aí que
  regra nova costuma "sumir".
- **História**: `git log -S<coluna>` / `git log --follow` — por que é assim hoje (ex.: coluna removida em 2014 por
  outra exigência). Evita propor de volta o que já foi descartado.
- Listas de domínio (`F…_M_…`) e regra fiscal/legal envolvida (NT SEFAZ, layout) — conferir quem depende do valor
  (CFOP, tributação, natureza) antes de dizer "só muda a tag".
- **Quando o WI é Bug, mostrar a causa raiz.**
  - Aponte o ponto exato do defeito com `arquivo:linha`, nos dois repos.
  - Explique por que ele produz o sintoma descrito.
  - Diga desde quando o defeito existe: `git log -S` do trecho, e o WI/PR que o introduziu.
  - Confirme com dado real sempre que der. No 104004, `TCOM_LOGPDS` e `TEST_MOVPRO` mostraram a sequência que a
    análise automática tinha errado.
  - Sem causa demonstrada no fonte ou no dado, diga que é hipótese e o que falta para confirmar. Análise que veio
    pronta no WI também é hipótese até ser conferida: no 104004 a origem do "current coun…" estava errada.

## Passo 3 — Impacto em todos os clientes (visão de PO, com número)
Pular só com `--sem-prod` ou quando não houver dado mensurável (dizer por quê).

**3.0 Comece pela base do cliente que reclamou.** Rode a consulta só nela antes de varrer as outras: isso confirma o
sintoma com dado real e mede o custo. Se a consulta demorar ou pesar na base piloto, reescreva antes de levar às
~87. Tenant → banco no CENTRAL; ver a memória `acesso-banco-prod-tenants.md`.

**3.1 Varredura.**
- Montar **uma** consulta de agregado por base (ex.: por canal/subcanal × valor atual, nos últimos 30 mil pedidos
  faturados) e rodar em todas as bases `ABACOS%` ativas pelo SSOC. Registrar quantas responderam (ex.: 86/90) e
  quais falharam.
- Classificar os clientes: **afetados hoje** (o erro acontece), **mudariam de comportamento** com cada opção,
  **casos que quebrariam uma trava nova** (ex.: JNAKAO com 3.521 NF-e autorizadas em uma combinação que uma crítica
  bloquearia) e **configurações mistas** (ex.: um subcanal usado para loja física e site).
- Resultado em tabela curta: cliente | situação | volume | o que fazer no pós-deploy.

**3.2 Clientes OnPremise: impacto não mensurado.** A varredura só enxerga as bases Cloud.
- Liste os clientes OnPremise conhecidos como **"impacto não mensurado"**: AREZZO, AFTERCLICK e os que aparecem nos
  pacotes `F:\buildProcess\ON_PREMISE_*` e nos WIs com área ou tag ON.
- Diga em que versão cada um está, quando souber, e o que o suporte precisa conferir com ele.
- Se o WI nasceu num cliente OnPremise, deixe isso em destaque: o número da varredura não inclui o próprio cliente
  que reclamou.

## Passo 4 — Desenho (arquiteto)
- 2-3 opções reais, cada uma com: onde mora a configuração, onde a regra é aplicada (gravação × saída), custo,
  risco, e como cada cliente do Passo 3 fica. Recomendar uma, com o porquê.
- Princípios que repetidamente se mostraram certos:
  - **Padrão que não muda nada na liberação** (ex.: coluna `NULL` = "usar da comercialização"); quem quer muda.
  - Configuração no nível que **o registro realmente grava** (ex.: subcanal, não canal).
  - **Precedência explícita** (ex.: valor do pedido > subcanal não-nulo > comercialização > padrão fixo), inclusive
    para inclusão × alteração.
  - Aplicar na **gravação** quando o valor precisa ficar visível/editável e sobreviver a cópias; na saída só quando
    não houver alternativa.
  - Parâmetro novo em proc **com default**, preservando chamadores antigos.
  - Trava nova só depois de provar no Passo 3 que nenhum cliente válido é bloqueado.
- Explicitar o **fora de escopo** e por quê.

## Passo 5 — Entrega (PO)
- Critérios de aceite testáveis (cenários T1..Tn com entrada → resultado esperado no banco/XML/tela). Partir do
  `AcceptanceCriteria` do WI quando houver; apontar o que ele não cobre.
- Rollout: script idempotente, ordem de deploy, o que o suporte orienta para cada cliente do Passo 3.
- Riscos e mitigação.
- **Estimativa por camada** (banco, tela Delphi Cloud/ON, service, WS, testes incl. GUI e homologação SEFAZ quando
  houver NF-e, documentação) e total. Comparar com o Effort do WI, se houver.

## Passo 6 — Refinar com o usuário
Mostrar no chat **só o resumo** (decisão proposta, precedência, impacto em números, estimativa, pontos em aberto) e
perguntar o que ajustar. Iterar (no 103091 a regra mudou de canal para subcanal nesta etapa). Gravar **só** com o
"grave"/"sim" explícito.

## Passo 7 — Gravar
1. HTML em `C:\temp\t<WI>\analise.html`, UTF-8, escrito com a ferramenta Write ou Python (heredoc do bash quebra
   com apóstrofo). Estrutura:
   ```html
   <hr>
   <h2>ANÁLISE DE ARQUITETURA E IMPACTO (PO) – dd/mm/aaaa</h2>
   <p><i>Fontes: fonte Cloud e ON (origin/baseline) e produção somente leitura: N bases, recorte …</i></p>
   <h3>1. Decisão proposta</h3>            <!-- inclui a precedência -->
   <h3>2. Respostas às perguntas do item</h3>
   <h3>3. Fluxo atual</h3>                  <!-- objetos com arquivo:linha, Cloud × ON; telas com caminho de menu -->
   <h3>3.1 Causa raiz</h3>                  <!-- SÓ em Bug: ponto do defeito, por quê, desde quando -->
   <h3>4. Impacto nos clientes</h3>         <!-- <table> curta; OnPremise como "não mensurado" -->
   <h3>5. Opções avaliadas</h3>
   <h3>6. Plano de implementação</h3>      <!-- por objeto, nos 2 repos -->
   <h3>7. Critérios de aceite / testes</h3>
   <h3>8. Rollout e orientação ao suporte</h3>
   <h3>9. Riscos e fora de escopo</h3>
   <h3>10. Estimativa</h3>
   ```
   `<ul>`/`<ol>` curtos em vez de parágrafo longo; escapar `>`/`<` como `&gt;`/`&lt;`; acentos normais (UTF-8).
   O `<h2>` com a data é o marcador de idempotência — não mudar o formato.
2. `PAT=<pat> python ~/.claude/skills/analiseKPL/scripts/grava_analise.py <WI> C:\temp\t<WI>\analise.html --dry-run`,
   depois sem `--dry-run`. Reportar `rev antiga -> nova` e o tamanho.
   - **O campo de destino depende do tipo**, e o script escolhe sozinho: Bug grava em `Microsoft.VSTS.TCM.ReproSteps`,
     os demais em `System.Description`. Em Bug, a `Description` não aparece no formulário, então gravar lá esconde
     a análise. Use `--campo` só para forçar.
   - **Conferência depois de gravar**, também automática:
     - o script relê o WI e confirma que a `rev` avançou;
     - confirma que o campo começa exatamente com o conteúdo anterior e termina com a análise;
     - se divergir, sai com erro e mostra a rev para restaurar pelo histórico do WI.
3. Salvar o mesmo conteúdo em `planos/ANALISE_<WI>.md` (Markdown) no repo Cloud — **não commitar** (tem dado de cliente).
4. Não mexer em estado, sprint, Effort nem task — isso é do `/loopDevKPL`/`/finalizar-atividade-kpl`.
   Exceção: se o usuário pedir, preencher o Effort com a estimativa.

## Gotchas
- `HTTP 412`/"test operation failed" no PATCH = alguém editou o WI entre a leitura e a gravação. Rodar de novo
  (o script relê); nunca tirar o teste de `rev`.
- Descrição do WI é HTML: concatenar texto puro perde a formatação — sempre HTML.
- `sqlcmd` mostra acentos em cp850/cp1252 de forma instável; para números e textos confiáveis, usar pyodbc/JSON.
- Consulta lenta em produção pesa no cliente: um comparativo já queimou 55 s de CPU. Sempre a base piloto (3.0)
  antes de varrer as ~90, e nunca rodar plano de execução real/XEvents em produção.
- Campos de "mesmo nome" em Cloud e ON podem ter tipos/defaults diferentes — conferir nos dois.
- Proc pode existir **duas vezes no mesmo arquivo** no ON (ex.: `PCOM_C_PEDSAI`) — o plano tem de citar as duas.
- Comentário mencionando "já foi resolvido no WI X": confirmar no git dos dois repos antes de acreditar.

## Checklist final
- [ ] Dossiê lido (todos os campos de texto do tipo, comentários, anexos, relacionados, ticket) e "já na baseline?" conferido nos 2 repos
- [ ] Fluxo com `arquivo:linha` em Cloud e ON, todos os chamadores, cópias/derivações e caminho de menu das telas
- [ ] Bug: causa raiz demonstrada no fonte/dado, com "desde quando"
- [ ] Impacto em produção com números (piloto + bases que responderam / falharam) e OnPremise como "não mensurado"
- [ ] Opções + recomendação + precedência + padrão sem mudança na liberação + fora de escopo
- [ ] Critérios de aceite, rollout por cliente, riscos, estimativa por camada
- [ ] Usuário aprovou ("grave") → gravado no campo do tipo (Bug: ReproSteps), conteúdo anterior conferido (rev x → y) + `planos/ANALISE_<WI>.md`
