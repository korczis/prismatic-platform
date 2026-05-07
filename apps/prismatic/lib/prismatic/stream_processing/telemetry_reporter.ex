defmodule Prismatic.StreamProcessing.TelemetryReporter do
  @moduledoc """
  Telemetry Reporter for Stream Processing Performance Monitoring.

  Collects and reports comprehensive metrics for all stream processing components:
  - GenStage pipeline performance
  - Flow backpressure metrics
  - Broadway throughput statistics
  - System health indicators

  ## Telemetry Events

  Emits and listens to telemetry events across the stream processing pipeline:

  - `[:prismatic, :stream_processing, :event, :produced]`
  - `[:prismatic, :stream_processing, :event, :processed]`
  - `[:prismatic, :stream_processing, :event, :consumed]`
  - `[:prismatic, :broadway, :batch, :processed]`
  - `[:prismatic, :backpressure, :circuit, :state_changed]`

  ## Metrics Collection

  - **Throughput**: Events per second across pipeline
  - **Latency**: Processing time distribution
  - **Error rates**: Success/failure ratios
  - **Backpressure events**: Load management metrics
  - **Resource utilization**: CPU, memory, queue depths
  """

  use GenServer

  require Logger

  defstruct [
    :metrics,
    :config,
    :telemetry_handlers
  ]

  @type state :: %__MODULE__{
          metrics: map(),
          config: map(),
          telemetry_handlers: [reference()]
        }

  @default_config %{
    reporting_interval: :timer.seconds(10),
    metrics_window_size: 100,
    enable_detailed_metrics: true,
    log_metrics: true,
    emit_telemetry: true
  }

  @telemetry_events [
    [:prismatic, :stream_processing, :event, :produced],
    [:prismatic, :stream_processing, :event, :processed],
    [:prismatic, :stream_processing, :event, :consumed],
    [:prismatic, :broadway, :batch, :processed],
    [:prismatic, :backpressure, :circuit, :state_changed],
    [:prismatic, :stream_processing, :health, :check]
  ]

  @doc """
  Starts the Telemetry Reporter.

  ## Options

    * `:name` - Name for the reporter (default: __MODULE__)
    * `:config` - Configuration overrides

  ## Examples

      {:ok, pid} = TelemetryReporter.start_link([])
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Gets current throughput (events per second).
  """
  @spec get_throughput() :: {:ok, term()} | {:error, term()}
  def get_throughput do
    GenServer.call(__MODULE__, :get_throughput, 30_000)
  end

  @doc """
  Gets average processing latency.
  """
  @spec get_avg_latency() :: {:ok, term()} | {:error, term()}
  def get_avg_latency do
    GenServer.call(__MODULE__, :get_avg_latency, 30_000)
  end

  @doc """
  Gets comprehensive performance report.

  ## Examples

      iex> TelemetryReporter.get_report()
      %{
        throughput: %{
          events_per_second: 8245.0,
          peak_throughput: 12500.0,
          average_throughput: 7800.0
        },
        latency: %{
          average_ms: 45.2,
          p95_ms: 120.0,
          p99_ms: 250.0
        },
        pipeline: %{
          events_produced: 125_000,
          events_processed: 124_500,
          events_consumed: 124_200,
          success_rate: 99.2
        },
        backpressure: %{
          circuit_state: :closed,
          load_level: :normal,
          overflow_events: 25
        }
      }
  """
  @spec get_report() :: {:ok, term()} | {:error, term()}
  def get_report do
    GenServer.call(__MODULE__, :get_report, 30_000)
  end

  # GenServer Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(opts) do
    config_overrides = Keyword.get(opts, :config, %{})
    config = Map.merge(@default_config, config_overrides)

    Logger.info(
      "[TelemetryReporter] Starting with reporting interval: #{config.reporting_interval}ms"
    )

    # Attach telemetry handlers
    telemetry_handlers = attach_telemetry_handlers()

    state = %__MODULE__{
      metrics: initialize_metrics(),
      config: config,
      telemetry_handlers: telemetry_handlers
    }

    # Schedule periodic reporting
    schedule_report(config.reporting_interval)

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call(:get_throughput, _from, state) do
    throughput = calculate_current_throughput(state.metrics)
    {:reply, throughput, state}
  end

  @impl true
  def handle_call(:get_avg_latency, _from, state) do
    latency = calculate_average_latency(state.metrics)
    {:reply, latency, state}
  end

  @impl true
  def handle_call(:get_report, _from, state) do
    report = generate_comprehensive_report(state.metrics, state.config)
    {:reply, report, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_cast({:record_metric, metric_type, value, metadata}, state) do
    updated_metrics = record_metric(state.metrics, metric_type, value, metadata)
    updated_state = %{state | metrics: updated_metrics}
    {:noreply, updated_state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info(:report_metrics, state) do
    if state.config.log_metrics do
      log_metrics_report(state.metrics, state.config)
    end

    if state.config.emit_telemetry do
      emit_aggregate_telemetry(state.metrics)
    end

    # Schedule next report
    schedule_report(state.config.reporting_interval)
    {:noreply, state}
  end

  @impl true
  def handle_info({:telemetry_event, event_name, measurements, metadata}, state) do
    updated_metrics = process_telemetry_event(state.metrics, event_name, measurements, metadata)
    updated_state = %{state | metrics: updated_metrics}
    {:noreply, updated_state}
  end

  # Private helper functions

  defp initialize_metrics do
    %{
      # Throughput metrics
      events_produced: 0,
      events_processed: 0,
      events_consumed: 0,
      batches_processed: 0,

      # Timing metrics
      processing_times: [],
      batch_processing_times: [],
      event_timestamps: [],

      # Error tracking
      processing_errors: 0,
      batch_errors: 0,
      circuit_breaker_trips: 0,

      # Backpressure metrics
      backpressure_events: 0,
      overflow_events: 0,
      circuit_state_changes: %{},

      # Performance metrics
      peak_throughput: 0.0,
      peak_latency: 0.0,
      average_throughput_window: [],
      average_latency_window: [],

      # System metrics
      started_at: System.monotonic_time(:millisecond),
      last_report: System.monotonic_time(:millisecond)
    }
  end

  defp attach_telemetry_handlers do
    Enum.map(@telemetry_events, fn event ->
      handler_id = :"#{__MODULE__}.#{Enum.join(event, "_")}"

      :telemetry.attach(
        handler_id,
        event,
        &__MODULE__.handle_telemetry_event/4,
        %{reporter_pid: self()}
      )

      handler_id
    end)
  end

  @doc false
  def handle_telemetry_event(event_name, measurements, metadata, %{reporter_pid: pid}) do
    send(pid, {:telemetry_event, event_name, measurements, metadata})
  end

  defp process_telemetry_event(
         metrics,
         [:prismatic, :stream_processing, :event, :produced],
         measurements,
         _metadata
       ) do
    metrics
    |> Map.update(:events_produced, 1, &(&1 + Map.get(measurements, :count, 1)))
    |> add_event_timestamp()
  end

  defp process_telemetry_event(
         metrics,
         [:prismatic, :stream_processing, :event, :processed],
         measurements,
         _metadata
       ) do
    processing_time = Map.get(measurements, :duration, 0)

    metrics
    |> Map.update(:events_processed, 1, &(&1 + Map.get(measurements, :count, 1)))
    |> add_processing_time(processing_time)
  end

  defp process_telemetry_event(
         metrics,
         [:prismatic, :stream_processing, :event, :consumed],
         measurements,
         _metadata
       ) do
    metrics
    |> Map.update(:events_consumed, 1, &(&1 + Map.get(measurements, :count, 1)))
  end

  defp process_telemetry_event(
         metrics,
         [:prismatic, :broadway, :batch, :processed],
         measurements,
         _metadata
       ) do
    batch_size = Map.get(measurements, :batch_size, 1)
    processing_time = Map.get(measurements, :processing_time, 0)

    metrics
    |> Map.update(:batches_processed, 1, &(&1 + 1))
    |> Map.update(:events_processed, batch_size, &(&1 + batch_size))
    |> add_batch_processing_time(processing_time)
  end

  defp process_telemetry_event(
         metrics,
         [:prismatic, :backpressure, :circuit, :state_changed],
         _measurements,
         metadata
       ) do
    circuit_state = Map.get(metadata, :new_state, :unknown)

    metrics
    |> Map.update(:circuit_breaker_trips, 1, &(&1 + 1))
    |> update_circuit_state_changes(circuit_state)
  end

  defp process_telemetry_event(metrics, _event_name, _measurements, _metadata) do
    # Unknown event, no processing
    metrics
  end

  defp record_metric(metrics, :throughput, value, _metadata) do
    Map.update(metrics, :average_throughput_window, [value], fn window ->
      # Keep last 100 values
      [value | Enum.take(window, 99)]
    end)
  end

  defp record_metric(metrics, :latency, value, _metadata) do
    metrics
    |> add_processing_time(value)
    |> update_peak_latency(value)
  end

  defp record_metric(metrics, :error, _value, metadata) do
    error_type = Map.get(metadata, :error_type, :processing)

    case error_type do
      :processing -> Map.update(metrics, :processing_errors, 1, &(&1 + 1))
      :batch -> Map.update(metrics, :batch_errors, 1, &(&1 + 1))
      _ -> metrics
    end
  end

  defp add_event_timestamp(metrics) do
    timestamp = System.monotonic_time(:millisecond)

    Map.update(metrics, :event_timestamps, [timestamp], fn timestamps ->
      # Keep last 1000 timestamps
      [timestamp | Enum.take(timestamps, 999)]
    end)
  end

  defp add_processing_time(metrics, processing_time) do
    Map.update(metrics, :processing_times, [processing_time], fn times ->
      # Keep last 100 times
      [processing_time | Enum.take(times, 99)]
    end)
  end

  defp add_batch_processing_time(metrics, processing_time) do
    Map.update(metrics, :batch_processing_times, [processing_time], fn times ->
      # Keep last 50 batch times
      [processing_time | Enum.take(times, 49)]
    end)
  end

  defp update_peak_latency(metrics, latency) do
    Map.update(metrics, :peak_latency, latency, fn current_peak ->
      max(current_peak, latency)
    end)
  end

  defp update_circuit_state_changes(metrics, circuit_state) do
    Map.update(metrics, :circuit_state_changes, %{circuit_state => 1}, fn changes ->
      Map.update(changes, circuit_state, 1, &(&1 + 1))
    end)
  end

  defp calculate_current_throughput(metrics) do
    case metrics.event_timestamps do
      [] ->
        0.0

      [_] ->
        0.0

      timestamps ->
        # Last 60 events
        recent_timestamps = Enum.take(timestamps, 60)

        recent_count = Enum.count(recent_timestamps)

        if recent_count >= 2 do
          time_span = List.first(recent_timestamps) - List.last(recent_timestamps)

          if time_span > 0 do
            # Events per second
            (recent_count - 1) / (time_span / 1000.0)
          else
            0.0
          end
        else
          0.0
        end
    end
  end

  defp calculate_average_latency(metrics) do
    case metrics.processing_times do
      [] -> 0.0
      times -> Enum.sum(times) / Enum.count(times)
    end
  end

  defp calculate_average_throughput(metrics) do
    case metrics.average_throughput_window do
      [] -> 0.0
      values -> Enum.sum(values) / Enum.count(values)
    end
  end

  defp calculate_p95_latency(metrics) do
    case metrics.processing_times do
      [] ->
        0.0

      times ->
        sorted = Enum.sort(times, :desc)
        sorted_count = Enum.count(sorted)
        index = round(sorted_count * 0.05) - 1
        Enum.at(sorted, max(0, index), 0.0)
    end
  end

  defp calculate_p99_latency(metrics) do
    case metrics.processing_times do
      [] ->
        0.0

      times ->
        sorted = Enum.sort(times, :desc)
        sorted_count = Enum.count(sorted)
        index = round(sorted_count * 0.01) - 1
        Enum.at(sorted, max(0, index), 0.0)
    end
  end

  defp calculate_success_rate(metrics) do
    total_processed = metrics.events_processed + metrics.processing_errors

    if total_processed > 0 do
      metrics.events_processed / total_processed * 100
    else
      100.0
    end
  end

  defp generate_comprehensive_report(metrics, _config) do
    current_time = System.monotonic_time(:millisecond)
    uptime_ms = current_time - metrics.started_at
    time_since_last_report = current_time - metrics.last_report

    %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      uptime_ms: uptime_ms,
      report_interval_ms: time_since_last_report,
      throughput: %{
        events_per_second: calculate_current_throughput(metrics),
        peak_throughput: metrics.peak_throughput,
        average_throughput: calculate_average_throughput(metrics)
      },
      latency: %{
        average_ms: calculate_average_latency(metrics),
        peak_ms: metrics.peak_latency,
        p95_ms: calculate_p95_latency(metrics),
        p99_ms: calculate_p99_latency(metrics)
      },
      pipeline: %{
        events_produced: metrics.events_produced,
        events_processed: metrics.events_processed,
        events_consumed: metrics.events_consumed,
        batches_processed: metrics.batches_processed,
        success_rate: calculate_success_rate(metrics)
      },
      errors: %{
        processing_errors: metrics.processing_errors,
        batch_errors: metrics.batch_errors,
        circuit_breaker_trips: metrics.circuit_breaker_trips
      },
      backpressure: %{
        backpressure_events: metrics.backpressure_events,
        overflow_events: metrics.overflow_events,
        circuit_state_changes: metrics.circuit_state_changes
      },
      health: %{
        pipeline_lag: metrics.events_produced - metrics.events_consumed,
        processing_efficiency: calculate_processing_efficiency(metrics),
        system_load: calculate_system_load(metrics)
      }
    }
  end

  defp calculate_processing_efficiency(metrics) do
    if metrics.events_produced > 0 do
      metrics.events_consumed / metrics.events_produced * 100
    else
      100.0
    end
  end

  defp calculate_system_load(metrics) do
    # Simple load calculation based on processing times and throughput
    avg_latency = calculate_average_latency(metrics)
    current_throughput = calculate_current_throughput(metrics)

    # Normalize to 0.0 - 1.0 scale
    # 1000ms = 100% latency load
    latency_factor = min(avg_latency / 1000.0, 1.0)
    # 10k events/sec = 100% throughput load
    throughput_factor = min(current_throughput / 10_000.0, 1.0)

    (latency_factor + throughput_factor) / 2
  end

  defp log_metrics_report(metrics, config) do
    report = generate_comprehensive_report(metrics, config)

    # Only log if there is actual activity to report
    has_activity =
      report.pipeline.events_produced > 0 or
        report.pipeline.events_consumed > 0 or
        report.errors.processing_errors > 0

    if has_activity do
      Logger.info("""
      [TelemetryReporter] Stream Processing Metrics Report
      ================================================
      Throughput: #{report.throughput.events_per_second} events/sec
      Latency: #{Float.round(report.latency.average_ms, 1)}ms avg
      Pipeline: #{report.pipeline.events_produced} produced, #{report.pipeline.events_consumed} consumed
      Success Rate: #{Float.round(report.pipeline.success_rate, 1)}%
      System Load: #{Float.round(report.health.system_load * 100, 1)}%
      """)
    end

    if report.errors.processing_errors > 0 or report.errors.batch_errors > 0 do
      Logger.warning(
        "[TelemetryReporter] Errors detected - Processing: #{report.errors.processing_errors}, Batch: #{report.errors.batch_errors}"
      )
    end
  end

  defp emit_aggregate_telemetry(metrics) do
    current_time = System.monotonic_time(:millisecond)

    # Emit aggregate telemetry for external monitoring
    :telemetry.execute(
      [:prismatic, :stream_processing, :aggregate, :report],
      %{
        throughput: calculate_current_throughput(metrics),
        latency: calculate_average_latency(metrics),
        events_processed: metrics.events_processed,
        success_rate: calculate_success_rate(metrics)
      },
      %{
        timestamp: current_time,
        uptime: current_time - metrics.started_at
      }
    )
  end

  defp schedule_report(interval) do
    Process.send_after(self(), :report_metrics, interval)
  end
end
