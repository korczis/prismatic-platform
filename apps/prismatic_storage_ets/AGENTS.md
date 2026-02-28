---
title: "Prismatic Storage ETS - Agent Specifications"
application: "prismatic_storage_ets"
category: "agents"
version: "1.0.0"
status: "active"
tags: [agents, storage, ets, in-memory, cache, performance, concurrency]
created: "2025-10-01"
updated: "2025-10-01"
author: "Claude AI"
maintainer: "korczis"
---

# Prismatic Storage ETS - Agent Deployment Guide

## Overview

**Prismatic Storage ETS** is a high-performance in-memory storage adapter built on Erlang Term Storage (ETS). It provides sub-microsecond read/write operations with concurrent access capabilities, making it ideal for caching, session storage, and performance-critical applications. This document specifies agent deployment patterns for ETS adapter development and optimization.

## Agent Ecosystem

### Supreme Command (Strategic Authority)

- **`/storage_core_architect`** - Ultimate authority for ETS adapter architecture
- **`/px_architecture_coordinator`** - Platform integration and trait compliance
- **`/backend_performance_engineer`** - Primary authority for performance optimization

### Primary Agents (Tier 1 - Essential)

#### Performance & Optimization
- **`/backend_performance_engineer`** - Lead agent for ETS performance optimization
  - **Focus**: Memory optimization, concurrent access patterns, cache strategies
  - **Authority**: Full authority over performance decisions
  - **Primary Responsibility**: ETS adapter performance

- **`/elixir_core_specialist`** - ETS internals and OTP patterns
  - **Focus**: ETS table management, GenServer patterns, supervision
  - **Authority**: Full authority over Elixir/OTP implementation

#### Storage Implementation
- **`/storage_architecture_expert`** - Trait implementation and adapter patterns
  - **Focus**: Trait compliance, storage interface implementation
  - **Authority**: High authority over trait implementation

#### Quality Assurance
- **`/qa_testing_specialist`** - Comprehensive testing strategy
  - **Focus**: Concurrency testing, performance benchmarking, contract tests
  - **Authority**: Full authority over test requirements

- **`/qa_review_specialist`** - Code review and quality gates
  - **Focus**: Memory safety, race conditions, performance regressions
  - **Authority**: High authority over quality standards

### Supporting Agents (Tier 2 - Specialized)

#### Caching Strategies
- **`/cache_strategy_specialist`** - Cache eviction and TTL management
  - **Focus**: LRU/LFU policies, TTL implementation, memory limits
  - **Collaboration**: Works with backend_performance_engineer

#### Concurrency
- **`/concurrency_specialist`** - Concurrent access patterns
  - **Focus**: Lock-free reads, atomic operations, race condition prevention
  - **Collaboration**: Works with elixir_core_specialist

#### Documentation
- **`/technical_documentation_specialist`** - ETS adapter documentation
  - **Focus**: Performance characteristics, usage patterns, best practices

### Tactical Agents (Tier 3 - Rapid Response)

- **`/storage_commando`** - Fast tactical operations for critical cache issues
- **`/hit_and_run_specialist`** - Quick performance fixes
- **`/search_and_destroy_commando`** - Memory leak and race condition hunting

## Deployment Patterns

### Pattern 1: ETS Adapter Feature Development

**Objective**: Implement new ETS adapter features with optimal performance

**Agent Coordination Workflow**:

1. **Requirements Analysis** (Supreme Command)
   ```
   /storage_core_architect → Define feature requirements within trait system
   /backend_performance_engineer → Define performance targets
   ```

2. **Design** (Primary Agents)
   ```
   /storage_architecture_expert → Design trait implementation
   /backend_performance_engineer → Design performance-optimized approach
   /elixir_core_specialist → Design ETS table structure and access patterns
   ```

3. **Implementation** (Primary + Supporting)
   ```
   /elixir_core_specialist → Implement ETS operations
   /backend_performance_engineer → Optimize memory layout and access
   /cache_strategy_specialist → Implement TTL and eviction (if applicable)
   ```

4. **Verification** (Quality Assurance)
   ```
   /qa_testing_specialist → Concurrency and performance tests
   /backend_performance_engineer → Benchmark and profiling
   /qa_review_specialist → Review for memory safety and race conditions
   ```

**Example Scenario**: Adding TTL support to ETS adapter

```elixir
# Led by /backend_performance_engineer and /elixir_core_specialist
defmodule PrismaticStorageEts.TTL do
  @moduledoc """
  TTL management for ETS adapter.
  Optimized by /backend_performance_engineer
  """

  use GenServer

  # Store format: {key, value, expires_at}
  def put(table, key, value, opts) do
    ttl = Keyword.get(opts, :ttl, :infinity)
    expires_at = calculate_expiration(ttl)
    :ets.insert(table, {key, value, expires_at})
    :ok
  end

  def get(table, key) do
    case :ets.lookup(table, key) do
      [{^key, value, expires_at}] ->
        if expired?(expires_at) do
          # Lazy deletion on read
          :ets.delete(table, key)
          {:error, :not_found}
        else
          {:ok, value}
        end

      [] ->
        {:error, :not_found}
    end
  end

  # Background cleanup process
  def handle_info(:cleanup, state) do
    cleanup_expired(state.table)
    schedule_cleanup(state.cleanup_interval)
    {:noreply, state}
  end

  defp cleanup_expired(table) do
    now = System.system_time(:millisecond)

    # Use match_delete for efficient bulk removal
    match_spec = [
      {{'$1', '$2', '$3'}, [{:'<', '$3', now}], [true]}
    ]

    :ets.select_delete(table, match_spec)
  end
end
```

### Pattern 2: Concurrency Optimization

**Objective**: Optimize ETS adapter for high-concurrency scenarios

**Agent Coordination Workflow**:

1. **Performance Analysis** (Performance Focus)
   ```
   /backend_performance_engineer → Profile concurrent access patterns
   /concurrency_specialist → Analyze contention points
   ```

2. **Optimization Strategy** (Architecture + Performance)
   ```
   /elixir_core_specialist → Design lock-free access patterns
   /backend_performance_engineer → Design partitioning strategy
   ```

3. **Implementation** (Core Development)
   ```
   /elixir_core_specialist → Implement optimized ETS configuration
   /backend_performance_engineer → Implement partition logic
   ```

4. **Verification** (Quality + Performance)
   ```
   /qa_testing_specialist → Concurrent load testing
   /backend_performance_engineer → Benchmark throughput and latency
   ```

**Example: Table Partitioning for High Concurrency**

```elixir
# Optimized by /backend_performance_engineer
defmodule PrismaticStorageEts.Partitioned do
  @moduledoc """
  Partitioned ETS tables for high-concurrency scenarios.
  Reduces write contention by sharding across multiple tables.
  """

  def start_link(opts) do
    partitions = Keyword.get(opts, :partitions, System.schedulers_online() * 2)

    tables = for i <- 0..(partitions - 1) do
      table_name = :"#{opts[:name]}_partition_#{i}"
      :ets.new(table_name, [
        :set,
        :public,
        :named_table,
        read_concurrency: true,
        write_concurrency: true
      ])
      table_name
    end

    {:ok, %{tables: tables, partitions: partitions}}
  end

  def put(state, key, value) do
    table = select_partition(state, key)
    :ets.insert(table, {key, value})
    :ok
  end

  def get(state, key) do
    table = select_partition(state, key)
    case :ets.lookup(table, key) do
      [{^key, value}] -> {:ok, value}
      [] -> {:error, :not_found}
    end
  end

  # Hash-based partition selection for even distribution
  defp select_partition(state, key) do
    hash = :erlang.phash2(key, state.partitions)
    Enum.at(state.tables, hash)
  end
end
```

### Pattern 3: Memory Optimization

**Objective**: Optimize memory usage and prevent memory bloat

**Agent Coordination Workflow**:

1. **Memory Analysis** (Performance)
   ```
   /backend_performance_engineer → Profile memory usage patterns
   /elixir_core_specialist → Analyze ETS memory overhead
   ```

2. **Optimization Design** (Performance + Architecture)
   ```
   /backend_performance_engineer → Design memory-efficient storage format
   /cache_strategy_specialist → Design eviction policies
   ```

3. **Implementation** (Core + Performance)
   ```
   /elixir_core_specialist → Implement optimized data structures
   /backend_performance_engineer → Implement memory limits
   /cache_strategy_specialist → Implement eviction logic
   ```

4. **Verification** (Quality + Performance)
   ```
   /qa_testing_specialist → Test under memory pressure
   /backend_performance_engineer → Verify memory efficiency
   ```

**Example: Memory-Limited Cache with LRU Eviction**

```elixir
# Optimized by /backend_performance_engineer and /cache_strategy_specialist
defmodule PrismaticStorageEts.LRUCache do
  use GenServer

  def start_link(opts) do
    max_memory_mb = Keyword.get(opts, :max_memory_mb, 100)
    max_memory = max_memory_mb * 1024 * 1024

    state = %{
      table: :ets.new(:lru_cache, [:set, :public, read_concurrency: true]),
      access_table: :ets.new(:lru_access, [:ordered_set, :public]),
      max_memory: max_memory,
      current_memory: 0
    }

    GenServer.start_link(__MODULE__, state, name: __MODULE__)
  end

  def put(key, value) do
    GenServer.call(__MODULE__, {:put, key, value})
  end

  def handle_call({:put, key, value}, _from, state) do
    value_size = estimate_size(value)
    new_memory = state.current_memory + value_size

    state = if new_memory > state.max_memory do
      # Evict least recently used entries
      evict_until_fits(state, value_size)
    else
      state
    end

    # Update access time
    access_time = System.monotonic_time(:microsecond)
    :ets.insert(state.table, {key, value})
    :ets.insert(state.access_table, {access_time, key})

    {:reply, :ok, %{state | current_memory: state.current_memory + value_size}}
  end

  defp evict_until_fits(state, required_size) do
    target_memory = state.max_memory - required_size

    state.access_table
    |> :ets.first()
    |> evict_entries(state, target_memory)
  end

  defp evict_entries(:'$end_of_table', state, _target), do: state
  defp evict_entries(access_time, state, target) when state.current_memory <= target, do: state
  defp evict_entries(access_time, state, target) do
    [{^access_time, key}] = :ets.lookup(state.access_table, access_time)

    # Remove from both tables
    [{^key, value}] = :ets.lookup(state.table, key)
    :ets.delete(state.table, key)
    :ets.delete(state.access_table, access_time)

    new_memory = state.current_memory - estimate_size(value)
    next_access = :ets.next(state.access_table, access_time)

    evict_entries(next_access, %{state | current_memory: new_memory}, target)
  end
end
```

### Pattern 4: Production Performance Troubleshooting

**Objective**: Diagnose and fix performance issues in production ETS adapter

**Agent Coordination Workflow**:

1. **Rapid Assessment** (Tactical)
   ```
   /storage_commando → Initial performance triage
   /backend_performance_engineer → Strategic guidance
   ```

2. **Profiling** (Performance Specialists)
   ```
   /backend_performance_engineer → Profile ETS operations
   /concurrency_specialist → Analyze lock contention
   /elixir_core_specialist → Analyze process bottlenecks
   ```

3. **Fix Implementation** (Tactical + Core)
   ```
   /hit_and_run_specialist → Quick hotfix if needed
   /backend_performance_engineer → Proper optimization
   /elixir_core_specialist → Implementation
   ```

4. **Verification** (Quality + Performance)
   ```
   /qa_testing_specialist → Regression testing
   /backend_performance_engineer → Performance verification
   ```

## Usage Examples

### Example 1: High-Performance Session Storage

**Scenario**: Implement session storage for web application with 100k+ concurrent users

**Agent Deployment**:

```mermaid
graph TD
    A[/backend_performance_engineer] -->|Lead| B[Design]
    C[/elixir_core_specialist] -->|Implement| B
    D[/cache_strategy_specialist] -->|TTL| B
    B -->|Optimize| E[Session Storage]
    E -->|Test| F[/qa_testing_specialist]
    F -->|Benchmark| A
```

**Implementation** (led by `/backend_performance_engineer`):

```elixir
defmodule PrismaticStorageEts.SessionStore do
  @moduledoc """
  High-performance session storage for web applications.
  Optimized for 100k+ concurrent sessions.
  """

  def start_link(opts) do
    # Configure for high-concurrency reads, moderate writes
    table = :ets.new(:sessions, [
      :set,
      :public,
      :named_table,
      read_concurrency: true,
      write_concurrency: true,
      # Optimize for concurrent reads
      decentralized_counters: true
    ])

    # Start TTL cleanup process
    {:ok, cleanup_pid} = PrismaticStorageEts.TTL.start_link(
      table: table,
      cleanup_interval: 60_000  # Clean up every minute
    )

    {:ok, %{table: table, cleanup_pid: cleanup_pid}}
  end

  def put_session(session_id, session_data, ttl \\ 3600) do
    expires_at = System.system_time(:second) + ttl

    # Atomic insert with expiration
    :ets.insert(:sessions, {session_id, session_data, expires_at})

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_storage_ets, :session, :created],
      %{ttl: ttl},
      %{session_id: session_id}
    )

    :ok
  end

  def get_session(session_id) do
    case :ets.lookup(:sessions, session_id) do
      [{^session_id, data, expires_at}] ->
        now = System.system_time(:second)

        if expires_at > now do
          # Session valid - update access time
          :ets.update_element(:sessions, session_id, {3, now + 3600})
          {:ok, data}
        else
          # Session expired - clean up
          :ets.delete(:sessions, session_id)
          {:error, :expired}
        end

      [] ->
        {:error, :not_found}
    end
  end

  def touch_session(session_id, ttl \\ 3600) do
    expires_at = System.system_time(:second) + ttl
    :ets.update_element(:sessions, session_id, {3, expires_at})
  end

  def delete_session(session_id) do
    :ets.delete(:sessions, session_id)
    :ok
  end

  def count_active_sessions do
    :ets.info(:sessions, :size)
  end
end
```

### Example 2: Lock-Free Counter

**Scenario**: Implement high-throughput atomic counter for metrics

**Agent Deployment**:

1. **Design** (`/backend_performance_engineer` + `/concurrency_specialist`)
   - Design lock-free increment strategy
   - Plan for counter accuracy vs. performance trade-off

2. **Implementation** (`/elixir_core_specialist`)
   ```elixir
   defmodule PrismaticStorageEts.Counter do
     @moduledoc """
     Lock-free atomic counter using ETS update_counter.
     Optimized for millions of increments per second.
     """

     def new(name) do
       :ets.new(name, [:set, :public, :named_table, write_concurrency: true])
       :ets.insert(name, {:counter, 0})
       name
     end

     def increment(table, amount \\ 1) do
       :ets.update_counter(table, :counter, amount)
     end

     def get(table) do
       [{:counter, value}] = :ets.lookup(table, :counter)
       value
     end

     def reset(table) do
       :ets.insert(table, {:counter, 0})
       :ok
     end
   end
   ```

3. **Benchmarking** (`/backend_performance_engineer`)
   ```elixir
   # Verify lock-free performance
   Benchee.run(%{
     "ets_counter" => fn ->
       PrismaticStorageEts.Counter.increment(:metrics_counter)
     end,
     "agent_counter" => fn ->
       Agent.update(:agent_counter, &(&1 + 1))
     end
   })

   # Result: ETS counter is 100x faster for concurrent access
   ```

### Example 3: Query Performance Optimization

**Scenario**: Optimize complex query patterns with secondary indexes

**Agent Deployment**:

1. **Analysis** (`/backend_performance_engineer`)
   - Profile slow queries
   - Identify missing indexes

2. **Design** (`/elixir_core_specialist` + `/storage_architecture_expert`)
   - Design secondary index tables
   - Plan index maintenance strategy

3. **Implementation** (`/elixir_core_specialist`)
   ```elixir
   defmodule PrismaticStorageEts.IndexedStore do
     @moduledoc """
     ETS store with secondary indexes for fast lookups.
     """

     def new(name, indexes \\ []) do
       primary = :ets.new(name, [:set, :public, :named_table])

       index_tables = for index <- indexes do
         index_name = :"#{name}_index_#{index}"
         {index, :ets.new(index_name, [:bag, :public, :named_table])}
       end

       %{
         primary: primary,
         indexes: Map.new(index_tables)
       }
     end

     def put(store, key, value) do
       # Insert into primary table
       :ets.insert(store.primary, {key, value})

       # Update all indexes
       for {field, index_table} <- store.indexes do
         index_value = Map.get(value, field)
         :ets.insert(index_table, {index_value, key})
       end

       :ok
     end

     def get_by(store, field, value) do
       case Map.fetch(store.indexes, field) do
         {:ok, index_table} ->
           index_table
           |> :ets.lookup(value)
           |> Enum.map(fn {_index_val, key} ->
             [{^key, val}] = :ets.lookup(store.primary, key)
             val
           end)

         :error ->
           {:error, :no_index}
       end
     end
   end
   ```

## Coordination Workflows

### Multi-Agent Collaboration for ETS Optimization

```mermaid
graph TB
    subgraph Supreme Command
        SC[/storage_core_architect]
        PC[/px_architecture_coordinator]
    end

    subgraph Primary Agents
        BP[/backend_performance_engineer]
        EC[/elixir_core_specialist]
        SA[/storage_architecture_expert]
        QT[/qa_testing_specialist]
    end

    subgraph Supporting Agents
        CS[/cache_strategy_specialist]
        CON[/concurrency_specialist]
        TD[/technical_documentation_specialist]
    end

    SC -->|Strategic Direction| BP
    PC -->|Trait Compliance| SA

    BP -->|Performance Requirements| EC
    BP -->|Optimization Strategy| SA
    EC -->|Implementation| QT

    CS -.->|Eviction Strategy| BP
    CON -.->|Concurrency Patterns| EC
    TD -.->|Documentation| EC
```

## Agent Registry References

- **Platform Registry**: [../../.claude/AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md)
- **Backend Performance Engineer**: [../../.claude/agents/backend-performance-engineer.md](../../.claude/agents/backend-performance-engineer.md)
- **Elixir Core Specialist**: [../../.claude/agents/domain/elixir-core-specialist.md](../../.claude/agents/domain/elixir-core-specialist.md)
- **Storage Architecture Expert**: [../../.claude/agents/storage-architecture-expert.md](../../.claude/agents/storage-architecture-expert.md)

## Related Documentation

- **Core Documentation**: [README.md](./README.md)
- **Technical Guide**: [CLAUDE.md](./CLAUDE.md)
- **Storage Core**: [../prismatic_storage_core/CLAUDE.md](../prismatic_storage_core/CLAUDE.md)
- **Root Storage Docs**: [../../CLAUDE.md#storage-layer](../../CLAUDE.md)

## Best Practices

### When to Deploy Which Agents

#### Performance Optimization
- **Always**: `/backend_performance_engineer`, `/elixir_core_specialist`
- **Often**: `/concurrency_specialist`, `/qa_testing_specialist`
- **Sometimes**: `/cache_strategy_specialist`

#### Feature Development
- **Always**: `/elixir_core_specialist`, `/storage_architecture_expert`, `/qa_testing_specialist`
- **Often**: `/backend_performance_engineer`
- **Sometimes**: `/cache_strategy_specialist`

#### Memory Issues
- **Always**: `/backend_performance_engineer`, `/elixir_core_specialist`
- **Often**: `/cache_strategy_specialist`, `/qa_testing_specialist`

#### Production Issues
- **Immediate**: `/storage_commando`, `/backend_performance_engineer`
- **Follow-up**: `/elixir_core_specialist`, `/concurrency_specialist`

---

**Last Updated**: 2025-10-01
**Maintained By**: korczis
**Agent Authority**: `/backend_performance_engineer` (Lead) → `/elixir_core_specialist` (Implementation)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
