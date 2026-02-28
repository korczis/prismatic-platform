defmodule PrismaticWeb.Telemetry.Observability do
  @moduledoc """
  Observability-specific telemetry events for monitoring and alerting.

  This module provides telemetry event emission functions for:
  - Metric collection events
  - Alert triggering and acknowledgment
  - Circuit breaker state changes
  - Performance threshold violations
  - System health status changes
  """

  @doc """
  Emits a metric collection event.
  """
  @spec emit_metric_collected(term(), term(), term()) :: term()
  def emit_metric_collected(metric_name, value, metadata \\ %{}) do
    :telemetry.execute(
      [:observability, :metric, :collected],
      %{value: value},
      Map.put(metadata, :metric_name, metric_name)
    )
  end

  @doc """
  Emits an alert triggered event.
  """
  @spec emit_alert_triggered(term(), term(), term()) :: term()
  def emit_alert_triggered(alert_id, severity, metadata \\ %{}) do
    :telemetry.execute(
      [:observability, :alert, :triggered],
      %{count: 1},
      Map.merge(metadata, %{alert_id: alert_id, severity: severity})
    )
  end

  @doc """
  Emits an alert acknowledged event.
  """
  @spec emit_alert_acknowledged(term(), term(), term()) :: term()
  def emit_alert_acknowledged(alert_id, user_id, metadata \\ %{}) do
    :telemetry.execute(
      [:observability, :alert, :acknowledged],
      %{count: 1},
      Map.merge(metadata, %{alert_id: alert_id, user_id: user_id})
    )
  end

  @doc """
  Emits a circuit breaker state change event.
  """
  @spec emit_circuit_breaker_state_change(term(), term(), term()) :: term()
  def emit_circuit_breaker_state_change(breaker_name, old_state, new_state) do
    :telemetry.execute(
      [:observability, :circuit_breaker, :state_change],
      %{count: 1},
      %{breaker_name: breaker_name, old_state: old_state, new_state: new_state}
    )
  end

  @doc """
  Emits a performance threshold violation event.
  """
  @spec emit_threshold_violation(term(), term(), term(), term()) :: term()
  def emit_threshold_violation(metric_name, threshold, actual_value, metadata \\ %{}) do
    :telemetry.execute(
      [:observability, :threshold, :violated],
      %{threshold: threshold, actual_value: actual_value},
      Map.put(metadata, :metric_name, metric_name)
    )
  end

  @doc """
  Emits a system health status change event.
  """
  @spec emit_health_status_change(term(), term(), term(), term()) :: term()
  def emit_health_status_change(component, old_status, new_status, metadata \\ %{}) do
    :telemetry.execute(
      [:observability, :health, :status_change],
      %{count: 1},
      Map.merge(metadata, %{
        component: component,
        old_status: old_status,
        new_status: new_status
      })
    )
  end

  @doc """
  Emits a latency measurement event.
  """
  @spec emit_latency_measurement(term(), term(), term()) :: term()
  def emit_latency_measurement(operation, duration_ms, metadata \\ %{}) do
    :telemetry.execute(
      [:observability, :latency, :measured],
      %{duration: duration_ms},
      Map.put(metadata, :operation, operation)
    )
  end

  @doc """
  Emits a throughput measurement event.
  """
  @spec emit_throughput_measurement(term(), term(), term()) :: term()
  def emit_throughput_measurement(operation, count, metadata \\ %{}) do
    :telemetry.execute(
      [:observability, :throughput, :measured],
      %{count: count},
      Map.put(metadata, :operation, operation)
    )
  end

  @doc """
  Emits an error rate measurement event.
  """
  @spec emit_error_rate_measurement(term(), term(), term(), term()) :: term()
  def emit_error_rate_measurement(operation, error_count, total_count, metadata \\ %{}) do
    error_rate = if total_count > 0, do: error_count / total_count * 100, else: 0

    :telemetry.execute(
      [:observability, :error_rate, :measured],
      %{error_count: error_count, total_count: total_count, error_rate: error_rate},
      Map.put(metadata, :operation, operation)
    )
  end

  @doc """
  Emits a dashboard view event.
  """
  @spec emit_dashboard_viewed(term(), term(), term()) :: term()
  def emit_dashboard_viewed(dashboard_type, user_id, metadata \\ %{}) do
    :telemetry.execute(
      [:observability, :dashboard, :viewed],
      %{count: 1},
      Map.merge(metadata, %{dashboard_type: dashboard_type, user_id: user_id})
    )
  end

  @doc """
  Emits a metrics export event.
  """
  @spec emit_metrics_exported(term(), term(), term()) :: term()
  def emit_metrics_exported(format, metric_count, metadata \\ %{}) do
    :telemetry.execute(
      [:observability, :metrics, :exported],
      %{metric_count: metric_count},
      Map.put(metadata, :format, format)
    )
  end
end
