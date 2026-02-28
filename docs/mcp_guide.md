# Prismatic MCP (Model Context Protocol) Guide

## Table of Contents

1. [Introduction](#introduction)
2. [Architecture Overview](#architecture-overview)
3. [Quick Start](#quick-start)
4. [Authentication & Authorization](#authentication--authorization)
5. [API Endpoints](#api-endpoints)
6. [Available Tools](#available-tools)
7. [Rate Limiting](#rate-limiting)
8. [Server-Sent Events (SSE)](#server-sent-events-sse)
9. [Mix Tasks](#mix-tasks)
10. [IEx Helpers](#iex-helpers)
11. [Security Best Practices](#security-best-practices)
12. [Troubleshooting](#troubleshooting)
13. [Examples](#examples)

## Introduction

**Model Context Protocol (MCP)** is a standardized API for Claude Code to introspect and control the Prismatic Platform at runtime. It provides secure, authenticated access to:

- **System introspection**: Manifest, capabilities, runtime state
- **Tool execution**: Execute 11+ whitelisted tools across 5 categories
- **Real-time events**: Server-Sent Events (SSE) streaming for live updates
- **Audit logging**: Comprehensive telemetry and audit trail

### Key Features

- 🔒 **Security First**: Bearer token authentication, RBAC authorization, rate limiting
- ⚡ **High Performance**: ETS-based rate limiting, concurrent execution support
- 📊 **Observability**: Comprehensive telemetry and audit logging
- 🔧 **Developer Experience**: Mix tasks, IEx helpers, OpenAPI schemas
- 🚀 **Production Ready**: Feature flags, health checks, error handling

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│                      Claude Code Client                      │
└─────────────────────────────────────────────────────────────┘
                              │
                              │ HTTPS + Bearer Token
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                   Phoenix MCP Controller                     │
│  ┌──────────────┬──────────────┬──────────────────────────┐ │
│  │ Feature Flag │ Auth Module  │  Rate Limiter (ETS)      │ │
│  │ Check        │ Bearer Token │  Sliding Window          │ │
│  └──────────────┴──────────────┴──────────────────────────┘ │
└─────────────────────────────────────────────────────────────┘
                              │
         ┌────────────────────┼────────────────────┐
         │                    │                    │
         ▼                    ▼                    ▼
┌─────────────────┐  ┌─────────────────┐  ┌──────────────────┐
│ Manifest        │  │ State           │  │ Tools Registry   │
│ Service         │  │ Service         │  │ 11 Tools         │
└─────────────────┘  └─────────────────┘  └──────────────────┘
                              │
                     ┌────────┼────────┐
                     ▼                 ▼
              ┌─────────────┐   ┌─────────────────┐
              │ Exec        │   │ Events (SSE)    │
              │ Service     │   │ PubSub Bridge   │
              └─────────────┘   └─────────────────┘
                     │
              ┌──────┴──────┐
              │             │
         ┌────▼────┐   ┌────▼────┐
         │ Audit   │   │ Tools   │
         │ Logger  │   │ Executor│
         └─────────┘   └─────────┘
```

## Quick Start

### 1. Configuration

Enable MCP in your configuration:

```elixir
# config/config.exs
config :prismatic, :mcp,
  enabled: true,                    # Feature flag
  require_auth: true,               # Require authentication
  sse_heartbeat_ms: 15_000,        # SSE heartbeat interval
  max_exec_concurrency: 4,         # Max concurrent executions
  rate_limit: %{
    window_ms: 60_000,              # Rate limit window
    max: 120                        # Max requests per window
  }
```

### 2. Generate API Token

```bash
# Generate secure token
mix phx.gen.secret 64

# Set in environment
export MCP_API_TOKEN="your-generated-token"
```

### 3. Test Connection

```bash
# Check system manifest (no auth required)
curl http://localhost:4000/api/mcp/describe

# Check runtime state (auth required)
curl -H "Authorization: Bearer $MCP_API_TOKEN" \
  http://localhost:4000/api/mcp/state

# Execute tool
curl -X POST http://localhost:4000/api/mcp/exec \
  -H "Authorization: Bearer $MCP_API_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "tool": "system.health",
    "args": {},
    "dry_run": false
  }'
```

## Authentication & Authorization

### Bearer Token Authentication

All endpoints except `/mcp/describe` require Bearer token authentication:

```http
Authorization: Bearer <***REMOVED***>
```

**Token Validation**:
- Token must be present in Authorization header
- Token format: `Bearer <token>`
- Token validated against configured MCP tokens
- Invalid token: HTTP 401 Unauthorized

### Role-Based Access Control (RBAC)

Three permission levels:

| Permission | Endpoints | Description |
|------------|-----------|-------------|
| `mcp.read` | describe, state, tools, events | Read-only operations |
| `mcp.exec` | exec | Tool execution permission |
| `mcp.admin` | All | Full administrative access |

**User Info Structure**:

```elixir
%{
  user: "admin@example.com",
  roles: ["mcp.admin"],
  metadata: %{
    organization: "Acme Corp",
    department: "Engineering"
  }
}
```

**Authorization Examples**:

```elixir
# Read-only user
%{user: "reader@example.com", roles: ["mcp.read"]}
# ✅ Can access: describe, state, tools, events
# ❌ Cannot access: exec

# Execution user
%{user: "executor@example.com", roles: ["mcp.exec"]}
# ✅ Can access: All endpoints including exec
# Note: mcp.exec implies mcp.read

# Admin user
%{user: "admin@example.com", roles: ["mcp.admin"]}
# ✅ Can access: All endpoints + future admin operations
```

## API Endpoints

### 1. GET /api/mcp/describe

Get system manifest with capabilities, features, and resource limits.

**Authentication**: None (public endpoint)

**Example**:

```bash
curl http://localhost:4000/api/mcp/describe
```

**Response**:

```json
{
  "platform": "Prismatic OSINT Platform",
  "version": "1.0.0",
  "mcp_version": "1.0",
  "capabilities": {
    "blackboard": true,
    "pubsub": true,
    "llm_providers": ["openai", "anthropic", "ollama"],
    "storage_adapters": ["ets", "ecto", "meilisearch"]
  },
  "features": {
    "tool_execution": true,
    "event_streaming": true,
    "rate_limiting": true,
    "audit_logging": true
  },
  "resource_limits": {
    "max_concurrent_executions": 4,
    "max_event_connections": 100,
    "rate_limit_window_ms": 60000,
    "rate_limit_max_requests": 120
  },
  "system_info": {
    "environment": "production",
    "node": "prismatic@localhost",
    "uptime_seconds": 3600
  }
}
```

### 2. GET /api/mcp/state

Get runtime state snapshot with configurable scope and detail.

**Authentication**: Required (mcp.read or mcp.admin)

**Query Parameters**:
- `scope` (optional): `all` (default), `system`, `blackboard`, `agents`, `storage`, `llm`
- `detail` (optional): `summary`, `normal` (default), `verbose`

**Examples**:

```bash
# All state with normal detail
curl -H "Authorization: Bearer $TOKEN" \
  http://localhost:4000/api/mcp/state

# System state only with verbose detail
curl -H "Authorization: Bearer $TOKEN" \
  "http://localhost:4000/api/mcp/state?scope=system&detail=verbose"

# Blackboard state summary
curl -H "Authorization: Bearer $TOKEN" \
  "http://localhost:4000/api/mcp/state?scope=blackboard&detail=summary"
```

**Response** (system scope example):

```json
{
  "timestamp": "2025-01-04T10:30:00Z",
  "system": {
    "status": "healthy",
    "uptime_seconds": 3600,
    "process_count": 245,
    "process_limit": 262144,
    "memory_total": 268435456,
    "memory_detailed": {
      "total": 268435456,
      "processes": 134217728,
      "system": 67108864,
      "atom": 1048576,
      "binary": 33554432,
      "code": 16777216,
      "ets": 8388608
    },
    "run_queue": 0,
    "otp_release": "27"
  }
}
```

### 3. GET /api/mcp/tools

Get list of all available MCP tools with schemas and permissions.

**Authentication**: Required (mcp.read or mcp.admin)

**Query Parameters**:
- `category` (optional): Filter by category (`blackboard`, `agent`, `system`, `storage`, `exec`)

**Examples**:

```bash
# All tools
curl -H "Authorization: Bearer $TOKEN" \
  http://localhost:4000/api/mcp/tools

# System tools only
curl -H "Authorization: Bearer $TOKEN" \
  "http://localhost:4000/api/mcp/tools?category=system"
```

**Response**:

```json
{
  "tools": [
    {
      "name": "system.health",
      "description": "Get system health status with comprehensive metrics",
      "category": "system",
      "requires_auth": true,
      "requires_exec_permission": false,
      "input_schema": {
        "type": "object",
        "properties": {},
        "additionalProperties": false
      },
      "output_schema": {
        "type": "object",
        "properties": {
          "status": {"type": "string", "enum": ["healthy", "degraded", "unhealthy"]},
          "uptime_seconds": {"type": "integer"},
          "memory_usage_mb": {"type": "number"}
        },
        "required": ["status", "uptime_seconds"]
      }
    }
  ],
  "total_count": 11
}
```

### 4. POST /api/mcp/exec

Execute a whitelisted MCP tool with optional dry-run mode.

**Authentication**: Required (mcp.exec or mcp.admin)

**Request Body**:

```json
{
  "tool": "system.health",
  "args": {},
  "dry_run": false,
  "timeout": 30000
}
```

**Fields**:
- `tool` (required): Tool name (e.g., "system.health")
- `args` (required): Tool-specific arguments (object)
- `dry_run` (optional): If true, return execution plan without executing (default: false)
- `timeout` (optional): Execution timeout in milliseconds (default: 30000, max: 300000)

**Examples**:

```bash
# Execute system health check
curl -X POST http://localhost:4000/api/mcp/exec \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "tool": "system.health",
    "args": {}
  }'

# List blackboard topics with limit
curl -X POST http://localhost:4000/api/mcp/exec \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "tool": "blackboard.list",
    "args": {
      "topic": "agents",
      "limit": 10
    }
  }'

# Dry-run execution (get plan without executing)
curl -X POST http://localhost:4000/api/mcp/exec \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "tool": "agent.ping",
    "args": {"agent_id": "agent_123"},
    "dry_run": true
  }'
```

**Response (execution result)**:

```json
{
  "execution_id": "exec_abc123",
  "tool": "system.health",
  "execution_time_ms": 42,
  "data": {
    "status": "healthy",
    "uptime_seconds": 3600,
    "memory_usage_mb": 256,
    "process_count": 245,
    "run_queue": 0
  }
}
```

**Response (dry-run plan)**:

```json
{
  "tool": "agent.ping",
  "description": "Ping agent to check if it's alive",
  "category": "agent",
  "requires_auth": true,
  "requires_exec_permission": true,
  "estimated_steps": 3,
  "estimated_duration_ms": 100,
  "args": {
    "agent_id": "agent_123"
  }
}
```

### 5. GET /api/mcp/events

Establish Server-Sent Events (SSE) connection for real-time MCP event streaming.

**Authentication**: Required (mcp.read or mcp.admin)

**Query Parameters**:
- `filter` (optional): Event filter (`all` (default), `exec`, `state`, `agent`, `blackboard`)

**Headers**:
- `Last-Event-ID` (optional): Last received event ID for reconnection

**Examples**:

```bash
# Subscribe to all events
curl -H "Authorization: Bearer $TOKEN" \
  -H "Accept: text/event-stream" \
  http://localhost:4000/api/mcp/events

# Subscribe to execution events only
curl -H "Authorization: Bearer $TOKEN" \
  -H "Accept: text/event-stream" \
  "http://localhost:4000/api/mcp/events?filter=exec"

# Reconnect from last event
curl -H "Authorization: Bearer $TOKEN" \
  -H "Accept: text/event-stream" \
  -H "Last-Event-ID: exec_123" \
  http://localhost:4000/api/mcp/events
```

**Event Stream Format**:

```
id: connect_client_abc123
event: connected
data: {"heartbeat_interval_ms":15000}

id: exec_001
event: mcp.exec.start
data: {"execution_id":"exec_abc123","tool":"system.health","timestamp":"2025-01-04T10:30:00Z"}

id: exec_002
event: mcp.exec.stop
data: {"execution_id":"exec_abc123","duration_ms":42,"status":"success","result":{"status":"healthy"}}

event: heartbeat
data: {"timestamp":"2025-01-04T10:30:15Z"}
```

**Event Types**:
- `connected` - Client connected, heartbeat interval provided
- `mcp.exec.start` - Tool execution started
- `mcp.exec.stop` - Tool execution completed successfully
- `mcp.exec.exception` - Tool execution failed
- `mcp.state.change` - System state changed
- `mcp.agent.status` - Agent status update
- `mcp.blackboard.post` - Blackboard message posted
- `heartbeat` - Server heartbeat (every 15 seconds)

## Available Tools

### Blackboard Tools

| Tool | Description | Args | Exec Permission |
|------|-------------|------|-----------------|
| `blackboard.list` | List blackboard topics | `topic` (optional), `limit` (optional) | No |
| `blackboard.get` | Get messages from topic | `topic` (required), `limit` (optional) | No |
| `blackboard.post` | Post message to topic | `topic` (required), `content` (required) | Yes |

**Examples**:

```bash
# List all topics
mix mcp.exec blackboard.list

# Get messages from specific topic
mix mcp.exec blackboard.get --args '{"topic":"agents","limit":10}'

# Post message to topic
mix mcp.exec blackboard.post --args '{"topic":"alerts","content":{"level":"critical","message":"System degraded"}}'
```

### Agent Tools

| Tool | Description | Args | Exec Permission |
|------|-------------|------|-----------------|
| `agent.list` | List all agents | `status` (optional) | No |
| `agent.ping` | Ping agent | `agent_id` (required) | No |
| `agent.status` | Get agent status | `agent_id` (required) | No |

**Examples**:

```bash
# List all active agents
mix mcp.exec agent.list --args '{"status":"active"}'

# Ping specific agent
mix mcp.exec agent.ping --args '{"agent_id":"agent_123"}'

# Get agent status
mix mcp.exec agent.status --args '{"agent_id":"agent_123"}'
```

### System Tools

| Tool | Description | Args | Exec Permission |
|------|-------------|------|-----------------|
| `system.health` | Get system health | None | No |
| `system.metrics` | Get system metrics | `metrics` (optional array) | No |
| `system.info` | Get system info | None | No |

**Examples**:

```bash
# System health check
mix mcp.exec system.health

# Get specific metrics
mix mcp.exec system.metrics --args '{"metrics":["memory","cpu","process_count"]}'

# System information
mix mcp.exec system.info
```

### Storage Tools

| Tool | Description | Args | Exec Permission |
|------|-------------|------|-----------------|
| `storage.adapters` | List storage adapters | None | No |
| `storage.query` | Query storage adapter | `adapter` (required), `query` (required) | Yes |

**Examples**:

```bash
# List all storage adapters
mix mcp.exec storage.adapters

# Query ETS adapter
mix mcp.exec storage.query --args '{"adapter":"ets","query":{"type":"all"}}'
```

### Exec Tools

| Tool | Description | Args | Exec Permission |
|------|-------------|------|-----------------|
| `exec.run` | Run arbitrary code | `code` (required), `context` (optional) | Yes |

**Examples**:

```bash
# Run Elixir code (use with extreme caution!)
mix mcp.exec exec.run --args '{"code":"System.schedulers_online()"}'
```

## Rate Limiting

### Configuration

```elixir
config :prismatic, :mcp,
  rate_limit: %{
    window_ms: 60_000,    # 60 second window
    max: 120              # 120 requests max per window
  }
```

### How It Works

- **Algorithm**: ETS-based sliding window rate limiter
- **Scope**: Per identifier (user or IP address)
- **Identifier Resolution**:
  - Authenticated: `"user:#{user_email}"`
  - Anonymous: `"ip:#{client_ip}"`
- **Cleanup**: Automatic cleanup of expired windows every 1 minute

### Rate Limit Response

When rate limit is exceeded:

```http
HTTP/1.1 429 Too Many Requests
Retry-After: 45
Content-Type: application/json

{
  "error": {
    "type": "rate_limit_exceeded",
    "message": "Rate limit exceeded. Please retry after 45 seconds.",
    "details": {
      "retry_after_ms": 45000,
      "window_ms": 60000,
      "max_requests": 120
    }
  }
}
```

### Reset Rate Limit

For development/testing purposes:

```elixir
# In IEx
iex> import Prismatic.MCP.IExHelpers
iex> mcp_reset_rate_limit("user:admin@example.com")
✓ Rate limit reset for: user:admin@example.com
```

Or via Mix task:

```bash
mix mcp.rate_reset user:admin@example.com
```

### Rate Limit Statistics

```elixir
# In IEx
iex> mcp_rate_stats()

Rate Limiter Statistics
  Status:          Running
  Active IDs:      15
  Tracked Reqs:    1834
  Window:          60s
  Max/Window:      120
```

## Server-Sent Events (SSE)

### Client Connection

```javascript
const eventSource = new EventSource(
  'http://localhost:4000/api/mcp/events?filter=all',
  {
    headers: {
      'Authorization': 'Bearer YOUR_TOKEN'
    }
  }
);

eventSource.addEventListener('connected', (e) => {
  const data = JSON.parse(e.data);
  console.log('Connected. Heartbeat interval:', data.heartbeat_interval_ms);
});

eventSource.addEventListener('mcp.exec.start', (e) => {
  const data = JSON.parse(e.data);
  console.log('Execution started:', data.execution_id, data.tool);
});

eventSource.addEventListener('mcp.exec.stop', (e) => {
  const data = JSON.parse(e.data);
  console.log('Execution completed:', data.execution_id, 'in', data.duration_ms, 'ms');
});

eventSource.onerror = (error) => {
  console.error('SSE error:', error);
  // Automatic reconnection with Last-Event-ID
};
```

### Event Filters

- `all` - All MCP events (default)
- `exec` - Only execution events (start, stop, exception)
- `state` - Only state change events
- `agent` - Only agent status events
- `blackboard` - Only blackboard events

### Reconnection

The browser automatically reconnects using the `Last-Event-ID` header:

```http
GET /api/mcp/events?filter=all HTTP/1.1
Last-Event-ID: exec_123
Authorization: Bearer YOUR_TOKEN
```

Server will replay events from that ID onwards if available.

### Heartbeat

Server sends heartbeat every 15 seconds:

```
event: heartbeat
data: {"timestamp":"2025-01-04T10:30:15Z"}
```

If client doesn't receive heartbeat within 30 seconds, connection should be considered dead and reconnected.

## Mix Tasks

### mix mcp.info

Display MCP configuration, endpoints, tools, and statistics.

```bash
mix mcp.info
```

**Output**:

```
═══ MCP Endpoint Information ═══

Configuration:
  Enabled:         true
  Require Auth:    true
  SSE Heartbeat:   15000ms
  Max Concurrent:  4
  Rate Limit:      120 requests per 60s

Available Endpoints:
  GET  /api/mcp/describe  - System manifest
  GET  /api/mcp/state     - Runtime state snapshot
  GET  /api/mcp/tools     - Tools registry
  POST /api/mcp/exec      - Execute tools
  GET  /api/mcp/events    - SSE event stream

Tools Registry:
  Total Tools:     11
  Blackboard:      3 tools
  Agent:           3 tools
  System:          3 tools
  Storage:         2 tools

Tool Details:
  🔒   blackboard.list
       List blackboard topics with optional filtering
  🔒⚡ blackboard.post
       Post message to blackboard topic
  ...

  Legend: 🔒 = requires auth, ⚡ = requires exec permission

System Capabilities:
  Blackboard:      ✓
  PubSub:          ✓
  LLM Providers:   3 (openai, anthropic, ollama)
  Storage:         3 adapters (ets, ecto, meilisearch)

Rate Limiter Statistics:
  Status:          Running
  Active IDs:      15
  Tracked Reqs:    1834
  Window:          60s
  Max/Window:      120
```

### mix mcp.exec

Execute MCP tools from command line.

```bash
mix mcp.exec TOOL [--args JSON] [--dry-run] [--timeout MS]
```

**Examples**:

```bash
# Execute system health check
mix mcp.exec system.health

# List blackboard topics with arguments
mix mcp.exec blackboard.list --args '{"topic":"agents","limit":10}'

# Dry run to see execution plan
mix mcp.exec blackboard.post --args '{"topic":"test","content":{"msg":"hello"}}' --dry-run

# Check agent status
mix mcp.exec agent.list --args '{"status":"active"}'

# Get system info
mix mcp.exec system.info

# With custom timeout
mix mcp.exec agent.ping --args '{"agent_id":"agent_123"}' --timeout 5000
```

**Output**:

```
═══ MCP Tool Execution ═══

Tool:     system.health
Args:     %{}
Dry Run:  false
Timeout:  30000ms

✓ Success

Execution Time:  42ms
Execution ID:    exec_abc123

Result:
%{
  status: "healthy",
  uptime_seconds: 3600,
  memory_usage_mb: 256.5,
  process_count: 245,
  run_queue: 0
}
```

## IEx Helpers

### Setup

Import helpers in IEx:

```elixir
iex> import Prismatic.MCP.IExHelpers
```

Or add to `.iex.exs`:

```elixir
# .iex.exs
if Mix.env() == :dev do
  import Prismatic.MCP.IExHelpers
end
```

### Available Functions

#### mcp_info/0

Show MCP configuration.

```elixir
iex> mcp_info()

MCP Configuration
%{
  enabled: true,
  require_auth: true,
  sse_heartbeat_ms: 15000,
  max_exec_concurrency: 4,
  rate_limit: %{window_ms: 60000, max: 120}
}
```

#### mcp_manifest/0

Generate and display system manifest.

```elixir
iex> manifest = mcp_manifest()

System Manifest
%{
  platform: "Prismatic OSINT Platform",
  version: "1.0.0",
  mcp_version: "1.0",
  capabilities: %{...},
  ...
}
```

#### mcp_state/0 and mcp_state/1

Get current runtime state.

```elixir
# All state
iex> mcp_state()

# Specific scope
iex> mcp_state(:system)
iex> mcp_state(:blackboard)
iex> mcp_state(:agents)
```

#### mcp_tools/0

List all available tools.

```elixir
iex> mcp_tools()

Available Tools (11)

Blackboard:
  🔒   blackboard.list
       List blackboard topics with optional filtering
  🔒   blackboard.get
       Get messages from blackboard topic
  🔒⚡ blackboard.post
       Post message to blackboard topic

Agent:
  ...
```

#### mcp_tool/1

Get specific tool definition.

```elixir
iex> mcp_tool("system.health")

Tool: system.health
%{
  name: "system.health",
  description: "Get system health status with comprehensive metrics",
  category: "system",
  requires_auth: true,
  requires_exec_permission: false,
  input_schema: %{...},
  output_schema: %{...}
}
```

#### mcp_exec/2

Execute a tool.

```elixir
iex> mcp_exec("system.health", %{})

Executing: system.health
Args: %{}

✓ Success
Execution Time: 42ms
Execution ID: exec_abc123

Result:
%{
  status: "healthy",
  uptime_seconds: 3600,
  memory_usage_mb: 256.5
}
```

#### mcp_exec_dry/2

Dry run tool execution (show execution plan).

```elixir
iex> mcp_exec_dry("blackboard.post", %{topic: "test", content: %{msg: "hello"}})

Dry Run: blackboard.post
Args: %{topic: "test", content: %{msg: "hello"}}

Execution Plan:
%{
  tool: "blackboard.post",
  description: "Post message to blackboard topic",
  category: "blackboard",
  requires_auth: true,
  requires_exec_permission: true,
  estimated_steps: 2,
  estimated_duration_ms: 50,
  args: %{topic: "test", content: %{msg: "hello"}}
}
```

#### mcp_reset_rate_limit/1

Reset rate limit for a specific identifier.

```elixir
iex> mcp_reset_rate_limit("user:admin")
✓ Rate limit reset for: user:admin
```

#### mcp_rate_stats/0

Show rate limiter statistics.

```elixir
iex> mcp_rate_stats()

Rate Limiter Statistics
%{
  total_identifiers: 15,
  total_requests_tracked: 1834,
  window_ms: 60000,
  max_requests: 120
}
```

#### mcp_help/0

Show quick reference for available helpers.

```elixir
iex> mcp_help()

MCP IEx Helpers

Configuration & Info:
  mcp_info()              - Show MCP configuration
  mcp_manifest()          - Display system manifest
  mcp_help()              - Show this help

State & Monitoring:
  mcp_state()             - Get all runtime state
  mcp_state(:system)      - Get specific scope state
  mcp_rate_stats()        - Rate limiter statistics

Tools:
  mcp_tools()             - List all available tools
  mcp_tool("name")        - Get tool details

Execution:
  mcp_exec("tool", args)  - Execute a tool
  mcp_exec_dry("tool", args) - Dry run (show plan)

Utilities:
  mcp_reset_rate_limit(id) - Reset rate limit

Examples:
  mcp_state(:system)
  mcp_exec("system.health", %{})
  mcp_exec_dry("blackboard.list", %{limit: 10})
```

## Security Best Practices

### 1. Token Management

- ✅ **DO**: Generate strong tokens (≥64 bytes)
- ✅ **DO**: Rotate tokens regularly (monthly)
- ✅ **DO**: Store tokens securely (environment variables, secrets manager)
- ✅ **DO**: Use different tokens for different environments
- ❌ **DON'T**: Commit tokens to version control
- ❌ **DON'T**: Share tokens between users
- ❌ **DON'T**: Log tokens in application logs

```bash
# Generate secure token
mix phx.gen.secret 64

# Store in environment
export MCP_API_TOKEN="$(mix phx.gen.secret 64)"
```

### 2. Feature Flags

Always use feature flags for production deployments:

```elixir
# Disable MCP in production until ready
config :prismatic, :mcp,
  enabled: System.get_env("MCP_ENABLED") == "true",
  require_auth: true
```

### 3. Rate Limiting

Configure appropriate rate limits for your use case:

```elixir
# Production settings
config :prismatic, :mcp,
  rate_limit: %{
    window_ms: 60_000,    # 1 minute
    max: 100              # Conservative limit
  }

# Development settings
config :prismatic, :mcp,
  rate_limit: %{
    window_ms: 60_000,
    max: 1000             # Higher limit for testing
  }
```

### 4. Network Security

- ✅ Use HTTPS in production
- ✅ Restrict access to trusted IPs via firewall
- ✅ Use VPN for remote access
- ✅ Monitor for suspicious activity

### 5. Audit Logging

Enable comprehensive audit logging:

```elixir
# All MCP operations are automatically logged via Audit module
# Review logs regularly for suspicious activity

# Example: Search for failed auth attempts
grep "unauthorized" logs/production.log | tail -n 100
```

### 6. Least Privilege

Grant minimum necessary permissions:

```elixir
# Read-only users
%{user: "monitor@example.com", roles: ["mcp.read"]}

# Execution users (only when necessary)
%{user: "automation@example.com", roles: ["mcp.exec"]}

# Admin users (minimal number)
%{user: "admin@example.com", roles: ["mcp.admin"]}
```

### 7. Tool Whitelisting

Only whitelist tools that are necessary:

```elixir
# apps/prismatic/lib/prismatic/mcp/exec.ex
@whitelisted_tools [
  "system.health",
  "system.metrics",
  "blackboard.list",
  # DO NOT whitelist dangerous tools in production
  # "exec.run"  # Arbitrary code execution - DANGEROUS!
]
```

## Troubleshooting

### Common Issues

#### 1. HTTP 401 Unauthorized

**Symptoms**:
```json
{
  "error": {
    "type": "unauthorized",
    "message": "Missing or invalid Bearer token"
  }
}
```

**Solutions**:
- ✅ Verify token is present in Authorization header
- ✅ Check token format: `Bearer <token>`
- ✅ Verify token matches configured MCP tokens
- ✅ Check for typos in token

#### 2. HTTP 403 Forbidden

**Symptoms**:
```json
{
  "error": {
    "type": "forbidden",
    "message": "Insufficient permissions for this operation",
    "details": {
      "required_permission": "mcp.exec"
    }
  }
}
```

**Solutions**:
- ✅ Verify user has required permission (mcp.exec for exec endpoint)
- ✅ Check user roles configuration
- ✅ Verify user info contains correct roles array

#### 3. HTTP 429 Rate Limit Exceeded

**Symptoms**:
```json
{
  "error": {
    "type": "rate_limit_exceeded",
    "message": "Rate limit exceeded. Please retry after 45 seconds."
  }
}
```

**Solutions**:
- ✅ Wait for retry_after_ms duration
- ✅ Implement exponential backoff in client
- ✅ Reduce request frequency
- ✅ Reset rate limit for development: `mcp_reset_rate_limit("user:email")`

#### 4. HTTP 503 Concurrency Limit

**Symptoms**:
```json
{
  "error": {
    "type": "concurrency_limit",
    "message": "Maximum concurrent executions reached"
  }
}
```

**Solutions**:
- ✅ Wait for current executions to complete
- ✅ Implement queue in client
- ✅ Increase max_exec_concurrency if necessary
- ✅ Check for stuck executions in logs

#### 5. Tool Not Found

**Symptoms**:
```json
{
  "error": {
    "type": "invalid_tool",
    "message": "Tool not found or not whitelisted"
  }
}
```

**Solutions**:
- ✅ Verify tool name is correct (case-sensitive)
- ✅ Check tool is in whitelist: `mcp_tools()`
- ✅ Verify tool exists in Tools registry

#### 6. SSE Connection Drops

**Symptoms**:
- EventSource error events
- No heartbeat received for >30 seconds

**Solutions**:
- ✅ Check network connectivity
- ✅ Verify authentication token hasn't expired
- ✅ Check server logs for errors
- ✅ Implement automatic reconnection with Last-Event-ID

#### 7. Feature Disabled

**Symptoms**:
```json
{
  "error": {
    "type": "feature_disabled",
    "message": "MCP endpoints are currently disabled"
  }
}
```

**Solutions**:
- ✅ Check configuration: `mcp_info()`
- ✅ Enable MCP: `config :prismatic, :mcp, enabled: true`
- ✅ Restart application after config change

### Debugging Commands

```bash
# Check MCP configuration
mix mcp.info

# Test system health
curl http://localhost:4000/api/mcp/describe

# Check rate limiter status
iex> mcp_rate_stats()

# View recent audit logs
tail -f logs/development.log | grep MCP

# Test authentication
curl -H "Authorization: Bearer $TOKEN" \
  http://localhost:4000/api/mcp/state

# Test tool execution
mix mcp.exec system.health
```

## Examples

### Complete Workflow Example

```bash
# 1. Enable MCP
export MCP_ENABLED=true

# 2. Generate API token
export MCP_TOKEN="$(mix phx.gen.secret 64)"

# 3. Start application
mix phx.server

# 4. Check system manifest (no auth)
curl http://localhost:4000/api/mcp/describe | jq .

# 5. Get runtime state (with auth)
curl -H "Authorization: Bearer $MCP_TOKEN" \
  http://localhost:4000/api/mcp/state | jq .

# 6. List available tools
curl -H "Authorization: Bearer $MCP_TOKEN" \
  http://localhost:4000/api/mcp/tools | jq '.tools[].name'

# 7. Execute system health check
curl -X POST http://localhost:4000/api/mcp/exec \
  -H "Authorization: Bearer $MCP_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"tool":"system.health","args":{}}' | jq .

# 8. Subscribe to events (in background)
curl -H "Authorization: Bearer $MCP_TOKEN" \
  -H "Accept: text/event-stream" \
  http://localhost:4000/api/mcp/events &

# 9. Trigger event by executing tool
mix mcp.exec blackboard.post --args '{"topic":"alerts","content":{"level":"info","message":"Test"}}'

# 10. Check rate limiter stats
iex -S mix
iex> import Prismatic.MCP.IExHelpers
iex> mcp_rate_stats()
```

### Client Integration Example (JavaScript)

```javascript
class MCPClient {
  constructor(baseURL, token) {
    this.baseURL = baseURL;
    this.token = token;
    this.headers = {
      'Authorization': `Bearer ${token}`,
      'Content-Type': 'application/json'
    };
  }

  async getManifest() {
    const response = await fetch(`${this.baseURL}/mcp/describe`);
    return response.json();
  }

  async getState(scope = 'all', detail = 'normal') {
    const url = `${this.baseURL}/mcp/state?scope=${scope}&detail=${detail}`;
    const response = await fetch(url, { headers: this.headers });
    return response.json();
  }

  async getTools(category = null) {
    const url = category
      ? `${this.baseURL}/mcp/tools?category=${category}`
      : `${this.baseURL}/mcp/tools`;
    const response = await fetch(url, { headers: this.headers });
    return response.json();
  }

  async executeTool(tool, args, dryRun = false) {
    const response = await fetch(`${this.baseURL}/mcp/exec`, {
      method: 'POST',
      headers: this.headers,
      body: JSON.stringify({ tool, args, dry_run: dryRun })
    });

    if (!response.ok) {
      const error = await response.json();
      throw new Error(error.error.message);
    }

    return response.json();
  }

  subscribeToEvents(filter = 'all', handlers = {}) {
    const url = `${this.baseURL}/mcp/events?filter=${filter}`;
    const eventSource = new EventSource(url, {
      headers: { 'Authorization': `Bearer ${this.token}` }
    });

    eventSource.addEventListener('connected', (e) => {
      const data = JSON.parse(e.data);
      handlers.onConnected?.(data);
    });

    eventSource.addEventListener('mcp.exec.start', (e) => {
      const data = JSON.parse(e.data);
      handlers.onExecStart?.(data);
    });

    eventSource.addEventListener('mcp.exec.stop', (e) => {
      const data = JSON.parse(e.data);
      handlers.onExecStop?.(data);
    });

    eventSource.addEventListener('heartbeat', (e) => {
      const data = JSON.parse(e.data);
      handlers.onHeartbeat?.(data);
    });

    eventSource.onerror = (error) => {
      handlers.onError?.(error);
    };

    return eventSource;
  }
}

// Usage
const client = new MCPClient('http://localhost:4000/api', process.env.MCP_TOKEN);

// Get manifest
const manifest = await client.getManifest();
console.log('Platform:', manifest.platform);

// Get system state
const state = await client.getState('system', 'verbose');
console.log('System status:', state.system.status);

// Execute tool
const result = await client.executeTool('system.health', {});
console.log('Health:', result.data.status);

// Subscribe to events
const eventSource = client.subscribeToEvents('exec', {
  onConnected: (data) => console.log('Connected'),
  onExecStart: (data) => console.log('Execution started:', data.tool),
  onExecStop: (data) => console.log('Execution completed:', data.duration_ms, 'ms'),
  onError: (error) => console.error('SSE error:', error)
});

// Cleanup
// eventSource.close();
```

---

**For more information**:
- OpenAPI Schema: `apps/prismatic/priv/openapi/mcp_api.yaml`
- Source Code: `apps/prismatic/lib/prismatic/mcp/`
- Tests: `apps/prismatic/test/prismatic/mcp/`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
