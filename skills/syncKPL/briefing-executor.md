# Briefing — EXECUTOR da sincronia KPL → Nord

(O coordenador preenche: <WORKTREE>, <RAMO>, <BASE>, <B0>, <H>, <SP> (scratchpad com o fonte extraído),
<FOLHAS e commits por lote>.)

O dono aprovou: tudo o que o KPL mudou entre <B0> e <H> (origin/baseline) tem de existir no Nord, com
**PARIDADE TESTADA** (prova que compara com o KPL e confere o banco; leitura de diff não basta).
Ignorar PGEN_C_NOTFIS.

## Onde trabalhar
- SEU worktree <WORKTREE> (ramo <RAMO>). Nunca a árvore principal. Front: `npm ci` no SEU `Front/` (sem junção
  para node_modules de outra árvore).
- KPL: `F:/dev/adriano.calligioni/kpl` — só `git -C ... show/log/diff` por SHA. Fonte extraído (latin1):
  <SP>/kpl-<H>/Aplicacoes e <SP>/kpl-<B0>/Aplicacoes.
- Base de prova: <BASE>, só ela.

## Leia antes
1. `CLAUDE.md` inteiro.
2. `docs/kpl-inventario/sincronia/triagem/<ID>.md` de cada folha, `fase0-assinaturas-sql.md`, `fase0-fora-da-tela.md`.
   A triagem é ponto de partida: confira no fonte (inclusive QUAL form a tela do KPL abre).
3. Lições pela seção: `licoes/padroes-de-tela.md` › "Regras obrigatórias de tela", `licoes/plataforma.md` ›
   "Regras de gateway, sessão e SQL de tenant", `licoes/processo-e-verificacao.md` › "Verificação". Use a skill
   `/paridade-kpl-nord` para o método de oráculo quando tocar regra de gravação.

## Regras
- **COLUNA-BANDEIRA EM TEMPO DE EXECUÇÃO** para o que depende de objeto/coluna/parâmetro novo do KPL: o MESMO corpo,
  aplicado uma vez nos 86, detecta pelo catálogo a cada chamada (sys.parameters/sys.columns, EXEC por
  sp_executesql com o parâmetro novo só se existir; view idem, ex. FOR XML RAW, BINARY BASE64, TYPE) e funciona
  antes e depois do release, sem redeploy e sem recusar. Prove os DOIS ramos (base com o novo; e o antigo em
  LocalDB ou cópia da nativa do B0 em transação desfeita).
- **Nunca apagar dado do KPL**: na 'A', todo parâmetro novo da nativa é repassado com o valor atual.
- **Massa**: só id > foto, com marca, limpeza por id exato e conferida 0; ensaio em BEGIN TRAN/ROLLBACK antes da
  1ª escrita; cada recusa da nativa em transação PRÓPRIA; NUNCA salvar cadastro real (bloqueie a replicação no
  navegador); nada que imprima/envie/transmita de verdade.
- **SSOC**: Function nova = 1 MERGE com foto + ensaio; `sql/670` só ADITIVO e só pares que a tela chama;
  `extrair-ssoc.ps1 -Conferir` rc 0. Sintaxe só offline (LocalDB/parser), NUNCA conectado.
- **Deploy nos 86 não é seu.** Objetos só na SUA base.
- Git: commit no seu ramo, `git add`+`commit` na mesma volta conferindo `--cached --name-only`; sem amend/force/
  stash; SHA só do `git log`; sem merge/push. Rodapé: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Doc de uso: toda mudança visível em `docs/telas/…` (doc.mjs). Lacuna: `mark.mjs --lacuna` sob o lock
  `.claude/locks/inventario.lock.d` do seu worktree.

## Verificação (obrigatória antes de entregar)
- Prova da triagem com controle positivo e sabotada.
- **Teste PELA TELA**: gateway compilado do ramo em porta própria + `VITE_API_URL`, front do seu worktree,
  kpl.root na sua base; por folha, caminho feliz e uma recusa, conferindo o banco. Pare tudo pelo PID.
- `npm run typecheck` (contagem igual à da base do ramo) e vitest dos arquivos tocados e consumidores
  (componente compartilhado: lista dos consumidores + vitest deles).

## Entrega
Por folha, `docs/kpl-inventario/sincronia/provas/<ID>.md` começando com `status: implementado|herdado|
nao-se-aplica|bloqueado` e `evidencia: <commit + prova + resultado>`, depois o detalhe. NÃO edite `estado.json`.
Ordem de deploy especial (ex.: SSOC depois do objeto nos 86) em `provas/LEIAME-<RAMO>.md`.
Relatório ≤ 8 linhas: SHAs, folhas, provas (verde/sabotada, tela), sql novos/alterados, Functions novas, pendências.
