defmodule Prismatic.VisitorIntelligence.Broadway.TelemetryReporter do
  @moduledoc """
  Broadway Telemetry Reporter for Visitor Intelligence Pipeline.

  Implements a GenStage consumer that collects, aggregates, and reports
  telemetry from the Broadway pipeline processing.

  ## Features

  - Real-time metrics aggregation
  - Sliding window statistics (1min, 5min, 15min)
  - Percentile calculations (p50, p95, p99)
  - Error rate tracking and alerting
  - Throughput measurement
  - Custom metric emission to external systems
  - Dashboard-ready data structures

  ## Architecture

  ```
  EventProcessor → Batcher → TelemetryReporter (this module)
                                    ↓
                            Aggregation
                            Statistics
                            Reporting
                            Alerting
  ```
  """

  use GenStage
  require Logger

  alias Prismatic.VisitorIntelligence.Telemetry

  @flush_interval 10_000
  @window_1min 60
  @window_5min 300
  @window_15min 900

  @type metric_window :: %{
          count: non_neg_integer(),
          sum: number(),
          min: number() | nil,
          max: number() | nil,
          values: list(number())
        }

  @type reporter_state :: %{
          metrics: %{
            processing_time: %{
              window_1min: metric_window(),
              window_5min: metric_window(),
              window_15min: metric_window()
            },
            throughput: %{
              events_per_second: float(),
              batches_per_minute: non_neg_integer()
            },
            errors: %{
              total: non_neg_integer(),
              rate: float(),
              by_type: %{atom() => non_neg_integer()}
            },
            intent_distribution: %{atom() => non_neg_integer()}
          },
          samples: %{
            processing_times: :queue.queue(),
            batch_sizes: :queue.queue()
          },
          last_flush: DateTime.t(),
          config: map()
        }

  # ============================================================================
  # GenStage Consumer Callbacks
  # ============================================================================

  @doc """
  Starts the TelemetryReporter as a GenStage consumer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenStage.start_link(__MODULE__, opts, name: name)
  end

  @impl true
  def init(opts) do
    Logger.info("[TelemetryReporter] Starting telemetry reporter")

    state = %{
      metrics: initialize_metrics(),
      samples: %{
        processing_times: :queue.new(),
        batch_sizes: :queue.new()
      },
      last_flush: DateTime.utc_now() |> DateTime.truncate(:second),
      config: %{
        flush_interval: Keyword.get(opts, :flush_interval, @flush_interval),
        enable_percentiles: Keyword.get(opts, :enable_percentiles, true),
        enable_alerting: Keyword.get(opts, :enable_alerting, true),
        error_rate_threshold: Keyword.get(opts, :error_rate_threshold, 0.05),
        subscribe_to: Keyword.get(opts, :subscribe_to, [])
      }
    }

    # Schedule periodic flush
    schedule_flush(state.config.flush_interval)

    {:consumer, state, subscribe_to: state.config.subscribe_to}
  end

  @impl true
  def handle_events(events, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    # Process batch of events
    new_state = process_event_batch(events, state)

    processing_time = System.monotonic_time(:microsecond) - start_time

    # Record batch metrics
    new_state = record_batch_metrics(new_state, Enum.count(events), processing_time)

    {:noreply, [], new_state}
  end

  @impl true
  def handle_info(:flush, state) do
    new_state = flush_metrics(state)
    schedule_flush(state.config.flush_interval)
    {:noreply, [], new_state}
  end

  @impl true
  def handle_info(_msg, state), do: {:noreply, [], state}

  @impl true
  def handle_call(:get_metrics, _from, state) do
    metrics = compute_final_metrics(state)
    {:reply, {:ok, metrics}, [], state}
  end

  @impl true
  def handle_call(:get_dashboard_data, _from, state) do
    dashboard = generate_dashboard_data(state)
    {:reply, {:ok, dashboard}, [], state}
  end

  @impl true
  def handle_call(:reset_metrics, _from, state) do
    new_state = %{state | metrics: initialize_metrics()}
    {:reply, :ok, [], new_state}
  end

  # ============================================================================
  # Event Processing
  # ============================================================================

  @spec process_event_batch(list(map()), reporter_state()) :: reporter_state()
  defp process_event_batch(events, state) do
    Enum.reduce(events, state, fn event, acc ->
      acc
      |> record_event_metrics(event)
      |> record_intent_metrics(event)
      |> record_error_metrics(event)
    end)
  end

  @spec record_event_metrics(reporter_state(), map()) :: reporter_state()
  defp record_event_metrics(state, event) do
    processing_time = extract_processing_time(event)

    if processing_time do
      update_processing_time_windows(state, processing_time)
    else
      state
    end
  end

  @spec record_intent_metrics(reporter_state(), map()) :: reporter_state()
  defp record_intent_metrics(state, event) do
    case get_in(event, [:intent_analysis, :primary_intent]) do
      nil ->
        state

      intent when is_atom(intent) ->
        new_distribution =
          Map.update(state.metrics.intent_distribution, intent, 1, &(&1 + 1))

        put_in(state, [:metrics, :intent_distribution], new_distribution)

      _ ->
        state
    end
  end

  @spec record_error_metrics(reporter_state(), map()) :: reporter_state()
  defp record_error_metrics(state, event) do
    case Map.get(event, :error) do
      nil ->
        state

      error ->
        error_type = categorize_error(error)

        new_errors = %{
          state.metrics.errors
          | total: state.metrics.errors.total + 1,
            by_type: Map.update(state.metrics.errors.by_type, error_type, 1, &(&1 + 1))
        }

        put_in(state, [:metrics, :errors], new_errors)
    end
  end

  @spec record_batch_metrics(reporter_state(), non_neg_integer(), non_neg_integer()) ::
          reporter_state()
  defp record_batch_metrics(state, batch_size, processing_time_us) do
    # Record processing time sample
    new_processing_times =
      add_sample(state.samples.processing_times, processing_time_us, 1000)

    new_batch_sizes = add_sample(state.samples.batch_sizes, batch_size, 100)

    # Update throughput
    new_throughput = update_throughput(state.metrics.throughput, batch_size)

    state
    |> put_in([:samples, :processing_times], new_processing_times)
    |> put_in([:samples, :batch_sizes], new_batch_sizes)
    |> put_in([:metrics, :throughput], new_throughput)
  end

  # ============================================================================
  # Metric Windows
  # ============================================================================

  @spec update_processing_time_windows(reporter_state(), number()) :: reporter_state()
  defp update_processing_time_windows(state, value) do
    state
    |> update_window([:metrics, :processing_time, :window_1min], value)
    |> update_window([:metrics, :processing_time, :window_5min], value)
    |> update_window([:metrics, :processing_time, :window_15min], value)
  end

  @spec update_window(reporter_state(), list(atom()), number()) :: reporter_state()
  defp update_window(state, path, value) do
    window = get_in(state, path)

    updated_window = %{
      window
      | count: window.count + 1,
        sum: window.sum + value,
        min: min_value(window.min, value),
        max: max_value(window.max, value),
        values: [value | Enum.take(window.values, 999)]
    }

    put_in(state, path, updated_window)
  end

  @spec min_value(number() | nil, number()) :: number()
  defp min_value(nil, value), do: value
  defp min_value(current, value), do: min(current, value)

  @spec max_value(number() | nil, number()) :: number()
  defp max_value(nil, value), do: value
  defp max_value(current, value), do: max(current, value)

  # ============================================================================
  # Flush and Reporting
  # ============================================================================

  @spec flush_metrics(reporter_state()) :: reporter_state()
  defp flush_metrics(state) do
    metrics = compute_final_metrics(state)

    # Emit to telemetry
    Telemetry.emit_event(:pipeline_metrics, metrics)

    # Check for alerting conditions
    if state.config.enable_alerting do
      check_alerting_conditions(metrics, state.config)
    end

    # Rotate windows
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    state
    |> rotate_windows_if_needed(now)
    |> Map.put(:last_flush, now)
  end

  @spec rotate_windows_if_needed(reporter_state(), DateTime.t()) :: reporter_state()
  defp rotate_windows_if_needed(state, now) do
    diff = DateTime.diff(now, state.last_flush, :second)

    state
    |> maybe_rotate_window(:window_1min, diff, @window_1min)
    |> maybe_rotate_window(:window_5min, diff, @window_5min)
    |> maybe_rotate_window(:window_15min, diff, @window_15min)
  end

  @spec maybe_rotate_window(reporter_state(), atom(), integer(), integer()) :: reporter_state()
  defp maybe_rotate_window(state, window_key, diff, window_size) do
    if diff >= window_size do
      put_in(state, [:metrics, :processing_time, window_key], initialize_window())
    else
      state
    end
  end

  @spec schedule_flush(non_neg_integer()) :: reference()
  defp schedule_flush(interval) do
    Process.send_after(self(), :flush, interval)
  end

  # ============================================================================
  # Metric Computation
  # ============================================================================

  @spec compute_final_metrics(reporter_state()) :: map()
  defp compute_final_metrics(state) do
    processing_times = :queue.to_list(state.samples.processing_times)
    batch_sizes = :queue.to_list(state.samples.batch_sizes)

    %{
      processing_time: %{
        windows: compute_window_stats(state.metrics.processing_time),
        percentiles:
          if(state.config.enable_percentiles,
            do: compute_percentiles(processing_times),
            else: %{}
          )
      },
      throughput: %{
        events_per_second: state.metrics.throughput.events_per_second,
        batches_per_minute: state.metrics.throughput.batches_per_minute,
        avg_batch_size: compute_average(batch_sizes)
      },
      errors: %{
        total: state.metrics.errors.total,
        rate: compute_error_rate(state),
        by_type: state.metrics.errors.by_type
      },
      intent_distribution: state.metrics.intent_distribution,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @spec compute_window_stats(map()) :: map()
  defp compute_window_stats(windows) do
    Map.new(windows, fn {key, window} ->
      {key,
       %{
         count: window.count,
         avg: if(window.count > 0, do: window.sum / window.count, else: 0.0),
         min: window.min || 0,
         max: window.max || 0
       }}
    end)
  end

  @spec compute_percentiles(list(number())) :: map()
  defp compute_percentiles([]), do: %{p50: 0, p95: 0, p99: 0}

  defp compute_percentiles(values) do
    sorted = Enum.sort(values)
    len = Enum.count(sorted)

    %{
      p50: percentile_at(sorted, len, 0.50),
      p95: percentile_at(sorted, len, 0.95),
      p99: percentile_at(sorted, len, 0.99)
    }
  end

  @spec percentile_at(list(number()), non_neg_integer(), float()) :: number()
  defp percentile_at(sorted, len, p) do
    index = round(len * p) - 1
    index = max(0, min(index, len - 1))
    Enum.at(sorted, index, 0)
  end

  @spec compute_average(list(number())) :: float()
  defp compute_average([]), do: 0.0

  defp compute_average(values) do
    Enum.sum(values) / Enum.count(values)
  end

  @spec compute_error_rate(reporter_state()) :: float()
  defp compute_error_rate(state) do
    total_events = state.metrics.processing_time.window_1min.count
    total_errors = state.metrics.errors.total

    if total_events > 0 do
      total_errors / total_events
    else
      0.0
    end
  end

  # ============================================================================
  # Dashboard Data
  # ============================================================================

  @spec generate_dashboard_data(reporter_state()) :: map()
  defp generate_dashboard_data(state) do
    metrics = compute_final_metrics(state)

    %{
      summary: %{
        status: determine_health_status(metrics),
        uptime: DateTime.diff(DateTime.utc_now(), state.last_flush, :second),
        last_update: DateTime.utc_now()
      },
      charts: %{
        throughput_trend: extract_throughput_trend(state),
        error_rate_trend: extract_error_trend(state),
        latency_distribution: extract_latency_distribution(state),
        intent_pie_chart: state.metrics.intent_distribution
      },
      alerts: check_alert_conditions(metrics, state.config),
      raw_metrics: metrics
    }
  end

  @spec determine_health_status(map()) :: :healthy | :degraded | :critical
  defp determine_health_status(metrics) do
    cond do
      metrics.errors.rate > 0.1 -> :critical
      metrics.errors.rate > 0.05 -> :degraded
      metrics.throughput.events_per_second < 1 -> :degraded
      true -> :healthy
    end
  end

  @spec extract_throughput_trend(reporter_state()) :: list(map())
  defp extract_throughput_trend(_state) do
    # Placeholder for historical trend data
    []
  end

  @spec extract_error_trend(reporter_state()) :: list(map())
  defp extract_error_trend(_state) do
    # Placeholder for historical error trend
    []
  end

  @spec extract_latency_distribution(reporter_state()) :: map()
  defp extract_latency_distribution(state) do
    values = :queue.to_list(state.samples.processing_times)

    if Enum.empty?(values) do
      %{}
    else
      %{
        "0-10ms" => Enum.count(values, &(&1 < 10_000)),
        "10-50ms" => Enum.count(values, &(&1 >= 10_000 and &1 < 50_000)),
        "50-100ms" => Enum.count(values, &(&1 >= 50_000 and &1 < 100_000)),
        "100-500ms" => Enum.count(values, &(&1 >= 100_000 and &1 < 500_000)),
        ">500ms" => Enum.count(values, &(&1 >= 500_000))
      }
    end
  end

  # ============================================================================
  # Alerting
  # ============================================================================

  @spec check_alerting_conditions(map(), map()) :: :ok
  defp check_alerting_conditions(metrics, config) do
    if metrics.errors.rate > config.error_rate_threshold do
      Logger.warning(
        "[TelemetryReporter] ALERT: Error rate #{Float.round(metrics.errors.rate * 100, 2)}% exceeds threshold"
      )

      Telemetry.emit_event(:pipeline_alert, %{
        type: :high_error_rate,
        value: metrics.errors.rate,
        threshold: config.error_rate_threshold
      })
    end

    :ok
  end

  @spec check_alert_conditions(map(), map()) :: list(map())
  defp check_alert_conditions(metrics, config) do
    alerts = []

    alerts =
      if metrics.errors.rate > config.error_rate_threshold do
        [
          %{
            type: :error_rate,
            severity: :warning,
            message: "Error rate #{Float.round(metrics.errors.rate * 100, 2)}% exceeds threshold"
          }
          | alerts
        ]
      else
        alerts
      end

    alerts =
      if metrics.throughput.events_per_second < 1 do
        [
          %{
            type: :low_throughput,
            severity: :info,
            message: "Throughput is below 1 event/second"
          }
          | alerts
        ]
      else
        alerts
      end

    alerts
  end

  # ============================================================================
  # Utilities
  # ============================================================================

  @spec initialize_metrics() :: map()
  defp initialize_metrics do
    %{
      processing_time: %{
        window_1min: initialize_window(),
        window_5min: initialize_window(),
        window_15min: initialize_window()
      },
      throughput: %{
        events_per_second: 0.0,
        batches_per_minute: 0
      },
      errors: %{
        total: 0,
        rate: 0.0,
        by_type: %{}
      },
      intent_distribution: %{}
    }
  end

  @spec initialize_window() :: metric_window()
  defp initialize_window do
    %{
      count: 0,
      sum: 0.0,
      min: nil,
      max: nil,
      values: []
    }
  end

  @spec add_sample(:queue.queue(), any(), non_neg_integer()) :: :queue.queue()
  defp add_sample(queue, value, max_size) do
    queue = :queue.in(value, queue)

    if :queue.len(queue) > max_size do
      {_, new_queue} = :queue.out(queue)
      new_queue
    else
      queue
    end
  end

  @spec update_throughput(map(), non_neg_integer()) :: map()
  defp update_throughput(throughput, batch_size) do
    # Simple exponential moving average
    alpha = 0.1
    new_eps = alpha * batch_size + (1 - alpha) * throughput.events_per_second

    %{
      throughput
      | events_per_second: new_eps,
        batches_per_minute: throughput.batches_per_minute + 1
    }
  end

  @spec extract_processing_time(map()) :: number() | nil
  defp extract_processing_time(event) do
    case Map.get(event, :processed_at) do
      nil ->
        nil

      processed_at ->
        case Map.get(event, :event, %{}) |> Map.get(:timestamp) do
          nil -> nil
          ts -> DateTime.diff(processed_at, ts, :microsecond)
        end
    end
  end

  @spec categorize_error(any()) :: atom()
  defp categorize_error(error) do
    case error do
      {:validation_error, _} -> :validation
      {:processing_error, _} -> :processing
      {:timeout, _} -> :timeout
      {:network_error, _} -> :network
      _ -> :unknown
    end
  end

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Returns current aggregated metrics.
  """
  @spec get_metrics(atom()) :: {:ok, map()} | {:error, term()}
  def get_metrics(name \\ __MODULE__) do
    GenStage.call(name, :get_metrics)
  end

  @doc """
  Returns dashboard-ready data.
  """
  @spec get_dashboard_data(atom()) :: {:ok, map()} | {:error, term()}
  def get_dashboard_data(name \\ __MODULE__) do
    GenStage.call(name, :get_dashboard_data)
  end

  @doc """
  Resets all metrics.
  """
  @spec reset_metrics(atom()) :: :ok
  def reset_metrics(name \\ __MODULE__) do
    GenStage.call(name, :reset_metrics)
  end
end
