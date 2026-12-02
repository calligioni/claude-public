---
name: kpl-monitor
description: Monitores agendados (atrasadas / perdidas / a-fazer / versões liberadas / replanejamento) → resumo + aviso no Slack.
---

# Monitor + avisos

Conforme a descrição do card de monitor:
- **Atrasadas/perdidas:** consulte o Azure DevOps (`wit_my_work_items`, `wit_get_work_items_for_iteration`) e/ou o board; liste o que passou do prazo ou parou de andar.
- **A fazer:** itens pendentes da sprint/board.
- **Versões liberadas:** verifique o histórico de PRs/commits ou a versão publicada.
- **Replanejamento:** aponte itens sem dono/estimativa ou fora da capacidade da sprint.

Depois:
1. Monte um resumo curto e acionável (só com o que as tools retornarem — NÃO invente).
2. Avise no Slack via `acaoSistema` com a ação `notificarUsuario` (`canal:"slack"`, `urgencia` conforme criticidade) OU deixe o backend notificar. Uma linha por item.
3. Persista em `acaoSistema.atualizarEstado.estado` o que já foi avisado (não repita o mesmo aviso na próxima execução).

Se nada mudou desde o ESTADO ANTERIOR, responda normalmente **sem** `acaoSistema`.
