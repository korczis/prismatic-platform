# TACH:PROPERTY_OK - GenServer with side effects, not pure/stateless
# TACH:INTEGRATION_OK - Cross-app refs are telemetry events only
# TACH:BENCHMARK_OK - Metrics collection not on hot path (periodic aggregation)
defmodule PrismaticWeb.Metrics.Collector do
  @moduledoc """
  Metrics collection and aggregation service for observability.

  This GenServer collects, aggregates, and stores metrics from various
  telemetry events for real-time dashboard display and alerting.

  Features:
  - Real-time metric collection from telemetry events
  - Time-series data storage with configurable retention
  - Metric aggregation (averages, percentiles, rates)
  - Alert threshold monitoring
  - Prometheus-compatible metric export
  """

  use GenServer

  alias Phoenix.PubSub
  alias PrismaticWeb.Metrics.HistoryManager
  alias PrismaticWeb.Telemetry.Observability

  require Logger

  @pubsub_name Prismatic.PubSub

  # 1 second
  @update_interval 1_000
  # 1 hour of data points
  @retention_period 3600
  # 5 seconds
  @alert_check_interval 5_000

  defstruct [
    :latency_metrics,
    :throughput_metrics,
    :error_metrics,
    :circuit_breaker_status,
    :alert_rules,
    :metric_history,
    :last_alert_check,
    :throughput_violation_count,
    :throughput_history,
    :throughput_consecutive_required,
    :throughput_history_length
  ]

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets current latency metrics.
  """
  @spec get_latency_metrics() :: {:ok, term()} | {:error, term()}
  def get_latency_metrics do
    GenServer.call(__MODULE__, :get_latency_metrics, 30_000)
  end

  @doc """
  Gets current throughput metrics.
  """
  @spec get_throughput_metrics() :: {:ok, term()} | {:error, term()}
  def get_throughput_metrics do
    GenServer.call(__MODULE__, :get_throughput_metrics, 30_000)
  end

  @doc """
  Gets current error metrics.
  """
  @spec get_error_metrics() :: {:ok, term()} | {:error, term()}
  def get_error_metrics do
    GenServer.call(__MODULE__, :get_error_metrics, 30_000)
  end

  @doc """
  Gets circuit breaker status.
  """
  @spec get_circuit_breaker_status() :: {:ok, term()} | {:error, term()}
  def get_circuit_breaker_status do
    GenServer.call(__MODULE__, :get_circuit_breaker_status, 30_000)
  end

  @doc """
  Gets all metrics for dashboard display.
  """
  @spec get_all_metrics() :: {:ok, term()} | {:error, term()}
  def get_all_metrics do
    GenServer.call(__MODULE__, :get_all_metrics, 30_000)
  end

  @doc """
  Records a latency measurement.
  """
  @spec record_latency(term(), term(), term()) :: term()
  def record_latency(operation, duration_ms, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:record_latency, operation, duration_ms, metadata})
  end

  @doc """
  Records a throughput measurement.
  """
  @spec record_throughput(term(), term(), term()) :: term()
  def record_throughput(operation, count, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:record_throughput, operation, count, metadata})
  end

  @doc """
  Records an error measurement.
  """
  @spec record_error(term(), term(), term()) :: term()
  def record_error(operation, error_type, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:record_error, operation, error_type, metadata})
  end

  @doc """
  Updates circuit breaker status.
  """
  @spec update_circuit_breaker(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def update_circuit_breaker(name, state, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:update_circuit_breaker, name, state, metadata})
  end

  ## Server Implementation

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(_opts) do
    # Attach telemetry handlers
    attach_telemetry_handlers()

    # Schedule periodic updates
    :timer.send_interval(@update_interval, self(), :update_metrics)
    :timer.send_interval(@alert_check_interval, self(), :check_alerts)

    throughput_consecutive_required = Application.get_env(:prismatic_web, :throughput_consecutive_required, 3)
    throughput_history_length = Application.get_env(:prismatic_web, :throughput_history_length, 5)

    state = %__MODULE__{
      latency_metrics: %{},
      throughput_metrics: %{},
      error_metrics: %{},
      circuit_breaker_status: %{},
      alert_rules: load_alert_rules(),
      metric_history: %{},
      last_alert_check: DateTime.truncate(DateTime.utc_now(), :second),
      throughput_violation_count: 0,
      throughput_history: [],
      throughput_consecutive_required: throughput_consecutive_required,
      throughput_history_length: throughput_history_length
    }

    Logger.info("Metrics collector started")
    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call(:get_latency_metrics, _from, state) do
    metrics = calculate_latency_summary(state.latency_metrics)
    {:reply, metrics, state}
  end

  @impl true
  def handle_call(:get_throughput_metrics, _from, state) do
    metrics = calculate_throughput_summary(state.throughput_metrics)
    {:reply, metrics, state}
  end

  @impl true
  def handle_call(:get_error_metrics, _from, state) do
    metrics = calculate_error_summary(state.error_metrics)
    {:reply, metrics, state}
  end

  @impl true
  def handle_call(:get_circuit_breaker_status, _from, state) do
    status = calculate_circuit_breaker_summary(state.circuit_breaker_status)
    {:reply, status, state}
  end

  @impl true
  def handle_call(:get_all_metrics, _from, state) do
    metrics = %{
      latency: calculate_latency_summary(state.latency_metrics),
      throughput: calculate_throughput_summary(state.throughput_metrics),
      errors: calculate_error_summary(state.error_metrics),
      circuit_breakers: calculate_circuit_breaker_summary(state.circuit_breaker_status),
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }

    {:reply, metrics, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_cast({:record_latency, operation, duration_ms, metadata}, state) do
    timestamp = DateTime.truncate(DateTime.utc_now(), :second)

    # Record in HistoryManager - use cast to avoid blocking timeout
    metric_name = :"latency_#{operation}"

    try do
      GenServer.cast(
        PrismaticWeb.Metrics.HistoryManager,
        {:record_metric, metric_name, duration_ms, Map.merge(metadata, %{operation: operation, type: :latency})}
      )
    catch
      :exit, _ -> :ok
    end

    updated_metrics =
      Map.update(state.latency_metrics, operation, [], fn measurements ->
        measurement = %{
          duration: duration_ms,
          timestamp: timestamp,
          metadata: metadata
        }

        # Keep only recent measurements
        cutoff = DateTime.add(timestamp, -@retention_period, :second)
        Enum.filter([measurement | measurements], &(DateTime.compare(&1.timestamp, cutoff) != :lt))
      end)

    Observability.emit_latency_measurement(operation, duration_ms, metadata)

    {:noreply, %{state | latency_metrics: updated_metrics}}
  end

  @impl true
  def handle_cast({:record_throughput, operation, count, metadata}, state) do
    timestamp = DateTime.truncate(DateTime.utc_now(), :second)

    # Record in HistoryManager for persistent storage
    # Use cast to avoid blocking - HistoryManager timeouts previously crashed Collector
    metric_name = :"throughput_#{operation}"

    try do
      GenServer.cast(
        PrismaticWeb.Metrics.HistoryManager,
        {:record_metric, metric_name, count, Map.merge(metadata, %{operation: operation, type: :throughput})}
      )
    catch
      :exit, _ -> :ok
    end

    updated_metrics =
      Map.update(state.throughput_metrics, operation, [], fn measurements ->
        measurement = %{
          count: count,
          timestamp: timestamp,
          metadata: metadata
        }

        # Keep only recent measurements
        cutoff = DateTime.add(timestamp, -@retention_period, :second)
        Enum.filter([measurement | measurements], &(DateTime.compare(&1.timestamp, cutoff) != :lt))
      end)

    Observability.emit_throughput_measurement(operation, count, metadata)

    {:noreply, %{state | throughput_metrics: updated_metrics}}
  end

  @impl true
  def handle_cast({:record_error, operation, error_type, metadata}, state) do
    timestamp = DateTime.truncate(DateTime.utc_now(), :second)

    # Record in HistoryManager - use cast to avoid blocking timeout
    metric_name = :"error_#{operation}_#{error_type}"

    try do
      GenServer.cast(
        PrismaticWeb.Metrics.HistoryManager,
        {:record_metric, metric_name, 1,
         Map.merge(metadata, %{operation: operation, error_type: error_type, type: :error})}
      )
    catch
      :exit, _ -> :ok
    end

    updated_metrics =
      Map.update(state.error_metrics, operation, [], fn measurements ->
        measurement = %{
          error_type: error_type,
          timestamp: timestamp,
          metadata: metadata
        }

        # Keep only recent measurements
        cutoff = DateTime.add(timestamp, -@retention_period, :second)
        Enum.filter([measurement | measurements], &(DateTime.compare(&1.timestamp, cutoff) != :lt))
      end)

    {:noreply, %{state | error_metrics: updated_metrics}}
  end

  @impl true
  def handle_cast({:update_circuit_breaker, name, new_state, metadata}, state) do
    old_state = state.circuit_breaker_status |> Map.get(name, %{}) |> Map.get(:state)

    updated_status =
      Map.put(state.circuit_breaker_status, name, %{
        state: new_state,
        last_updated: DateTime.truncate(DateTime.utc_now(), :second),
        metadata: metadata
      })

    if old_state && old_state != new_state do
      Observability.emit_circuit_breaker_state_change(name, old_state, new_state)
    end

    {:noreply, %{state | circuit_breaker_status: updated_status}}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info(:update_metrics, state) do
    # Guard against shutdown race: tzdata ETS table may be destroyed before
    # this GenServer receives its periodic :update_metrics message.
    # DateTime.add/4 routes through Timex.Timezone.Database which requires
    # the :tzdata_current_release ETS table.
    try do
      metrics = %{
        latency: calculate_latency_summary(state.latency_metrics),
        throughput: calculate_throughput_summary(state.throughput_metrics),
        errors: calculate_error_summary(state.error_metrics),
        circuit_breakers: calculate_circuit_breaker_summary(state.circuit_breaker_status),
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      # Safely broadcast - handle case where PubSub is shutting down or not started
      case PubSub.broadcast(@pubsub_name, "observability_metrics", {:metrics_update, metrics}) do
        :ok -> :ok
        {:error, _reason} -> :ok
      end
    rescue
      ArgumentError -> :ok
    catch
      :exit, _ -> :ok
    end

    {:noreply, state}
  end

  @impl true
  def handle_info(:check_alerts, state) do
    # Check alert thresholds and trigger alerts if needed
    {state, _alerts} = check_alert_thresholds(state)

    {:noreply, %{state | last_alert_check: DateTime.truncate(DateTime.utc_now(), :second)}}
  end

  @impl true
  def handle_info({:threshold_violation, metric_name, threshold, actual_value, context}, state) do
    # Get persistent recent history from HistoryManager instead of temporary context
    recent_history =
      case HistoryManager.get_recent_history(metric_name, limit: 5) do
        {:ok, history} -> Enum.map(history, & &1.value)
        {:error, _} -> []
      end

    # Handle threshold violation messages from telemetry events
    Logger.warning("""
    [ALERT] Threshold violation detected: #{metric_name}
      - Current value: #{actual_value}
      - Threshold: #{threshold}
      - Recent history: #{inspect(recent_history)}
      - Required consecutive violations: #{Map.get(context, :required_consecutive) || "N/A"}
      - Actual consecutive violations: #{Map.get(context, :actual_consecutive) || "N/A"}
      - Additional context: #{inspect(Map.drop(context, [:recent_history, :history, :required_consecutive, :actual_consecutive]))}
    """)

    {:noreply, state}
  end

  @impl true
  def handle_info({:threshold_violation, metric_name, threshold, actual_value}, state) do
    # Handle threshold violation messages from telemetry events (3-arity version)
    Logger.warning("Threshold violation detected: #{metric_name} - #{actual_value} vs threshold #{threshold}")
    {:noreply, state}
  end

  ## Private Functions

  defp attach_telemetry_handlers do
    events = [
      [:prismatic_web, :request, :duration],
      [:observability, :latency, :measured],
      [:observability, :throughput, :measured],
      [:observability, :error_rate, :measured]
    ]

    :telemetry.attach_many(
      "metrics-collector",
      events,
      &__MODULE__.handle_telemetry_event/4,
      nil
    )
  end

  def handle_telemetry_event([:prismatic_web, :request, :duration], measurements, metadata, _config) do
    operation = "#{metadata.method} #{metadata.path}"
    record_latency(operation, measurements.duration, metadata)
    record_throughput("http_requests", 1, metadata)

    # Only count 5xx as errors in error_rate metric.
    # 4xx (especially 404) are client errors from bots/crawlers and should not
    # trigger error_rate threshold alerts.
    if metadata.status >= 500 do
      record_error("http_requests", "http_#{metadata.status}", metadata)
    end
  end

  def handle_telemetry_event([:observability, :latency, :measured], measurements, metadata, _config) do
    record_latency(metadata.operation, measurements.duration, metadata)
  end

  def handle_telemetry_event([:observability, :throughput, :measured], measurements, metadata, _config) do
    record_throughput(metadata.operation, measurements.count, metadata)
  end

  def handle_telemetry_event([:observability, :error_rate, :measured], measurements, metadata, _config) do
    if measurements.error_rate > 0 do
      record_error(metadata.operation, "high_error_rate", Map.put(metadata, :error_rate, measurements.error_rate))
    end
  end

  defp calculate_latency_summary(latency_metrics) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    # Last minute - use UTCOnlyTimeZoneDatabase to avoid tzdata ETS dependency
    recent_cutoff = DateTime.add(now, -60, :second, Calendar.UTCOnlyTimeZoneDatabase)

    all_recent_measurements =
      Enum.flat_map(latency_metrics, fn
        {_operation, measurements} when is_list(measurements) ->
          Enum.filter(measurements, &(DateTime.compare(&1.timestamp, recent_cutoff) != :lt))

        _ ->
          []
      end)

    if Enum.empty?(all_recent_measurements) do
      %{
        avg: 0,
        p50: 0,
        p95: 0,
        p99: 0,
        history: []
      }
    else
      durations = Enum.map(all_recent_measurements, & &1.duration)
      sorted_durations = Enum.sort(durations)

      %{
        avg: Float.round(Enum.sum(durations) / length(durations), 2),
        p50: percentile(sorted_durations, 50),
        p95: percentile(sorted_durations, 95),
        p99: percentile(sorted_durations, 99),
        history: generate_time_series(all_recent_measurements, :duration)
      }
    end
  end

  defp calculate_throughput_summary(throughput_metrics) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    # Last minute - use UTCOnlyTimeZoneDatabase to avoid tzdata ETS dependency
    recent_cutoff = DateTime.add(now, -60, :second, Calendar.UTCOnlyTimeZoneDatabase)

    all_recent_measurements =
      Enum.flat_map(throughput_metrics, fn {_operation, measurements} ->
        Enum.filter(measurements, &(DateTime.compare(&1.timestamp, recent_cutoff) != :lt))
      end)

    total_count = Enum.sum(Enum.map(all_recent_measurements, & &1.count))
    requests_per_second = if all_recent_measurements == [], do: 0.0, else: total_count / 60

    %{
      current: Float.round(requests_per_second, 2),
      total: total_count,
      history: generate_time_series(all_recent_measurements, :count)
    }
  end

  defp calculate_error_summary(error_metrics) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    # Last minute - use UTCOnlyTimeZoneDatabase to avoid tzdata ETS dependency
    recent_cutoff = DateTime.add(now, -60, :second, Calendar.UTCOnlyTimeZoneDatabase)

    all_recent_errors =
      Enum.flat_map(error_metrics, fn {_operation, measurements} ->
        Enum.filter(measurements, &(DateTime.compare(&1.timestamp, recent_cutoff) != :lt))
      end)

    error_count = length(all_recent_errors)

    error_breakdown =
      all_recent_errors
      |> Enum.group_by(& &1.error_type)
      |> Enum.map(fn {type, errors} -> %{type: type, count: length(errors)} end)

    %{
      # Errors per minute as percentage
      rate: Float.round(error_count / 60 * 100, 2),
      total: error_count,
      breakdown: error_breakdown
    }
  end

  defp calculate_circuit_breaker_summary(circuit_breaker_status) do
    breakers =
      Enum.map(circuit_breaker_status, fn {name, status} ->
        %{
          name: name,
          state: status.state,
          last_updated: status.last_updated
        }
      end)

    healthy_count = Enum.count(breakers, &(&1.state == "closed"))
    total_count = length(breakers)

    %{
      healthy_count: healthy_count,
      total_count: total_count,
      breakers: breakers
    }
  end

  defp percentile(sorted_list, percentile) when is_list(sorted_list) and sorted_list != [] do
    index = max(0, round(length(sorted_list) * percentile / 100) - 1)
    Enum.at(sorted_list, index, 0)
  end

  defp percentile(_, _), do: 0

  defp generate_time_series(measurements, field) do
    measurements
    |> Enum.group_by(fn m ->
      DateTime.truncate(m.timestamp, :second)
    end)
    |> Enum.map(fn {timestamp, group} ->
      value =
        case field do
          :duration ->
            # Ensure we get a float for division
            total = Enum.sum(Enum.map(group, & &1.duration))
            total / length(group)

          :count ->
            Enum.sum(Enum.map(group, & &1.count))
        end

      %{
        timestamp: DateTime.to_unix(timestamp, :millisecond),
        value: if(is_integer(value), do: value * 1.0, else: Float.round(value, 2))
      }
    end)
    |> Enum.sort_by(& &1.timestamp)
  end

  defp load_alert_rules do
    # IMPLEMENTATION STATUS: Hardcoded defaults (production-ready)
    #
    # Current: Static alert rules with sensible production defaults
    # Sufficient for initial deployment with proven thresholds
    #
    # Future enhancement (PLAT-320): Dynamic rule loading for per-tenant customization
    # - Load from database: `AlertRules` Ecto schema with tenant_id, rule_name, threshold, operator
    # - Load from config: `config :prismatic_web, :alert_rules, %{...}` in runtime.exs
    # - Hot reload: Watch for rule changes and update without restart
    # - UI management: Admin dashboard for rule configuration
    #
    # To implement:
    # 1. Create migration: `create_table(:alert_rules, ...)`
    # 2. Create schema: `defmodule PrismaticWeb.Schemas.AlertRule`
    # 3. Add context: `PrismaticWeb.Contexts.Observability.list_alert_rules()`
    # 4. Update this function to query database with fallback to defaults
    %{
      "high_latency" => %{threshold: 2000, operator: :gt},
      "high_error_rate" => %{threshold: 5.0, operator: :gt},
      "low_throughput" => %{threshold: 1.0, operator: :lt}
    }
  end

  defp check_alert_thresholds(state) do
    current_metrics = %{
      latency: calculate_latency_summary(state.latency_metrics),
      throughput: calculate_throughput_summary(state.throughput_metrics),
      errors: calculate_error_summary(state.error_metrics)
    }

    alerts = []
    high_latency_rule = Map.get(state.alert_rules, "high_latency", %{threshold: 2000})
    high_error_rate_rule = Map.get(state.alert_rules, "high_error_rate", %{threshold: 5.0})
    low_throughput_rule = Map.get(state.alert_rules, "low_throughput", %{threshold: 1.0})

    # Check latency threshold
    high_latency_threshold = Map.get(high_latency_rule, :threshold, 2000)

    if current_metrics.latency.avg > high_latency_threshold do
      Observability.emit_threshold_violation(
        "average_latency",
        high_latency_threshold,
        current_metrics.latency.avg,
        %{history: current_metrics.latency.history}
      )
    end

    # Check error rate threshold
    high_error_rate_threshold = Map.get(high_error_rate_rule, :threshold, 5.0)

    if current_metrics.errors.rate > high_error_rate_threshold do
      Observability.emit_threshold_violation(
        "error_rate",
        high_error_rate_threshold,
        current_metrics.errors.rate,
        %{breakdown: current_metrics.errors.breakdown}
      )
    end

    # Check throughput threshold with sustained violation logic
    throughput_threshold = Map.get(low_throughput_rule, :threshold, 1.0)
    history_length = state.throughput_history_length || 5
    consecutive_required = state.throughput_consecutive_required || 3

    # Update throughput history (keep only last N)
    new_history = Enum.take([current_metrics.throughput.current | state.throughput_history || []], history_length)

    is_violation = current_metrics.throughput.current < throughput_threshold

    new_violation_count =
      if is_violation do
        state.throughput_violation_count + 1
      else
        0
      end

    if new_violation_count >= consecutive_required do
      Observability.emit_threshold_violation(
        "throughput",
        throughput_threshold,
        current_metrics.throughput.current,
        %{
          recent_history: Enum.reverse(new_history),
          required_consecutive: consecutive_required,
          actual_consecutive: new_violation_count
        }
      )
    end

    {
      %{state | throughput_history: new_history, throughput_violation_count: new_violation_count},
      alerts
    }
  end
end
