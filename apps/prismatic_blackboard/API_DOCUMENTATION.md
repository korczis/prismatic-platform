# Prismatic Blackboard API Documentation

**Version**: 1.0.0
**Date**: November 16, 2025
**Status**: Production Ready

## Table of Contents

1. [Overview](#overview)
2. [Architecture](#architecture)
3. [Core Modules](#core-modules)
   - [Query.Builder](#querybuilder)
   - [Query.Optimizer](#queryoptimizer)
   - [Query.Executor](#queryexecutor)
   - [Memory](#memory)
   - [ProductionErrorHandling](#productionerrorhandling)
   - [Telemetry](#telemetry)
4. [Usage Examples](#usage-examples)
5. [Performance Guidelines](#performance-guidelines)
6. [Error Handling](#error-handling)
7. [Configuration](#configuration)
8. [Testing](#testing)

---

## Overview

Prismatic Blackboard is a high-performance, production-ready knowledge management system inspired by the biological memory architecture. It provides a comprehensive suite of tools for storing, querying, and managing complex data structures with enterprise-grade reliability and observability.

### Key Features

- **Biological Memory Architecture**: 5-tier memory system (hot/warm/cold/pattern/stats)
- **Query Builder**: Fluent API for constructing complex queries
- **Intelligent Optimization**: Cost-based query optimization with automatic tier pruning
- **High-Performance Execution**: Multi-strategy execution engine with parallel processing
- **Production Hardening**: Circuit breakers, exponential backoff, graceful degradation
- **Comprehensive Observability**: Real-time telemetry with Prometheus/StatsD export

---

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    Query Interface                          │
├─────────────────────────────────────────────────────────────┤
│  Query.Builder  │  Query.Optimizer  │  Query.Executor     │
├─────────────────────────────────────────────────────────────┤
│                     Memory Layer                            │
│    Hot    │    Warm    │    Cold    │ Pattern │   Stats    │
├─────────────────────────────────────────────────────────────┤
│         Production Infrastructure                           │
│  Error Handling  │  Telemetry  │  Circuit Breakers        │
└─────────────────────────────────────────────────────────────┘
```

---

## Core Modules

### Query.Builder

The Query.Builder module provides a fluent API for constructing complex queries with type safety and validation.

#### Key Functions

##### `new/0`

Creates a new empty query builder.

```elixir
@spec new() :: %PrismaticBlackboard.Query.Builder{}
```

**Example**:
```elixir
query = PrismaticBlackboard.Query.Builder.new()
```

##### `where/2` and `where/3`

Add conditions to the query with support for 12 comparison operators.

```elixir
@spec where(query(), atom(), term()) :: query()
@spec where(query(), atom(), operator(), term()) :: query()
```

**Supported Operators**:
- `:eq` - Equals
- `:ne` - Not equals
- `:gt` - Greater than
- `:gte` - Greater than or equal
- `:lt` - Less than
- `:lte` - Less than or equal
- `:in` - Value in list
- `:nin` - Value not in list
- `:regex` - Regular expression match
- `:exists` - Field exists
- `:size` - Array/list size
- `:contains` - Contains substring/element

**Examples**:
```elixir
query = Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.where(:priority, :gte, "medium")
        |> Builder.where(:tags, :in, ["urgent", "critical"])
```

##### `and_where/2`, `or_where/2`, `not_where/2`

Logical operators for complex query conditions with unlimited nesting.

```elixir
@spec and_where(query(), [condition()]) :: query()
@spec or_where(query(), [condition()]) :: query()
@spec not_where(query(), condition()) :: query()
```

**Example**:
```elixir
query = Builder.new()
        |> Builder.where(:type, "task")
        |> Builder.or_where([
          Builder.condition(:urgent, true),
          Builder.condition(:deadline, :lt, DateTime.utc_now())
        ])
```

##### `memory_tiers/2`

Select specific memory tiers for targeted querying.

```elixir
@spec memory_tiers(query(), [memory_tier()]) :: query()
```

**Memory Tiers**:
- `:hot` - Last 1 hour, <1ms access
- `:warm` - Last 24 hours, <5ms access
- `:cold` - Last 30 days, <50ms access
- `:pattern` - Learned patterns, <10ms access
- `:stats` - Aggregated statistics, <5ms access

**Example**:
```elixir
query = Builder.new()
        |> Builder.memory_tiers([:hot, :warm])
        |> Builder.where(:type, "investigation")
```

##### Temporal Filters

Time-based filtering with optimized performance.

```elixir
@spec within_hours(query(), non_neg_integer()) :: query()
@spec within_days(query(), non_neg_integer()) :: query()
@spec since(query(), DateTime.t()) :: query()
@spec until(query(), DateTime.t()) :: query()
```

**Examples**:
```elixir
# Last 24 hours
query = Builder.new() |> Builder.within_hours(24)

# Since specific date
query = Builder.new() |> Builder.since(~U[2024-01-01 00:00:00Z])

# Combined temporal filters
query = Builder.new()
        |> Builder.since(start_date)
        |> Builder.until(end_date)
```

##### Aggregations

Statistical operations with aliasing support.

```elixir
@spec count(query()) :: query()
@spec sum(query(), atom()) :: query()
@spec avg(query(), atom()) :: query()
@spec min(query(), atom()) :: query()
@spec max(query(), atom()) :: query()
@spec group_by(query(), [atom()]) :: query()
```

**Example**:
```elixir
query = Builder.new()
        |> Builder.where(:type, "metric")
        |> Builder.group_by([:category])
        |> Builder.avg(:value)
        |> Builder.count()
```

##### Ordering and Pagination

Result ordering and pagination with validation.

```elixir
@spec order_by(query(), atom(), :asc | :desc) :: query()
@spec limit(query(), non_neg_integer()) :: query()
@spec skip(query(), non_neg_integer()) :: query()
```

**Example**:
```elixir
query = Builder.new()
        |> Builder.where(:status, "pending")
        |> Builder.order_by(:priority, :desc)
        |> Builder.order_by(:created_at, :desc)
        |> Builder.limit(100)
        |> Builder.skip(50)
```

##### Search

Full-text search with fuzzy matching.

```elixir
@spec search(query(), binary()) :: query()
@spec search(query(), binary(), keyword()) :: query()
```

**Search Options**:
- `:fuzzy` - Enable fuzzy matching (default: false)
- `:min_score` - Minimum relevance score (default: 0.0)
- `:fields` - Fields to search (default: all)

**Example**:
```elixir
query = Builder.new()
        |> Builder.search("user authentication", fuzzy: true, min_score: 0.5)
```

##### Compilation and Validation

Query compilation with comprehensive validation.

```elixir
@spec compile!(query()) :: compiled_query() | no_return()
@spec compile(query()) :: {:ok, compiled_query()} | {:error, term()}
```

**Example**:
```elixir
compiled_query = Builder.new()
                |> Builder.where(:status, "active")
                |> Builder.compile!()
```

---

### Query.Optimizer

The Query.Optimizer module provides intelligent optimization strategies for maximum performance.

#### Key Functions

##### `optimize/2`

Optimize a compiled query with configurable strategies.

```elixir
@spec optimize(compiled_query(), keyword()) :: {:ok, optimized_query()} | {:error, term()}
```

**Optimization Options**:
- `:enable_tier_pruning` - Automatic tier selection (default: true)
- `:enable_parallel_scan` - Parallel execution (default: true)
- `:prefer_hot_tier` - Prioritize hot tier (default: false)
- `:max_memory_tiers` - Maximum tiers to scan (default: 5)

**Example**:
```elixir
{:ok, optimized} = Optimizer.optimize(compiled_query,
  enable_tier_pruning: true,
  enable_parallel_scan: true,
  max_memory_tiers: 3
)
```

#### Optimization Strategies

##### Selectivity Reordering

Automatically reorders conditions by selectivity for optimal performance:
- `eq` (equality) - Most selective
- `gt`, `lt`, `gte`, `lte` (range) - High selectivity
- `in`, `nin` (membership) - Medium selectivity
- `regex` (pattern matching) - Low selectivity
- `exists` (field presence) - Least selective

##### Tier Pruning

Intelligent tier selection based on temporal filters:
- **Last 1 hour** → Hot tier only (66% cost reduction)
- **Last 24 hours** → Hot + Warm tiers (33% cost reduction)
- **No temporal filter** → All tiers

##### Execution Planning

Cost-based execution strategy selection:
- **Sequential**: Single tier or limited results
- **Parallel**: Multi-tier scanning without limits
- **Adaptive**: Dynamic strategy based on intermediate results

#### Performance Hints

The optimizer provides actionable performance recommendations:

```elixir
{:ok, optimized} = Optimizer.optimize(query)
hints = optimized.performance_hints

# Example hints:
# ["Add LIMIT for large result sets",
#  "Add temporal filters for all-tier queries",
#  "Use selective conditions vs exists"]
```

---

### Query.Executor

The Query.Executor module handles query execution with multiple strategies and comprehensive error handling.

#### Key Functions

##### `execute/2`

Execute an optimized query with automatic strategy selection.

```elixir
@spec execute(pid(), optimized_query()) :: {:ok, query_result()} | {:error, term()}
```

**Example**:
```elixir
{:ok, results} = Executor.execute(executor_pid, optimized_query)

IO.inspect(results.frames)        # Retrieved data
IO.inspect(results.total_count)   # Total matching records
IO.inspect(results.statistics)    # Execution statistics
```

##### `plan/1`

Generate an execution plan without executing.

```elixir
@spec plan(optimized_query()) :: {:ok, execution_plan()} | {:error, term()}
```

**Example**:
```elixir
{:ok, plan} = Executor.plan(optimized_query)

IO.inspect(plan.strategy)         # :sequential | :parallel | :adaptive
IO.inspect(plan.memory_tiers)     # Tiers to scan
IO.inspect(plan.estimated_cost)   # Performance estimate
```

#### Execution Strategies

##### Sequential Execution

Processes tiers one by one with early termination for LIMIT queries:

- **Best for**: Single tier queries, limited results
- **Performance**: Lowest latency for small result sets
- **Resource usage**: Minimal memory footprint

##### Parallel Execution

Concurrent tier scanning with Task.async_stream:

- **Best for**: Multi-tier queries, large result sets
- **Performance**: Higher throughput for complex queries
- **Resource usage**: Higher memory and CPU usage

##### Adaptive Execution

Dynamic strategy switching based on intermediate results:

- **Best for**: Unpredictable query patterns
- **Performance**: Balanced latency and throughput
- **Resource usage**: Adaptive to query complexity

#### Query Result Structure

```elixir
%{
  frames: [frame(), ...],           # Retrieved data
  total_count: non_neg_integer(),   # Total matching records
  execution_time_ms: float(),       # Query execution time
  strategy: execution_strategy(),   # Strategy used
  tiers_scanned: [memory_tier()],  # Tiers accessed
  statistics: %{                    # Detailed statistics
    records_scanned: integer(),
    records_filtered: integer(),
    cache_hits: integer(),
    cache_misses: integer()
  },
  metadata: map()                   # Additional query metadata
}
```

---

### Memory

The Memory module implements the biological memory architecture with automatic lifecycle management.

#### Key Functions

##### `start_link/1`

Start the memory system with optional configuration.

```elixir
@spec start_link(keyword()) :: GenServer.on_start()
```

**Configuration Options**:
- `:name` - GenServer name (default: `__MODULE__`)
- `:breathing_interval` - Breathing cycle interval in ms (default: 300_000)

**Example**:
```elixir
{:ok, memory_pid} = Memory.start_link([
  name: :blackboard_memory,
  breathing_interval: 60_000  # 1 minute cycles
])
```

##### `put/2`

Store a memory frame with automatic tier assignment.

```elixir
@spec put(GenServer.server(), memory_frame()) :: :ok | {:error, term()}
```

**Memory Frame Structure**:
```elixir
%{
  id: "unique-frame-id",           # Required: Unique identifier
  type: :task | :event | :result, # Required: Frame type
  data: %{...},                    # Required: Frame data
  created_at: DateTime.t(),        # Optional: Creation time
  metadata: %{...}                 # Optional: Additional metadata
}
```

**Example**:
```elixir
frame = %{
  id: "investigation-001",
  type: :investigation,
  data: %{
    status: "active",
    assignee: "agent-007",
    priority: "high",
    details: %{
      target: "suspicious-activity",
      location: "network-segment-a"
    }
  },
  created_at: DateTime.utc_now(),
  metadata: %{
    source: "threat-detection",
    classification: "confidential"
  }
}

:ok = Memory.put(memory_pid, frame)
```

##### `get/2`

Retrieve a memory frame by ID with access tracking.

```elixir
@spec get(GenServer.server(), String.t()) :: {:ok, memory_frame()} | {:error, :not_found}
```

**Example**:
```elixir
{:ok, frame} = Memory.get(memory_pid, "investigation-001")

IO.inspect(frame.access_count)    # Incremented on each access
IO.inspect(frame.last_accessed)   # Updated to current time
```

##### `delete/2`

Remove a memory frame from all tiers.

```elixir
@spec delete(GenServer.server(), String.t()) :: :ok
```

**Example**:
```elixir
:ok = Memory.delete(memory_pid, "investigation-001")
```

##### `trigger_breathing_cycle/1`

Manually trigger a breathing cycle for maintenance operations.

```elixir
@spec trigger_breathing_cycle(GenServer.server()) :: :ok
```

**Example**:
```elixir
:ok = Memory.trigger_breathing_cycle(memory_pid)
```

##### `get_statistics/1`

Retrieve comprehensive memory system statistics.

```elixir
@spec get_statistics(GenServer.server()) :: memory_statistics()
```

**Statistics Structure**:
```elixir
%{
  hot_count: non_neg_integer(),        # Frames in hot tier
  warm_count: non_neg_integer(),       # Frames in warm tier
  cold_count: non_neg_integer(),       # Frames in cold tier
  pattern_count: non_neg_integer(),    # Learned patterns
  stats_count: non_neg_integer(),      # Aggregated statistics
  total_count: non_neg_integer(),      # Total active frames
  total_memory_bytes: non_neg_integer(), # Memory usage
  breathing_cycles: non_neg_integer(), # Completed cycles
  last_breathing_cycle: DateTime.t()   # Last cycle time
}
```

**Example**:
```elixir
stats = Memory.get_statistics(memory_pid)

IO.puts("Memory Usage: #{stats.total_memory_bytes} bytes")
IO.puts("Active Frames: #{stats.total_count}")
IO.puts("Cache Hit Rate: #{calculate_hit_rate(stats)}%")
```

#### Breathing Cycle Mechanics

The memory system performs automatic maintenance through breathing cycles:

##### Age-Based Transitions

1. **Hot → Warm**: Frames older than 1 hour
2. **Warm → Cold**: Frames older than 24 hours
3. **Cold → Eviction**: Frames older than 30 days

##### Capacity Enforcement

1. **Hot Tier**: Maximum 10,000 frames
2. **Warm Tier**: Maximum 100,000 frames
3. **Cold Tier**: Maximum 1,000,000 frames

When capacity is exceeded, oldest frames are moved to the next tier or evicted.

##### Statistics Updates

Each breathing cycle updates global statistics for monitoring and optimization.

---

### ProductionErrorHandling

The ProductionErrorHandling module provides Netflix-style resilience patterns for production stability.

#### Key Functions

##### `start_circuit_breaker/2`

Start a circuit breaker for protecting external service calls.

```elixir
@spec start_circuit_breaker(atom(), keyword()) :: {:ok, pid()}
```

**Circuit Breaker Options**:
- `:failure_threshold` - Failures before opening (default: 5)
- `:recovery_time_ms` - Time before retry (default: 30_000)
- `:timeout_ms` - Operation timeout (default: 10_000)

**Example**:
```elixir
{:ok, circuit_pid} = ProductionErrorHandling.start_circuit_breaker(
  :external_api,
  failure_threshold: 3,
  recovery_time_ms: 60_000,
  timeout_ms: 5_000
)
```

##### `call_with_circuit_breaker/3`

Execute a function with circuit breaker protection.

```elixir
@spec call_with_circuit_breaker(pid(), function(), keyword()) ::
  {:ok, term()} | {:error, term()}
```

**Example**:
```elixir
result = ProductionErrorHandling.call_with_circuit_breaker(
  circuit_pid,
  fn ->
    ExternalAPI.fetch_user_data(user_id)
  end,
  timeout: 10_000
)

case result do
  {:ok, data} ->
    # Process successful response
    handle_user_data(data)

  {:error, :circuit_open} ->
    # Circuit is open, use fallback
    get_cached_user_data(user_id)

  {:error, :timeout} ->
    # Request timed out
    {:error, "External service timeout"}

  {:error, {kind, reason}} ->
    # Function raised an exception
    Logger.error("External API error: #{inspect(reason)}")
    {:error, "Service unavailable"}
end
```

#### Circuit Breaker States

##### Closed State (Normal Operation)

- **Behavior**: All requests pass through
- **Transition**: Opens after reaching failure threshold
- **Monitoring**: Tracks failure count and timestamps

##### Open State (Service Protection)

- **Behavior**: All requests immediately rejected
- **Transition**: Moves to half-open after recovery time
- **Purpose**: Prevents cascade failures

##### Half-Open State (Testing Recovery)

- **Behavior**: Limited requests allowed through
- **Transition**: Closes on success, opens on failure
- **Purpose**: Graceful service recovery

##### `retry_with_backoff/2`

Retry failed operations with exponential backoff and jitter.

```elixir
@spec retry_with_backoff(function(), keyword()) :: {:ok, term()} | {:error, term()}
```

**Retry Options**:
- `:max_retries` - Maximum attempts (default: 3)
- `:base_delay` - Base delay in ms (default: 100)
- `:max_delay` - Maximum delay in ms (default: 10_000)
- `:jitter` - Add randomization (default: true)

**Example**:
```elixir
result = ProductionErrorHandling.retry_with_backoff(
  fn ->
    DatabaseConnection.query(sql, params)
  end,
  max_retries: 5,
  base_delay: 250,
  max_delay: 30_000,
  jitter: true
)

case result do
  {:ok, data} ->
    {:ok, data}

  {:error, {:max_retries_exceeded, last_error}} ->
    Logger.error("Database query failed after retries: #{inspect(last_error)}")
    {:error, "Database unavailable"}
end
```

#### Exponential Backoff Calculation

The retry mechanism uses exponential backoff with jitter to prevent thundering herd:

```
delay = min(base_delay * (2 ^ attempt), max_delay)

# With jitter (±25%):
jitter_amount = delay / 4
final_delay = delay + random(-jitter_amount, jitter_amount)
```

##### Degraded Mode Management

```elixir
@spec enable_degraded_mode(atom(), atom()) :: :ok
@spec disable_degraded_mode(atom()) :: :ok
```

**Example**:
```elixir
# Enable degraded mode
:ok = ProductionErrorHandling.enable_degraded_mode(:search_service, :high_latency)

# Application logic checks degraded mode
if Application.get_env(:app, :degraded_mode)[:search_service] do
  # Use simplified search
  perform_basic_search(query)
else
  # Use full-featured search
  perform_advanced_search(query)
end

# Disable when service recovers
:ok = ProductionErrorHandling.disable_degraded_mode(:search_service)
```

---

### Telemetry

The Telemetry module provides comprehensive observability with minimal performance overhead.

#### Key Functions

##### `start_link/1`

Start the telemetry system with configuration.

```elixir
@spec start_link(keyword()) :: {:ok, pid()}
```

**Telemetry Options**:
- `:sampling_rate` - Event sampling rate (default: 1.0)
- `:enable_prometheus` - Prometheus metrics (default: false)
- `:enable_statsd` - StatsD export (default: false)

**Example**:
```elixir
{:ok, telemetry_pid} = Telemetry.start_link([
  sampling_rate: 0.1,        # 10% sampling for high-throughput
  enable_prometheus: true,
  enable_statsd: true
])
```

##### `execute/3`

Emit telemetry events with measurements and metadata.

```elixir
@spec execute(event(), measurements(), metadata()) :: :ok
```

**Event Naming Convention**: `[:blackboard, :component, :action]`

**Example**:
```elixir
# Query execution event
Telemetry.execute(
  [:blackboard, :query, :executed],
  %{duration: 1500, rows_returned: 42},
  %{strategy: :parallel, tiers: [:hot, :warm]}
)

# Error event
Telemetry.execute(
  [:blackboard, :error, :circuit_breaker],
  %{},
  %{circuit: :external_api, event: :opened}
)

# Memory operation event
Telemetry.execute(
  [:blackboard, :memory, :breathing],
  %{duration: 250, frames_moved: 1500},
  %{from: :warm, to: :cold}
)
```

##### `measure/3`

Automatically measure function execution time.

```elixir
@spec measure(event(), (() -> term()), metadata()) :: term()
```

**Example**:
```elixir
result = Telemetry.measure(
  [:blackboard, :database, :query],
  fn ->
    expensive_database_operation(params)
  end,
  %{operation: :complex_join, table_count: 5}
)

# Automatically emits:
# [:blackboard, :database, :query, :success] on success
# [:blackboard, :database, :query, :error] on exception
```

##### `attach_handler/4`

Attach custom telemetry handlers for monitoring.

```elixir
@spec attach_handler(handler_id(), [event()], handler_function(), term()) ::
  :ok | {:error, term()}
```

**Example**:
```elixir
# Performance monitoring handler
Telemetry.attach_handler(
  :performance_monitor,
  [
    [:blackboard, :query, :executed],
    [:blackboard, :memory, :put],
    [:blackboard, :memory, :get]
  ],
  fn event, measurements, metadata, _config ->
    if measurements[:duration] > 1000 do
      Logger.warn("Slow operation detected",
        event: event,
        duration: measurements.duration,
        metadata: metadata
      )
    end
  end
)

# Alerting handler
Telemetry.attach_handler(
  :circuit_breaker_alerts,
  [[:blackboard, :error, :circuit_breaker]],
  fn _event, _measurements, metadata, _config ->
    if metadata[:event] == :opened do
      AlertingSystem.send_alert(:circuit_breaker_opened, metadata)
    end
  end
)
```

##### Export Formats

###### Prometheus Export

```elixir
@spec export_prometheus() :: binary()
```

**Example**:
```elixir
prometheus_metrics = Telemetry.export_prometheus()

# Output format:
# HELP blackboard_query_total Total number of queries executed
# TYPE blackboard_query_total counter
# blackboard_query_total 1250
#
# HELP blackboard_query_duration_seconds Query execution duration
# TYPE blackboard_query_duration_seconds histogram
# blackboard_query_duration_seconds_sum 45.7
# blackboard_query_duration_seconds_count 1250
```

###### StatsD Export

```elixir
@spec export_statsd() :: [binary()]
```

**Example**:
```elixir
statsd_metrics = Telemetry.export_statsd()

# Output format:
# ["blackboard.query.total:1250|c",
#  "blackboard.query.duration:36.56|ms",
#  "blackboard.error.total:15|c",
#  "blackboard.cache.hit_rate:87.5|g"]
```

##### Statistics Management

```elixir
@spec get_stats() :: map()
@spec reset_stats() :: :ok
```

**Example**:
```elixir
stats = Telemetry.get_stats()

%{
  query_count: 1250,
  query_duration_total: 45_700_000_000,  # nanoseconds
  query_duration_avg: 36_560_000,        # nanoseconds
  error_count: 15,
  memory_ops_count: 5200,
  circuit_breaker_opens: 2,
  cache_hit_rate: 87.5,                  # percentage
  tier_access_distribution: %{
    hot: 3800,
    warm: 1200,
    cold: 200
  }
}
```

---

## Usage Examples

### Complete Query Workflow

```elixir
# 1. Start all systems
{:ok, memory_pid} = Memory.start_link([])
{:ok, telemetry_pid} = Telemetry.start_link([])
{:ok, circuit_pid} = ProductionErrorHandling.start_circuit_breaker(:query_service)

# 2. Store some data
frames = [
  %{
    id: "inv-001",
    type: :investigation,
    data: %{status: "active", priority: "high", target: "user-123"},
    created_at: DateTime.utc_now()
  },
  %{
    id: "task-001",
    type: :task,
    data: %{status: "pending", assignee: "agent-007", deadline: DateTime.add(DateTime.utc_now(), 3600, :second)},
    created_at: DateTime.utc_now()
  }
]

Enum.each(frames, &Memory.put(memory_pid, &1))

# 3. Build a complex query
alias PrismaticBlackboard.Query.Builder

query = Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.or_where([
          Builder.condition(:priority, "high"),
          Builder.condition(:deadline, :lt, DateTime.add(DateTime.utc_now(), 7200, :second))
        ])
        |> Builder.memory_tiers([:hot, :warm])
        |> Builder.within_hours(24)
        |> Builder.order_by(:priority, :desc)
        |> Builder.order_by(:created_at, :desc)
        |> Builder.limit(50)

# 4. Optimize the query
compiled = Builder.compile!(query)
{:ok, optimized} = Optimizer.optimize(compiled, enable_tier_pruning: true)

IO.inspect(optimized.performance_hints)
# ["Query optimized for hot tier access", "Parallel execution recommended"]

# 5. Execute with circuit breaker protection
result = ProductionErrorHandling.call_with_circuit_breaker(
  circuit_pid,
  fn ->
    Executor.execute(nil, optimized)
  end
)

case result do
  {:ok, query_result} ->
    IO.puts("Found #{query_result.total_count} matching frames")
    IO.puts("Execution time: #{query_result.execution_time_ms}ms")
    IO.puts("Strategy used: #{query_result.strategy}")

    Enum.each(query_result.frames, fn frame ->
      IO.puts("- #{frame.id}: #{frame.data.status}")
    end)

  {:error, reason} ->
    IO.puts("Query failed: #{inspect(reason)}")
end

# 6. Monitor system health
memory_stats = Memory.get_statistics(memory_pid)
telemetry_stats = Telemetry.get_stats()

IO.puts("Memory usage: #{memory_stats.total_memory_bytes} bytes")
IO.puts("Query performance: #{telemetry_stats.query_duration_avg / 1_000_000}ms avg")
```

### High-Volume Data Processing

```elixir
defmodule DataProcessor do
  alias PrismaticBlackboard.{Memory, Telemetry, ProductionErrorHandling}

  def process_batch(data_batch) do
    # Use retry with backoff for resilience
    ProductionErrorHandling.retry_with_backoff(
      fn ->
        # Measure processing time
        Telemetry.measure(
          [:blackboard, :batch, :processing],
          fn ->
            process_batch_internal(data_batch)
          end,
          %{batch_size: length(data_batch)}
        )
      end,
      max_retries: 3,
      base_delay: 100,
      max_delay: 5000
    )
  end

  defp process_batch_internal(data_batch) do
    # Process each item with individual error handling
    results = Enum.map(data_batch, fn item ->
      case validate_and_store(item) do
        {:ok, frame_id} ->
          Telemetry.execute(
            [:blackboard, :data, :stored],
            %{},
            %{type: item.type, source: item.source}
          )
          {:ok, frame_id}

        {:error, reason} ->
          Telemetry.execute(
            [:blackboard, :data, :error],
            %{},
            %{reason: reason, type: item.type}
          )
          {:error, reason}
      end
    end)

    # Return batch processing summary
    {successes, failures} = Enum.split_with(results, &match?({:ok, _}, &1))

    %{
      processed: length(data_batch),
      successful: length(successes),
      failed: length(failures),
      success_rate: length(successes) / length(data_batch) * 100
    }
  end

  defp validate_and_store(item) do
    # Validation logic
    with :ok <- validate_required_fields(item),
         :ok <- validate_data_integrity(item),
         frame <- build_memory_frame(item),
         :ok <- Memory.put(memory_pid(), frame) do
      {:ok, frame.id}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  defp memory_pid, do: Process.whereis(:blackboard_memory)
end
```

### Real-time Monitoring Setup

```elixir
defmodule MonitoringSetup do
  alias PrismaticBlackboard.Telemetry

  def setup_monitoring do
    # Performance monitoring
    Telemetry.attach_handler(
      :performance_monitor,
      [
        [:blackboard, :query, :executed],
        [:blackboard, :memory, :breathing],
        [:blackboard, :batch, :processing]
      ],
      &handle_performance_event/4
    )

    # Error tracking
    Telemetry.attach_handler(
      :error_tracker,
      [
        [:blackboard, :error, :circuit_breaker],
        [:blackboard, :error, :retry],
        [:blackboard, :data, :error]
      ],
      &handle_error_event/4
    )

    # Health checks
    Telemetry.attach_handler(
      :health_monitor,
      [[:blackboard, :memory, :breathing]],
      &handle_health_event/4
    )
  end

  defp handle_performance_event(event, measurements, metadata, _config) do
    case {event, measurements} do
      {[:blackboard, :query, :executed], %{duration: duration}} when duration > 1000 ->
        Logger.warn("Slow query detected: #{duration}ms", metadata: metadata)

      {[:blackboard, :memory, :breathing], %{duration: duration}} when duration > 5000 ->
        Logger.warn("Slow breathing cycle: #{duration}ms", metadata: metadata)

      {[:blackboard, :batch, :processing], %{duration: duration}} ->
        batch_size = metadata[:batch_size] || 1
        items_per_second = batch_size / (duration / 1000)

        if items_per_second < 100 do
          Logger.warn("Slow batch processing: #{items_per_second} items/sec")
        end

      _ -> :ok
    end
  end

  defp handle_error_event(event, measurements, metadata, _config) do
    case event do
      [:blackboard, :error, :circuit_breaker] ->
        if metadata[:event] == :opened do
          AlertManager.send_alert(:circuit_breaker_opened, metadata)
        end

      [:blackboard, :error, :retry] ->
        if measurements[:attempt] >= 3 do
          AlertManager.send_alert(:high_retry_rate, metadata)
        end

      [:blackboard, :data, :error] ->
        ErrorTracker.record_error(metadata[:reason], metadata)

      _ -> :ok
    end
  end

  defp handle_health_event([:blackboard, :memory, :breathing], measurements, metadata, _config) do
    # Check memory health indicators
    if measurements[:frames_moved] > 10000 do
      Logger.info("Large memory reorganization: #{measurements.frames_moved} frames moved")
    end

    # Update health dashboard
    HealthDashboard.update_memory_stats(measurements, metadata)
  end
end
```

---

## Performance Guidelines

### Query Optimization Best Practices

#### 1. Use Selective Conditions First

```elixir
# ✅ Good: Selective condition first
query = Builder.new()
        |> Builder.where(:user_id, "specific-user")  # High selectivity
        |> Builder.where(:status, :ne, "archived")   # Lower selectivity

# ❌ Avoid: Non-selective condition first
query = Builder.new()
        |> Builder.where(:created_at, :exists)       # Low selectivity
        |> Builder.where(:user_id, "specific-user")  # High selectivity
```

#### 2. Apply Temporal Filters

```elixir
# ✅ Good: Temporal filter enables tier pruning
query = Builder.new()
        |> Builder.within_hours(6)        # Enables hot-tier optimization
        |> Builder.where(:status, "active")

# ✅ Better: Specific time range
query = Builder.new()
        |> Builder.since(start_time)
        |> Builder.until(end_time)
        |> Builder.where(:status, "active")
```

#### 3. Use Appropriate Memory Tiers

```elixir
# ✅ Good: Target specific tiers for recent data
query = Builder.new()
        |> Builder.memory_tiers([:hot, :warm])  # Skip cold tier
        |> Builder.where(:urgent, true)

# ✅ Good: Use all tiers for historical analysis
query = Builder.new()
        |> Builder.memory_tiers([:hot, :warm, :cold])
        |> Builder.within_days(30)
        |> Builder.group_by([:type])
        |> Builder.count()
```

#### 4. Limit Result Sets

```elixir
# ✅ Good: Always use LIMIT for large queries
query = Builder.new()
        |> Builder.where(:status, "pending")
        |> Builder.order_by(:priority, :desc)
        |> Builder.limit(1000)  # Prevent memory exhaustion

# ✅ Good: Pagination for large datasets
query = Builder.new()
        |> Builder.where(:type, "event")
        |> Builder.order_by(:created_at, :desc)
        |> Builder.limit(100)
        |> Builder.skip(page * 100)
```

### Memory Management

#### 1. Frame Size Optimization

```elixir
# ✅ Good: Compact frame structure
frame = %{
  id: "compact-id",
  type: :event,
  data: %{
    status: "active",      # Use short strings
    priority: 1,           # Use integers vs strings
    tags: ["urgent"]       # Minimal arrays
  }
}

# ❌ Avoid: Large embedded data
frame = %{
  id: "large-frame",
  type: :event,
  data: %{
    status: "active",
    large_document: File.read!("large-file.json"),  # Store reference instead
    computed_fields: calculate_all_metrics()        # Compute on demand
  }
}
```

#### 2. Breathing Cycle Tuning

```elixir
# Production configuration for high-load systems
{:ok, memory_pid} = Memory.start_link([
  breathing_interval: 60_000,  # More frequent for high churn
  # Custom capacity limits via environment
])

# Development configuration
{:ok, memory_pid} = Memory.start_link([
  breathing_interval: 300_000,  # Default 5 minutes
])
```

### Error Handling Tuning

#### 1. Circuit Breaker Configuration

```elixir
# High-availability service
{:ok, circuit_pid} = ProductionErrorHandling.start_circuit_breaker(
  :critical_service,
  failure_threshold: 3,     # Open quickly
  recovery_time_ms: 10_000, # Recover quickly
  timeout_ms: 2_000         # Fail fast
)

# Batch processing service
{:ok, circuit_pid} = ProductionErrorHandling.start_circuit_breaker(
  :batch_service,
  failure_threshold: 10,    # More tolerant
  recovery_time_ms: 60_000, # Longer recovery
  timeout_ms: 30_000        # Longer timeout
)
```

#### 2. Retry Strategy Tuning

```elixir
# Database operations - aggressive retry
result = ProductionErrorHandling.retry_with_backoff(
  fn -> database_operation() end,
  max_retries: 5,
  base_delay: 50,
  max_delay: 5_000,
  jitter: true
)

# External API - conservative retry
result = ProductionErrorHandling.retry_with_backoff(
  fn -> external_api_call() end,
  max_retries: 3,
  base_delay: 500,
  max_delay: 30_000,
  jitter: true
)
```

### Telemetry Performance

#### 1. Sampling Configuration

```elixir
# High-throughput system - reduced sampling
{:ok, telemetry_pid} = Telemetry.start_link([
  sampling_rate: 0.01,  # 1% sampling
  enable_prometheus: true
])

# Development/debugging - full sampling
{:ok, telemetry_pid} = Telemetry.start_link([
  sampling_rate: 1.0,   # 100% sampling
  enable_prometheus: true,
  enable_statsd: true
])
```

#### 2. Selective Event Emission

```elixir
# ✅ Good: Emit important events with context
Telemetry.execute(
  [:blackboard, :query, :executed],
  %{duration: duration, rows: row_count},
  %{strategy: strategy, complexity: :high}
)

# ✅ Good: Batch statistics instead of per-item events
if batch_complete do
  Telemetry.execute(
    [:blackboard, :batch, :completed],
    %{
      duration: total_duration,
      items_processed: batch_size,
      success_rate: success_rate
    }
  )
end
```

---

## Error Handling

### Error Categories

#### 1. Validation Errors

```elixir
# Query validation errors
case Builder.compile(query) do
  {:ok, compiled} ->
    # Continue processing

  {:error, {:validation_error, :empty_conditions}} ->
    {:error, "Query must have at least one condition"}

  {:error, {:validation_error, :invalid_tier, tier}} ->
    {:error, "Invalid memory tier: #{tier}"}

  {:error, {:validation_error, :invalid_operator, op}} ->
    {:error, "Unsupported operator: #{op}"}
end
```

#### 2. Execution Errors

```elixir
# Query execution errors
case Executor.execute(pid, optimized_query) do
  {:ok, results} ->
    {:ok, results}

  {:error, :timeout} ->
    {:error, "Query execution timeout"}

  {:error, :memory_pressure} ->
    {:error, "Insufficient memory for query execution"}

  {:error, {:tier_unavailable, tier}} ->
    {:error, "Memory tier #{tier} is currently unavailable"}
end
```

#### 3. System Errors

```elixir
# Memory system errors
case Memory.put(memory_pid, frame) do
  :ok ->
    {:ok, frame.id}

  {:error, :capacity_exceeded} ->
    Logger.warn("Memory capacity exceeded, triggering emergency breathing cycle")
    Memory.trigger_breathing_cycle(memory_pid)
    {:error, "System temporarily overloaded"}

  {:error, :invalid_frame} ->
    {:error, "Frame validation failed"}
end
```

#### 4. Network/External Errors

```elixir
# Circuit breaker handling
result = ProductionErrorHandling.call_with_circuit_breaker(
  circuit_pid,
  fn -> external_service_call() end
)

case result do
  {:ok, data} ->
    {:ok, data}

  {:error, :circuit_open} ->
    # Use degraded service or cached data
    case get_cached_data() do
      {:ok, cached} ->
        Logger.info("Using cached data due to circuit breaker")
        {:ok, cached}
      nil ->
        {:error, "Service temporarily unavailable"}
    end

  {:error, :timeout} ->
    {:error, "External service timeout"}

  {:error, {exception_type, reason}} ->
    Logger.error("External service error: #{exception_type} - #{inspect(reason)}")
    {:error, "External service error"}
end
```

### Error Recovery Strategies

#### 1. Graceful Degradation

```elixir
defmodule QueryService do
  def execute_query(query_params) do
    with {:ok, compiled} <- compile_query(query_params),
         {:ok, optimized} <- optimize_query(compiled),
         {:ok, results} <- execute_optimized_query(optimized) do
      {:ok, results}
    else
      {:error, :optimization_failed} ->
        # Fallback: Execute without optimization
        Logger.warn("Query optimization failed, using basic execution")
        execute_basic_query(compiled)

      {:error, :memory_pressure} ->
        # Fallback: Use simplified query
        Logger.warn("Memory pressure detected, using simplified query")
        execute_simplified_query(query_params)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp execute_simplified_query(params) do
    # Simple query with minimal memory usage
    basic_query = Builder.new()
                  |> Builder.memory_tiers([:hot])  # Hot tier only
                  |> Builder.limit(100)            # Strict limit
                  |> add_essential_conditions(params)

    case Builder.compile(basic_query) do
      {:ok, compiled} -> execute_basic_query(compiled)
      error -> error
    end
  end
end
```

#### 2. Automatic Recovery

```elixir
defmodule MemoryManager do
  def handle_capacity_exceeded(memory_pid) do
    Logger.warn("Memory capacity exceeded, initiating recovery procedures")

    # 1. Trigger immediate breathing cycle
    :ok = Memory.trigger_breathing_cycle(memory_pid)

    # 2. Wait for completion
    :timer.sleep(1000)

    # 3. Check if space was freed
    stats = Memory.get_statistics(memory_pid)

    if stats.total_count > 900_000 do  # Still at 90% capacity
      # 4. Enable emergency mode
      Logger.warn("Enabling emergency memory mode")
      enable_emergency_memory_mode()

      # 5. Clear oldest cold tier data
      clear_oldest_cold_frames(memory_pid, 100_000)
    end

    Logger.info("Memory recovery completed", new_count: stats.total_count)
  end

  defp enable_emergency_memory_mode do
    # Reduce breathing cycle interval
    # Increase eviction aggressiveness
    # Disable non-essential operations
    Application.put_env(:blackboard, :emergency_mode, true)
  end
end
```

#### 3. Monitoring and Alerting

```elixir
defmodule ErrorMonitor do
  def setup_error_monitoring do
    # Monitor error rates
    Telemetry.attach_handler(
      :error_rate_monitor,
      [
        [:blackboard, :query, :error],
        [:blackboard, :memory, :error],
        [:blackboard, :error, :circuit_breaker]
      ],
      &handle_error_rate/4
    )

    # Monitor system health
    :timer.apply_interval(60_000, __MODULE__, :check_system_health, [])
  end

  defp handle_error_rate(event, measurements, metadata, _config) do
    # Track error rate over time windows
    ErrorRateTracker.record_error(event, measurements, metadata)

    # Check if error rate exceeds threshold
    current_rate = ErrorRateTracker.get_error_rate(:minute)

    if current_rate > 0.05 do  # 5% error rate threshold
      Logger.error("High error rate detected: #{current_rate * 100}%")
      AlertManager.send_alert(:high_error_rate, %{rate: current_rate})

      # Consider enabling degraded mode
      if current_rate > 0.10 do  # 10% error rate
        Logger.error("Critical error rate, enabling degraded mode")
        ProductionErrorHandling.enable_degraded_mode(:query_service, :high_error_rate)
      end
    end
  end

  def check_system_health do
    # Memory health check
    memory_stats = Memory.get_statistics(memory_pid())

    if memory_stats.total_count > 800_000 do  # 80% capacity
      Logger.warn("High memory usage: #{memory_stats.total_count} frames")
    end

    # Query performance check
    telemetry_stats = Telemetry.get_stats()
    avg_duration_ms = telemetry_stats.query_duration_avg / 1_000_000

    if avg_duration_ms > 1000 do  # 1 second average
      Logger.warn("Slow query performance: #{avg_duration_ms}ms average")
    end
  end
end
```

---

## Configuration

### Environment Configuration

#### Development Environment

```elixir
# config/dev.exs
config :prismatic_blackboard,
  memory: [
    breathing_interval: 300_000,  # 5 minutes
    hot_max_frames: 1_000,        # Smaller for dev
    warm_max_frames: 10_000,
    cold_max_frames: 100_000
  ],
  telemetry: [
    sampling_rate: 1.0,           # Full sampling in dev
    enable_prometheus: true,
    enable_statsd: false
  ],
  error_handling: [
    default_failure_threshold: 10,    # More tolerant in dev
    default_recovery_time_ms: 5_000,  # Faster recovery
    default_timeout_ms: 30_000        # Longer timeout for debugging
  ]
```

#### Test Environment

```elixir
# config/test.exs
config :prismatic_blackboard,
  memory: [
    breathing_interval: 1_000,    # 1 second for fast tests
    hot_max_frames: 100,
    warm_max_frames: 1_000,
    cold_max_frames: 10_000
  ],
  telemetry: [
    sampling_rate: 0.1,           # Minimal sampling in tests
    enable_prometheus: false,
    enable_statsd: false
  ],
  error_handling: [
    default_failure_threshold: 3,
    default_recovery_time_ms: 100,
    default_timeout_ms: 1_000
  ]
```

#### Production Environment

```elixir
# config/prod.exs
config :prismatic_blackboard,
  memory: [
    breathing_interval: 300_000,  # 5 minutes
    hot_max_frames: 50_000,       # Larger for production
    warm_max_frames: 500_000,
    cold_max_frames: 5_000_000
  ],
  telemetry: [
    sampling_rate: 0.01,          # 1% sampling for performance
    enable_prometheus: true,
    enable_statsd: true,
    export_interval: 60_000       # Export every minute
  ],
  error_handling: [
    default_failure_threshold: 5,
    default_recovery_time_ms: 30_000,
    default_timeout_ms: 10_000
  ],
  # Production-specific settings
  enable_degraded_mode: false,    # Start in full mode
  max_concurrent_queries: 1000,   # Concurrency limit
  query_timeout_ms: 60_000        # 1 minute max query time
```

### Runtime Configuration

#### Dynamic Memory Management

```elixir
defmodule BlackboardConfig do
  def adjust_memory_limits(load_factor) do
    base_limits = Application.get_env(:prismatic_blackboard, :memory)

    adjusted_limits = case load_factor do
      :low ->
        # Reduce limits to save memory
        [
          hot_max_frames: base_limits[:hot_max_frames] * 0.5,
          breathing_interval: base_limits[:breathing_interval] * 2
        ]

      :high ->
        # Increase limits for performance
        [
          hot_max_frames: base_limits[:hot_max_frames] * 1.5,
          breathing_interval: base_limits[:breathing_interval] * 0.5
        ]

      :normal ->
        base_limits
    end

    # Apply new configuration
    Application.put_env(:prismatic_blackboard, :memory, adjusted_limits)

    # Notify memory system of changes
    GenServer.cast(:blackboard_memory, {:config_updated, adjusted_limits})
  end
end
```

#### Adaptive Sampling

```elixir
defmodule AdaptiveTelemetry do
  def adjust_sampling_based_on_load do
    current_load = SystemMonitor.get_cpu_usage()
    query_rate = TelemetryStats.get_query_rate()

    new_sampling_rate = case {current_load, query_rate} do
      {load, rate} when load > 0.8 or rate > 1000 ->
        0.001  # 0.1% sampling under high load

      {load, rate} when load > 0.6 or rate > 500 ->
        0.01   # 1% sampling under medium load

      {load, rate} when load > 0.4 or rate > 100 ->
        0.1    # 10% sampling under normal load

      _ ->
        1.0    # Full sampling under low load
    end

    Telemetry.set_sampling_rate(new_sampling_rate)

    Logger.info("Adjusted telemetry sampling",
      rate: new_sampling_rate,
      cpu_load: current_load,
      query_rate: query_rate
    )
  end
end
```

---

## Testing

### Unit Testing Examples

#### Memory Module Tests

```elixir
defmodule MemoryTest do
  use ExUnit.Case

  setup do
    {:ok, memory_pid} = Memory.start_link(name: nil)
    %{memory: memory_pid}
  end

  test "stores and retrieves frames", %{memory: memory} do
    frame = %{
      id: "test-001",
      type: :test,
      data: %{value: 42},
      created_at: DateTime.utc_now()
    }

    assert :ok = Memory.put(memory, frame)
    assert {:ok, retrieved} = Memory.get(memory, "test-001")

    assert retrieved.id == "test-001"
    assert retrieved.data.value == 42
    assert retrieved.access_count == 1
  end

  test "breathing cycle moves aged frames", %{memory: memory} do
    # Create old frame (2 hours ago)
    old_time = DateTime.add(DateTime.utc_now(), -2 * 3600, :second)
    old_frame = %{
      id: "old-001",
      type: :test,
      data: %{},
      created_at: old_time
    }

    :ok = Memory.put(memory, old_frame)

    # Trigger breathing cycle
    :ok = Memory.trigger_breathing_cycle(memory)
    :timer.sleep(100)  # Allow processing

    # Frame should have moved from hot to warm tier
    stats = Memory.get_statistics(memory)
    assert stats.hot_count == 0
    assert stats.warm_count == 1
  end
end
```

#### Query Builder Tests

```elixir
defmodule QueryBuilderTest do
  use ExUnit.Case
  use PropCheck  # Property-based testing

  alias PrismaticBlackboard.Query.Builder

  test "builds simple queries" do
    query = Builder.new()
            |> Builder.where(:status, "active")
            |> Builder.where(:priority, :gte, "medium")

    assert length(query.conditions) == 2
    assert query.conditions |> Enum.at(0) |> Map.get(:field) == :status
    assert query.conditions |> Enum.at(1) |> Map.get(:operator) == :gte
  end

  test "validates operators" do
    assert_raise ArgumentError, fn ->
      Builder.new()
      |> Builder.where(:field, :invalid_operator, "value")
    end
  end

  # Property-based test
  property "compiled queries are always valid" do
    forall query <- query_generator() do
      case Builder.compile(query) do
        {:ok, compiled} ->
          assert is_struct(compiled)
          true
        {:error, _reason} ->
          true  # Validation errors are acceptable
      end
    end
  end

  defp query_generator do
    let {field, operator, value} <- {atom(), operator(), term()} do
      Builder.new()
      |> Builder.where(field, operator, value)
    end
  end

  defp operator do
    oneof([:eq, :ne, :gt, :gte, :lt, :lte, :in, :nin])
  end
end
```

### Integration Testing

#### End-to-End Query Test

```elixir
defmodule IntegrationTest do
  use ExUnit.Case

  alias PrismaticBlackboard.{Memory, Query.Builder, Query.Optimizer, Query.Executor}

  setup_all do
    {:ok, memory_pid} = Memory.start_link(name: :test_memory)

    # Seed test data
    test_frames = [
      %{id: "task-001", type: :task, data: %{status: "active", priority: "high"}, created_at: DateTime.utc_now()},
      %{id: "task-002", type: :task, data: %{status: "pending", priority: "low"}, created_at: DateTime.utc_now()},
      %{id: "event-001", type: :event, data: %{action: "login", user: "test"}, created_at: DateTime.utc_now()}
    ]

    Enum.each(test_frames, &Memory.put(memory_pid, &1))

    %{memory: memory_pid}
  end

  test "complete query workflow", %{memory: memory} do
    # Build query
    query = Builder.new()
            |> Builder.where(:type, :task)
            |> Builder.where(:status, "active")
            |> Builder.order_by(:priority, :desc)
            |> Builder.limit(10)

    # Compile
    {:ok, compiled} = Builder.compile(query)

    # Optimize
    {:ok, optimized} = Optimizer.optimize(compiled)

    # Execute
    {:ok, results} = Executor.execute(memory, optimized)

    # Validate results
    assert results.total_count == 1
    assert length(results.frames) == 1
    assert List.first(results.frames).id == "task-001"
    assert results.execution_time_ms > 0
    assert results.strategy in [:sequential, :parallel, :adaptive]
  end

  test "performance under load", %{memory: memory} do
    # Generate many frames
    frames = Enum.map(1..1000, fn i ->
      %{
        id: "load-#{i}",
        type: :load_test,
        data: %{index: i, batch: rem(i, 10)},
        created_at: DateTime.utc_now()
      }
    end)

    # Measure insert performance
    {insert_time, :ok} = :timer.tc(fn ->
      Enum.each(frames, &Memory.put(memory, &1))
    end)

    # Measure query performance
    query = Builder.new()
            |> Builder.where(:type, :load_test)
            |> Builder.where(:batch, 5)
            |> Builder.compile!()

    {:ok, optimized} = Optimizer.optimize(query)

    {query_time, {:ok, results}} = :timer.tc(fn ->
      Executor.execute(memory, optimized)
    end)

    # Performance assertions
    assert insert_time < 1_000_000  # Under 1 second
    assert query_time < 100_000     # Under 100ms
    assert results.total_count == 100  # 1000 frames / 10 batches
  end
end
```

### Performance Testing

#### Benchmark Suite

```elixir
defmodule BlackboardBenchmarks do
  use Benchee

  def run_benchmarks do
    Benchee.run(%{
      "memory_put" => fn {memory, frame} ->
        Memory.put(memory, frame)
      end,
      "memory_get" => fn {memory, id} ->
        Memory.get(memory, id)
      end,
      "query_build" => fn conditions ->
        conditions
        |> Enum.reduce(Builder.new(), fn {field, value}, query ->
          Builder.where(query, field, value)
        end)
        |> Builder.compile!()
      end,
      "query_execute" => fn {memory, compiled_query} ->
        {:ok, optimized} = Optimizer.optimize(compiled_query)
        Executor.execute(memory, optimized)
      end
    },
    inputs: %{
      "small" => generate_small_input(),
      "medium" => generate_medium_input(),
      "large" => generate_large_input()
    },
    time: 10,
    memory_time: 2
    )
  end

  defp generate_small_input do
    # Small dataset for baseline performance
    %{
      memory: setup_memory_with_frames(100),
      frame: %{id: "bench-001", type: :bench, data: %{}, created_at: DateTime.utc_now()},
      id: "bench-001",
      conditions: [{:type, :bench}, {:status, "active"}]
    }
  end

  defp generate_medium_input do
    # Medium dataset for realistic performance
    %{
      memory: setup_memory_with_frames(10_000),
      frame: %{id: "bench-med", type: :bench, data: %{}, created_at: DateTime.utc_now()},
      id: "bench-med",
      conditions: [
        {:type, :bench},
        {:status, "active"},
        {:priority, "high"},
        {:category, "test"}
      ]
    }
  end

  defp generate_large_input do
    # Large dataset for stress testing
    %{
      memory: setup_memory_with_frames(100_000),
      frame: %{id: "bench-large", type: :bench, data: %{}, created_at: DateTime.utc_now()},
      id: "bench-large",
      conditions: [
        {:type, :bench},
        {:status, "active"},
        {:priority, "high"},
        {:category, "test"},
        {:subcategory, "performance"},
        {:environment, "production"}
      ]
    }
  end

  defp setup_memory_with_frames(count) do
    {:ok, memory} = Memory.start_link(name: nil)

    frames = Enum.map(1..count, fn i ->
      %{
        id: "frame-#{i}",
        type: :benchmark,
        data: %{
          index: i,
          batch: rem(i, 100),
          status: if(rem(i, 2) == 0, do: "active", else: "pending"),
          priority: Enum.random(["low", "medium", "high"])
        },
        created_at: DateTime.utc_now()
      }
    end)

    Enum.each(frames, &Memory.put(memory, &1))
    memory
  end
end
```

---

## Conclusion

The Prismatic Blackboard API provides a comprehensive, production-ready solution for complex knowledge management with biological memory architecture. This documentation covers all core functionality, usage patterns, and best practices for building reliable, high-performance applications.

For additional support and examples, refer to the test suites and examine the source code in the `apps/prismatic_blackboard/` directory.

**Key Benefits**:
- **High Performance**: Optimized query execution with intelligent tier management
- **Production Ready**: Circuit breakers, retry mechanisms, comprehensive error handling
- **Observable**: Complete telemetry integration with industry-standard export formats
- **Scalable**: Designed for high-throughput, concurrent access patterns
- **Maintainable**: Clear APIs, comprehensive testing, extensive documentation

---

**Last Updated**: November 16, 2025
**Documentation Version**: 1.0.0
**API Compatibility**: Stable

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
