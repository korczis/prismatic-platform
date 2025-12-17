defmodule PrismaticVisitorIntelligence.Monitoring do
  @moduledoc """
  Production monitoring and alerting for HAWKEYE visitor intelligence.

  Tracks API performance, enrichment success rates, error rates,
  and customer usage patterns for operational excellence.
  """

  use GenServer
  require Logger

  @telemetry_events [
    [:hawkeye, :api, :request, :start],
    [:hawkeye, :api, :request, :stop],
    [:hawkeye, :api, :request, :exception],
    [:hawkeye, :enrichment, :start],
    [:hawkeye, :enrichment, :stop],
    [:hawkeye, :enrichment, :exception],
    [:hawkeye, :beacon, :event],
    [:hawkeye, :rate_limit, :exceeded],
    [:hawkeye, :pipeline, :broadway, :start],
    [:hawkeye, :pipeline, :broadway, :stop]
  ]

  # Alert thresholds
  @api_error_rate_threshold 0.05      # 5% error rate
  @enrichment_failure_threshold 0.20   # 20% enrichment failures
  @p95_latency_threshold 500          # 500ms P95 latency
  @rate_limit_threshold 100           # 100 rate limit hits per hour

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    # Attach telemetry handlers
    attach_telemetry_handlers()

    # Initialize state
    state = %{
      metrics: %{
        api_requests: 0,
        api_errors: 0,
        enrichment_attempts: 0,
        enrichment_failures: 0,
        beacon_events: 0,
        rate_limit_hits: 0,
        latency_samples: []
      },
      alerts: %{
        last_api_alert: nil,
        last_enrichment_alert: nil,
        last_latency_alert: nil,
        last_rate_limit_alert: nil
      },
      start_time: DateTime.utc_now()
    }

    # Schedule periodic metric aggregation
    schedule_metric_aggregation()

    {:ok, state}
  end

  # Telemetry event handlers
  def handle_event([:hawkeye, :api, :request, :start], _measurements, metadata, _config) do
    GenServer.cast(__MODULE__, {:api_request_start, metadata})
  end

  def handle_event([:hawkeye, :api, :request, :stop], measurements, metadata, _config) do
    GenServer.cast(__MODULE__, {:api_request_stop, measurements, metadata})
  end

  def handle_event([:hawkeye, :api, :request, :exception], _measurements, metadata, _config) do
    GenServer.cast(__MODULE__, {:api_request_error, metadata})
  end

  def handle_event([:hawkeye, :enrichment, :start], _measurements, metadata, _config) do
    GenServer.cast(__MODULE__, {:enrichment_start, metadata})
  end

  def handle_event([:hawkeye, :enrichment, :stop], measurements, metadata, _config) do
    GenServer.cast(__MODULE__, {:enrichment_complete, measurements, metadata})
  end

  def handle_event([:hawkeye, :enrichment, :exception], _measurements, metadata, _config) do
    GenServer.cast(__MODULE__, {:enrichment_failure, metadata})
  end

  def handle_event([:hawkeye, :beacon, :event], _measurements, metadata, _config) do
    GenServer.cast(__MODULE__, {:beacon_event, metadata})
  end

  def handle_event([:hawkeye, :rate_limit, :exceeded], _measurements, metadata, _config) do
    GenServer.cast(__MODULE__, {:rate_limit_exceeded, metadata})
  end

  # GenServer callbacks
  @impl true
  def handle_cast({:api_request_start, _metadata}, state) do
    new_state = update_in(state, [:metrics, :api_requests], &(&1 + 1))
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:api_request_stop, measurements, _metadata}, state) do
    latency_ms = System.convert_time_unit(measurements.duration, :native, :millisecond)

    new_state =
      state
      |> update_in([:metrics, :latency_samples], fn samples ->
        # Keep last 1000 samples for P95 calculation
        [latency_ms | samples] |> Enum.take(1000)
      end)
      |> check_latency_alert(latency_ms)

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:api_request_error, metadata}, state) do
    Logger.error("HAWKEYE API error: #{inspect(metadata)}")

    new_state =
      state
      |> update_in([:metrics, :api_errors], &(&1 + 1))
      |> check_error_rate_alert()

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:enrichment_start, _metadata}, state) do
    new_state = update_in(state, [:metrics, :enrichment_attempts], &(&1 + 1))
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:enrichment_complete, _measurements, _metadata}, state) do
    {:noreply, state}
  end

  @impl true
  def handle_cast({:enrichment_failure, metadata}, state) do
    Logger.warning("HAWKEYE enrichment failure: #{inspect(metadata)}")

    new_state =
      state
      |> update_in([:metrics, :enrichment_failures], &(&1 + 1))
      |> check_enrichment_failure_alert()

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:beacon_event, _metadata}, state) do
    new_state = update_in(state, [:metrics, :beacon_events], &(&1 + 1))
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:rate_limit_exceeded, metadata}, state) do
    Logger.warning("HAWKEYE rate limit exceeded: #{inspect(metadata)}")

    new_state =
      state
      |> update_in([:metrics, :rate_limit_hits], &(&1 + 1))
      |> check_rate_limit_alert()

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:aggregate_metrics, state) do
    # Calculate and report metrics
    metrics = calculate_metrics(state.metrics)
    report_metrics(metrics)

    # Reset counters for next interval
    new_state = reset_interval_metrics(state)

    # Schedule next aggregation
    schedule_metric_aggregation()

    {:noreply, new_state}
  end

  # Private functions

  defp attach_telemetry_handlers do
    Enum.each(@telemetry_events, fn event ->
      :telemetry.attach(
        "hawkeye-monitoring-#{inspect(event)}",
        event,
        &__MODULE__.handle_event/4,
        nil
      )
    end)
  end

  defp schedule_metric_aggregation do
    # Aggregate metrics every 5 minutes
    Process.send_after(self(), :aggregate_metrics, :timer.minutes(5))
  end

  defp calculate_metrics(metrics) do
    error_rate =
      if metrics.api_requests > 0 do
        metrics.api_errors / metrics.api_requests
      else
        0.0
      end

    enrichment_failure_rate =
      if metrics.enrichment_attempts > 0 do
        metrics.enrichment_failures / metrics.enrichment_attempts
      else
        0.0
      end

    p95_latency = calculate_percentile(metrics.latency_samples, 0.95)

    %{
      api_requests: metrics.api_requests,
      api_error_rate: Float.round(error_rate, 4),
      enrichment_attempts: metrics.enrichment_attempts,
      enrichment_failure_rate: Float.round(enrichment_failure_rate, 4),
      beacon_events: metrics.beacon_events,
      rate_limit_hits: metrics.rate_limit_hits,
      p95_latency_ms: p95_latency
    }
  end

  defp calculate_percentile([], _percentile), do: 0

  defp calculate_percentile(samples, percentile) do
    sorted = Enum.sort(samples)
    index = round(percentile * length(sorted))
    Enum.at(sorted, min(index, length(sorted) - 1))
  end

  defp report_metrics(metrics) do
    Logger.info("HAWKEYE Metrics: #{inspect(metrics)}")

    # Send to telemetry for external consumption
    :telemetry.execute(
      [:hawkeye, :monitoring, :metrics],
      metrics,
      %{timestamp: DateTime.utc_now()}
    )

    # Could also send to external monitoring service
    # send_to_datadog(metrics)
    # send_to_prometheus(metrics)
  end

  defp check_error_rate_alert(state) do
    error_rate = state.metrics.api_errors / max(state.metrics.api_requests, 1)

    if error_rate > @api_error_rate_threshold do
      maybe_send_alert(:api_error_rate, error_rate, state)
    else
      state
    end
  end

  defp check_enrichment_failure_alert(state) do
    failure_rate = state.metrics.enrichment_failures / max(state.metrics.enrichment_attempts, 1)

    if failure_rate > @enrichment_failure_threshold do
      maybe_send_alert(:enrichment_failure, failure_rate, state)
    else
      state
    end
  end

  defp check_latency_alert(state, latest_latency) do
    p95 = calculate_percentile(state.metrics.latency_samples, 0.95)

    if p95 > @p95_latency_threshold do
      maybe_send_alert(:high_latency, {p95, latest_latency}, state)
    else
      state
    end
  end

  defp check_rate_limit_alert(state) do
    if state.metrics.rate_limit_hits > @rate_limit_threshold do
      maybe_send_alert(:rate_limit, state.metrics.rate_limit_hits, state)
    else
      state
    end
  end

  defp maybe_send_alert(alert_type, value, state) do
    now = DateTime.utc_now()
    last_alert_time = get_in(state, [:alerts, alert_key(alert_type)])

    # Only send alert if we haven't sent one in the last hour
    if is_nil(last_alert_time) || DateTime.diff(now, last_alert_time, :second) > 3600 do
      send_alert(alert_type, value)
      put_in(state, [:alerts, alert_key(alert_type)], now)
    else
      state
    end
  end

  defp alert_key(:api_error_rate), do: :last_api_alert
  defp alert_key(:enrichment_failure), do: :last_enrichment_alert
  defp alert_key(:high_latency), do: :last_latency_alert
  defp alert_key(:rate_limit), do: :last_rate_limit_alert

  defp send_alert(alert_type, value) do
    alert_message =
      case alert_type do
        :api_error_rate ->
          "🚨 HAWKEYE Alert: API error rate is #{Float.round(value * 100, 2)}% (threshold: #{@api_error_rate_threshold * 100}%)"

        :enrichment_failure ->
          "🚨 HAWKEYE Alert: Enrichment failure rate is #{Float.round(value * 100, 2)}% (threshold: #{@enrichment_failure_threshold * 100}%)"

        :high_latency ->
          {p95, _latest} = value
          "🚨 HAWKEYE Alert: P95 latency is #{p95}ms (threshold: #{@p95_latency_threshold}ms)"

        :rate_limit ->
          "🚨 HAWKEYE Alert: Rate limit hits: #{value} (threshold: #{@rate_limit_threshold})"
      end

    Logger.error(alert_message)

    # Send to alerting service
    # send_to_pagerduty(alert_message)
    # send_to_slack(alert_message)

    # Broadcast to Phoenix PubSub for LiveView alerts
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "hawkeye:alerts",
      {:alert, alert_type, alert_message}
    )
  end

  defp reset_interval_metrics(state) do
    put_in(state, [:metrics], %{
      api_requests: 0,
      api_errors: 0,
      enrichment_attempts: 0,
      enrichment_failures: 0,
      beacon_events: 0,
      rate_limit_hits: 0,
      latency_samples: state.metrics.latency_samples  # Keep latency samples
    })
  end

  @doc """
  Get current monitoring status and metrics.
  """
  def get_status do
    GenServer.call(__MODULE__, :get_status)
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    metrics = calculate_metrics(state.metrics)
    uptime_seconds = DateTime.diff(DateTime.utc_now(), state.start_time, :second)

    status = %{
      healthy: is_healthy?(metrics),
      uptime_seconds: uptime_seconds,
      metrics: metrics,
      recent_alerts: Map.values(state.alerts) |> Enum.filter(&(&1 != nil))
    }

    {:reply, status, state}
  end

  defp is_healthy?(metrics) do
    metrics.api_error_rate < @api_error_rate_threshold &&
      metrics.enrichment_failure_rate < @enrichment_failure_threshold &&
      metrics.p95_latency_ms < @p95_latency_threshold &&
      metrics.rate_limit_hits < @rate_limit_threshold
  end
end