# Platform Performance Optimization - Implementation Guide

**Companion to**: ADR-003-platform-performance-optimization.md
**Authority**: ARCHER SUPREME + NMND Enforcement Findings
**Target**: 50K+ files, <2s NMND scan, <30s quality gates
**Version**: 1.0.0

---

## Quick Start

### 1. Basic Concurrent File Processing

Replace sequential file processing with optimized concurrent patterns:

```elixir
# ❌ OLD: Sequential processing
defp scan_files(files) do
  Enum.map(files, &scan_file/1)
end

# ✅ NEW: Optimized concurrent processing
defp scan_files(files) do
  concurrency = Prismatic.Performance.ConcurrentEngine.optimal_concurrency()

  files
  |> Task.async_stream(&scan_file/1,
    max_concurrency: concurrency,
    timeout: 30_000,
    on_timeout: :kill_task
  )
  |> Enum.map(fn
    {:ok, result} -> result
    {:exit, reason} -> {:error, {:timeout, reason}}
  end)
end
```

### 2. Pattern Caching Integration

Eliminate redundant regex compilation and matching:

```elixir
# ❌ OLD: Repeated pattern compilation
def scan_file_for_violations(file_path) do
  patterns = [
    {"TODO comments", ~r/#\s*TODO\b/i},
    {"FIXME comments", ~r/#\s*FIXME\b/i}
  ]

  Enum.flat_map(patterns, fn {name, regex} ->
    scan_file_with_pattern(file_path, regex, name)
  end)
end

# ✅ NEW: Cached pattern matching
def scan_file_for_violations(file_path) do
  patterns = [
    {"TODO comments", "#\\s*TODO\\b"},
    {"FIXME comments", "#\\s*FIXME\\b"}
  ]

  Enum.flat_map(patterns, fn {name, pattern_string} ->
    compiled_regex = PatternCache.compile_and_cache(pattern_string)

    PatternCache.get_or_compute(compiled_regex, file_path, fn ->
      scan_file_with_pattern(file_path, compiled_regex, name)
    end)
  end)
end
```

### 3. Memory-Bounded Processing

Handle large datasets without OOM crashes:

```elixir
# ❌ OLD: Unbounded memory usage
def process_large_dataset(files) do
  files
  |> Enum.map(&read_and_process_file/1)
  |> Enum.reduce([], &merge_results/2)
end

# ✅ NEW: Memory-bounded streaming
def process_large_dataset(files) do
  files
  |> Prismatic.Performance.StreamProcessor.stream_with_memory_limit(
    &read_and_process_file/1,
    2048  # 2GB memory limit
  )
  |> Stream.chunk_every(1000)
  |> Enum.reduce([], &merge_chunk_results/2)
end
```

---

## Implementation Patterns

### Pattern 1: Adaptive Concurrency

```elixir
defmodule Prismatic.Performance.AdaptiveConcurrency do
  @moduledoc """
  Calculate optimal concurrency based on system resources.
  """

  @spec calculate(keyword()) :: pos_integer()
  def calculate(opts \\ []) do
    base = System.schedulers_online()

    factors = [
      memory_factor(),
      io_factor(),
      load_factor()
    ]

    adjusted = base * Enum.reduce(factors, 1.0, &*/2)

    adjusted
    |> round()
    |> max(Keyword.get(opts, :min_concurrency, 1))
    |> min(Keyword.get(opts, :max_concurrency, base * 4))
  end

  defp memory_factor do
    case System.cmd("free", ["-m"]) do
      {output, 0} ->
        # Parse memory info and calculate factor
        calculate_memory_pressure(output)
      _ ->
        0.8  # Conservative default
    end
  end

  defp io_factor do
    # Measure filesystem latency
    {time, _} = :timer.tc(fn -> File.stat(".") end)

    case time do
      t when t < 1000 -> 1.5   # Fast SSD
      t when t < 5000 -> 1.0   # Normal disk
      _ -> 0.7                 # Slow disk
    end
  end

  defp load_factor do
    # Check system load average
    case File.read("/proc/loadavg") do
      {:ok, content} ->
        [load1 | _] = String.split(content, " ")
        load = String.to_float(load1)
        cpu_count = System.schedulers_online()

        case load / cpu_count do
          ratio when ratio < 0.5 -> 1.2
          ratio when ratio < 0.8 -> 1.0
          ratio when ratio < 1.2 -> 0.8
          _ -> 0.5
        end
      _ ->
        1.0
    end
  end

  defp calculate_memory_pressure(free_output) do
    # Implementation depends on OS
    # Return value between 0.5 (high pressure) and 1.5 (low pressure)
    1.0
  end
end
```

### Pattern 2: Intelligent Batching

```elixir
defmodule Prismatic.Performance.IntelligentBatching do
  @moduledoc """
  Dynamic batch sizing based on processing characteristics.
  """

  @default_batch_size 1000
  @min_batch_size 100
  @max_batch_size 10000

  @spec calculate_batch_size([term()], (term() -> term()), keyword()) :: pos_integer()
  def calculate_batch_size(items, processor_fn, opts \\ []) do
    case Keyword.get(opts, :adaptive, true) do
      true -> adaptive_batch_size(items, processor_fn)
      false -> Keyword.get(opts, :batch_size, @default_batch_size)
    end
  end

  defp adaptive_batch_size(items, processor_fn) do
    # Sample processing to estimate optimal batch size
    sample_size = min(10, length(items))
    sample = Enum.take(items, sample_size)

    {time, _results} = :timer.tc(fn ->
      Enum.map(sample, processor_fn)
    end)

    avg_time_per_item = time / sample_size

    # Target 100ms processing time per batch
    target_batch_time = 100_000  # microseconds
    optimal_batch_size = round(target_batch_time / avg_time_per_item)

    optimal_batch_size
    |> max(@min_batch_size)
    |> min(@max_batch_size)
  end
end
```

### Pattern 3: Resource-Aware Processing

```elixir
defmodule Prismatic.Performance.ResourceMonitor do
  @moduledoc """
  Monitor system resources and apply backpressure when needed.
  """

  use GenServer

  defstruct [
    :memory_threshold,
    :cpu_threshold,
    :check_interval,
    :backpressure_active
  ]

  @spec start_link(keyword()) :: {:ok, pid()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec check_resources() :: :ok | {:backpressure, :memory | :cpu}
  def check_resources do
    GenServer.call(__MODULE__, :check_resources)
  end

  @spec wait_for_resources() :: :ok
  def wait_for_resources do
    case check_resources() do
      :ok -> :ok
      {:backpressure, reason} ->
        Process.sleep(100)
        wait_for_resources()
    end
  end

  @impl GenServer
  def init(opts) do
    state = %__MODULE__{
      memory_threshold: Keyword.get(opts, :memory_threshold, 0.85),
      cpu_threshold: Keyword.get(opts, :cpu_threshold, 0.90),
      check_interval: Keyword.get(opts, :check_interval, 5000),
      backpressure_active: false
    }

    schedule_check(state.check_interval)
    {:ok, state}
  end

  @impl GenServer
  def handle_call(:check_resources, _from, state) do
    memory_usage = get_memory_usage()
    cpu_usage = get_cpu_usage()

    cond do
      memory_usage > state.memory_threshold ->
        {:reply, {:backpressure, :memory}, state}
      cpu_usage > state.cpu_threshold ->
        {:reply, {:backpressure, :cpu}, state}
      true ->
        {:reply, :ok, state}
    end
  end

  @impl GenServer
  def handle_info(:check_resources, state) do
    schedule_check(state.check_interval)
    {:noreply, state}
  end

  defp schedule_check(interval) do
    Process.send_after(self(), :check_resources, interval)
  end

  defp get_memory_usage do
    # Platform-specific memory usage calculation
    case :memsup.get_system_memory_data() do
      data when is_list(data) ->
        total = Keyword.get(data, :total_memory, 1)
        free = Keyword.get(data, :free_memory, 0)
        (total - free) / total
      _ ->
        0.5  # Conservative default
    end
  end

  defp get_cpu_usage do
    # Estimate CPU usage
    case :cpu_sup.avg1() do
      {_, avg1} -> avg1 / 256  # Convert to percentage
      _ -> 0.5  # Conservative default
    end
  end
end
```

---

## Migration Guide

### Step 1: Identify Performance-Critical Tasks

Audit existing Mix tasks for optimization opportunities:

```bash
# Find tasks with file processing
grep -r "Enum\.map.*file" lib/mix/tasks/
grep -r "File\." lib/mix/tasks/ | wc -l

# Find tasks with pattern matching
grep -r "Regex\." lib/mix/tasks/
grep -r "~r/" lib/mix/tasks/

# Measure current performance
mix nmnd --benchmark
mix quality.gates --benchmark
```

### Step 2: Retrofit Existing Code

Update high-impact tasks first:

```elixir
# apps/prismatic/lib/mix/tasks/nmnd.ex
defp scan_files_concurrent(files, severity, concurrency) do
  # Replace current implementation
  config = %{
    concurrency: Prismatic.Performance.AdaptiveConcurrency.calculate(),
    batch_size: Prismatic.Performance.IntelligentBatching.calculate_batch_size(
      files, &scan_file/1
    ),
    enable_caching: true
  }

  {:ok, results} = Prismatic.Performance.ConcurrentEngine.process_files(
    files,
    fn file -> scan_file(file, severity) end,
    config
  )

  List.flatten(results)
end
```

### Step 3: Add Performance Monitoring

Instrument optimized code:

```elixir
defp scan_file(file_path, severity) do
  :telemetry.span(
    [:prismatic, :nmnd, :file_scan],
    %{file: file_path, severity: severity},
    fn ->
      result = do_scan_file(file_path, severity)
      {result, %{violations: length(result)}}
    end
  )
end
```

### Step 4: Validate Performance Gains

```bash
# Before optimization
time mix nmnd > /dev/null

# After optimization
time mix nmnd > /dev/null

# Memory usage comparison
/usr/bin/time -v mix nmnd > /dev/null
```

---

## Testing Strategies

### Property-Based Testing for Concurrency

```elixir
defmodule Prismatic.Performance.ConcurrentEngineTest do
  use ExUnit.Case
  use PropCheck

  property "concurrent processing preserves all results" do
    forall files <- list(path()) do
      sequential_results = Enum.map(files, &process_file/1)

      {:ok, concurrent_results} =
        ConcurrentEngine.process_files(files, &process_file/1, %{})

      # Results should be equivalent (order may differ)
      Enum.sort(sequential_results) == Enum.sort(concurrent_results)
    end
  end

  property "processing handles file errors gracefully" do
    forall files <- list(oneof([path(), :error_file])) do
      {:ok, results} =
        ConcurrentEngine.process_files(files, &maybe_failing_process/1, %{})

      # Should not crash and return some results
      is_list(results)
    end
  end

  defp process_file(file_path) do
    # Mock file processing
    String.length(file_path)
  end

  defp maybe_failing_process(:error_file) do
    raise "Simulated failure"
  end
  defp maybe_failing_process(file_path) do
    process_file(file_path)
  end
end
```

### Load Testing

```elixir
defmodule Prismatic.Performance.LoadTest do
  @moduledoc """
  Load testing for performance optimization validation.
  """

  def run_load_test(file_count \\ 10_000) do
    # Generate test files
    test_files = generate_test_files(file_count)

    # Measure processing time
    {time, results} = :timer.tc(fn ->
      ConcurrentEngine.process_files(test_files, &mock_process/1, %{})
    end)

    %{
      file_count: file_count,
      processing_time_ms: div(time, 1000),
      throughput_files_per_sec: file_count * 1_000_000 / time,
      memory_used_mb: memory_usage_mb(),
      results_count: length(elem(results, 1))
    }
  end

  def benchmark_comparison do
    file_counts = [1_000, 5_000, 10_000, 25_000, 50_000]

    Enum.map(file_counts, fn count ->
      sequential_time = benchmark_sequential(count)
      concurrent_time = benchmark_concurrent(count)

      %{
        file_count: count,
        sequential_ms: sequential_time,
        concurrent_ms: concurrent_time,
        speedup: sequential_time / concurrent_time
      }
    end)
  end

  defp generate_test_files(count) do
    1..count
    |> Enum.map(fn i ->
      "/tmp/test_file_#{i}.ex"
    end)
  end

  defp mock_process(file_path) do
    # Simulate file processing work
    Process.sleep(1)
    String.length(file_path)
  end
end
```

---

## Optimization Patterns

### Pattern: Staged Processing Pipeline

For complex multi-step processing:

```elixir
defmodule Prismatic.Performance.StagedPipeline do
  @moduledoc """
  Multi-stage processing pipeline with backpressure.
  """

  @spec process_pipeline([term()], [stage()]) :: [term()]
  def process_pipeline(items, stages) do
    stages
    |> Enum.reduce(items, fn stage, acc ->
      process_stage(acc, stage)
    end)
  end

  defp process_stage(items, {stage_name, processor_fn, opts}) do
    concurrency = Keyword.get(opts, :concurrency, System.schedulers_online())

    items
    |> Stream.chunk_every(1000)
    |> Task.async_stream(fn chunk ->
      Enum.map(chunk, processor_fn)
    end, max_concurrency: concurrency)
    |> Stream.flat_map(fn {:ok, results} -> results end)
    |> Enum.to_list()
  end
end

# Usage
files
|> StagedPipeline.process_pipeline([
  {:scan, &scan_file/1, concurrency: 8},
  {:analyze, &analyze_results/1, concurrency: 4},
  {:format, &format_output/1, concurrency: 2}
])
```

### Pattern: Resource Pool Management

For expensive resource initialization:

```elixir
defmodule Prismatic.Performance.ResourcePool do
  @moduledoc """
  Pool expensive resources for reuse across concurrent operations.
  """

  use GenServer

  @spec checkout_resource(atom()) :: {:ok, term()} | {:error, :timeout}
  def checkout_resource(pool_name) do
    GenServer.call(pool_name, :checkout, 5000)
  end

  @spec checkin_resource(atom(), term()) :: :ok
  def checkin_resource(pool_name, resource) do
    GenServer.cast(pool_name, {:checkin, resource})
  end

  @spec with_resource(atom(), (term() -> term())) :: term()
  def with_resource(pool_name, fun) do
    case checkout_resource(pool_name) do
      {:ok, resource} ->
        try do
          fun.(resource)
        after
          checkin_resource(pool_name, resource)
        end
      {:error, reason} ->
        {:error, reason}
    end
  end
end

# Usage for expensive regex compilation
ResourcePool.with_resource(:regex_pool, fn compiled_regexes ->
  scan_file_with_precompiled_patterns(file_path, compiled_regexes)
end)
```

---

## Monitoring & Observability

### Performance Dashboards

```elixir
defmodule Prismatic.Performance.Dashboard do
  @moduledoc """
  LiveView dashboard for performance monitoring.
  """

  use Phoenix.LiveView

  def mount(_params, _session, socket) do
    if connected?(socket) do
      :timer.send_interval(1000, self(), :update_metrics)
    end

    {:ok, assign(socket, :metrics, get_current_metrics())}
  end

  def handle_info(:update_metrics, socket) do
    {:noreply, assign(socket, :metrics, get_current_metrics())}
  end

  defp get_current_metrics do
    %{
      concurrent_workers: get_active_workers(),
      memory_usage: get_memory_usage(),
      cache_hit_rate: get_cache_hit_rate(),
      processing_throughput: get_throughput_metrics()
    }
  end
end
```

### Alert Definitions

```elixir
defmodule Prismatic.Performance.Alerts do
  @moduledoc """
  Performance alert definitions and thresholds.
  """

  @alert_configs [
    %{
      name: "High Memory Usage",
      metric: :memory_usage_percentage,
      threshold: 85,
      duration: 60,  # seconds
      action: :enable_backpressure
    },
    %{
      name: "Low Cache Hit Rate",
      metric: :cache_hit_rate,
      threshold: 70,
      duration: 300,
      action: :investigate_cache_patterns
    },
    %{
      name: "Performance Regression",
      metric: :nmnd_scan_duration_ms,
      threshold: 5000,
      duration: 0,
      action: :rollback_optimization
    }
  ]

  def check_alerts do
    Enum.each(@alert_configs, &evaluate_alert/1)
  end

  defp evaluate_alert(config) do
    current_value = get_metric_value(config.metric)

    if exceeds_threshold?(current_value, config) do
      trigger_alert(config, current_value)
    end
  end
end
```

---

## Conclusion

This implementation guide provides concrete patterns and code examples for implementing the performance optimization architecture. The key principles are:

1. **Measure first** - Establish baselines before optimization
2. **Incremental migration** - Retrofit existing code gradually
3. **Resource awareness** - Monitor and respect system limits
4. **Test thoroughly** - Use property-based testing for concurrency
5. **Monitor continuously** - Track performance metrics in production

**Next Steps**:
1. Begin with NMND scan optimization (highest impact)
2. Add performance monitoring infrastructure
3. Retrofit quality.gates for parallel execution
4. Expand to other file processing tasks
5. Implement streaming patterns for large datasets

The patterns in this guide provide a foundation for scaling the Prismatic Platform to handle 50K+ files efficiently while maintaining quality enforcement and system stability.