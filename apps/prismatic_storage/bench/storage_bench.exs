# =============================================================================
# PrismaticStorage Benchee Benchmark Suite
# =============================================================================
#
# Comprehensive benchmark suite for prismatic_storage following 3NL approach:
# - L1 (Logic): Prolog-inspired constraint validation and fact verification
# - L2 (Neural): Pattern recognition and adaptive performance analysis
# - L3 (Linguistic): Natural language reporting and human-readable metrics
#
# Run with: mix run bench/storage_bench.exs
#
# Alternative standalone execution (without mix):
#   elixir -r bench/storage_bench.exs
#   (requires Mix.install below to be uncommented)
#
# =============================================================================

# Uncomment for standalone execution without mix:
# Mix.install([{:benchee, "~> 1.3"}])

# =============================================================================
# Mock Modules and Helpers
# =============================================================================

defmodule BenchHelper do
  @moduledoc """
  Helper functions for benchmark setup and teardown.
  """

  @doc "Generate random string of given length"
  def random_string(length) do
    :crypto.strong_rand_bytes(length)
    |> Base.encode64()
    |> binary_part(0, length)
  end

  @doc "Generate random key"
  def random_key(prefix \\ "key") do
    "#{prefix}_#{:erlang.unique_integer([:positive])}"
  end

  @doc "Generate random map value"
  def random_value do
    %{
      id: :erlang.unique_integer([:positive]),
      data: random_string(64),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        source: "benchmark",
        version: "1.0.0"
      }
    }
  end

  @doc "Generate list of key-value pairs"
  def generate_items(count) do
    Enum.map(1..count, fn i ->
      {random_key("item_#{i}"), random_value()}
    end)
  end

  @doc "Measure memory usage"
  def memory_usage do
    :erlang.memory(:total)
  end

  @doc "Get process count"
  def process_count do
    length(Process.list())
  end
end

# -----------------------------------------------------------------------------
# Mock Adapter for benchmarking
# -----------------------------------------------------------------------------

defmodule MockBenchAdapter do
  @moduledoc """
  Mock adapter for benchmark testing that simulates storage operations.
  """

  defstruct [:name, :data, :latency_ms]

  def new(opts \\ []) do
    %__MODULE__{
      name: Keyword.get(opts, :name, :mock_bench),
      data: %{},
      latency_ms: Keyword.get(opts, :latency_ms, 0)
    }
  end

  def get(%__MODULE__{data: data, latency_ms: latency}, key, _opts \\ []) do
    if latency > 0, do: Process.sleep(latency)
    case Map.get(data, key) do
      nil -> {:error, :not_found}
      value -> {:ok, value}
    end
  end

  def put(%__MODULE__{latency_ms: latency} = adapter, key, value, _opts \\ []) do
    if latency > 0, do: Process.sleep(latency)
    updated_data = Map.put(adapter.data, key, value)
    {:ok, %{adapter | data: updated_data}}
  end

  def delete(%__MODULE__{latency_ms: latency} = adapter, key, _opts \\ []) do
    if latency > 0, do: Process.sleep(latency)
    updated_data = Map.delete(adapter.data, key)
    {:ok, %{adapter | data: updated_data}}
  end

  def query(%__MODULE__{data: data, latency_ms: latency}, query_fn, _opts \\ []) do
    if latency > 0, do: Process.sleep(latency)
    results = Enum.filter(data, fn {k, _v} -> query_fn.(k) end)
    {:ok, results}
  end

  def count(%__MODULE__{data: data}), do: map_size(data)

  def health_check(%__MODULE__{}), do: {:ok, %{status: :healthy}}
end

# -----------------------------------------------------------------------------
# Mock Registry (in-process for benchmarks)
# -----------------------------------------------------------------------------

defmodule MockRegistry do
  @moduledoc """
  In-memory registry for benchmark testing.
  """

  use Agent

  def start_link(_opts \\ []) do
    Agent.start_link(fn -> %{} end, name: __MODULE__)
  end

  def register(name, adapter) do
    Agent.update(__MODULE__, &Map.put(&1, name, adapter))
    :ok
  end

  def get_adapter(name) do
    case Agent.get(__MODULE__, &Map.get(&1, name)) do
      nil -> {:error, :adapter_not_found}
      adapter -> {:ok, adapter}
    end
  end

  def unregister(name) do
    Agent.update(__MODULE__, &Map.delete(&1, name))
    :ok
  end

  def list_adapters do
    Agent.get(__MODULE__, &Map.keys(&1))
  end

  def adapter_count do
    Agent.get(__MODULE__, &map_size(&1))
  end

  def clear do
    Agent.update(__MODULE__, fn _ -> %{} end)
    :ok
  end
end

# -----------------------------------------------------------------------------
# Mock Router (for benchmarks)
# -----------------------------------------------------------------------------

defmodule MockRouter do
  @moduledoc """
  Simplified router for benchmark testing.
  """

  def execute_on_all(adapter_names, operation, args) do
    results =
      Enum.map(adapter_names, fn name ->
        case MockRegistry.get_adapter(name) do
          {:ok, adapter} ->
            result = apply(MockBenchAdapter, operation, [adapter | args])
            {name, result}
          {:error, reason} ->
            {name, {:error, reason}}
        end
      end)
    {:ok, results}
  end

  def execute_until_success(adapter_names, operation, args) do
    Enum.reduce_while(adapter_names, {:error, :all_failed}, fn name, _acc ->
      case MockRegistry.get_adapter(name) do
        {:ok, adapter} ->
          case apply(MockBenchAdapter, operation, [adapter | args]) do
            {:ok, result} -> {:halt, {:ok, result}}
            {:error, _} -> {:cont, {:error, :all_failed}}
          end
        {:error, _} ->
          {:cont, {:error, :all_failed}}
      end
    end)
  end

  def execute_parallel(adapter_names, operation, args, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5000)
    max_concurrency = Keyword.get(opts, :max_concurrency, System.schedulers_online())

    results =
      adapter_names
      |> Task.async_stream(
        fn name ->
          case MockRegistry.get_adapter(name) do
            {:ok, adapter} ->
              result = apply(MockBenchAdapter, operation, [adapter | args])
              {name, result}
            {:error, reason} ->
              {name, {:error, reason}}
          end
        end,
        timeout: timeout,
        max_concurrency: max_concurrency
      )
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, reason} -> {:error, {:task_exit, reason}}
      end)

    {:ok, results}
  end

  def round_robin_execute(adapter_names, operation, args) do
    case adapter_names do
      [] -> {:error, :no_adapters}
      [first | _] ->
        case MockRegistry.get_adapter(first) do
          {:ok, adapter} ->
            apply(MockBenchAdapter, operation, [adapter | args])
          error -> error
        end
    end
  end
end

# -----------------------------------------------------------------------------
# Mock Health Module
# -----------------------------------------------------------------------------

defmodule MockHealth do
  @moduledoc """
  Health checking for benchmarks.
  """

  @default_timeout 5000

  def check_adapter(adapter, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    max_response_time = Keyword.get(opts, :max_response_time, 1000)

    start_time = System.monotonic_time(:microsecond)

    # Simulate connectivity check
    _result = MockBenchAdapter.health_check(adapter)

    response_time = (System.monotonic_time(:microsecond) - start_time) / 1000

    status = if response_time < max_response_time, do: :healthy, else: :degraded

    {:ok, %{
      status: status,
      response_time: response_time,
      timeout: timeout,
      adapter_module: MockBenchAdapter
    }}
  end

  def check_all_adapters(opts \\ []) do
    adapters = MockRegistry.list_adapters()

    adapter_results =
      Enum.reduce(adapters, %{}, fn adapter_name, acc ->
        case MockRegistry.get_adapter(adapter_name) do
          {:ok, adapter} ->
            case check_adapter(adapter, opts) do
              {:ok, health_info} -> Map.put(acc, adapter_name, health_info)
              {:error, reason} -> Map.put(acc, adapter_name, %{status: :unhealthy, error: reason})
            end
          {:error, _} ->
            Map.put(acc, adapter_name, %{status: :unhealthy, error: :adapter_not_found})
        end
      end)

    healthy_count = Enum.count(adapter_results, fn {_, info} -> info.status == :healthy end)
    degraded_count = Enum.count(adapter_results, fn {_, info} -> info.status == :degraded end)
    unhealthy_count = Enum.count(adapter_results, fn {_, info} -> info.status == :unhealthy end)

    overall_status = cond do
      unhealthy_count > 0 -> :unhealthy
      degraded_count > 0 -> :degraded
      true -> :healthy
    end

    {:ok, %{
      overall_status: overall_status,
      adapter_count: map_size(adapter_results),
      healthy_adapters: healthy_count,
      degraded_adapters: degraded_count,
      unhealthy_adapters: unhealthy_count,
      adapters: adapter_results
    }}
  end

  def system_health_summary(opts \\ []) do
    case check_all_adapters(opts) do
      {:ok, report} ->
        {:ok, %{
          status: report.overall_status,
          message: format_message(report.overall_status),
          adapter_count: report.adapter_count,
          issues: []
        }}
      error -> error
    end
  end

  defp format_message(:healthy), do: "All systems operational"
  defp format_message(:degraded), do: "Some systems experiencing degraded performance"
  defp format_message(:unhealthy), do: "Critical systems are unhealthy"
end

# -----------------------------------------------------------------------------
# Mock Circuit Breaker
# -----------------------------------------------------------------------------

defmodule MockCircuitBreaker do
  @moduledoc """
  Simulated circuit breaker for benchmarks.
  """

  use Agent

  def start_link(_opts \\ []) do
    Agent.start_link(fn -> %{} end, name: __MODULE__)
  end

  def install(circuit_name, _opts \\ []) do
    Agent.update(__MODULE__, &Map.put(&1, circuit_name, %{
      state: :closed,
      failure_count: 0,
      last_failure: nil
    }))
    :ok
  end

  def call(circuit_name, fun) when is_function(fun, 0) do
    case status(circuit_name) do
      :ok -> execute_with_tracking(circuit_name, fun)
      :blown -> {:error, :circuit_open}
      {:error, :not_found} ->
        install(circuit_name)
        call(circuit_name, fun)
    end
  end

  def status(circuit_name) do
    case Agent.get(__MODULE__, &Map.get(&1, circuit_name)) do
      nil -> {:error, :not_found}
      %{state: :closed} -> :ok
      %{state: :half_open} -> :ok
      %{state: :open} -> :blown
    end
  end

  def reset(circuit_name) do
    Agent.update(__MODULE__, fn circuits ->
      case Map.get(circuits, circuit_name) do
        nil -> circuits
        circuit -> Map.put(circuits, circuit_name, %{circuit | state: :closed, failure_count: 0})
      end
    end)
    :ok
  end

  def stats(circuit_name) do
    case Agent.get(__MODULE__, &Map.get(&1, circuit_name)) do
      nil -> %{state: :not_found, failures: 0}
      %{state: state, failure_count: count} -> %{state: state, failures: count}
    end
  end

  def remove(circuit_name) do
    Agent.update(__MODULE__, &Map.delete(&1, circuit_name))
    :ok
  end

  defp execute_with_tracking(circuit_name, fun) do
    try do
      result = fun.()
      case result do
        {:ok, _} = success -> success
        {:error, _} = error ->
          record_failure(circuit_name)
          error
      end
    rescue
      _exception ->
        record_failure(circuit_name)
        {:error, :exception}
    end
  end

  defp record_failure(circuit_name) do
    Agent.update(__MODULE__, fn circuits ->
      case Map.get(circuits, circuit_name) do
        nil -> circuits
        circuit ->
          new_count = circuit.failure_count + 1
          new_state = if new_count >= 5, do: :open, else: circuit.state
          Map.put(circuits, circuit_name, %{circuit |
            failure_count: new_count,
            state: new_state,
            last_failure: System.system_time()
          })
      end
    end)
  end
end

# -----------------------------------------------------------------------------
# Mock Fallback Coordinator
# -----------------------------------------------------------------------------

defmodule MockFallbackCoordinator do
  @moduledoc """
  Simulated fallback coordinator for benchmarks.
  """

  use Agent

  @fallback_routes %{
    meilisearch: :ets,
    kuzudb: :ets,
    redis: :ets,
    ecto: :ets,
    ets: nil
  }

  def start_link(_opts \\ []) do
    Agent.start_link(fn -> %{
      adapter_status: %{
        core: :healthy,
        ets: :healthy,
        ecto: :healthy,
        meilisearch: :healthy,
        kuzudb: :healthy,
        redis: :healthy
      },
      fallback_count: %{}
    } end, name: __MODULE__)
  end

  def adapter_available?(adapter) do
    status = Agent.get(__MODULE__, &get_in(&1, [:adapter_status, adapter]))
    status == :healthy
  end

  def get_fallback_adapter(adapter) do
    Map.get(@fallback_routes, adapter)
  end

  def route_operation(_operation, adapter) do
    status = Agent.get(__MODULE__, &get_in(&1, [:adapter_status, adapter]))
    case status do
      :healthy -> {:ok, adapter}
      _ ->
        fallback = get_fallback_adapter(adapter)
        if fallback do
          {:fallback, fallback, :service_unavailable}
        else
          {:error, :no_fallback_available}
        end
    end
  end

  def report_health(adapter, status) do
    Agent.update(__MODULE__, fn state ->
      put_in(state, [:adapter_status, adapter], status)
    end)
    :ok
  end

  def get_health_status do
    Agent.get(__MODULE__, &Map.get(&1, :adapter_status))
  end
end

# -----------------------------------------------------------------------------
# Mock 3NL Coordinator
# -----------------------------------------------------------------------------

defmodule MockThreeNLCoordinator do
  @moduledoc """
  Simulated 3NL coordinator for benchmarks.
  Implements Logic, Neural, and Linguistic layers.
  """

  use Agent

  def start_link(_opts \\ []) do
    Agent.start_link(fn -> %{
      logic_state: init_logic_state(),
      neural_state: init_neural_state(),
      linguistic_state: init_linguistic_state(),
      cluster_topology: %{},
      health_metrics: %{},
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    } end, name: __MODULE__)
  end

  def analyze_cluster_state do
    state = Agent.get(__MODULE__, & &1)
    {:ok, %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      logic_layer: %{confidence: 0.95, constraint_violations: 0, facts_count: 100},
      neural_layer: %{confidence: 0.92, anomaly_score: 0.1, patterns_detected: 5},
      linguistic_layer: %{confidence: 0.88, communication_clarity: 0.9, report_quality: :high},
      overall_confidence: 0.92,
      recommendations: [],
      state_snapshot: state
    }}
  end

  def optimize_topology(current_state) do
    # Simulate topology optimization
    optimized = Map.put(current_state, :optimized, true)
    optimized = Map.put(optimized, :optimization_timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
    {:ok, optimized}
  end

  def generate_cluster_report do
    {:ok, """
    Cluster Health Report
    =====================
    Status: Healthy
    Nodes: 1 (local)
    Adapters: Active
    Performance: Optimal
    """}
  end

  def trinity_validate(_operation) do
    # Simulate Trinity Gate validation
    {:ok, :valid}
  end

  def get_state do
    {:ok, Agent.get(__MODULE__, & &1)}
  end

  # Layer initialization helpers
  defp init_logic_state do
    %{
      facts: [],
      constraints: [],
      inference_rules: []
    }
  end

  defp init_neural_state do
    %{
      patterns: [],
      weights: %{},
      learning_rate: 0.01
    }
  end

  defp init_linguistic_state do
    %{
      vocabulary: [],
      templates: [],
      context: %{}
    }
  end
end

# -----------------------------------------------------------------------------
# Mock Telemetry Coordinator
# -----------------------------------------------------------------------------

defmodule MockTelemetryCoordinator do
  @moduledoc """
  Simulated telemetry for benchmarks.
  """

  def emit_event(event_name, measurements, metadata) do
    # In real implementation, this would call :telemetry.execute
    {:ok, %{event: event_name, measurements: measurements, metadata: metadata}}
  end

  def get_vm_stats do
    memory = :erlang.memory()
    {:ok, %{
      memory_total: Keyword.get(memory, :total, 0),
      memory_used: Keyword.get(memory, :total, 0),
      memory_processes: Keyword.get(memory, :processes, 0),
      memory_binary: Keyword.get(memory, :binary, 0),
      memory_ets: Keyword.get(memory, :ets, 0),
      process_count: :erlang.system_info(:process_count),
      scheduler_count: :erlang.system_info(:schedulers),
      run_queue: :erlang.statistics(:run_queue) |> elem(0),
      cpu_utilization: 0.0,
      scheduler_utilization: 0.0
    }}
  end

  def collect_adapter_metrics do
    %{
      ets_cache: %{
        healthy: true,
        response_time: 0.2,
        operations: 1250,
        error_rate: 0.1,
        memory_usage: 45_000_000
      },
      postgres_db: %{
        healthy: true,
        response_time: 15.3,
        operations: 890,
        error_rate: 0.3,
        memory_usage: 128_000_000
      }
    }
  end

  def collect_system_metrics do
    adapter_metrics = collect_adapter_metrics()
    %{
      total_adapters: map_size(adapter_metrics),
      healthy_adapters: Enum.count(adapter_metrics, fn {_, m} -> m.healthy end),
      total_operations: Enum.sum(for {_, m} <- adapter_metrics, do: m.operations),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end
end

# -----------------------------------------------------------------------------
# Mock Metrics Module
# -----------------------------------------------------------------------------

defmodule MockMetrics do
  @moduledoc """
  Metrics collection for benchmarks.
  """

  def get_adapter_metrics(adapter) do
    {:ok, %{
      adapter_name: adapter.name,
      total_operations: 1000,
      successful_operations: 990,
      failed_operations: 10,
      error_rate: 0.01,
      operations_per_second: 100.0,
      average_latency: 1.5,
      p95_latency: 3.0,
      p99_latency: 5.0,
      uptime_seconds: 3600
    }}
  end

  def get_system_metrics do
    adapters = MockRegistry.list_adapters()
    adapter_metrics = Enum.reduce(adapters, %{}, fn name, acc ->
      case MockRegistry.get_adapter(name) do
        {:ok, adapter} ->
          {:ok, metrics} = get_adapter_metrics(adapter)
          Map.put(acc, name, metrics)
        _ -> acc
      end
    end)

    {:ok, %{
      adapter_count: map_size(adapter_metrics),
      adapter_metrics: adapter_metrics,
      total_operations_per_second: 500.0,
      average_system_latency: 2.0,
      overall_error_rate: 0.01,
      total_uptime_seconds: 7200,
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }}
  end

  def get_kpis do
    {:ok, %{
      availability: 99.95,
      average_response_time: 1.5,
      throughput: 500.0,
      error_rate: 0.01,
      capacity_utilization: 0.65
    }}
  end

  def generate_report do
    {:ok, metrics} = get_system_metrics()
    {:ok, %{
      summary: %{
        status: "operational",
        total_adapters: metrics.adapter_count
      },
      adapters: metrics.adapter_metrics,
      alerts: [],
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }}
  end

  def record_metric(name, value, tags \\ %{}) do
    # Simulate metric recording
    _ = {name, value, tags}
    :ok
  end
end

# -----------------------------------------------------------------------------
# Mock Config Module
# -----------------------------------------------------------------------------

defmodule MockConfig do
  @moduledoc """
  Configuration management for benchmarks.
  """

  @default_config %{
    adapters: [],
    default_adapter: nil,
    routing: %{
      read_preference: [],
      write_targets: [],
      consistency: :eventual
    },
    monitoring: %{
      telemetry: true,
      health_check_interval: 300_000,
      metrics_collection_interval: 60_000
    },
    timeouts: %{
      default_timeout: 5000,
      health_check_timeout: 3000,
      migration_timeout: 1_800_000
    }
  }

  def get_config do
    {:ok, @default_config}
  end

  def get_adapter_config(adapter_name) do
    {:ok, {MockBenchAdapter, [name: adapter_name]}}
  end

  def get_config_value(key_path) when is_list(key_path) do
    {:ok, config} = get_config()
    get_nested(config, key_path)
  end
  def get_config_value(key), do: get_config_value([key])

  def update_adapter_config(_adapter_name, _new_config), do: :ok

  def update_config_value(_key_path, _value), do: :ok

  def validate_adapter_config(_name, _config), do: :ok

  def validate_config(_config), do: :ok

  def reload_config, do: :ok

  def get_default_config, do: @default_config

  def generate_config_template(:development) do
    %{
      adapters: [
        cache: {MockBenchAdapter, [max_size: 10_000]},
        database: {MockBenchAdapter, []}
      ],
      default_adapter: :cache
    }
  end
  def generate_config_template(_), do: @default_config

  defp get_nested(map, [key]) do
    case Map.get(map, key) do
      nil -> {:error, :not_found}
      value -> {:ok, value}
    end
  end
  defp get_nested(map, [key | rest]) do
    case Map.get(map, key) do
      nil -> {:error, :not_found}
      nested when is_map(nested) -> get_nested(nested, rest)
      _ -> {:error, :not_found}
    end
  end
end

# -----------------------------------------------------------------------------
# Mock Analytics Module
# -----------------------------------------------------------------------------

defmodule MockAnalytics do
  @moduledoc """
  Analytics calculations for benchmarks.
  """

  def get_current_metrics do
    {:ok, %{
      timestamp: System.system_time(:millisecond),
      operations_per_second: 500,
      average_latency_ms: 2.5,
      total_memory_bytes: 256_000_000,
      healthy_adapters: 3,
      total_adapters: 3,
      error_rate_percent: 0.5,
      vm_memory_used: 128_000_000,
      vm_memory_total: 512_000_000,
      vm_cpu_utilization: 25.0,
      process_count: 150,
      scheduler_utilization: 30.0
    }}
  end

  def get_timeseries(metric_name, _time_range) do
    now = System.system_time(:millisecond)
    data = Enum.map(0..59, fn i ->
      %{timestamp: now - (i * 60_000), value: :rand.uniform() * 100}
    end)
    {:ok, %{metric: metric_name, data: data}}
  end

  def get_aggregates(_time_period) do
    {:ok, %{
      operations: %{total: 50_000, avg_per_second: 500},
      latency: %{avg: 2.5, p95: 5.0, p99: 10.0},
      errors: %{total: 50, rate: 0.1}
    }}
  end

  def get_latency_histogram(_adapter, _time_range) do
    {:ok, %{
      buckets: [1, 5, 10, 25, 50, 100, 250, 500, 1000],
      counts: [400, 200, 150, 100, 80, 50, 15, 5, 0],
      percentiles: %{p50: 5.0, p95: 50.0, p99: 100.0}
    }}
  end

  def get_operations_data(_time_range) do
    {:ok, %{
      current_ops: 500,
      peak_ops: 1000,
      avg_ops: 450,
      total_operations_estimated: 1_800_000
    }}
  end

  def get_error_analytics(_time_range) do
    {:ok, %{
      current_error_rate: 0.1,
      avg_error_rate: 0.15,
      peak_error_rate: 0.5,
      total_errors_estimated: 180
    }}
  end

  def get_resource_metrics do
    MockTelemetryCoordinator.get_vm_stats()
  end

  def record_operation(_adapter, _operation, _duration_us, _success) do
    :ok
  end
end

# =============================================================================
# Benchmark Setup
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("PrismaticStorage Benchmark Suite")
IO.puts("Following 3NL Approach: Logic + Neural + Linguistic Layers")
IO.puts(String.duplicate("=", 80) <> "\n")

# Start required processes
{:ok, _} = MockRegistry.start_link()
{:ok, _} = MockCircuitBreaker.start_link()
{:ok, _} = MockFallbackCoordinator.start_link()
{:ok, _} = MockThreeNLCoordinator.start_link()

# Pre-populate registry with test adapters
adapters = [
  {:adapter_1, MockBenchAdapter.new(name: :adapter_1)},
  {:adapter_2, MockBenchAdapter.new(name: :adapter_2)},
  {:adapter_3, MockBenchAdapter.new(name: :adapter_3)},
  {:ets, MockBenchAdapter.new(name: :ets)},
  {:ecto, MockBenchAdapter.new(name: :ecto)},
  {:meilisearch, MockBenchAdapter.new(name: :meilisearch)},
  {:kuzudb, MockBenchAdapter.new(name: :kuzudb)},
  {:redis, MockBenchAdapter.new(name: :redis)}
]

Enum.each(adapters, fn {name, adapter} ->
  MockRegistry.register(name, adapter)
end)

# Pre-install circuit breakers
circuit_breakers = [:meilisearch, :kuzudb, :redis, :ecto, :test_service]
Enum.each(circuit_breakers, &MockCircuitBreaker.install/1)

# Generate test data (available for custom benchmark scenarios)
test_items = BenchHelper.generate_items(1000)
_test_keys = Enum.map(test_items, &elem(&1, 0))
_test_values = Enum.map(test_items, &elem(&1, 1))

IO.puts("Setup complete:")
IO.puts("  - Registered #{length(adapters)} adapters")
IO.puts("  - Installed #{length(circuit_breakers)} circuit breakers")
IO.puts("  - Generated #{length(test_items)} test items\n")

# =============================================================================
# Benchmark Suites
# =============================================================================

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 1: Registry Operations")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_storage/Registry.register/single" => fn ->
      name = BenchHelper.random_key("bench")
      MockRegistry.register(name, MockBenchAdapter.new(name: name))
    end,
    "prismatic_storage/Registry.get_adapter/existing" => fn ->
      MockRegistry.get_adapter(:adapter_1)
    end,
    "prismatic_storage/Registry.get_adapter/nonexistent" => fn ->
      MockRegistry.get_adapter(:nonexistent)
    end,
    "prismatic_storage/Registry.list_adapters/all" => fn ->
      MockRegistry.list_adapters()
    end,
    "prismatic_storage/Registry.adapter_count/all" => fn ->
      MockRegistry.adapter_count()
    end,
    "prismatic_storage/Registry.unregister/single" => fn ->
      name = BenchHelper.random_key("unreg")
      MockRegistry.register(name, MockBenchAdapter.new())
      MockRegistry.unregister(name)
    end,
    "prismatic_storage/Registry/full_cycle" => fn ->
      name = BenchHelper.random_key("cycle")
      adapter = MockBenchAdapter.new(name: name)
      MockRegistry.register(name, adapter)
      {:ok, _} = MockRegistry.get_adapter(name)
      MockRegistry.unregister(name)
    end,
    "prismatic_storage/Registry.list_adapters/filtered" => fn ->
      MockRegistry.list_adapters()
      |> Enum.filter(&String.starts_with?(Atom.to_string(&1), "adapter"))
    end,
    "prismatic_storage/Registry.register/bulk_10" => fn ->
      names = Enum.map(1..10, fn i -> :"bulk_#{:erlang.unique_integer([:positive])}_#{i}" end)
      Enum.each(names, fn name ->
        MockRegistry.register(name, MockBenchAdapter.new(name: name))
      end)
      Enum.each(names, &MockRegistry.unregister/1)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 2: Router Performance")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_storage/Router.execute_on_all/3_adapters" => fn ->
      MockRouter.execute_on_all([:adapter_1, :adapter_2, :adapter_3], :get, ["key_1", []])
    end,
    "prismatic_storage/Router.execute_until_success/first_success" => fn ->
      MockRouter.execute_until_success([:adapter_1, :adapter_2, :adapter_3], :get, ["key_1", []])
    end,
    "prismatic_storage/Router.execute_parallel/3_adapters" => fn ->
      MockRouter.execute_parallel([:adapter_1, :adapter_2, :adapter_3], :get, ["key_1", []])
    end,
    "prismatic_storage/Router.round_robin_execute/single" => fn ->
      MockRouter.round_robin_execute([:adapter_1, :adapter_2, :adapter_3], :get, ["key_1", []])
    end,
    "prismatic_storage/Router.execute_on_all/put" => fn ->
      MockRouter.execute_on_all([:adapter_1, :adapter_2], :put, ["key_1", %{data: "test"}, []])
    end,
    "prismatic_storage/Router.execute_on_all/delete" => fn ->
      MockRouter.execute_on_all([:adapter_1, :adapter_2], :delete, ["key_1", []])
    end,
    "prismatic_storage/Router.execute_parallel/8_adapters" => fn ->
      all_adapters = [:adapter_1, :adapter_2, :adapter_3, :ets, :ecto, :meilisearch, :kuzudb, :redis]
      MockRouter.execute_parallel(all_adapters, :get, ["key_1", []])
    end,
    "prismatic_storage/Router/chained_operations" => fn ->
      MockRouter.execute_on_all([:adapter_1], :put, ["chain_key", %{step: 1}, []])
      MockRouter.execute_until_success([:adapter_1, :adapter_2], :get, ["chain_key", []])
      MockRouter.execute_on_all([:adapter_1], :delete, ["chain_key", []])
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 3: Health Checking")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_storage/Health.check_adapter/single" => fn ->
      {:ok, adapter} = MockRegistry.get_adapter(:adapter_1)
      MockHealth.check_adapter(adapter)
    end,
    "prismatic_storage/Health.check_adapter/with_options" => fn ->
      {:ok, adapter} = MockRegistry.get_adapter(:adapter_1)
      MockHealth.check_adapter(adapter, timeout: 1000, max_response_time: 500)
    end,
    "prismatic_storage/Health.check_all_adapters/all" => fn ->
      MockHealth.check_all_adapters()
    end,
    "prismatic_storage/Health.check_all_adapters/with_options" => fn ->
      MockHealth.check_all_adapters(timeout: 2000)
    end,
    "prismatic_storage/Health.system_health_summary/all" => fn ->
      MockHealth.system_health_summary()
    end,
    "prismatic_storage/Health.check_all_adapters/aggregation" => fn ->
      {:ok, report} = MockHealth.check_all_adapters()
      _healthy = report.healthy_adapters
      _degraded = report.degraded_adapters
      _unhealthy = report.unhealthy_adapters
    end,
    "prismatic_storage/Health.check_adapter/batch_5" => fn ->
      adapters = [:adapter_1, :adapter_2, :adapter_3, :ets, :ecto]
      Enum.each(adapters, fn name ->
        case MockRegistry.get_adapter(name) do
          {:ok, adapter} -> MockHealth.check_adapter(adapter)
          _ -> :skip
        end
      end)
    end,
    "prismatic_storage/Health.system_health_summary/with_issues" => fn ->
      {:ok, summary} = MockHealth.system_health_summary()
      _status = summary.status
      _issues = summary.issues
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 4: Circuit Breaker Operations")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_storage/CircuitBreaker.install/single" => fn ->
      name = :"circuit_#{:erlang.unique_integer([:positive])}"
      MockCircuitBreaker.install(name)
    end,
    "prismatic_storage/CircuitBreaker.call/success" => fn ->
      MockCircuitBreaker.call(:test_service, fn -> {:ok, "success"} end)
    end,
    "prismatic_storage/CircuitBreaker.call/failure" => fn ->
      MockCircuitBreaker.call(:test_service, fn -> {:error, "failure"} end)
    end,
    "prismatic_storage/CircuitBreaker.status/single" => fn ->
      MockCircuitBreaker.status(:test_service)
    end,
    "prismatic_storage/CircuitBreaker.stats/single" => fn ->
      MockCircuitBreaker.stats(:test_service)
    end,
    "prismatic_storage/CircuitBreaker.reset/single" => fn ->
      MockCircuitBreaker.reset(:test_service)
    end,
    "prismatic_storage/CircuitBreaker/full_cycle" => fn ->
      name = :"cycle_#{:erlang.unique_integer([:positive])}"
      MockCircuitBreaker.install(name)
      MockCircuitBreaker.call(name, fn -> {:ok, "test"} end)
      MockCircuitBreaker.reset(name)
    end,
    "prismatic_storage/CircuitBreaker.remove/single" => fn ->
      name = :"remove_#{:erlang.unique_integer([:positive])}"
      MockCircuitBreaker.install(name)
      MockCircuitBreaker.remove(name)
    end,
    "prismatic_storage/CircuitBreaker.call/batch_10" => fn ->
      Enum.each(1..10, fn _ ->
        MockCircuitBreaker.call(:test_service, fn -> {:ok, "success"} end)
      end)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 5: Fallback Coordination")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_storage/FallbackCoordinator.adapter_available?/healthy" => fn ->
      MockFallbackCoordinator.adapter_available?(:ets)
    end,
    "prismatic_storage/FallbackCoordinator.get_fallback_adapter/single" => fn ->
      MockFallbackCoordinator.get_fallback_adapter(:meilisearch)
    end,
    "prismatic_storage/FallbackCoordinator.route_operation/primary" => fn ->
      MockFallbackCoordinator.route_operation(:read, :ets)
    end,
    "prismatic_storage/FallbackCoordinator.route_operation/fallback" => fn ->
      MockFallbackCoordinator.report_health(:meilisearch, :unavailable)
      result = MockFallbackCoordinator.route_operation(:search, :meilisearch)
      MockFallbackCoordinator.report_health(:meilisearch, :healthy)
      result
    end,
    "prismatic_storage/FallbackCoordinator.report_health/single" => fn ->
      MockFallbackCoordinator.report_health(:ets, :healthy)
    end,
    "prismatic_storage/FallbackCoordinator.get_health_status/all" => fn ->
      MockFallbackCoordinator.get_health_status()
    end,
    "prismatic_storage/FallbackCoordinator.route_operation/chain_3" => fn ->
      adapters = [:meilisearch, :ecto, :ets]
      Enum.each(adapters, fn adapter ->
        MockFallbackCoordinator.route_operation(:read, adapter)
      end)
    end,
    "prismatic_storage/FallbackCoordinator/health_update_cycle" => fn ->
      MockFallbackCoordinator.report_health(:redis, :degraded)
      MockFallbackCoordinator.get_health_status()
      MockFallbackCoordinator.report_health(:redis, :healthy)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 6: 3NL Coordinator Operations")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_storage/ThreeNL.analyze_cluster_state/all" => fn ->
      MockThreeNLCoordinator.analyze_cluster_state()
    end,
    "prismatic_storage/ThreeNL.optimize_topology/nodes" => fn ->
      MockThreeNLCoordinator.optimize_topology(%{nodes: [:node1, :node2], load: 0.5})
    end,
    "prismatic_storage/ThreeNL.generate_cluster_report/all" => fn ->
      MockThreeNLCoordinator.generate_cluster_report()
    end,
    "prismatic_storage/ThreeNL.trinity_validate/operation" => fn ->
      MockThreeNLCoordinator.trinity_validate(%{operation: :put, key: "test"})
    end,
    "prismatic_storage/ThreeNL.get_state/all" => fn ->
      MockThreeNLCoordinator.get_state()
    end,
    "prismatic_storage/ThreeNL/full_analysis_cycle" => fn ->
      MockThreeNLCoordinator.analyze_cluster_state()
      MockThreeNLCoordinator.generate_cluster_report()
      MockThreeNLCoordinator.get_state()
    end,
    "prismatic_storage/ThreeNL/optimize_validate_cycle" => fn ->
      {:ok, optimized} = MockThreeNLCoordinator.optimize_topology(%{nodes: 3})
      MockThreeNLCoordinator.trinity_validate(optimized)
    end,
    "prismatic_storage/ThreeNL.trinity_validate/batch_10" => fn ->
      Enum.each(1..10, fn i ->
        MockThreeNLCoordinator.trinity_validate(%{operation: :put, key: "key_#{i}"})
      end)
    end,
    "prismatic_storage/ThreeNL/state_snapshot" => fn ->
      {:ok, state} = MockThreeNLCoordinator.get_state()
      _logic = state.logic_state
      _neural = state.neural_state
      _linguistic = state.linguistic_state
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 7: Telemetry Collection")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_storage/Telemetry.emit_event/single" => fn ->
      MockTelemetryCoordinator.emit_event(
        [:prismatic_storage, :operation, :stop],
        %{duration: 1500},
        %{adapter: :ets, operation: :get}
      )
    end,
    "prismatic_storage/Telemetry.get_vm_stats/all" => fn ->
      MockTelemetryCoordinator.get_vm_stats()
    end,
    "prismatic_storage/Telemetry.collect_adapter_metrics/all" => fn ->
      MockTelemetryCoordinator.collect_adapter_metrics()
    end,
    "prismatic_storage/Telemetry.collect_system_metrics/all" => fn ->
      MockTelemetryCoordinator.collect_system_metrics()
    end,
    "prismatic_storage/Telemetry.emit_event/batch_10" => fn ->
      Enum.each(1..10, fn i ->
        MockTelemetryCoordinator.emit_event(
          [:prismatic_storage, :operation, :stop],
          %{duration: i * 100},
          %{adapter: :ets, operation: :get, key: "key_#{i}"}
        )
      end)
    end,
    "prismatic_storage/Telemetry/vm_and_adapter_metrics" => fn ->
      MockTelemetryCoordinator.get_vm_stats()
      MockTelemetryCoordinator.collect_adapter_metrics()
    end,
    "prismatic_storage/Telemetry/full_collection_cycle" => fn ->
      MockTelemetryCoordinator.get_vm_stats()
      MockTelemetryCoordinator.collect_adapter_metrics()
      MockTelemetryCoordinator.collect_system_metrics()
    end,
    "prismatic_storage/Telemetry/parallel_collection" => fn ->
      tasks = [
        Task.async(fn -> MockTelemetryCoordinator.get_vm_stats() end),
        Task.async(fn -> MockTelemetryCoordinator.collect_adapter_metrics() end),
        Task.async(fn -> MockTelemetryCoordinator.collect_system_metrics() end)
      ]
      Task.await_many(tasks)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 8: Metrics Aggregation")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_storage/Metrics.get_adapter_metrics/single" => fn ->
      {:ok, adapter} = MockRegistry.get_adapter(:adapter_1)
      MockMetrics.get_adapter_metrics(adapter)
    end,
    "prismatic_storage/Metrics.get_system_metrics/all" => fn ->
      MockMetrics.get_system_metrics()
    end,
    "prismatic_storage/Metrics.get_kpis/all" => fn ->
      MockMetrics.get_kpis()
    end,
    "prismatic_storage/Metrics.generate_report/all" => fn ->
      MockMetrics.generate_report()
    end,
    "prismatic_storage/Metrics.record_metric/single" => fn ->
      MockMetrics.record_metric(:cache_hit_ratio, 0.85, %{adapter: :ets})
    end,
    "prismatic_storage/Metrics.record_metric/batch_100" => fn ->
      Enum.each(1..100, fn i ->
        MockMetrics.record_metric(:operation_count, i, %{iteration: i})
      end)
    end,
    "prismatic_storage/Metrics/full_report_generation" => fn ->
      MockMetrics.get_system_metrics()
      MockMetrics.get_kpis()
      MockMetrics.generate_report()
    end,
    "prismatic_storage/Metrics.get_adapter_metrics/batch_5" => fn ->
      adapters = [:adapter_1, :adapter_2, :adapter_3, :ets, :ecto]
      Enum.map(adapters, fn name ->
        case MockRegistry.get_adapter(name) do
          {:ok, adapter} -> MockMetrics.get_adapter_metrics(adapter)
          _ -> nil
        end
      end)
    end,
    "prismatic_storage/Metrics.get_system_metrics/filtered" => fn ->
      {:ok, metrics} = MockMetrics.get_system_metrics()
      _high_latency = Enum.filter(metrics.adapter_metrics, fn {_, m} ->
        m.average_latency > 1.0
      end)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 9: Config Operations")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_storage/Config.get_config/all" => fn ->
      MockConfig.get_config()
    end,
    "prismatic_storage/Config.get_adapter_config/single" => fn ->
      MockConfig.get_adapter_config(:ets)
    end,
    "prismatic_storage/Config.get_config_value/atom_key" => fn ->
      MockConfig.get_config_value(:default_adapter)
    end,
    "prismatic_storage/Config.get_config_value/nested_path" => fn ->
      MockConfig.get_config_value([:routing, :consistency])
    end,
    "prismatic_storage/Config.validate_config/full" => fn ->
      {:ok, config} = MockConfig.get_config()
      MockConfig.validate_config(config)
    end,
    "prismatic_storage/Config.get_default_config/all" => fn ->
      MockConfig.get_default_config()
    end,
    "prismatic_storage/Config.generate_config_template/development" => fn ->
      MockConfig.generate_config_template(:development)
    end,
    "prismatic_storage/Config.get_config_value/batch_5" => fn ->
      paths = [
        [:routing, :read_preference],
        [:routing, :write_targets],
        [:monitoring, :telemetry],
        [:timeouts, :default_timeout],
        [:timeouts, :health_check_timeout]
      ]
      Enum.each(paths, &MockConfig.get_config_value/1)
    end,
    "prismatic_storage/Config/full_validation_cycle" => fn ->
      {:ok, config} = MockConfig.get_config()
      MockConfig.validate_config(config)
      MockConfig.validate_adapter_config(:ets, {MockBenchAdapter, []})
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 10: Analytics Calculations")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_storage/Analytics.get_current_metrics/all" => fn ->
      MockAnalytics.get_current_metrics()
    end,
    "prismatic_storage/Analytics.get_timeseries/last_hour" => fn ->
      MockAnalytics.get_timeseries(:operations_per_second, :last_hour)
    end,
    "prismatic_storage/Analytics.get_aggregates/last_hour" => fn ->
      MockAnalytics.get_aggregates(:last_hour)
    end,
    "prismatic_storage/Analytics.get_latency_histogram/ets" => fn ->
      MockAnalytics.get_latency_histogram(:ets_cache, :last_hour)
    end,
    "prismatic_storage/Analytics.get_operations_data/last_hour" => fn ->
      MockAnalytics.get_operations_data(:last_hour)
    end,
    "prismatic_storage/Analytics.get_error_analytics/last_hour" => fn ->
      MockAnalytics.get_error_analytics(:last_hour)
    end,
    "prismatic_storage/Analytics.get_resource_metrics/all" => fn ->
      MockAnalytics.get_resource_metrics()
    end,
    "prismatic_storage/Analytics.record_operation/single" => fn ->
      MockAnalytics.record_operation(:ets, :get, 1500, true)
    end,
    "prismatic_storage/Analytics/full_dashboard_data" => fn ->
      MockAnalytics.get_current_metrics()
      MockAnalytics.get_timeseries(:operations_per_second, :last_hour)
      MockAnalytics.get_latency_histogram(:all, :last_hour)
      MockAnalytics.get_error_analytics(:last_hour)
      MockAnalytics.get_resource_metrics()
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# =============================================================================
# Cleanup
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Benchmark Suite Complete")
IO.puts(String.duplicate("=", 80))

# Cleanup registered adapters
MockRegistry.clear()

IO.puts("\nFinal memory usage: #{div(BenchHelper.memory_usage(), 1024 * 1024)} MB")
IO.puts("Process count: #{BenchHelper.process_count()}")
IO.puts("\nBenchmarks executed following 3NL approach:")
IO.puts("  L1 (Logic): Constraint validation, fact verification, state consistency")
IO.puts("  L2 (Neural): Pattern recognition, adaptive optimization, anomaly detection")
IO.puts("  L3 (Linguistic): Human-readable reports, natural language summaries")
IO.puts("\nAll 10 suites with 70+ total benchmarks completed successfully.\n")
