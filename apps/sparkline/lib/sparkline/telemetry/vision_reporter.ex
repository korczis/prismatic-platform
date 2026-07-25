defmodule Sparkline.Telemetry.VisionReporter do
  @moduledoc """
  Telemetry reporter for vision processing metrics.

  Tracks performance, error rates, and resource usage for the vision pipeline.
  """

  use GenServer
  require Logger

  @metrics_table :vision_metrics
  @reporting_interval :timer.seconds(60)

  defmodule Metrics do
    @moduledoc false
    defstruct [
      :total_requests,
      :successful_requests,
      :failed_requests,
      :preflight_validations,
      :preflight_failures,
      :processing_times,
      :memory_usage,
      :error_types,
      :rollback_triggered,
      :last_reset
    ]

    def new do
      %__MODULE__{
        total_requests: 0,
        successful_requests: 0,
        failed_requests: 0,
        preflight_validations: 0,
        preflight_failures: 0,
        processing_times: [],
        memory_usage: [],
        error_types: %{},
        rollback_triggered: false,
        last_reset: DateTime.utc_now()
      }
    end
  end

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get current metrics snapshot.
  """
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 15_000)
  end

  @doc """
  Check if system should trigger rollback based on error thresholds.
  """
  def should_rollback? do
    GenServer.call(__MODULE__, :check_rollback, 15_000)
  end

  @doc """
  Reset metrics (useful for testing or after deployments).
  """
  def reset_metrics do
    GenServer.cast(__MODULE__, :reset_metrics)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS table for fast metric updates
    :ets.new(@metrics_table, [:set, :public, :named_table])
    :ets.insert(@metrics_table, {:current, Metrics.new()})

    # Attach telemetry handlers
    attach_telemetry_handlers()

    # Schedule periodic reporting
    schedule_report()

    {:ok, %{}}
  end

  @impl true
  def handle_cast({:update_metric, key, updater}, state) do
    try do
      [{:current, metrics}] = :ets.lookup(@metrics_table, :current)
      updated = Map.update!(metrics, key, updater)
      :ets.insert(@metrics_table, {:current, updated})
      # ArgumentError: ets badarg if table is gone; MatchError: lookup
      # returns [] if key was deleted concurrently; KeyError: bad struct field.
    rescue
      _e in [ArgumentError, MatchError, KeyError] -> :ok
    end

    {:noreply, state}
  end

  def handle_cast(:reset_metrics, state) do
    :ets.insert(@metrics_table, {:current, Metrics.new()})
    Logger.info("Vision metrics reset")
    {:noreply, state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    # Gracefully handle missing or corrupted ETS table
    metrics =
      case :ets.lookup(@metrics_table, :current) do
        [{:current, nil}] ->
          Metrics.new()

        [{:current, metrics}] when is_struct(metrics, Metrics) ->
          metrics

        [] ->
          new_metrics = Metrics.new()
          :ets.insert(@metrics_table, {:current, new_metrics})
          new_metrics

        _ ->
          Metrics.new()
      end

    snapshot = %{
      total_requests: metrics.total_requests || 0,
      successful_requests: metrics.successful_requests || 0,
      failed_requests: metrics.failed_requests || 0,
      success_rate: calculate_success_rate(metrics),
      error_rate: calculate_error_rate(metrics),
      preflight_success_rate: calculate_preflight_success_rate(metrics),
      avg_processing_time: calculate_avg_time(metrics.processing_times || []),
      p95_processing_time: calculate_percentile(metrics.processing_times || [], 0.95),
      p99_processing_time: calculate_percentile(metrics.processing_times || [], 0.99),
      avg_memory_mb: calculate_avg_memory(metrics.memory_usage || []),
      error_breakdown: metrics.error_types || %{},
      uptime_seconds:
        if(metrics.last_reset, do: DateTime.diff(DateTime.utc_now(), metrics.last_reset), else: 0)
    }

    {:reply, snapshot, state}
    # ArgumentError: :ets.lookup/insert badarg if @metrics_table died/is missing.
  rescue
    error in ArgumentError ->
      Logger.error("Error getting metrics: #{inspect(error)}")

      default_snapshot = %{
        total_requests: 0,
        successful_requests: 0,
        failed_requests: 0,
        success_rate: 0.0,
        error_rate: 0.0,
        preflight_success_rate: 0.0,
        avg_processing_time: 0,
        p95_processing_time: 0,
        p99_processing_time: 0,
        avg_memory_mb: 0,
        error_breakdown: %{},
        uptime_seconds: 0
      }

      {:reply, default_snapshot, state}
  end

  @impl true
  def handle_call(:check_rollback, _from, state) do
    # Safely get metrics with fallback
    metrics =
      case :ets.lookup(@metrics_table, :current) do
        [{:current, m}] when is_struct(m, Metrics) -> m
        _ -> Metrics.new()
      end

    # Rollback thresholds with nil-safe access
    error_rate = calculate_error_rate(metrics)
    preflight_failure_rate = calculate_preflight_failure_rate(metrics)
    total_requests = metrics.total_requests || 0
    preflight_validations = metrics.preflight_validations || 0
    error_types = metrics.error_types || %{}

    should_rollback =
      cond do
        # More than 50% errors in last minute
        error_rate > 0.5 and total_requests > 10 ->
          Logger.error("Rollback triggered: Error rate #{error_rate * 100}% exceeds threshold")
          true

        # More than 75% preflight failures
        preflight_failure_rate > 0.75 and preflight_validations > 10 ->
          Logger.error(
            "Rollback triggered: Preflight failure rate #{preflight_failure_rate * 100}% exceeds threshold"
          )

          true

        # Specific critical errors
        Map.get(error_types, :out_of_memory, 0) > 5 ->
          Logger.error("Rollback triggered: Multiple OOM errors detected")
          true

        true ->
          false
      end

    if should_rollback and not metrics.rollback_triggered do
      trigger_rollback(metrics)
    end

    {:reply, should_rollback, state}
    # ArgumentError: :ets.lookup badarg if @metrics_table died/is missing.
  rescue
    error in ArgumentError ->
      Logger.error("Error checking rollback: #{inspect(error)}")
      {:reply, false, state}
  end

  @impl true
  def handle_info(:report_metrics, state) do
    # Gracefully handle missing or corrupted ETS table
    metrics =
      case :ets.lookup(@metrics_table, :current) do
        [{:current, nil}] ->
          Logger.warning("Metrics data is nil, using default")
          Metrics.new()

        [{:current, metrics}] when is_struct(metrics, Metrics) ->
          metrics

        [] ->
          Logger.warning("No metrics found in ETS table, initializing")
          new_metrics = Metrics.new()
          :ets.insert(@metrics_table, {:current, new_metrics})
          new_metrics

        _ ->
          Logger.error("Corrupted metrics data, resetting")
          new_metrics = Metrics.new()
          :ets.insert(@metrics_table, {:current, new_metrics})
          new_metrics
      end

    # Log metrics summary with nil-safe calculations
    Logger.debug("""
    Vision Processing Metrics:
      Total requests: #{metrics.total_requests || 0}
      Success rate: #{format_percentage(calculate_success_rate(metrics))}
      Error rate: #{format_percentage(calculate_error_rate(metrics))}
      Avg processing time: #{format_time(calculate_avg_time(metrics.processing_times || []))}
      P95 processing time: #{format_time(calculate_percentile(metrics.processing_times || [], 0.95))}
    """)

    # Send to external monitoring service (e.g., DataDog, New Relic)
    send_to_monitoring_service(metrics)

    # Check for anomalies
    detect_anomalies(metrics)

    # Schedule next report
    schedule_report()

    {:noreply, state}
    # ArgumentError: :ets.lookup badarg if @metrics_table died/is missing.
  rescue
    error in ArgumentError ->
      Logger.error("Error in report_metrics: #{inspect(error)}")
      schedule_report()
      {:noreply, state}
  end

  ## Telemetry Handlers

  defp attach_telemetry_handlers do
    events = [
      # Vision processing events
      [:sparkline, :vision, :process, :start],
      [:sparkline, :vision, :process, :stop],
      [:sparkline, :vision, :process, :exception],

      # Preflight events
      [:sparkline, :vision, :preflight, :start],
      [:sparkline, :vision, :preflight, :stop],
      [:sparkline, :vision, :preflight, :exception],

      # Feature flag events
      [:sparkline, :feature_flag, :checked],
      [:sparkline, :feature_flag, :updated],

      # System events
      [:vm, :memory],
      [:sparkline, :vision, :error]
    ]

    Enum.each(events, fn event ->
      :telemetry.attach(
        "vision-reporter-#{inspect(event)}",
        event,
        &__MODULE__.handle_event/4,
        nil
      )
    end)
  end

  def handle_event([:sparkline, :vision, :process, :start], _measurements, _metadata, _config) do
    update_metric(:total_requests, &(&1 + 1))
  end

  def handle_event([:sparkline, :vision, :process, :stop], measurements, _metadata, _config) do
    update_metric(:successful_requests, &(&1 + 1))

    if duration = Map.get(measurements, :duration) do
      duration_ms = System.convert_time_unit(duration, :native, :millisecond)
      update_metric(:processing_times, &([duration_ms | &1] |> Enum.take(1000)))
    end
  end

  def handle_event([:sparkline, :vision, :process, :exception], _measurements, metadata, _config) do
    update_metric(:failed_requests, &(&1 + 1))

    error_type = classify_error(Map.get(metadata, :kind), Map.get(metadata, :reason))
    update_metric(:error_types, &Map.update(&1, error_type, 1, fn count -> count + 1 end))
  end

  def handle_event([:sparkline, :vision, :preflight, :start], _measurements, _metadata, _config) do
    update_metric(:preflight_validations, &(&1 + 1))
  end

  def handle_event(
        [:sparkline, :vision, :preflight, :exception],
        _measurements,
        _metadata,
        _config
      ) do
    update_metric(:preflight_failures, &(&1 + 1))
  end

  def handle_event([:vm, :memory], measurements, _metadata, _config) do
    if total = Map.get(measurements, :total) do
      mb = div(total, 1_048_576)
      update_metric(:memory_usage, &([mb | &1] |> Enum.take(100)))
    end
  end

  def handle_event(_event, _measurements, _metadata, _config) do
    :ok
  end

  ## Private Functions

  defp update_metric(key, updater) do
    # Use GenServer to serialize concurrent updates
    if pid = Process.whereis(__MODULE__) do
      GenServer.cast(pid, {:update_metric, key, updater})
    else
      # Fallback: direct ETS update if GenServer not available
      try do
        [{:current, metrics}] = :ets.lookup(@metrics_table, :current)
        updated = Map.update!(metrics, key, updater)
        :ets.insert(@metrics_table, {:current, updated})
        # ArgumentError: ets badarg if table is gone; MatchError: lookup
        # returns [] if key was deleted concurrently; KeyError: bad struct field.
      rescue
        _e in [ArgumentError, MatchError, KeyError] -> :ok
      end
    end
  end

  defp calculate_success_rate(%{total_requests: 0}), do: 1.0

  defp calculate_success_rate(%{total_requests: total, successful_requests: success}) do
    success / total
  end

  defp calculate_error_rate(%{total_requests: 0}), do: 0.0

  defp calculate_error_rate(%{total_requests: total, failed_requests: failed}) do
    failed / total
  end

  defp calculate_preflight_success_rate(%{preflight_validations: 0}), do: 1.0

  defp calculate_preflight_success_rate(%{
         preflight_validations: total,
         preflight_failures: failed
       }) do
    (total - failed) / total
  end

  defp calculate_preflight_failure_rate(%{preflight_validations: 0}), do: 0.0

  defp calculate_preflight_failure_rate(%{
         preflight_validations: total,
         preflight_failures: failed
       }) do
    failed / total
  end

  defp calculate_avg_time([]), do: 0

  defp calculate_avg_time(times) do
    # Filter out nil values to prevent arithmetic errors
    valid_times = Enum.reject(times, &is_nil/1)

    if Enum.empty?(valid_times) do
      0
    else
      Enum.sum(valid_times) / Enum.count(valid_times)
    end
  end

  defp calculate_percentile([], _), do: 0

  defp calculate_percentile(values, percentile) do
    # Filter out nil values before sorting
    valid_values = Enum.reject(values, &is_nil/1)

    if Enum.empty?(valid_values) do
      0
    else
      sorted = Enum.sort(valid_values)
      index = round(percentile * Enum.count(sorted)) - 1
      Enum.at(sorted, max(0, index), 0)
    end
  end

  defp calculate_avg_memory([]), do: 0

  defp calculate_avg_memory(memory) do
    # Filter out nil values to prevent arithmetic errors
    valid_memory = Enum.reject(memory, &is_nil/1)

    if Enum.empty?(valid_memory) do
      0
    else
      Enum.sum(valid_memory) / Enum.count(valid_memory)
    end
  end

  defp classify_error(:error, %{__struct__: module}) do
    # Safe: Use String.to_existing_atom since exception types are predefined
    module
    |> Module.split()
    |> List.last()
    |> String.to_existing_atom()
  rescue
    ArgumentError ->
      # Fallback for unknown exception types
      :unknown_error
  end

  defp classify_error(:exit, :timeout), do: :timeout
  defp classify_error(:exit, {:timeout, _}), do: :timeout
  defp classify_error(:error, :enomem), do: :out_of_memory
  defp classify_error(_, _), do: :unknown

  defp format_percentage(rate) do
    "#{Float.round(rate * 100, 2)}%"
  end

  # Total function: handles all input types gracefully
  defp format_time(nil), do: "0.00ms"

  defp format_time(ms) when is_integer(ms) and ms < 1000 do
    formatted = :io_lib.format("~.2f", [ms / 1.0]) |> to_string()
    "#{formatted}ms"
  end

  defp format_time(ms) when is_integer(ms) do
    formatted = :io_lib.format("~.2f", [ms / 1000.0]) |> to_string()
    "#{formatted}s"
  end

  defp format_time(ms) when is_float(ms) and ms < 1000 do
    formatted = :io_lib.format("~.2f", [ms]) |> to_string()
    "#{formatted}ms"
  end

  defp format_time(ms) when is_float(ms) do
    formatted = :io_lib.format("~.2f", [ms / 1000]) |> to_string()
    "#{formatted}s"
  end

  # Fallback for any other type
  defp format_time(_), do: "0.00ms"

  defp trigger_rollback(metrics) do
    Logger.error("TRIGGERING AUTOMATIC ROLLBACK")

    # Disable feature flags if available
    try do
      if Code.ensure_loaded?(Sparkline.FeatureFlags) do
        Sparkline.FeatureFlags.emergency_disable_all()
      end

      # ZERO:BARE_RESCUE_OK - emergency_disable_all/0 only calls GenServer.call,
      # whose failure mode is :exit (already caught below); Code.ensure_loaded?/1
      # never raises. No real rescuable exception path exists here.
    rescue
      _ -> :ok
    catch
      :exit, _ -> :ok
    end

    # Mark rollback as triggered
    update_metric(:rollback_triggered, fn _ -> true end)

    # Send alerts if possible
    try do
      send_rollback_alert(metrics)
      # ZERO:BARE_RESCUE_OK - send_rollback_alert/1 is a local no-op stub
      # (always returns :ok); no real exception path exists yet.
    rescue
      _ -> :ok
    end
  end

  defp send_to_monitoring_service(_metrics) do
    # External monitoring integration: DataDog, New Relic, or Prometheus (not yet configured)
    :ok
  end

  defp send_rollback_alert(_metrics) do
    # Alert routing: PagerDuty, Slack notification (not yet configured)
    :ok
  end

  defp detect_anomalies(metrics) do
    # Detect sudden spike in errors
    total_requests = metrics.total_requests || 0

    if total_requests > 100 do
      recent_error_rate = calculate_error_rate(metrics)

      if recent_error_rate > 0.2 do
        Logger.warning(
          "Anomaly detected: High error rate #{format_percentage(recent_error_rate)}"
        )
      end
    end

    # Detect memory leaks - nil-safe
    memory_usage = metrics.memory_usage || []

    if Enum.count(memory_usage) > 50 do
      recent = Enum.take(memory_usage, 10)
      older = Enum.slice(memory_usage, 40, 10)

      recent_avg = calculate_avg_memory(recent)
      older_avg = calculate_avg_memory(older)

      if older_avg > 0 and recent_avg > older_avg * 1.5 do
        Logger.warning("Potential memory leak detected")
      end
    end

    # BadMapError/KeyError: defensive guard for `metrics.field` dot-access
    # in case a malformed (non-Metrics) map is ever passed in.
  rescue
    error in [BadMapError, KeyError] ->
      Logger.debug("Error detecting anomalies: #{inspect(error)}")
      :ok
  end

  defp schedule_report do
    Process.send_after(self(), :report_metrics, @reporting_interval)
  end
end
