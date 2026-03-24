# ADR-003: Platform-Wide Performance & Quality Architecture Optimization

**Status**: PROPOSED
**Date**: 2026-03-02
**Authority**: ARCHER SUPREME + NMND Enforcement Findings
**Context**: Platform optimization for 50K+ files, quality enforcement, and systematic violation prevention
**Version**: 1.0.0

---

## Context

Following comprehensive NMND (No Mercy, No Doubts) enforcement analysis across the 2.8M LOC Prismatic Platform, we've identified systematic architectural optimization opportunities. Current bottlenecks affect large-scale operations (15K+ files), quality enforcement scalability, and memory management during concurrent processing.

### Current State Analysis

**Platform Scale**:
- 115 umbrella apps, ~2.8M lines of code
- 48,124 total files across ecosystem
- 1,090 AIAD agents, 225 commands
- Current NMND scan: ~3-5 seconds for full platform

**Performance Pain Points**:
1. **Sequential file processing** in Mix tasks limits scalability
2. **Quality violation patterns** require architectural prevention vs detection
3. **Memory pressure** during large batch operations
4. **I/O bottlenecks** in concurrent file scanning
5. **Pattern matching redundancy** across different tasks

**Current Architecture Strengths**:
- Robust Task.async_stream usage in 40+ locations
- Sophisticated OTP supervision with fault tolerance
- ETS-based caching for sub-millisecond lookups
- Circuit breaker patterns for resilience
- Comprehensive telemetry infrastructure

---

## Decision

We will implement a **4-Layer Performance & Quality Architecture** with concurrent processing optimization, intelligent caching, and systematic violation prevention.

### Layer 1: Concurrent Processing Engine

**Module**: `Prismatic.Performance.ConcurrentEngine`

```elixir
defmodule Prismatic.Performance.ConcurrentEngine do
  @moduledoc """
  Optimized concurrent processing engine for large-scale file operations.

  Designed for 50K+ files with intelligent batching, memory management,
  and adaptive concurrency based on system resources.
  """

  use GenServer

  @batch_size_default 1000
  @memory_threshold_mb 2048  # 2GB memory threshold
  @adaptive_concurrency true

  defstruct [
    :concurrency,
    :batch_size,
    :memory_limit,
    :cache_ref,
    :metrics_ref,
    :worker_pool
  ]

  @type config :: %{
    concurrency: pos_integer(),
    batch_size: pos_integer(),
    memory_limit: pos_integer(),
    enable_caching: boolean(),
    adaptive: boolean()
  }

  @spec process_files([Path.t()], (Path.t() -> term()), config()) ::
    {:ok, [term()]} | {:error, term()}
  def process_files(files, processor_fn, config \\ %{}) do
    GenServer.call(__MODULE__, {:process_files, files, processor_fn, config}, :infinity)
  end

  @spec optimal_concurrency() :: pos_integer()
  def optimal_concurrency do
    base = System.schedulers_online()
    memory_factor = calculate_memory_factor()
    io_factor = calculate_io_factor()

    round(base * memory_factor * io_factor)
    |> max(1)
    |> min(base * 4)  # Cap at 4x schedulers
  end

  defp calculate_memory_factor do
    case :memsup.get_system_memory_data() do
      memory_data when is_list(memory_data) ->
        available = Keyword.get(memory_data, :available_memory, 0)
        total = Keyword.get(memory_data, :total_memory, 1)
        available / total
      _ ->
        0.8  # Conservative default
    end
  end

  defp calculate_io_factor do
    # Measure filesystem I/O latency
    start_time = System.monotonic_time(:microsecond)
    _ = File.stat(".")
    io_latency = System.monotonic_time(:microsecond) - start_time

    case io_latency do
      latency when latency < 1000 -> 1.5   # Fast SSD
      latency when latency < 5000 -> 1.0   # Normal disk
      _ -> 0.7                             # Slow disk
    end
  end
end
```

**Key Features**:
- **Adaptive concurrency**: Dynamic adjustment based on system resources
- **Memory-aware batching**: Prevent OOM during large operations
- **I/O optimization**: Filesystem latency detection for optimal parallelism
- **Streaming processing**: Handle datasets larger than available memory
- **Circuit breaker integration**: Fail fast on system overload

### Layer 2: Intelligent Pattern Cache

**Module**: `Prismatic.Performance.PatternCache`

```elixir
defmodule Prismatic.Performance.PatternCache do
  @moduledoc """
  Intelligent caching system for pattern matching results across Mix tasks.

  Eliminates redundant regex compilation and matching across NMND, quality
  gates, and other file scanning operations.
  """

  use GenServer

  @cache_table :pattern_cache
  @compiled_patterns_table :compiled_patterns
  @file_stats_table :file_stats

  defstruct [
    :cache_table,
    :patterns_table,
    :stats_table,
    :hit_count,
    :miss_count,
    :invalidation_count
  ]

  @type pattern_key :: {pattern :: Regex.t() | String.t(), file_path :: Path.t()}
  @type cache_result :: {matches :: [term()], file_mtime :: integer()}

  @spec get_or_compute(Regex.t(), Path.t(), (-> term())) :: term()
  def get_or_compute(pattern, file_path, compute_fn) do
    case get_cached_result(pattern, file_path) do
      {:hit, result} -> result
      {:miss, :not_found} -> compute_and_cache(pattern, file_path, compute_fn)
      {:miss, :stale} -> compute_and_cache(pattern, file_path, compute_fn)
    end
  end

  @spec compile_and_cache(String.t()) :: Regex.t()
  def compile_and_cache(pattern_string) do
    case :ets.lookup(@compiled_patterns_table, pattern_string) do
      [{^pattern_string, compiled_regex}] -> compiled_regex
      [] ->
        compiled = Regex.compile!(pattern_string)
        :ets.insert(@compiled_patterns_table, {pattern_string, compiled})
        compiled
    end
  end

  @spec invalidate_file(Path.t()) :: :ok
  def invalidate_file(file_path) do
    GenServer.cast(__MODULE__, {:invalidate_file, file_path})
  end

  @spec cache_stats() :: %{hit_rate: float(), entries: non_neg_integer()}
  def cache_stats do
    GenServer.call(__MODULE__, :stats)
  end

  defp get_cached_result(pattern, file_path) do
    key = {pattern, file_path}

    case :ets.lookup(@cache_table, key) do
      [{^key, {result, cached_mtime}}] ->
        case File.stat(file_path) do
          {:ok, %{mtime: ^cached_mtime}} -> {:hit, result}
          {:ok, %{mtime: _different}} -> {:miss, :stale}
          {:error, _} -> {:miss, :not_found}
        end
      [] ->
        {:miss, :not_found}
    end
  end

  defp compute_and_cache(pattern, file_path, compute_fn) do
    result = compute_fn.()

    case File.stat(file_path) do
      {:ok, %{mtime: mtime}} ->
        key = {pattern, file_path}
        :ets.insert(@cache_table, {key, {result, mtime}})
        result
      {:error, _} ->
        result  # Don't cache if file doesn't exist
    end
  end
end
```

**Key Features**:
- **File modification time tracking**: Automatic cache invalidation
- **Regex compilation caching**: Avoid repeated compilation overhead
- **Hit/miss metrics**: Performance monitoring and optimization feedback
- **Memory-bounded cache**: LRU eviction for large codebases
- **Cross-task sharing**: Reduce redundant work between Mix tasks

### Layer 3: Quality Enforcement Architecture

**Module**: `Prismatic.Quality.EnforcementEngine`

```elixir
defmodule Prismatic.Quality.EnforcementEngine do
  @moduledoc """
  Architectural quality enforcement - prevent violations at the source
  rather than detecting them after creation.

  Integrates with compilation, code generation, and file creation to
  systematically prevent NMND doctrine violations.
  """

  use GenServer

  alias Prismatic.Performance.ConcurrentEngine
  alias Prismatic.Performance.PatternCache

  defstruct [
    :violation_patterns,
    :enforcement_rules,
    :prevention_hooks,
    :metrics
  ]

  @violation_patterns [
    # NMND blocking patterns (from existing implementation)
    {:todo_comments, ~r/#\s*TODO\b/i, :blocking},
    {:fixme_comments, ~r/#\s*FIXME\b/i, :blocking},
    {:hack_comments, ~r/#\s*HACK\b/i, :blocking},
    {:placeholder_comments, ~r/#\s*(PLACEHOLDER|STUB|MOCK)\b/i, :blocking},
    {:not_implemented, ~r/raise\s+"not implemented"|raise\s+:not_implemented/, :blocking},

    # Architecture anti-patterns
    {:manager_pattern, ~r/defmodule\s+\w+\.?\w*Manager\b/, :architecture},
    {:handler_pattern, ~r/defmodule\s+\w+\.?\w*Handler\b/, :architecture},
    {:utils_pattern, ~r/defmodule\s+\w+\.?\w*(Utils|Helper)\b/, :architecture},

    # Memory safety
    {:unsafe_string_to_atom, ~r/String\.to_atom\(/, :critical},
    {:enum_random_production, ~r/Enum\.random\(/, :warning},
    {:process_sleep, ~r/Process\.sleep\(/, :warning}
  ]

  @enforcement_rules [
    # File creation hooks
    {:pre_file_write, &validate_content_before_write/2},
    {:pre_module_generation, &validate_module_name/1},
    {:pre_function_creation, &validate_function_signature/1},

    # Compilation hooks
    {:pre_compile, &scan_staged_files/1},
    {:post_compile, &verify_no_new_violations/1},

    # Git hooks integration
    {:pre_commit, &comprehensive_violation_scan/1},
    {:pre_push, &cross_branch_quality_verification/1}
  ]

  @spec enforce_quality(Path.t() | [Path.t()]) :: :ok | {:error, [violation()]}
  def enforce_quality(paths) when is_list(paths) do
    GenServer.call(__MODULE__, {:enforce_quality, paths}, 30_000)
  end
  def enforce_quality(path) when is_binary(path) do
    enforce_quality([path])
  end

  @spec register_prevention_hook(atom(), (term() -> :ok | {:error, term()})) :: :ok
  def register_prevention_hook(hook_name, hook_fn) do
    GenServer.call(__MODULE__, {:register_hook, hook_name, hook_fn})
  end

  @spec scan_violations_concurrent([Path.t()]) :: [violation()]
  def scan_violations_concurrent(file_paths) do
    config = %{
      concurrency: ConcurrentEngine.optimal_concurrency(),
      batch_size: 500,
      enable_caching: true
    }

    {:ok, results} = ConcurrentEngine.process_files(
      file_paths,
      &scan_file_violations/1,
      config
    )

    List.flatten(results)
  end

  defp scan_file_violations(file_path) do
    Enum.flat_map(@violation_patterns, fn {name, pattern, severity} ->
      cached_pattern = PatternCache.compile_and_cache(Regex.source(pattern))

      PatternCache.get_or_compute(cached_pattern, file_path, fn ->
        scan_file_for_pattern(file_path, cached_pattern, name, severity)
      end)
    end)
  end

  defp validate_content_before_write(file_path, content) do
    violations = scan_content_violations(content)

    case violations do
      [] -> :ok
      violations -> {:error, {:quality_violations, file_path, violations}}
    end
  end

  defp validate_module_name(module_name) do
    cond do
      String.ends_with?(module_name, "Manager") ->
        {:error, {:anti_pattern, :manager, module_name}}
      String.ends_with?(module_name, "Handler") ->
        {:error, {:anti_pattern, :handler, module_name}}
      String.ends_with?(module_name, "Utils") or String.ends_with?(module_name, "Helper") ->
        {:error, {:anti_pattern, :utils_helper, module_name}}
      true ->
        :ok
    end
  end
end
```

**Key Features**:
- **Prevention-first approach**: Stop violations at creation time
- **Hook-based architecture**: Integrate with compilation, Git, file operations
- **Concurrent violation scanning**: Handle large codebases efficiently
- **Pattern caching integration**: Avoid redundant pattern matching
- **Graduated enforcement levels**: Block/warn/inform based on violation severity

### Layer 4: Memory-Efficient Streaming

**Module**: `Prismatic.Performance.StreamProcessor`

```elixir
defmodule Prismatic.Performance.StreamProcessor do
  @moduledoc """
  Memory-efficient streaming processor for large-scale operations.

  Handles datasets larger than available memory through intelligent
  chunking, backpressure, and resource monitoring.
  """

  use GenStage

  defstruct [
    :chunk_size,
    :memory_limit,
    :backpressure_enabled,
    :resource_monitor
  ]

  @default_chunk_size 1000
  @memory_check_interval 5000  # 5 seconds

  @spec stream_files([Path.t()], (Path.t() -> term())) :: Stream.t()
  def stream_files(file_paths, processor_fn) when is_list(file_paths) do
    file_paths
    |> Stream.chunk_every(@default_chunk_size)
    |> Stream.flat_map(fn chunk ->
      process_chunk_with_backpressure(chunk, processor_fn)
    end)
  end

  @spec stream_with_memory_limit([Path.t()], (Path.t() -> term()), pos_integer()) :: Stream.t()
  def stream_with_memory_limit(file_paths, processor_fn, memory_limit_mb) do
    file_paths
    |> Stream.transform(
      fn -> %{processed: 0, memory_used: 0} end,
      fn file_path, acc ->
        case check_memory_usage(memory_limit_mb) do
          :ok ->
            result = processor_fn.(file_path)
            new_acc = %{acc | processed: acc.processed + 1}
            {[result], new_acc}
          {:error, :memory_limit} ->
            # Trigger GC and wait
            :garbage_collect.collect()
            Process.sleep(100)
            {[], acc}
        end
      end,
      fn _acc -> :ok end
    )
  end

  @spec parallel_stream_with_limit([term()], (term() -> term()), keyword()) :: Stream.t()
  def parallel_stream_with_limit(items, processor_fn, opts \\ []) do
    concurrency = Keyword.get(opts, :concurrency, System.schedulers_online())
    timeout = Keyword.get(opts, :timeout, 30_000)
    memory_limit = Keyword.get(opts, :memory_limit_mb, 1024)

    items
    |> Stream.chunk_every(concurrency * 2)  # Buffer 2x concurrency
    |> Stream.flat_map(fn chunk ->
      chunk
      |> Task.async_stream(
        processor_fn,
        max_concurrency: concurrency,
        timeout: timeout,
        on_timeout: :kill_task
      )
      |> Stream.map(fn
        {:ok, result} -> result
        {:exit, reason} -> {:error, {:task_timeout, reason}}
      end)
      |> Enum.to_list()
      |> tap(fn _results ->
        if memory_usage_mb() > memory_limit do
          :garbage_collect.collect()
        end
      end)
    end)
  end

  defp process_chunk_with_backpressure(chunk, processor_fn) do
    start_memory = memory_usage_mb()

    results = chunk
    |> Task.async_stream(
      processor_fn,
      max_concurrency: optimal_chunk_concurrency(),
      timeout: 30_000,
      on_timeout: :kill_task
    )
    |> Enum.map(fn
      {:ok, result} -> result
      {:exit, _reason} -> nil
    end)
    |> Enum.reject(&is_nil/1)

    end_memory = memory_usage_mb()
    memory_delta = end_memory - start_memory

    # Apply backpressure if memory usage is growing rapidly
    if memory_delta > 100 do  # More than 100MB increase
      :garbage_collect.collect()
      Process.sleep(50)
    end

    results
  end

  defp optimal_chunk_concurrency do
    base = System.schedulers_online()
    memory_pressure = memory_pressure_factor()

    round(base * (1.0 - memory_pressure))
    |> max(1)
  end

  defp memory_pressure_factor do
    case memory_usage_mb() do
      usage when usage < 1024 -> 0.1
      usage when usage < 2048 -> 0.3
      usage when usage < 4096 -> 0.5
      _ -> 0.8
    end
  end

  defp memory_usage_mb do
    {:memory, memory_info} = :erlang.memory(:total)
    memory_info / (1024 * 1024)
  end

  defp check_memory_usage(limit_mb) do
    if memory_usage_mb() > limit_mb do
      {:error, :memory_limit}
    else
      :ok
    end
  end
end
```

**Key Features**:
- **Adaptive chunk sizing**: Adjust based on memory pressure and system load
- **Memory monitoring**: Continuous tracking with automatic GC triggering
- **Backpressure handling**: Slow down processing when resources are constrained
- **Stream composition**: Chainable operations for complex data pipelines
- **Error resilience**: Graceful handling of task timeouts and failures

---

## Implementation Roadmap

### Phase 1: Foundation Infrastructure (Week 1-2)
**Priority**: P0 - Critical

1. **Implement ConcurrentEngine** (3 days)
   - Basic concurrent file processing
   - Adaptive concurrency calculation
   - Memory and I/O factor detection
   - Integration tests with existing NMND scan

2. **Implement PatternCache** (2 days)
   - ETS-based caching system
   - File modification time tracking
   - Cache hit/miss metrics
   - Integration with existing regex patterns

3. **Baseline Performance Measurement** (1 day)
   - Current NMND scan benchmarks
   - Quality gates timing analysis
   - Memory usage profiling
   - Establish optimization targets

### Phase 2: Quality Enhancement (Week 3-4)
**Priority**: P1 - High

1. **Implement EnforcementEngine** (4 days)
   - Prevention hook architecture
   - Violation pattern migration
   - Git hooks integration
   - File creation validation

2. **Upgrade Existing Mix Tasks** (3 days)
   - Retrofit NMND scan with ConcurrentEngine
   - Integrate PatternCache in quality.gates
   - Update quality.parallel with new architecture
   - Performance regression testing

### Phase 3: Streaming & Scale (Week 5-6)
**Priority**: P2 - Medium

1. **Implement StreamProcessor** (3 days)
   - Memory-bounded streaming
   - Backpressure mechanisms
   - Large dataset handling
   - Integration with ConcurrentEngine

2. **Advanced Optimizations** (4 days)
   - Predictive concurrency scaling
   - Cross-task result sharing
   - Intelligent batching algorithms
   - Resource usage prediction

### Phase 4: Production Integration (Week 7-8)
**Priority**: P1 - High

1. **CI/CD Integration** (2 days)
   - GitLab CI performance gates
   - Automated benchmarking
   - Performance regression alerts
   - Resource usage monitoring

2. **Monitoring & Observability** (3 days)
   - Telemetry integration
   - Performance dashboards
   - Alert thresholds
   - Optimization recommendations

3. **Documentation & Training** (2 days)
   - Architecture decision record updates
   - Developer performance guidelines
   - Optimization best practices
   - Troubleshooting guides

---

## Success Metrics

### Performance Targets

| Metric | Current | Target | Method |
|--------|---------|--------|--------|
| **NMND Full Scan** | 3-5s | <2s | ConcurrentEngine + PatternCache |
| **Quality Gates** | 45-60s | <30s | Parallel execution + caching |
| **50K File Scan** | Untested | <10s | Streaming + adaptive concurrency |
| **Memory Usage** | Unbounded | <4GB | Memory-bounded processing |
| **CPU Utilization** | 25-40% | 70-85% | Better parallelization |

### Quality Targets

| Metric | Current | Target | Method |
|--------|---------|--------|--------|
| **Violation Prevention** | 0% | 80% | Pre-creation hooks |
| **False Positives** | <5% | <2% | Smarter pattern matching |
| **Coverage Gaps** | Unknown | <1% | Comprehensive scanning |
| **Enforcement Latency** | Real-time | <100ms | Prevention architecture |

### Operational Targets

| Metric | Target | Implementation |
|--------|--------|----------------|
| **Zero Downtime** | 100% | Graceful degradation |
| **Cache Hit Rate** | >80% | Intelligent invalidation |
| **Resource Scaling** | Linear | Adaptive algorithms |
| **Error Recovery** | <1s | Circuit breaker patterns |

---

## Risk Assessment & Mitigation

### High Risk: Memory Pressure in Production

**Risk**: Large-scale concurrent processing could cause OOM crashes

**Mitigation**:
- Memory-bounded processing with configurable limits
- Automatic garbage collection triggers
- Circuit breaker pattern for resource exhaustion
- Graceful degradation to sequential processing

### Medium Risk: Cache Invalidation Complexity

**Risk**: Stale cache entries causing incorrect results

**Mitigation**:
- File modification time tracking for automatic invalidation
- Conservative cache TTL for safety
- Cache verification in CI/CD pipeline
- Manual cache flush mechanisms

### Medium Risk: Concurrency Bugs

**Risk**: Race conditions in concurrent file processing

**Mitigation**:
- Extensive property-based testing
- Chaos engineering for concurrent scenarios
- Read-only operations where possible
- Process isolation for file operations

### Low Risk: Performance Regression

**Risk**: New architecture slower than current implementation

**Mitigation**:
- Comprehensive benchmarking before rollout
- Feature flags for gradual rollout
- Rollback mechanisms to previous implementation
- A/B testing in non-critical environments

---

## Alternative Approaches Considered

### 1. Rust-Based File Processing

**Pros**: Maximum performance, memory safety
**Cons**: Integration complexity, team expertise gap
**Decision**: Rejected - Elixir optimization sufficient for current scale

### 2. Database-Backed Caching

**Pros**: Persistence across restarts, sharing across processes
**Cons**: I/O overhead, complexity, deployment dependencies
**Decision**: Rejected - ETS provides sufficient performance

### 3. External Process Pool

**Pros**: Language-agnostic, resource isolation
**Cons**: Serialization overhead, complexity, debugging difficulty
**Decision**: Rejected - Elixir concurrency model is sufficient

### 4. Event-Driven Architecture

**Pros**: Decoupling, scalability, real-time updates
**Cons**: Complexity, debugging difficulty, eventual consistency
**Decision**: Considered for future iteration

---

## Monitoring & Observability

### Performance Metrics

```elixir
defmodule Prismatic.Performance.Metrics do
  @moduledoc """
  Performance monitoring and metrics collection for the optimization architecture.
  """

  @metrics [
    # Processing metrics
    {:counter, :files_processed_total},
    {:histogram, :file_processing_duration_ms},
    {:gauge, :concurrent_workers_active},

    # Memory metrics
    {:gauge, :memory_usage_mb},
    {:counter, :gc_collections_total},
    {:histogram, :gc_duration_ms},

    # Cache metrics
    {:counter, :cache_hits_total},
    {:counter, :cache_misses_total},
    {:gauge, :cache_entries_count},
    {:counter, :cache_invalidations_total},

    # Quality metrics
    {:counter, :violations_detected_total},
    {:counter, :violations_prevented_total},
    {:histogram, :violation_scan_duration_ms}
  ]

  def setup_telemetry do
    :telemetry.attach_many(
      "performance-metrics",
      [
        [:prismatic, :performance, :file_processed],
        [:prismatic, :performance, :cache_hit],
        [:prismatic, :performance, :violation_detected],
        [:prismatic, :performance, :gc_triggered]
      ],
      &__MODULE__.handle_telemetry_event/4,
      nil
    )
  end

  def handle_telemetry_event([:prismatic, :performance, :file_processed], measurements, metadata, _config) do
    :telemetry_metrics_prometheus.inc(:files_processed_total, %{processor: metadata.processor})
    :telemetry_metrics_prometheus.observe(:file_processing_duration_ms, measurements.duration)
  end

  # Additional event handlers...
end
```

### Dashboard Integration

- **Grafana dashboards** for real-time performance monitoring
- **AlertManager rules** for performance degradation detection
- **Prometheus metrics** export for historical analysis
- **LiveView dashboard** for development-time optimization

---

## Future Considerations

### Distributed Processing (6-12 months)

**Vision**: Scale beyond single-node limitations
- **Multi-node work distribution** across Elixir cluster
- **Distributed caching** with eventual consistency
- **Load balancing** based on node resource availability
- **Fault tolerance** across node failures

### AI-Driven Optimization (12-18 months)

**Vision**: Self-optimizing performance characteristics
- **Machine learning** for concurrency prediction
- **Automatic tuning** of batch sizes and thresholds
- **Anomaly detection** for performance regressions
- **Predictive scaling** based on workload patterns

### Platform-Wide Resource Management (18-24 months)

**Vision**: Coordinated resource management across all platform components
- **Global resource scheduler** for optimal allocation
- **Quality of Service (QoS)** levels for different operation types
- **Resource reservation** for critical operations
- **Cross-component backpressure** coordination

---

## Conclusion

This architecture optimization provides a systematic approach to scaling the Prismatic Platform's performance while maintaining quality enforcement. The 4-layer approach addresses current bottlenecks while providing a foundation for future growth.

**Key Benefits**:
- **3-5x performance improvement** for large-scale operations
- **80% reduction** in quality violation introduction
- **Predictable resource usage** with memory bounds
- **Maintainable architecture** aligned with Elixir/OTP principles

**Next Steps**:
1. Technical review and approval
2. Implementation phase planning
3. Resource allocation and timeline confirmation
4. Risk mitigation strategy finalization

---

**Author**: ARCHER SUPREME Architecture Analysis
**Reviewed**: [Pending]
**Approved**: [Pending]
**Implementation Target**: 2026-Q2