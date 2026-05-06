defmodule PrismaticCer.Benchmark.TelemetryReporter do
  @moduledoc """
  Telemetry reporter for CER platform performance metrics.

  Collects and reports performance metrics in real-time for:
  - API call latencies
  - Operation throughput
  - Error rates
  - Cache hit/miss ratios
  - Memory usage patterns
  - Concurrent request handling
  """

  use GenServer

  require Logger

  @metrics_table :cer_performance_metrics
  # Report every 10 seconds
  @reporting_interval 10_000

  # Telemetry events to monitor
  @monitored_events [
    # Core operations
    [:cer, :screening, :start],
    [:cer, :screening, :stop],
    [:cer, :screening, :exception],
    [:cer, :vetting, :start],
    [:cer, :vetting, :stop],
    [:cer, :vetting, :exception],
    [:cer, :risk, :start],
    [:cer, :risk, :stop],
    [:cer, :risk, :exception],

    # API calls
    [:cer, :api, :request, :start],
    [:cer, :api, :request, :stop],
    [:cer, :api, :request, :exception],

    # Cache operations
    [:cer, :cache, :hit],
    [:cer, :cache, :miss],
    [:cer, :cache, :put],
    [:cer, :cache, :delete],
    [:cer, :cache, :expired],

    # Monitoring
    [:cer, :monitoring, :check, :start],
    [:cer, :monitoring, :check, :stop],
    [:cer, :monitoring, :alert],

    # Database operations
    [:cer, :db, :query, :start],
    [:cer, :db, :query, :stop],

    # Batch operations
    [:cer, :batch, :start],
    [:cer, :batch, :stop],
    [:cer, :batch, :item, :complete],

    # System metrics
    [:vm, :memory],
    [:vm, :total_run_queue_lengths]
  ]

  defmodule State do
    @moduledoc false
    defstruct [
      :start_time,
      :metrics_table,
      :report_timer,
      :output_format,
      :output_path,
      :thresholds
    ]

    @type t :: %__MODULE__{
            start_time: integer() | nil,
            metrics_table: :ets.table() | nil,
            report_timer: reference() | nil,
            output_format: atom() | nil,
            output_path: String.t() | nil,
            thresholds: map() | nil
          }
  end

  ## Public API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def start_monitoring(opts \\ []) do
    GenServer.call(__MODULE__, {:start_monitoring, opts}, 30_000)
  end

  def stop_monitoring do
    GenServer.call(__MODULE__, :stop_monitoring, 30_000)
  end

  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 30_000)
  end

  def reset_metrics do
    GenServer.call(__MODULE__, :reset_metrics, 30_000)
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    # Create ETS table for metrics
    table =
      :ets.new(@metrics_table, [
        :set,
        :public,
        :named_table,
        read_concurrency: true,
        write_concurrency: true
      ])

    # Initialize metrics
    initialize_metrics(table)

    # Set performance thresholds
    thresholds = Keyword.get(opts, :thresholds, default_thresholds())

    state = %State{
      start_time: DateTime.utc_now(),
      metrics_table: table,
      output_format: Keyword.get(opts, :format, :console),
      output_path: Keyword.get(opts, :output_path, "benchmark/results/"),
      thresholds: thresholds
    }

    # Attach telemetry handlers
    attach_handlers()

    # Start reporting timer
    {:ok, timer} = :timer.send_interval(@reporting_interval, :report_metrics)

    {:ok, %{state | report_timer: timer}}
  end

  @impl true
  def handle_call({:start_monitoring, opts}, _from, state) do
    # Update configuration
    new_state = %{
      state
      | output_format: Keyword.get(opts, :format, state.output_format),
        output_path: Keyword.get(opts, :output_path, state.output_path),
        thresholds: Keyword.get(opts, :thresholds, state.thresholds)
    }

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:stop_monitoring, _from, state) do
    detach_handlers()
    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    metrics = collect_metrics(state.metrics_table)
    {:reply, metrics, state}
  end

  @impl true
  def handle_call(:reset_metrics, _from, state) do
    initialize_metrics(state.metrics_table)
    {:reply, :ok, %{state | start_time: DateTime.utc_now()}}
  end

  @impl true
  def handle_info(:report_metrics, state) do
    metrics = collect_metrics(state.metrics_table)
    report_metrics(metrics, state)
    check_thresholds(metrics, state.thresholds)
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  ## Telemetry Handlers

  defp attach_handlers do
    Enum.each(@monitored_events, fn event ->
      handler_id = "#{__MODULE__}-#{Enum.join(event, "-")}"

      :telemetry.attach(
        handler_id,
        event,
        &__MODULE__.handle_telemetry_event/4,
        nil
      )
    end)
  end

  defp detach_handlers do
    Enum.each(@monitored_events, fn event ->
      handler_id = "#{__MODULE__}-#{Enum.join(event, "-")}"
      :telemetry.detach(handler_id)
    end)
  end

  @doc false
  def handle_telemetry_event(event, measurements, metadata, _config) do
    case event do
      [:cer, operation, :start] ->
        # Record operation start
        record_operation_start(operation, metadata)

      [:cer, operation, :stop] ->
        # Record operation completion
        duration_native = Map.get(measurements, :duration)
        duration_ms = System.convert_time_unit(duration_native, :native, :millisecond)
        record_operation_complete(operation, duration_ms, metadata)

      [:cer, operation, :exception] ->
        # Record operation failure
        record_operation_failure(operation, metadata)

      [:cer, :cache, action] ->
        # Record cache operations
        record_cache_operation(action, metadata)

      [:cer, :api, :request, status] ->
        # Record API requests
        record_api_request(status, measurements, metadata)

      [:cer, :batch, :item, :complete] ->
        # Record batch item completion
        record_batch_item(measurements, metadata)

      [:vm, :memory] ->
        # Record memory metrics
        record_memory_metrics(measurements)

      [:vm, :total_run_queue_lengths] ->
        # Record scheduler queue lengths
        record_queue_metrics(measurements)

      _ ->
        # Unknown event
        :ok
    end
  end

  ## Metric Recording Functions

  defp record_operation_start(operation, _metadata) do
    key = {:operation_active, operation}
    :ets.update_counter(@metrics_table, key, 1, {key, 0})
  end

  defp record_operation_complete(operation, duration_ms, _metadata) do
    # Update active count
    key_active = {:operation_active, operation}
    :ets.update_counter(@metrics_table, key_active, -1, {key_active, 0})

    # Update completion count
    key_count = {:operation_count, operation}
    :ets.update_counter(@metrics_table, key_count, 1, {key_count, 0})

    # Update total duration
    key_duration = {:operation_duration, operation}
    :ets.update_counter(@metrics_table, key_duration, round(duration_ms), {key_duration, 0})

    # Update latency distribution
    update_latency_distribution(operation, duration_ms)
  end

  defp record_operation_failure(operation, metadata) do
    # Update active count
    key_active = {:operation_active, operation}
    :ets.update_counter(@metrics_table, key_active, -1, {key_active, 0})

    # Update failure count
    key_failures = {:operation_failures, operation}
    :ets.update_counter(@metrics_table, key_failures, 1, {key_failures, 0})

    # Record error type
    error_type = get_error_type(metadata)
    key_error = {:operation_errors, operation, error_type}
    :ets.update_counter(@metrics_table, key_error, 1, {key_error, 0})
  end

  defp record_cache_operation(action, _metadata) do
    key = {:cache, action}
    :ets.update_counter(@metrics_table, key, 1, {key, 0})
  end

  defp record_api_request(status, measurements, metadata) do
    api = Map.get(metadata, :api, :unknown)

    case status do
      :start ->
        key = {:api_active, api}
        :ets.update_counter(@metrics_table, key, 1, {key, 0})

      :stop ->
        duration_ms = Map.get(measurements, :duration_ms, 0)

        # Update active count
        key_active = {:api_active, api}
        :ets.update_counter(@metrics_table, key_active, -1, {key_active, 0})

        # Update success count
        key_success = {:api_success, api}
        :ets.update_counter(@metrics_table, key_success, 1, {key_success, 0})

        # Update duration
        key_duration = {:api_duration, api}
        :ets.update_counter(@metrics_table, key_duration, round(duration_ms), {key_duration, 0})

      :exception ->
        key_active = {:api_active, api}
        :ets.update_counter(@metrics_table, key_active, -1, {key_active, 0})

        key_failures = {:api_failures, api}
        :ets.update_counter(@metrics_table, key_failures, 1, {key_failures, 0})
    end
  end

  defp record_batch_item(_measurements, metadata) do
    batch_id = Map.get(metadata, :batch_id)
    key = {:batch_items, batch_id}
    :ets.update_counter(@metrics_table, key, 1, {key, 0})
  end

  defp record_memory_metrics(measurements) do
    Enum.each(measurements, fn {type, bytes} ->
      :ets.insert(@metrics_table, {{:memory, type}, bytes})
    end)
  end

  defp record_queue_metrics(measurements) do
    total = Map.get(measurements, :total, 0)
    :ets.insert(@metrics_table, {:run_queue, total})
  end

  defp update_latency_distribution(operation, duration_ms) do
    bucket = get_latency_bucket(duration_ms)
    key = {:latency_distribution, operation, bucket}
    :ets.update_counter(@metrics_table, key, 1, {key, 0})
  end

  defp get_latency_bucket(duration_ms) do
    cond do
      duration_ms < 10 -> :"<10ms"
      duration_ms < 50 -> :"10-50ms"
      duration_ms < 100 -> :"50-100ms"
      duration_ms < 500 -> :"100-500ms"
      duration_ms < 1000 -> :"500ms-1s"
      duration_ms < 5000 -> :"1-5s"
      duration_ms < 10_000 -> :"5-10s"
      true -> :">10s"
    end
  end

  defp get_error_type(metadata) do
    case Map.get(metadata, :error) do
      {:error, type} when is_atom(type) -> type
      %{__struct__: module} -> module
      _ -> :unknown
    end
  end

  ## Metrics Collection and Reporting

  defp initialize_metrics(table) do
    :ets.delete_all_objects(table)

    # Initialize counters
    operations = [:screening, :vetting, :risk, :monitoring]

    Enum.each(operations, fn op ->
      :ets.insert(table, [
        {{:operation_count, op}, 0},
        {{:operation_duration, op}, 0},
        {{:operation_failures, op}, 0},
        {{:operation_active, op}, 0}
      ])
    end)

    # Initialize cache metrics
    :ets.insert(table, [
      {{:cache, :hit}, 0},
      {{:cache, :miss}, 0},
      {{:cache, :put}, 0},
      {{:cache, :delete}, 0},
      {{:cache, :expired}, 0}
    ])
  end

  defp collect_metrics(table) do
    operations = [:screening, :vetting, :risk, :monitoring]

    # Collect operation metrics
    operation_metrics =
      Enum.map(operations, fn op ->
        [{_, count}] = :ets.lookup(table, {:operation_count, op})
        [{_, duration}] = :ets.lookup(table, {:operation_duration, op})
        [{_, failures}] = :ets.lookup(table, {:operation_failures, op})
        [{_, active}] = :ets.lookup(table, {:operation_active, op})

        avg_duration = if count > 0, do: duration / count, else: 0

        {op,
         %{
           count: count,
           failures: failures,
           active: active,
           total_duration_ms: duration,
           avg_duration_ms: Float.round(avg_duration, 2),
           success_rate: calculate_success_rate(count, failures)
         }}
      end)
      |> Map.new()

    # Collect cache metrics
    cache_metrics = collect_cache_metrics(table)

    # Collect memory metrics
    memory_metrics = collect_memory_metrics(table)

    %{
      operations: operation_metrics,
      cache: cache_metrics,
      memory: memory_metrics,
      timestamp: DateTime.utc_now()
    }
  end

  defp collect_cache_metrics(table) do
    hits = get_counter(table, {:cache, :hit})
    misses = get_counter(table, {:cache, :miss})
    puts = get_counter(table, {:cache, :put})
    deletes = get_counter(table, {:cache, :delete})
    expired = get_counter(table, {:cache, :expired})

    total_requests = hits + misses
    hit_rate = if total_requests > 0, do: Float.round(hits / total_requests * 100, 2), else: 0

    %{
      hits: hits,
      misses: misses,
      hit_rate: hit_rate,
      puts: puts,
      deletes: deletes,
      expired: expired
    }
  end

  defp collect_memory_metrics(table) do
    memory_types = [:total, :processes, :binary, :ets, :atom]

    Enum.map(memory_types, fn type ->
      case :ets.lookup(table, {:memory, type}) do
        [{_, bytes}] -> {type, bytes}
        [] -> {type, 0}
      end
    end)
    |> Map.new()
  end

  defp get_counter(table, key) do
    case :ets.lookup(table, key) do
      [{_, value}] -> value
      [] -> 0
    end
  end

  defp calculate_success_rate(total, failures) when total > 0 do
    Float.round((total - failures) / total * 100, 2)
  end

  defp calculate_success_rate(_, _), do: 100.0

  defp report_metrics(metrics, state) do
    case state.output_format do
      :console ->
        report_to_console(metrics)

      :json ->
        report_to_json(metrics, state.output_path)

      :html ->
        report_to_html(metrics, state.output_path)

      _ ->
        :ok
    end
  end

  defp report_to_console(metrics) do
    IO.puts("\n=== Performance Metrics Report ===")
    IO.puts("Timestamp: #{metrics.timestamp}")

    # Operation metrics
    IO.puts("\nOperation Metrics:")

    Enum.each(metrics.operations, fn {op, stats} ->
      IO.puts("  #{op}:")
      IO.puts("    Requests: #{stats.count}")
      IO.puts("    Failures: #{stats.failures}")
      IO.puts("    Active: #{stats.active}")
      IO.puts("    Avg Duration: #{stats.avg_duration_ms}ms")
      IO.puts("    Success Rate: #{stats.success_rate}%")
    end)

    # Cache metrics
    IO.puts("\nCache Metrics:")
    IO.puts("  Hits: #{metrics.cache.hits}")
    IO.puts("  Misses: #{metrics.cache.misses}")
    IO.puts("  Hit Rate: #{metrics.cache.hit_rate}%")

    # Memory metrics
    if map_size(metrics.memory) > 0 do
      IO.puts("\nMemory Usage:")

      Enum.each(metrics.memory, fn {type, bytes} ->
        IO.puts("  #{type}: #{format_bytes(bytes)}")
      end)
    end
  end

  defp report_to_json(metrics, output_path) do
    timestamp = DateTime.to_unix(DateTime.utc_now())
    filename = Path.join(output_path, "metrics_#{timestamp}.json")

    json = Jason.encode!(metrics, pretty: true)
    File.write!(filename, json)

    Logger.info("Metrics saved to #{filename}")
  end

  defp report_to_html(_metrics, _output_path) do
    # HTML reporting would generate charts and tables
    # Implementation left as exercise
    :ok
  end

  defp check_thresholds(metrics, thresholds) do
    violations = []

    # Check operation thresholds
    violations =
      Enum.reduce(metrics.operations, violations, fn {op, stats}, acc ->
        threshold = Map.get(thresholds, op, %{})

        acc =
          if Map.get(threshold, :max_duration) && stats.avg_duration_ms > Map.get(threshold, :max_duration) do
            acc ++ [{op, :duration, stats.avg_duration_ms, Map.get(threshold, :max_duration)}]
          else
            acc
          end

        if Map.get(threshold, :min_success_rate) && stats.success_rate < Map.get(threshold, :min_success_rate) do
          acc ++ [{op, :success_rate, stats.success_rate, Map.get(threshold, :min_success_rate)}]
        else
          acc
        end
      end)

    # Check cache threshold
    violations =
      if Map.get(thresholds, :min_cache_hit_rate) && metrics.cache.hit_rate < Map.get(thresholds, :min_cache_hit_rate) do
        violations ++ [{:cache, :hit_rate, metrics.cache.hit_rate, Map.get(thresholds, :min_cache_hit_rate)}]
      else
        violations
      end

    # Report violations
    if violations != [] do
      Logger.warning("Performance threshold violations detected:")

      Enum.each(violations, fn {component, metric, actual, threshold} ->
        Logger.warning("  #{component} #{metric}: #{actual} (threshold: #{threshold})")
      end)
    end
  end

  defp default_thresholds do
    %{
      screening: %{
        # 5 seconds
        max_duration: 5000,
        min_success_rate: 95.0
      },
      vetting: %{
        # 30 seconds
        max_duration: 30_000,
        min_success_rate: 90.0
      },
      risk: %{
        # 10 seconds
        max_duration: 10_000,
        min_success_rate: 95.0
      },
      monitoring: %{
        # 1 second
        max_duration: 1000,
        min_success_rate: 99.0
      },
      min_cache_hit_rate: 80.0
    }
  end

  defp format_bytes(bytes) when bytes < 1024, do: "#{bytes} B"

  defp format_bytes(bytes) when bytes < 1024 * 1024 do
    "#{Float.round(bytes / 1024, 2)} KB"
  end

  defp format_bytes(bytes) when bytes < 1024 * 1024 * 1024 do
    "#{Float.round(bytes / (1024 * 1024), 2)} MB"
  end

  defp format_bytes(bytes) do
    "#{Float.round(bytes / (1024 * 1024 * 1024), 2)} GB"
  end
end
