# AI Agent Patterns

Complete patterns for building AI Agents in n8n.

## Basic AI Agent Structure

```typescript
// Minimal AI Agent workflow
{
  nodes: [
    // 1. Trigger
    {
      name: "Chat Trigger",
      type: "@n8n/n8n-nodes-langchain.chatTrigger",
      typeVersion: 1.1,
      position: [100, 300],
      parameters: {
        options: { responseMode: "lastNode" }
      }
    },
    // 2. Language Model (REQUIRED)
    {
      name: "OpenAI",
      type: "@n8n/n8n-nodes-langchain.lmChatOpenAi",
      typeVersion: 1.2,
      position: [300, 200],
      parameters: {
        model: "gpt-4o-mini",
        temperature: 0.7,
        maxTokens: 2048
      }
    },
    // 3. Agent
    {
      name: "AI Agent",
      type: "@n8n/n8n-nodes-langchain.agent",
      typeVersion: 1.7,
      position: [300, 300],
      parameters: {
        promptType: "define",
        text: "={{$json.chatInput}}",
        systemMessage: "You are a helpful assistant. Be concise and accurate.",
        maxIterations: 10
      }
    }
  ],
  connections: {
    "Chat Trigger": {
      main: [[{node: "AI Agent", type: "main", index: 0}]]
    },
    "OpenAI": {
      ai_languageModel: [[{node: "AI Agent", type: "ai_languageModel", index: 0}]]
    }
  }
}
```

## Adding Tools to Agent

### HTTP Request Tool (API Calls)

```typescript
{
  name: "Weather API",
  type: "@n8n/n8n-nodes-langchain.toolHttpRequest",
  typeVersion: 1.1,
  position: [500, 200],
  parameters: {
    method: "GET",
    url: "https://api.weather.com/v1/current?city={city}",
    toolDescription: "Get current weather for a city. Returns temperature, conditions, humidity.",
    placeholderDefinitions: {
      values: [
        { name: "city", description: "City name (e.g., São Paulo, New York)" }
      ]
    }
  }
}
// Connect: {source: "Weather API", target: "AI Agent", sourceOutput: "ai_tool"}
```

### Code Tool (Custom Logic)

```typescript
{
  name: "Calculator",
  type: "@n8n/n8n-nodes-langchain.toolCode",
  typeVersion: 1.1,
  position: [500, 300],
  parameters: {
    name: "calculate",
    description: "Perform mathematical calculations. Supports +, -, *, /, sqrt, pow.",
    language: "javaScript",
    code: `
const { expression } = $input;
try {
  // Safe eval for math
  const result = Function('"use strict"; return (' + expression + ')')();
  return { result, expression };
} catch (e) {
  return { error: e.message };
}
    `,
    specifyInputSchema: true,
    inputSchema: JSON.stringify({
      type: "object",
      properties: {
        expression: { type: "string", description: "Math expression to evaluate" }
      },
      required: ["expression"]
    })
  }
}
```

### Database Tool

```typescript
{
  name: "Query Database",
  type: "@n8n/n8n-nodes-langchain.toolCode",
  typeVersion: 1.1,
  position: [500, 400],
  parameters: {
    name: "query_customers",
    description: "Search customer database by name, email, or ID. Returns customer details.",
    language: "javaScript",
    code: `
// This would connect to your database
const { searchTerm, searchType } = $input;
// Simulated response
return {
  found: true,
  customer: {
    id: "12345",
    name: searchTerm,
    email: "customer@example.com"
  }
};
    `,
    specifyInputSchema: true,
    inputSchema: JSON.stringify({
      type: "object",
      properties: {
        searchTerm: { type: "string" },
        searchType: { type: "string", enum: ["name", "email", "id"] }
      }
    })
  }
}
```

## Memory Patterns

### Window Buffer Memory (Last N messages)

```typescript
{
  name: "Memory",
  type: "@n8n/n8n-nodes-langchain.memoryBufferWindow",
  typeVersion: 1.3,
  position: [300, 400],
  parameters: {
    sessionIdType: "fromInput",
    sessionKey: "={{$json.sessionId}}",
    contextWindowLength: 10  // Remember last 10 exchanges
  }
}
// Connect: {source: "Memory", target: "AI Agent", sourceOutput: "ai_memory"}
```

### PostgreSQL Chat Memory (Persistent)

```typescript
{
  name: "Postgres Memory",
  type: "@n8n/n8n-nodes-langchain.memoryPostgresChat",
  typeVersion: 1.1,
  position: [300, 400],
  parameters: {
    sessionIdType: "fromInput",
    sessionKey: "={{$json.sessionId}}",
    tableName: "chat_history"
  }
}
```

## RAG (Retrieval-Augmented Generation)

```typescript
// Complete RAG setup
{
  nodes: [
    // Embeddings
    {
      name: "Embeddings",
      type: "@n8n/n8n-nodes-langchain.embeddingsOpenAi",
      typeVersion: 1.1,
      position: [400, 100],
      parameters: { model: "text-embedding-3-small" }
    },
    // Vector Store
    {
      name: "Vector Store",
      type: "@n8n/n8n-nodes-langchain.vectorStoreInMemory",
      typeVersion: 1.1,
      position: [600, 200],
      parameters: {}
    },
    // Retriever Tool
    {
      name: "Knowledge Base",
      type: "@n8n/n8n-nodes-langchain.toolVectorStore",
      typeVersion: 1.1,
      position: [600, 300],
      parameters: {
        name: "search_knowledge",
        description: "Search company knowledge base for policies, procedures, FAQs.",
        topK: 5
      }
    }
  ],
  connections: {
    "Embeddings": {
      ai_embedding: [[{node: "Vector Store", type: "ai_embedding", index: 0}]]
    },
    "Vector Store": {
      ai_vectorStore: [[{node: "Knowledge Base", type: "ai_vectorStore", index: 0}]]
    },
    "Knowledge Base": {
      ai_tool: [[{node: "AI Agent", type: "ai_tool", index: 0}]]
    }
  }
}
```

## Multi-Agent Pattern

### Supervisor Agent with Specialists

```typescript
// Main coordinator
{
  name: "Supervisor",
  type: "@n8n/n8n-nodes-langchain.agent",
  parameters: {
    systemMessage: `You are a supervisor coordinating specialists:
- research_agent: For searching and gathering information
- writer_agent: For creating content
- analyst_agent: For data analysis

Delegate tasks to appropriate specialists.`
  }
}

// Specialist sub-agents as tools
{
  name: "Research Agent",
  type: "@n8n/n8n-nodes-langchain.toolAgent",
  parameters: {
    name: "research_agent",
    description: "Expert researcher. Use for gathering information from multiple sources.",
    systemMessage: "You are a research specialist. Search thoroughly and cite sources."
  }
}
```

## Streaming Responses

For real-time output:

```typescript
// Chat Trigger with streaming
{
  name: "Chat Trigger",
  parameters: {
    options: {
      responseMode: "streaming"  // Enable streaming
    }
  }
}

// IMPORTANT: In streaming mode, AI Agent must NOT have main output connections
// Response streams back through Chat Trigger automatically
```

## Fallback Models

For production reliability:

```typescript
// Enable fallback on AI Agent
{
  name: "AI Agent",
  parameters: {
    options: {
      needsFallback: true  // Enable fallback
    }
  }
}

// Connect primary model (index 0)
{type: "addConnection", source: "GPT-4", target: "AI Agent", 
 sourceOutput: "ai_languageModel", targetIndex: 0}

// Connect fallback model (index 1)
{type: "addConnection", source: "Claude", target: "AI Agent", 
 sourceOutput: "ai_languageModel", targetIndex: 1}
```

## LLM Options Reference

### OpenAI

```typescript
{
  type: "@n8n/n8n-nodes-langchain.lmChatOpenAi",
  parameters: {
    model: "gpt-4o-mini",  // or gpt-4o, gpt-4-turbo
    temperature: 0.7,      // 0-2, higher = more creative
    maxTokens: 2048,
    topP: 1,
    frequencyPenalty: 0,
    presencePenalty: 0
  }
}
```

### Anthropic Claude

```typescript
{
  type: "@n8n/n8n-nodes-langchain.lmChatAnthropic",
  parameters: {
    model: "claude-3-5-sonnet-20241022",
    temperature: 0.7,
    maxTokensToSample: 4096
  }
}
```

### Google Gemini

```typescript
{
  type: "@n8n/n8n-nodes-langchain.lmChatGoogleGemini",
  parameters: {
    model: "gemini-1.5-pro",
    temperature: 0.7,
    maxOutputTokens: 2048
  }
}
```

## Common Validation Errors

| Error | Solution |
|-------|----------|
| AI Agent has no language model | Add ai_languageModel connection |
| Tool missing description | Add toolDescription (min 15 chars) |
| Streaming with output | Remove main connections from Agent |
| Fallback without 2nd model | Add second model or disable fallback |
