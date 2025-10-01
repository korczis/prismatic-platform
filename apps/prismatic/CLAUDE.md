# CLAUDE.md - Prismatic Core Application

## Overview

`prismatic` is the core business logic application of the Prismatic Platform. It implements a sophisticated multi-domain system leveraging advanced Elixir/OTP patterns including:

- **Domain-Driven Design** with 8+ major domains (LLM, OSINT, Agents, Storage, Crawlers, Registries, Prompts, Property Intelligence)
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

#### 1. Main API (`PrismaticStorage`)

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
├── storage/                    # Storage Domain
│   ├── supervisor.ex           # Domain supervisor
│   └── telemetry_supervisor.ex # Metrics collection
│
├── crawler/                    # Web Crawler Domain
│   └── supervisor.ex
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

## Links

- **[Main Project Documentation](../../CLAUDE.md)** - Overall project architecture
- **[Core Traits Documentation](../prismatic_storage_core/CLAUDE.md)** - Foundation layer
- **[Web Interface Documentation](../prismatic_web/CLAUDE.md)** - User interface
- **[ETS Adapter Documentation](../prismatic_storage_ets/CLAUDE.md)** - In-memory storage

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

---

_This documentation covers the main API and coordination layer of Prismatic Storage, providing unified access to multiple storage backends._