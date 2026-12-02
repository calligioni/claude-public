---
name: cenarios-teste
description: Gera os cenários de teste de uma atividade KPL (Bug/PBI) a partir da solução entregue e, após aprovação do usuário, cria uma Task filha por cenário no Azure DevOps (Activity=Testing, atribuída ao Renan) para o QA executar. Use quando o usuário pedir "cenários de teste", "tasks de teste para o QA" ou /cenarios-teste <WI>.
---

# Cenários de teste para o QA

Adaptada em 01/12/2026 da skill do Rodolpho (`F:\DEV\rodolpho.reinert\.claude\skills\cenarios-teste`), para o
ambiente do Adriano. Mudanças em relação à original:
- usa a API REST com o PAT cifrado, em vez do MCP;
- projeto "Onclick - Produtos";
- `Custom.Reprova` obrigatório;
- descrição em HTML;
- caminho de menu conferido no `ABACOS_MENU.dfm`.

## Objetivo
Transformar a solução implementada em cenários que o QA executa **sem conhecer o código**, com uma Task por
cenário, para que a validação da entrega fique rastreável no WI.

## Argumentos
- `/cenarios-teste 104004` → atividade específica.
- `/cenarios-teste` → a atividade do contexto da conversa (ex.: o item que acabou de passar pelo `/loopDevKPL`).

## Constantes
- Org `onclickbr`, projeto **"Onclick - Produtos"**.
- PAT: `PAT="$(powershell -NoProfile -File "$LOCALAPPDATA/orca-autoswitch-devops/ler-pat.ps1")"` no próprio comando.
  Nunca exibir o PAT, nunca ecoar, nunca gravar.
- Responsável padrão das tasks de teste: **Renan Andrade Ribeiro** (`renan.andrade@onclick.com.br`), salvo instrução
  contrária do usuário.

## Passos

### 1. Ler a atividade
`GET …/_apis/wit/workitems/<WI>?$expand=all&api-version=7.0`. Ler estes campos:
- título, tipo, área, sprint;
- o problema original: Bug → `ReproSteps`; PBI → `Description` + `AcceptanceCriteria`;
- **o campo técnico** `Custom.578f70b4-505a-4b78-8ae7-6a18e68b14ec` (Conclusão da análise), a fonte principal;
- as filhas (`System.LinkTypes.Hierarchy-Forward`).

### 2. Ver se já existem tasks de teste
Se já houver filhas `[TESTE] …`, listá-las e perguntar se é para completar ou parar. Nunca duplicar cenário.
O script também pula título repetido.

### 3. Analisar a solução
Use as fontes nesta ordem:
1. O campo técnico.
2. A matriz de testes do `planos/LOOP_<ID>.md`, quando a atividade passou pelo loop. Os cenários T1..Tn com antes
   × depois são o melhor ponto de partida.
3. Os commits e o diff da atividade (`git log origin/baseline --grep <WI>` nos dois repos) e a descrição do PR.
4. O contexto da conversa.

Identifique quatro grupos:
- **Fluxo principal**: o cenário exato que reproduzia o defeito ou que a funcionalidade atende.
- **Variações de configuração**: tags de interface, flags de cadastro, parâmetros, e **Cloud × OnPremise** quando a
  entrega vale para os dois.
- **Regressão**: processos vizinhos que passam pelo mesmo objeto alterado e **não** devem mudar. São os chamadores
  mapeados no loop.
- **Casos de borda**: nulo, quantidade maior que 1, combinações raras citadas na análise.

### 4. Propor os cenários e esperar aprovação (obrigatório)
Mostre uma lista numerada. Cada cenário segue este formato:
```
### Cenário N — <título curto>
- Pré-condições: <configuração e dados necessários, em linguagem de tela>
- Passos: <numerados, executáveis pelo QA, com caminho de menu completo>
- Resultado esperado: <verificável na tela ou no documento (NF-e, etiqueta, relatório)>
```
Diretrizes:
- 3 a 8 cenários; qualidade vale mais que quantidade.
- Sempre ao menos **1 de regressão**.
- **Caminho de menu completo**, conferido no `ABACOS_MENU.dfm`, sem pular nível. Exemplo: Comercial e Faturamento
  › Movimentações › Pedidos › Análise de estoque.
- Linguagem do usuário do sistema: nada de procedure, tabela ou coluna. Se o QA precisa de um dado, diga onde vê-lo
  na tela.
- Não inventar cenário sem base na solução entregue.
- Cliente e base de teste: diga em que ambiente o QA executa (SANDBOX/homologação). Nunca base de produção de cliente.

**Pare e espere** a aprovação ou os ajustes do usuário antes de criar qualquer task.

### 5. Criar as tasks
1. Gravar os cenários aprovados em `C:\temp\t<WI>\cenarios.json`:
   ```json
   [ {"titulo": "...", "precondicoes": "...", "passos": ["...", "..."], "esperado": "..."} ]
   ```
2. Validar sem criar nada:
   ```bash
   S="$APPDATA/orca-autoswitch/claude-profiles/autoswitch-rotation/home/skills/cenarios-teste/scripts"
   PAT="$(powershell -NoProfile -File "$LOCALAPPDATA/orca-autoswitch-devops/ler-pat.ps1")" python -I "$S/cria_tasks_teste.py" <WI> 'C:\temp\t<WI>\cenarios.json' --validar
   ```
3. Rodar de novo sem `--validar`.

O script cria cada task assim:
- título `[TESTE] <título>`, filha do WI, com a área e a sprint do pai;
- `Activity = Testing`, atribuída ao Renan (`--responsavel` muda), `Custom.Reprova = 0`, estado "To Do";
- descrição em HTML.

### 6. Confirmar
Informe quantas tasks foram criadas e o ID, título e URL de cada uma, e confirme `Activity=Testing` e o responsável.

## Regras
- Cenários em PT-BR, com acentuação correta, para o QA executar sem conhecer o código.
- Título sempre com o prefixo `[TESTE] `.
- Nunca criar task sem aprovação explícita dos cenários (passo 4).
- Nunca duplicar task de teste.
- As tasks `[TESTE]` **não são** a task de horas: a `/finalizar-atividade-kpl` (passo 7) não pode reusá-las para
  apontar horas.
