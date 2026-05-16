---
"name": "optimize"
"description": "Performance analysis and optimization recommendations with bottleneck identification and systematic improvement strategies for high-performance system tuning"
"argument-hint": "[COMPONENT] [OPTIMIZATION-TYPE]"
"allowed-tools": "Task, Read, Write, Edit, Grep, Glob, Bash"
"version": "1.0.0"
"category": "performance-optimization"
"classification": "PERFORMANCE_OPTIMIZATION"
"operational-authority": "Multi-Agent Performance Engineering + Optimization Specialists"
"mission-type": "Systematic Performance Optimization with Bottleneck Resolution"
"auto-routing": "INTELLIGENT EXPERT DISCOVERY"
"output": "PERFORMANCE ANALYSIS + OPTIMIZATION PLAN + IMPLEMENTATION GUIDE + BENCHMARKS + MONITORING SETUP + REGRESSION PREVENTION"
"requires-user-input": "false"
"interactive": "false"
"estimated-duration": "20-90 minutes"
"success-metrics": "Bottlenecks identified, optimization targets prioritized, performance improvements measured, monitoring established"
"quality-gates": "Performance baseline established, optimization impact validated, regression prevention implemented, monitoring coverage verified"
"agent-fallbacks": "backend-performance-engineer, database-core-specialist, performance-optimization-conductor"
"emergency-escalation": "prismatic-supreme-commander"
"priority-handling": "critical-performance-issues-first"
"batch-processing": "true"
"parallel-execution": "true"
"model": "claude-sonnet-4-20250514"
---

<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/optimize`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# ⚡ /optimize - Performance Optimization Command

| Attribute | Value |
|-----------|-------|
| **Classification** | PERFORMANCE OPTIMIZATION |
| **Operational Authority** | Multi-Agent Performance Engineering |
| **Mission Type** | Systematic Performance Optimization |
| **Auto-Routing** | INTELLIGENT EXPERT DISCOVERY |
| **Output** | PERFORMANCE ANALYSIS + OPTIMIZATION PLAN |

Comprehensive performance analysis and optimization with bottleneck identification, systematic improvement strategies, and performance monitoring.

## Mission Parameters

| Parameter | Value |
|-----------|-------|
| **Component** | $1 (system, database, api, storage, web, all) |
| **Optimization Type** | $2 (latency\|throughput\|memory\|cpu\|storage\|comprehensive) |
| **Agent Discovery** | AUTOMATIC (performance + domain experts) |
| **Optimization Approach** | SYSTEMATIC (data-driven improvement) |
| **Output Format** | Analysis reports, optimization plans, benchmarks |

## Command Workflow

```
USER INPUT: /optimize "database-queries" "latency"
    ↓
PHASE 1: PERFORMANCE BASELINE ESTABLISHMENT
    ├── Current performance measurement
    ├── Bottleneck identification
    ├── Resource utilization analysis
    ├── Performance trend analysis
    └── Baseline documentation
    ↓
PHASE 2: OPTIMIZATION TEAM ASSEMBLY
    ├── Discover performance experts
    ├── Select component specialists
    ├── Include optimization engineers
    ├── Add monitoring specialists
    └── Form optimization council
    ↓
PHASE 3: COMPREHENSIVE ANALYSIS
    ├── Profiling and instrumentation
    ├── Bottleneck root cause analysis
    ├── Performance pattern identification
    ├── Resource constraint analysis
    └── Optimization opportunity assessment
    ↓
PHASE 4: OPTIMIZATION STRATEGY DEVELOPMENT
    ├── Optimization priority ranking
    ├── Implementation effort estimation
    ├── Risk/benefit analysis
    ├── Performance target setting
    └── Optimization roadmap creation
    ↓
PHASE 5: IMPLEMENTATION GUIDANCE
    ├── Detailed optimization procedures
    ├── Code examples and patterns
    ├── Configuration recommendations
    ├── Monitoring and validation setup
    └── Performance regression prevention
    ↓
PHASE 6: VALIDATION AND MONITORING
    ├── Performance improvement validation
    ├── Benchmark comparison
    ├── Continuous monitoring setup
    ├── Alert configuration
    └── Deliverable: Complete optimization package
```

## Agent Discovery Algorithm

**Performance Optimization Team Selection**:

1. **Performance Expertise** (50%):
   - Always include: backend-performance-engineer (lead)
   - Optimization patterns → performance-optimization-conductor
   - System profiling → elixir-core-specialist
   - Database optimization → database-core-specialist

2. **Component Matching** (35%):
   - "database" → database-core-specialist, storage-architecture-expert
   - "web" → phoenix-liveview-specialist, frontend-dashboard-specialist
   - "storage" → storage-core-architect, storage specialists
   - "api" → backend-performance-engineer, API specialists

3. **Optimization Type** (15%):
   - "latency" → response time specialists
   - "throughput" → scalability experts
   - "memory" → memory optimization specialists
   - "cpu" → computational efficiency experts

## Performance Optimization Categories

### 1. Database Query Optimization

**Purpose**: Optimize database query performance and reduce latency

```bash
/optimize "database-queries" "latency"
```

**Database Optimization Analysis**:

```elixir
defmodule PrismaticOptimization.Database do
  @moduledoc """
  Comprehensive database performance optimization

  Analyzes query patterns, identifies bottlenecks, and provides
  systematic optimization recommendations.
  """

  def analyze_database_performance(database_config) do
    %{
      query_analysis: analyze_slow_queries(),
      index_analysis: analyze_index_usage(),
      connection_analysis: analyze_connection_patterns(),
      resource_analysis: analyze_database_resources(),
      optimization_recommendations: generate_db_optimizations()
    }
  end

  defp analyze_slow_queries do
    # Get slow query log and analyze patterns
    slow_queries = DatabaseProfiler.get_slow_queries(limit: 100)

    analysis = %{
      total_slow_queries: length(slow_queries),
      average_execution_time: calculate_average_time(slow_queries),
      query_patterns: identify_query_patterns(slow_queries),
      most_problematic: identify_worst_queries(slow_queries, 10)
    }

    # Detailed analysis of top problematic queries
    detailed_analysis =
      analysis.most_problematic
      |> Enum.map(fn query ->
        %{
          query: query.sql,
          execution_time: query.execution_time,
          frequency: query.frequency,
          impact_score: calculate_impact_score(query),
          optimization_suggestions: suggest_query_optimizations(query)
        }
      end)

    Map.put(analysis, :detailed_analysis, detailed_analysis)
  end

  defp suggest_query_optimizations(query) do
    suggestions = []

    # Check for missing indexes
    suggestions = if missing_indexes?(query) do
      ["Add indexes for WHERE clauses: #{identify_missing_indexes(query)}" | suggestions]
    else
      suggestions
    end

    # Check for N+1 queries
    suggestions = if n_plus_one_pattern?(query) do
      ["Use preloads or joins to eliminate N+1 queries" | suggestions]
    else
      suggestions
    end

    # Check for unnecessary columns
    suggestions = if select_star_pattern?(query) do
      ["Select only necessary columns instead of SELECT *" | suggestions]
    else
      suggestions
    end

    # Check for suboptimal joins
    suggestions = if suboptimal_joins?(query) do
      ["Optimize JOIN order and conditions: #{analyze_join_optimization(query)}" | suggestions]
    else
      suggestions
    end

    suggestions
  end

  def implement_database_optimizations(optimizations) do
    Enum.map(optimizations, fn optimization ->
      case optimization.type do
        :add_index ->
          implement_index_optimization(optimization)

        :query_rewrite ->
          implement_query_optimization(optimization)

        :connection_pool ->
          implement_connection_optimization(optimization)

        :configuration ->
          implement_config_optimization(optimization)
      end
    end)
  end

  defp implement_index_optimization(optimization) do
    index_sql = generate_index_sql(optimization)

    Logger.info("Creating index: #{index_sql}")

    case Ecto.Adapters.SQL.query(Repo, index_sql) do
      {:ok, _} ->
        # Measure performance improvement
        performance_before = measure_query_performance(optimization.target_query)
        :timer.sleep(1000)  # Allow index to be used
        performance_after = measure_query_performance(optimization.target_query)

        improvement = calculate_performance_improvement(performance_before, performance_after)

        {:ok, %{
          index_created: optimization.index_name,
          performance_improvement: improvement,
          sql: index_sql
        }}

      {:error, reason} ->
        {:error, {:index_creation_failed, reason}}
    end
  end

  defp generate_index_sql(optimization) do
    case optimization.index_type do
      :btree ->
        "CREATE INDEX CONCURRENTLY #{optimization.index_name} ON #{optimization.table} (#{Enum.join(optimization.columns, ", ")})"

      :partial ->
        "CREATE INDEX CONCURRENTLY #{optimization.index_name} ON #{optimization.table} (#{Enum.join(optimization.columns, ", ")}) WHERE #{optimization.condition}"

      :composite ->
        "CREATE INDEX CONCURRENTLY #{optimization.index_name} ON #{optimization.table} (#{Enum.join(optimization.columns, ", ")}) INCLUDE (#{Enum.join(optimization.include_columns, ", ")})"
    end
  end
end
```

**Database Optimization Examples**:

**Before**: N+1 Query Problem
```elixir
# Inefficient: N+1 queries
def get_users_with_posts do
  users = Repo.all(User)

  Enum.map(users, fn user ->
    posts = Repo.all(from p in Post, where: p.user_id == ^user.id)
    %{user: user, posts: posts}
  end)
end
```

**After**: Optimized with Preloads
```elixir
# Efficient: Single query with preloads
def get_users_with_posts do
  Repo.all(
    from u in User,
    preload: [:posts]
  )
end

# Or with join for more control
def get_users_with_posts do
  Repo.all(
    from u in User,
    join: p in assoc(u, :posts),
    preload: [posts: p]
  )
end
```

**Performance Impact**:
- Before: 101 queries (1 + 100 users)
- After: 1-2 queries
- Improvement: 50x faster response time

---

### 2. API Response Time Optimization

**Purpose**: Optimize API endpoint performance and reduce response times

```bash
/optimize "api-endpoints" "latency"
```

**API Optimization Analysis**:

```elixir
defmodule PrismaticOptimization.API do
  def analyze_api_performance(endpoint_config) do
    %{
      endpoint_analysis: analyze_slow_endpoints(),
      middleware_analysis: analyze_middleware_overhead(),
      serialization_analysis: analyze_serialization_performance(),
      caching_analysis: analyze_caching_opportunities(),
      optimization_recommendations: generate_api_optimizations()
    }
  end

  defp analyze_slow_endpoints do
    # Analyze telemetry data for slow endpoints
    slow_endpoints = TelemetryCollector.get_slow_endpoints(
      threshold: 200,  # milliseconds
      timeframe: :last_24_hours
    )

    Enum.map(slow_endpoints, fn endpoint ->
      %{
        path: endpoint.path,
        method: endpoint.method,
        avg_response_time: endpoint.avg_response_time,
        p95_response_time: endpoint.p95_response_time,
        request_count: endpoint.request_count,
        bottlenecks: identify_endpoint_bottlenecks(endpoint)
      }
    end)
  end

  def implement_api_optimizations(optimizations) do
    Enum.map(optimizations, fn optimization ->
      case optimization.type do
        :add_caching ->
          implement_response_caching(optimization)

        :optimize_serialization ->
          implement_serialization_optimization(optimization)

        :add_compression ->
          implement_compression(optimization)

        :optimize_database_calls ->
          implement_database_optimization(optimization)

        :add_connection_pooling ->
          implement_connection_pooling(optimization)
      end
    end)
  end

  defp implement_response_caching(optimization) do
    # Add caching middleware to specific endpoints
    cache_config = %{
      ttl: optimization.ttl,
      cache_key_generator: optimization.key_generator,
      invalidation_rules: optimization.invalidation_rules
    }

    # Example: Add ETS-based response caching
    defmodule ResponseCache do
      @cache_table :response_cache

      def init do
        :ets.new(@cache_table, [:set, :public, :named_table])
      end

      def get(cache_key) do
        case :ets.lookup(@cache_table, cache_key) do
          [{^cache_key, {response, expires_at}}] ->
            if DateTime.compare(DateTime.utc_now(), expires_at) == :lt do
              {:hit, response}
            else
              :ets.delete(@cache_table, cache_key)
              :miss
            end

          [] ->
            :miss
        end
      end

      def put(cache_key, response, ttl_seconds) do
        expires_at = DateTime.add(DateTime.utc_now(), ttl_seconds, :second)
        :ets.insert(@cache_table, {cache_key, {response, expires_at}})
      end
    end

    {:ok, %{
      cache_middleware_added: optimization.endpoints,
      cache_config: cache_config,
      expected_improvement: "50-80% response time reduction for cached responses"
    }}
  end
end
```

**API Optimization Examples**:

**Before**: Slow API Response
```elixir
defmodule MyAppWeb.UserController do
  def index(conn, _params) do
    # Inefficient: Multiple database calls
    users = Repo.all(User)
    user_stats = Enum.map(users, &calculate_user_stats/1)
    user_preferences = Enum.map(users, &get_user_preferences/1)

    # Inefficient: Heavy serialization
    response = %{
      users: users,
      stats: user_stats,
      preferences: user_preferences,
      metadata: generate_heavy_metadata()
    }

    json(conn, response)
  end
end
```

**After**: Optimized API Response
```elixir
defmodule MyAppWeb.UserController do
  # Add caching for expensive operations
  @cache_ttl 300  # 5 minutes

  def index(conn, params) do
    cache_key = generate_cache_key(params)

    case ResponseCache.get(cache_key) do
      {:hit, cached_response} ->
        conn
        |> put_resp_header("x-cache", "hit")
        |> json(cached_response)

      :miss ->
        response = build_optimized_response(params)
        ResponseCache.put(cache_key, response, @cache_ttl)

        conn
        |> put_resp_header("x-cache", "miss")
        |> json(response)
    end
  end

  defp build_optimized_response(params) do
    # Efficient: Single optimized query with preloads
    users =
      User
      |> join(:left, [u], s in UserStats, on: u.id == s.user_id)
      |> join(:left, [u], p in UserPreferences, on: u.id == p.user_id)
      |> select([u, s, p], %{
        id: u.id,
        name: u.name,
        email: u.email,
        stats: %{posts: s.post_count, likes: s.like_count},
        preferences: %{theme: p.theme, notifications: p.notifications}
      })
      |> limit(100)  # Pagination
      |> Repo.all()

    # Lightweight metadata
    %{
      users: users,
      pagination: build_pagination_info(params),
      cache_timestamp: DateTime.utc_now()
    }
  end
end
```

**Performance Impact**:
- Before: 800ms average response time
- After: 150ms average (80% improvement)
- Cache hits: 50ms response time (95% improvement)

---

### 3. Memory Usage Optimization

**Purpose**: Optimize memory usage and prevent memory leaks

```bash
/optimize "memory-usage" "memory"
```

**Memory Optimization Analysis**:

```elixir
defmodule PrismaticOptimization.Memory do
  def analyze_memory_usage do
    %{
      process_memory: analyze_process_memory(),
      ets_memory: analyze_ets_usage(),
      binary_memory: analyze_binary_usage(),
      memory_trends: analyze_memory_trends(),
      leak_detection: detect_memory_leaks(),
      optimization_recommendations: generate_memory_optimizations()
    }
  end

  defp analyze_process_memory do
    # Get memory usage of all processes
    processes = Process.list()

    process_info =
      processes
      |> Enum.map(fn pid ->
        case Process.info(pid, [:memory, :message_queue_len, :dictionary]) do
          nil -> nil
          info ->
            %{
              pid: pid,
              memory: info[:memory],
              message_queue_len: info[:message_queue_len],
              dictionary: info[:dictionary],
              process_type: identify_process_type(pid)
            }
        end
      end)
      |> Enum.filter(& &1)
      |> Enum.sort_by(& &1.memory, :desc)

    # Identify top memory consumers
    top_consumers = Enum.take(process_info, 20)

    # Identify processes with large message queues
    large_queues = Enum.filter(process_info, fn proc ->
      proc.message_queue_len > 1000
    end)

    %{
      total_processes: length(processes),
      top_memory_consumers: top_consumers,
      large_message_queues: large_queues,
      total_process_memory: Enum.sum(Enum.map(process_info, & &1.memory))
    }
  end

  def implement_memory_optimizations(optimizations) do
    Enum.map(optimizations, fn optimization ->
      case optimization.type do
        :reduce_binary_copying ->
          implement_binary_optimization(optimization)

        :optimize_ets_usage ->
          implement_ets_optimization(optimization)

        :fix_memory_leak ->
          implement_leak_fix(optimization)

        :optimize_process_memory ->
          implement_process_optimization(optimization)
      end
    end)
  end

  defp implement_binary_optimization(optimization) do
    # Example: Optimize binary usage in large data processing
    # Before: Creates many binary copies
    defmodule DataProcessor.Before do
      def process_large_file(file_path) do
        file_path
        |> File.read!()
        |> String.split("\n")
        |> Enum.map(&String.trim/1)           # Creates binary copies
        |> Enum.map(&String.upcase/1)         # Creates more copies
        |> Enum.filter(&valid_line?/1)
        |> Enum.map(&parse_line/1)
      end
    end

    # After: Streaming with minimal binary copying
    defmodule DataProcessor.After do
      def process_large_file(file_path) do
        file_path
        |> File.stream!([], :line)
        |> Stream.map(&String.trim/1)
        |> Stream.map(&String.upcase/1)
        |> Stream.filter(&valid_line?/1)
        |> Stream.map(&parse_line/1)
        |> Enum.to_list()
      end
    end

    {:ok, %{
      optimization: "Binary copying reduced through streaming",
      memory_reduction: "70-90% for large file processing",
      implementation: "Stream-based processing instead of Enum"
    }}
  end
end
```

**Memory Optimization Examples**:

**Before**: Memory Inefficient GenServer
```elixir
defmodule DataCache do
  use GenServer

  # Inefficient: Stores everything in state
  def handle_call({:get, key}, _from, state) do
    case Map.get(state.data, key) do
      nil ->
        # Loads large data into memory
        data = load_large_data(key)
        new_state = put_in(state.data[key], data)
        {:reply, data, new_state}  # Keeps growing

      data ->
        {:reply, data, state}
    end
  end
end
```

**After**: Memory Efficient with ETS
```elixir
defmodule DataCache do
  use GenServer

  def init(_) do
    # Use ETS for large data storage
    table = :ets.new(:data_cache, [:set, :protected])
    {:ok, %{table: table, metadata: %{}}}
  end

  def handle_call({:get, key}, _from, state) do
    case :ets.lookup(state.table, key) do
      [{^key, data}] ->
        {:reply, data, state}

      [] ->
        data = load_large_data(key)
        :ets.insert(state.table, {key, data})

        # Only store metadata in GenServer state
        new_metadata = Map.put(state.metadata, key, DateTime.utc_now())
        {:reply, data, %{state | metadata: new_metadata}}
    end
  end

  # Periodic cleanup to prevent unbounded growth
  def handle_info(:cleanup, state) do
    cutoff = DateTime.add(DateTime.utc_now(), -3600, :second)

    expired_keys =
      state.metadata
      |> Enum.filter(fn {_key, timestamp} ->
        DateTime.compare(timestamp, cutoff) == :lt
      end)
      |> Enum.map(fn {key, _} -> key end)

    Enum.each(expired_keys, &:ets.delete(state.table, &1))

    new_metadata = Map.drop(state.metadata, expired_keys)

    Process.send_after(self(), :cleanup, 300_000)  # 5 minutes
    {:noreply, %{state | metadata: new_metadata}}
  end
end
```

---

### 4. Storage Performance Optimization

**Purpose**: Optimize storage adapter performance and throughput

```bash
/optimize "storage-adapters" "throughput"
```

**Storage Optimization**:

```elixir
defmodule PrismaticOptimization.Storage do
  def optimize_storage_performance(adapter_type) do
    case adapter_type do
      :ets ->
        optimize_ets_performance()

      :ecto ->
        optimize_ecto_performance()

      :meilisearch ->
        optimize_meilisearch_performance()

      :all ->
        %{
          ets: optimize_ets_performance(),
          ecto: optimize_ecto_performance(),
          meilisearch: optimize_meilisearch_performance()
        }
    end
  end

  defp optimize_ets_performance do
    # ETS-specific optimizations
    optimizations = [
      %{
        type: :table_type_optimization,
        description: "Use ordered_set for range queries, set for key lookups",
        implementation: """
        # For range queries
        :ets.new(:my_table, [:ordered_set, :public, :named_table])

        # For key-value lookups
        :ets.new(:my_table, [:set, :public, :named_table])
        """,
        performance_gain: "30-50% for appropriate use cases"
      },
      %{
        type: :batch_operations,
        description: "Use bulk insert operations for better throughput",
        implementation: """
        # Instead of multiple single inserts
        records = [{"key1", "value1"}, {"key2", "value2"}]
        :ets.insert(:my_table, records)
        """,
        performance_gain: "200-500% for bulk operations"
      },
      %{
        type: :read_concurrency,
        description: "Enable read_concurrency for high-read workloads",
        implementation: """
        :ets.new(:my_table, [:set, :public, :named_table,
                             read_concurrency: true])
        """,
        performance_gain: "100-300% for read-heavy workloads"
      }
    ]

    %{
      adapter: :ets,
      optimizations: optimizations,
      monitoring: setup_ets_monitoring()
    }
  end

  defp optimize_ecto_performance do
    optimizations = [
      %{
        type: :connection_pool_optimization,
        description: "Optimize connection pool size and settings",
        implementation: """
        config :my_app, MyApp.Repo,
          pool_size: 20,
          queue_target: 5000,
          queue_interval: 5000,
          prepare: :named,
          timeout: 60_000
        """,
        performance_gain: "20-40% for high-concurrency workloads"
      },
      %{
        type: :query_optimization,
        description: "Use prepared statements and optimize queries",
        implementation: """
        # Use prepare: :named for repeated queries
        def get_user_by_email(email) do
          Repo.one(
            from u in User,
            where: u.email == ^email,
            limit: 1
          )
        end
        """,
        performance_gain: "10-25% for repeated queries"
      },
      %{
        type: :batch_operations,
        description: "Use Repo.insert_all for bulk operations",
        implementation: """
        # Instead of multiple single inserts
        users = [%{name: "User1"}, %{name: "User2"}]
        Repo.insert_all(User, users)
        """,
        performance_gain: "500-1000% for bulk inserts"
      }
    ]

    %{
      adapter: :ecto,
      optimizations: optimizations,
      monitoring: setup_ecto_monitoring()
    }
  end
end
```

## Quality Gates

```
GATE 1: PERFORMANCE BASELINE ESTABLISHED
├── Current performance metrics collected
├── Bottlenecks accurately identified
├── Resource constraints documented
├── Performance trends analyzed
└── PASS/FAIL

GATE 2: OPTIMIZATION IMPACT VALIDATED
├── Performance improvements measured
├── Optimization effectiveness verified
├── No performance regressions introduced
├── Resource utilization improved
└── PASS/FAIL

GATE 3: REGRESSION PREVENTION IMPLEMENTED
├── Performance monitoring in place
├── Alert thresholds configured
├── Automated performance testing setup
├── Performance regression detection active
└── PASS/FAIL

GATE 4: MONITORING COVERAGE VERIFIED
├── Key performance metrics monitored
├── Performance dashboards operational
├── Alert notifications configured
├── Performance trend tracking active
└── PASS/FAIL
```

## Deliverable Structure

```
optimization-[component]-[type]-[timestamp]/
├── optimization-summary.md
├── performance-analysis/
│   ├── baseline-metrics.md
│   ├── bottleneck-analysis.md
│   ├── profiling-results/
│   └── performance-trends.md
├── optimization-plan/
│   ├── optimization-priorities.md
│   ├── implementation-roadmap.md
│   ├── risk-benefit-analysis.md
│   └── performance-targets.md
├── implementation-guide/
│   ├── code-optimizations/
│   ├── configuration-changes/
│   ├── infrastructure-improvements/
│   └── deployment-procedures.md
├── validation-results/
│   ├── before-after-benchmarks.md
│   ├── performance-improvement-report.md
│   ├── regression-test-results.md
│   └── monitoring-setup.md
└── OPTIMIZATION-EXECUTION-REPORT.md
```

## Performance Targets

### Latency Targets
- **API endpoints**: < 200ms P95 response time
- **Database queries**: < 100ms P95 execution time
- **Storage operations**: < 50ms P95 operation time
- **Web page loads**: < 2s first contentful paint

### Throughput Targets
- **API endpoints**: > 1000 requests/second
- **Database operations**: > 5000 queries/second
- **Storage operations**: > 10000 operations/second
- **Message processing**: > 50000 messages/second

### Resource Targets
- **CPU utilization**: < 70% average, < 90% peak
- **Memory usage**: < 80% of available RAM
- **Disk I/O**: < 80% utilization
- **Network bandwidth**: < 70% utilization

## Performance Metrics

- **Baseline Establishment**: 10-30 minutes
- **Agent Discovery**: <500ms
- **Performance Analysis**: 20-60 minutes
- **Optimization Planning**: 15-45 minutes
- **Implementation Guidance**: 10-30 minutes
- **Validation Setup**: 10-20 minutes
- **Total**: 20-90 minutes

## Related Commands

- `/optimize` → `/perf-profile` (detailed performance profiling)
- `/optimize` → `/health` (monitor health during optimization)
- `/optimize` → `/test` (performance regression testing)
- `/optimize` → `/review` (code review for optimizations)

## Configuration

```bash
/optimize "component" "type" --targets=aggressive --monitoring=comprehensive --regression-tests
```

**Flags**:
- `--targets=[conservative|balanced|aggressive]` - Performance improvement targets
- `--monitoring=[basic|comprehensive|paranoid]` - Monitoring level
- `--regression-tests` - Include automated regression test setup
- `--baseline-period=N` - Days of baseline data to analyze
- `--implementation-priority=[low|medium|high]` - Implementation urgency

---

**Command Status**: ✅ Active
**Version**: 1.0.0
**Last Updated**: 2025-10-02

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
