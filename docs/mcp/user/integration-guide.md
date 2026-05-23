# MCP Integration Guide - Setup & Configuration

**Version**: 2.0.0  
**Last Updated**: 2026-05-23  
**Target**: All MCP clients (Claude Code, custom implementations)  

---

## Overview

This guide provides step-by-step instructions for integrating with the Prismatic Platform MCP server across different environments and use cases.

**Integration Options**:
- 🖥️ **Claude Code Desktop** - Direct stdio integration
- 🌐 **Web Applications** - HTTP API integration
- 🔗 **WebSocket Clients** - Real-time coordination
- 📱 **Mobile Apps** - REST API integration
- 🛠️ **Custom Clients** - JSON-RPC 2.0 protocol

---

## Quick Start (5 minutes)

### Option 1: Claude Code Desktop Integration

```bash
# 1. Start Prismatic MCP server
cd apps/prismatic_mcp && mix run --no-halt

# 2. Add to Claude Code configuration
claude config mcp add prismatic-platform \
  --transport stdio \
  --command "cd /Users/you/prismatic-platform/apps/prismatic_mcp && mix run --no-halt"

# 3. Test connection
claude mcp status
claude mcp call prismatic-platform platform.describe '{}'
```

### Option 2: HTTP API Integration

```bash
# 1. Start full platform server
mix phx.server

# 2. Test HTTP endpoint
curl http://localhost:4000/api/mcp/describe

# 3. Execute a tool
curl -X POST http://localhost:4000/api/mcp/exec \
  -H "Content-Type: application/json" \
  -d '{"tool": "platform.describe", "arguments": {}}'
```

### Option 3: WebSocket Integration

```javascript
// Connect to WebSocket endpoint
const ws = new WebSocket('ws://localhost:4000/socket/websocket');

// Send JSON-RPC request
ws.send(JSON.stringify({
  "jsonrpc": "2.0",
  "method": "tools/execute",
  "params": {
    "tool": "runtime.health",
    "arguments": {"verbose": true}
  },
  "id": 1
}));
```

---

## Detailed Integration Steps

### Claude Code Desktop Setup

#### Step 1: Platform Preparation
```bash
# Ensure platform is ready
cd /path/to/prismatic-platform
mix deps.get
mix compile

# Test MCP server startup
cd apps/prismatic_mcp
mix run --no-halt
# Should show: "MCP server started on stdio"
# Press Ctrl+C to stop
```

#### Step 2: Claude Code Configuration

**Option A: Automatic Configuration**
```bash
# Using Claude Code CLI
claude config mcp add prismatic-platform \
  --transport stdio \
  --command "cd /Users/you/prismatic-platform/apps/prismatic_mcp && mix run --no-halt" \
  --timeout 30000 \
  --description "Prismatic Platform - Foundation 17 Tools"
```

**Option B: Manual Configuration**
Edit `~/.claude/mcp.json`:
```json
{
  "servers": {
    "prismatic-platform": {
      "command": "cd /Users/you/prismatic-platform/apps/prismatic_mcp && mix run --no-halt",
      "transport": {
        "type": "stdio"
      },
      "timeout": 30000,
      "retries": 3,
      "retry_delay": 1000,
      "description": "Prismatic Platform MCP Server - 17 Foundation Tools",
      "tags": ["elixir", "development", "osint", "agents"],
      "environment": {
        "MIX_ENV": "dev"
      }
    }
  },
  "global": {
    "timeout": 30000,
    "max_concurrent_requests": 5
  }
}
```

#### Step 3: Verification
```bash
# Check MCP server status
claude mcp status

# List available tools
claude mcp tools prismatic-platform

# Test tool execution
claude mcp call prismatic-platform platform.describe '{}'

# Expected response structure:
{
  "name": "Prismatic Platform",
  "version": "19.2.0",
  "foundation_tools": 17,
  "uptime_seconds": 42
}
```

### HTTP API Integration

#### Step 1: Server Setup
```bash
# Start full platform (includes MCP HTTP API)
mix phx.server

# Verify server is running
curl http://localhost:4000/api/mcp/describe
```

#### Step 2: API Endpoints

| Endpoint | Method | Purpose |
|----------|--------|---------|
| `/api/mcp/describe` | GET | Get server capabilities |
| `/api/mcp/tools` | GET | List available tools |
| `/api/mcp/exec` | POST | Execute tool |
| `/api/mcp/health` | GET | Health check |
| `/api/mcp/metrics` | GET | Performance metrics |

#### Step 3: Authentication (Production)

**Bearer Token Authentication**:
```bash
# Get authentication token
TOKEN=$(curl -X POST http://localhost:4000/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"username": "your_user", "password": "your_pass"}' \
  | jq -r '.token')

# Use token in requests
curl -H "Authorization: Bearer $TOKEN" \
  http://localhost:4000/api/mcp/exec \
  -d '{"tool": "platform.describe", "arguments": {}}'
```

#### Step 4: Client Implementation Examples

**JavaScript/Node.js Client**:
```javascript
class PrismaticMCPClient {
  constructor(baseUrl, token = null) {
    this.baseUrl = baseUrl;
    this.token = token;
  }
  
  async executeTool(toolName, arguments = {}) {
    const headers = {
      'Content-Type': 'application/json'
    };
    
    if (this.token) {
      headers['Authorization'] = `Bearer ${this.token}`;
    }
    
    const response = await fetch(`${this.baseUrl}/api/mcp/exec`, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        tool: toolName,
        arguments
      })
    });
    
    if (!response.ok) {
      throw new Error(`MCP request failed: ${response.statusText}`);
    }
    
    return response.json();
  }
  
  async getHealth() {
    const response = await fetch(`${this.baseUrl}/api/mcp/health`);
    return response.json();
  }
  
  async listTools() {
    const response = await fetch(`${this.baseUrl}/api/mcp/tools`);
    return response.json();
  }
}

// Usage example
const client = new PrismaticMCPClient('http://localhost:4000');

async function example() {
  try {
    // Check server health
    const health = await client.getHealth();
    console.log('Server health:', health);
    
    // Execute platform description
    const platform = await client.executeTool('platform.describe');
    console.log('Platform info:', platform);
    
    // Run health check with verbose output
    const verboseHealth = await client.executeTool('runtime.health', {
      verbose: true
    });
    console.log('Verbose health:', verboseHealth);
    
  } catch (error) {
    console.error('MCP client error:', error);
  }
}

example();
```

**Python Client**:
```python
import requests
import json
from typing import Dict, Any, Optional

class PrismaticMCPClient:
    def __init__(self, base_url: str, token: Optional[str] = None):
        self.base_url = base_url.rstrip('/')
        self.token = token
        self.session = requests.Session()
        
        if token:
            self.session.headers.update({
                'Authorization': f'Bearer {token}'
            })
    
    def execute_tool(self, tool_name: str, arguments: Dict[str, Any] = None) -> Dict[str, Any]:
        """Execute MCP tool with given arguments."""
        url = f"{self.base_url}/api/mcp/exec"
        payload = {
            'tool': tool_name,
            'arguments': arguments or {}
        }
        
        response = self.session.post(url, json=payload)
        response.raise_for_status()
        return response.json()
    
    def get_health(self) -> Dict[str, Any]:
        """Get server health status."""
        url = f"{self.base_url}/api/mcp/health"
        response = self.session.get(url)
        response.raise_for_status()
        return response.json()
    
    def list_tools(self) -> Dict[str, Any]:
        """List available MCP tools."""
        url = f"{self.base_url}/api/mcp/tools"
        response = self.session.get(url)
        response.raise_for_status()
        return response.json()
    
    def get_platform_info(self) -> Dict[str, Any]:
        """Get platform description."""
        return self.execute_tool('platform.describe')

# Usage example
def main():
    client = PrismaticMCPClient('http://localhost:4000')
    
    try:
        # Check server health
        health = client.get_health()
        print(f"Server status: {health['status']}")
        
        # Get platform information
        platform = client.get_platform_info()
        print(f"Platform: {platform['result']['name']} v{platform['result']['version']}")
        
        # List umbrella apps
        apps = client.execute_tool('app.list', {'limit': 5})
        print(f"Found {apps['result']['total']} umbrella apps")
        
        # Run compilation check
        compile_result = client.execute_tool('compile.check')
        print(f"Compilation status: {compile_result['result']['status']}")
        
    except requests.exceptions.RequestException as e:
        print(f"Request error: {e}")
    except Exception as e:
        print(f"Client error: {e}")

if __name__ == "__main__":
    main()
```

### WebSocket Integration

#### Step 1: WebSocket Connection

**JavaScript WebSocket Client**:
```javascript
class PrismaticWebSocketClient {
  constructor(url) {
    this.url = url;
    this.ws = null;
    this.requestId = 1;
    this.pendingRequests = new Map();
  }
  
  async connect() {
    return new Promise((resolve, reject) => {
      this.ws = new WebSocket(`${this.url}/socket/websocket`);
      
      this.ws.onopen = () => {
        console.log('WebSocket connected');
        resolve();
      };
      
      this.ws.onmessage = (event) => {
        const response = JSON.parse(event.data);
        this.handleResponse(response);
      };
      
      this.ws.onerror = (error) => {
        console.error('WebSocket error:', error);
        reject(error);
      };
      
      this.ws.onclose = () => {
        console.log('WebSocket disconnected');
      };
    });
  }
  
  handleResponse(response) {
    if (response.id && this.pendingRequests.has(response.id)) {
      const { resolve, reject } = this.pendingRequests.get(response.id);
      this.pendingRequests.delete(response.id);
      
      if (response.error) {
        reject(new Error(response.error.message));
      } else {
        resolve(response.result);
      }
    }
  }
  
  async executeTool(toolName, arguments = {}) {
    return new Promise((resolve, reject) => {
      const id = this.requestId++;
      
      this.pendingRequests.set(id, { resolve, reject });
      
      const request = {
        jsonrpc: "2.0",
        method: "tools/execute",
        params: {
          tool: toolName,
          arguments: arguments
        },
        id: id
      };
      
      this.ws.send(JSON.stringify(request));
      
      // Timeout after 30 seconds
      setTimeout(() => {
        if (this.pendingRequests.has(id)) {
          this.pendingRequests.delete(id);
          reject(new Error('Request timeout'));
        }
      }, 30000);
    });
  }
  
  disconnect() {
    if (this.ws) {
      this.ws.close();
    }
  }
}

// Usage example
async function wsExample() {
  const client = new PrismaticWebSocketClient('ws://localhost:4000');
  
  try {
    await client.connect();
    
    // Execute tools via WebSocket
    const platform = await client.executeTool('platform.describe');
    console.log('Platform info:', platform);
    
    const health = await client.executeTool('runtime.health', {verbose: true});
    console.log('Health info:', health);
    
  } catch (error) {
    console.error('WebSocket client error:', error);
  } finally {
    client.disconnect();
  }
}

wsExample();
```

---

## Environment-Specific Configuration

### Development Environment

```bash
# .env.development
MIX_ENV=dev
PORT=4000
MCP_PORT=3333
MCP_ENABLED=true

# Enable verbose logging
MCP_ENABLE_VERBOSE_LOGGING=true

# Development-friendly timeouts
MCP_TOOL_TIMEOUT=60000
MCP_MAX_CONCURRENT_TOOLS=50

# Cache configuration
MCP_CACHE_TTL_FOUNDATION=300
MCP_CACHE_TTL_AGENTS=300
```

### Staging Environment

```bash
# .env.staging
MIX_ENV=prod
PORT=4000
MCP_PORT=3333
MCP_ENABLED=true

# Production-like settings
SECRET_KEY_BASE=staging_secret_key_base_64_chars
DATABASE_URL=postgresql://user:pass@staging-db:5432/prismatic_staging

# Auth enabled
MCP_AUTH_ENABLED=true
MCP_AUTH_TOKEN=staging_auth_token

# Rate limiting
MCP_RATE_LIMIT_ENABLED=true
MCP_RATE_LIMIT_REQUESTS_PER_MINUTE=500

# Health checks
MCP_HEALTH_CHECK_ENABLED=true
MCP_HEALTH_CHECK_INTERVAL=30
```

### Production Environment

```bash
# .env.production  
MIX_ENV=prod
PORT=4000
MCP_PORT=3333
MCP_ENABLED=true

# Security
SECRET_KEY_BASE=$SECRET_KEY_BASE_FROM_VAULT
DATABASE_URL=$DATABASE_URL_FROM_VAULT
REDIS_URL=$REDIS_URL_FROM_VAULT

# Performance optimization
MCP_FOUNDATION_WORKER_POOL_SIZE=50
MCP_LEGACY_WORKER_POOL_SIZE=20
MCP_CACHE_MAX_SIZE_MB=500

# Security hardening
MCP_AUTH_ENABLED=true
MCP_AUTH_TOKEN_TTL=86400
MCP_RATE_LIMIT_REQUESTS_PER_MINUTE=1000
MCP_MAX_CONCURRENT_TOOLS=200

# Monitoring
TELEMETRY_ENABLED=true
METRICS_ENABLED=true
AUDIT_LOGGING_ENABLED=true
```

---

## Client SDKs and Libraries

### Official SDK (Node.js)

Install via npm:
```bash
npm install @prismatic/mcp-client
```

Usage:
```javascript
const { PrismaticMCPClient } = require('@prismatic/mcp-client');

const client = new PrismaticMCPClient({
  transport: 'http',
  baseUrl: 'http://localhost:4000',
  apiKey: '***REMOVED***' // optional
});

// Foundation tools
const platform = await client.platform.describe();
const health = await client.runtime.health({verbose: true});
const apps = await client.app.list({filter: 'web'});

// Agent coordination
const agents = await client.agent.discover({
  domain: 'osint',
  maxAgents: 5
});

// File operations
const content = await client.file.read({path: 'config/config.exs'});
```

### Python SDK

Install via pip:
```bash
pip install prismatic-mcp-client
```

Usage:
```python
from prismatic_mcp import PrismaticMCPClient

client = PrismaticMCPClient(
    transport='http',
    base_url='http://localhost:4000',
    api_key='***REMOVED***'  # optional
)

# Foundation tools
platform = client.platform.describe()
health = client.runtime.health(verbose=True)
apps = client.app.list(filter='web')

# Agent coordination
agents = client.agent.discover(
    domain='osint',
    max_agents=5
)

# File operations  
content = client.file.read(path='config/config.exs')
```

---

## Advanced Configuration

### Custom Transport Implementation

```elixir
# lib/my_app/custom_mcp_transport.ex
defmodule MyApp.CustomMCPTransport do
  @behaviour Prismatic.MCP.Transport
  
  def start_link(opts) do
    # Initialize custom transport
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end
  
  def handle_request(request, state) do
    # Parse request according to your protocol
    with {:ok, tool, args} <- parse_custom_request(request),
         {:ok, result} <- Prismatic.MCP.Router.route_request(tool, args) do
      
      response = format_custom_response(result)
      {:reply, response, state}
    else
      error -> {:reply, format_error_response(error), state}
    end
  end
  
  defp parse_custom_request(request) do
    # Custom request parsing logic
  end
  
  defp format_custom_response(result) do
    # Custom response formatting
  end
end

# Register in application.ex
def start(_type, _args) do
  children = [
    # ... other children
    MyApp.CustomMCPTransport
  ]
  
  # Register transport
  Prismatic.MCP.TransportRegistry.register(:custom, MyApp.CustomMCPTransport)
  
  Supervisor.start_link(children, strategy: :one_for_one)
end
```

### Multi-Environment Client Configuration

```javascript
// config/mcp.config.js
const environments = {
  development: {
    baseUrl: 'http://localhost:4000',
    transport: 'http',
    timeout: 60000,
    retries: 3,
    verbose: true
  },
  
  staging: {
    baseUrl: 'https://staging-mcp.yourdomain.com',
    transport: 'https',
    timeout: 30000,
    retries: 2,
    auth: {
      type: 'bearer',
      token: process.env.STAGING_MCP_TOKEN
    }
  },
  
  production: {
    baseUrl: 'https://mcp.yourdomain.com',
    transport: 'https',
    timeout: 30000,
    retries: 3,
    auth: {
      type: 'bearer',
      token: process.env.PRODUCTION_MCP_TOKEN
    },
    rateLimiting: {
      enabled: true,
      maxRequests: 100,
      windowMs: 60000
    }
  }
};

module.exports = environments[process.env.NODE_ENV || 'development'];
```

### Circuit Breaker Client Configuration

```javascript
// Advanced client with circuit breaker
class ResilientMCPClient {
  constructor(config) {
    this.config = config;
    this.circuitBreaker = new CircuitBreaker(this.makeRequest.bind(this), {
      threshold: 5,
      timeout: 30000,
      resetTimeout: 60000
    });
    
    this.circuitBreaker.fallback(() => {
      return { error: 'Service temporarily unavailable' };
    });
  }
  
  async makeRequest(tool, args) {
    // Actual HTTP request implementation
    const response = await fetch(`${this.config.baseUrl}/api/mcp/exec`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        ...(this.config.auth && {
          'Authorization': `Bearer ${this.config.auth.token}`
        })
      },
      body: JSON.stringify({ tool, arguments: args })
    });
    
    if (!response.ok) {
      throw new Error(`HTTP ${response.status}: ${response.statusText}`);
    }
    
    return response.json();
  }
  
  async executeTool(tool, args) {
    try {
      return await this.circuitBreaker.fire(tool, args);
    } catch (error) {
      console.error(`Tool execution failed: ${tool}`, error);
      throw error;
    }
  }
}
```

---

## Testing Integration

### Integration Test Suite

```bash
# Create test configuration
cat > test/integration/mcp_integration_test.exs << 'EOF'
defmodule PrismaticMcp.IntegrationTest do
  use ExUnit.Case, async: false
  
  @base_url "http://localhost:4000"
  
  setup_all do
    # Ensure server is running
    assert {:ok, _} = HTTPoison.get("#{@base_url}/api/mcp/health")
    :ok
  end
  
  test "platform describe returns correct structure" do
    response = HTTPoison.post!(
      "#{@base_url}/api/mcp/exec",
      Jason.encode!(%{tool: "platform.describe", arguments: %{}}),
      [{"Content-Type", "application/json"}]
    )
    
    assert response.status_code == 200
    result = Jason.decode!(response.body)
    
    assert %{"result" => platform_info} = result
    assert platform_info["name"] == "Prismatic Platform"
    assert platform_info["foundation_tools"] == 17
    assert is_integer(platform_info["uptime_seconds"])
  end
  
  test "tool execution with invalid tool name returns error" do
    response = HTTPoison.post!(
      "#{@base_url}/api/mcp/exec",
      Jason.encode!(%{tool: "nonexistent.tool", arguments: %{}}),
      [{"Content-Type", "application/json"}]
    )
    
    assert response.status_code == 400
    result = Jason.decode!(response.body)
    assert %{"error" => _} = result
  end
  
  test "health endpoint returns healthy status" do
    response = HTTPoison.get!("#{@base_url}/api/mcp/health")
    
    assert response.status_code == 200
    result = Jason.decode!(response.body)
    assert result["status"] == "healthy"
  end
end
EOF

# Run integration tests
mix test test/integration/mcp_integration_test.exs
```

### Client Testing Framework

```javascript
// test/client.test.js
const { PrismaticMCPClient } = require('../lib/client');

describe('Prismatic MCP Client', () => {
  let client;
  
  beforeEach(() => {
    client = new PrismaticMCPClient('http://localhost:4000');
  });
  
  test('should execute platform.describe successfully', async () => {
    const result = await client.executeTool('platform.describe');
    
    expect(result).toHaveProperty('result');
    expect(result.result).toMatchObject({
      name: 'Prismatic Platform',
      foundation_tools: 17
    });
  });
  
  test('should handle tool execution errors gracefully', async () => {
    await expect(
      client.executeTool('nonexistent.tool')
    ).rejects.toThrow('MCP request failed');
  });
  
  test('should respect timeout configuration', async () => {
    const slowClient = new PrismaticMCPClient('http://localhost:4000', {
      timeout: 1000
    });
    
    // This should timeout for slow operations
    await expect(
      slowClient.executeTool('test.run', {
        path: 'test/',
        timeout: 5000
      })
    ).rejects.toThrow('timeout');
  }, 10000);
});
```

---

*Complete MCP Integration Guide | Version 2.0.0*  
*Claude Code | HTTP API | WebSocket | Custom Clients | Production Ready*