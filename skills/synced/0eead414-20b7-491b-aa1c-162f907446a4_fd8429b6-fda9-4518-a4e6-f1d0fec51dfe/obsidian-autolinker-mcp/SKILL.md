---
name: obsidian-autolinker-mcp
description: >
  Gera automaticamente links internos entre notas do Obsidian usando MCP e análise direta do Claude — sem API key.
  Lê todas as notas via Obsidian MCP, analisa relações conceituais no próprio contexto da conversa,
  e injeta seções de wikilinks no rodapé de cada nota. Idempotente — pode rodar várias vezes sem duplicar links.
  Use esta skill sempre que o usuário mencionar: Obsidian auto-link, vincular notas, rede de conhecimento,
  knowledge graph, backlinks automáticos, interligar notas, conectar notas do Obsidian, gerar links entre notas,
  organizar vault, mapear relações entre notas, ou qualquer pedido para criar conexões automáticas
  entre notas markdown. Também trigger quando o usuário pedir para "rodar o autolinker" ou "atualizar links".
---

# Obsidian Auto-Linker (MCP Edition)

Gera seções de links internos (`[[wikilinks]]`) no rodapé de cada nota do Obsidian,
formando uma rede de conhecimento navegável. Usa o MCP do Obsidian para leitura/escrita
e a inteligência do próprio Claude para análise — nenhuma API key externa necessária.

## Arquitetura

Diferente de scripts standalone, esta skill opera como um workflow conversacional:

```
Obsidian MCP (I/O)  ←→  Claude (análise)  ←→  Helper Script (processamento)
     ↓                        ↓                        ↓
  Lê/escreve notas    Identifica relações     Parse, dedup, monta seções
```

- **Obsidian MCP**: lista e lê notas do vault, escreve as atualizações de volta
- **Claude**: analisa os conceitos e identifica relações (sem chamada externa)
- **Helper script**: processa JSON, controla idempotência, monta o markdown dos links

## Pré-requisitos

O usuário precisa ter um MCP server do Obsidian conectado. Os mais comuns são:

| Server MCP | Tools típicas |
|-----------|---------------|
| `obsidian-mcp` (comuidade) | `list-files-in-vault`, `get-note-content`, `update-note-content`, `search-in-vault` |
| `obsidian-local-rest-api` | `list-files`, `read-file`, `write-file`, `search` |
| `obsidian-bridge` | `vault_list`, `vault_read`, `vault_write` |

A skill se adapta automaticamente ao MCP disponível — basta que haja ferramentas para:
1. **Listar** arquivos do vault
2. **Ler** conteúdo de uma nota
3. **Escrever/atualizar** conteúdo de uma nota

## Fluxo de execução — Passo a passo

Siga estas fases em ordem. Cada fase tem instruções detalhadas abaixo.

### Fase 0: Descoberta do MCP

Antes de tudo, identifique quais ferramentas MCP do Obsidian estão disponíveis.

1. Use `tool_search` com termos como `obsidian`, `vault`, `note`, `file` para encontrar as ferramentas
2. Mapeie mentalmente qual ferramenta serve para: LISTAR, LER, ESCREVER
3. Se não encontrar ferramentas do Obsidian, informe o usuário que precisa conectar o MCP server do Obsidian

Se o usuário informar qual servidor MCP está usando, ótimo. Se não, descubra testando as ferramentas.

### Fase 1: Inventário do Vault

Use a ferramenta de LISTAR para obter todos os arquivos `.md` do vault.

Ao listar, aplique filtros:
- Ignorar pastas: `.obsidian`, `.trash`, `templates` (e qualquer pasta que o usuário pedir para excluir)
- Ignorar arquivos que não são `.md`
- Registrar o caminho completo de cada nota

Copie o script helper para o diretório de trabalho e use-o para gerenciar o inventário:

```bash
cp /path/to/obsidian-autolinker-mcp/scripts/autolinker_engine.py /home/claude/autolinker_engine.py
```

Salve a lista de notas em um arquivo JSON para o helper processar:

```bash
python /home/claude/autolinker_engine.py init --notes-json /home/claude/vault_notes.json
```

### Fase 2: Leitura e Indexação

Leia o conteúdo de cada nota via MCP e alimente o helper script.

**Estratégia de batching por contexto:**
O contexto do Claude é finito. Para vaults grandes (50+ notas), processe em lotes:

1. Leia até **15 notas por vez** via MCP
2. Para cada nota lida, execute o helper para extrair e salvar o índice:

```bash
python /home/claude/autolinker_engine.py index \
  --name "Nome da Nota" \
  --path "caminho/relativo.md" \
  --content "conteúdo completo da nota aqui (escapado)"
```

Alternativa mais prática — salve o conteúdo em arquivo temporário:

```bash
# Salvar conteúdo da nota em arquivo temp
cat > /tmp/note_content.md << 'NOTEEOF'
<conteúdo da nota aqui>
NOTEEOF

# Indexar
python /home/claude/autolinker_engine.py index \
  --name "Nome da Nota" \
  --path "caminho/relativo.md" \
  --content-file /tmp/note_content.md
```

O helper extrai automaticamente: título, tags, wikilinks existentes, e um resumo dos conceitos.

3. Após indexar todas as notas, gere o relatório de conceitos:

```bash
python /home/claude/autolinker_engine.py summarize
```

Isso imprime um resumo compacto de cada nota — ideal para a próxima fase.

### Fase 3: Análise de Relações (feita pelo Claude)

Esta é a fase central. O Claude analisa as notas e identifica relações **sem nenhuma API externa**.

1. Leia o sumário gerado pelo `summarize`
2. Para cada nota, identifique quais outras notas se relacionam, considerando:
   - **Sobreposição temática**: notas que falam do mesmo assunto
   - **Complementaridade**: uma nota aprofunda o que outra menciona superficialmente
   - **Hierarquia**: conceito geral ↔ caso específico
   - **Referências implícitas**: mesmos conceitos com termos diferentes
   - **Contexto técnico**: ferramentas, tecnologias ou processos em comum

3. Para cada relação identificada, atribua:
   - **score** (0.0 a 1.0): força da conexão
   - **reason**: frase curta explicando a relação (máx 60 caracteres)

4. Registre as relações no helper:

```bash
python /home/claude/autolinker_engine.py add-relation \
  --source "Nota A" \
  --target "Nota B" \
  --score 0.85 \
  --reason "Ambas abordam otimização SQL Server"
```

Para eficiência, registre várias relações de uma vez via JSON:

```bash
python /home/claude/autolinker_engine.py add-relations-batch --json '[
  {"source": "Nota A", "target": "Nota B", "score": 0.85, "reason": "Ambas abordam otimização SQL"},
  {"source": "Nota A", "target": "Nota C", "score": 0.7, "reason": "A complementa com exemplos de C"}
]'
```

**Dicas para análise de qualidade:**
- Pense como um pesquisador navegando o vault: quais links seriam úteis?
- Evite relações genéricas demais (ex: "ambas são sobre tecnologia")
- Prefira relações específicas e acionáveis
- Se o vault tem temas distintos (ex: trabalho + hobbies), não force links entre eles
- Links bidirecionais são gerados automaticamente pelo helper

### Fase 4: Geração e Preview

Gere um preview antes de aplicar as mudanças:

```bash
python /home/claude/autolinker_engine.py preview \
  --max-links 8 \
  --min-score 0.6
```

Isso mostra para cada nota quais links seriam adicionados. Apresente o resultado ao usuário de forma clara e organizada. Exemplo:

```
📋 Preview — Autolinks para 6 notas:

📄 SQL Server Performance
   → [[Monitoramento Infraestrutura]] — Monitoramento de queries SQL (0.90)
   → [[Arquitetura ERP KPL]] — Stored procedures do banco do ERP (0.80)

📄 Azure DevOps Pipelines
   → [[Python Automação]] — Integração via API REST do DevOps (0.85)
   → [[Arquitetura ERP KPL]] — Deploy e sprints do ERP (0.80)
```

Pergunte ao usuário: **"O preview está bom? Posso aplicar?"**

### Fase 5: Aplicação via MCP

Após confirmação do usuário, gere as seções finais e escreva de volta nas notas.

1. Gere todas as seções de uma vez:

```bash
python /home/claude/autolinker_engine.py generate \
  --max-links 8 \
  --min-score 0.6
```

O helper retorna um JSON com o mapa `{path: novo_conteúdo_completo}`.

2. Para cada nota modificada, use a ferramenta MCP de ESCREVER para atualizar o conteúdo.

3. Após terminar, exiba o resumo:

```bash
python /home/claude/autolinker_engine.py stats
```

## Idempotência

A seção de links é sempre delimitada por marcadores HTML:

```markdown
<!-- AUTOLINKS:START -->
---
## 🔗 Notas Relacionadas

- [[Nota A]] — Descrição da relação
- [[Nota B]] — Outra descrição

<!-- AUTOLINKS:END -->
```

Esses comentários são invisíveis no Obsidian mas permitem ao helper:
- **Detectar** se a nota já tem uma seção de autolinks
- **Remover** a seção antiga antes de gerar a nova
- **Preservar** 100% do conteúdo original da nota

Em re-execuções, o conteúdo entre `AUTOLINKS:START` e `AUTOLINKS:END` é substituído.
O corpo da nota nunca é tocado.

## Parâmetros configuráveis

O usuário pode ajustar (perguntar se não especificou):

| Parâmetro | Default | O que faz |
|-----------|---------|-----------|
| max-links | 8 | Máximo de links por nota |
| min-score | 0.6 | Relevância mínima (0-1) para incluir um link |
| exclude | templates | Pastas a ignorar (separadas por vírgula) |
| language | pt | Idioma das descrições (`pt` ou `en`) |

## Vaults grandes (50+ notas)

Para vaults com muitas notas, o contexto pode ficar apertado. Estratégia:

1. **Leitura em lotes**: leia 15 notas por vez via MCP, indexe via helper, libere contexto
2. **Análise em clusters**: agrupe notas por pasta ou tag antes de analisar relações
3. **Progressivo**: informe o progresso ao usuário a cada lote ("Processando lote 2/5...")

O helper script mantém todo o estado em disco (`/home/claude/autolinker_state.json`),
então é seguro processar em múltiplas rodadas sem perder dados.

## Tratamento de erros

- Se uma nota falhar na leitura via MCP, registre e continue com as demais
- Se a escrita MCP falhar, reporte qual nota falhou e tente novamente
- O helper salva estado a cada operação — interrupções não perdem progresso
- Ao final, sempre mostre o resumo com sucessos e falhas

## Checklist rápido para o Claude

Ao executar esta skill:

1. ☐ Descobrir ferramentas MCP do Obsidian disponíveis (Fase 0)
2. ☐ Copiar `autolinker_engine.py` para `/home/claude/`
3. ☐ Listar notas do vault via MCP (Fase 1)
4. ☐ Ler e indexar cada nota via MCP + helper (Fase 2)
5. ☐ Analisar relações usando raciocínio próprio (Fase 3)
6. ☐ Mostrar preview ao usuário e pedir confirmação (Fase 4)
7. ☐ Aplicar mudanças via MCP (Fase 5)
8. ☐ Exibir resumo final
