---
title: "Prismatic Storage - Agent Specifications"
application: "prismatic_storage"
category: "agents"
version: "1.0.0"
status: "active"
tags: [agents, storage, orchestration, coordination, multi-backend, health-monitoring, migration]
created: "2025-10-01"
updated: "2025-10-01"
author: "Claude AI"
maintainer: "korczis"
---

# Prismatic Storage - Agent Deployment Guide

## Overview

**Prismatic Storage** is the orchestration layer that coordinates multiple storage adapters, manages health monitoring, and provides unified APIs for seamless multi-backend data management. This document specifies the agent deployment patterns for managing the complex coordination requirements of polyglot persistence.

## Agent Ecosystem

### Supreme Command (Strategic Authority)

- **`/storage_core_architect`** - Ultimate authority for storage orchestration architecture
- **`/px_architecture_coordinator`** - Platform-wide integration and consistency
- **`/prismatic_supreme_commander`** - Cross-domain strategic coordination
- **`/tactical_command`** - Operational coordination and rapid response

### Primary Agents (Tier 1 - Essential)

#### Orchestration & Coordination
- **`/storage_architecture_expert`** - Multi-backend coordination patterns and strategies
  - **Focus**: Adapter coordination, migration patterns, health monitoring
  - **Authority**: Full authority over orchestration architecture

- **`/backend_performance_engineer`** - Performance optimization across backends
  - **Focus**: Load balancing, throughput optimization, latency management
  - **Authority**: High authority over performance decisions

#### Core Development
- **`/elixir_core_specialist`** - GenServer patterns, supervision trees, OTP design
  - **Focus**: Coordination processes, adapter lifecycle management
  - **Authority**: Full authority over Elixir patterns

#### Quality Assurance
- **`/qa_testing_specialist`** - Multi-adapter integration testing
  - **Focus**: Cross-adapter behavior, migration testing, health check verification
  - **Authority**: Full authority over test requirements

- **`/qa_review_specialist`** - Code review and quality gates
  - **Focus**: Orchestration patterns, error handling, resilience
  - **Authority**: High authority over quality standards

### Supporting Agents (Tier 2 - Specialized)

#### Adapter Integration
- **`/database_core_specialist`** - Database adapter integration
  - **Collaboration**: Ecto, PostgreSQL adapter coordination

- **`/search_intelligence_platform_coordinator`** - Search adapter integration
  - **Collaboration**: Meilisearch adapter coordination

#### Migration & Operations
- **`/migration_orchestration_specialist`** - Data migration between backends
  - **Focus**: Zero-downtime migrations, data integrity, rollback strategies
  - **Authority**: High authority over migration patterns

- **`/devops_operations_engineer`** - Production deployment and monitoring
  - **Focus**: Telemetry integration, health checks, observability
  - **Authority**: High authority over operational patterns

#### Documentation
- **`/technical_documentation_specialist`** - Comprehensive orchestration docs
  - **Focus**: Multi-backend usage patterns, migration guides, troubleshooting

### Tactical Agents (Tier 3 - Rapid Response)

- **`/storage_commando`** - Fast tactical operations for critical orchestration issues
- **`/hit_and_run_specialist`** - Quick fixes for adapter coordination failures
- **`/search_and_destroy_commando`** - Bug hunting in orchestration layer

## Deployment Patterns

### Pattern 1: Multi-Backend Coordination

**Objective**: Implement orchestration logic for coordinated multi-backend operations

**Agent Coordination Workflow**:

1. **Strategic Planning** (Supreme Command)
   ```
   /storage_core_architect → Design coordination architecture
   /px_architecture_coordinator → Ensure platform consistency
   ```

2. **Architecture Design** (Primary Agents)
   ```
   /storage_architecture_expert → Design adapter coordination patterns
   /backend_performance_engineer → Design load balancing and failover
   /elixir_core_specialist → Design supervision and process architecture
   ```

3. **Implementation** (Primary + Supporting)
   ```
   /elixir_core_specialist → Implement coordination GenServers
   /storage_architecture_expert → Implement adapter routing logic
   /backend_performance_engineer → Implement performance optimizations
   ```

4. **Verification** (Quality Assurance)
   ```
   /qa_testing_specialist → Integration and chaos testing
   /qa_review_specialist → Review error handling and resilience
   ```

**Example Scenario**: Implementing write-through cache with database fallback

```elixir
# Coordinated by /storage_architecture_expert and /elixir_core_specialist
defmodule PrismaticStorage.Coordinator do
  use GenServer

  def put(key, value, opts \\ []) do
    with :ok <- put_cache(key, value, opts),
         :ok <- put_database(key, value, opts) do
      :ok
    else
      {:error, :cache_unavailable} ->
        # Cache failed, but DB succeeded - log and continue
        Logger.warning("Cache unavailable, wrote to database only")
        :ok
      {:error, reason} ->
        # Database failed - critical error
        {:error, reason}
    end
  end

  def get(key, opts \\ []) do
    case get_cache(key, opts) do
      {:ok, value} -> {:ok, value}
      {:error, :not_found} ->
        # Cache miss - fetch from database and update cache
        with {:ok, value} <- get_database(key, opts),
             :ok <- put_cache(key, value, opts) do
          {:ok, value}
        end
      {:error, reason} -> {:error, reason}
    end
  end
end
```

### Pattern 2: Health Monitoring Implementation

**Objective**: Implement comprehensive health monitoring for all storage adapters

**Agent Coordination Workflow**:

1. **Requirements Analysis** (Architecture + Operations)
   ```
   /storage_core_architect → Define health check requirements
   /devops_operations_engineer → Define monitoring and alerting needs
   ```

2. **Design** (Architecture + Performance)
   ```
   /storage_architecture_expert → Design health check architecture
   /backend_performance_engineer → Design performance impact mitigation
   ```

3. **Implementation** (Core + Operations)
   ```
   /elixir_core_specialist → Implement health check processes
   /devops_operations_engineer → Implement telemetry and metrics
   /storage_architecture_expert → Implement adapter-specific checks
   ```

4. **Testing** (Quality Assurance)
   ```
   /qa_testing_specialist → Test failure detection and recovery
   /qa_review_specialist → Review monitoring coverage
   ```

### Pattern 3: Migration Engine Development

**Objective**: Build zero-downtime migration engine for moving data between backends

**Agent Coordination Workflow**:

1. **Strategic Planning** (Supreme Command)
   ```
   /tactical_command → Operational requirements and constraints
   /storage_core_architect → Migration architecture strategy
   ```

2. **Migration Design** (Migration + Architecture)
   ```
   /migration_orchestration_specialist → Design migration patterns
   /storage_architecture_expert → Design adapter coordination
   /backend_performance_engineer → Design throughput optimization
   ```

3. **Implementation** (Coordinated Team)
   ```
   /elixir_core_specialist → Implement streaming pipeline with GenStage
   /migration_orchestration_specialist → Implement migration coordinator
   /storage_architecture_expert → Implement adapter integration
   ```

4. **Verification** (Comprehensive Testing)
   ```
   /qa_testing_specialist → Test data integrity and rollback
   /backend_performance_engineer → Test performance under load
   /qa_review_specialist → Review safety mechanisms
   ```

**Example Migration Engine**:

```elixir
# Coordinated by /migration_orchestration_specialist
defmodule PrismaticStorage.Migration do
  use GenStage

  def start_migration(source_adapter, dest_adapter, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 1000)
    stages = Keyword.get(opts, :stages, System.schedulers_online())

    {:ok, producer} = PrismaticStorage.Migration.Producer.start_link(
      adapter: source_adapter,
      batch_size: batch_size
    )

    {:ok, pipeline} = Flow.from_stage(producer, stages: stages)
      |> Flow.partition()
      |> Flow.map(&transform_record/1)
      |> Flow.map(&validate_record/1)
      |> Flow.each(&write_to_destination(dest_adapter, &1))

    {:ok, producer, pipeline}
  end
end
```

### Pattern 4: Production Troubleshooting

**Objective**: Diagnose and fix critical orchestration issues in production

**Agent Coordination Workflow**:

1. **Rapid Assessment** (Tactical)
   ```
   /storage_commando → Initial triage
   /tactical_command → Coordinate response
   /storage_core_architect → Strategic guidance
   ```

2. **Diagnostics** (Specialists)
   ```
   /devops_operations_engineer → Analyze metrics and logs
   /backend_performance_engineer → Performance profiling
   /storage_architecture_expert → Adapter coordination analysis
   ```

3. **Resolution** (Tactical + Core)
   ```
   /hit_and_run_specialist → Emergency patch if needed
   /elixir_core_specialist → Proper fix implementation
   /storage_architecture_expert → Architecture adjustment
   ```

4. **Verification** (Quality + Operations)
   ```
   /qa_testing_specialist → Regression testing
   /devops_operations_engineer → Production monitoring
   /qa_review_specialist → Post-mortem review
   ```

## Usage Examples

### Example 1: Implementing Cache-Aside Pattern

**Scenario**: Implement cache-aside pattern with automatic cache warming

**Agent Deployment**:

```mermaid
graph TD
    A[/storage_core_architect] -->|Design| B[/storage_architecture_expert]
    B -->|Coordinate| C[/elixir_core_specialist]
    B -->|Optimize| D[/backend_performance_engineer]
    C -->|Implement| E[Cache-Aside Coordinator]
    D -->|Tune| E
    E -->|Test| F[/qa_testing_specialist]
    F -->|Review| G[/qa_review_specialist]
```

**Implementation** (led by `/storage_architecture_expert`):

```elixir
defmodule PrismaticStorage.CacheAside do
  @moduledoc """
  Cache-aside pattern with automatic cache warming.
  Coordinated by /storage_architecture_expert
  """

  def get(key, opts \\ []) do
    cache = Keyword.get(opts, :cache, :default_cache)
    database = Keyword.get(opts, :database, :default_db)

    case PrismaticStorage.get(cache, key) do
      {:ok, value} ->
        # Cache hit - return immediately
        {:ok, value}

      {:error, :not_found} ->
        # Cache miss - fetch from database
        with {:ok, value} <- PrismaticStorage.get(database, key) do
          # Warm cache asynchronously
          Task.start(fn ->
            PrismaticStorage.put(cache, key, value, ttl: 3600)
          end)
          {:ok, value}
        end

      {:error, reason} ->
        # Cache error - fallback to database
        Logger.warning("Cache error: #{inspect(reason)}, falling back to database")
        PrismaticStorage.get(database, key)
    end
  end

  def put(key, value, opts \\ []) do
    cache = Keyword.get(opts, :cache, :default_cache)
    database = Keyword.get(opts, :database, :default_db)
    ttl = Keyword.get(opts, :ttl, 3600)

    # Write-through: update database first, then cache
    with :ok <- PrismaticStorage.put(database, key, value),
         :ok <- PrismaticStorage.put(cache, key, value, ttl: ttl) do
      :ok
    else
      {:error, reason} ->
        Logger.error("Write-through failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  def invalidate(key, opts \\ []) do
    cache = Keyword.get(opts, :cache, :default_cache)
    PrismaticStorage.delete(cache, key)
  end
end
```

### Example 2: Multi-Backend Health Dashboard

**Scenario**: Implement real-time health monitoring dashboard for all adapters

**Agent Deployment**:

1. **Architecture Design** (`/storage_core_architect` + `/devops_operations_engineer`)
   - Define health check metrics
   - Design telemetry event structure
   - Plan alert thresholds

2. **Implementation** (`/elixir_core_specialist` + `/devops_operations_engineer`)
   ```elixir
   defmodule PrismaticStorage.Health do
     use GenServer

     def all_health_checks do
       adapters = PrismaticStorage.Config.all_adapters()

       adapters
       |> Task.async_stream(&health_check/1, timeout: 5000)
       |> Enum.map(fn
         {:ok, result} -> result
         {:exit, _} -> %{status: :timeout}
       end)
     end

     defp health_check(adapter) do
       start_time = System.monotonic_time()

       status = case adapter.health_check() do
         :ok -> :healthy
         {:error, reason} -> {:unhealthy, reason}
       end

       latency = System.monotonic_time() - start_time

       :telemetry.execute(
         [:prismatic_storage, :health_check],
         %{latency: latency},
         %{adapter: adapter, status: status}
       )

       %{
         adapter: adapter,
         status: status,
         latency_us: System.convert_time_unit(latency, :native, :microsecond),
         timestamp: DateTime.utc_now()
       }
     end
   end
   ```

3. **Telemetry Integration** (`/devops_operations_engineer`)
   - Attach Prometheus metrics exporters
   - Configure AlertManager rules
   - Set up Grafana dashboards

### Example 3: Streaming Migration Pipeline

**Scenario**: Migrate 10M records from ETS to PostgreSQL with zero downtime

**Agent Deployment**:

1. **Migration Planning** (`/migration_orchestration_specialist`)
   - Design migration phases
   - Plan rollback strategy
   - Define success criteria

2. **Pipeline Design** (`/elixir_core_specialist` + `/backend_performance_engineer`)
   ```elixir
   defmodule PrismaticStorage.Migration.Pipeline do
     alias PrismaticStorage.Migration.{Producer, Transformer, Writer}

     def migrate(source, dest, opts \\ []) do
       batch_size = Keyword.get(opts, :batch_size, 5000)
       stages = Keyword.get(opts, :stages, System.schedulers_online())

       # Track migration progress
       {:ok, tracker} = PrismaticStorage.Migration.Tracker.start_link()

       # Set up GenStage pipeline
       {:ok, producer} = Producer.start_link(
         adapter: source,
         batch_size: batch_size,
         tracker: tracker
       )

       pipeline =
         Flow.from_stage(producer, stages: stages, max_demand: batch_size)
         |> Flow.partition(stages: stages)
         |> Flow.map(&Transformer.transform/1)
         |> Flow.map(&Transformer.validate/1)
         |> Flow.each(&Writer.write(dest, &1, tracker))

       # Monitor progress
       Task.start(fn -> monitor_progress(tracker, opts) end)

       {:ok, producer, pipeline, tracker}
     end

     defp monitor_progress(tracker, opts) do
       Stream.interval(1000)
       |> Enum.each(fn _ ->
         stats = PrismaticStorage.Migration.Tracker.stats(tracker)

         Logger.info("""
         Migration Progress:
           Processed: #{stats.processed}
           Success: #{stats.success}
           Failed: #{stats.failed}
           Rate: #{stats.rate_per_second}/s
         """)

         :telemetry.execute(
           [:prismatic_storage, :migration, :progress],
           stats,
           %{source: source, destination: dest}
         )
       end)
     end
   end
   ```

3. **Testing** (`/qa_testing_specialist`)
   - Verify data integrity
   - Test rollback procedures
   - Chaos testing (adapter failures mid-migration)

## Coordination Workflows

### Multi-Agent Collaboration for Orchestration

```mermaid
graph TB
    subgraph Supreme Command
        SC[/storage_core_architect]
        TC[/tactical_command]
        PC[/px_architecture_coordinator]
    end

    subgraph Primary Agents
        SA[/storage_architecture_expert]
        BP[/backend_performance_engineer]
        EC[/elixir_core_specialist]
        QT[/qa_testing_specialist]
        QR[/qa_review_specialist]
    end

    subgraph Supporting Agents
        DB[/database_core_specialist]
        SE[/search_intelligence_platform_coordinator]
        MO[/migration_orchestration_specialist]
        DO[/devops_operations_engineer]
    end

    SC -->|Strategic Direction| SA
    TC -->|Tactical Coordination| SA
    PC -->|Platform Integration| SC

    SA -->|Orchestration Design| EC
    SA -->|Performance Requirements| BP
    EC -->|Implementation| QT
    BP -->|Optimization| QT

    QT -->|Test Results| QR
    QR -->|Approval| SC

    DB -.->|DB Adapter| SA
    SE -.->|Search Adapter| SA
    MO -.->|Migration| SA
    DO -.->|Operations| SA
```

## Domain-Specific Coordinators

### Storage Orchestration Coordination

- **Primary Coordinator**: `/storage_core_architect`
- **Operational Coordinator**: `/storage_architecture_expert`
- **Coordinates With**:
  - Adapter specialists for specific backends
  - Performance engineer for optimization
  - Migration specialist for data movement
  - Operations engineer for monitoring

### Cross-Domain Integration

- **Platform Coordinator**: `/px_architecture_coordinator`
- **Ensures**:
  - Consistent orchestration patterns across platform
  - Proper telemetry integration
  - Health check standardization
  - Error handling consistency

## Agent Registry References

- **Platform Registry**: [../../.claude/AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md)
- **Storage Core Architect**: [../../.claude/agents/domain/storage-core-architect.md](../../.claude/agents/domain/storage-core-architect.md)
- **Storage Architecture Expert**: [../../.claude/agents/storage-architecture-expert.md](../../.claude/agents/storage-architecture-expert.md)
- **Backend Performance Engineer**: [../../.claude/agents/backend-performance-engineer.md](../../.claude/agents/backend-performance-engineer.md)
- **Tactical Command**: [../../.claude/agents/meta/tactical-command.md](../../.claude/agents/meta/tactical-command.md)

## Related Documentation

- **Core Documentation**: [README.md](./README.md)
- **Technical Guide**: [CLAUDE.md](./CLAUDE.md) *(to be created)*
- **Root Storage Architecture**: [../../CLAUDE.md#storage-layer](../../CLAUDE.md)
- **Storage Core**: [../prismatic_storage_core/CLAUDE.md](../prismatic_storage_core/CLAUDE.md)
- **Storage Patterns**: [../../.claude/fragments/storage-orchestration-patterns.md](../../.claude/fragments/storage-orchestration-patterns.md)

## Best Practices

### When to Deploy Which Agents

#### Multi-Backend Coordination
- **Always**: `/storage_core_architect`, `/storage_architecture_expert`, `/elixir_core_specialist`
- **Often**: `/backend_performance_engineer`, `/qa_testing_specialist`
- **Sometimes**: Adapter-specific specialists

#### Health Monitoring
- **Always**: `/devops_operations_engineer`, `/storage_architecture_expert`
- **Often**: `/backend_performance_engineer`, `/elixir_core_specialist`
- **Sometimes**: `/qa_testing_specialist`

#### Migration Operations
- **Always**: `/migration_orchestration_specialist`, `/storage_architecture_expert`, `/elixir_core_specialist`
- **Often**: `/backend_performance_engineer`, `/qa_testing_specialist`
- **Sometimes**: `/devops_operations_engineer`

#### Production Issues
- **Immediate**: `/storage_commando`, `/tactical_command`
- **Follow-up**: `/storage_architecture_expert`, `/devops_operations_engineer`
- **Root Cause**: `/backend_performance_engineer`, `/elixir_core_specialist`

---

**Last Updated**: 2025-10-01
**Maintained By**: korczis
**Agent Authority**: `/storage_core_architect` (Supreme) → `/storage_architecture_expert` (Operational)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
