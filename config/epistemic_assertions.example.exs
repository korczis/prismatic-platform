# Epistemic Assertions Configuration Examples
# Copy relevant sections to config/dev.exs, config/test.exs, config/prod.exs

# ============================================================================
# Development Environment - Strict Mode
# ============================================================================
# In development, we want IMMEDIATE feedback when epistemic violations occur.
# Strict mode raises exceptions, stopping execution immediately.

# config/dev.exs
config :prismatic_visitor_intelligence, :epistemic_assertions,
  enabled: true,
  # Raises EpistemicAssertionError on violations
  mode: :strict

# ============================================================================
# Test Environment - Strict Mode
# ============================================================================
# In tests, we want assertions to fail tests immediately.
# This ensures test suite catches epistemic violations.

# config/test.exs
config :prismatic_visitor_intelligence, :epistemic_assertions,
  enabled: true,
  # Raises EpistemicAssertionError on violations
  mode: :strict

# ============================================================================
# Staging Environment - Warning Mode
# ============================================================================
# In staging, we want to see violations but not break the system.
# Warning mode logs violations but continues execution.

# config/staging.exs
config :prismatic_visitor_intelligence, :epistemic_assertions,
  enabled: true,
  # Logs violations, continues execution
  mode: :warning

# ============================================================================
# Production Environment - Sampled Mode
# ============================================================================
# In production, we want minimal performance impact but still catch violations.
# Sampled mode only checks a percentage of requests.

# config/prod.exs
config :prismatic_visitor_intelligence, :epistemic_assertions,
  enabled: true,
  # Only check sampled requests
  mode: :sampled,
  # 1% of requests (adjustable based on traffic)
  sample_rate: 0.01

# Higher sample rate for critical paths (optional)
config :prismatic_visitor_intelligence, :epistemic_assertions_critical,
  enabled: true,
  mode: :sampled,
  # 10% of requests for critical endpoints
  sample_rate: 0.10

# ============================================================================
# Production Environment - Silent Mode (Alternative)
# ============================================================================
# If you want 100% checks but no logging (only telemetry/monitoring).

# config/prod.exs
config :prismatic_visitor_intelligence, :epistemic_assertions,
  enabled: true,
  # No logs, only telemetry events
  mode: :silent

# ============================================================================
# Disabled Mode
# ============================================================================
# Completely disable assertions (not recommended except for debugging).

# config/prod.exs  # Only if absolutely necessary
config :prismatic_visitor_intelligence, :epistemic_assertions, enabled: false

# ============================================================================
# Telemetry Integration
# ============================================================================
# Set up telemetry handlers to monitor assertion violations in production.

# config/prod.exs or lib/prismatic_application.ex
defmodule Prismatic.Telemetry do
  @moduledoc false
  def setup_epistemic_monitoring do
    :telemetry.attach_many(
      "epistemic-assertion-monitoring",
      [
        [:epistemic, :assertion, :violation],
        [:epistemic, :assertion, :passed],
        [:epistemic, :assertion, :error]
      ],
      &handle_epistemic_event/4,
      nil
    )
  end

  defp handle_epistemic_event(event_name, measurements, metadata, _config) do
    case event_name do
      [:epistemic, :assertion, :violation] ->
        # Log to monitoring system (DataDog, New Relic, etc.)
        :telemetry.execute(
          [:monitoring, :epistemic_violation],
          measurements,
          Map.put(metadata, :severity, :high)
        )

        # Increment violation counter
        :telemetry.execute(
          [:metrics, :epistemic_violations],
          %{count: 1},
          metadata
        )

      [:epistemic, :assertion, :passed] ->
        # Track successful validations (optional)
        :telemetry.execute(
          [:metrics, :epistemic_checks],
          %{count: 1},
          metadata
        )

      [:epistemic, :assertion, :error] ->
        # Assertion framework error (should be rare)
        :telemetry.execute(
          [:monitoring, :epistemic_framework_error],
          measurements,
          Map.put(metadata, :severity, :critical)
        )
    end
  end
end

# Call in application.ex start/2:
Prismatic.Telemetry.setup_epistemic_monitoring()

# ============================================================================
# Prometheus Metrics (Example)
# ============================================================================
# Export epistemic assertion metrics to Prometheus for dashboards.

# In telemetry.ex or prometheus_exporter.ex
defmodule Prismatic.PrometheusMetrics do
  @moduledoc false
  use Prometheus.Metric

  def setup_epistemic_metrics do
    Counter.declare(
      name: :epistemic_assertion_violations_total,
      help: "Total number of epistemic assertion violations",
      labels: [:assertion_type, :violation_type, :environment]
    )

    Counter.declare(
      name: :epistemic_assertion_checks_total,
      help: "Total number of epistemic assertion checks",
      labels: [:assertion_type, :result, :environment]
    )

    Histogram.declare(
      name: :epistemic_assertion_duration_microseconds,
      help: "Epistemic assertion execution time",
      labels: [:assertion_type],
      buckets: [10, 50, 100, 500, 1000, 5000]
    )

    :telemetry.attach_many(
      "prometheus-epistemic-metrics",
      [
        [:epistemic, :assertion, :violation],
        [:epistemic, :assertion, :passed]
      ],
      &handle_prometheus_event/4,
      nil
    )
  end

  defp handle_prometheus_event([:epistemic, :assertion, :violation], measurements, metadata, _config) do
    Counter.inc(
      name: :epistemic_assertion_violations_total,
      labels: [
        metadata[:assertion_type],
        metadata[:violation_type] || :unknown,
        Mix.env()
      ]
    )

    Histogram.observe(
      [name: :epistemic_assertion_duration_microseconds, labels: [metadata[:assertion_type]]],
      measurements[:duration]
    )
  end

  defp handle_prometheus_event([:epistemic, :assertion, :passed], measurements, metadata, _config) do
    Counter.inc(
      name: :epistemic_assertion_checks_total,
      labels: [metadata[:assertion_type], :passed, Mix.env()]
    )

    Histogram.observe(
      [name: :epistemic_assertion_duration_microseconds, labels: [metadata[:assertion_type]]],
      measurements[:duration]
    )
  end
end

# ============================================================================
# Dynamic Sample Rate Adjustment (Advanced)
# ============================================================================
# Adjust sample rate based on system load or violation rate.

# In application.ex or dedicated GenServer
defmodule Prismatic.EpistemicAssertionController do
  use GenServer

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  def init(state) do
    # Start with baseline sample rate
    Application.put_env(
      :prismatic_visitor_intelligence,
      :epistemic_assertions,
      enabled: true,
      mode: :sampled,
      sample_rate: 0.01
    )

    # Schedule sample rate adjustments every 5 minutes
    :timer.send_interval(to_timeout(minute: 5), self(), :adjust_sample_rate)

    {:ok, state}
  end

  def handle_info(:adjust_sample_rate, state) do
    # Get violation rate from telemetry
    violation_rate = get_recent_violation_rate()

    new_sample_rate =
      cond do
        # High violation rate: increase sampling
        violation_rate > 0.05 ->
          0.10

        # Medium violation rate: baseline sampling
        violation_rate > 0.01 ->
          0.05

        # Low violation rate: reduce sampling
        true ->
          0.01
      end

    current_config = Application.get_env(:prismatic_visitor_intelligence, :epistemic_assertions)

    Application.put_env(
      :prismatic_visitor_intelligence,
      :epistemic_assertions,
      Keyword.put(current_config, :sample_rate, new_sample_rate)
    )

    Logger.info("Adjusted epistemic assertion sample rate to #{new_sample_rate} (violation_rate: #{violation_rate})")

    {:noreply, state}
  end

  defp get_recent_violation_rate do
    # Query telemetry metrics for last 5 minutes
    # Return violation_count / total_checks
    # Placeholder
    0.01
  end
end

# Add to supervision tree in application.ex:
children = [
  # ... other children
  Prismatic.EpistemicAssertionController
]

# ============================================================================
# Alerting Configuration (Example with DataDog)
# ============================================================================
# Set up alerts when violation rate exceeds threshold.

# In monitoring setup (DataDog, New Relic, etc.)
defmodule Prismatic.Alerting do
  @moduledoc false
  def setup_epistemic_alerts do
    # DataDog statsd integration
    :telemetry.attach(
      "datadog-epistemic-violations",
      [:epistemic, :assertion, :violation],
      fn _event, measurements, metadata, _config ->
        :statix.increment(
          "epistemic.assertion.violations",
          1,
          tags: [
            "assertion_type:#{metadata[:assertion_type]}",
            "violation_type:#{metadata[:violation_type]}",
            "env:#{Mix.env()}"
          ]
        )
      end,
      nil
    )
  end
end

# Then in DataDog dashboard:
# Alert: sum:epistemic.assertion.violations{env:production}.as_rate() > 10
# Message: "Epistemic assertion violations spiking in production!"
