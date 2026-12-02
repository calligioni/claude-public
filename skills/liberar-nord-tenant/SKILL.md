---
name: liberar-nord-tenant
description: Libera o Nord para um tenant Ábacos — deploy dos objetos, bypass de login preservando a versão do cliente, registro no SSOC e teste de acesso ponta a ponta. O critério de pronto é UM só - o login funcionar. Trigger: /liberar-nord-tenant <nome ou banco do tenant>
---

# Liberar o Nord para um tenant

**O critério de pronto é o login funcionar.** Tudo o mais (objetos, registro, configuração)
existe para isso. Termine sempre chamando a `PADM_P_LOGIN` com a senha diária e vendo
`@pLOGINVALIDO = 'S'` (S = login VÁLIDO, apesar do nome; com senha errada vem 'N' — medido de novo
em 06/10/2026 na AZACESSORIOS) — não confie em "deploy concluído".

Contexto fixo: repo Nord em `F:\DEV\adriano.calligioni\NORD`, pacote em `sql\`
(`_deploy_tenant.ps1`, `_register_tenant_ssoc.sql`, `README_DEPLOY_TENANT.md`).
SSOC em `10.250.240.9` (`ssocAdmin`). Servidores dos tenants: SRVDBSKPL01/02/06.

---

## Fase 1 — Levantar (só leitura, nunca pule)

```sql
-- 1. achar o tenant
SELECT a.Name, e.Connection_URL, e.Database_Name, e.User_Name
FROM CENTRAL.dbo.Environments e
JOIN CENTRAL.dbo.Accounts a ON a.Environment_Id = e.Id
WHERE e.Database_Name LIKE '%<hash>%' OR a.Name LIKE '%<nome>%'

-- 2. já registrado?
SELECT Account, DbExternalHost, DbInternalHost, DbDatabaseName, DbApplicationUser
FROM SSOC.dbo.ProductAccountConnection ORDER BY Account
```

Depois, por `OPENQUERY(<servidor>, ...)` no banco do tenant:
- **núcleo do KPL íntegro**: `PCOM_C_PEDSAI`, `PCOM_P_PDSFECCAD`, `TEST_SALPRO`,
  `PADM_P_LOGIN`, `FGEN_S_GERSEN`, `TACE_USUSIS`, `TCOM_CLIFOR`, `TFIN_DOCPAR` (8 de 8)
- **objetos Nord já existentes**: `name LIKE 'WRAP[_]%'` — zero = provisionamento limpo
- **pré-requisito do bypass**: `SELECT COUNT(*) FROM TACE_USUSIS WHERE USUS_COD = -1` tem de ser 1
- **usuários de aplicação**: `sys.database_principals WHERE name LIKE 'app%' OR name LIKE '%api%'`,
  e o papel de cada um (`db_owner`?)

---

## Fase 2 — A ARMADILHA: a versão do `PADM_P_LOGIN` varia por tenant

**Esta é a razão de a skill existir.** O `sql/43_padm_p_login_kpl_root.sql` carrega o
**corpo inteiro** da procedure, copiado do SANDBOX. Aplicá-lo num tenant de release
diferente **substitui a lógica de login do cliente pela do SANDBOX** — silenciosamente.

Meça antes, nos tenants conhecidos **e** no novo:

```sql
SELECT LEN(m.definition) AS tam, CHECKSUM(m.definition) AS chk,
       CASE WHEN m.definition LIKE '%KPL.ROOT%' THEN 'tem bypass' ELSE 'SEM bypass' END
FROM <db>.sys.sql_modules m JOIN <db>.sys.objects o ON o.object_id = m.object_id
WHERE o.name = 'PADM_P_LOGIN'
```

Medido em 15-17/09/2026: SANDBOX/MIESS/VIVARA **4.442** (checksum idêntico, script 43
aplicado), **RIEDE 5.035** (versão própria), **VITRINEDIRETA 4.268** e **ACM 4.268 —
checksum `-1256104845`, byte a byte IGUAIS entre si** e diferentes do SANDBOX.
Ou seja: **a maioria dos tenants diverge**, e há famílias de release — achar um tenant já
tratado com o mesmo checksum é atalho: o pós-estado esperado já é conhecido, o que dá uma
conferência a mais no fim. Trate divergência como o caso normal, não a exceção.

**A família `-1256104845` (4.268, SEM bypass) tem TRÊS membros**, e os dois primeiros já
foram tratados: ACM e VITRINEDIRETA saíram de `4.268 / -1256104845` e chegaram, byte a
byte iguais entre si, a **`5.277 / 482126782`**. O terceiro é **A1ACESSORIOS /
ABACOS_622NNYB** (medido em 02/10/2026, ainda sem bypass). Quando o tenant novo cai numa
família já tratada, **o alvo não é "ficou maior": é o CHECKSUM do destino** — e dois
tenants que chegaram ao mesmo valor a partir do mesmo ponto de partida são um controle
forte de que o bloco foi inserido no lugar certo.

**Não confira pelo TAMANHO do bloco — esse número não reproduz.** A primeira versão desta
skill dizia "o bloco de 1.005 caracteres"; medido em 02/10/2026, o bloco de marcador a
marcador no `sql/43` tem **22 linhas e 924 caracteres** em LF, e o delta observado nos dois
tenants tratados é **1.009** (5.277 − 4.268). Nenhum dos três explica os outros dois (CRLF,
indentação e o que mais foi inserido no ato ficam por medir). O que é verificável é o
checksum de destino — use esse.

- **Tamanho igual ao do SANDBOX** → pode rodar o 43 normalmente.
- **Tamanho diferente** → **`-Skip 43`** e aplique o bypass à mão (Fase 4).

Cuidado com o falso positivo: a procedure pode citar `FGEN_S_GERSEN` **sem** ter o bypass
(a função é do mecanismo normal de senha do KPL). O teste é `LIKE '%KPL.ROOT%'`.

---

## Fase 3 — Deploy dos objetos

Modo Linked (padrão) só precisa das credenciais do `ssocAdmin`, que já são default do script:

```powershell
cd F:\DEV\adriano.calligioni\NORD\sql
# ensaio primeiro
.\_deploy_tenant.ps1 -TargetDb <DB> -LinkedServer <SRV> -Account <CONTA> -IncludeSsoc -DryRun
# aplicar (com -Skip 43 se a versão do login divergir)
.\_deploy_tenant.ps1 -TargetDb <DB> -LinkedServer <SRV> -Account <CONTA> -IncludeSsoc -Skip 43
```

**Confira por fora, não só pelo "✅ Deploy concluído".** Conte `WRAP_%` no tenant novo e
compare com um tenant que funciona — devem bater. O número de `vw_%` varia um pouco por
versão do KPL (316–323), e isso é normal.

**O alvo de `WRAP_%` ENVELHECE a cada folha de paridade entregue — meça-o no SANDBOX na
hora, nunca copie daqui.** Esta skill dizia **72** (15/09/2026); em **02/10/2026** o
SANDBOX tem **137**, e a série passou de 128 para **509 objetos esperados** em 340 scripts
numerados (177 de tenant + 163 de SSOC). Quem copiar o número velho declara o deploy
completo com 65 wrappers faltando. A medição é uma linha:

```sql
SELECT COUNT(*) FROM <db>.sys.objects WHERE type='P' AND name LIKE 'WRAP[_]%'
```

O **`-VerifyOnly` é o instrumento melhor**, porque ele deriva o esperado da própria série
em vez de um número escrito: ele imprime `existem: N  faltam: M` e NOMEIA cada objeto que
falta com o script que o cria. Rode-o antes (espera-se `faltam: <tudo>`) e depois
(espera-se `faltam: 0`) — é o par que prova o deploy, não o "concluído".

O log pode sair vazio se o redirecionamento cair noutro contexto — a saída real está no
arquivo de saída da tarefa em segundo plano. **Verifique o banco, não o log.**

---

## Fase 4 — O bypass preservando a versão do cliente

Faça **tudo em memória**, sem round-trip por arquivo: gravar e reler arquivo com acento é
onde nasce mojibake (o projeto já perdeu texto que o operador lê por isso).

1. Leia a definição atual direto do banco e **guarde um backup** em arquivo.
2. Extraia o bloco do bypass do `sql/43_padm_p_login_kpl_root.sql` — são as linhas entre
   `-- ═══` / `-- [BYPASS SUPER-USER kpl.root]` e `-- [/BYPASS]` (24 linhas em 15/09/2026).
3. Insira **logo após o primeiro `AS` + `BEGIN`** e troque a **primeira** ocorrência de
   `CREATE PROCEDURE` por `ALTER PROCEDURE` (a procedure começa com bloco de comentário,
   então âncora `^\s*CREATE` NÃO casa — use a primeira ocorrência, sem âncora de início).
4. **As quatro checagens antes de executar** — se qualquer uma falhar, aborte sem aplicar:
   - contém `KPL.ROOT`;
   - virou `ALTER PROCEDURE dbo.PADM_P_LOGIN`;
   - não sobrou `CREATE PROCEDURE`;
   - **o resto é idêntico ao original** — remova o bloco do texto novo, desfaça a troca
     `ALTER`→`CREATE`, ignore espaços em branco, e compare com a definição original.
     Esta é a checagem que garante que você só acrescentou.
5. Aplique e **verifique a codificação no banco**: acento intacto (`di` + á + `ria`),
   **zero** ocorrência de `Ã` (mojibake) e zero `?`.

**Nunca leia `sys.sql_modules` pelo SQLCMD para julgar acento** — ele converte a saída para
o codepage do console e inventa `?`. Use SqlClient, ou `UNICODE(SUBSTRING(...))` no servidor.

### Quando o tenant cai numa FAMÍLIA já tratada, derive o bloco POR DIFERENÇA

Medido em 02/10/2026 na A1ACESSORIOS, terceiro membro da família `4.268`. Extrair o bloco
do `sql/43` **funciona e é aproximado**: o resultado deu 5.376 contra os 5.277 dos dois
tenants já tratados, porque o `sql/43` ganhou uma linha de moldura desde setembro. Derivar
o bloco da DIFERENÇA entre o corpo do tenant tratado e o original dá **critério exato**:

```
insercao = diff(corpo_do_ACM, corpo_original)      # 1.009 chars, exatamente 5277-4268
novo     = original[0..i] + insercao + original[i..]    # i = offset do fim do AS/BEGIN
novo     = primeira ocorrencia de CREATE PROCEDURE -> ALTER PROCEDURE
```

E aí a conferência deixa de ser "ficou maior" e passa a ser **igualdade byte a byte**.
Quatro armadilhas, as quatro encontradas nesta volta:

- **Compare os dois corpos CRUS.** Prefixo+sufixo comum só isola **UMA** região de
  diferença; se você trocar `CREATE`→`ALTER` **antes** de comparar, cria uma segunda e o
  algoritmo engole tudo entre as duas — aqui deu um falso alarme de "357 chars
  estruturais". Troque **depois** de derivar.
- **O SQL Server normaliza `ALTER PROCEDURE` para `CREATE PROCEDURE` no
  `sys.sql_modules`.** Logo o alvo pós-`ALTER` é o **mesmo** tamanho e o **mesmo** hash do
  tenant tratado, não "menos 1 caractere" — eu previ 5.276 e o banco devolveu 5.277.
  É também por isso que o corpo de um tenant tratado aparece com `CREATE`: não quer dizer
  que alguém o aplicou com `DROP`+`CREATE`.
- **Use `ALTER`, nunca `DROP`+`CREATE`** — `ALTER` preserva os GRANTs da proc nativa.
- **`CHECKSUM()` NÃO prova "byte a byte"** — ele colide, e é fraco justamente em textos do
  mesmo tamanho, que é o caso aqui. A afirmação "ACM e VITRINEDIRETA são byte a byte
  iguais" era apoiada em `CHECKSUM` e só virou fato quando medida com
  `HASHBYTES('MD5', ...)` (os dois dão `5CC60EA8118A636BF518E06B47E6FF70`). Para igualdade
  de corpo use MD5; `CHECKSUM` serve para TRIAR, não para concluir.

**A sétima checagem, que é a melhor de todas:** depois de aplicar, releia o corpo, desfaça
a troca `ALTER`→`CREATE` e compare o MD5 com o do tenant tratado. Se bater, o tenant novo
ficou **byte a byte idêntico** a um que comprovadamente funciona — nenhuma outra
verificação chega perto disso.

---

## Fase 5 — Registro no SSOC (sem isso NINGUÉM loga)

```
ExternalHost = nome do servidor (SRVDBSKPL01/02/06)
InternalHost = IP interno (10.250.240.101/103/104) — é o que o gateway usa em runtime
ProductKey   = EC88075E-547F-4044-B040-8FB0575C8E6F (fixo, Front/src/lib/config.ts)
```

Registre com **parâmetros**, nunca interpolando senha em texto de SQL. O
`_register_tenant_ssoc.sql` serve via `sqlcmd -v`; em PowerShell, use `SqlCommand.Parameters`.

**A credencial sai de `CENTRAL.dbo.ClientConfigurations`, NÃO de `CENTRAL.dbo.Environments`:**

```sql
SELECT a.Name, cc.DbExternalHost, cc.DbInternalHost,
       cc.DbApplicationUser, senha_chars = LEN(cc.DbApplicationPassword)
FROM CENTRAL.dbo.ClientConfigurations cc
JOIN CENTRAL.dbo.Accounts a ON a.Environment_Id = cc.Environment_Id
WHERE cc.Environment_Id = <id do tenant>
```

As duas tabelas do CENTRAL respondem coisas diferentes, e a `Environments` é a errada para
este fim — **as duas medidas em 02/10/2026 sobre os OITO tenants** (A1ACESSORIOS, ACM,
DEVOPS001, MIESS, RIEDE, SANDBOX, VITRINEDIRETA, VIVARA):

| fonte | traz o usuário DEDICADO (`app%`) |
|---|---|
| `CENTRAL.dbo.ClientConfigurations.DbApplicationUser` | **8 de 8** |
| `CENTRAL.dbo.Environments.User_Name` | **1 de 8** (só ACM; os outros 7 trazem `kpl.api.sql`) |

E o **controle positivo** que decide: nas **7 contas já registradas**, usuário E senha da
`ClientConfigurations` batem **byte a byte** com o que está no `ProductAccountConnection`
do SSOC — 7 de 7. É de lá que as sete vieram.

A versão anterior desta skill mandava olhar a `Environments` e, com ela, a regra "só
pergunte ao usuário quando o CENTRAL tiver apenas o compartilhado" dispararia a pergunta em
**7 dos 8 casos** — sendo que o dedicado existe em 8 de 8 na outra tabela. **A amostra
nunca esteve errada; a TABELA estava.** Esta é a segunda correção do mesmo parágrafo: a
primeira trocou "todos" por "varia", o que ainda era descrever o sintoma. `Environments` é
o cadastro do ambiente para o KPL; `ClientConfigurations` é o das credenciais de aplicação.

- `cc.DbInternalHost` e `cc.DbExternalHost` saem da MESMA linha — não monte o host à mão.
- **Teste a credencial antes de registrar** (`SUSER_SNAME()` + `DB_NAME()` +
  `IS_ROLEMEMBER('db_owner')` numa conexão direta). Custa um comando e separa "achei a
  senha" de "a senha funciona".
- **Por que o dedicado importa**: `kpl.api.sql` é a **mesma conta em todos os tenants** —
  uma credencial vazada dá acesso a todos os clientes. O `appABACOS_<hash>` é por tenant.
  Com a tabela certa, **não há decisão a tomar nem pergunta a fazer**: use o dedicado.
- Só pergunte se a `ClientConfigurations` do tenant vier **sem** `DbApplicationUser` — caso
  que não apareceu em nenhum dos oito.

---

## Fase 6 — O teste que define "pronto"

**Duas coisas que a primeira versão desta skill errava, e as duas MEDIDAS em 02/10/2026
no SANDBOX (bypass já aplicado), com controle nos dois sentidos:**

| chamada | `@pLOGINVALIDO` |
|---|---|
| senha diária **CERTA** | **`S`** |
| senha **errada** (`xxxxxx`) | `N` |

1. **`S` = login válido. `N` = inválido.** A versão anterior dizia o contrário ("tem de vir
   `N`", variável chamada `@inv`) — e isso não é detalhe de redação: ela manda, logo
   abaixo, *"se vier outra coisa, reveja a Fase 4"*, ou seja manda **mexer na procedure
   nativa de um cliente por causa de um critério invertido**, justamente quando o bypass
   acabou de funcionar. O nome do parâmetro é `LOGINVALIDO`, e o próprio bloco do `sql/43`
   grava `SET @pLOGINVALIDO = 'S'` no ramo da senha correta — bastava lê-lo, mas o que
   resolve sem discussão é o par certa/errada acima.
2. **A senha vai como MD5 em MAIÚSCULA, não em texto claro.** O bypass compara
   `UPPER(@pUSUS_SEN)` com `UPPER(CONVERT(VARCHAR(32), HASHBYTES('MD5', dbo.FGEN_S_GERSEN('KPL.ROOT')), 2))`.
   Mandar os 6 caracteres crus devolve `N` **com o bypass funcionando** — e aí o diagnóstico
   erra pela segunda vez, na direção oposta.

```powershell
# 1) senha diaria DO TENANT (6 caracteres, nunca exibir)  ->  variavel
$senha = <SELECT dbo.FGEN_S_GERSEN('KPL.ROOT')>
# 2) hash MD5 maiusculo, que e o que o cliente manda
$md5  = [System.Security.Cryptography.MD5]::Create()
$hash = ((($md5.ComputeHash([Text.Encoding]::ASCII.GetBytes($senha))) |
          ForEach-Object { $_.ToString('X2') }) -join '')
# 3) EXEC dbo.PADM_P_LOGIN  @pUSUS_CPT_SEN=NULL, @pUSUS_SEN=$hash,
#       @pUSUS_NOM_LOG='kpl.root', @pIPADDRESS='127.0.0.1', @pLOGINVALIDO OUTPUT
```

Use `SqlCommand` com `CommandType = StoredProcedure` e o OUTPUT como
`ParameterDirection.InputOutput` — com `Output` puro o Dapper/ADO às vezes devolve `DBNull`.

**Rode SEMPRE os dois casos**, não só o feliz: senha certa tem de dar `S` *e* senha errada
tem de dar `N`. Um `S` sozinho não distingue "o bypass funciona" de "a procedure devolve
`S` para qualquer coisa".

Se o front estiver de pé, feche com um login real pela tela (TRÊS campos: `kpl.root`,
senha do dia, e a **conta** do tenant).

---

## Fase 7 — O que NÃO é seu para decidir

O acesso funciona, mas **cotações não aprovam** até alguém preencher, em
**Admin › Config. Cotação**, os códigos do cliente: unidade de negócio, comercialização,
lote, representante, lista de preço, forma de pagamento e cliente-balcão. É decisão de
negócio. Os perfis já entram pelo script `102`; falta atribuí-los aos usuários.

Diga isso ao usuário ao entregar — senão ele acha que está pronto e descobre no primeiro
pedido.

---

## Regras que valem sempre

- **Banco de cliente é produção.** Levante tudo em leitura, apresente o plano, e só execute
  depois de confirmação — em especial o `ALTER` numa procedure nativa.
- **Guarde backup** do corpo original antes de qualquer `ALTER`.
- **Nunca exiba senha.** Leia para variável, informe só o tamanho.
- **Verifique no banco, não no log.** "Deploy concluído" é a afirmação do script sobre si mesmo.
- **Número vivo se cita com a data da medição.** As contagens originais eram de 15/09/2026
  e três delas estavam velhas ou erradas em 02/10 — veja as Fases 2, 3 e 6.
- Se algo divergir do esperado (versão, contagem, usuário), **meça e relate** em vez de
  seguir pelo caminho feliz. Foi medindo que apareceu a armadilha do `PADM_P_LOGIN`.

### Armadilhas de PowerShell que fazem o roteiro MENTIR (02/10/2026)

As três custaram tempo nesta volta e nenhuma dá erro — elas dão resultado errado calado:

- **`$x = MinhaFuncao ...` captura o `Write-Output` da função JUNTO com o `return`.** O
  teste da Fase 6 "passou" com `$ok` sendo um array `@('  senha CERTA -> ...','S')`, porque
  `@(...) -eq 'S'` devolve `@('S')`, que é truthy. **O veredito estava certo por
  acidente** e as linhas de diagnóstico tinham sumido da tela. Diagnóstico vai por
  `Write-Host` (fora do pipeline); a função retorna só o valor; e imprima o **tipo** e a
  **contagem** ao lado do valor antes de comparar.
- **`.ps1` gerado tem de ser ASCII puro.** O PS 5.1 lê o arquivo como ANSI, então um
  travessão num comentário quebra a string e o script nem compila. (Alternativa: gravar
  com BOM UTF-8.) O texto COM acento que o script manipula vem dos arquivos que ele lê,
  explicitamente como UTF-8 — isso não é problema.
- **`[regex]'padrao'.Replace($s,$novo,1)` chama o `Replace` da STRING**, não o do regex, e
  estoura com "não é possível localizar uma sobrecarga ... contagem de argumentos 3".
  Guarde o regex numa variável primeiro.

E uma que não é de PowerShell, é de método: **ao trocar um valor dentro de um script por
`sed`/`split`/`join`, confira o estado DEPOIS, não antes.** Um contador meu reportou
"1 trocada" contando as ocorrências **antes** da gravação, que não pegou — e o script
seguiu apontando para o `Environment_Id` de **outro cliente**. Só não li a procedure de um
cliente alheio porque o login falhou por acaso. Imprima os dois estados (`antes: N / depois:
M`), que é a mesma regra do `-VerifyOnly` antes e depois do deploy.
