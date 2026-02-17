# Client Integration Guide

Complete guide for integrating AI clients with Prismatic MCP Cluster across different languages and frameworks.

## Overview

Prismatic MCP Cluster implements the Model Context Protocol (MCP) 2024-11-05 specification, providing standardized communication between AI clients and distributed tools/resources.

**Supported Transports**:
- HTTP/REST - Request/response for single operations
- WebSocket - Persistent bidirectional communication
- Server-Sent Events (SSE) - Server-to-client notifications

## Quick Start

### Claude Code Integration

```typescript
// .claude/mcp-servers.json
{
  "servers": {
    "prismatic-cluster": {
      "command": "node",
      "args": ["prismatic-mcp-client.js"],
      "env": {
        "PRISMATIC_MCP_ENDPOINT": "http://localhost:3000",
        "PRISMATIC_MCP_API_TOKEN": "***REMOVED***"
      }
    }
  }
}
```

```javascript
// prismatic-mcp-client.js
import { MCPClient } from '@prismatic/mcp-client';

const client = new MCPClient({
  endpoint: process.env.PRISMATIC_MCP_ENDPOINT,
  apiToken: process.env.PRISMATIC_MCP_API_TOKEN,
  transport: 'websocket'
});

await client.connect();
await client.initialize({
  protocolVersion: "2024-11-05",
  capabilities: {
    tools: {},
    resources: { subscribe: true }
  },
  clientInfo: {
    name: "Claude Code",
    version: "1.0.0"
  }
});
```

### Python Integration

```python
# install: pip install prismatic-mcp-client
from prismatic_mcp import MCPClient
import asyncio

async def main():
    client = MCPClient(
        endpoint="http://localhost:3000",
        api_token="***REMOVED***",
        transport="websocket"
    )

    await client.connect()

    # Initialize session
    await client.initialize({
        "protocolVersion": "2024-11-05",
        "capabilities": {
            "tools": {},
            "resources": {"subscribe": True}
        },
        "clientInfo": {
            "name": "Python Client",
            "version": "1.0.0"
        }
    })

    # List available tools
    tools = await client.list_tools()
    print(f"Available tools: {[tool['name'] for tool in tools]}")

    # Execute tool
    result = await client.call_tool("cluster_status", {"detailed": True})
    print(f"Cluster status: {result}")

if __name__ == "__main__":
    asyncio.run(main())
```

### Node.js Integration

```javascript
// npm install @prismatic/mcp-client
const { MCPClient } = require('@prismatic/mcp-client');

async function main() {
  const client = new MCPClient({
    endpoint: 'http://localhost:3000',
    apiToken: process.env.PRISMATIC_MCP_API_TOKEN,
    transport: 'websocket'
  });

  await client.connect();

  // Tool execution
  const tools = await client.listTools();
  console.log('Available tools:', tools.map(t => t.name));

  const result = await client.callTool('list_nodes', {
    filter: 'healthy'
  });
  console.log('Healthy nodes:', result);

  // Resource subscription
  await client.subscribeResource('/cluster/health');
  client.on('resourceUpdated', (resource) => {
    console.log('Health update:', resource);
  });

  await client.disconnect();
}

main().catch(console.error);
```

## Transport Options

### 1. HTTP/REST Transport

**Use Case**: Simple request/response operations, stateless clients

```bash
# List tools
curl http://localhost:3000/api/v1/mcp/tools

# Call tool
curl -X POST http://localhost:3000/api/v1/mcp/tools/cluster_status \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ***REMOVED***" \
  -d '{"detailed": true}'

# Read resource
curl http://localhost:3000/api/v1/mcp/resources/cluster/topology \
  -H "Authorization: Bearer ***REMOVED***"
```

**Python HTTP Example**:
```python
import requests

class MCPHTTPClient:
    def __init__(self, endpoint, api_token=None):
        self.endpoint = endpoint.rstrip('/')
        self.session = requests.Session()
        if api_token:
            self.session.headers['Authorization'] = f'Bearer {api_token}'

    def list_tools(self):
        response = self.session.get(f"{self.endpoint}/api/v1/mcp/tools")
        return response.json()['tools']

    def call_tool(self, name, arguments=None):
        url = f"{self.endpoint}/api/v1/mcp/tools/{name}"
        response = self.session.post(url, json=arguments or {})
        return response.json()['result']

    def read_resource(self, uri):
        # URI: /cluster/health -> api/v1/mcp/resources/cluster/health
        path = uri.lstrip('/')
        url = f"{self.endpoint}/api/v1/mcp/resources/{path}"
        response = self.session.get(url)
        return response.json()['content']

# Usage
client = MCPHTTPClient("http://localhost:3000", "***REMOVED***")
tools = client.list_tools()
status = client.call_tool("cluster_status", {"detailed": True})
```

### 2. WebSocket Transport

**Use Case**: Real-time bidirectional communication, persistent sessions

```javascript
class MCPWebSocketClient {
  constructor(endpoint, apiToken) {
    this.endpoint = endpoint.replace('http', 'ws') + '/mcp';
    this.apiToken = apiToken;
    this.requestId = 0;
    this.pendingRequests = new Map();
  }

  async connect() {
    this.ws = new WebSocket(this.endpoint, {
      headers: this.apiToken ? {
        'Authorization': `Bearer ${this.apiToken}`
      } : {}
    });

    return new Promise((resolve, reject) => {
      this.ws.onopen = () => resolve();
      this.ws.onerror = reject;
      this.ws.onmessage = (event) => this.handleMessage(event);
    });
  }

  async sendRequest(method, params = null) {
    const id = ++this.requestId;
    const request = {
      jsonrpc: "2.0",
      method,
      params,
      id
    };

    return new Promise((resolve, reject) => {
      this.pendingRequests.set(id, { resolve, reject });
      this.ws.send(JSON.stringify({ type: 'mcp_request', data: request }));
    });
  }

  handleMessage(event) {
    const message = JSON.parse(event.data);

    if (message.type === 'mcp_response') {
      const { id, result, error } = message.data;
      const pending = this.pendingRequests.get(id);

      if (pending) {
        this.pendingRequests.delete(id);
        if (error) {
          pending.reject(new Error(error.message));
        } else {
          pending.resolve(result);
        }
      }
    }
  }

  async initialize(params) {
    return this.sendRequest('initialize', params);
  }

  async listTools() {
    const result = await this.sendRequest('tools/list');
    return result.tools;
  }

  async callTool(name, arguments) {
    return this.sendRequest('tools/call', { name, arguments });
  }
}
```

### 3. Server-Sent Events (SSE)

**Use Case**: Server-to-client notifications, monitoring dashboards

```javascript
class MCPSSEClient {
  constructor(endpoint, apiToken) {
    this.endpoint = endpoint;
    this.apiToken = apiToken;
  }

  subscribe(topics = ['cluster_health', 'tool_execution', 'resource_updates']) {
    const url = new URL('/api/v1/events', this.endpoint);
    url.searchParams.set('topics', topics.join(','));

    this.eventSource = new EventSource(url.toString(), {
      headers: this.apiToken ? {
        'Authorization': `Bearer ${this.apiToken}`
      } : {}
    });

    this.eventSource.addEventListener('cluster_health', (event) => {
      const data = JSON.parse(event.data);
      this.onClusterHealthUpdate?.(data);
    });

    this.eventSource.addEventListener('tool_execution', (event) => {
      const data = JSON.parse(event.data);
      this.onToolExecution?.(data);
    });

    return this.eventSource;
  }

  close() {
    this.eventSource?.close();
  }
}

// Usage
const sseClient = new MCPSSEClient('http://localhost:3000', '***REMOVED***');
sseClient.onClusterHealthUpdate = (health) => {
  console.log('Cluster health:', health.status);
};
sseClient.subscribe(['cluster_health']);
```

## Language-Specific Clients

### TypeScript/JavaScript Client

**Installation**:
```bash
npm install @prismatic/mcp-client
# or
yarn add @prismatic/mcp-client
```

**Full Featured Client**:
```typescript
import { MCPClient, MCPTransport } from '@prismatic/mcp-client';

interface MCPClientOptions {
  endpoint: string;
  apiToken?: string;
  transport: MCPTransport;
  reconnect?: boolean;
  timeout?: number;
}

class PrismaticMCPClient extends MCPClient {
  private sessionId?: string;

  constructor(options: MCPClientOptions) {
    super(options);
  }

  async connect(): Promise<void> {
    await super.connect();

    // Initialize MCP session
    const initResult = await this.initialize({
      protocolVersion: "2024-11-05",
      capabilities: {
        tools: {},
        resources: { subscribe: true },
        prompts: {}
      },
      clientInfo: {
        name: "Prismatic TypeScript Client",
        version: "1.0.0"
      }
    });

    this.sessionId = initResult.sessionId;
  }

  async executeDistributedTool(
    toolName: string,
    args: Record<string, any>,
    nodePreference?: string
  ): Promise<any> {
    const params = {
      name: toolName,
      arguments: args,
      ...(nodePreference && { node: nodePreference })
    };

    return this.sendRequest('tools/call', params);
  }

  async subscribeToClusterEvents(): Promise<void> {
    await this.subscribeResource('/cluster/events');

    this.on('resourceUpdated', (notification) => {
      if (notification.uri === '/cluster/events') {
        this.handleClusterEvent(notification.content);
      }
    });
  }

  private handleClusterEvent(event: any): void {
    switch (event.type) {
      case 'node_joined':
        console.log(`Node ${event.node} joined cluster`);
        break;
      case 'node_left':
        console.log(`Node ${event.node} left cluster`);
        break;
      case 'tool_registered':
        console.log(`Tool ${event.tool} registered on ${event.node}`);
        break;
    }
  }
}

// Usage
const client = new PrismaticMCPClient({
  endpoint: 'ws://localhost:3000',
  apiToken: process.env.MCP_TOKEN,
  transport: 'websocket',
  reconnect: true
});

await client.connect();
await client.subscribeToClusterEvents();

const result = await client.executeDistributedTool('analyze_data', {
  dataset: 'users.csv',
  algorithm: 'clustering'
});
```

### Python Client

**Installation**:
```bash
pip install prismatic-mcp-client
```

**Advanced Python Client**:
```python
import asyncio
import json
import logging
from typing import Dict, Any, Optional, Callable
from prismatic_mcp import MCPClient, MCPError

class PrismaticMCPClient:
    def __init__(
        self,
        endpoint: str,
        api_token: Optional[str] = None,
        transport: str = "websocket",
        auto_reconnect: bool = True
    ):
        self.client = MCPClient(
            endpoint=endpoint,
            api_token=api_token,
            transport=transport
        )
        self.auto_reconnect = auto_reconnect
        self.session_id = None
        self.event_handlers: Dict[str, Callable] = {}

    async def connect(self) -> None:
        """Connect and initialize MCP session."""
        await self.client.connect()

        init_result = await self.client.initialize({
            "protocolVersion": "2024-11-05",
            "capabilities": {
                "tools": {},
                "resources": {"subscribe": True},
                "prompts": {}
            },
            "clientInfo": {
                "name": "Prismatic Python Client",
                "version": "1.0.0"
            }
        })

        self.session_id = init_result.get("sessionId")
        logging.info(f"MCP session initialized: {self.session_id}")

    async def execute_cluster_tool(
        self,
        tool_name: str,
        arguments: Dict[str, Any],
        node_preference: Optional[str] = None,
        timeout: int = 30
    ) -> Dict[str, Any]:
        """Execute tool with cluster-wide distribution."""
        params = {
            "name": tool_name,
            "arguments": arguments
        }

        if node_preference:
            params["nodePreference"] = node_preference

        try:
            result = await asyncio.wait_for(
                self.client.call_tool(**params),
                timeout=timeout
            )
            return result
        except asyncio.TimeoutError:
            raise MCPError(f"Tool execution timeout after {timeout}s")

    async def subscribe_cluster_events(self) -> None:
        """Subscribe to cluster-wide events."""
        await self.client.subscribe_resource("/cluster/events")

        # Set up event handler
        self.client.on_resource_updated(self._handle_cluster_event)

    def _handle_cluster_event(self, notification: Dict[str, Any]) -> None:
        """Handle cluster events and dispatch to registered handlers."""
        if notification["uri"] != "/cluster/events":
            return

        event = notification["content"]
        event_type = event.get("type")

        handler = self.event_handlers.get(event_type)
        if handler:
            try:
                handler(event)
            except Exception as e:
                logging.error(f"Error in event handler for {event_type}: {e}")

        # Log all events
        logging.info(f"Cluster event: {event}")

    def on_node_joined(self, handler: Callable[[Dict], None]) -> None:
        """Register handler for node join events."""
        self.event_handlers["node_joined"] = handler

    def on_node_left(self, handler: Callable[[Dict], None]) -> None:
        """Register handler for node leave events."""
        self.event_handlers["node_left"] = handler

    def on_tool_registered(self, handler: Callable[[Dict], None]) -> None:
        """Register handler for tool registration events."""
        self.event_handlers["tool_registered"] = handler

    async def get_cluster_health(self, detailed: bool = False) -> Dict[str, Any]:
        """Get cluster health status."""
        return await self.execute_cluster_tool(
            "cluster_status",
            {"detailed": detailed}
        )

    async def list_cluster_nodes(self, filter_type: str = "all") -> list:
        """List cluster nodes with optional filtering."""
        result = await self.execute_cluster_tool(
            "list_nodes",
            {"filter": filter_type}
        )
        return result

    async def disconnect(self) -> None:
        """Clean disconnect from cluster."""
        if self.client:
            await self.client.disconnect()

# Usage example
async def main():
    client = PrismaticMCPClient(
        endpoint="ws://localhost:3000",
        api_token="***REMOVED***"
    )

    # Event handlers
    client.on_node_joined(lambda event: print(f"Node joined: {event['node']}"))
    client.on_tool_registered(lambda event: print(f"Tool registered: {event['tool']}"))

    await client.connect()
    await client.subscribe_cluster_events()

    # Get cluster status
    health = await client.get_cluster_health(detailed=True)
    print(f"Cluster health: {health['status']}")

    # List healthy nodes
    nodes = await client.list_cluster_nodes(filter_type="healthy")
    print(f"Healthy nodes: {[node['node'] for node in nodes]}")

    # Keep connection alive for events
    try:
        await asyncio.sleep(60)  # Listen for events for 1 minute
    finally:
        await client.disconnect()

if __name__ == "__main__":
    asyncio.run(main())
```

### Rust Client

**Cargo.toml**:
```toml
[dependencies]
prismatic-mcp-client = "1.0.0"
tokio = { version = "1.0", features = ["full"] }
serde_json = "1.0"
```

**Rust Implementation**:
```rust
use prismatic_mcp_client::{MCPClient, MCPTransport, MCPError};
use serde_json::{json, Value};
use std::collections::HashMap;
use tokio::time::{timeout, Duration};

#[derive(Debug)]
pub struct PrismaticMCPClient {
    client: MCPClient,
    session_id: Option<String>,
}

impl PrismaticMCPClient {
    pub fn new(endpoint: &str, api_token: Option<&str>) -> Self {
        let client = MCPClient::new(endpoint, api_token, MCPTransport::WebSocket)
            .expect("Failed to create MCP client");

        Self {
            client,
            session_id: None,
        }
    }

    pub async fn connect(&mut self) -> Result<(), MCPError> {
        self.client.connect().await?;

        let init_params = json!({
            "protocolVersion": "2024-11-05",
            "capabilities": {
                "tools": {},
                "resources": {"subscribe": true}
            },
            "clientInfo": {
                "name": "Prismatic Rust Client",
                "version": "1.0.0"
            }
        });

        let result = self.client.initialize(init_params).await?;
        self.session_id = result.get("sessionId")
            .and_then(|v| v.as_str())
            .map(|s| s.to_string());

        println!("Connected with session ID: {:?}", self.session_id);
        Ok(())
    }

    pub async fn execute_tool(
        &self,
        tool_name: &str,
        arguments: HashMap<String, Value>,
        timeout_secs: u64,
    ) -> Result<Value, MCPError> {
        let params = json!({
            "name": tool_name,
            "arguments": arguments
        });

        let result = timeout(
            Duration::from_secs(timeout_secs),
            self.client.call_tool(params)
        ).await;

        match result {
            Ok(Ok(value)) => Ok(value),
            Ok(Err(e)) => Err(e),
            Err(_) => Err(MCPError::Timeout(format!(
                "Tool execution timeout after {}s",
                timeout_secs
            ))),
        }
    }

    pub async fn get_cluster_topology(&self) -> Result<Value, MCPError> {
        let mut args = HashMap::new();
        args.insert("detailed".to_string(), json!(true));

        self.execute_tool("cluster_status", args, 10).await
    }

    pub async fn subscribe_to_events(&mut self) -> Result<(), MCPError> {
        self.client.subscribe_resource("/cluster/events").await?;

        // Set up event listener
        let mut event_stream = self.client.event_stream().await?;

        tokio::spawn(async move {
            while let Some(event) = event_stream.next().await {
                match event {
                    Ok(notification) => {
                        if let Some(content) = notification.get("content") {
                            println!("Cluster event: {}", content);
                        }
                    }
                    Err(e) => {
                        eprintln!("Event stream error: {}", e);
                    }
                }
            }
        });

        Ok(())
    }
}

// Usage
#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    let mut client = PrismaticMCPClient::new(
        "ws://localhost:3000",
        Some("***REMOVED***")
    );

    client.connect().await?;
    client.subscribe_to_events().await?;

    // Get cluster status
    let topology = client.get_cluster_topology().await?;
    println!("Cluster topology: {}", serde_json::to_string_pretty(&topology)?);

    // Execute custom tool
    let mut args = HashMap::new();
    args.insert("filter".to_string(), json!("healthy"));

    let nodes = client.execute_tool("list_nodes", args, 5).await?;
    println!("Healthy nodes: {}", nodes);

    // Keep alive for events
    tokio::time::sleep(Duration::from_secs(60)).await;

    Ok(())
}
```

## Integration Patterns

### Load Balancing Clients

```javascript
// Round-robin across multiple cluster endpoints
class LoadBalancedMCPClient {
  constructor(endpoints, apiToken) {
    this.endpoints = endpoints;
    this.apiToken = apiToken;
    this.clients = [];
    this.currentIndex = 0;
  }

  async connect() {
    for (const endpoint of this.endpoints) {
      const client = new MCPClient({
        endpoint,
        apiToken: this.apiToken,
        transport: 'websocket'
      });

      try {
        await client.connect();
        this.clients.push(client);
      } catch (error) {
        console.warn(`Failed to connect to ${endpoint}:`, error);
      }
    }

    if (this.clients.length === 0) {
      throw new Error('No cluster endpoints available');
    }
  }

  getNextClient() {
    const client = this.clients[this.currentIndex];
    this.currentIndex = (this.currentIndex + 1) % this.clients.length;
    return client;
  }

  async callTool(name, arguments) {
    const maxRetries = this.clients.length;
    let lastError;

    for (let i = 0; i < maxRetries; i++) {
      const client = this.getNextClient();
      try {
        return await client.callTool(name, arguments);
      } catch (error) {
        lastError = error;
        console.warn(`Tool call failed on client ${i}:`, error);
      }
    }

    throw new Error(`All clients failed. Last error: ${lastError}`);
  }
}

// Usage
const client = new LoadBalancedMCPClient([
  'ws://mcp1.example.com:3000',
  'ws://mcp2.example.com:3000',
  'ws://mcp3.example.com:3000'
], '***REMOVED***');

await client.connect();
const result = await client.callTool('cluster_status', {});
```

### Monitoring Integration

```python
# Real-time cluster monitoring with metrics collection
import asyncio
import time
from dataclasses import dataclass
from typing import Dict, List
import logging

@dataclass
class ClusterMetrics:
    timestamp: float
    total_nodes: int
    healthy_nodes: int
    total_sessions: int
    tools_executed: int
    avg_response_time: float

class ClusterMonitor:
    def __init__(self, mcp_client: PrismaticMCPClient):
        self.client = mcp_client
        self.metrics_history: List[ClusterMetrics] = []
        self.running = False

    async def start_monitoring(self, interval: int = 30):
        """Start continuous cluster monitoring."""
        self.running = True

        while self.running:
            try:
                metrics = await self._collect_metrics()
                self.metrics_history.append(metrics)

                # Keep only last 100 measurements
                if len(self.metrics_history) > 100:
                    self.metrics_history = self.metrics_history[-100:]

                # Log metrics
                logging.info(f"Cluster metrics: {metrics.healthy_nodes}/{metrics.total_nodes} nodes healthy, "
                           f"{metrics.total_sessions} sessions, {metrics.avg_response_time:.2f}ms avg response")

                # Alert on issues
                if metrics.healthy_nodes < metrics.total_nodes * 0.5:
                    logging.warning(f"Cluster degraded: Only {metrics.healthy_nodes}/{metrics.total_nodes} nodes healthy")

                await asyncio.sleep(interval)

            except Exception as e:
                logging.error(f"Error collecting metrics: {e}")
                await asyncio.sleep(5)

    async def _collect_metrics(self) -> ClusterMetrics:
        """Collect current cluster metrics."""
        start_time = time.time()

        # Get cluster status
        status = await self.client.get_cluster_health(detailed=True)

        # Get session count
        sessions = await self.client.execute_cluster_tool("session_count", {})

        response_time = (time.time() - start_time) * 1000  # Convert to ms

        return ClusterMetrics(
            timestamp=time.time(),
            total_nodes=status.get("cluster", {}).get("total_nodes", 0),
            healthy_nodes=status.get("cluster", {}).get("healthy_nodes", 0),
            total_sessions=sessions.get("total", 0),
            tools_executed=status.get("stats", {}).get("tools_executed", 0),
            avg_response_time=response_time
        )

    def stop_monitoring(self):
        """Stop monitoring loop."""
        self.running = False

    def get_latest_metrics(self) -> ClusterMetrics:
        """Get the most recent metrics."""
        return self.metrics_history[-1] if self.metrics_history else None
```

## Error Handling and Resilience

### Connection Recovery

```typescript
class ResilientMCPClient extends MCPClient {
  private reconnectAttempts = 0;
  private maxReconnectAttempts = 5;
  private reconnectDelay = 1000; // Start with 1 second

  async connect(): Promise<void> {
    while (this.reconnectAttempts < this.maxReconnectAttempts) {
      try {
        await super.connect();
        this.reconnectAttempts = 0;
        this.reconnectDelay = 1000; // Reset delay on success
        return;
      } catch (error) {
        this.reconnectAttempts++;
        console.warn(`Connection attempt ${this.reconnectAttempts} failed:`, error);

        if (this.reconnectAttempts >= this.maxReconnectAttempts) {
          throw new Error(`Failed to connect after ${this.maxReconnectAttempts} attempts`);
        }

        // Exponential backoff
        await this.sleep(this.reconnectDelay);
        this.reconnectDelay *= 2;
      }
    }
  }

  private sleep(ms: number): Promise<void> {
    return new Promise(resolve => setTimeout(resolve, ms));
  }
}
```

### Circuit Breaker Pattern

```python
import asyncio
import time
from enum import Enum
from typing import Optional

class CircuitState(Enum):
    CLOSED = "closed"
    OPEN = "open"
    HALF_OPEN = "half_open"

class CircuitBreaker:
    def __init__(self, failure_threshold: int = 5, timeout: int = 60):
        self.failure_threshold = failure_threshold
        self.timeout = timeout
        self.failure_count = 0
        self.last_failure_time: Optional[float] = None
        self.state = CircuitState.CLOSED

    async def call(self, func, *args, **kwargs):
        if self.state == CircuitState.OPEN:
            if time.time() - self.last_failure_time < self.timeout:
                raise Exception("Circuit breaker is OPEN")
            else:
                self.state = CircuitState.HALF_OPEN

        try:
            result = await func(*args, **kwargs)
            self._on_success()
            return result
        except Exception as e:
            self._on_failure()
            raise e

    def _on_success(self):
        self.failure_count = 0
        self.state = CircuitState.CLOSED

    def _on_failure(self):
        self.failure_count += 1
        self.last_failure_time = time.time()

        if self.failure_count >= self.failure_threshold:
            self.state = CircuitState.OPEN

# Usage with MCP client
circuit_breaker = CircuitBreaker(failure_threshold=3, timeout=30)

async def safe_tool_call(client, tool_name, args):
    return await circuit_breaker.call(client.execute_cluster_tool, tool_name, args)
```

## Performance Best Practices

### Connection Pooling

```javascript
class MCPConnectionPool {
  constructor(endpoint, apiToken, poolSize = 5) {
    this.endpoint = endpoint;
    this.apiToken = apiToken;
    this.poolSize = poolSize;
    this.available = [];
    this.busy = new Set();
  }

  async initialize() {
    for (let i = 0; i < this.poolSize; i++) {
      const client = new MCPClient({
        endpoint: this.endpoint,
        apiToken: this.apiToken,
        transport: 'websocket'
      });
      await client.connect();
      this.available.push(client);
    }
  }

  async acquire() {
    if (this.available.length > 0) {
      const client = this.available.pop();
      this.busy.add(client);
      return client;
    }

    // Wait for client to become available
    return new Promise((resolve) => {
      const checkAvailable = setInterval(() => {
        if (this.available.length > 0) {
          clearInterval(checkAvailable);
          const client = this.available.pop();
          this.busy.add(client);
          resolve(client);
        }
      }, 10);
    });
  }

  release(client) {
    this.busy.delete(client);
    this.available.push(client);
  }

  async execute(fn) {
    const client = await this.acquire();
    try {
      return await fn(client);
    } finally {
      this.release(client);
    }
  }
}

// Usage
const pool = new MCPConnectionPool('ws://localhost:3000', 'token', 10);
await pool.initialize();

const result = await pool.execute(async (client) => {
  return client.callTool('analyze_data', { dataset: 'large_file.csv' });
});
```

### Batch Operations

```python
class BatchMCPClient:
    def __init__(self, client: PrismaticMCPClient):
        self.client = client

    async def batch_tool_calls(self, operations: list, batch_size: int = 10) -> list:
        """Execute multiple tool calls in batches for better performance."""
        results = []

        for i in range(0, len(operations), batch_size):
            batch = operations[i:i + batch_size]
            batch_tasks = [
                self.client.execute_cluster_tool(op["tool"], op["args"])
                for op in batch
            ]

            batch_results = await asyncio.gather(*batch_tasks, return_exceptions=True)
            results.extend(batch_results)

            # Small delay between batches to avoid overwhelming cluster
            if i + batch_size < len(operations):
                await asyncio.sleep(0.1)

        return results

# Usage
batch_client = BatchMCPClient(mcp_client)

operations = [
    {"tool": "process_file", "args": {"file": f"data_{i}.csv"}}
    for i in range(100)
]

results = await batch_client.batch_tool_calls(operations, batch_size=20)
```

## Debugging and Troubleshooting

### Debug Client

```python
import logging
from typing import Any, Dict

class DebugMCPClient(PrismaticMCPClient):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self.logger = logging.getLogger("mcp_debug")
        self.logger.setLevel(logging.DEBUG)

    async def execute_cluster_tool(self, tool_name: str, arguments: Dict[str, Any], **kwargs) -> Dict[str, Any]:
        start_time = time.time()
        self.logger.debug(f"Executing tool: {tool_name} with args: {arguments}")

        try:
            result = await super().execute_cluster_tool(tool_name, arguments, **kwargs)
            duration = (time.time() - start_time) * 1000
            self.logger.debug(f"Tool {tool_name} completed in {duration:.2f}ms")
            return result
        except Exception as e:
            duration = (time.time() - start_time) * 1000
            self.logger.error(f"Tool {tool_name} failed after {duration:.2f}ms: {e}")
            raise

# Enable debug logging
logging.basicConfig(level=logging.DEBUG)
debug_client = DebugMCPClient("ws://localhost:3000", "token")
```

### Health Checks

```bash
# Simple health check script
#!/bin/bash
# check-mcp-health.sh

ENDPOINT="http://localhost:3000"
TOKEN="***REMOVED***"

echo "Checking MCP Cluster Health..."

# Check cluster health
HEALTH=$(curl -s -H "Authorization: Bearer $TOKEN" "$ENDPOINT/health")
STATUS=$(echo "$HEALTH" | jq -r '.status')

if [ "$STATUS" = "healthy" ]; then
    echo "✅ Cluster is healthy"
else
    echo "❌ Cluster is $STATUS"
    echo "$HEALTH" | jq '.issues'
fi

# Check tool availability
TOOLS=$(curl -s -H "Authorization: Bearer $TOKEN" "$ENDPOINT/api/v1/mcp/tools")
TOOL_COUNT=$(echo "$TOOLS" | jq '.tools | length')

echo "Available tools: $TOOL_COUNT"

# Test basic tool call
curl -s -X POST "$ENDPOINT/api/v1/mcp/tools/ping" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{}' | jq '.success'
```

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
