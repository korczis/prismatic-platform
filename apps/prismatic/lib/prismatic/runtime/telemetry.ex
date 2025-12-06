defmodule Prismatic.Runtime.Telemetry do
  @moduledoc """
  # Runtime Telemetry - Comprehensive Observability for Mycelial Infrastructure

  Provides telemetry integration for all Runtime components:
  - Event emissions and processing
  - Coordinator heartbeat and metrics
  - Adapter calls and performance
  - System health and diagnostics

  ## Telemetry Events

  ### Coordinator Events
  - `[:prismatic, :runtime, :coordinator, :heartbeat]` - Every 1Hz heartbeat
  - `[:prismatic, :runtime, :coordinator, :metrics_updated]` - Metrics state changes
  - `[:prismatic, :runtime, :coordinator, :health_changed]` - Health status transitions

  ### Event Processing
  - `[:prismatic, :runtime, :event, :published]` - Event published to PubSub
  - `[:prismatic, :runtime, :event, :received]` - Event received by coordinator
  - `[:prismatic, :runtime, :event, :processing_time]` - Event processing latency

  ### Adapter Calls
  - `[:prismatic, :runtime, :adapter, :run_started]` - Run lifecycle start
  - `[:prismatic, :runtime, :adapter, :run_finished]` - Run lifecycle complete
  - `[:prismatic, :runtime, :adapter, :step_*]` - Step lifecycle events

  ### Performance Metrics
  - `[:prismatic, :runtime, :performance, :latency]` - Operation latencies
  - `[:prismatic, :runtime, :performance, :throughput]` - Operations per second
  - `[:prismatic, :runtime, :performance, :queue_depth]` - Inflight operations

  ## Usage

      # Attach telemetry handlers
      Prismatic.Runtime.Telemetry.attach_handlers()

      # Get telemetry metrics for LiveDashboard
      metrics = Prismatic.Runtime.Telemetry.metrics()

      # Manual event emission
      Telemetry.emit_heartbeat(metrics, agents, system)
  """

  require Logger

  @doc """
  Attach all Runtime telemetry handlers.

  Call this during application startup to enable telemetry collection.
  """
  @spec attach_handlers() :: term()
  def attach_handlers do
    handlers = [
      {
        "runtime-coordinator-heartbeat",
        [:prismatic, :runtime, :coordinator, :heartbeat],
        &handle_heartbeat/4,
        nil
      },
      {
        "runtime-event-published",
        [:prismatic, :runtime, :event, :published],
        {__MODULE__, :handle_event_published},
        nil
      },
      {
        "runtime-adapter-call",
        [:prismatic, :runtime, :adapter],
        &handle_adapter_call/4,
        nil
      },
      {
        "runtime-performance",
        [:prismatic, :runtime, :performance],
        &handle_performance/4,
        nil
      }
    ]

    Enum.each(handlers, fn {handler_id, event_name, handler_fn, config} ->
      :telemetry.attach(handler_id, event_name, handler_fn, config)
    end)

    Logger.info("💓 Runtime Telemetry: All handlers attached")
  end

  @doc """
  Detach all Runtime telemetry handlers.
  """
  @spec detach_handlers() :: term()
  def detach_handlers do
    [
      "runtime-coordinator-heartbeat",
      "runtime-event-published",
      "runtime-adapter-call",
      "runtime-performance"
    ]
    |> Enum.each(&:telemetry.detach/1)
  end

  @doc """
  Get telemetry metrics for Phoenix LiveDashboard integration.
  """
  @spec metrics() :: term()
  def metrics do
    [
      # Coordinator Heartbeat
      Telemetry.Metrics.last_value(
        "prismatic.runtime.coordinator.heartbeat.inflight",
        description: "Currently executing steps"
      ),
      Telemetry.Metrics.counter(
        "prismatic.runtime.coordinator.heartbeat.ok.total",
        description: "Total successful completions"
      ),
      Telemetry.Metrics.counter(
        "prismatic.runtime.coordinator.heartbeat.failed.total",
        description: "Total failures"
      ),
      Telemetry.Metrics.counter(
        "prismatic.runtime.coordinator.heartbeat.timeout.total",
        description: "Total timeouts"
      ),
      Telemetry.Metrics.summary(
        "prismatic.runtime.coordinator.heartbeat.avg_latency_ms",
        description: "Average step latency",
        unit: {:native, :millisecond}
      ),

      # Event Processing
      Telemetry.Metrics.counter(
        "prismatic.runtime.event.published.total",
        tags: [:event_type],
        description: "Total events published"
      ),
      Telemetry.Metrics.summary(
        "prismatic.runtime.event.processing_time",
        unit: {:native, :microsecond},
        description: "Event processing latency"
      ),

      # Adapter Calls
      Telemetry.Metrics.counter(
        "prismatic.runtime.adapter.calls.total",
        tags: [:event_type, :event_name],
        description: "Total adapter calls"
      ),
      Telemetry.Metrics.summary(
        "prismatic.runtime.adapter.duration",
        unit: {:native, :microsecond},
        description: "Adapter call duration"
      ),

      # Performance
      Telemetry.Metrics.summary(
        "prismatic.runtime.performance.latency",
        unit: {:native, :millisecond},
        description: "Operation latency distribution"
      ),
      Telemetry.Metrics.last_value(
        "prismatic.runtime.performance.throughput.ops_per_sec",
        description: "Operations per second"
      ),
      Telemetry.Metrics.last_value(
        "prismatic.runtime.performance.queue_depth",
        description: "Inflight operations"
      ),

      # System Health
      Telemetry.Metrics.last_value(
        "prismatic.runtime.system.memory_mb",
        description: "System memory usage (MB)"
      ),
      Telemetry.Metrics.last_value(
        "prismatic.runtime.system.cpu_percent",
        description: "CPU utilization"
      ),
      Telemetry.Metrics.last_value(
        "prismatic.runtime.system.process_count",
        description: "Erlang process count"
      )
    ]
  end

  ## Event Emission Functions

  @doc """
  Emit heartbeat telemetry event.
  """
  @spec emit_heartbeat(term(), term(), term()) :: term()
  def emit_heartbeat(metrics, agents, system) do
    :telemetry.execute(
      [:prismatic, :runtime, :coordinator, :heartbeat],
      %{
        inflight: metrics.inflight,
        ok: metrics.ok,
        failed: metrics.failed,
        timeout: metrics.timeout,
        avg_latency_ms: calculate_avg_latency(metrics),
        agent_count: map_size(agents),
        memory_mb: system["memory_mb"] || 0,
        cpu_percent: system["cpu_percent"] || 0,
        process_count: system["process_count"] || 0
      },
      %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    )
  end

  @doc """
  Emit event published telemetry.
  """
  @spec emit_event_published(term(), term(), term()) :: term()
  def emit_event_published(event_type, event_name, payload) do
    :telemetry.execute(
      [:prismatic, :runtime, :event, :published],
      %{
        timestamp: System.monotonic_time(:microsecond)
      },
      %{
        event_type: event_type,
        event_name: event_name,
        payload_size: byte_size(:erlang.term_to_binary(payload))
      }
    )
  end

  @doc """
  Emit adapter call telemetry.
  """
  @spec emit_adapter_call(term(), term(), term(), term()) :: term()
  def emit_adapter_call(event_type, event_name, duration, result) do
    :telemetry.execute(
      [:prismatic, :runtime, :adapter],
      %{
        duration: duration
      },
      %{
        event_type: event_type,
        event_name: event_name,
        result: result,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    )
  end

  @doc """
  Emit performance metrics.
  """
  @spec emit_performance(term(), term(), term()) :: term()
  def emit_performance(latency_ms, throughput, queue_depth) do
    :telemetry.execute(
      [:prismatic, :runtime, :performance],
      %{
        latency: System.convert_time_unit(round(latency_ms), :millisecond, :native),
        throughput: throughput,
        queue_depth: queue_depth
      },
      %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    )
  end

  @doc """
  Emit metrics updated event.
  """
  @spec emit_metrics_updated(term(), term()) :: term()
  def emit_metrics_updated(old_metrics, new_metrics) do
    :telemetry.execute(
      [:prismatic, :runtime, :coordinator, :metrics_updated],
      %{
        inflight_delta: new_metrics.inflight - old_metrics.inflight,
        ok_delta: new_metrics.ok - old_metrics.ok,
        failed_delta: new_metrics.failed - old_metrics.failed
      },
      %{
        old_health: calculate_health(old_metrics),
        new_health: calculate_health(new_metrics)
      }
    )
  end

  @doc """
  Emit health status change event.
  """
  @spec emit_health_changed(term(), term(), term()) :: term()
  def emit_health_changed(old_health, new_health, metrics) do
    :telemetry.execute(
      [:prismatic, :runtime, :coordinator, :health_changed],
      %{
        inflight: metrics.inflight,
        failed_rate: calculate_failed_rate(metrics)
      },
      %{
        old_health: old_health,
        new_health: new_health,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    )
  end

  ## Telemetry Handlers

  defp handle_heartbeat(_event, measurements, metadata, _config) do
    Logger.debug(
      "[Telemetry] Heartbeat: " <>
        "inflight=#{measurements.inflight} " <>
        "ok=#{measurements.ok} " <>
        "failed=#{measurements.failed} " <>
        "latency=#{measurements.avg_latency_ms}ms"
    )

    # Send to external monitoring systems
    send_to_prometheus(measurements, metadata)
    send_to_statsd(measurements, metadata)
  end

  defp handle_event_published(_event, _measurements, metadata, _config) do
    Logger.debug(
      "[Telemetry] Event published: " <>
        "type=#{metadata.event_type} " <>
        "name=#{metadata.event_name} " <>
        "size=#{metadata.payload_size}B"
    )
  end

  defp handle_adapter_call(_event, measurements, metadata, _config) do
    Logger.debug(
      "[Telemetry] Adapter call: " <>
        "#{metadata.event_type}:#{metadata.event_name} " <>
        "duration=#{measurements.duration}µs " <>
        "result=#{inspect(metadata.result)}"
    )
  end

  defp handle_performance(_event, measurements, _metadata, _config) do
    Logger.debug(
      "[Telemetry] Performance: " <>
        "latency=#{System.convert_time_unit(measurements.latency, :native, :millisecond)}ms " <>
        "throughput=#{measurements.throughput}ops/s " <>
        "queue=#{measurements.queue_depth}"
    )
  end

  ## Metrics Export

  defp send_to_prometheus(measurements, metadata) do
    # Prometheus format: prometheus_metric{label="value"} value timestamp
    timestamp = :os.system_time(:second)
    labels = format_prometheus_labels(metadata)

    for {metric_name, value} <- measurements do
      metric_line = "prismatic_#{metric_name}#{labels} #{value} #{timestamp}"
      Logger.debug("Prometheus metric: #{metric_line}")
    end

    :ok
  end

  defp send_to_statsd(measurements, metadata) do
    # StatsD format: metric.name:value|type|@sample_rate|#tag1:value1,tag2:value2
    tags = format_statsd_tags(metadata)

    for {metric_name, value} <- measurements do
      metric_line = "prismatic.#{metric_name}:#{value}|g#{tags}"
      Logger.debug("StatsD metric: #{metric_line}")
    end

    :ok
  end

  defp format_prometheus_labels(metadata) when map_size(metadata) == 0, do: ""

  defp format_prometheus_labels(metadata) do
    labels = Enum.map(metadata, fn {k, v} -> "#{k}=\"#{v}\"" end)
    "{#{Enum.join(labels, ",")}}"
  end

  defp format_statsd_tags(metadata) when map_size(metadata) == 0, do: ""

  defp format_statsd_tags(metadata) do
    tags = Enum.map(metadata, fn {k, v} -> "#{k}:#{v}" end)
    "|##{Enum.join(tags, ",")}"
  end

  ## Helper Functions

  defp calculate_avg_latency(%{completed_count: 0}), do: 0.0

  defp calculate_avg_latency(%{total_latency: total, completed_count: count}) do
    Float.round(total / count, 2)
  end

  defp calculate_failed_rate(%{ok: ok, failed: failed}) when ok + failed > 0 do
    Float.round(failed / (ok + failed), 4)
  end

  defp calculate_failed_rate(_), do: 0.0

  defp calculate_health(%{failed: failed, ok: ok}) when ok + failed > 0 do
    failed_rate = failed / (ok + failed)

    cond do
      failed_rate > 0.2 -> :critical
      failed_rate > 0.1 -> :degraded
      true -> :healthy
    end
  end

  defp calculate_health(_), do: :healthy
end
