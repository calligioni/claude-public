---
name: finalizar-atividade-kpl
description: Finaliza uma atividade KPL no Azure DevOps - push da branch, link da branch no work item, PR vinculado, campo tecnico "Conclusao da analise", guia PDF para suporte e cliente (identidade Onclick/Nord, com os prints dos testes) anexado ao WI, comentario nao tecnico marcando o Renan avisando do guia, task de horas e WI em Committed. Uso: /finalizar-atividade-kpl <nº do work item> [branch]
---

# Finalizar atividade KPL (DevOps)

Fluxo padrão ao concluir uma atividade (pedido do usuário em 01/09/2026). Executar os **8 passos, nesta ordem**, e reportar cada um com evidência (HTTP code / id / URL).

## Constantes (org onclickbr)
- Work items: projeto **"Onclick - Produtos"** (URL-encode: `Onclick%20-%20Produtos`)
- Repo git **KPL**: `repoId = 0b67e1f6-21ee-482a-98f3-2a99787266f3`, `projectId = b8955241-b3ab-4455-ac4c-f30838c85d46` (projeto KPL — o do repo, não o dos WIs)
- Repo git **KPL OnPremise** (worktrees do KPLOnPremise, remote `KPL%20OnPremise`): `repoId = 8e38e17b-99ba-4144-b907-bc11018c6229`, mesmo `projectId`. Escolher pelo `git remote -v`; a URL do PR fica `https://dev.azure.com/onclickbr/KPL/_git/KPL%20OnPremise/pullrequest/<id>` e o POST usa `.../repositories/<repoId>/pullrequests`.
- **Descrição do PR: máximo 4000 caracteres** (HTTP 400 acima disso); detalhar no campo técnico da aba Dev, que não tem esse limite.
- Campo técnico da aba Dev: `Custom.578f70b4-505a-4b78-8ae7-6a18e68b14ec` ("Conclusão da análise origem do bug", tipo HTML)
- Menção do Renan: identity GUID `bef165d8-1bc9-6196-a49f-b95c6fa4e5e5` (Renan Andrade Ribeiro). Para outro usuário: `GET https://vssps.dev.azure.com/onclickbr/_apis/identities?searchFilter=General&filterValue=<email>&api-version=7.0`
- **PAT**: ler o cifrado (DPAPI) no próprio comando, sem exibir nem ecoar: `PAT="$(powershell -NoProfile -File "$LOCALAPPDATA/orca-autoswitch-devops/ler-pat.ps1")" && curl -u ":$PAT" ...`. Só se não houver (sai 1, vazio), pedir ao usuário na conversa. **Nunca gravar o PAT em texto puro em disco/memória persistente.**
- Bodies JSON: gravar em arquivo no scratchpad (Write) e enviar com `--data-binary @arquivo` (evita problemas de escape no shell).

## Pré-condição: testes de tudo o que foi alterado
Antes do passo 1, conferir que existe evidência de teste para **cada componente alterado em cada repo** (banco, tela no
exe, AbacosService em console, webservice no IIS Express) — ver `/testar-kpl`. Faltando, testar primeiro; o que não
pôde ser testado vai explícito no campo técnico e no relato ao usuário.

## Passos

### 1. Push da branch
```bash
git push -u origin <branch>
```

### 2. Vincular a branch ao work item (idempotente)
Checar antes: `GET https://dev.azure.com/onclickbr/_apis/wit/workitems/<WI>?api-version=7.0&$expand=relations` — se já existir `ArtifactLink` com `/GB<branch>`, pular.
Senão, `PATCH` (Content-Type `application/json-patch+json`):
```json
[{ "op": "add", "path": "/relations/-", "value": {
   "rel": "ArtifactLink",
   "url": "vstfs:///Git/Ref/b8955241-b3ab-4455-ac4c-f30838c85d46%2F0b67e1f6-21ee-482a-98f3-2a99787266f3%2FGB<branch>",
   "attributes": { "name": "Branch" } } }]
```
em `https://dev.azure.com/onclickbr/_apis/wit/workitems/<WI>?api-version=7.0`.

### 3. Criar o PR vinculado ao WI
`POST https://dev.azure.com/onclickbr/KPL/_apis/git/repositories/KPL/pullrequests?api-version=7.0`:
```json
{ "sourceRefName": "refs/heads/<branch>", "targetRefName": "refs/heads/baseline",
  "title": "[SPRINT <n>] <branch>",
  "description": "<resumo técnico do PR>",
  "workItemRefs": [ { "id": "<WI>" } ] }
```
- **Alvo do PR: sempre `baseline`, nunca `master`.** O master só recebe a baseline no fechamento da sprint,
  por ordem do usuário (ver `/loopDevKPL` 2.2). Hotfix `Fix_<TAG>` não abre PR, porque nasce da tag e o código
  já está na baseline pelo PR original.
- Sprint: usar a `System.IterationPath` do WI (ex.: "...\Sprint 2" → `[SPRINT 2]`).
- Descrição: causa raiz, correções por arquivo, notas de escopo, testes, saneamento; terminar com o rodapé padrão de PR (Generated with Claude Code + link da sessão).
- Confirmar o vínculo: `GET .../pullRequests/<id>/workitems?api-version=7.0` deve listar o WI.

### 4. Campo técnico da aba Dev ("Conclusão da análise origem do bug")
`PATCH` (json-patch) em `https://dev.azure.com/onclickbr/_apis/wit/workitems/<WI>?api-version=7.0`:
```json
[{ "op": "add", "path": "/fields/Custom.578f70b4-505a-4b78-8ae7-6a18e68b14ec",
   "value": "<div><b>CAUSA RAIZ</b>...<b>CORREÇÕES (PR NNNN, branch ...)</b>...<b>TESTES</b>...<b>SANEAMENTO</b>...</div>" }]
```
Conteúdo **técnico e completo** (HTML): causa raiz com procs/tabelas, correções numeradas por arquivo, testes executados (base local — nunca base de cliente), passos de saneamento p/ produção via processo oficial.

### 5. Guia PDF para suporte e cliente (anexado ao WI)
Pedido do usuário em 20/11/2026: toda atividade finalizada leva um **guia em PDF no padrão do guia do 103091**
(indPres/indIntermed por subcanal), **com os prints tirados nos testes** e **a identidade visual padrão Onclick/Nord**.
O PDF é o documento que o suporte e o cliente usam para entender e resolver as situações sozinhos.

**Recursos (nesta skill):**
- `guia/modelo.html` — modelo com o CSS da identidade (Manrope + Space Grotesk + JetBrains Mono, acento violeta
  `oklch(0.52 0.18 289)`, logo `img/onclick-logo-azul.png`, estrela Nord na capa) e as 6 seções-padrão.
  **Não mexer no `<style>`**: só preencher conteúdo. Se faltar componente, usar os que estão no CSS
  (`.callout` ok/warn/err, `ol.steps`, `table` + `.pill`, `.flow`, `figure`/`.two`, `pre` com `.hl`, `dl.faq`).
- `guia/exemplo_103091/` — o guia de referência completo (HTML, prints e o PDF final). Ler antes de escrever o primeiro.
- `scripts/recorta_print.py` — recorta o screenshot na área relevante, tarja dado pessoal, reduz para ~1600 px.
- `scripts/gera_pdf.py` — HTML → PDF pelo Edge headless (mesmo render do 103091); informa tamanho e páginas.
- `scripts/anexa_pdf.py` — sobe o PDF e vincula no WI (`AttachedFile`), idempotente pelo nome do arquivo.

**Como fazer:**
1. Pasta de trabalho `C:\temp\t<WI>\pdf\` com `guia.html` (cópia do `modelo.html`) e `img\` (copiar o logo de `guia/img/`).
2. **Prints**: usar os screenshots dos testes da `/testar-kpl` (tela no exe compilado, Cloud e ON). Recortar a parte que
   interessa com `recorta_print.py`, nomear `NN-descricao.png` na ordem em que aparecem. **Tarjar dado pessoal**
   (nome de cliente final, CPF/CNPJ de pessoa, e-mail, endereço, telefone) — o PDF vai para fora da empresa.
   **Tag/configuração nova também tem tela** (usuário, 27/11/2026, WI 103741): mesmo sem `.pas`/`.dfm` alterado, se a
   atividade cria tag de interface, parâmetro ou opção que o cliente configura, abrir a tela de configuração no exe e
   capturar onde fica e as opções (ex.: Integração › Replicação de dados › Configuração de interfaces → grupo → duplo
   clique na tag abre o editor "Configuração"). "Não alterou tela" não dispensa o print de onde o usuário vai mexer.
   Sem print de tela não há guia: se a atividade não teve teste de tela, usar evidência visual equivalente
   (log do serviço, trecho de XML, resultado no banco formatado em `pre`/tabela) e dizer isso ao usuário.
3. **Conteúdo** (linguagem do usuário do sistema, sem procedure/tabela; código só em `pre` de evidência):
   capa (título, lead, atividade, "Vale para" Cloud/ON, data) → 1 O que mudou (+ "Nada muda sozinho" quando for o caso)
   → 2 Quando usar (tabela situação × o que fazer × por quê) → 3 Passo a passo com caminho de menu e prints
   → 4 No dia a dia (antes/depois) → 5 Comprovação (cenários testados com pill OK, evidência real) → 6 Dúvidas e
   problemas (sintoma como o cliente descreve → o que fazer) + checklist rápido. Seção que não se aplica sai;
   bug simples pode ficar em 3-4 páginas, mas sempre com capa, passo a passo com print e FAQ.
4. `python scripts/gera_pdf.py C:\temp\t<WI>\pdf\guia.html C:\temp\t<WI>\pdf\DEVOPS-<WI>_<Assunto_Curto>.pdf`
5. **Olhar o resultado** (Read do PDF: capa + uma página com print): figura cortada, página quase vazia, texto estourado
   → ajustar (`style="width:82%"` na figura, mover `section class="page"`) e gerar de novo. Uma volta de ajuste basta.
6. `PAT="$(powershell -NoProfile -File "$LOCALAPPDATA/orca-autoswitch-devops/ler-pat.ps1")" python scripts/anexa_pdf.py <WI> <pdf> "Guia para suporte e cliente: <assunto>"`
7. Guardar o caminho do PDF para citar no comentário (passo 6) e no report.

### 5b. POP na base de conhecimento do Deskmanager (logo depois do guia)
Pedido do usuário em 01/12/2026: depois de gerar e anexar o guia, **cadastrar o POP** na base de conhecimento do
Deskmanager, para o suporte achar a solução pela busca do Desk sem abrir o DevOps. Feito à mão pela primeira vez com
10 guias (artigos 012665 e 012667 a 012675). Os artigos seguem o padrão dos POPs da casa (ex.: 012661).

- **Visibilidade: só operadores** (`VisivelTodosOperadores S`, `VisivelTodosUsuarios N`, `Public N`). O guia cita
  cliente e números de pedido. Para o portal do cliente, só com pedido do usuário e um texto sem nome de cliente.
- Título `[ONCLICK KPL] [POP] KPL - <h1 do guia>`. O texto do guia entra no corpo. As imagens não entram no corpo:
  fica a legenda com "imagem no PDF anexo". O PDF vai anexado e o script confere o MD5 depois de baixar de volta.
- **Versões atendidas** (separadas por `|`): a primeira versão que leva a correção, por repositório. Exemplo:
  `ONCLOUD: a partir da V50B0106R0141|ONPREMISSES: a partir da V50B0106R0125`. Para saber se o WI já saiu em
  versão, use `git tag --contains <merge>`. Se houver hotfix, diga em quem já está aplicado. Para algo que só
  vale num repositório, escreva "Não se aplica ao …" ou "já existia".
- **Categoria** (usuário, 01/12/2026): a principal é sempre **ONCLICK KPL** junto com a subcategoria da área.
  - `--categoria` recebe o código de **6 dígitos** da subcategoria (o campo `Sequencia`).
  - Se mandar a chave interna (ex.: `98001`), a API aceita, mas o artigo fica **sem categoria**. Isso aconteceu
    nos 10 primeiros, que depois foram corrigidos.
  - `--adicionais` recebe outras subcategorias que também se aplicam (ex.: a transportadora numa etiqueta).
  - Não mandar lista vazia de adicionais: a base grava o texto "Array".
  - O script recusa código fora do formato e falha se o artigo ficar sem categoria "ONCLICK KPL - …".

  | Código | Subcategoria (ONCLICK KPL - …) |
  |---|---|
  | 005838 | Comercial e Faturamento - Separação |
  | 005844 | Comercial e Faturamento - Pedidos |
  | 005836 | Comercial e Faturamento - Etiquetas de Despacho |
  | 005888 | Comercial e Faturamento - Impressões de Etiquetas |
  | 005833 | Comercial e Faturamento - Transportadoras e Serviços de entrega |
  | 005837 | Comercial e Faturamento - Notas Fiscais |
  | 005840 | Comercial e Faturamento - Notas Fiscais - GNRE |
  | 005504 | Comercial e Faturamento - Dados Fiscais |
  | 005834 | Comercial e Faturamento - Comercializações |
  | 005831 | Comercial e Faturamento - Representantes e Comissões |
  | 005828 | Integração - Interfaces |
  | 005864 | OnClick KPL - Web Service |
  | 005509 | Estoque - Movimentações / Transferências |
  | 005528 | Estoque - Importação de XML / Nota de Entrada |
  | 005824 | Financeiro - Contas a Pagar / Contas a Receber |
  | 005885 | Administração do Sistema - Impressoras |

  As 72 subcategorias saem de `lista_de_sub_categorias` com `{"Pesquisa":"ONCLICK KPL","Ativo":"S"}`.
- **Palavras-chave**: o script já põe `DEVOPS-<WI>` e o chamado. Acrescente os termos que o suporte digitaria na
  busca: a mensagem de erro, o nome da tela, a transportadora ou o marketplace.

```bash
S="$APPDATA/orca-autoswitch/claude-profiles/autoswitch-rotation/home/skills/finalizar-atividade-kpl/scripts"
python -I "$S/pop_desk.py" <WI> 'C:\temp\t<WI>\pdf\guia.html' 'C:\temp\t<WI>\pdf\DEVOPS-<WI>_<Assunto>.pdf' \
  --categoria <00XXXX> [--adicionais 00YYYY,00ZZZZ] --chamado <MMYY-NNNNNN> \
  --versoes "ONCLOUD: ...|ONPREMISSES: ..." --palavras "..." --dry-run
# conferir o pop_<WI>_preview.html e rodar de novo sem --dry-run
```
- Primeiro rode com `--dry-run` e leia o preview. Depois rode sem a flag. O script é idempotente: grava
  `pop_<WI>.json` ao lado do PDF assim que o artigo nasce. Sem esse arquivo, ele busca o título exato e recusa
  criar um segundo artigo igual. Num retry nunca apague o `pop_<WI>.json`.
- Cite o número do POP no comentário (passo 6) e no report.
- Gotchas:
  - O PDF em base64 não cabe numa chamada de ferramenta MCP. Por isso o script chama o MCP desk-integrations por
    HTTP, com a credencial do `.claude.json`.
  - A resposta da criação é uma string (`"012666"`). Um parse errado dessa resposta, seguido de nova execução, já
    criou um artigo duplicado, que foi removido em 01/12/2026.
  - A busca por palavra-chave não acha artigo recém-criado. A busca pelo título acha.

### 6. Comentário não técnico marcando o Renan
`POST https://dev.azure.com/onclickbr/Onclick%20-%20Produtos/_apis/wit/workItems/<WI>/comments?api-version=7.0-preview.3`:
```json
{ "text": "<div><a href=\"#\" data-vss-mention=\"version:2.0,bef165d8-1bc9-6196-a49f-b95c6fa4e5e5\">@Renan Andrade Ribeiro</a> — ... </div>" }
```
Texto **não técnico, focado no usuário do sistema**: o problema como o operador via, o que muda para ele (telas/botões/comportamentos, caminhos de menu), o que fazer com os casos do cliente após o deploy, e o nº do PR. Sem nomes de procedures/tabelas.
**Sempre avisar do guia do passo 5**: uma frase dizendo que o guia em PDF (nome do arquivo) está anexado na atividade e serve para o suporte e o cliente resolverem sozinhos. Diga também que o mesmo conteúdo está na base de conhecimento do Desk como POP (número do artigo, passo 5b), visível para os operadores.


### 7. Task de apontamento de horas (reusar se já existir)

**Primeiro conferir se o WI já tem Task filha** — `GET .../workitems/<WI>?api-version=7.0&$expand=relations`, procurar relações `System.LinkTypes.Hierarchy-Forward`. Se houver, **NÃO criar outra**: reusar a existente, movê-la para `Done` e garantir que está no nome do operador (`System.AssignedTo`). Criar uma segunda Task duplica apontamento de horas no sprint.

Não havendo Task filha, criar em `POST https://dev.azure.com/onclickbr/Onclick%20-%20Produtos/_apis/wit/workitems/$Task?api-version=7.0` (Content-Type `application/json-patch+json`), herdando `System.AreaPath` e `System.IterationPath` do WI pai:

```json
[{ "op":"add","path":"/fields/System.Title","value":"<o que foi feito>" },
 { "op":"add","path":"/fields/System.AreaPath","value":"<AreaPath do WI>" },
 { "op":"add","path":"/fields/System.IterationPath","value":"<IterationPath do WI>" },
 { "op":"add","path":"/fields/System.AssignedTo","value":"adriano.calligioni@onclick.com.br" },
 { "op":"add","path":"/fields/Custom.Horasestimadas","value":3 },
 { "op":"add","path":"/fields/Custom.Horasefetivas","value":3 },
 { "op":"add","path":"/fields/Custom.Reprova","value":0 },
 { "op":"add","path":"/relations/-","value":{
     "rel":"System.LinkTypes.Hierarchy-Reverse",
     "url":"https://dev.azure.com/onclickbr/_apis/wit/workItems/<WI>" } }]
```

Depois mover a Task para `Done` num PATCH separado. **Duas regras do processo Scrum que quebram a gravação:**
- `Custom.Reprova` é **obrigatório** na Task (default `0`) — sem ele o POST falha.
- `Microsoft.VSTS.Scheduling.RemainingWork` tem de ficar **vazio** no `Done`, senão dá `InvalidNotEmpty`. Mandar `"value": null` no mesmo PATCH do estado; se ainda assim recusar, aplicar só o estado.

### 8. Estado do WI pai: mover para `Committed` (automático)

Ao terminar os passos 1-7, **mover o WI pai para `Committed` sem perguntar** — a finalização sempre deixa pendência (reteste em homologação/validação com o cliente), e `Approved` parado foi cobrado pelo usuário em 25/09/2026 (Bug 99349: "se executou a /finalizar-atividade-kpl não deveria ter ido para Committed?"). `PATCH` json-patch `[{"op":"add","path":"/fields/System.State","value":"Committed"}]`. Bug no processo Scrum aceita `New → Approved → Committed → Done`; se o WI estiver em `New`, passar por `Approved` primeiro. `Done` só quando o usuário disser que não sobrou nada (nunca automático).

`Microsoft.VSTS.Scheduling.Effort` fica no **Bug/PBI**, não na Task. **Sempre preencher** se estiver vazio (definido pelo usuário em 02/10/2026): usar as horas apontadas na Task. Sem Effort o quadro do sprint fica incompleto e a transição para Done costuma ser recusada.

**Sprint do WI e da Task (02/10/2026):** a Task herda a `IterationPath` do WI. Se o WI estiver numa sprint futura (ex.: Sprint 4/5) mas foi trabalhado na sprint atual, **mover o WI para a sprint atual antes de criar a Task** (e a Task junto) — senão a Task "some" do quadro da sprint e o usuário entende que ela não foi criada nem movida para Done.

**Reuso de Task:** só reusar Task filha que seja de horas ou análise do próprio operador. Nunca reusar:
- Task de desenvolvimento futuro (ex.: melhoria separada);
- Release Notes;
- tasks de teste `[TESTE] …` (Activity=Testing, do QA, criadas pela `/cenarios-teste`).

## Checklist final do report
- [ ] branch no origin
- [ ] link Branch no WI (ou "já existia")
- [ ] PR criado (nº + URL) e WI listado no vínculo
- [ ] campo técnico gravado (rev/chars)
- [ ] guia PDF gerado com prints e identidade padrão (caminho, nº de páginas) e anexado no WI
- [ ] POP cadastrado na base de conhecimento do Desk, só operadores, com o PDF anexo conferido (nº do artigo)
- [ ] comentário com menção postado (id), citando o guia anexado
- [ ] Task de horas: reusada (id) ou criada (id), em `Done` e no nome do operador
- [ ] WI pai movido para `Committed` (automático); `Done` só a pedido do usuário

- **`workItemRefs` no POST do PR já cria o link "Pull Request" no WI.** Não adicionar depois um `ArtifactLink` `vstfs:///Git/PullRequestId/...` no mesmo PATCH do campo técnico: o PATCH é atômico e falha inteiro com "Relation already exists" (nada é gravado). Validado 09/09/2026 (Bug 99444).
