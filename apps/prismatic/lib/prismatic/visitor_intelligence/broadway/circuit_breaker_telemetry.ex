defmodule Prismatic.VisitorIntelligence.Broadway.CircuitBreakerTelemetry do
  @moduledoc """
  Telemetry handler for circuit breaker monitoring.

  Tracks:
  - Circuit state transitions (open/closed/half-open)
  - Request success/failure rates
  - Service availability metrics
  - Performance metrics per service
  """

  require Logger

  @events [
    [:prismatic, :visitor_intelligence, :circuit_breaker, :success],
    [:prismatic, :visitor_intelligence, :circuit_breaker, :failure],
    [:prismatic, :visitor_intelligence, :circuit_breaker, :rejected],
    [:prismatic, :visitor_intelligence, :circuit_breaker, :open],
    [:prismatic, :visitor_intelligence, :circuit_breaker, :half_open],
    [:prismatic, :visitor_intelligence, :circuit_breaker, :reset]
  ]

  @doc """
  Attaches the telemetry handler.
  """
  def attach do
    :telemetry.attach_many(
      "circuit-breaker-telemetry",
      @events,
      &__MODULE__.handle_event/4,
      nil
    )
  end

  @doc """
  Detaches the telemetry handler.
  """
  def detach do
    :telemetry.detach("circuit-breaker-telemetry")
  end

  @doc """
  Handles telemetry events from circuit breakers.
  """
  def handle_event(
        [:prismatic, :visitor_intelligence, :circuit_breaker, :success],
        _measurements,
        metadata,
        _config
      ) do
    duration_ms = Map.get(metadata, :duration, 0)
    service = metadata.service

    Logger.debug("Circuit breaker success",
      service: service,
      duration_ms: duration_ms,
      status: metadata.status
    )

    # Track success metrics
    :ets.update_counter(
      :circuit_breaker_metrics,
      {service, :success_count},
      1,
      {{service, :success_count}, 0}
    )

    # Track response time
    update_response_time_stats(service, duration_ms)
  end

  def handle_event(
        [:prismatic, :visitor_intelligence, :circuit_breaker, :failure],
        _measurements,
        metadata,
        _config
      ) do
    service = metadata.service
    error = Map.get(metadata, :error, "unknown")

    Logger.warning("Circuit breaker failure",
      service: service,
      error: error,
      status: metadata.status,
      failure_count: metadata.failure_count
    )

    # Track failure metrics
    :ets.update_counter(
      :circuit_breaker_metrics,
      {service, :failure_count},
      1,
      {{service, :failure_count}, 0}
    )

    # Track error types
    track_error_type(service, error)
  end

  def handle_event(
        [:prismatic, :visitor_intelligence, :circuit_breaker, :rejected],
        _measurements,
        metadata,
        _config
      ) do
    service = metadata.service

    Logger.info("Circuit breaker rejected request",
      service: service,
      status: metadata.status
    )

    # Track rejection metrics
    :ets.update_counter(
      :circuit_breaker_metrics,
      {service, :rejected_count},
      1,
      {{service, :rejected_count}, 0}
    )
  end

  def handle_event(
        [:prismatic, :visitor_intelligence, :circuit_breaker, :open],
        _measurements,
        metadata,
        _config
      ) do
    service = metadata.service

    Logger.error("Circuit breaker opened",
      service: service,
      failure_count: metadata.failure_count
    )

    # Track state transition
    :ets.insert(:circuit_breaker_metrics, {{service, :last_opened}, DateTime.utc_now()})
    :ets.insert(:circuit_breaker_metrics, {{service, :status}, :open})

    # Alert on circuit open
    send_alert(:circuit_open, service, metadata)
  end

  def handle_event(
        [:prismatic, :visitor_intelligence, :circuit_breaker, :half_open],
        _measurements,
        metadata,
        _config
      ) do
    service = metadata.service

    Logger.info("Circuit breaker entering half-open state",
      service: service
    )

    # Track state transition
    :ets.insert(:circuit_breaker_metrics, {{service, :status}, :half_open})
  end

  def handle_event(
        [:prismatic, :visitor_intelligence, :circuit_breaker, :reset],
        _measurements,
        metadata,
        _config
      ) do
    service = metadata.service

    Logger.info("Circuit breaker reset to closed",
      service: service
    )

    # Track state transition
    :ets.insert(:circuit_breaker_metrics, {{service, :status}, :closed})
    :ets.insert(:circuit_breaker_metrics, {{service, :last_reset}, DateTime.utc_now()})
  end

  @doc """
  Initializes the metrics ETS table.
  """
  def init_metrics_table do
    if :ets.info(:circuit_breaker_metrics) == :undefined do
      :ets.new(:circuit_breaker_metrics, [:set, :public, :named_table])
    end

    :ok
  end

  @doc """
  Gets current metrics for all services.
  """
  def get_metrics do
    services = [:ip_api, :clearbit, :apollo, :rb2b]

    Enum.map(services, fn service ->
      {service, get_service_metrics(service)}
    end)
    |> Map.new()
  end

  @doc """
  Gets metrics for a specific service.
  """
  def get_service_metrics(service) do
    success_count = get_metric(service, :success_count, 0)
    failure_count = get_metric(service, :failure_count, 0)
    rejected_count = get_metric(service, :rejected_count, 0)
    total_requests = success_count + failure_count + rejected_count

    %{
      status: get_metric(service, :status, :closed),
      success_count: success_count,
      failure_count: failure_count,
      rejected_count: rejected_count,
      total_requests: total_requests,
      success_rate: calculate_rate(success_count, total_requests),
      failure_rate: calculate_rate(failure_count, total_requests),
      rejection_rate: calculate_rate(rejected_count, total_requests),
      avg_response_time: get_metric(service, :avg_response_time, 0),
      p95_response_time: get_metric(service, :p95_response_time, 0),
      p99_response_time: get_metric(service, :p99_response_time, 0),
      last_opened: get_metric(service, :last_opened, nil),
      last_reset: get_metric(service, :last_reset, nil)
    }
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp get_metric(service, key, default) do
    case :ets.lookup(:circuit_breaker_metrics, {service, key}) do
      [{_, value}] -> value
      [] -> default
    end
  end

  defp calculate_rate(count, total) when total > 0 do
    Float.round(count / total * 100, 2)
  end
  defp calculate_rate(_, _), do: 0.0

  defp update_response_time_stats(service, duration_ms) do
    # Simple moving average for demo - in production use proper percentile tracking
    current_avg = get_metric(service, :avg_response_time, 0)
    count = get_metric(service, :response_time_count, 0) + 1

    new_avg = (current_avg * count + duration_ms) / (count + 1)

    :ets.insert(:circuit_breaker_metrics, {{service, :avg_response_time}, new_avg})
    :ets.insert(:circuit_breaker_metrics, {{service, :response_time_count}, count})

    # Track percentiles (simplified)
    if duration_ms > get_metric(service, :p95_response_time, 0) do
      :ets.insert(:circuit_breaker_metrics, {{service, :p95_response_time}, duration_ms})
    end

    if duration_ms > get_metric(service, :p99_response_time, 0) do
      :ets.insert(:circuit_breaker_metrics, {{service, :p99_response_time}, duration_ms})
    end
  end

  defp track_error_type(service, error) do
    error_type = classify_error(error)
    key = {service, :error_type, error_type}

    :ets.update_counter(
      :circuit_breaker_metrics,
      key,
      1,
      {key, 0}
    )
  end

  defp classify_error(error) when is_binary(error) do
    cond do
      error =~ "timeout" -> :timeout
      error =~ "connection" -> :connection_error
      error =~ "rate_limit" -> :rate_limit
      error =~ "unauthorized" -> :auth_error
      true -> :other
    end
  end
  defp classify_error(_), do: :unknown

  defp send_alert(:circuit_open, service, metadata) do
    # In production, this would send to PagerDuty, Slack, etc.
    Logger.error("""
    🚨 CIRCUIT BREAKER ALERT 🚨
    Service: #{service}
    Status: OPEN
    Failure Count: #{metadata.failure_count}
    Success Count: #{metadata.success_count}
    Action: Service has been temporarily disabled to prevent cascading failures
    """)
  end
end