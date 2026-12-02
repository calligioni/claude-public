---
name: atualizar-orca-autoswitch
description: Traz o main oficial do Orca (stablyai/orca) para o branch feature/orca-autoswitch, resolve conflitos preservando o isolamento da edição Autoswitch, valida e (opcional) gera o instalador. Trigger: /atualizar-orca-autoswitch
---

# Atualizar o Orca Autoswitch com o main oficial

Repo: `F:\DEV\adriano.calligioni\Orca`, branch `feature/orca-autoswitch` (só local — **nunca push**).
Todo comando pnpm/git commit passa pelo wrapper `F:\DEV\adriano.calligioni\tools\orca-env.cmd`
(VS2019 vcvars, Node 24 portátil, Rust portátil, `ORCA_BACKGROUND_LAUNCH=1`).

## Regras invioláveis
- Nunca `git reset --hard`, `checkout --` em arquivo com mudança não commitada, `clean`, nem push.
- Nada do Autoswitch pode sobrescrever/remover recursos do Orca oficial (ProgIDs, protocolo,
  pastas, daemon, atalhos). Nunca matar `Orca.exe` por nome; a sessão pode estar rodando dentro
  do `Orca-Autoswitch.exe` — instalar daqui mata a sessão: o usuário instala.
- Sem `max-lines` disable nem bump: se estourar, extrair para arquivo novo.

## Passos
0. Nenhum build do Autoswitch rodando (ele lê `src/`/`out/`): parar o task em background antes.
1. `git status` limpo (commitar trabalho pendente antes). Reformatações soltas que o hook deixou
   em arquivos do main: `git stash push -m "reformatacoes do hook (pre-merge <data>)"` — guardar,
   nunca descartar. `git fetch origin main`.
   `git rev-list --count HEAD..origin/main`; se `main` local é ancestral: `git branch -f main origin/main`.
2. `git merge --no-ff --no-commit origin/main`; listar `git diff --name-only --diff-filter=U`.
3. Resolver conflitos (conhecidos):
   - `src/renderer/src/i18n/locales/en.json`: `git checkout --theirs` + depois
     `pnpm run sync:localization-catalog` e `sync:localization-runtime-catalog`.
     A sync NÃO remove chaves órfãs: chaves de strings movidas de arquivo precisam ser apagadas à mão.
   - Imports lado a lado (preload `agent-account-api.ts`, `AccountsPane.tsx`, stores de credencial):
     manter os dois lados.
   - `config/nsis/orca-installer-hooks.nsh`: aceitar as macros novas do main, manter
     `!ifndef` dos defines e os `!ifmacrodef ORCA_EDITION_CUSTOM_INSTALL/UNINSTALL`. Todo ProgID
     novo do main precisa de `!ifndef` aqui + `!define` próprio `OrcaAutoswitch.*` em
     `orca-autoswitch-installer-hooks.nsh`.
   - Arquivo apagado no main (modify/delete): ver para onde foi e portar a lógica da edição
     (ex.: launcher C# → `native/windows-cli-launcher/src/main.rs`: procurar `Orca-Autoswitch.exe`
     e setar `ORCA_USER_DATA_PATH=%APPDATA%\orca-autoswitch`).
   - Clone parcial (blob:none): nunca `git log -S`/`-G` no histórico do main — baixa todos os blobs
     e não termina. Ler só `git show origin/main:<arquivo>`.
   - Main reorganiza pastas em massa: resolver os conflitos (quase todos de import), rodar `pnpm tc`
     com saída em log e então `node <skill>/fix-moved-imports.cjs <log>` — reescreve cada TS2307
     cujo nome de arquivo é único no `src/`; o que sobrar ("unresolved") procurar pelo símbolo
     (`rg "export function <nome>"`). Atenção a módulo que saiu do renderer para `src/shared`
     (o script gera `@/../../shared/...`: trocar por caminho relativo).
4. Varredura de isolamento no código novo do main:
   - `rg "homedir\(\), '\.orca'" src/main` → stores de **credencial** novos devem usar
     `getOrcaEditionIdentity().homeDirName` (hooks de agente continuam compartilhados). Já
     convertidos: Linear, Jira, Bitbucket, MiniMax, zcode, orcad, `encrypted-api-key-file-store`,
     `google/google-credential-store.ts`, `bots/bot-tool-credentials.ts`. Inserir o import da
     edição DEPOIS do último `from` (não depois da última linha `^import`, que pode ser o começo
     de um import multilinha).
   - Troca de conta com sessões abertas: o main move/reinicia terminais do Claude após uma seleção
     (`session-lifecycle/projection/claude-running-pane-account-move.ts`, política ask/restart/keep;
     `selectedElsewhere` vira `restart`). A rotação NÃO pode passar por esse caminho: ela seleciona
     pelo IPC `claudeAccounts:select` (só `selection.select`), e as sessões dela rodam na pasta de
     rotação, que o mover classifica como `own-folder` e nunca reinicia. Se o main ligar o mover ao
     IPC ou ao `selection.select`, a rotação tem de pular (requisito: trocar sem reiniciar nada).
   - diff de `config/electron-builder.config.cjs` e `package.json` (`build:win`/`build:desktop`):
     etapas novas de build precisam existir em `config/scripts/build-autoswitch-windows.mjs`
     (ele roda `build:native`, que no Windows compila launcher + agent-hook; binário novo em
     `extraResources` → conferir se `build:native` o cobre).
   - travas do updater (`areOrcaAutoUpdatesEnabled()`): `updater-menu-checks.ts`,
     `main-window-updater.ts`, `runBackgroundUpdateCheck` em `updater-scheduling.ts`, e o gate de
     `updater:listBuilds` que o main moveu para `updater-ipc-handlers.ts` (NÃO mais em
     `main-window-updater.ts`). Em `updater-setup.ts` o main chegou a 300 linhas: o gate da edição
     foi DOBRADO em `if (!app.isPackaged || !areOrcaAutoUpdatesEnabled())` e o bloco do install-dir
     do Windows saiu para `windows-update-install-directory.ts` (`applyWindowsUpdateInstallDirectory`)
     para caber no limite. Teste `src/main/updater/updater.edition-gate.test.ts` define o stub de
     janela inline (`updaterMainWindow`) — o main apagou `testing/updater-test-main-window.ts`.
   - novos updaters / `setAsDefaultProtocolClient` / porta WS fixa. O registro de protocolo em
     runtime (`startup/open-routing/orca-protocol-registration.ts`) usa
     `getOrcaEditionIdentity().protocolScheme` (`orca-autoswitch` na edição) — nunca `'orca'` fixo.
   - Desinstalador: checagens de "outra instalação" (`orca-other-install-check.nsh`) só enxergam o
     mesmo GUID; a edição tem appId próprio, então o Orca oficial é invisível. Toda remoção de
     recurso compartilhado (`~/.orca`, hooks de agente) fica dentro de `!ifndef` com define próprio
     no `orca-autoswitch-installer-hooks.nsh` (hoje: `ORCA_SKIP_LEGACY_DAEMON_KILL`,
     `ORCA_KEEP_SHARED_AGENT_HOOKS`).
   - `max-lines` conta só código (pula comentário/linha em branco). Muitos arquivos do main estão
     em exatamente 300: a edição deve somar ZERO linhas neles. Pontos de gancho usados (manter assim):
     - `AccountsPane` importa `getAccountsClaudeSearchEntries, renderClaudeAccountsSection` de
       `./claude/claude-rotation-ui` (wrapper com `...args: Parameters<...>`); UI da edição em
       `settings/accounts/claude/` e busca em `settings/accounts/accounts-claude-auto-switch-search.ts`.
     - `ClaudeAutoSwitchGlobalSettings` (opcional) na interseção de `GlobalSettingsBase`;
       `default-global-settings.ts` idêntico ao main: o default entra em `getDefaultSettings`
       (`src/shared/constants.ts`: `const settings = buildDefaultSettings(...)` +
       `return withClaudeAutoSwitchDefaults(settings)` — não envolver a chamada, o oxfmt reindenta tudo).
     - define `ORCA_APP_EDITION` inline no `electron.vite.config.ts` (1 linha).
     - Detector de limite do Claude: `override` de `createTerminalSideEffectCommandCodeDetector` em
       `runtime/terminal/output/terminal-derived-agent-facts.ts` (a fábrica do main mora em
       `terminal-command-code-completion.ts`): chama `super`, compõe o detector e só varre com
       `terminalSideEffectConsumerAvailable`; `pty-output-ingestion.ts` e
       `runtime-terminal-state-records.ts` idênticos ao main.
       Fato `claude-usage-limit`: a edição acrescenta a variante em
       `shared/terminal/output/terminal-side-effect-facts.ts` e o case em
       `terminal-side-effect-facts-handler.ts`. O main passou o switch a `return` por case; como o
       case da edição é no-op por pane, ele tem de ser o PRIMEIRO case (senão o `return` anterior vira
       `no-useless-return`).
     - Seleção de conta Claude no renderer: `selectClaudeProviderAccount` saiu de
       `runtime/provider-accounts/observations/runtime-provider-accounts-client` para
       `.../runtime-provider-account-selection` — a seção de auto-switch
       (`accounts-pane-auto-switch-section.tsx`) importa do novo caminho.
     - Relógio do relay: o main extraiu a prova para `relay-control-challenge.ts`
       (`proveRelayHostChallenge`, que importa `answerRelayHostChallenge` de `./relay-host-proof`).
       O gancho da edição mora AGORA em `relay-control-challenge.ts`: trocar o import de
       `answerRelayHostChallenge` para `autoswitch-diagnostics/relay-server-clock` (wrapper com
       `now: relayServerNow`); `relay-control-client.ts` só importa `proveRelayHostChallenge` e é
       idêntico ao main. Trace `relay.status` no `onStatus` do `desktop-relay-service.ts`.
     - Domínio do relay: o FortiGuard da rede do usuário bloqueia `*.orca.dev` ("Domain Parking"); só
       `*.onorca.dev` passa. `relay-http-client.ts` é idêntico ao main: desviar para as cells
       `c*.relay.onorca.dev` foi tentado e revertido (bfb245f420d) — o director só devolve
       `edge.relay.orca.dev` e as cells discadas direto fecham 4409 WRONG_CELL. Só resolve liberando
       `*.orca.dev` (e isentando da inspeção SSL) no FortiGate (painel `https://10.199.199.13:9443`).
     - Raiz do daemon: `daemon-host-relocation.ts` importa `LOCAL_HOST_ROOT_NAME` de
       `edition/orca-app-edition` no lugar da constante. Porta WS: `main-process-runtime-launch.ts`
       usa `...(isE2E ? { wsPort: e2eWsPort } : editionRuntimeWsPortOption(app.isPackaged)),` (ramo
       `else` da porta E2E: o arquivo do main está em 299 linhas, a edição só soma o import).
   - Roteador Claude (`claude-accounts/profiles/routing/claude-profile-router.ts`): só `protected` em
     `routedProfile`, `writePointer`, `setUp`, `describe` (`userHome`/`selectedProfile` são públicos no
     main) + `'claudeAutoSwitch'` no Pick; lógica em `claude-autoswitch/claude-rotation-profile-router.ts`.
     Pasta "atual" dos chats nativos: `claudeRoutedHomeAsync` (`claude-profile-routed-home.ts`) devolve
     `router.launchFolder(profile)`; a edição sobrescreve `launchFolder` com a pasta de rotação. Se o main
     criar outra leitura de "pasta da conta atual" a partir de `selectedProfile().home`, ela diverge da
     pasta onde o processo sobe → o chat reinicia o agente antes de cada envio ("outgrown", loop de
     `agentSession.startup`/`provider-exit closeCause evict` no `main.trace.ndjson`, mensagens `pending`).
     `claude-profile-provisioning.ts` idêntico ao main: a lista de chaves da conta usada na passagem de
     login mora em `claude-autoswitch/claude-rotation-account-state.ts` (o main trocou para allowlist de
     chaves compartilhadas, que apagaria o estado de projeto das sessões na pasta de rotação).
   - Código movido pelo main (ex. runtime → `terminal/output/`): seguir o import novo; métodos usados
     em classe ancestral viram `protected abstract` no topo dela (padrão do main).
   - Ratchet `claude-credential-persistence-ratchet` proíbe fs em `claude-accounts/`: o leitor de
     transcrito mora em `src/main/claude-usage/claude-limit-transcript-check.ts`. O handler IPC
     `claudeAccounts:findRecentLimitError` (edição) fica em `ipc/accounts/claude-accounts.ts`; o main
     dividiu em `registerClaudeAccountIpcHandlers` (recebe um registrar `ipc` injetado — usar
     `ipc.handle`, não `ipcMain.handle`) e o wrapper `registerClaudeAccountHandlers` que chama
     `setWslSignInLinkOpener`.
5. `pnpm install --frozen-lockfile` **e** `pnpm --dir mobile install --frozen-lockfile` (o wrapper
   faz `cd` para a raiz, então `cd mobile && ...` instala a raiz de novo; sem o do mobile,
   `build:mobile-web` falha com "Could not resolve @tanstack/react-query"/"markdown-it" ou
   "katex-page-style.generated", que o postinstall do mobile gera), depois `pnpm tc`. Erro de tipo vindo só do main (arquivo idêntico a
   `origin/main`) também bloqueia o build: corrigir mínimo e citar na mensagem do merge.
6. `git add`, commit via wrapper com mensagem descrevendo cada resolução
   (`orca-env.cmd git commit -F <arquivo>`). O pre-commit roda oxlint em tudo que foi staged;
   `max-lines` costuma estourar em arquivos que ganharam linhas dos dois lados — rodar antes
   `oxlint` nos arquivos de `git diff --cached --name-only origin/main`.
   Se o hook falhar com "No files found to lint", conferir que o lint-staged em `package.json`
   ainda passa `--no-error-on-unmatched-pattern` aos dois `oxlint` (merge grande cria blocos só com
   arquivos ignorados).
   Mensagens: gravar com a ferramenta Write (o `Set-Content -Encoding utf8` do PS 5.1 põe BOM).
   O formatador do pre-commit deixa reformatações de arquivos do main no working tree: não
   descartar e não usar `git add -A` em pasta inteira; adicionar só os arquivos tocados.
   Se o lint-staged terminar com "[FAILED] ... paths are ignored by one of your .gitignore files"
   (docs/reference, docs/schemas), o commit sai mesmo assim, mas sem a formatação: cruzar
   `git status` com `git diff --name-only origin/main HEAD`, commitar à parte a formatação dos
   arquivos da edição e guardar o resto em `git stash push -m "reformatacoes do hook (pos-merge <data>)"`.
   O teste da trava do updater fica em `src/main/updater/updater.edition-gate.test.ts` e instancia
   `UpdaterSetup` direto (o main apagou o harness compartilhado): quando quebrar, copiar os `vi.mock`
   de `updater/lifecycle/updater-automatic-download.test.ts`. O caminho oficial só chama o
   `electron-updater` se `fetchNewerReleaseTagsWithReadiness` devolver uma tag mais nova.
   `rate-limit-types` tem dois arquivos com o mesmo nome (o script de imports não resolve): o da
   rotação é `shared/agent-usage/rate-limits/rate-limit-types`.
7. Depois do commit: `pnpm run check:code-quality:changed` e testes:
   `pnpm exec vitest run --config config/vitest.config.ts src/renderer/src/lib/claude-auto-switch
   src/shared/claude-account-rotation.test.ts src/main/claude-accounts src/main/claude-autoswitch
   src/main/autoswitch-diagnostics src/main/edition src/main/startup/open-routing
   src/main/runtime/terminal/output src/main/runtime/mobile-cloud-relay
   src/renderer/src/components/settings/accounts config/scripts/build-windows-cli-launcher.test.mjs`
   e, sozinho, `src/main/updater/updater.edition-gate.test.ts`.
   Falhas conhecidas do ambiente (não são do merge): locale pt-BR ("3,4 mil"), modo 0600 POSIX,
   natives arm64, keychain macOS, separador de caminho WSL, login por código colado no win32,
   caminho 8.3 do TEMP (`ADRIAN~1.CAL`, ex. `persistence-floating-workspace-trust-load`),
   EPERM ao apagar pasta temporária com ACL restrita (`bot-tool-credentials.test.ts`);
   testes de região do relay e `updater.edition-gate` estouram tempo só sob carga — rodar sozinhos.
8. Instalador (SEMPRE, sem perguntar — pedido do usuário): copiar o instalador anterior de `dist-autoswitch` para uma subpasta,
   rodar em background `orca-env.cmd pnpm build:win:autoswitch > dist-autoswitch\build.log`.
   Entregar caminho, tamanho e SHA-256 (`SHA256SUMS.txt`). O usuário instala (fechar o Autoswitch antes).
