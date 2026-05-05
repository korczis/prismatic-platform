# CLAUDE.md - prismatic_mcp

**Version**: 1.0.0
**Last Updated**: 2025-12-16
**App Statistics**: 47 modules | ~18,244 LOC | 28 test files | Production-grade MCP Gateway

---

## Application Overview

`prismatic_mcp` is a **production-grade Model Context Protocol (MCP) Gateway** implementation enabling sophisticated coordination between multiple Claude Code instances and agents. It provides distributed agent coordination, fault tolerance, health monitoring, caching, and comprehensive telemetry.

## Build Dir Isolation (canonical Elixir/Phoenix pattern)

`mix mcp.stdio` runs **continuously per Claude Code session**, sharing the same Mix umbrella as `mix phx.server`. Without isolation, both compete for `_build/dev/`'s build lock, and `Phoenix.CodeReloader` (which calls `GenServer.call(__MODULE__, {:reload!, ...}, :infinity)` on every HTTP request) blocks indefinitely waiting for the lock that mcp.stdio holds during its own recompiles.

**Canonical fix**: route mcp.stdio's compilation to a **separate build path** via the `MIX_BUILD_PATH` env var, which Mix honors over the `:build_path` keyword in `mix.exs` (Mix.Project.build_path/1 priority: env > config).

**`.mcp.json`** at the repo root sets this:

```json
{
  "mcpServers": {
    "prismatic": {
      "command": "mix",
      "args": ["mcp.stdio"],
      "cwd": "/Users/korczis/dev/prismatic-platform",
      "env": {
        "MIX_ENV": "dev",
        "MIX_BUILD_PATH": "_build/dev_mcp"
      }
    }
  }
}
```

After updating `.mcp.json`, **restart Claude Code** so it relaunches mcp.stdio with the new env. Verify isolation:

```bash
ls _build/dev_mcp/lib/prismatic_mcp/ebin/   # should populate after first MCP call
lsof _build/dev/.mix_lock 2>/dev/null        # should NOT include mcp.stdio's beam.smp
```

With isolation in place, `code_reloader: true` (canonical Phoenix dev default) is safe — see `config/dev.exs:405`. The previous `PHX_CODE_RELOADER=1` opt-in workaround was a symptom-patch that hid this architectural mistake.

### Key Features

- **Multi-Instance Coordination** - Manage multiple Claude Code instances
- **Fault Tolerance** - Circuit breaker + connection pooling
- **Health Monitoring** - Continuous health checks with degradation detection
- **Intelligent Caching** - TTL-based response caching
- **Comprehensive Telemetry** - Full observability stack
- **Cooperation Protocol** - Deterministic multi-agent handoffs

---

## Architecture

### Layer Architecture

```
┌─────────────────────────────────────────────────────┐
│ Client Layer (High-level API)                       │
│   Prismatic.MCP.Client, Cache, Telemetry            │
├─────────────────────────────────────────────────────┤
│ Worker Pool Layer                                   │
│   Poolboy (10 workers + 5 overflow), Circuit breaker│
├─────────────────────────────────────────────────────┤
│ Discovery Layer                                     │
│   ETS Registry, Health checks, Round-robin routing  │
├─────────────────────────────────────────────────────┤
│ Application Layer                                   │
│   Cache, Context, Capability, Blackboard            │
├─────────────────────────────────────────────────────┤
│ Communication Layer                                 │
│   PubSub, Stream (SSE), Transport (WebSocket)       │
├─────────────────────────────────────────────────────┤
│ MCP Protocol Layer                                  │
│   Server, Router, Schema validation                 │
└─────────────────────────────────────────────────────┘
```

### Module Structure

```
lib/
├── prismatic/mcp/              # Gateway Infrastructure
│   ├── application.ex          # Supervisor
│   ├── server.ex               # JSON-RPC 2.0 endpoint
│   ├── client.ex               # High-level client API
│   ├── client/worker.ex        # Poolboy workers
│   ├── discovery.ex            # Instance registry
│   ├── cache.ex                # Response caching
│   ├── health_checker.ex       # Health monitoring
│   ├── orchestrator.ex         # Leader election
│   ├── router.ex               # Request routing
│   ├── capability.ex           # Feature discovery
│   ├── context.ex              # Shared state
│   ├── blackboard.ex           # ETS shared memory
│   ├── pubsub.ex               # Event broadcasting
│   ├── stream.ex               # SSE streaming
│   ├── telemetry.ex            # Metrics
│   └── tools/                  # MCP Tools
│       ├── blackboard.ex
│       ├── epistemic.ex
│       ├── reload.ex
│       └── seadf.ex
└── prismatic_mcp/              # Client Framework
    ├── client.ex               # Contract-first client
    ├── cooperation.ex          # Multi-agent coordination
    ├── server.ex               # MCP server
    └── cooperation/
        ├── session.ex
        ├── turn_manager.ex
        ├── envelope.ex
        ├── tool_contract.ex
        └── validator.ex
```

---

## Public API

### Client Operations

```elixir
# Execute a tool
{:ok, result} = Prismatic.MCP.Client.execute_tool("search", %{query: "test"})

# List available tools
{:ok, tools} = Prismatic.MCP.Client.list_tools()

# Get server description
{:ok, description} = Prismatic.MCP.Client.describe()
```

### Discovery

```elixir
# Register instance
:ok = Prismatic.MCP.Discovery.register_instance(%{
  id: "claude-1",
  endpoint: "http://localhost:8080",
  capabilities: [:search, :analyze]
})

# Get specific instance
{:ok, instance} = Prismatic.MCP.Discovery.get_instance("claude-1")

# List all instances
instances = Prismatic.MCP.Discovery.list_instances()

# Get next instance (round-robin)
{:ok, instance} = Prismatic.MCP.Discovery.next_instance()
```

### Cache

```elixir
# Get cached result
case Prismatic.MCP.Cache.get_tool_result("claude-1", "search", params) do
  {:ok, result} -> result
  :miss -> # execute and cache
end

# Cache a result
:ok = Prismatic.MCP.Cache.put_tool_result("claude-1", "search", params, result)

# Invalidate instance cache
:ok = Prismatic.MCP.Cache.invalidate_instance("claude-1")

# Get cache statistics
stats = Prismatic.MCP.Cache.stats()
```

### Context (Shared State)

```elixir
# Store value
:ok = Prismatic.MCP.Context.put("session:123", %{user: "test"}, namespace: :session)

# Retrieve value
{:ok, value} = Prismatic.MCP.Context.get("session:123", namespace: :session)

# Update atomically
{:ok, new_value} = Prismatic.MCP.Context.update("session:123", fn v ->
  Map.put(v, :count, v.count + 1)
end)

# List keys in namespace
keys = Prismatic.MCP.Context.list_keys(namespace: :session)
```

### Blackboard (Shared Memory)

```elixir
# Store in frame
:ok = Prismatic.MCP.Blackboard.put("investigation", "results", data)

# Retrieve from frame
{:ok, value} = Prismatic.MCP.Blackboard.get("investigation", "results")

# Query frame
results = Prismatic.MCP.Blackboard.query("investigation", %{type: "finding"})

# Get frame statistics
stats = Prismatic.MCP.Blackboard.frame_stats("investigation")
```

### Capability Registry

```elixir
# Register capability
:ok = Prismatic.MCP.Capability.register("claude-1", %{
  name: "search",
  version: "2.0.0",
  features: [:fuzzy, :regex]
})

# Find instances with capability
instances = Prismatic.MCP.Capability.find_instances("search", version: "~> 2.0")

# Check compatibility
{:ok, :compatible} = Prismatic.MCP.Capability.check_compatibility("claude-1", "claude-2")
```

### Router

```elixir
# Route request with strategy
{:ok, instance} = Prismatic.MCP.Router.route_request(
  strategy: :least_connections,
  capability: "search"
)

# Record request metrics
Prismatic.MCP.Router.record_request_start("claude-1")
Prismatic.MCP.Router.record_request_end("claude-1", :success)
```

### PubSub

```elixir
# Subscribe to events
:ok = Prismatic.MCP.PubSub.subscribe("mcp:health")

# Broadcast event
:ok = Prismatic.MCP.PubSub.broadcast("mcp:health", %{instance: "claude-1", status: :healthy})

# Unsubscribe
:ok = Prismatic.MCP.PubSub.unsubscribe("mcp:health")
```

### Cooperation (Multi-Agent)

```elixir
# Initialize session
{:ok, session_id} = PrismaticMcp.Cooperation.init_session(%{
  agents: ["claude-1", "claude-2"],
  turn_order: :round_robin
})

# Send envelope
:ok = PrismaticMcp.Cooperation.send_envelope(session_id, :handoff, %{
  from: "claude-1",
  to: "claude-2",
  context: %{task: "analysis"}
})

# Receive envelope
{:ok, envelope} = PrismaticMcp.Cooperation.receive_envelope(session_id, :handoff)
```

---

## Configuration

### Application Config

```elixir
# config/config.exs
config :prismatic_mcp,
  # Discovery Service
  health_check_interval: 30_000,      # 30 seconds

  # Connection Pool
  pool_size: 10,
  pool_max_overflow: 5,

  # Circuit Breaker
  circuit_breaker_threshold: 5,
  circuit_breaker_window: 60_000,
  circuit_breaker_refresh: 30_000,

  # Cache TTL
  cache_tool_execution_ttl: 300,      # 5 minutes
  cache_tool_list_ttl: 3600,          # 1 hour
  cache_describe_ttl: 7200,           # 2 hours

  # Blackboard
  max_entries_per_frame: 10_000,
  max_total_entries: 100_000,

  # Context Manager
  default_ttls: %{
    session: 1800,   # 30 minutes
    task: 3600,      # 1 hour
    cache: 300,      # 5 minutes
    config: nil      # no expiration
  }
```

### Supervision Tree

```
Prismatic.MCP.Supervisor (one_for_one)
├── Phoenix.PubSub
├── Prismatic.MCP.Server
├── Prismatic.MCP.Blackboard
├── Prismatic.MCP.ClaudeClient
├── Prismatic.MCP.Cache
├── Prismatic.MCP.Context
├── Prismatic.MCP.Capability
├── Prismatic.MCP.Discovery
├── Prismatic.MCP.HealthChecker
├── PrismaticMcp.Cooperation
└── Poolboy :mcp_connection_pool
```

---

## MCP Tools

### Blackboard Tools (12+ tools)

| Tool | Description |
|------|-------------|
| `blackboard_put` | Store value in frame |
| `blackboard_get` | Retrieve value |
| `blackboard_query` | Query with filters |
| `blackboard_delete` | Remove value |
| `blackboard_list_frames` | List all frames |
| `blackboard_frame_stats` | Get frame statistics |

### Epistemic Tools (5 tools)

| Tool | Description |
|------|-------------|
| `epistemic_assert` | Assert knowledge |
| `epistemic_query` | Query knowledge graph |
| `epistemic_retract` | Retract assertion |
| `epistemic_reason` | Apply reasoning |
| `epistemic_explain` | Generate explanation |

### SEADF Tools (8 tools)

| Tool | Description |
|------|-------------|
| `seadf_status` | Get framework status |
| `seadf_evolve` | Trigger evolution |
| `seadf_heal` | Heal subsystem |
| `seadf_scan` | Scan for improvements |
| `seadf_report` | Generate report |

### Reload Tools (5 tools)

| Tool | Description |
|------|-------------|
| `reload_agents` | Hot-reload agents |
| `reload_commands` | Hot-reload commands |
| `reload_all` | Full ecosystem reload |
| `reload_status` | Check reload status |
| `reload_validate` | Validate before reload |

---

## Routing Strategies

### Available Strategies

| Strategy | Description | Use Case |
|----------|-------------|----------|
| `round_robin` | Even distribution | Default |
| `least_connections` | Route to least busy | Load balancing |
| `weighted` | Weight-based distribution | Capacity differences |
| `capability_based` | Route by capability | Feature requirements |
| `health_aware` | Prefer healthy instances | Reliability |

### Usage

```elixir
# Configure default strategy
config :prismatic_mcp, :router,
  default_strategy: :health_aware

# Per-request strategy
Prismatic.MCP.Router.route_request(strategy: :capability_based, capability: "search")
```

---

## Telemetry Events

### Event Patterns

```elixir
# Client events
[:mcp, :client, :execute_tool, :start | :stop | :exception]
[:mcp, :client, :list_tools, :start | :stop]
[:mcp, :client, :describe, :start | :stop]

# Worker events
[:mcp, :worker, :circuit_breaker, :open | :closed]
[:mcp, :worker, :request, :success | :failure]

# Discovery events
[:mcp, :discovery, :health_check, :success | :failure]
[:mcp, :discovery, :instance_registered]

# Cache events
[:mcp, :cache, :hit | :miss | :put | :invalidate]
```

### Metrics

```elixir
# Attach handler
:telemetry.attach(
  "mcp-metrics",
  [:mcp, :client, :execute_tool, :stop],
  fn _event, measurements, metadata, _config ->
    Logger.info("Tool #{metadata.tool} took #{measurements.duration}ms")
  end,
  nil
)
```

---

## Performance Characteristics

### Targets

| Metric | Target |
|--------|--------|
| Throughput | 100+ req/s |
| Latency | <200ms avg |
| Cache Hit Ratio | 70-80% |
| Circuit Breaker | <100ms fail-fast |
| Health Check | 5s timeout |
| Blackboard | >10k ops/sec |

### Optimization Tips

1. **Use caching** for repeated tool calls
2. **Configure appropriate pool size** for your workload
3. **Enable health-aware routing** for reliability
4. **Use blackboard** for cross-agent state sharing
5. **Monitor circuit breaker** status

---

## Testing

### Test Structure

```
test/prismatic/mcp/
├── blackboard_test.exs
├── cache_test.exs
├── discovery_test.exs
├── client_test.exs
├── context_test.exs
├── capability_test.exs
├── pubsub_test.exs
├── router_test.exs
├── orchestrator_test.exs
├── telemetry_test.exs
├── tools/
│   ├── blackboard_test.exs
│   └── epistemic_test.exs
└── integration/
    └── mcp_gateway_integration_test.exs
```

### Running Tests

```bash
# All tests
mix test apps/prismatic_mcp/test

# Specific module
mix test test/prismatic/mcp/blackboard_test.exs

# With coverage
mix test --cover
```

---

## Dependencies

### Umbrella Dependencies

- `prismatic_core` - Shared utilities
- `prismatic_kernel` - Kernel abstractions

### External Dependencies

- `jason` (~> 1.4) - JSON parsing
- `req` (~> 0.5) - HTTP client
- `poolboy` (~> 1.5) - Connection pooling
- `fuse` (~> 2.5) - Circuit breaker
- `websock` (~> 0.5) - WebSocket support
- `ex_json_schema` (~> 0.10) - Schema validation
- `telemetry` (~> 1.2) - Metrics
- `gen_state_machine` (~> 3.0) - State machines

---

## Common Patterns

### Implementing Custom Tool

```elixir
defmodule MyTools do
  @moduledoc "Custom MCP tools"

  def my_tool_spec do
    %{
      name: "my_tool",
      description: "Does something useful",
      parameters: %{
        type: "object",
        properties: %{
          input: %{type: "string"}
        },
        required: ["input"]
      }
    }
  end

  def execute_my_tool(params) do
    # Implementation
    {:ok, %{result: "processed #{params["input"]}"}}
  end
end
```

### Adding Health Check

```elixir
# Subscribe to health events
Prismatic.MCP.PubSub.subscribe("mcp:health")

receive do
  {:mcp_event, "mcp:health", %{instance: id, status: :unhealthy}} ->
    Logger.warn("Instance #{id} became unhealthy")
end
```

---

## Troubleshooting

### Common Issues

**No instances available**
```elixir
# Check registered instances
Prismatic.MCP.Discovery.list_instances()

# Check health status
Prismatic.MCP.Discovery.list_instances()
|> Enum.map(& {&1.id, &1.health_status})
```

**Circuit breaker open**
```elixir
# Check fuse status
:fuse.ask(:mcp_circuit_breaker, :sync)
```

**Cache not working**
```elixir
# Check cache stats
Prismatic.MCP.Cache.stats()
```

---

## Related Documentation

- [IR/PVM Pipeline](../prismatic_ir_pvm/CLAUDE.md)
- [Storage Layer](../prismatic_storage/CLAUDE.md)
- [Agent System](../prismatic_agents/CLAUDE.md)
- [MCP Protocol Specification](https://modelcontextprotocol.io)

---

*Documentation generated for Prismatic Platform MCP Gateway.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
