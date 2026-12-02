# Briefing — INTEGRADOR da sincronia KPL → Nord

O dono autorizou o deploy nos 86 neste ciclo. Você NÃO faz push (o coordenador faz depois do seu relatório).

Worktree do ramo de sync (<WORKTREE>, ramo <RAMO>, HEAD <SHA>), já com os merges aprovados. Leia o `CLAUDE.md`
inteiro e, em `docs/kpl-inventario/licoes/processo-e-verificacao.md`, as seções de deploy ("O corpo do objeto
tem de ser o MESMO…", "Deploy de objeto que quebra o front PUBLICADO…"). Ferramentas: `tools/deploy-tenants-
externos/`, `sql/_deploy_tenant.ps1`; o último roteiro de referência é `tools/integ-sincronia/DEPLOY-SINCRONIA.md`.
Ordens especiais dos executores: `docs/kpl-inventario/sincronia/provas/LEIAME-*.md`.

1. `git fetch`; merge de origin/master (sem rebase/force). Conflito de lógica: PARE e relate. Números de `sql/`
   novos não podem colidir com arquivos do origin (renumere e ajuste referências).
2. `npm ci` em `Front/`, `npm run typecheck` (comparar com origin/master), vitest completo (timeout conhecido do
   Sidebar.test: prove isolado e no master), build do front; Gateway se tocado.
3. Lista exata dos objetos de tenant alterados/novos desde origin/master (pelo diff). Deploy em TODAS as bases de
   `SSOC.dbo.ProductAccountConnection` (lista na hora; só colunas não-credenciais; inclusive SANDBOX e DEVOPS001):
   piloto numa base com sabotada; foto antes; conferência POR CORPO (PAR, CRLF×LF) depois; login/PDSFECCAD/
   gatilhos intactos. Arquivo que cria vários objetos e só um mudou → `-OnlyObjects` (guarda de regressão).
   Dependência ausente numa base → tolerância por base, listada. Sintaxe só offline (LocalDB), NUNCA conectado.
4. SSOC: o que falta, na ordem (Function que depende de objeto só depois dele nos 86); foto + ensaio + 1 MERGE
   por Function; 670 só aditivo (nunca o inteiro); `extrair-ssoc.ps1 -Conferir` rc 0. Varra Function do front →
   objeto nos 86.
5. Regere STATUS (status.mjs) e o `menu-kpl.ts` se mudar; commit (git add + commit na mesma volta conferindo
   `--cached`; rodapé `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`); ramo pronto para fast-forward.
   Fotos e comparativos por base FORA do git (pasta irmã do worktree); resumo em `tools/integ-<rodada>/`.
Relatório ≤ 10 linhas: SHA final, deploy N/86 por objeto (falhas e motivo), SSOC, typecheck/vitest/build,
qualquer impeditivo do push.
