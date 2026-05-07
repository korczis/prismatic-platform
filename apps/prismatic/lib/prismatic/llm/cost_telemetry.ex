defmodule Prismatic.LLM.CostTelemetry do
  @moduledoc """
  Telemetry integration for LLM cost metering.

  Provides comprehensive telemetry handlers and metrics definitions
  for integration with Phoenix LiveDashboard and external monitoring
  systems (Prometheus, StatsD, etc.).

  ## Telemetry Events

  ### Cost Tracker Events
  - `[:prismatic, :llm, :cost_tracker, :increment]` - Usage incremented
  - `[:prismatic, :llm, :cost_tracker, :quota_check]` - Quota checked
  - `[:prismatic, :llm, :cost_tracker, :quota_warning]` - Approaching limit
  - `[:prismatic, :llm, :cost_tracker, :quota_exceeded]` - Quota exceeded
  - `[:prismatic, :llm, :cost_tracker, :reset]` - Usage reset

  ### RuntimeAdapter Enhanced Events
  - `[:prismatic, :runtime_adapter, :request, :start]` - Request initiated (with model)
  - `[:prismatic, :runtime_adapter, :request, :stop]` - Request completed (with tokens/cost)
  - `[:prismatic, :runtime_adapter, :request, :exception]` - Request failed

  ## Usage

      # Attach handlers during application startup
      Prismatic.LLM.CostTelemetry.attach_handlers()

      # Get metrics for LiveDashboard
      metrics = Prismatic.LLM.CostTelemetry.metrics()

  ## LiveDashboard Integration

  In your Phoenix application:

      # lib/my_app_web/telemetry.ex
      defmodule MyAppWeb.Telemetry do
        import Telemetry.Metrics

        def metrics do
          Prismatic.LLM.CostTelemetry.metrics() ++ [
            # Your other metrics
          ]
        end
      end

  ## Custom Event Handling

      # Subscribe to quota warnings for alerting
      :telemetry.attach(
        "quota-warning-alerts",
        [:prismatic, :llm, :cost_tracker, :quota_warning],
        fn _event, _measurements, metadata, _config ->
          send_slack_alert(metadata.tenant_id, metadata.metric)
        end,
        nil
      )
  """

  require Logger

  @doc """
  Attaches all LLM cost telemetry handlers.

  Call this during application startup to enable telemetry collection.
  """
  @spec attach_handlers() :: :ok
  def attach_handlers do
    handlers = [
      {
        "llm-cost-increment",
        [:prismatic, :llm, :cost_tracker, :increment],
        &handle_increment/4,
        nil
      },
      {
        "llm-cost-quota-check",
        [:prismatic, :llm, :cost_tracker, :quota_check],
        &handle_quota_check/4,
        nil
      },
      {
        "llm-cost-quota-warning",
        [:prismatic, :llm, :cost_tracker, :quota_warning],
        &handle_quota_warning/4,
        nil
      },
      {
        "llm-cost-quota-exceeded",
        [:prismatic, :llm, :cost_tracker, :quota_exceeded],
        &handle_quota_exceeded/4,
        nil
      },
      {
        "llm-runtime-request-stop",
        [:prismatic, :runtime_adapter, :request, :stop],
        &handle_request_stop/4,
        nil
      }
    ]

    Enum.each(handlers, fn {handler_id, event_name, handler_fn, config} ->
      :telemetry.attach(handler_id, event_name, handler_fn, config)
    end)

    Logger.info("[CostTelemetry] Attached #{length(handlers)} handlers")
    :ok
  end

  @doc """
  Detaches all LLM cost telemetry handlers.
  """
  @spec detach_handlers() :: :ok
  def detach_handlers do
    handlers = [
      "llm-cost-increment",
      "llm-cost-quota-check",
      "llm-cost-quota-warning",
      "llm-cost-quota-exceeded",
      "llm-runtime-request-stop"
    ]

    Enum.each(handlers, &:telemetry.detach/1)
    :ok
  end

  @doc """
  Returns telemetry metrics definitions for Phoenix LiveDashboard.

  These metrics can be used directly in your Telemetry supervisor:

      def metrics do
        Prismatic.LLM.CostTelemetry.metrics()
      end
  """
  @spec metrics() :: [Telemetry.Metrics.t()]
  def metrics do
    [
      # Cost Tracking Metrics
      Telemetry.Metrics.counter(
        "prismatic.llm.cost_tracker.increment.total",
        tags: [:tenant_id, :provider, :model],
        description: "Total LLM requests tracked"
      ),
      Telemetry.Metrics.sum(
        "prismatic.llm.cost_tracker.increment.prompt_tokens",
        tags: [:tenant_id, :provider, :model],
        description: "Total prompt tokens consumed"
      ),
      Telemetry.Metrics.sum(
        "prismatic.llm.cost_tracker.increment.completion_tokens",
        tags: [:tenant_id, :provider, :model],
        description: "Total completion tokens consumed"
      ),
      Telemetry.Metrics.sum(
        "prismatic.llm.cost_tracker.increment.cost",
        tags: [:tenant_id, :provider, :model],
        unit: :dollar,
        description: "Total cost in USD"
      ),

      # Request Latency and Throughput
      Telemetry.Metrics.summary(
        "prismatic.runtime_adapter.request.stop.duration",
        tags: [:provider, :model, :tenant_id],
        unit: {:native, :millisecond},
        description: "Request duration distribution"
      ),
      Telemetry.Metrics.distribution(
        "prismatic.runtime_adapter.request.stop.total_tokens",
        tags: [:provider, :model],
        buckets: [100, 500, 1000, 2000, 4000, 8000, 16_000],
        description: "Token usage distribution per request"
      ),
      Telemetry.Metrics.distribution(
        "prismatic.runtime_adapter.request.stop.cost",
        tags: [:provider, :model],
        buckets: [0.001, 0.01, 0.05, 0.1, 0.5, 1.0, 5.0],
        unit: :dollar,
        description: "Cost distribution per request"
      ),

      # Quota Monitoring
      Telemetry.Metrics.counter(
        "prismatic.llm.cost_tracker.quota_check.total",
        tags: [:tenant_id, :status],
        description: "Total quota checks performed"
      ),
      Telemetry.Metrics.last_value(
        "prismatic.llm.cost_tracker.quota_check.daily_requests_used",
        tags: [:tenant_id],
        description: "Current daily requests used"
      ),
      Telemetry.Metrics.last_value(
        "prismatic.llm.cost_tracker.quota_check.daily_tokens_used",
        tags: [:tenant_id],
        description: "Current daily tokens used"
      ),
      Telemetry.Metrics.last_value(
        "prismatic.llm.cost_tracker.quota_check.daily_cost_used",
        tags: [:tenant_id],
        unit: :dollar,
        description: "Current daily cost used"
      ),

      # Quota Warnings and Exceeded
      Telemetry.Metrics.counter(
        "prismatic.llm.cost_tracker.quota_warning.total",
        tags: [:tenant_id, :metric],
        description: "Total quota warnings issued"
      ),
      Telemetry.Metrics.counter(
        "prismatic.llm.cost_tracker.quota_exceeded.total",
        tags: [:tenant_id, :metric],
        description: "Total quota exceeded events"
      ),

      # Provider Performance
      Telemetry.Metrics.summary(
        "prismatic.runtime_adapter.request.stop.duration",
        tags: [:provider],
        unit: {:native, :millisecond},
        description: "Latency by provider"
      ),
      Telemetry.Metrics.counter(
        "prismatic.runtime_adapter.request.stop.total",
        tags: [:provider, :status],
        description: "Total requests by provider and status"
      )
    ]
  end

  ## Telemetry Handlers

  @doc false
  def handle_increment(_event, measurements, metadata, _config) do
    Logger.debug(
      "[CostTelemetry] Increment: " <>
        "tenant=#{metadata.tenant_id} " <>
        "provider=#{metadata.provider} " <>
        "model=#{metadata.model} " <>
        "tokens=#{measurements.total_tokens} " <>
        "cost=$#{Float.round(measurements.cost, 6)}"
    )
  end

  @doc false
  def handle_quota_check(_event, measurements, metadata, _config) do
    Logger.debug(
      "[CostTelemetry] Quota check: " <>
        "tenant=#{metadata.tenant_id} " <>
        "status=#{metadata.status} " <>
        "daily_requests=#{measurements.daily_requests_used} " <>
        "daily_tokens=#{measurements.daily_tokens_used}"
    )
  end

  @doc false
  def handle_quota_warning(_event, measurements, metadata, _config) do
    Logger.warning(
      "[CostTelemetry] QUOTA WARNING: " <>
        "tenant=#{metadata.tenant_id} " <>
        "metric=#{metadata.metric} " <>
        "ratio=#{Float.round(measurements.ratio * 100, 1)}% " <>
        "current=#{measurements.current}/#{measurements.limit}"
    )
  end

  @doc false
  def handle_quota_exceeded(_event, measurements, metadata, _config) do
    Logger.error(
      "[CostTelemetry] QUOTA EXCEEDED: " <>
        "tenant=#{metadata.tenant_id} " <>
        "metric=#{metadata.metric} " <>
        "overage=#{measurements.overage}"
    )

    # Here you could integrate with external alerting systems
    # send_pagerduty_alert(metadata.tenant_id, metadata.metric, measurements)
    # send_slack_notification(metadata.tenant_id, metadata.metric)
  end

  @doc false
  def handle_request_stop(_event, measurements, metadata, _config) do
    Logger.debug(
      "[CostTelemetry] Request complete: " <>
        "tenant=#{metadata.tenant_id} " <>
        "provider=#{metadata.provider} " <>
        "model=#{metadata.model} " <>
        "tokens=#{measurements.total_tokens} " <>
        "cost=$#{Float.round(measurements.cost, 6)} " <>
        "duration=#{measurements.duration}ms"
    )
  end
end
