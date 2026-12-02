---
name: n8n-workflow-builder
description: Expert n8n workflow builder with MCP integration. Use when creating, modifying, validating, or debugging n8n workflows. Covers AI Agents, webhooks, HTTP requests, database operations, data transformation, scheduling, and 525+ node types. Integrates with live n8n instance via API. Use for any n8n automation request including WhatsApp bots, CRM integrations, ETL pipelines, notification systems, and AI-powered workflows.
---

# n8n Workflow Builder

Expert skill for creating production-ready n8n automation workflows.

## Quick Start

### Creating a New Workflow

```typescript
// 1. Create basic workflow
n8n_create_workflow({
  name: "My Workflow",
  nodes: [
    {
      id: "trigger",
      name: "Webhook",
      type: "n8n-nodes-base.webhook",
      typeVersion: 2,
      position: [100, 100],
      parameters: {
        path: "my-webhook",
        httpMethod: "POST"
      }
    }
  ],
  connections: {}
})

// 2. Add nodes incrementally
n8n_update_partial_workflow({
  id: "workflow_id",
  operations: [
    {type: "addNode", node: {...}},
    {type: "addConnection", source: "Node A", target: "Node B"}
  ]
})

// 3. Always validate before activating
n8n_validate_workflow({id: "workflow_id"})
```

## Core Workflow Patterns

### Pattern 1: Webhook → Process → Respond

```typescript
const webhookWorkflow = {
  name: "Webhook Handler",
  nodes: [
    {
      id: "webhook", name: "Webhook",
      type: "n8n-nodes-base.webhook", typeVersion: 2,
      position: [100, 300],
      parameters: {path: "handler", httpMethod: "POST", responseMode: "responseNode"}
    },
    {
      id: "process", name: "Process Data",
      type: "n8n-nodes-base.set", typeVersion: 3.4,
      position: [300, 300],
      parameters: {
        mode: "manual",
        fields: {values: [{name: "result", stringValue: "={{$json.data}}"}]}
      }
    },
    {
      id: "respond", name: "Respond",
      type: "n8n-nodes-base.respondToWebhook", typeVersion: 1.1,
      position: [500, 300],
      parameters: {respondWith: "json", responseBody: "={{$json}}"}
    }
  ],
  connections: {
    "Webhook": {main: [[{node: "Process Data", type: "main", index: 0}]]},
    "Process Data": {main: [[{node: "Respond", type: "main", index: 0}]]}
  }
}
```

### Pattern 2: Schedule → Fetch → Store

```typescript
const scheduledWorkflow = {
  name: "Scheduled ETL",
  nodes: [
    {
      id: "schedule", name: "Schedule",
      type: "n8n-nodes-base.scheduleTrigger", typeVersion: 1.2,
      position: [100, 300],
      parameters: {rule: {interval: [{field: "hours", hoursInterval: 1}]}}
    },
    {
      id: "fetch", name: "HTTP Request",
      type: "n8n-nodes-base.httpRequest", typeVersion: 4.2,
      position: [300, 300],
      parameters: {url: "https://api.example.com/data", method: "GET"}
    },
    {
      id: "store", name: "Postgres",
      type: "n8n-nodes-base.postgres", typeVersion: 2.5,
      position: [500, 300],
      parameters: {operation: "insert", table: "data"}
    }
  ],
  connections: {
    "Schedule": {main: [[{node: "HTTP Request", type: "main", index: 0}]]},
    "HTTP Request": {main: [[{node: "Postgres", type: "main", index: 0}]]}
  }
}
```

### Pattern 3: AI Agent with Tools

```typescript
n8n_create_workflow({
  name: "AI Assistant",
  nodes: [
    {
      id: "chat", name: "Chat Trigger",
      type: "@n8n/n8n-nodes-langchain.chatTrigger", typeVersion: 1.1,
      position: [100, 300],
      parameters: {options: {responseMode: "lastNode"}}
    },
    {
      id: "llm", name: "OpenAI",
      type: "@n8n/n8n-nodes-langchain.lmChatOpenAi", typeVersion: 1.2,
      position: [300, 200],
      parameters: {model: "gpt-4o-mini", temperature: 0.7}
    },
    {
      id: "agent", name: "AI Agent",
      type: "@n8n/n8n-nodes-langchain.agent", typeVersion: 1.7,
      position: [300, 300],
      parameters: {
        promptType: "define",
        text: "={{$json.chatInput}}",
        systemMessage: "You are a helpful assistant."
      }
    }
  ],
  connections: {
    "Chat Trigger": {main: [[{node: "AI Agent", type: "main", index: 0}]]},
    "OpenAI": {ai_languageModel: [[{node: "AI Agent", type: "ai_languageModel", index: 0}]]}
  }
})
```

## Node Type Reference

### Triggers (use ONE per workflow)

| Node | Type | Use Case |
|------|------|----------|
| Webhook | `n8n-nodes-base.webhook` | HTTP requests, API endpoints |
| Schedule | `n8n-nodes-base.scheduleTrigger` | Cron jobs, intervals |
| Chat Trigger | `@n8n/n8n-nodes-langchain.chatTrigger` | AI chat interfaces |
| Manual | `n8n-nodes-base.manualTrigger` | Testing, manual execution |

### Data Transformation

| Node | Type | Use Case |
|------|------|----------|
| Set | `n8n-nodes-base.set` | Create/modify fields |
| Code | `n8n-nodes-base.code` | Custom JS/Python logic |
| IF | `n8n-nodes-base.if` | Conditional branching |
| Switch | `n8n-nodes-base.switch` | Multi-path routing |
| Merge | `n8n-nodes-base.merge` | Combine data streams |
| Split Out | `n8n-nodes-base.splitOut` | Array to items |
| Aggregate | `n8n-nodes-base.aggregate` | Items to array |

### HTTP & APIs

| Node | Type | Key Parameters |
|------|------|----------------|
| HTTP Request | `n8n-nodes-base.httpRequest` | url, method, authentication |
| Respond to Webhook | `n8n-nodes-base.respondToWebhook` | respondWith, responseBody |

### Databases

| Node | Type | Operations |
|------|------|------------|
| Postgres | `n8n-nodes-base.postgres` | select, insert, update, delete |
| MySQL | `n8n-nodes-base.mySql` | select, insert, update, delete |
| MongoDB | `n8n-nodes-base.mongoDb` | find, insert, update, delete |

### AI/LangChain (prefix: `@n8n/n8n-nodes-langchain`)

| Node | Type | Purpose |
|------|------|---------|
| AI Agent | `.agent` | Orchestrates tools and reasoning |
| OpenAI Chat | `.lmChatOpenAi` | GPT models |
| Anthropic | `.lmChatAnthropic` | Claude models |
| Google Gemini | `.lmChatGoogleGemini` | Gemini models |
| HTTP Tool | `.toolHttpRequest` | API calls for agent |
| Code Tool | `.toolCode` | Custom logic for agent |
| Memory | `.memoryBufferWindow` | Conversation history |

## AI Connections (CRITICAL)

AI components use **special connection types** that flow TO the consumer:

```typescript
// WRONG - standard connection won't work for AI
{source: "OpenAI", target: "AI Agent"}

// CORRECT - specify AI connection type
{source: "OpenAI", target: "AI Agent", sourceOutput: "ai_languageModel"}
```

### Connection Types

| Type | From → To | Required |
|------|-----------|----------|
| `ai_languageModel` | LLM → Agent | Yes (1-2 models) |
| `ai_tool` | Tool → Agent | Recommended |
| `ai_memory` | Memory → Agent | Optional |
| `ai_outputParser` | Parser → Agent | Optional |
| `ai_embedding` | Embeddings → Vector Store | For RAG |
| `ai_vectorStore` | Vector Store → Tool | For RAG |

## Partial Update Operations

Use `n8n_update_partial_workflow` for incremental changes:

```typescript
n8n_update_partial_workflow({
  id: "workflow_id",
  operations: [
    // Add node
    {type: "addNode", node: {name: "New Node", type: "...", position: [x, y], parameters: {}}},
    
    // Remove node
    {type: "removeNode", nodeName: "Old Node"},
    
    // Update node parameters
    {type: "updateNode", nodeName: "Existing", updates: {"parameters.url": "new-url"}},
    
    // Move node
    {type: "moveNode", nodeName: "Node", position: [400, 300]},
    
    // Enable/disable
    {type: "enableNode", nodeName: "Node"},
    {type: "disableNode", nodeName: "Node"},
    
    // Standard connection
    {type: "addConnection", source: "A", target: "B"},
    
    // AI connection
    {type: "addConnection", source: "LLM", target: "Agent", sourceOutput: "ai_languageModel"},
    
    // Remove connection
    {type: "removeConnection", source: "A", target: "B"},
    
    // Workflow settings
    {type: "updateName", name: "New Name"},
    {type: "activateWorkflow"},
    {type: "deactivateWorkflow"}
  ]
})
```

## Validation Checklist

Always validate before deployment:

```typescript
const result = n8n_validate_workflow({id: "workflow_id"})
// Check result.errors, result.warnings, result.suggestions
```

### Common Errors

| Error | Cause | Fix |
|-------|-------|-----|
| Missing trigger | No trigger node | Add webhook/schedule/manual trigger |
| Disconnected nodes | Node not in flow | Connect with addConnection |
| Missing language model | AI Agent without LLM | Add ai_languageModel connection |
| Missing tool description | HTTP Tool no description | Add toolDescription (15+ chars) |
| Invalid expression | Bad `={{}}` syntax | Check variable paths |

### Auto-fix Available

```typescript
n8n_autofix_workflow({
  id: "workflow_id",
  applyFixes: true,  // false for preview
  fixTypes: ["expression-format", "typeversion-correction", "webhook-missing-path"]
})
```

## Discovery Tools

### Find Nodes

```typescript
// Search by keyword
search_nodes({query: "slack", includeExamples: true})

// List by category
list_nodes({category: "trigger", limit: 50})

// Get node details
get_node_essentials({nodeType: "nodes-base.httpRequest", includeExamples: true})
```

### Find Templates

```typescript
// Search templates
search_templates({query: "whatsapp bot"})

// By node types used
list_node_templates({nodeTypes: ["n8n-nodes-base.webhook", "n8n-nodes-base.httpRequest"]})

// By task category
get_templates_for_task({task: "ai_automation"})

// Get full template
get_template({templateId: 123, mode: "full"})
```

## Workflow Repository Access

Access 4,343+ community workflows via MCP tools:

```typescript
// Search documentation
search_n8n_workflows_docs({query: "whatsapp integration"})

// Search code
search_n8n_workflows_code({query: "webhook evolution"})
```

## Best Practices

1. **One trigger per workflow** - Multiple triggers cause confusion
2. **Validate before activating** - Always run n8n_validate_workflow
3. **Use Set node for data shaping** - Cleaner than inline expressions
4. **Error handling** - Add error outputs on critical nodes
5. **Descriptive names** - "Process Order" not "Node 1"
6. **Consistent positioning** - Left-to-right flow, 200px spacing

## Expression Reference

```javascript
// Access current item
{{ $json.fieldName }}
{{ $json["field-with-dash"] }}

// Access previous node
{{ $('Node Name').item.json.field }}

// All items from node
{{ $('Node Name').all() }}

// First item
{{ $('Node Name').first().json.field }}

// Current execution
{{ $execution.id }}
{{ $workflow.name }}

// Date/time
{{ $now.toISO() }}
{{ DateTime.now().toFormat('yyyy-MM-dd') }}

// Conditional
{{ $json.status === 'active' ? 'Yes' : 'No' }}
```

## Advanced Topics

For detailed information:

- **AI Agent patterns**: See `references/ai-patterns.md`
- **WhatsApp/Evolution API**: See `references/whatsapp-patterns.md`
- **Error handling**: See `references/error-handling.md`
