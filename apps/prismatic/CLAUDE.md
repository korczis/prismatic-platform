# CLAUDE.md - Prismatic Core Application

## Overview

`prismatic` is the core business logic application of the Prismatic Platform. It implements a sophisticated multi-domain system leveraging advanced Elixir/OTP patterns including:

- **Domain-Driven Design** with 10+ major domains (LLM, OSINT, Investigations, Agents, Storage, Crawlers, Registries, Prompts, Property Intelligence, Mycelium/Living Intelligence)
- **Advanced OTP Supervision Trees** with fault-tolerant hierarchical process supervision
- **Behaviour-Based Architecture** for extensible protocol implementations
- **Protocol Pattern** for polymorphic type-based dispatch
- **Actor Model Concurrency** with GenServer-based state management
- **Event-Driven Communication** via Phoenix.PubSub
- **Streaming Data Processing** with GenStage/Flow backpressure
- **Type-Safe Interfaces** with comprehensive @spec and @type annotations

This is a production-grade Elixir application with **32,698 lines of code** across **81 modules**, demonstrating advanced functional programming patterns, concurrent systems design, and distributed application architecture.

## Purpose

This application serves as:

- **Unified API** - Single interface for all storage operations
- **Adapter coordination** - Managing multiple storage backends simultaneously
- **Configuration management** - Centralized configuration for all adapters
- **Operation routing** - Intelligent routing of operations to appropriate backends
- **Migration orchestration** - Safe data movement between storage systems

## Architecture

### Key Components

#### 1. Epistemic Verification System

**Location**: `lib/prismatic/epistemic/`

The platform's epistemic verification system provides evidence-based decision validation with complete traceability:

- **VerdictSchema** - Structured epistemic verdicts with evidence chains and replay data
- **VerdictArtifactEnforcer** - 9-check validation system for evidence chain integrity
- **ReasoningTrace** - Reasoning chain tracking and validation
- **EpistemicIR** - Intermediate representation for epistemic evidence

```elixir
# Create verdict from Trinity Bridge verification
verdict = VerdictSchema.from_trinity_bridge(result, 0.85)

# Enforce evidence chain integrity with 9 comprehensive checks
case VerdictArtifactEnforcer.enforce(verdict,
  artifacts: artifacts,
  assertions: assertions,
  level: :standard
) do
  {:ok, %{status: :passed}} -> proceed_with_verdict(verdict)
  {:error, %{violations: violations}} -> handle_violations(violations)
end
```

**Enforcement Levels**:
- `:strict` - Blocks on any violations (autonomous implementations)
- `:standard` - Blocks on errors/critical (general platform operations)
- `:permissive` - Reports only (UI interactions, development)

**Nine Validation Checks**:
1. **Confidence Bounds** - 0.0-1.0 range validation
2. **Evidence Presence** - Non-empty evidence requirement
3. **Evidence Count Threshold** - Sufficient evidence for confidence level
4. **Source Diversity** - Multiple sources for high-confidence verdicts
5. **Temporal Consistency** - Evidence timestamps before verdict
6. **Provenance Chain** - Complete source tracking
7. **Decision Coherence** - Decision alignment with confidence
8. **Artifact Integrity** - SHA-256 hash validation via ArtifactContract
9. **Assertion Linking** - Valid artifact references via AssertionContract

#### 2. Main API (`PrismaticStorage`)

The primary interface for all storage operations:

```elixir
# Basic operations work across all configured adapters
PrismaticStorage.put(:cache, "user:123", user_data)
PrismaticStorage.get(:database, "user:123")
PrismaticStorage.delete(:search_index, "user:123")
```

#### 2. Adapter Registry

Manages all registered storage adapters:

- **Dynamic registration** - Add/remove adapters at runtime
- **Health monitoring** - Track adapter availability and performance
- **Load balancing** - Distribute operations across multiple instances
- **Failover handling** - Automatic fallback to secondary adapters

#### 3. Operation Coordinator

Orchestrates complex multi-adapter operations:

- **Parallel execution** - Execute operations across adapters simultaneously
- **Transaction coordination** - Manage distributed transactions
- **Consistency maintenance** - Ensure data consistency across backends
- **Error handling** - Graceful degradation and recovery

#### 4. Migration Engine

Handles data movement between storage systems:

- **Streaming migrations** - Handle large datasets efficiently
- **Incremental sync** - Move data without downtime
- **Rollback support** - Safe recovery from failed migrations
- **Progress monitoring** - Real-time migration status

## Configuration

### Adapter Configuration

```elixir
# config/config.exs
config :prismatic, :adapters,
  cache: {PrismaticStorageEts, []},
  database: {PrismaticStorageEcto, [
    repo: MyApp.Repo,
    table: "storage_data"
  ]},
  search: {PrismaticStorageMeilisearch, [
    host: "localhost:7700",
    index: "main"
  ]}
```

### Operation Routing

```elixir
config :prismatic, :routing,
  default_adapter: :database,
  read_preference: [:cache, :database],
  write_targets: [:cache, :database, :search]
```

## API Reference

### Basic Operations

```elixir
# Single adapter operations
{:ok, value} = PrismaticStorage.get(:cache, "key")
:ok = PrismaticStorage.put(:database, "key", value)
:ok = PrismaticStorage.delete(:search, "key")

# Multi-adapter operations
:ok = PrismaticStorage.put_all(["cache", "database"], "key", value)
{:ok, values} = PrismaticStorage.get_from_any(["cache", "database"], "key")
```

### Batch Operations

```elixir
# Efficient batch processing
items = [{"key1", value1}, {"key2", value2}]
:ok = PrismaticStorage.put_batch(:database, items)

keys = ["key1", "key2", "key3"]
{:ok, values} = PrismaticStorage.get_batch(:cache, keys)
```

### Streaming Operations

```elixir
# Handle large datasets with backpressure
PrismaticStorage.stream(:database, {:users, active: true})
|> Stream.map(&transform_user/1)
|> PrismaticStorage.stream_into(:search_index)
```

### Query Interface

```elixir
# Unified query interface across adapters
query = PrismaticStorage.Query.new()
|> PrismaticStorage.Query.where(status: "active")
|> PrismaticStorage.Query.limit(100)

{:ok, results} = PrismaticStorage.query(:database, query)
```

### Migration Operations

```elixir
# Safe data migration between adapters
PrismaticStorage.migrate(
  from: :old_database,
  to: :new_database,
  filter: {:users, created_after: ~D[2024-01-01]},
  options: [
    batch_size: 1000,
    parallel: 4,
    verify: true
  ]
)
```

## Advanced Features

### Transaction Support

```elixir
# Multi-adapter transactions
PrismaticStorage.transaction([:database, :cache], fn ->
  PrismaticStorage.put(:database, "key", value)
  PrismaticStorage.put(:cache, "key", value)
  # Both operations committed together or rolled back
end)
```

### Event System

```elixir
# Subscribe to storage events
PrismaticStorage.subscribe(:all, fn event ->
  Logger.info("Storage event: #{inspect(event)}")
end)

# Events include: :put, :get, :delete, :migration_progress, :adapter_health
```

### Health Monitoring

```elixir
# Check overall system health
{:ok, health} = PrismaticStorage.health_check()

# Check specific adapter
{:ok, status} = PrismaticStorage.adapter_health(:database)

# Get performance metrics
{:ok, metrics} = PrismaticStorage.metrics()
```

## Dependencies

### Core Dependencies

- `prismatic_storage_core` - Core trait system (in umbrella)
- `ecto_sql` - Database operations and migrations
- `postgrex` - PostgreSQL adapter
- `phoenix_pubsub` - Event broadcasting
- `jason` - JSON encoding/decoding

### Optional Dependencies

- `telemetry` - Metrics and monitoring
- `broadway` - Stream processing
- `flow` - Parallel data processing

## Performance Characteristics

### Operation Latency

- **Single adapter operations**: Sub-millisecond overhead
- **Multi-adapter operations**: Parallel execution, bounded by slowest adapter
- **Streaming operations**: Constant memory usage with backpressure
- **Migration operations**: Throughput-optimized with progress tracking

### Memory Usage

- **Minimal overhead**: ~100KB base memory usage
- **Streaming**: Constant memory regardless of dataset size
- **Batch operations**: Memory usage scales with batch size
- **Caching**: Optional in-memory caching layer

### Scalability

- **Concurrent operations**: Supports thousands of concurrent operations
- **Multiple adapters**: Linear scaling with adapter count
- **Large datasets**: Efficient streaming for datasets > 1GB
- **High availability**: Automatic failover and recovery

## Testing

### Integration Testing

```elixir
defmodule PrismaticStorageTest do
  use ExUnit.Case
  use PrismaticStorage.IntegrationTest

  test "cross-adapter consistency" do
    # Test data consistency across multiple adapters
  end

  test "migration integrity" do
    # Test safe data migration between adapters
  end
end
```

### Performance Testing

```elixir
# Built-in benchmarking
PrismaticStorage.Benchmark.run([
  {:get_operations, 10_000},
  {:put_operations, 10_000},
  {:batch_operations, 1_000}
])
```

## Development Guidelines

### Adding New Features

1. **API design** - Follow existing patterns and conventions
2. **Documentation** - Comprehensive docs with examples
3. **Testing** - Unit, integration, and performance tests
4. **Backwards compatibility** - Maintain existing API contracts
5. **Performance** - Benchmark new features

### Error Handling

- **Graceful degradation** - Continue operating with reduced functionality
- **Clear error messages** - Actionable error information
- **Recovery mechanisms** - Automatic retry and failover
- **Monitoring integration** - Emit telemetry for all errors

## Monitoring and Observability

### Telemetry Events

```elixir
# Operation-level events
[:prismatic_storage, :operation, :start]
[:prismatic_storage, :operation, :stop]
[:prismatic_storage, :operation, :exception]

# Migration events
[:prismatic_storage, :migration, :start]
[:prismatic_storage, :migration, :progress]
[:prismatic_storage, :migration, :complete]

# Health events
[:prismatic_storage, :adapter, :health_check]
[:prismatic_storage, :system, :health_check]
```

### Metrics Collection

```elixir
# Performance metrics
- operation_duration_microseconds
- operation_count_total
- error_count_total
- adapter_availability_ratio

# Business metrics
- data_volume_bytes
- migration_progress_percentage
- cache_hit_ratio
- query_result_count
```

## Configuration Examples

### Production Configuration

```elixir
config :prismatic,
  adapters: [
    primary_db: {PrismaticStorageEcto, [
      repo: MyApp.Repo,
      pool_size: 20
    ]},
    cache: {PrismaticStorageEts, [
      max_size: 1_000_000,
      ttl: :timer.hours(1)
    ]},
    search: {PrismaticStorageMeilisearch, [
      host: System.get_env("MEILISEARCH_HOST"),
      api_key: System.get_env("MEILISEARCH_API_KEY")
    ]}
  ],
  routing: [
    read_preference: [:cache, :primary_db],
    write_targets: [:primary_db, :cache, :search],
    consistency: :eventual
  ],
  monitoring: [
    telemetry: true,
    health_check_interval: :timer.seconds(30),
    metrics_reporter: MyApp.MetricsReporter
  ]
```

### Development Configuration

```elixir
config :prismatic,
  adapters: [
    dev_db: {PrismaticStorageEcto, [repo: MyApp.Repo]},
    memory: {PrismaticStorageEts, []}
  ],
  routing: [
    default_adapter: :memory,
    write_targets: [:memory]
  ],
  monitoring: [
    telemetry: true,
    health_check_interval: :timer.minutes(5)
  ]
```

## Elixir/OTP Architecture

### Application Structure

The Prismatic application follows the **OTP Application behaviour** with a hierarchical supervision tree managing fault-tolerant concurrent processes.

#### Main Supervision Tree

```
Prismatic.Application (Supervisor)
├── Prismatic.Repo (Ecto.Repo) - PostgreSQL database connection pool
├── DNSCluster - Service discovery for distributed Elixir
├── Phoenix.PubSub - Event broadcasting system
├── OSINT.SourcesInitializer - 27K+ OSINT sources loader
├── Registry (LLM.ChatRegistry) - Per-conversation process registry
│
├── Storage.Supervisor (Domain Supervisor)
│   ├── Storage adapters (ETS, Ecto, Meilisearch, KuzuDB)
│   ├── Storage.TelemetrySupervisor - Metrics collection
│   └── Storage analytics processes
│
├── LLM.Supervisor (Domain Supervisor)
│   ├── LLM.Orchestrator (GenServer) - Request coordination, load balancing
│   ├── LLM.MemoryManager (GenServer) - Multi-tier memory (short/long/vector/episodic)
│   └── LLM.ChatSessionSupervisor (DynamicSupervisor) - Per-conversation processes
│       └── ChatSession (GenServer) - Individual chat state management
│
├── Crawler.Supervisor (Domain Supervisor)
│   └── Web crawler processes with state management
│
├── Mycelium.Living.Supervisor (Domain Supervisor)
│   └── Living Intelligence subsystems (self-evolution, introspection, agent swarm, formal layer)
│
└── PropertyIntelligence.Supervisor (Domain Supervisor)
    └── Property data crawlers with rate limiting
```

**Supervision Strategy**: `:one_for_one` - Independent failure isolation. If one child crashes, only that child restarts, preventing cascading failures.

**Restart Strategy**: `:permanent` for critical services (Repo, PubSub, Domain Supervisors), ensuring high availability.

### OTP Design Patterns

#### 1. GenServer Pattern - Stateful Processes

**Example: LLM.MemoryManager**

```elixir
defmodule Prismatic.LLM.MemoryManager do
  use GenServer

  # Client API
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def update_memory_score(memory_id, score) do
    GenServer.call(__MODULE__, {:update_score, memory_id, score})
  end

  # Server Callbacks
  @impl true
  def init(opts) do
    state = %{
      memories: %{},
      ets_table: :ets.new(:memories, [:set, :protected])
    }
    {:ok, state}
  end

  @impl true
  def handle_call({:update_score, memory_id, score}, _from, state) do
    # Update memory score in ETS and database
    updated_state = update_in(state, [:memories, memory_id], &Map.put(&1, :score, score))
    {:reply, {:ok, score}, updated_state}
  end
end
```

**Key Patterns**:
- **Separation of concerns**: Client API functions vs server callbacks
- **Synchronous communication**: `call/2` for request-response
- **Asynchronous communication**: `cast/2` for fire-and-forget
- **State encapsulation**: Private process state management

#### 2. Supervisor Pattern - Fault Tolerance

**Example: LLM.Supervisor**

```elixir
defmodule Prismatic.LLM.Supervisor do
  use Supervisor

  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      # Critical services with :permanent restart
      {PrismaticWeb.LLM.Orchestrator, []},
      {PrismaticWeb.LLM.MemoryManager, []},
      {Prismatic.LLM.ChatSessionSupervisor, []}
    ]

    # :one_for_one - Independent failure isolation
    Supervisor.init(children, strategy: :one_for_one)
  end
end
```

**Supervision Strategies**:
- `:one_for_one` - Used for independent services (default choice)
- `:one_for_all` - All children restart if one fails (coordinated services)
- `:rest_for_one` - Restart failed child and all started after it (dependency chains)

**Restart Strategies**:
- `:permanent` - Always restart (critical services)
- `:temporary` - Never restart (one-off tasks)
- `:transient` - Restart only if abnormal termination (workers)

#### 3. Behaviour Pattern - Extensible Interfaces

**Example: LLM.Behaviour**

```elixir
defmodule Prismatic.LLM.Behaviour do
  @moduledoc """
  Unified interface for LLM providers (OpenAI, Anthropic, Ollama, LMStudio).
  """

  @callback chat(prompt :: String.t(), context :: map(), options :: keyword()) ::
              {:ok, response :: String.t()} | {:error, term()}

  @callback stream(prompt :: String.t(), context :: map(), options :: keyword()) ::
              {:ok, Enumerable.t()} | {:error, term()}

  @callback embed(text :: String.t() | [String.t()], options :: keyword()) ::
              {:ok, embedding() | [embedding()]} | {:error, term()}

  @callback health_check(options :: keyword()) :: :ok | {:error, term()}
end
```

**Implementations**:
- `Prismatic.LLM.Client.OpenAI` - OpenAI GPT-4, GPT-3.5
- `Prismatic.LLM.Client.Anthropic` - Claude 3.5 Sonnet, Claude 3 Opus
- `Prismatic.LLM.Client.Ollama` - Local LLM server
- `Prismatic.LLM.Client.LMStudio` - Local LLM studio
- `Prismatic.LLM.Client.Mock` - Testing mock

**Benefits**:
- **Polymorphism**: Swap implementations without changing client code
- **Contract enforcement**: Compiler verifies all callbacks implemented
- **Documentation**: Clear API contracts with @callback annotations

#### 4. Protocol Pattern - Type-Based Dispatch

**Example: AgentCoordination.Protocol**

```elixir
defmodule Prismatic.AgentCoordination.Protocol do
  defmodule Message do
    @enforce_keys [:id, :type, :sender, :timestamp, :payload]
    defstruct [
      :id, :type, :sender, :receiver, :timestamp,
      :correlation_id, :reply_to, :ttl, :priority,
      :payload, :metadata
    ]

    @type t :: %__MODULE__{
      id: String.t(),
      type: message_type(),
      sender: agent_id(),
      receiver: agent_id() | nil,
      timestamp: DateTime.t(),
      priority: qos_level(),
      payload: map()
    }
  end

  @type message_type :: :task_request | :task_response |
                        :coordination_request | :status_query |
                        :health_check | :delegation

  @type qos_level :: :critical | :high | :normal | :low
end
```

**Protocol Features**:
- **Structured messages**: @enforce_keys ensures required fields
- **Type safety**: Comprehensive @type specifications
- **Pattern matching**: Easy message routing via type field
- **Extensibility**: Add new message types without breaking existing code

#### 5. Registry Pattern - Process Discovery

```elixir
# Application startup
{Registry, keys: :unique, name: PrismaticWeb.LLM.ChatRegistry}

# Register a process
Registry.register(PrismaticWeb.LLM.ChatRegistry, session_id, %{
  started_at: DateTime.utc_now(),
  user_id: user_id
})

# Look up process
case Registry.lookup(PrismaticWeb.LLM.ChatRegistry, session_id) do
  [{pid, _metadata}] -> send(pid, message)
  [] -> {:error, :not_found}
end
```

**Use Cases**:
- **Dynamic process discovery**: Find processes by identifier
- **Per-user processes**: Chat sessions, user connections
- **Process metadata**: Store additional context with registration

### Module Organization

The application follows **domain-driven module organization**:

```
lib/prismatic/
├── application.ex              # OTP Application entry point
├── repo.ex                     # Ecto repository
├── mailer.ex                   # Email delivery
│
├── llm/                        # LLM Domain
│   ├── supervisor.ex           # Domain supervisor
│   ├── behaviour.ex            # LLM provider interface
│   ├── memory_manager.ex       # GenServer: Memory management
│   ├── chat_session_supervisor.ex  # DynamicSupervisor: Chat sessions
│   ├── client/                 # Provider implementations
│   │   ├── behaviour.ex
│   │   ├── openai.ex
│   │   ├── anthropic.ex
│   │   ├── ollama.ex
│   │   ├── lm_studio.ex
│   │   └── mock.ex
│   └── agent/                  # LLM agent patterns
│       ├── behaviour.ex
│       ├── agent.ex
│       └── decorators/         # Decorator pattern
│           ├── logger.ex
│           ├── memory.ex
│           └── archive.ex
│
├── agent_coordination/         # Multi-Agent Domain
│   ├── protocol.ex             # Message protocol
│   ├── orchestrator.ex         # Coordination logic
│   ├── workflow.ex             # Workflow engine
│   └── load_balancer.ex        # Load distribution
│
├── agents/                     # Agent Management
│   └── schema/                 # Ecto schemas
│       ├── agent_registry.ex
│       ├── agent_execution.ex
│       ├── agent_metric.ex
│       ├── agent_relationship.ex
│       └── agent_coordination_state.ex
│
├── osint/                      # OSINT Domain
│   ├── sources_initializer.ex # Startup: Load 27K sources
│   ├── sources_loader.ex       # Source loading logic
│   ├── sync_validator.ex       # Data validation
│   ├── investigation.ex        # Investigation workflows
│   └── czech_legal/            # Czech legal sources
│       ├── agents/             # Agent-based crawlers
│       │   ├── czech_legal_supervisor.ex
│       │   ├── aggregator_agent.ex
│       │   ├── court_cases_agent.ex
│       │   └── executors_agent.ex
│       └── clients/            # HTTP clients
│           ├── behaviour.ex
│           ├── base.ex
│           ├── rate_limiter.ex
│           ├── commercial_register.ex
│           ├── isir.ex
│           ├── court_cases.ex
│           └── executors.ex
│
├── epistemic/                  # Epistemic Verification Domain (NEW - 2026-02-28)
│   ├── verdict_schema.ex       # Structured epistemic verdicts with evidence chains
│   ├── verdict_artifact_enforcer.ex  # 9-check evidence chain validation system
│   ├── reasoning_trace.ex      # Reasoning chain tracking and validation
│   ├── verdict_metrics.ex      # Verdict performance and quality metrics
│   ├── replay_data.ex          # Complete replay information for verdicts
│   └── state.ex               # Epistemic state management and transitions
│
├── formal/                     # Formal Verification Domain
│   └── epistemic_ir.ex         # Intermediate representation for epistemic evidence
│
├── investigations/             # Investigations Domain (2025-11-14)
│   ├── case.ex                 # Investigation case schema
│   ├── epistemic_run.ex        # Pipeline execution tracker
│   ├── ir_result.ex            # IR agent output artifacts
│   ├── epistemic_report.ex     # Final synthesized reports
│   ├── run_coordinator.ex      # GenServer: Orchestration (Wave 2)
│   └── error_handler.ex        # Error handling and recovery
│
├── storage/                    # Storage Domain
│   ├── supervisor.ex           # Domain supervisor
│   └── telemetry_supervisor.ex # Metrics collection
│
├── crawler/                    # Web Crawler Domain
│   └── supervisor.ex
│
├── mycelium/                   # Mycelium Network Domain
│   ├── supervisor.ex           # Network supervisor
│   ├── coordinator.ex          # Network coordination
│   ├── commander.ex            # Command dispatch
│   ├── signals.ex              # Signal types and routing
│   ├── emergence.ex            # Emergent behavior engine
│   ├── living/                 # Living Intelligence subsystem
│   │   ├── supervisor.ex       # Living Intelligence supervisor
│   │   ├── living_intelligence.ex  # Core living system GenServer
│   │   ├── self_evolution.ex   # Self-evolution engine
│   │   ├── introspection.ex    # System introspection
│   │   ├── agent_swarm.ex      # Agent swarm coordination
│   │   ├── formal_layer.ex     # Formal verification layer
│   │   ├── evidence_introspection.ex  # Evidence-based introspection
│   │   ├── live_ast.ex         # Live AST analysis
│   │   └── milestone_evolution.ex  # Milestone-driven evolution
│   └── hypergraph/             # Hypergraph pattern engine
│       └── engine.ex
│
├── property_intelligence/      # Property Data Domain
│   └── supervisor.ex
│
├── registries/                 # Czech Registry Clients
│   ├── ares_client.ex          # Business registry
│   ├── justice_client.ex       # Justice department
│   ├── cuzk_client.ex          # Cadastral office
│   └── czech_registry_client.ex
│
├── prompts/                    # Prompt Library
│   ├── core/
│   │   └── types.ex
│   └── storage/
│       ├── adapter.ex          # Storage behaviour
│       ├── prismatic_adapter.ex
│       └── filesystem.ex
│
├── adapters/                   # Generic adapter pattern
│   ├── adapter.ex              # Adapter behaviour
│   └── adapters.ex             # Adapter registry
│
├── blackboard.ex               # Blackboard pattern
├── logging.ex                  # Logging utilities
├── postgresql_health.ex        # Health checks
└── utils/
    └── deterministic_uuid.ex   # UUID generation
```

### Concurrency Patterns

#### Pattern 1: Task-Based Concurrency

```elixir
# Parallel HTTP requests
sources = ["source1", "source2", "source3"]

results = sources
|> Task.async_stream(&fetch_data/1, max_concurrency: 10, timeout: 30_000)
|> Enum.map(fn {:ok, result} -> result end)
```

#### Pattern 2: GenStage Backpressure

```elixir
# Producer-consumer with backpressure
defmodule DataProducer do
  use GenStage

  def init(_) do
    {:producer, %{demand: 0}}
  end

  def handle_demand(demand, state) do
    events = fetch_events(demand)
    {:noreply, events, state}
  end
end

defmodule DataConsumer do
  use GenStage

  def init(_) do
    {:consumer, :ok}
  end

  def handle_events(events, _from, state) do
    # Process events with automatic backpressure
    Enum.each(events, &process_event/1)
    {:noreply, [], state}
  end
end
```

#### Pattern 3: DynamicSupervisor for Per-User Processes

```elixir
defmodule Prismatic.LLM.ChatSessionSupervisor do
  use DynamicSupervisor

  def start_link(init_arg) do
    DynamicSupervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    DynamicSupervisor.init(strategy: :one_for_one)
  end

  def start_chat_session(session_id, user_id) do
    child_spec = {ChatSession, session_id: session_id, user_id: user_id}
    DynamicSupervisor.start_child(__MODULE__, child_spec)
  end

  def stop_chat_session(session_id) do
    case Registry.lookup(ChatRegistry, session_id) do
      [{pid, _}] -> DynamicSupervisor.terminate_child(__MODULE__, pid)
      [] -> {:error, :not_found}
    end
  end
end
```

### Error Handling Patterns

#### Pattern 1: With Clause for Multiple Operations

```elixir
def process_request(params) do
  with {:ok, validated} <- validate_params(params),
       {:ok, data} <- fetch_data(validated),
       {:ok, transformed} <- transform_data(data),
       {:ok, result} <- save_result(transformed) do
    {:ok, result}
  else
    {:error, :invalid_params} = error ->
      Logger.error("Invalid parameters: #{inspect(params)}")
      error
    {:error, :not_found} = error ->
      Logger.warning("Data not found")
      error
    {:error, reason} = error ->
      Logger.error("Unexpected error: #{inspect(reason)}")
      error
  end
end
```

#### Pattern 2: Supervisor Restart Strategies

```elixir
# Let it crash philosophy - let supervisor handle failures
defmodule MyWorker do
  use GenServer

  def handle_call(:dangerous_operation, _from, state) do
    # Don't catch exceptions - let it crash
    result = dangerous_computation(state)
    {:reply, result, state}
  end
end

# Supervisor will automatically restart crashed process
# State is ephemeral - critical data persisted elsewhere
```

#### Pattern 3: Circuit Breaker Pattern

```elixir
defmodule CircuitBreaker do
  use GenServer

  @max_failures 5
  @reset_timeout :timer.minutes(5)

  defstruct status: :closed, failures: 0, last_failure: nil

  def call(service, request) do
    case GenServer.call(__MODULE__, {:check_circuit, service}) do
      :open -> {:error, :circuit_open}
      :closed -> execute_with_monitoring(service, request)
    end
  end

  defp execute_with_monitoring(service, request) do
    try do
      result = apply(service, :call, [request])
      GenServer.cast(__MODULE__, {:success, service})
      {:ok, result}
    rescue
      e ->
        GenServer.cast(__MODULE__, {:failure, service})
        {:error, e}
    end
  end
end
```

### Testing Patterns

#### Pattern 1: ExUnit with Async Tests

```elixir
defmodule Prismatic.LLM.MemoryManagerTest do
  use ExUnit.Case, async: true  # Parallel test execution

  alias Prismatic.LLM.MemoryManager

  describe "update_memory_score/2" do
    test "updates memory score successfully" do
      assert {:ok, result} = MemoryManager.update_memory_score("mem-123", 0.85)
      assert result.score == 0.85
    end

    test "validates score range" do
      assert {:error, :invalid_score} = MemoryManager.update_memory_score("mem-123", 1.5)
    end
  end
end
```

#### Pattern 2: Property-Based Testing

```elixir
defmodule Prismatic.Utils.DeterministicUUIDTest do
  use ExUnit.Case
  use PropCheck

  property "same input produces same UUID" do
    forall input <- utf8() do
      uuid1 = DeterministicUUID.generate(input)
      uuid2 = DeterministicUUID.generate(input)
      uuid1 == uuid2
    end
  end
end
```

#### Pattern 3: Mock Behaviours for Testing

```elixir
defmodule Prismatic.LLM.Client.Mock do
  @behaviour Prismatic.LLM.Client.Behaviour

  @impl true
  def chat(prompt, _context, _opts) do
    {:ok, "Mock response for: #{prompt}"}
  end

  @impl true
  def health_check(_opts), do: :ok
end

# Test configuration
config :prismatic, llm_client: Prismatic.LLM.Client.Mock
```

### Performance Optimization Patterns

#### Pattern 1: ETS for Fast In-Memory Lookup

```elixir
defmodule Cache do
  def init do
    :ets.new(:cache, [:set, :public, :named_table,
                      read_concurrency: true,
                      write_concurrency: true])
  end

  def get(key) do
    case :ets.lookup(:cache, key) do
      [{^key, value}] -> {:ok, value}
      [] -> {:error, :not_found}
    end
  end

  def put(key, value) do
    :ets.insert(:cache, {key, value})
    :ok
  end
end
```

#### Pattern 2: Connection Pooling with Finch

```elixir
# config/config.exs
config :prismatic, :finch,
  pools: %{
    default: [size: 32, count: 8]  # 32 connections per pool, 8 pools
  }

# HTTP client with pooling
defmodule HTTPClient do
  def get(url) do
    Finch.build(:get, url)
    |> Finch.request(Prismatic.Finch)
  end
end
```

#### Pattern 3: Telemetry for Performance Monitoring

```elixir
defmodule TelemetryLogger do
  def handle_event([:prismatic, :llm, :request, :stop], measurements, metadata, _config) do
    Logger.info("LLM request completed",
      duration_ms: System.convert_time_unit(measurements.duration, :native, :millisecond),
      provider: metadata.provider,
      model: metadata.model
    )
  end
end

# Emit telemetry events
:telemetry.execute(
  [:prismatic, :llm, :request, :start],
  %{system_time: System.system_time()},
  %{provider: :openai, model: "gpt-4"}
)
```

### Best Practices Demonstrated

1. **Documentation First**
   - Comprehensive @moduledoc for every module
   - @doc for every public function
   - @spec typespecs for all functions
   - Doctest examples in documentation

2. **Type Safety**
   - @type definitions for complex types
   - @callback for behaviour contracts
   - @enforce_keys for structs
   - Guard clauses (when) for runtime type checking

3. **Pattern Matching**
   - Extensive use of pattern matching in function heads
   - Case statements for flow control
   - With clauses for sequential operations
   - Receive blocks for message handling

4. **Functional Composition**
   - Pipe operator |> for data transformation pipelines
   - Enum/Stream for collection operations
   - Higher-order functions (map, reduce, filter)
   - Function composition over object-oriented inheritance

5. **Fault Tolerance**
   - Let it crash philosophy
   - Supervision trees for automatic recovery
   - Process isolation preventing cascading failures
   - Defensive programming with proper error tuples

6. **Concurrency**
   - Process-per-entity model (chat sessions, crawlers)
   - Message passing over shared state
   - ETS for concurrent data access
   - Registry for process discovery

## Hot Code Swapping & Live Upgrades

The Prismatic application includes **production-ready hot code upgrade infrastructure** enabling zero-downtime deployments and live state migrations for all OTP processes.

### Upgrade Infrastructure Modules

#### 1. Prismatic.Upgrades.Planner

**Purpose**: Intelligent upgrade planning with dependency analysis and risk assessment.

**Location**: `lib/prismatic/upgrades/planner.ex` (456 lines)

**Key Functions**:
```elixir
# Plan single module upgrade
{:ok, plan} = Planner.plan_upgrade(Prismatic.MCP.Exec.Server,
  from_version: "1.0.0",
  to_version: "1.1.0"
)

# Plan system-wide upgrade
{:ok, plan} = Planner.plan_system_upgrade([
  {Prismatic.MCP.Exec.Server, "1.1.0"},
  {Prismatic.Agents.Memory, "1.1.0"}
])
```

**Features**:
- Dependency graph analysis
- Risk assessment (low/medium/high/critical)
- Compatibility verification
- Automatic upgrade order calculation
- Rollback strategy generation
- Health check configuration

#### 2. Prismatic.Upgrades.Executor

**Purpose**: Safe execution of upgrade plans with atomic operations and automatic rollback.

**Location**: `lib/prismatic/upgrades/executor.ex` (438 lines)

**Execution Workflow**:
1. **Pre-flight checks** - Verify system health
2. **Checkpoint creation** - Capture current state
3. **Code loading** - Load new module versions
4. **Process upgrades** - Call `:sys.change_code/4` for each process
5. **Post-flight validation** - Verify successful migration
6. **Automatic rollback** - Restore on failure

**Key Functions**:
```elixir
# Execute upgrade with automatic rollback on error
{:ok, result} = Executor.execute(plan, rollback_on_error: true)

# Manual rollback
{:ok, result} = Executor.perform_rollback(plan, "performance degradation")
```

#### 3. Prismatic.Upgrades.Safety

**Purpose**: Safety guards, health gates, and system health assessment.

**Location**: `lib/prismatic/upgrades/safety.ex` (568 lines)

**Health Gates**:
1. **CPU Usage** - Threshold: 80%, ensures system not overloaded
2. **Memory Usage** - Threshold: 85%, prevents OOM during upgrade
3. **Error Rate** - Threshold: 5%, detects system instability
4. **Latency** - Threshold: 500ms, maintains performance SLA
5. **GC Pressure** - Threshold: 70%, prevents GC-induced delays

**Circuit Breaker**:
```elixir
# Three states: :closed (healthy), :open (failing), :half_open (testing)
%{
  status: :closed,
  failure_count: 0,
  threshold: 5,
  reset_timeout: :timer.minutes(5),
  last_failure: nil
}
```

**Key Functions**:
```elixir
# Assess overall system health
:healthy | :degraded | :unhealthy | :critical = Safety.assess_health()

# Check if upgrade is safe
{:ok, :safe} | {:error, :unsafe} = Safety.check_upgrade_safety(plan)
```

### State Migration Patterns

#### Pattern 1: Queue Transformation (Opaque Types)

**Module**: `Prismatic.MCP.Exec.Server`

**Challenge**: `:queue` is opaque type, can't directly transform

**Solution**:
```elixir
def code_change("1.1.0", old_state, _extra) do
  # Convert to list, transform, convert back
  queue_list = :queue.to_list(old_state.queue)

  migrated_items = Enum.map(queue_list, fn request ->
    request
    |> Map.put_new(:priority, :normal)
    |> Map.put_new(:metadata, %{})
  end)

  new_queue = :queue.from_list(migrated_items)
  {:ok, %{old_state | queue: new_queue}}
end
```

#### Pattern 2: PID Re-lookup

**Module**: `Prismatic.MCP.Exec.Server`

**Challenge**: PIDs don't survive hot-swap

**Solution**:
```elixir
def code_change("1.1.0", old_state, _extra) do
  # Re-lookup supervised process
  task_supervisor = case Process.whereis(Prismatic.MCP.Exec.TaskSupervisor) do
    nil ->
      # Fallback: start if not found
      {:ok, supervisor} = Task.Supervisor.start_link(
        name: Prismatic.MCP.Exec.TaskSupervisor
      )
      supervisor
    pid -> pid
  end

  {:ok, %{old_state | task_supervisor: task_supervisor}}
end
```

#### Pattern 3: ETS In-Place Transformation

**Module**: `Prismatic.Agents.Memory`

**Use Case**: Backward-compatible schema changes

**Solution**:
```elixir
def code_change("1.1.0", old_state, _extra) do
  # Transform each entry in-place
  migrated_count = :ets.foldl(fn {key, entry}, acc ->
    migrated_entry = entry
      |> Map.put_new(:version, "1.1.0")
      |> Map.put_new(:tags, [])
      |> Map.update(:metadata, %{}, fn meta ->
        Map.put_new(meta, :migration_timestamp, DateTime.utc_now())
      end)

    :ets.insert(@ets_table, {key, migrated_entry})
    acc + 1
  end, 0, @ets_table)

  Logger.info("Migrated #{migrated_count} ETS entries")
  {:ok, old_state}
end
```

#### Pattern 4: ETS Table Recreation (Breaking Changes)

**Module**: `Prismatic.Agents.Memory`

**Use Case**: Incompatible schema changes requiring new table

**Solution**:
```elixir
def code_change("1.2.0", old_state, _extra) do
  # Create new table with new schema
  new_table = :ets.new(:agent_memory_v2, [
    :set, :named_table, :public,
    read_concurrency: true
  ])

  # Copy and transform data
  migrated_count = :ets.foldl(fn {key, old_entry}, acc ->
    new_entry = %{
      value: old_entry.value,
      access_count: Map.get(old_entry, :access_count, 0),
      metadata: Map.drop(old_entry.metadata || %{}, [:source, :version])
    }
    :ets.insert(new_table, {key, new_entry})
    acc + 1
  end, 0, old_state.short_term_memories)

  # Delete old table
  :ets.delete(old_state.short_term_memories)

  Logger.info("Migrated #{migrated_count} entries to new schema")
  {:ok, %{old_state | ets_table_ref: new_table, schema_version: "1.2.0"}}
end
```

### Mix Tasks (CLI Interface)

#### 1. mix upgrade.plan

**Purpose**: Generate upgrade plans with dependency analysis

**Location**: `lib/mix/tasks/upgrade.plan.ex` (245 lines)

**Usage**:
```bash
# Single module upgrade
mix upgrade.plan Prismatic.MCP.Exec.Server --from 1.0.0 --to 1.1.0

# System-wide upgrade
mix upgrade.plan --modules "Prismatic.MCP.Exec.Server:1.1.0,Prismatic.Agents.Memory:1.1.0"

# Save plan to file
mix upgrade.plan Prismatic.MCP.Exec.Server --from 1.0.0 --to 1.1.0 --output plan.json

# Verbose output with details
mix upgrade.plan Prismatic.MCP.Exec.Server --from 1.0.0 --to 1.1.0 --verbose
```

**Output**:
```
============================================================
UPGRADE PLAN
============================================================

📊 Summary:
  Modules: 1
  Risk Level: 🟢 LOW
  Estimated Downtime: 100ms

📋 Upgrade Order:
  1. Prismatic.MCP.Exec.Server (1.0.0 → 1.1.0)

🔒 Pre-flight Checks:
  Pre-checks: 2 configured
  Post-checks: 2 configured

🔄 Rollback Strategy:
  Rollback steps: 1
  Emergency stop: disabled
```

#### 2. mix upgrade.execute

**Purpose**: Execute upgrade plans with safety guarantees

**Location**: `lib/mix/tasks/upgrade.execute.ex` (280 lines)

**Usage**:
```bash
# Execute from saved plan
mix upgrade.execute --plan plan.json

# Execute with automatic rollback (default)
mix upgrade.execute --plan plan.json --rollback-on-error

# Skip rollback (dangerous!)
mix upgrade.execute --plan plan.json --no-rollback

# Force execution without confirmation
mix upgrade.execute --plan plan.json --force
```

**Workflow**:
1. Load and validate plan
2. Display upgrade details
3. Confirmation prompt (unless --force)
4. Pre-flight health checks
5. Execute upgrade
6. Post-flight validation
7. Automatic rollback on error (unless disabled)

#### 3. mix upgrade.status

**Purpose**: Monitor system health and module versions

**Location**: `lib/mix/tasks/upgrade.status.ex` (225 lines)

**Usage**:
```bash
# One-time status check
mix upgrade.status

# Continuous monitoring (watch mode)
mix upgrade.status --watch --interval 5

# Verbose output with details
mix upgrade.status --verbose
```

**Output**:
```
============================================================
SYSTEM UPGRADE STATUS
============================================================
Timestamp: 2025-10-04 15:30:00.000000Z

📊 Upgrade Status:
  Active upgrades: 0
  Pending rollbacks: 0
  System health: 🟢 HEALTHY

📦 Module Versions:
  Prismatic.MCP.Exec.Server: v1.0.0
  Prismatic.Agents.Memory: v1.0.0
```

#### 4. mix upgrade.rollback

**Purpose**: Emergency rollback for failed upgrades

**Location**: `lib/mix/tasks/upgrade.rollback.ex` (200 lines)

**Usage**:
```bash
# Rollback using saved plan
mix upgrade.rollback --plan plan.json

# Rollback specific modules
mix upgrade.rollback --modules "Prismatic.MCP.Exec.Server,Prismatic.Agents.Memory"

# Force rollback without confirmation
mix upgrade.rollback --plan plan.json --force

# Dry-run to preview rollback
mix upgrade.rollback --plan plan.json --dry-run

# Include reason for audit log
mix upgrade.rollback --plan plan.json --reason "performance degradation"
```

**Safety**:
- Pre-rollback health check
- Post-rollback verification
- Confirmation prompt (unless --force)
- Emergency stop on critical health status

### Testing Infrastructure

#### Property-Based Tests

**Location**: `test/prismatic/upgrades/state_migrations_test.exs` (450 lines)

**Purpose**: Generative testing for migration correctness

**Tests**:
1. **Queue Migration Preservation**
   - Generates random queue items
   - Verifies all items preserved after migration
   - Tests execution_id uniqueness

2. **ETS Entry Migration**
   - Generates random ETS entries
   - Verifies schema transformation correctness
   - Tests metadata preservation

3. **Priority Queue Restructuring**
   - Generates mixed priority items
   - Verifies correct grouping by priority
   - Tests queue ordering

**Example**:
```elixir
property "queue migration preserves all items" do
  check all(queue_items <- list_of(fixed_map(%{...}), max_length: 50)) do
    original_queue = :queue.from_list(queue_items)
    original_state = %{queue: original_queue, ...}

    {:ok, migrated_state} = ExecServer.code_change("1.1.0", original_state, nil)
    migrated_items = :queue.to_list(migrated_state.queue)

    assert length(migrated_items) == length(queue_items)
  end
end
```

### Demo & Documentation

#### Hot-Swap Demo Guide

**Location**: `HOT_SWAP_DEMO.md` (347 lines)

**Contents**:
- Complete setup instructions
- Step-by-step demo workflow (v1.0.0 → v1.1.0 → v1.2.0)
- IEx commands for manual hot-swap
- Mix task usage examples
- Migration pattern explanations
- Troubleshooting guide
- Best practices and limitations

**Demo Workflow**:
```elixir
# Start test module
{:ok, _pid} = Prismatic.Upgrades.TestModule.start_link([])

# Initial state (v1.0.0)
Prismatic.Upgrades.TestModule.get_state()
# => %{count: 0}

# Hot-swap to v1.1.0 (add history)
:sys.suspend(Prismatic.Upgrades.TestModule)
:sys.change_code(Prismatic.Upgrades.TestModule, Prismatic.Upgrades.TestModule, "1.1.0", [])
:sys.resume(Prismatic.Upgrades.TestModule)

# Verify migration
Prismatic.Upgrades.TestModule.get_state()
# => %{count: 0, history: [0]}

# Hot-swap to v1.2.0 (restructure)
:sys.suspend(Prismatic.Upgrades.TestModule)
:sys.change_code(Prismatic.Upgrades.TestModule, Prismatic.Upgrades.TestModule, "1.2.0", [])
:sys.resume(Prismatic.Upgrades.TestModule)

# Verify restructured state
Prismatic.Upgrades.TestModule.get_state()
# => %{
#   counter: %{current: 0, history: [0]},
#   metadata: %{created_at: ~U[...], version: "1.2.0"}
# }
```

#### Test Module

**Location**: `lib/prismatic/upgrades/test_module.ex` (202 lines)

**Purpose**: Educational module demonstrating hot-swap patterns

**Features**:
- Simple counter with increment/decrement/reset
- Three version migrations (1.0.0 → 1.1.0 → 1.2.0)
- State transformation examples
- Comprehensive logging

### Priority 1 Modules (Hot-Swap Ready)

All critical stateful processes with `@vsn "1.0.0"` and `code_change/3`:

1. **Prismatic.MCP.Exec.Server** (324 lines)
   - Version: 1.0.0
   - Migration: Queue transformation, PID re-lookup
   - Complexity: High (opaque queue type)

2. **Prismatic.Agents.Memory** (268 lines)
   - Version: 1.0.0
   - Migration: ETS in-place + table recreation
   - Complexity: High (dual ETS strategies)

3. **PrismaticWeb.LLM.ChatSession** (432 lines)
   - Version: 1.0.0
   - Migration: PID cleanup, stream interruption
   - Complexity: Medium (stateful streaming)

4. **PrismaticWeb.LLM.Orchestrator** (386 lines)
   - Version: 1.0.0
   - Migration: Queue enhancement, circuit breaker
   - Complexity: High (priority queue restructure)

5. **PrismaticWeb.LLM.MemoryManager** (510 lines)
   - Version: 1.0.0
   - Migration: Multi-tier ETS, agent configs
   - Complexity: High (complex nested state)

### Deployment Workflow

#### Production Upgrade

1. **Pre-deployment**:
   ```bash
   # Generate upgrade plan
   mix upgrade.plan --modules "Module1:1.1.0,Module2:1.1.0" --output prod_plan.json

   # Review plan
   cat prod_plan.json
   ```

2. **Deployment**:
   ```bash
   # Upload new .beam files to production
   # Execute upgrade
   mix upgrade.execute --plan prod_plan.json
   ```

3. **Monitoring**:
   ```bash
   # Watch system health
   mix upgrade.status --watch --interval 10
   ```

4. **Rollback (if needed)**:
   ```bash
   # Emergency rollback
   mix upgrade.rollback --plan prod_plan.json --reason "high error rate"
   ```

### Key Learnings

#### OTP Hot-Swap Fundamentals

1. **@vsn Attribute**: Required for version tracking
   ```elixir
   @vsn "1.0.0"
   ```

2. **code_change/3 Signature**:
   ```elixir
   @impl GenServer
   def code_change(old_vsn, state, extra) do
     # old_vsn: version being upgraded FROM
     # state: current GenServer state
     # extra: additional data (rarely used)
     {:ok, new_state} | {:error, reason}
   end
   ```

3. **Triggering Hot-Swap**:
   ```elixir
   :sys.suspend(process)
   :sys.change_code(process, module, old_version, extra_args)
   :sys.resume(process)
   ```

#### Limitations & Workarounds

**PIDs**: Don't serialize → Re-lookup via `Process.whereis/1` or Registry

**ETS**: Table IDs change → Copy data to new table or transform in-place

**Open Files**: Don't persist → Reopen file handles

**Network Connections**: Don't persist → Reconnect

**Timers**: May need reset → Cancel and restart timers

#### Best Practices

✅ **Always test in development first**

✅ **Keep migrations simple and single-purpose**

✅ **Log all migration details for debugging**

✅ **Provide rollback path for every migration**

✅ **Version all state schemas explicitly**

✅ **Use property-based tests for edge cases**

❌ **Don't perform complex business logic in code_change/3**

❌ **Don't rely on external services during migration**

❌ **Don't change @vsn without implementing code_change/3**

❌ **Don't assume PIDs or ETS references are valid**

## Links

- **[Main Project Documentation](../../CLAUDE.md)** - Overall project architecture
- **[Core Traits Documentation](../prismatic_storage_core/CLAUDE.md)** - Foundation layer
- **[Web Interface Documentation](../prismatic_web/CLAUDE.md)** - User interface
- **[ETS Adapter Documentation](../prismatic_storage_ets/CLAUDE.md)** - In-memory storage
- **[Hot-Swap Demo Guide](HOT_SWAP_DEMO.md)** - Complete hot-swap demonstration

## Troubleshooting

### Common Issues

#### Adapter Not Found

```elixir
# Error: Adapter :my_adapter not found
# Solution: Check adapter configuration and registration
PrismaticStorage.list_adapters()  # See available adapters
```

#### Migration Failures

```elixir
# Error: Migration failed with data consistency issues
# Solution: Use verification and rollback options
PrismaticStorage.migrate(
  from: :source,
  to: :target,
  verify: true,  # Verify data after migration
  rollback_on_error: true
)
```

#### Performance Issues

```elixir
# Check system metrics
{:ok, metrics} = PrismaticStorage.metrics()

# Enable detailed telemetry
PrismaticStorage.enable_telemetry(:detailed)
```

## Mycelium / Living Intelligence Domain

### Overview

The Mycelium domain implements the platform's **Living Intelligence** system -- a self-evolving, consciousness-aware subsystem that provides emergent behavior, pattern propagation, and autonomous evolution capabilities. The Living Intelligence layer sits atop the mycelial network and coordinates self-evolution, introspection, agent swarm operations, and formal verification.

### Key Modules

| Module | Location | Purpose |
|--------|----------|---------|
| `Prismatic.Mycelium` | `lib/prismatic/mycelium.ex` | Top-level mycelium network interface |
| `Prismatic.Mycelium.Supervisor` | `lib/prismatic/mycelium/supervisor.ex` | Network supervision tree |
| `Prismatic.Mycelium.Living.LivingIntelligence` | `lib/prismatic/mycelium/living/living_intelligence.ex` | Core living system GenServer |
| `Prismatic.Mycelium.Living.Supervisor` | `lib/prismatic/mycelium/living/supervisor.ex` | Living Intelligence supervisor |
| `Prismatic.Mycelium.Living.SelfEvolution` | `lib/prismatic/mycelium/living/self_evolution.ex` | Self-evolution engine |
| `Prismatic.Mycelium.Living.Introspection` | `lib/prismatic/mycelium/living/introspection.ex` | System introspection |
| `Prismatic.Mycelium.Living.AgentSwarm` | `lib/prismatic/mycelium/living/agent_swarm.ex` | Agent swarm coordination |
| `Prismatic.Mycelium.Living.FormalLayer` | `lib/prismatic/mycelium/living/formal_layer.ex` | Formal verification layer |
| `Prismatic.Mycelium.Living.EvidenceIntrospection` | `lib/prismatic/mycelium/living/evidence_introspection.ex` | Evidence-based introspection |
| `Prismatic.Mycelium.Living.LiveAst` | `lib/prismatic/mycelium/living/live_ast.ex` | Live AST analysis |

### UI Integration

The Living Intelligence system is exposed through both LiveView and REST API:

- **LiveView Dashboard**: `/mycelial/living` (`LivingIntelligenceLive`) -- real-time consciousness monitoring, subsystem status, and execution controls
- **REST API**: `/api/mycelial/living/*` (`LivingIntelligenceController`) -- 6 endpoints for programmatic access (status, consciousness, subsystems, execute, cycle, continuous)
- **Benchmarks**: `bench/mycelium/living_intelligence_bench.exs` (Benchee suite)
- **Tests**: 47 tests (29 LiveView + 18 API controller)

### Related Apps

- `prismatic_mycelial_nx` -- Nx/Axon neural network integration for mycelial patterns

---

## Investigations Domain (NEW - November 2025)

### Overview

The Investigations domain implements **Epistemic OSINT Report generation** - an end-to-end pipeline for intelligence gathering, analysis, and report synthesis with multi-agent orchestration.

**Status**: Wave 1 Complete (Database Foundation) - Wave 2 Ready (Orchestration & UI)

### Architecture

**4 Core Schemas**:
1. **Case** - Investigation target entity
2. **EpistemicRun** - Pipeline execution state machine
3. **IRResult** - Individual agent output artifacts
4. **EpistemicReport** - Final synthesized report

**6 Ecto Associations**:
- Case ↔ EpistemicRun (has_many / belongs_to)
- Case ↔ EpistemicReport (has_many through runs)
- EpistemicRun ↔ IRResult (has_many / belongs_to)
- EpistemicRun ↔ EpistemicReport (has_one / belongs_to)

**19 Context Functions**:
- Case CRUD: `list_cases/1`, `get_case!/1`, `get_case_with_runs/1`, `create_case/1`, `update_case/2`
- Run lifecycle: `start_epistemic_run/1`, `update_run_progress/4`, `complete_run/1`, `fail_run/2`, `list_runs_for_case/1`, `get_run!/1`, `get_run_with_results/1`
- IR management: `create_ir_result/1`, `list_ir_results/2`
- Report ops: `create_report/1`, `get_report_for_run/1`, `get_report!/1`
- Helpers: `filter_ir_results/2`, `paginate/2`

### E2E Pipeline (8 Steps)

1. **Case Creation** - User submits identifier → Case stored (Ecto + Meilisearch + Kuzu)
2. **Case Storage** - Multi-backend persistence with full-text search and graph indexing
3. **Run Initialization** - Create EpistemicRun + MCP context + select agents
4. **OSINT Collection** - Agents fetch data → IRResult records (osint_data type)
5. **IR Analysis** - Reasoning agents process OSINT → IRResult records (analysis type)
6. **Quality Validation** - Consistency checks and cross-validation (optional for MVP)
7. **Report Synthesis** - Aggregate all IRResults → EpistemicReport with markdown export
8. **Completion** - Mark run complete, broadcast to LiveView, enable export

### MCP Coordination

**6 MCP Topics**:
- `mcp:epistemic:init` - Run initialization broadcast
- `mcp:epistemic:osint_collection` - OSINT phase coordination
- `mcp:epistemic:ir_analysis` - Analysis phase coordination
- `mcp:epistemic:validation` - Quality validation phase
- `mcp:epistemic:synthesis` - Report synthesis phase
- `mcp:epistemic:complete` - Completion broadcast to UI

**Blackboard Integration**:
```elixir
# Create blackboard for run coordination
POST /api/mcp/exec → {tool: "blackboard.create", key: "epistemic_run:#{run_id}"}

# Append agent results
POST /api/mcp/exec → {tool: "blackboard.append", key: "epistemic_run:#{run_id}", value: ir_result}

# Read aggregated results
POST /api/mcp/exec → {tool: "blackboard.get", key: "epistemic_run:#{run_id}"}
```

### Agent Orchestration

**OSINT Fetchers** (3 agents):
- `email-intelligence-specialist` - Email breaches, reputation, WHOIS
- `osint-engines-specialist` - Multi-engine OSINT (Google, Bing, DuckDuckGo, etc.)
- `czech-business-intelligence-specialist` - Czech business registry (IČO lookup)

**IR/Reasoning** (2 agents):
- `risk-intelligence-commander` - Risk assessment and scoring
- `identity-intelligence-commander` - Identity verification and correlation

**Report Synthesis**:
- `ReportBuilderModule` - Aggregates IRResults into coherent EpistemicReport

### Database Schema

**investigation_cases**:
```elixir
id: uuid (PK)
identifier: string (unique, required)      # Email, IČO, phone, URL, IP, etc.
identifier_type: enum                      # :email, :ico, :phone, :url, :domain, :ip, :person
status: enum                               # :pending, :active, :completed, :archived
priority: enum                             # :low, :normal, :high, :urgent
metadata: jsonb (GIN indexed)
assigned_to: string
tags: array<string> (GIN indexed)
inserted_at, updated_at: datetime
```

**epistemic_runs**:
```elixir
id: uuid (PK)
case_id: uuid (FK → investigation_cases)
status: enum                              # 9 states (pending → completed/failed/cancelled)
progress: jsonb                           # {current_phase, completion_pct, agents_active, artifacts_collected}
mcp_context: jsonb                        # {blackboard_key, society_id, run_metadata}
agents_used: array<string>
error_message: text
started_at, completed_at: datetime
duration_ms: integer
metadata: jsonb
```

**ir_results**:
```elixir
id: uuid (PK)
run_id: uuid (FK → epistemic_runs)
agent_id: string (required)
result_type: enum                         # :osint_data, :analysis, :evidence, :metadata
osint_data: jsonb (GIN indexed)
analysis: jsonb (GIN indexed)
evidence: jsonb (GIN indexed)
confidence_score: float
timestamp: datetime
metadata: jsonb
```

**epistemic_reports**:
```elixir
id: uuid (PK)
run_id: uuid (FK → epistemic_runs, unique)
summary: text (required)
sources: jsonb                            # Array of source objects with URLs, timestamps
risk_assessment: jsonb                    # {level, factors, mitigation, score}
evidence: jsonb                           # Array of evidence objects
recommendations: jsonb                    # Array of recommendation objects
confidence_score: float
generated_at: datetime
```

### Usage Examples

**Create Investigation Case**:
```elixir
alias Prismatic.Investigations

# Create case for email investigation
{:ok, case} = Investigations.create_case(%{
  identifier: "jan.hladik@example.com",
  identifier_type: :email,
  priority: :high,
  tags: ["osint", "email-investigation"]
})

# Start epistemic run
{:ok, run} = Investigations.start_epistemic_run(case)
# => %EpistemicRun{status: :pending, progress: %{completion_pct: 0, ...}}
```

**Orchestrate OSINT Collection**:
```elixir
# Update run progress (would be called by RunCoordinator)
{:ok, run} = Investigations.update_run_progress(run, :osint_collection, 35, %{
  agents_active: ["osint-engines-specialist", "email-intelligence-specialist"],
  artifacts_collected: 12
})
```

**Create IR Results from Agents**:
```elixir
# Agent "osint-engines-specialist" creates OSINT result
{:ok, result1} = Investigations.create_ir_result(%{
  run_id: run.id,
  agent_id: "osint-engines-specialist",
  result_type: :osint_data,
  osint_data: %{
    domain_info: %{registrar: "...", nameservers: [...]},
    social_profiles: [...],
    email_breaches: [...]
  },
  confidence_score: 0.87
})

# Agent "risk-intelligence-commander" creates analysis
{:ok, result2} = Investigations.create_ir_result(%{
  run_id: run.id,
  agent_id: "risk-intelligence-commander",
  result_type: :analysis,
  analysis: %{
    risk_level: :medium,
    risk_factors: ["exposed email breach", "domain registration anomaly"],
    risk_score: 0.63
  },
  confidence_score: 0.92
})
```

**Complete Run and Generate Report**:
```elixir
# Mark run as completed
{:ok, run} = Investigations.complete_run(run)

# Synthesize final report
{:ok, report} = Investigations.create_report(%{
  run_id: run.id,
  summary: "Comprehensive OSINT investigation completed for jan.hladik@example.com. Found 3 email breaches, 2 social profiles, domain registration in Czech Republic.",
  sources: [
    %{type: "haveibeenpwned", url: "...", timestamp: "2025-11-14T10:30:00Z"},
    %{type: "czech_business_registry", url: "...", timestamp: "2025-11-14T10:35:00Z"}
  ],
  risk_assessment: %{
    level: :medium,
    factors: ["Email exposed in 3 breaches", "Domain registration recent"],
    mitigation: ["Enable 2FA", "Monitor for phishing"],
    score: 0.65
  },
  evidence: [
    %{type: "breach", source: "LinkedIn 2021", severity: "high"},
    %{type: "domain", source: "WHOIS", data: %{...}}
  ],
  recommendations: [
    %{priority: "high", action: "Enable multi-factor authentication"},
    %{priority: "medium", action: "Monitor email for suspicious activity"}
  ],
  confidence_score: 0.85
})

# Export to markdown
markdown = Prismatic.Investigations.EpistemicReport.to_markdown(report)
# => "# Epistemic OSINT Report\n\n**Generated**: 2025-11-14 ...\n\n## Summary\n..."
```

**Query Investigations**:
```elixir
# List all cases
cases = Investigations.list_cases()

# List with filters
high_priority_cases = Investigations.list_cases(priority: :high, status: :active)

# Get case with all runs
case_with_runs = Investigations.get_case_with_runs(case.id)

# Get run with all results and report
run_with_data = Investigations.get_run_with_results(run.id)

# List IR results with filters
osint_results = Investigations.list_ir_results(run.id, result_type: :osint_data)
```

### Implementation Status (Wave 1 Complete - Nov 14, 2025)

**✅ Wave 1: Database Foundation** (70 min):
- A.1: Migrations verified (4 tables with indexes and constraints)
- A.2: Migrations executed successfully
- A.3: Ecto associations added (6 relationships)
- A.4: Context functions created (19 CRUD operations)
- BONUS: DateTime precision bug fix (13 locations)

**⏳ Wave 2: Orchestration & UI** (175-205 min) - Ready:
- BRAVO SQUAD: RunCoordinator GenServer + MCP integration
- CHARLIE SQUAD: 5 LiveView pages (Cases table, Case detail, Run progress, Export)

**⏳ Wave 3: Testing & Quality** (200-500 min):
- E2E tests, unit tests, LiveView tests
- Process.sleep and String.to_atom quality fixes

**⏳ Wave 4: Integration** (95 min):
- Integration testing with mock agents
- UI walkthrough and performance verification

### Critical Bug Fix (Wave 1)

**DateTime Precision Mismatch**:
- **Problem**: Ecto `:utc_datetime` requires `:second` precision, `DateTime.utc_now()` returns `:microsecond`
- **Solution**: Applied `DateTime.truncate(:second)` to all `DateTime.utc_now()` calls
- **Locations**: 13 fixes across 4 schemas (Case, EpistemicRun, IRResult, EpistemicReport)
- **Impact**: Production-critical - prevents runtime database errors

### Related Documentation

**Session Context**:
- Wave 1 Complete: `.claude/session-context/2025-11-14-epistemic-osint-wave1-complete-session.md`
- Specification: `.claude/session-context/2025-11-14-epistemic-osint-mvp-specification-session.md`

**Implementation Files**:
- `lib/prismatic/investigations/case.ex`
- `lib/prismatic/investigations/epistemic_run.ex`
- `lib/prismatic/investigations/ir_result.ex`
- `lib/prismatic/investigations/epistemic_report.ex`
- `lib/prismatic/investigations.ex` (context with 19 functions)
- `priv/repo/migrations/20251113232647_create_investigation_tables.exs`

**UI Files** (Wave 2 - pending):
- `lib/prismatic_web/live/case_detail_live.ex`
- `lib/prismatic_web/live/epistemic_run_live.ex`
- `lib/prismatic_web/components/case_form_component.ex`
- `lib/prismatic_web/controllers/export_controller.ex`

---

_This documentation covers the main API and coordination layer of Prismatic Storage, providing unified access to multiple storage backends._

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
