# Error Handling Patterns

Robust error handling strategies for n8n workflows.

## Node-Level Error Handling

### Continue on Fail

```typescript
{
  name: "HTTP Request",
  type: "n8n-nodes-base.httpRequest",
  continueOnFail: true,  // Workflow continues even if this node fails
  parameters: {...}
}
```

### Retry on Fail

```typescript
{
  name: "API Call",
  type: "n8n-nodes-base.httpRequest",
  retryOnFail: true,
  maxTries: 3,
  waitBetweenTries: 1000,  // ms
  parameters: {...}
}
```

## Error Output Branch

Many nodes have a second output for errors:

```typescript
n8n_update_partial_workflow({
  id: "workflow_id",
  operations: [
    // Add error handling node
    {
      type: "addNode",
      node: {
        name: "Handle Error",
        type: "n8n-nodes-base.set",
        position: [500, 500],
        parameters: {
          mode: "manual",
          fields: {
            values: [
              { name: "error", stringValue: "={{$json.error}}" },
              { name: "timestamp", stringValue: "={{$now.toISO()}}" }
            ]
          }
        }
      }
    },
    // Connect error output (index 1)
    {
      type: "addConnection",
      source: "HTTP Request",
      target: "Handle Error",
      sourceOutput: "main",
      sourceIndex: 1  // Error output
    }
  ]
})
```

## Global Error Workflow

### Error Trigger Workflow

```typescript
{
  name: "Global Error Handler",
  nodes: [
    {
      name: "Error Trigger",
      type: "n8n-nodes-base.errorTrigger",
      typeVersion: 1,
      position: [100, 300],
      parameters: {}
    },
    {
      name: "Format Error",
      type: "n8n-nodes-base.set",
      typeVersion: 3.4,
      position: [300, 300],
      parameters: {
        mode: "manual",
        fields: {
          values: [
            { name: "workflow", stringValue: "={{$json.workflow.name}}" },
            { name: "node", stringValue: "={{$json.execution.lastNodeExecuted}}" },
            { name: "error", stringValue: "={{$json.execution.error.message}}" },
            { name: "executionId", stringValue: "={{$json.execution.id}}" },
            { name: "timestamp", stringValue: "={{$now.toISO()}}" }
          ]
        }
      }
    },
    {
      name: "Log to Database",
      type: "n8n-nodes-base.postgres",
      typeVersion: 2.5,
      position: [500, 200],
      parameters: {
        operation: "insert",
        table: "workflow_errors",
        columns: "workflow,node,error,execution_id,created_at"
      }
    },
    {
      name: "Send Alert",
      type: "n8n-nodes-base.slack",
      typeVersion: 2.2,
      position: [500, 400],
      parameters: {
        resource: "message",
        operation: "send",
        channel: "#alerts",
        text: "🚨 *Workflow Error*\n*Workflow:* {{$json.workflow}}\n*Node:* {{$json.node}}\n*Error:* {{$json.error}}"
      }
    }
  ]
}
```

### Configure Workflow to Use Error Handler

```typescript
{
  type: "updateSettings",
  settings: {
    errorWorkflow: "ERROR_WORKFLOW_ID"  // ID of your error handler workflow
  }
}
```

## Try-Catch Pattern with IF

```typescript
{
  nodes: [
    // Main operation with continueOnFail
    {
      name: "Risky Operation",
      type: "n8n-nodes-base.httpRequest",
      continueOnFail: true,
      parameters: {...}
    },
    // Check if error occurred
    {
      name: "Check Error",
      type: "n8n-nodes-base.if",
      typeVersion: 2.2,
      position: [400, 300],
      parameters: {
        conditions: {
          conditions: [{
            leftValue: "={{$json.error}}",
            rightValue: "",
            operator: { type: "string", operation: "notEmpty" }
          }]
        }
      }
    },
    // Error path (true)
    {
      name: "Handle Error",
      type: "n8n-nodes-base.set",
      position: [600, 200]
    },
    // Success path (false)
    {
      name: "Continue",
      type: "n8n-nodes-base.set",
      position: [600, 400]
    }
  ],
  connections: {
    "Risky Operation": {main: [[{node: "Check Error"}]]},
    "Check Error": {
      main: [
        [{node: "Handle Error"}],  // true = error exists
        [{node: "Continue"}]        // false = no error
      ]
    }
  }
}
```

## Graceful Degradation

```typescript
// Try primary, fallback to secondary
{
  nodes: [
    {
      name: "Primary API",
      type: "n8n-nodes-base.httpRequest",
      continueOnFail: true,
      parameters: { url: "https://primary-api.com" }
    },
    {
      name: "Check Primary",
      type: "n8n-nodes-base.if",
      parameters: {
        conditions: {
          conditions: [{
            leftValue: "={{$json.error}}",
            rightValue: "",
            operator: { type: "string", operation: "isEmpty" }
          }]
        }
      }
    },
    {
      name: "Fallback API",
      type: "n8n-nodes-base.httpRequest",
      parameters: { url: "https://fallback-api.com" }
    },
    {
      name: "Merge Results",
      type: "n8n-nodes-base.merge",
      parameters: { mode: "chooseBranch" }
    }
  ]
}
```

## Timeout Handling

```typescript
{
  name: "HTTP with Timeout",
  type: "n8n-nodes-base.httpRequest",
  typeVersion: 4.2,
  parameters: {
    url: "https://slow-api.com",
    timeout: 30000,  // 30 seconds
    options: {
      timeout: 30000
    }
  }
}
```

## Rate Limit Handling

### With Wait Node

```typescript
{
  nodes: [
    {
      name: "API Call",
      type: "n8n-nodes-base.httpRequest",
      continueOnFail: true
    },
    {
      name: "Check Rate Limit",
      type: "n8n-nodes-base.if",
      parameters: {
        conditions: {
          conditions: [{
            leftValue: "={{$json.statusCode}}",
            rightValue: "429",
            operator: { type: "number", operation: "equals" }
          }]
        }
      }
    },
    {
      name: "Wait",
      type: "n8n-nodes-base.wait",
      parameters: {
        amount: 60,
        unit: "seconds"
      }
    },
    {
      name: "Retry",
      type: "n8n-nodes-base.httpRequest",
      // Same config as original
    }
  ]
}
```

## Batch Processing with Error Collection

```typescript
{
  nodes: [
    // Split items
    {
      name: "Split",
      type: "n8n-nodes-base.splitInBatches",
      parameters: { batchSize: 1 }
    },
    // Process with error handling
    {
      name: "Process Item",
      type: "n8n-nodes-base.httpRequest",
      continueOnFail: true
    },
    // Tag success/failure
    {
      name: "Tag Result",
      type: "n8n-nodes-base.set",
      parameters: {
        mode: "manual",
        fields: {
          values: [
            { 
              name: "status", 
              stringValue: "={{$json.error ? 'failed' : 'success'}}" 
            },
            {
              name: "errorMessage",
              stringValue: "={{$json.error?.message || ''}}"
            }
          ]
        }
      }
    },
    // Aggregate all
    {
      name: "Aggregate",
      type: "n8n-nodes-base.aggregate",
      parameters: {
        aggregate: "aggregateAllItemData"
      }
    },
    // Summary
    {
      name: "Summary",
      type: "n8n-nodes-base.code",
      parameters: {
        jsCode: `
const items = $input.all();
const results = items[0].json.data;
const success = results.filter(r => r.status === 'success').length;
const failed = results.filter(r => r.status === 'failed').length;

return [{
  json: {
    total: results.length,
    success,
    failed,
    errors: results.filter(r => r.status === 'failed')
  }
}];
        `
      }
    }
  ]
}
```

## Workflow Settings for Error Handling

```typescript
{
  type: "updateSettings",
  settings: {
    errorWorkflow: "global-error-handler-id",
    saveDataErrorExecution: "all",      // Save failed execution data
    saveDataSuccessExecution: "none",   // Don't save successful
    saveExecutionProgress: true,        // Save progress for debugging
    executionTimeout: 3600              // 1 hour max
  }
}
```

## Best Practices

1. **Always use `continueOnFail`** on HTTP requests to external APIs
2. **Set reasonable timeouts** to prevent hanging executions
3. **Log errors to database** for analysis and debugging
4. **Alert on critical failures** via Slack/Email/WhatsApp
5. **Use retry with backoff** for transient failures
6. **Collect batch errors** instead of failing entire batch
7. **Test error paths** as thoroughly as success paths
