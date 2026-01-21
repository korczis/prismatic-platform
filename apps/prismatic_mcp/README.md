# Prismatic MCP Gateway

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

**Production-ready Model Context Protocol (MCP) Gateway with fault tolerance, health checks, circuit breakers, caching, and comprehensive telemetry.**

## 📑 Navigation

- **[← Apps Overview](../README.md)** - All applications
- **[← Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Overview

The Prismatic MCP Gateway provides a robust, scalable infrastructure for coordinating multiple Claude Code instances through the Model Context Protocol. It enables distributed development, parallel testing, and collaborative coding across multiple AI agents.

## Features

### Phase 1: Core Gateway (✅ Complete)
- **JSON-RPC 2.0 Server** - Full MCP protocol implementation
- **Discovery Service** - ETS-backed instance registry with round-robin routing
- **Connection Pooling** - Poolboy-managed HTTP workers (10 workers, 5 overflow)
- **Tool Registry** - Dynamic tool registration and execution
- **WebSocket Support** - Real-time bidirectional communication

### Phase 2: Fault Tolerance & Observability (✅ Complete)
- **Health Checks** - Async HTTP probing every 30 seconds
- **Circuit Breaker** - Fuse integration (5 failures in 60s = 30s open circuit)
- **Response Caching** - ETS-backed with TTL (5min/1h/2h)
- **Telemetry** - Comprehensive metrics across all layers
- **LiveDashboard** - Real-time monitoring with Chart.js integration
- **Test Coverage** - 60+ tests with 100% coverage for critical paths

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                     MCP Gateway                              │
├─────────────────────────────────────────────────────────────┤
│  Client Layer                                                │
│  ├── Prismatic.MCP.Client (High-level API)                  │
│  ├── Cache Integration (5min/1h/2h TTL)                     │
│  └── Telemetry Events                                        │
├─────────────────────────────────────────────────────────────┤
│  Worker Pool Layer                                           │
│  ├── Poolboy (10 workers + 5 overflow)                      │
│  ├── Prismatic.MCP.Client.Worker (HTTP client)              │
│  ├── Fuse Circuit Breaker (per-worker)                      │
│  └── Retry Logic (3 attempts, exponential backoff)          │
├─────────────────────────────────────────────────────────────┤
│  Discovery Layer                                             │
│  ├── Prismatic.MCP.Discovery (GenServer + ETS)              │
│  ├── Round-robin Instance Selection                         │
│  ├── Health Check Probing (30s interval)                    │
│  └── Automatic Instance Filtering (online only)             │
├─────────────────────────────────────────────────────────────┤
│  Cache Layer                                                 │
│  ├── Prismatic.MCP.Cache (ETS + GenServer)                  │
│  ├── TTL-based Expiration                                   │
│  ├── Automatic Cleanup (60s interval)                       │
│  └── Per-instance Invalidation                              │
├─────────────────────────────────────────────────────────────┤
│  Telemetry Layer                                             │
│  ├── Prismatic.MCP.Telemetry (Event Handlers)               │
│  ├── :persistent_term Storage                               │
│  ├── Rolling Window Duration Tracking (last 100)            │
│  └── Metrics Snapshot API                                   │
└─────────────────────────────────────────────────────────────┘
```

## Installation

Add `prismatic_mcp` to your dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:prismatic_mcp, in_umbrella: true}
  ]
end
```

## Configuration

```elixir
# config/config.exs
config :prismatic_mcp,
  # Discovery Service
  health_check_interval: 30_000,  # 30 seconds

  # Connection Pool
  pool_size: 10,
  pool_max_overflow: 5,

  # Circuit Breaker
  circuit_breaker_threshold: 5,      # failures
  circuit_breaker_window: 60_000,    # 60 seconds
  circuit_breaker_refresh: 30_000,   # 30 seconds

  # Cache TTL
  cache_tool_execution_ttl: 300,     # 5 minutes
  cache_tool_list_ttl: 3600,         # 1 hour
  cache_describe_ttl: 7200           # 2 hours
```

## Usage

### Basic Client Operations

```elixir
alias Prismatic.MCP.Client

# Execute a tool on any available instance
{:ok, result} = Client.execute_tool("echo", %{message: "Hello"})

# Execute on specific instance
{:ok, result} = Client.execute_tool("echo", %{message: "Hello"},
  instance_id: "instance-1")

# List available tools (cached for 1 hour)
{:ok, tools} = Client.list_tools()

# Get server capabilities (cached for 2 hours)
{:ok, description} = Client.describe()

# Disable caching for specific request
{:ok, result} = Client.execute_tool("echo", %{message: "Hello"},
  cache: false)
```

### Instance Discovery

```elixir
alias Prismatic.MCP.Discovery

# Register a new MCP instance
{:ok, instance_id} = Discovery.register_instance(%{
  id: "instance-1",
  url: "http://localhost:5000/mcp",
  capabilities: ["tools", "resources"],
  metadata: %{region: "us-west", environment: "production"}
})

# Get instance by ID
{:ok, instance} = Discovery.get_instance("instance-1")

# List all registered instances
instances = Discovery.list_instances()

# Get next available instance (round-robin, online only)
{:ok, instance} = Discovery.next_instance()
```

### Health Checks

Health checks run automatically every 30 seconds:

- HTTP GET request with 5-second timeout
- Success (200-299) → instance marked `:online`, failure counter reset
- Failure → instance marked `:offline`, failure counter incremented
- Offline instances automatically excluded from routing

```elixir
# Health check results are automatically processed
# Manual trigger for testing:
send(Prismatic.MCP.Discovery, {:health_check_result, instance_id, :ok})
send(Prismatic.MCP.Discovery, {:health_check_result, instance_id, {:error, "timeout"}})
```

### Circuit Breaker

Each worker has an independent Fuse circuit breaker:

- **Threshold**: 5 failures within 60 seconds
- **Open Duration**: 30 seconds
- **Behavior**: Fail-fast when open (< 100ms vs normal timeout)

```elixir
# Circuit breaker operates automatically
# When circuit opens, requests return immediately:
{:error, :circuit_open, "Circuit breaker is open, instance unavailable"}
```

### Caching

ETS-backed caching with automatic TTL expiration:

```elixir
alias Prismatic.MCP.Cache

# Cache is integrated into client operations automatically
# Manual cache operations:

# Get cached tool result
case Cache.get_tool_result(instance_id, "echo", %{message: "Hello"}) do
  {:ok, cached_result} -> cached_result
  :miss -> # fetch fresh data
end

# Invalidate all cache entries for an instance
Cache.invalidate_instance(instance_id)

# Clear entire cache
Cache.clear_all()

# Get cache statistics
stats = Cache.stats()
# => %{hits: 150, misses: 50, puts: 50, invalidations: 2, size: 45}
```

### Telemetry

Comprehensive metrics across all layers:

```elixir
alias Prismatic.MCP.Telemetry

# Get metrics snapshot
metrics = Telemetry.metrics()

# Example structure:
# %{
#   client: %{
#     execute_tool: %{total: 100, success: 95, error: 5, avg_duration_ms: 125.5},
#     list_tools: %{total: 20, success: 20, error: 0, avg_duration_ms: 45.2},
#     describe: %{total: 5, success: 5, error: 0, avg_duration_ms: 30.1}
#   },
#   worker: %{
#     requests: %{total: 125, success: 115, error: 8, circuit_open: 2, avg_duration_ms: 98.7},
#     circuit_breaker: %{success: 115, failure: 8, open: 2}
#   },
#   discovery: %{
#     instances: %{total: 3, registered: 3},
#     health_checks: %{success: 45, failure: 3}
#   },
#   cache: %{
#     hit_ratio: 0.75,
#     hits: 75,
#     misses: 25,
#     by_type: %{
#       tool_execution: %{hits: 50, misses: 10},
#       tool_list: %{hits: 20, misses: 10},
#       description: %{hits: 5, misses: 5}
#     },
#     invalidations: 2,
#     clears: 0
#   },
#   timestamp: ~U[2025-10-11 16:00:00.000000Z]
# }
```

### PubSub Event Broadcasting

Cross-instance event broadcasting with 4 topics:

```elixir
alias Prismatic.MCP.PubSub

# Subscribe to system events (instance registration, health checks)
PubSub.subscribe("mcp:system")

# Subscribe to coordination events (leader election, work distribution)
PubSub.subscribe("mcp:coordination")

# Subscribe to tool execution events
PubSub.subscribe("mcp:tools")

# Subscribe to cache invalidation events
PubSub.subscribe("mcp:cache")

# Broadcast custom events
PubSub.broadcast("mcp:coordination", %{
  type: :leader_elected,
  data: %{leader: "instance-1", term: 5}
})

# Receive events
receive do
  {:mcp_event, event} ->
    IO.inspect(event.type)        # => :leader_elected
    IO.inspect(event.data)        # => %{leader: "instance-1", term: 5}
    IO.inspect(event.timestamp)   # => ~U[2025-10-11 16:30:00Z]
    IO.inspect(event.source_instance)  # => "mcp-gateway-abc123"
end
```

### SSE Streaming

Real-time event streaming to web clients:

```javascript
// JavaScript client
const eventSource = new EventSource('/mcp/stream/mcp:system');

eventSource.addEventListener('instance_registered', (event) => {
  const data = JSON.parse(event.data);
  console.log('New instance:', data.data.instance_id);
});

eventSource.addEventListener('health_check', (event) => {
  const data = JSON.parse(event.data);
  console.log('Health check:', data.data.status);
});

// Close when done
eventSource.close();
```

Stream all events from all topics:

```javascript
const eventSource = new EventSource('/mcp/stream/all');

eventSource.onmessage = (event) => {
  const data = JSON.parse(event.data);
  console.log('Event:', data.type, data);
};
```

### Context Manager (Shared State)

Cross-instance shared state storage with TTL management:

```elixir
alias Prismatic.MCP.Context

# Store session data (default 30min TTL)
Context.put("session:user123", %{user_id: 123, role: :admin}, namespace: "session")

# Store task state (default 1h TTL)
Context.put("task:abc", %{status: :running, progress: 0.5}, namespace: "task")

# Store config (no expiration)
Context.put("app:version", "1.0.0", namespace: "config")

# Retrieve values
{:ok, session} = Context.get("session:user123", namespace: "session")

# Atomic updates (e.g., counter)
Context.update("counter", fn
  nil -> 1
  count -> count + 1
end)

# List all keys in namespace
keys = Context.list_keys(namespace: "session")

# Get statistics
stats = Context.stats()
# => %{
#   total_entries: 42,
#   by_namespace: %{session: 10, task: 5, cache: 25, config: 2},
#   expired_entries: 3
# }

# Clear namespace
Context.clear(namespace: "session")
```

**Namespaces and Default TTLs**:
- `session` - 30 minutes
- `task` - 1 hour
- `cache` - 5 minutes
- `config` - no expiration

Custom TTL: `Context.put("key", "value", ttl: 600)`  # 10 minutes

### Capability Registry (Feature Discovery)

Dynamic capability discovery and version compatibility:

```elixir
alias Prismatic.MCP.Capability

# Register instance capabilities
Capability.register("instance-1", %{
  name: "tools",
  version: "1.2.3",
  features: ["execute", "list", "describe"],
  requirements: %{"mcp-core" => "~> 1.0"}
})

# Find instances supporting a capability
instances = Capability.find_instances("tools")
# => ["instance-1", "instance-2", "instance-3"]

# Find with version constraint
instances = Capability.find_instances("tools", version: "~> 1.0")
# => ["instance-1", "instance-2"]  # Only 1.x versions

# Find with required features
instances = Capability.find_instances("tools",
  version: ">= 1.2.0",
  features: ["execute", "list", "describe"]
)

# Check compatibility between instances
case Capability.check_compatibility("instance-1", "instance-2") do
  {:ok, compatible_caps} ->
    IO.puts("Compatible: #{inspect(compatible_caps)}")
  {:error, incompatible} ->
    IO.puts("Incompatible: #{inspect(incompatible)}")
end

# List all capabilities
all_caps = Capability.list_all()
# => %{
#   "instance-1" => [%{name: "tools", version: "1.2.3", ...}],
#   "instance-2" => [%{name: "resources", version: "2.0.0", ...}]
# }
```

**Version Constraints**:
- `"~> 1.2"` - Compatible with 1.2.x (>= 1.2.0 and < 1.3.0)
- `">= 1.0.0"` - Greater than or equal to 1.0.0
- `"> 1.0.0"` - Strictly greater than 1.0.0
- `"1.2.3"` - Exact version match

**Compatibility Rules**:
- Two versions are compatible if they share the same major version
- Instances can negotiate features based on supported capabilities

### LiveDashboard Integration

Access real-time monitoring at `http://localhost:4000/mcp` (Performance tab):

- **Client Metrics** - Tool execution, list tools, describe operations
- **Worker Metrics** - HTTP requests, circuit breaker status
- **Cache Metrics** - Hit ratio, by-type breakdown
- **Discovery Metrics** - Instance health, registration count

## Telemetry Events

Subscribe to telemetry events for custom monitoring:

```elixir
# Client events
:telemetry.attach("my-handler", [:mcp, :client, :execute_tool, :stop],
  fn _name, measurements, metadata, _config ->
    # measurements: %{duration: native_time}
    # metadata: %{tool_name: string, result: :success | :error, cached: boolean}
  end, nil)

# Worker events
:telemetry.attach("my-handler", [:mcp, :worker, :circuit_breaker, :open],
  fn _name, _measurements, metadata, _config ->
    # metadata: %{fuse: atom, url: string}
  end, nil)

# Discovery events
:telemetry.attach("my-handler", [:mcp, :discovery, :health_check, :failure],
  fn _name, _measurements, metadata, _config ->
    # metadata: %{instance_id: string, status: :offline, reason: string}
  end, nil)

# Cache events
:telemetry.attach("my-handler", [:mcp, :cache, :hit],
  fn _name, _measurements, metadata, _config ->
    # metadata: %{type: :tool_execution | :tool_list | :description}
  end, nil)
```

## Testing

Run the comprehensive test suite:

```bash
# All tests (60+ tests)
mix test

# Specific test files
mix test test/prismatic/mcp/discovery_test.exs
mix test test/prismatic/mcp/client/worker_test.exs
mix test test/prismatic/mcp/telemetry_test.exs

# Exclude integration tests (require internet)
mix test --exclude integration

# With coverage
mix test --cover
```

## Performance

Phase 2 targets (verified through testing):

- **Throughput**: 100+ requests/second
- **Latency**: < 200ms average (excluding external MCP server time)
- **Cache Hit Ratio**: 70-80% for typical workloads
- **Circuit Breaker**: Fail-fast < 100ms when open
- **Health Check**: 5-second timeout, 30-second interval

## Roadmap

### Phase 3: PubSub Bridge (✅ Complete)
- **Event Broadcasting** - Phoenix.PubSub integration with 4 topics
- **Topic Management** - System, coordination, tools, and cache topics
- **SSE Streaming** - Real-time event streaming to web clients
- **Auto-Integration** - Discovery, health checks, cache invalidation
- **Test Coverage** - 33 tests (24 PubSub + 9 streaming)

### Phase 4: Context Manager (✅ Complete)
- **Shared State Storage** - ETS-backed cross-instance state management
- **TTL Management** - Namespace-based automatic expiration
- **Atomic Operations** - Thread-safe updates with conflict resolution
- **4 Namespaces** - Session (30min), Task (1h), Cache (5min), Config (no TTL)
- **Test Coverage** - 37 tests (storage, TTL, atomic operations, cleanup)

### Phase 5: Capability Registry (✅ Complete)
- **Feature Discovery** - Dynamic capability registration and querying
- **Semantic Versioning** - Full semver support (major.minor.patch)
- **Version Constraints** - ~>, >=, >, exact match support
- **Compatibility Checking** - Cross-instance version validation
- **Feature Matching** - Query by required features
- **Test Coverage** - 35 tests (registration, discovery, compatibility, versioning)

### Phase 6: Router + Orchestrator (Planned)
- Leader election
- Worker coordination
- Load balancing strategies

### Phase 7: UI LiveViews (Planned)
- Instance management dashboard
- Real-time coordination monitoring
- Manual intervention tools

### Phase 8: Testing & Documentation (Planned)
- 7-instance synchronization tests
- Integration test suite
- Deployment documentation

## AIAD Integration

This application is the **MCP communication backbone** for the AIAD ecosystem, enabling coordination between multiple Claude Code instances and AI agents.

### Related Agents

| Agent | Purpose | Authority |
|-------|---------|-----------|
| **mcp-coordinator** | MCP instance orchestration | Strategic |
| **discovery-specialist** | Instance discovery and routing | Tactical |
| **circuit-breaker-guardian** | Fault tolerance management | Specialized |

### Related Commands

| Command | Purpose |
|---------|---------|
| `/connect` | Multi-instance coordination |
| `/orchestrate` | AI-powered task routing |
| `/health` | System health monitoring |

### Doctrine Compliance

This application enforces **NO MERCY, NO DOUBTS** doctrine:
- Circuit breakers fail fast without hesitation
- Health checks run continuously without interruption
- Caching strategies optimize without compromise
- All telemetry must be accurate and complete

---

## Contributing

See the main [CLAUDE.md](../../CLAUDE.md) for development guidelines and architectural principles.

## License

Part of the Prismatic Platform project.
