# WhatsApp & Evolution API Patterns

Patterns for building WhatsApp bots and integrations with Evolution API.

## Basic Webhook Receiver

```typescript
{
  name: "WhatsApp Webhook",
  nodes: [
    {
      name: "Evolution Webhook",
      type: "n8n-nodes-base.webhook",
      typeVersion: 2,
      position: [100, 300],
      parameters: {
        path: "evolution-webhook",
        httpMethod: "POST",
        responseMode: "responseNode"
      }
    },
    {
      name: "Parse Message",
      type: "n8n-nodes-base.set",
      typeVersion: 3.4,
      position: [300, 300],
      parameters: {
        mode: "manual",
        fields: {
          values: [
            { name: "phone", stringValue: "={{$json.data.key.remoteJid.replace('@s.whatsapp.net', '')}}" },
            { name: "message", stringValue: "={{$json.data.message.conversation || $json.data.message.extendedTextMessage?.text || ''}}" },
            { name: "messageType", stringValue: "={{Object.keys($json.data.message)[0]}}" },
            { name: "pushName", stringValue: "={{$json.data.pushName}}" },
            { name: "instanceId", stringValue: "={{$json.instance}}" }
          ]
        }
      }
    },
    {
      name: "Respond OK",
      type: "n8n-nodes-base.respondToWebhook",
      typeVersion: 1.1,
      position: [500, 300],
      parameters: {
        respondWith: "json",
        responseBody: '={"status": "received"}'
      }
    }
  ]
}
```

## Send Message via Evolution API

```typescript
{
  name: "Send WhatsApp",
  type: "n8n-nodes-base.httpRequest",
  typeVersion: 4.2,
  position: [700, 300],
  parameters: {
    method: "POST",
    url: "={{$env.EVOLUTION_API_URL}}/message/sendText/{{$json.instanceId}}",
    authentication: "genericCredentialType",
    genericAuthType: "httpHeaderAuth",
    sendHeaders: true,
    headerParameters: {
      parameters: [
        { name: "apikey", value: "={{$env.EVOLUTION_API_KEY}}" }
      ]
    },
    sendBody: true,
    specifyBody: "json",
    jsonBody: `{
  "number": "{{$json.phone}}@s.whatsapp.net",
  "text": "{{$json.responseText}}"
}`
  }
}
```

## Message Type Router

```typescript
{
  name: "Message Router",
  type: "n8n-nodes-base.switch",
  typeVersion: 3.2,
  position: [400, 300],
  parameters: {
    mode: "rules",
    rules: {
      rules: [
        {
          outputKey: "text",
          conditions: {
            conditions: [{
              leftValue: "={{$json.messageType}}",
              rightValue: "conversation",
              operator: { type: "string", operation: "equals" }
            }]
          }
        },
        {
          outputKey: "audio",
          conditions: {
            conditions: [{
              leftValue: "={{$json.messageType}}",
              rightValue: "audioMessage",
              operator: { type: "string", operation: "equals" }
            }]
          }
        },
        {
          outputKey: "image",
          conditions: {
            conditions: [{
              leftValue: "={{$json.messageType}}",
              rightValue: "imageMessage",
              operator: { type: "string", operation: "equals" }
            }]
          }
        },
        {
          outputKey: "document",
          conditions: {
            conditions: [{
              leftValue: "={{$json.messageType}}",
              rightValue: "documentMessage",
              operator: { type: "string", operation: "equals" }
            }]
          }
        }
      ]
    }
  }
}
```

## Audio Transcription Flow

```typescript
// 1. Download audio from Evolution
{
  name: "Get Audio",
  type: "n8n-nodes-base.httpRequest",
  parameters: {
    method: "POST",
    url: "={{$env.EVOLUTION_API_URL}}/chat/getBase64FromMediaMessage/{{$json.instanceId}}",
    sendBody: true,
    specifyBody: "json",
    jsonBody: `{
  "message": {
    "key": {
      "id": "{{$json.data.key.id}}"
    }
  }
}`
  }
}

// 2. Send to OpenAI Whisper
{
  name: "Transcribe",
  type: "n8n-nodes-base.httpRequest",
  parameters: {
    method: "POST",
    url: "https://api.openai.com/v1/audio/transcriptions",
    authentication: "genericCredentialType",
    genericAuthType: "httpHeaderAuth",
    sendBody: true,
    contentType: "multipart-form-data",
    bodyParameters: {
      parameters: [
        { name: "model", value: "whisper-1" },
        { name: "file", parameterType: "formBinaryData", inputDataFieldName: "data" }
      ]
    }
  }
}
```

## Image Processing Flow

```typescript
// 1. Download image
{
  name: "Get Image",
  type: "n8n-nodes-base.httpRequest",
  parameters: {
    method: "POST",
    url: "={{$env.EVOLUTION_API_URL}}/chat/getBase64FromMediaMessage/{{$json.instanceId}}",
    sendBody: true,
    specifyBody: "json",
    jsonBody: `{"message": {"key": {"id": "{{$json.data.key.id}}"}}}`
  }
}

// 2. Send to Vision API (OpenAI or Gemini)
{
  name: "Analyze Image",
  type: "n8n-nodes-base.httpRequest",
  parameters: {
    method: "POST",
    url: "https://api.openai.com/v1/chat/completions",
    sendBody: true,
    specifyBody: "json",
    jsonBody: `{
  "model": "gpt-4o",
  "messages": [
    {
      "role": "user",
      "content": [
        {"type": "text", "text": "Describe this image"},
        {"type": "image_url", "image_url": {"url": "data:image/jpeg;base64,{{$json.base64}}"}}
      ]
    }
  ]
}`
  }
}
```

## Session Management with Postgres

```typescript
// Save/update session
{
  name: "Upsert Session",
  type: "n8n-nodes-base.postgres",
  typeVersion: 2.5,
  parameters: {
    operation: "upsert",
    table: "whatsapp_sessions",
    columns: "phone,name,last_message,context,updated_at",
    conflictColumns: "phone",
    updateColumns: "last_message,context,updated_at"
  }
}

// Get session context
{
  name: "Get Session",
  type: "n8n-nodes-base.postgres",
  typeVersion: 2.5,
  parameters: {
    operation: "select",
    table: "whatsapp_sessions",
    where: {
      values: [
        { column: "phone", value: "={{$json.phone}}" }
      ]
    }
  }
}
```

## AI Chat Bot Pattern

Complete bot with AI, memory, and multi-media:

```typescript
{
  nodes: [
    // Webhook
    {name: "Webhook", type: "n8n-nodes-base.webhook", ...},
    
    // Parse message
    {name: "Parse", type: "n8n-nodes-base.set", ...},
    
    // Get/create session
    {name: "Get Session", type: "n8n-nodes-base.postgres", ...},
    
    // Route by type
    {name: "Router", type: "n8n-nodes-base.switch", ...},
    
    // Text path → AI Agent
    {
      name: "AI Agent",
      type: "@n8n/n8n-nodes-langchain.agent",
      parameters: {
        systemMessage: `Você é um assistente financeiro via WhatsApp.
- Seja conciso (mensagens curtas)
- Use emojis moderadamente
- Responda em português
- Para valores, use formato brasileiro (R$ 1.234,56)`,
        text: "={{$json.message}}"
      }
    },
    
    // Audio path → Transcribe → AI
    {name: "Get Audio", ...},
    {name: "Transcribe", ...},
    
    // Image path → Analyze → AI
    {name: "Get Image", ...},
    {name: "Analyze Image", ...},
    
    // Merge responses
    {name: "Merge", type: "n8n-nodes-base.merge", ...},
    
    // Save session
    {name: "Save Session", type: "n8n-nodes-base.postgres", ...},
    
    // Send response
    {name: "Send WhatsApp", type: "n8n-nodes-base.httpRequest", ...},
    
    // Respond to webhook
    {name: "Respond", type: "n8n-nodes-base.respondToWebhook", ...}
  ]
}
```

## Send Media Messages

### Send Image

```typescript
{
  name: "Send Image",
  type: "n8n-nodes-base.httpRequest",
  parameters: {
    method: "POST",
    url: "={{$env.EVOLUTION_API_URL}}/message/sendMedia/{{$json.instanceId}}",
    sendBody: true,
    specifyBody: "json",
    jsonBody: `{
  "number": "{{$json.phone}}@s.whatsapp.net",
  "mediatype": "image",
  "media": "{{$json.imageUrl}}",
  "caption": "{{$json.caption}}"
}`
  }
}
```

### Send Document

```typescript
{
  name: "Send Document",
  type: "n8n-nodes-base.httpRequest",
  parameters: {
    method: "POST",
    url: "={{$env.EVOLUTION_API_URL}}/message/sendMedia/{{$json.instanceId}}",
    sendBody: true,
    specifyBody: "json",
    jsonBody: `{
  "number": "{{$json.phone}}@s.whatsapp.net",
  "mediatype": "document",
  "media": "{{$json.documentUrl}}",
  "fileName": "{{$json.fileName}}"
}`
  }
}
```

### Send Audio (Voice Message)

```typescript
{
  name: "Send Audio",
  type: "n8n-nodes-base.httpRequest",
  parameters: {
    method: "POST",
    url: "={{$env.EVOLUTION_API_URL}}/message/sendWhatsAppAudio/{{$json.instanceId}}",
    sendBody: true,
    specifyBody: "json",
    jsonBody: `{
  "number": "{{$json.phone}}@s.whatsapp.net",
  "audio": "{{$json.audioUrl}}"
}`
  }
}
```

## Typing Indicator

Show "typing..." while processing:

```typescript
{
  name: "Show Typing",
  type: "n8n-nodes-base.httpRequest",
  parameters: {
    method: "POST",
    url: "={{$env.EVOLUTION_API_URL}}/chat/sendPresence/{{$json.instanceId}}",
    sendBody: true,
    specifyBody: "json",
    jsonBody: `{
  "number": "{{$json.phone}}@s.whatsapp.net",
  "presence": "composing"
}`
  }
}
```

## Error Handling

```typescript
// Wrap main flow with error handler
{
  name: "Error Handler",
  type: "n8n-nodes-base.errorTrigger",
  position: [100, 500]
}

// Send error notification
{
  name: "Notify Error",
  type: "n8n-nodes-base.httpRequest",
  parameters: {
    method: "POST",
    url: "={{$env.EVOLUTION_API_URL}}/message/sendText/{{$env.ADMIN_INSTANCE}}",
    sendBody: true,
    specifyBody: "json",
    jsonBody: `{
  "number": "{{$env.ADMIN_PHONE}}@s.whatsapp.net",
  "text": "❌ Erro no bot:\\n{{$json.error.message}}"
}`
  }
}
```

## Environment Variables

Required for Evolution API integration:

```
EVOLUTION_API_URL=https://your-evolution-instance.com
EVOLUTION_API_KEY=your-api-key
OPENAI_API_KEY=your-openai-key
ADMIN_PHONE=5511999999999
ADMIN_INSTANCE=main
```
