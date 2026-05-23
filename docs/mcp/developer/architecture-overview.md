# MCP Architecture Overview - Complete System Design

**Version**: 2.0.0  
**Last Updated**: 2026-05-23  
**Coverage**: Foundation, Legacy, and Claude Infrastructure Systems  

---

## System Overview

The Prismatic Platform MCP implementation is a multi-layered, production-grade Model Context Protocol system designed to expose the complete platform capabilities through standardized tooling. The architecture supports multiple transport mechanisms, sophisticated caching, intelligent routing, and fault-tolerant operations.

**Key Design Principles**:
- 🏗️ **Layered Architecture** - Clean separation between protocol, business logic, and transport
- 🔄 **Multi-Transport Support** - HTTP, stdio, WebSocket, and JSON-RPC 2.0
- ⚡ **Performance First** - Intelligent caching, connection pooling, circuit breakers
- 🛡️ **Security by Design** - Authentication, authorization, audit logging
- 🔍 **Observability** - Comprehensive telemetry and monitoring
- 🤝 **Coordination Ready** - Multi-instance coordination and state sharing

---

## High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                    Client Layer                                 │
│  ┌─────────────┐ ┌─────────────┐ ┌─────────────┐ ┌─────────────┐ │
│  │ Claude Code │ │ Web Client  │ │ JSON-RPC    │ │ Direct API  │ │
│  │   (stdio)   │ │   (HTTP)    │ │ (WebSocket) │ │ (Phoenix)   │ │
│  └─────────────┘ └─────────────┘ └─────────────┘ └─────────────┘ │
└─────────────────────────────────────────────────────────────────┘
                               │
┌─────────────────────────────────────────────────────────────────┐
│                   Transport Layer                               │
│  ┌─────────────────┐ ┌──────────────┐ ┌──────────────────────┐   │
│  │ HTTP Gateway    │ │ stdio Server │ │ WebSocket Handler    │   │
│  │ (Phoenix)       │ │ (Elixir)     │ │ (Phoenix Channels)   │   │
│  └─────────────────┘ └──────────────┘ └──────────────────────┘   │
└─────────────────────────────────────────────────────────────────┘
                               │
┌─────────────────────────────────────────────────────────────────┐
│                  Protocol Layer                                 │
│  ┌─────────────────┐ ┌──────────────┐ ┌──────────────────────┐   │
│  │ MCP Router      │ │ Schema       │ │ Request/Response     │   │
│  │ (Coordination)  │ │ Validation   │ │ Serialization        │   │
│  └─────────────────┘ └──────────────┘ └──────────────────────┘   │
└─────────────────────────────────────────────────────────────────┘
                               │
┌─────────────────────────────────────────────────────────────────┐
│                 Tool Execution Layer                            │
│  ┌─────────────────┐ ┌──────────────┐ ┌──────────────────────┐   │
│  │ Foundation 17   │ │ Legacy Tools │ │ Claude Infrastructure│   │
│  │ (Core Platform) │ │ (Gateway)    │ │ (.claude Ecosystem)  │   │
│  └─────────────────┘ └──────────────┘ └──────────────────────┘   │
└─────────────────────────────────────────────────────────────────┘
                               │
┌─────────────────────────────────────────────────────────────────┐
│               Infrastructure Layer                               │
│  ┌─────────────────┐ ┌──────────────┐ ┌──────────────────────┐   │
│  │ Cache (ETS)     │ │ PubSub       │ │ Worker Pools         │   │
│  │ Discovery       │ │ (Phoenix)    │ │ (Poolboy)            │   │
│  │ Health Monitor  │ │ Blackboard   │ │ Circuit Breakers     │   │
│  └─────────────────┘ └──────────────┘ └──────────────────────┘   │
└─────────────────────────────────────────────────────────────────┘
                               │
┌─────────────────────────────────────────────────────────────────┐
│                  Platform Layer                                 │
│  ┌─────────────────┐ ┌──────────────┐ ┌──────────────────────┐   │
│  │ Umbrella Apps   │ │ Elixir/OTP   │ │ External Services    │   │
│  │ (92 Apps)       │ │ (Runtime)    │ │ (ARES, APIs, etc.)   │   │
│  └─────────────────┘ └──────────────┘ └──────────────────────┘   │
└─────────────────────────────────────────────────────────────────┘
```

---

## Layer-by-Layer Design

### 1. Transport Layer

**Responsibility**: Handle multiple communication protocols and client types.

#### HTTP Gateway
- **Technology**: Phoenix HTTP controllers
- **Path**: `/api/mcp/*`  
- **Format**: RESTful JSON API
- **Authentication**: Token-based
- **Rate Limiting**: Per-endpoint and per-client

```elixir
# apps/prismatic_web/lib/prismatic_web/controllers/mcp_controller.ex
defmodule PrismaticWeb.McpController do
  use PrismaticWeb, :controller
  
  def describe(conn, _params) do
    manifest = Prismatic.MCP.Manifest.generate()
    json(conn, manifest)
  end
  
  def exec(conn, %{"tool" => tool, "arguments" => args}) do
    with {:ok, result} <- Prismatic.MCP.Tools.execute(tool, args) do
      json(conn, %{result: result})
    else
      {:error, reason} -> 
        conn |> put_status(400) |> json(%{error: reason})
    end
  end
end
```

#### stdio Server
- **Technology**: Direct Elixir process communication
- **Protocol**: MCP stdio specification
- **Usage**: Claude Code desktop integration
- **Performance**: Direct process pipes, no HTTP overhead

```elixir
# apps/prismatic_mcp/lib/prismatic/mcp/stdio_server.ex
defmodule Prismatic.MCP.StdioServer do
  use GenServer
  
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end
  
  def init(_opts) do
    # Initialize stdio communication
    {:ok, %{requests: %{}, counter: 0}}
  end
  
  def handle_info({:stdin, data}, state) do
    case Jason.decode(data) do
      {:ok, request} -> handle_mcp_request(request, state)
      {:error, _} -> {:noreply, state}
    end
  end
end
```

#### WebSocket Handler  
- **Technology**: Phoenix Channels
- **Protocol**: JSON-RPC 2.0 over WebSocket
- **Features**: Real-time bidirectional communication, event streaming
- **Use Case**: Advanced coordination and real-time updates

### 2. Protocol Layer

**Responsibility**: MCP protocol implementation, request routing, and schema validation.

#### MCP Router
- **Route Resolution**: Tool name to implementation mapping
- **Load Balancing**: Round-robin, health-aware, capability-based
- **Circuit Breaking**: Fail-fast for unhealthy implementations
- **Request Tracing**: Complete request lifecycle tracking

```elixir
# apps/prismatic_mcp/lib/prismatic/mcp/router.ex
defmodule Prismatic.MCP.Router do
  @doc """
  Route MCP tool request to appropriate handler.
  """
  def route_request(tool_name, arguments, opts \\ []) do
    with {:ok, tool_spec} <- get_tool_spec(tool_name),
         {:ok, validated_args} <- validate_arguments(tool_spec, arguments),
         {:ok, result} <- execute_with_circuit_breaker(tool_spec, validated_args, opts) do
      {:ok, result}
    else
      error -> handle_routing_error(error, tool_name)
    end
  end
  
  defp execute_with_circuit_breaker(tool_spec, args, opts) do
    circuit_name = {:mcp_tool, tool_spec.name}
    
    case :fuse.ask(circuit_name, :sync) do
      :ok -> 
        execute_tool(tool_spec, args, opts)
      :blown ->
        {:error, %{type: :circuit_breaker, message: "Tool temporarily unavailable"}}
    end
  end
end
```

#### Schema Validation
- **Input Validation**: JSON Schema validation for all tool parameters
- **Output Validation**: Response format validation
- **Type Safety**: Compile-time schema checking where possible
- **Error Context**: Detailed validation error messages

#### Request/Response Serialization
- **Protocol Compliance**: Full MCP specification adherence
- **Content Types**: JSON, MessagePack support
- **Compression**: Optional gzip compression for large responses
- **Streaming**: Chunked responses for large datasets

### 3. Tool Execution Layer

**Responsibility**: Implementation of all MCP tools across three main categories.

#### Foundation 17 Tools
- **Location**: `apps/prismatic_mcp/lib/prismatic/mcp/foundation.ex`
- **Scope**: Core platform integration for Claude Code
- **Design Pattern**: Pure functions with explicit error handling
- **Performance**: Sub-50ms for most operations

```elixir
# Foundation tool implementation pattern
defmodule Prismatic.MCP.Foundation do
  def platform_describe(_params) do
    app_dirs = umbrella_app_dirs()
    
    {:ok, %{
      name: "Prismatic Platform",
      version: platform_version(),
      umbrella_apps: length(app_dirs),
      foundation_tools: 17,
      uptime_seconds: uptime_seconds()
    }}
  end
  
  def runtime_health(params) do
    verbose = Map.get(params, "verbose", false)
    memory = :erlang.memory()
    
    base_health = %{
      status: "healthy",
      uptime_seconds: uptime_seconds(),
      memory_mb: memory_mb(memory),
      process_count: :erlang.system_info(:process_count)
    }
    
    if verbose do
      {:ok, Map.merge(base_health, verbose_metrics())}
    else
      {:ok, base_health}
    end
  end
end
```

#### Legacy Gateway Tools
- **Location**: `apps/prismatic_mcp/lib/prismatic/mcp/tools/`
- **Scope**: Advanced coordination, state management, reasoning
- **Design Pattern**: GenServer-based stateful services
- **Persistence**: ETS tables with TTL and backup strategies

#### Claude Infrastructure Tools
- **Location**: `apps/prismatic/lib/prismatic/mcp/claude/`
- **Scope**: Deep .claude ecosystem integration
- **Design Pattern**: Cached parsing with semantic matching
- **Intelligence**: AI-powered discovery and routing

### 4. Infrastructure Layer

**Responsibility**: Supporting services for performance, reliability, and observability.

#### Caching System
- **Technology**: ETS tables with TTL expiration
- **Strategy**: Multi-level caching (L1: in-memory, L2: distributed)
- **Invalidation**: Time-based and event-driven
- **Monitoring**: Cache hit ratios and performance metrics

```elixir
# apps/prismatic_mcp/lib/prismatic/mcp/cache.ex
defmodule Prismatic.MCP.Cache do
  @doc """
  Multi-level cache with TTL support.
  """
  def get(cache_name, key) do
    case :ets.lookup(cache_name, key) do
      [{^key, value, expires_at}] ->
        if DateTime.compare(DateTime.utc_now(), expires_at) == :lt do
          {:ok, value}
        else
          :ets.delete(cache_name, key)
          :miss
        end
      [] -> :miss
    end
  end
  
  def put(cache_name, key, value, ttl_seconds) do
    expires_at = DateTime.add(DateTime.utc_now(), ttl_seconds, :second)
    :ets.insert(cache_name, {key, value, expires_at})
    :ok
  end
end
```

#### PubSub System
- **Technology**: Phoenix PubSub with distributed support
- **Topics**: Hierarchical topic structure for efficient filtering
- **Persistence**: Optional message persistence for reliability
- **Patterns**: Event sourcing, CQRS support

#### Worker Pools
- **Technology**: Poolboy for connection management
- **Configuration**: Dynamic pool sizing based on load
- **Health Monitoring**: Worker health checks and replacement
- **Backpressure**: Queue management and overflow handling

#### Circuit Breakers
- **Technology**: Fuse library with custom configuration
- **Strategy**: Fail-fast with exponential backoff
- **Recovery**: Automatic recovery testing
- **Monitoring**: Circuit state tracking and alerting

---

## Data Flow Patterns

### Request Processing Flow

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Client        │────│   Transport     │────│   Router        │
│   Request       │    │   Handler       │    │   (Load Bal.)   │
└─────────────────┘    └─────────────────┘    └─────────────────┘
                                                        │
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Response      │────│   Serializer    │────│   Tool          │
│   Formatting    │    │   (JSON/MsgPck) │    │   Execution     │
└─────────────────┘    └─────────────────┘    └─────────────────┘
                                                        │
                       ┌─────────────────┐    ┌─────────────────┐
                       │   Cache         │────│   Platform      │
                       │   Check/Store   │    │   Integration   │
                       └─────────────────┘    └─────────────────┘
```

### Multi-Instance Coordination Flow

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Instance A    │────│   Blackboard    │────│   Instance B    │
│   (Leader)      │    │   (Shared       │    │   (Worker)      │
└─────────────────┘    │   State)        │    └─────────────────┘
         │              └─────────────────┘              │
         │                        │                      │
         │              ┌─────────────────┐              │
         └──────────────│   PubSub        │──────────────┘
                        │   (Events)      │
                        └─────────────────┘
```

### Tool Discovery and Execution

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Task          │────│   Agent         │────│   Capability    │
│   Description   │    │   Discovery     │    │   Matching      │
└─────────────────┘    └─────────────────┘    └─────────────────┘
                                │                        │
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Execution     │────│   Tool          │────│   Scoring       │
│   Result        │    │   Selection     │    │   Algorithm     │
└─────────────────┘    └─────────────────┘    └─────────────────┘
```

---

## Component Interactions

### Foundation Tools Architecture

```elixir
# Tool specification structure
%ToolSpec{
  name: "platform.describe",
  description: "Platform identity and capabilities",
  handler: &Foundation.platform_describe/1,
  category: :platform,
  read_only?: true,
  timeout_ms: 5_000,
  input_schema: %{...},
  output_schema: %{...}
}

# Execution pipeline
defmodule Prismatic.MCP.Foundation do
  @specs [
    spec_platform_describe(),
    spec_runtime_health(),
    # ... all 17 tools
  ]
  
  def tool_specs, do: Map.new(@specs, &{&1.name, &1})
  
  def execute_tool(tool_name, params) do
    with {:ok, spec} <- get_tool_spec(tool_name),
         {:ok, validated_params} <- validate_params(spec, params),
         {:ok, result} <- apply_handler(spec, validated_params) do
      {:ok, result}
    end
  end
end
```

### Legacy Tools Architecture

```elixir
# Blackboard implementation
defmodule Prismatic.MCP.Blackboard do
  use GenServer
  
  # ETS table per frame for scalability
  def init(_) do
    frames = :ets.new(:blackboard_frames, [:set, :public, :named_table])
    {:ok, %{frames: frames}}
  end
  
  def put(frame, key, value, opts \\ []) do
    table = ensure_frame_table(frame)
    ttl = Keyword.get(opts, :ttl_seconds)
    expires_at = if ttl, do: DateTime.add(DateTime.utc_now(), ttl), else: nil
    
    entry = %{
      value: value,
      created_at: DateTime.utc_now(),
      created_by: get_client_id(),
      expires_at: expires_at
    }
    
    :ets.insert(table, {key, entry})
    broadcast_change(frame, :put, key, value)
    {:ok, entry}
  end
end
```

### Claude Infrastructure Architecture

```elixir
# Agent discovery implementation
defmodule Prismatic.MCP.Claude.Agents do
  @cache_ttl :timer.minutes(5)
  
  def discover(params) do
    task_description = Map.fetch!(params, "task_description")
    max_agents = Map.get(params, "max_agents", 5)
    
    with {:ok, all_agents} <- get_cached_agents(),
         scored_agents <- score_agents(all_agents, task_description),
         top_agents <- Enum.take(scored_agents, max_agents) do
      
      {:ok, %{
        agents: top_agents,
        discovery_strategy: "semantic_capability_hybrid",
        total_evaluated: length(all_agents),
        recommendation_confidence: calculate_confidence(top_agents)
      }}
    end
  end
  
  defp score_agents(agents, task_description) do
    agents
    |> Enum.map(&score_agent(&1, task_description))
    |> Enum.sort_by(& &1.match_score, :desc)
  end
  
  defp score_agent(agent, task_description) do
    # Multi-factor scoring algorithm
    domain_score = calculate_domain_relevance(agent, task_description) * 0.3
    capability_score = calculate_capability_match(agent, task_description) * 0.4
    authority_score = calculate_authority_weight(agent) * 0.1
    classification_score = calculate_classification_fit(agent, task_description) * 0.1
    semantic_score = calculate_semantic_similarity(agent, task_description) * 0.1
    
    total_score = domain_score + capability_score + authority_score + 
                 classification_score + semantic_score
    
    %{agent | match_score: total_score}
  end
end
```

---

## Concurrency & Performance

### OTP Design Patterns

#### Supervision Tree
```
Prismatic.MCP.Supervisor (one_for_one)
├── Phoenix.PubSub.PG2 (PubSub coordination)
├── Prismatic.MCP.Cache (ETS cache management)
├── Prismatic.MCP.Blackboard (Shared state)
├── Prismatic.MCP.StdioServer (Claude Code integration)
├── Prismatic.MCP.HealthMonitor (System monitoring)
└── :poolboy (Worker pool supervision)
    ├── Prismatic.MCP.Workers.Foundation
    ├── Prismatic.MCP.Workers.Legacy
    └── Prismatic.MCP.Workers.Claude
```

#### GenServer Patterns
- **Stateless Workers**: Foundation tools, quick operations
- **Stateful Services**: Blackboard, cache management, coordination
- **Event Handlers**: PubSub subscribers, real-time coordination

#### Performance Characteristics

| Component | Concurrency Model | Performance Target |
|-----------|------------------|-------------------|
| **Foundation Tools** | Stateless parallel | <50ms, 1000+ req/s |
| **Blackboard** | ETS concurrent reads | <5ms read, <10ms write |
| **Agent Discovery** | Cached + parallel scoring | <100ms, 200+ req/s |
| **PubSub Events** | Distributed broadcast | <10ms delivery |
| **HTTP Transport** | Phoenix concurrency | <200ms end-to-end |

### Memory Management

#### ETS Usage Strategy
```elixir
# Tool results cache
:ets.new(:mcp_tool_cache, [
  :set, 
  :public, 
  :named_table,
  {:read_concurrency, true},
  {:write_concurrency, true}
])

# Blackboard frames (dynamic)
:ets.new(:blackboard_frame_session, [
  :set,
  :public,
  {:read_concurrency, true}
])

# Agent metadata cache
:ets.new(:claude_agent_cache, [
  :set,
  :protected,
  :named_table
])
```

#### Memory Footprint Targets

| Cache Type | Target Size | TTL Strategy | Cleanup |
|------------|-------------|--------------|---------|
| **Tool Results** | <50MB | 5min default | LRU eviction |
| **Agent Metadata** | <10MB | 5min refresh | Version-based |
| **Blackboard Frames** | <100MB total | Variable TTL | Automatic expiry |
| **Discovery Cache** | <5MB | 15min | Semantic versioning |

---

## Security Architecture

### Authentication Flow

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Client        │────│   Auth Token    │────│   Validation    │
│   Request       │    │   (JWT/Bearer)  │    │   Middleware    │
└─────────────────┘    └─────────────────┘    └─────────────────┘
                                                        │
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Audit Log     │────│   Authorization │────│   Tool          │
│   Recording     │    │   Check         │    │   Execution     │
└─────────────────┘    └─────────────────┘    └─────────────────┘
```

### Authorization Model

```elixir
# Permission-based access control
defmodule Prismatic.MCP.Auth do
  @type permission :: :read | :write | :execute | :coordinate | :admin
  @type scope :: :tool | :frame | :agent | :system
  
  def authorize_request(client_token, tool_name, operation) do
    with {:ok, client} <- decode_token(client_token),
         {:ok, tool_spec} <- get_tool_spec(tool_name),
         required_permission <- determine_required_permission(tool_spec, operation),
         :ok <- check_permission(client, required_permission, tool_spec.scope) do
      {:ok, client}
    else
      error -> {:error, {:unauthorized, error}}
    end
  end
  
  defp determine_required_permission(tool_spec, operation) do
    case {tool_spec.read_only?, operation} do
      {true, _} -> :read
      {false, :execute} -> :write
      {false, :coordinate} -> :coordinate
    end
  end
end
```

### Audit Trail

```elixir
# Comprehensive audit logging
defmodule Prismatic.MCP.AuditLogger do
  def log_tool_execution(client_id, tool_name, params, result, duration) do
    audit_entry = %{
      event_type: :tool_execution,
      client_id: client_id,
      tool_name: tool_name,
      parameters: sanitize_params(params),
      result_status: determine_status(result),
      execution_time_ms: duration,
      timestamp: DateTime.utc_now(),
      session_id: get_session_id()
    }
    
    # Store in persistent audit log
    Prismatic.AuditLog.store(audit_entry)
    
    # Broadcast for real-time monitoring
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub, 
      "audit:tool_execution", 
      audit_entry
    )
  end
end
```

---

## Error Handling & Resilience

### Error Classification

```elixir
defmodule Prismatic.MCP.Error do
  @type error_type :: 
    :validation_error |
    :execution_error |
    :timeout_error |
    :circuit_breaker |
    :rate_limit |
    :authentication |
    :authorization |
    :platform_error

  @type error :: %{
    type: error_type(),
    code: atom(),
    message: String.t(),
    details: map(),
    timestamp: DateTime.t(),
    request_id: String.t()
  }
end
```

### Circuit Breaker Implementation

```elixir
# Fault tolerance with circuit breakers
defmodule Prismatic.MCP.CircuitBreaker do
  def execute_with_breaker(circuit_name, fun, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 30_000)
    
    case :fuse.ask(circuit_name, :sync) do
      :ok ->
        try do
          Task.async(fun)
          |> Task.await(timeout)
        rescue
          error -> 
            :fuse.melt(circuit_name)
            {:error, {:execution_failed, error}}
        catch
          :exit, {:timeout, _} ->
            :fuse.melt(circuit_name)
            {:error, :timeout}
        end
      
      :blown ->
        {:error, :circuit_open}
      
      {:error, :not_found} ->
        # Initialize circuit breaker
        :fuse.install(circuit_name, {{:standard, 5, 60_000}, {:reset, 30_000}})
        execute_with_breaker(circuit_name, fun, opts)
    end
  end
end
```

### Health Monitoring

```elixir
# Continuous health monitoring
defmodule Prismatic.MCP.HealthMonitor do
  use GenServer
  
  @check_interval :timer.seconds(30)
  
  def init(_) do
    schedule_health_check()
    {:ok, %{last_check: nil, health_status: %{}}}
  end
  
  def handle_info(:health_check, state) do
    health_status = perform_health_checks()
    
    if health_degraded?(health_status) do
      alert_health_degradation(health_status)
    end
    
    schedule_health_check()
    {:noreply, %{state | last_check: DateTime.utc_now(), health_status: health_status}}
  end
  
  defp perform_health_checks do
    %{
      platform_health: check_platform_health(),
      cache_health: check_cache_health(),
      pubsub_health: check_pubsub_health(),
      worker_pool_health: check_worker_pool_health(),
      circuit_breaker_status: check_circuit_breakers()
    }
  end
end
```

---

## Extension Points

### Custom Tool Development

```elixir
# Custom tool implementation pattern
defmodule MyCustomTools do
  alias Prismatic.MCP.ToolSpec
  
  def custom_tool_specs do
    [
      ToolSpec.new(
        "custom.analyze",
        "Custom analysis operation",
        &analyze_custom/1,
        category: :analytics,
        read_only?: true,
        timeout_ms: 30_000,
        input_schema: %{
          "type" => "object",
          "properties" => %{
            "data" => %{"type" => "string"},
            "options" => %{"type" => "object"}
          }
        }
      )
    ]
  end
  
  defp analyze_custom(params) do
    # Custom implementation
    {:ok, %{analysis: "custom result"}}
  end
end

# Registration in application startup
defmodule Prismatic.MCP.Application do
  def start(_type, _args) do
    children = [
      # ... standard children
    ]
    
    # Register custom tools
    Prismatic.MCP.ToolRegistry.register_module(MyCustomTools)
    
    Supervisor.start_link(children, strategy: :one_for_one)
  end
end
```

### Transport Extensions

```elixir
# Custom transport implementation
defmodule Prismatic.MCP.Transport.CustomTransport do
  @behaviour Prismatic.MCP.Transport
  
  def start_link(opts) do
    # Transport initialization
  end
  
  def handle_request(request, state) do
    with {:ok, parsed} <- parse_request(request),
         {:ok, result} <- Prismatic.MCP.Router.route_request(parsed),
         response <- format_response(result) do
      {:reply, response, state}
    end
  end
end
```

---

## Performance Tuning Guidelines

### Configuration Optimization

```elixir
# Production configuration
config :prismatic_mcp,
  # Worker pool sizing
  foundation_worker_pool_size: System.schedulers_online() * 2,
  legacy_worker_pool_size: System.schedulers_online(),
  
  # Cache configuration
  cache_ttl_foundation: :timer.minutes(5),
  cache_ttl_agents: :timer.minutes(5),
  cache_max_size_mb: 100,
  
  # Circuit breaker tuning
  circuit_breaker_failure_threshold: 5,
  circuit_breaker_recovery_time: :timer.seconds(30),
  
  # Transport limits
  max_concurrent_requests: 1000,
  request_timeout: :timer.seconds(30)
```

### Monitoring Integration

```elixir
# Telemetry events
[:mcp, :tool, :execute, :start]
[:mcp, :tool, :execute, :stop]
[:mcp, :tool, :execute, :exception]
[:mcp, :cache, :hit]
[:mcp, :cache, :miss]
[:mcp, :circuit_breaker, :open]
[:mcp, :coordination, :session, :created]
```

---

## Testing Strategy

### Unit Testing Pattern

```elixir
defmodule Prismatic.MCP.FoundationTest do
  use ExUnit.Case, async: true
  
  describe "platform.describe" do
    test "returns platform information" do
      assert {:ok, result} = Foundation.platform_describe(%{})
      assert result.name == "Prismatic Platform"
      assert is_integer(result.umbrella_apps)
      assert result.foundation_tools == 17
    end
  end
end
```

### Integration Testing

```elixir
defmodule Prismatic.MCP.IntegrationTest do
  use PrismaticWeb.ConnCase
  
  test "full MCP workflow via HTTP", %{conn: conn} do
    # Test complete request flow
    conn = post(conn, "/api/mcp/exec", %{
      "tool" => "platform.describe",
      "arguments" => %{}
    })
    
    assert %{"result" => result} = json_response(conn, 200)
    assert result["name"] == "Prismatic Platform"
  end
end
```

---

*Complete MCP Architecture Overview | Version 2.0.0*  
*Production-grade design | Multi-transport support | Comprehensive observability*