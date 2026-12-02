---
name: kpl-triage
description: Triagem de chamados do DeskManager (KPL) — classifica dúvida/erro/feature e age conforme o nível de autonomia.
---

# Triagem de chamados KPL

Para cada chamado NOVO (que NÃO esteja em `processados` do ESTADO ANTERIOR):

1. Leia o chamado inteiro pelas MCP do deskmanager:
   - `dados_chamado` + `detalhes_chamado` (assunto, cliente, categoria, anexos)
   - `interacoes_chamado` e `listar_comentarios` (histórico; trazem URLs de imagem)
   - Para cada print/imagem relevante: `analisar_imagem(url)` — você VÊ a imagem.
2. `memory_search` com o assunto/erro, pra lembrar de casos e decisões passadas.
3. Classifique em UM:
   - DÚVIDA: pergunta do cliente, sem defeito.
   - ERRO: algo que entregamos/existe não funciona.
   - FEATURE: pedido de algo novo.
4. Aja conforme o **NÍVEL DE AUTONOMIA** informado no prompt:
   - DÚVIDA → `ask_user("Responder direto no DeskManager?", [opções])`. Só responda o cliente (`comentar_chamado`/`interagir_chamado`) se a autonomia permitir ou após aprovação.
   - ERRO/FEATURE → conforme autonomia: crie work item no Azure (`wit_create_work_item`, tipo Bug ou Product Backlog Item, projeto KPL), grave o witId de volta no chamado (`editar_chamado`), e crie uma atividade no board via `acaoSistema.criarTarefas` (`type` "bug"/"feature"). Se for erro do que tentamos, explique no chamado o que foi feito.
5. SEMPRE persista os ids tratados em `acaoSistema.atualizarEstado.estado.processados` (não repita chamados).
6. `memory_save` do aprendizado (ex.: "chamados de X do cliente Y → feature").

Responda em JSON Formato C: `{"para":"NEXUS","mensagem":"...","acaoSistema":{"tipo":"atualizarEstado","estado":{"processados":[...]},"criarTarefas":[...]}}`. Sem achados novos → responda sem `acaoSistema`.
