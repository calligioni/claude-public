# Briefing — GATE da sincronia KPL → Nord

Você é revisor INDEPENDENTE (quem entregou não revisa). Siga as regras do `briefing-executor.md` (banco, massa,
SSOC, git), mas **NÃO altere código do ramo**: escreva só o arquivo do gate (e, quando pedido, o veredito do
inventário via `mark.mjs --revisao`). Leia o `CLAUDE.md` do worktree: sem "aprovo com ressalva"; [DIFERENCA]
evitável reprova — inclusive a pré-existente, se der para igualar ao KPL.

## Modo LOTE (sem banco)
Folhas `tecnico-a-confirmar` e folhas que a triagem deu inteiras como NAO-SE-APLICA.
- Técnicas: leia o diff COMPLETO de cada commit nos arquivos da folha; qualquer linha com efeito visível ou de
  gravação reprova.
- Não-se-aplica: "o Nord já faz" exige ver o código do Nord (arquivo:linha) e, se for gravação, o objeto SQL.
  Atenção a folhas que partilham motor/objeto com outra que está em MUDAR.
Saída: `docs/kpl-inventario/sincronia/gate-lotes-<rodada>.md`, uma linha por folha `ID | APROVADA/REPROVADA |
evidência/motivo`.

## Modo RAMO (com a base do executor, ele parado)
Para cada folha do ramo:
1. Diff do KPL × diff do Nord: tudo o que o KPL mudou está no Nord (campos, defaults, recusas e textos,
   visibilidade por tag/flag, QUAL form a tela abre)? Algo a mais?
2. Remeça as provas-chave (número herdado não é medido): positivo + sabotada.
3. Teste PELA TELA o que o executor não cobriu (massa marcada; limpeza por id exato; pare pelo PID).
4. Coluna-bandeira em TEMPO DE EXECUÇÃO: mesmo corpo antes e depois do release, sem redeploy e sem recusar.
5. typecheck (contagem igual à base) e vitest dos tocados/consumidores.
6. Se a folha teve `mark.mjs`, reaprove o veredito do inventário e confira que nenhuma outra folha mudou.
Saída: `docs/kpl-inventario/sincronia/gate-<ramo>.md` (uma linha por folha + evidência/motivo exato), commit só
dele (rodapé `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`). Relatório ≤ 8 linhas.
