defmodule PrismaticDetectionEngine.Telemetry do
  @moduledoc """
  Telemetry instrumentation for Detection Engine performance monitoring.

  Provides comprehensive metrics for all 5 detection vectors:
  - Vector A: Entity Detection & Correlation
  - Vector B: Threat Detection & Analysis
  - Vector C: Data Quality Validation
  - Vector D: Pattern & Anomaly Detection
  - Vector E: Competitive Intelligence

  ## Emitted Events:

  ### Vector-specific events:
  - `[:prismatic_detection_engine, :entity, :start]` - Entity detection started
  - `[:prismatic_detection_engine, :entity, :stop]` - Entity detection completed
  - `[:prismatic_detection_engine, :entity, :exception]` - Entity detection failed

  - `[:prismatic_detection_engine, :threat, :start]` - Threat detection started
  - `[:prismatic_detection_engine, :threat, :stop]` - Threat detection completed
  - `[:prismatic_detection_engine, :threat, :exception]` - Threat detection failed

  - `[:prismatic_detection_engine, :quality, :start]` - Quality validation started
  - `[:prismatic_detection_engine, :quality, :stop]` - Quality validation completed
  - `[:prismatic_detection_engine, :quality, :exception]` - Quality validation failed

  - `[:prismatic_detection_engine, :pattern, :start]` - Pattern detection started
  - `[:prismatic_detection_engine, :pattern, :stop]` - Pattern detection completed
  - `[:prismatic_detection_engine, :pattern, :exception]` - Pattern detection failed

  - `[:prismatic_detection_engine, :competitive, :start]` - Competitive analysis started
  - `[:prismatic_detection_engine, :competitive, :stop]` - Competitive analysis completed
  - `[:prismatic_detection_engine, :competitive, :exception]` - Competitive analysis failed

  ### Unified detection events:
  - `[:prismatic_detection_engine, :unified, :start]` - Multi-vector detection started
  - `[:prismatic_detection_engine, :unified, :stop]` - Multi-vector detection completed
  - `[:prismatic_detection_engine, :unified, :exception]` - Multi-vector detection failed

  ## Event Metadata:

  ### :start events include:
  - `system_time` - Start time in native units
  - `vector` - Detection vector type
  - `parameters` - Sanitized input parameters (no PII)

  ### :stop events include:
  - `duration` - Execution time in native units (convert with System.convert_time_unit/3)
  - `vector` - Detection vector type
  - `result_count` - Number of results returned
  - `cache_hit` - Whether result was served from cache (if applicable)

  ### :exception events include:
  - `duration` - Execution time before failure
  - `vector` - Detection vector type
  - `reason` - Exception reason (sanitized)
  - `kind` - Exception kind (:error, :exit, :throw)

  ## Performance Metrics:

  The telemetry events enable tracking of:
  - **Latency**: P50, P95, P99 response times per vector
  - **Throughput**: Requests per second per vector
  - **Error Rate**: Failure percentage per vector
  - **Cache Hit Rate**: Cache effectiveness (when implemented)
  - **Resource Usage**: Memory/CPU patterns
  - **Business Metrics**: Results found, confidence scores

  ## Usage:

      # Setup telemetry handler
      :telemetry.attach_many(
        "detection-engine-metrics",
        [
          [:prismatic_detection_engine, :entity, :stop],
          [:prismatic_detection_engine, :threat, :stop],
          [:prismatic_detection_engine, :quality, :stop],
          [:prismatic_detection_engine, :pattern, :stop],
          [:prismatic_detection_engine, :competitive, :stop],
          [:prismatic_detection_engine, :unified, :stop]
        ],
        {PrismaticDetectionEngine.Telemetry, :handle_event, []},
        %{}
      )

  ## Dashboard Integration:

  Events are designed for integration with:
  - Phoenix LiveDashboard
  - Grafana/Prometheus
  - DataDog/NewRelic
  - Custom real-time dashboards
  """

  require Logger

  @doc """
  Handles telemetry events for metrics collection and monitoring.
  """
  def handle_event([:prismatic_detection_engine, vector, :stop], measurements, metadata, _config) do
    duration_ms = System.convert_time_unit(measurements.duration, :native, :millisecond)

    Logger.info([
      "Detection completed: ",
      "vector=#{vector} ",
      "duration=#{duration_ms}ms ",
      "results=#{Map.get(metadata, :result_count, "unknown")} ",
      "cache_hit=#{Map.get(metadata, :cache_hit, false)}"
    ])

    # Emit custom metrics for monitoring systems
    :telemetry.execute(
      [:prismatic_detection_engine, :metrics, :latency],
      %{duration_ms: duration_ms},
      %{vector: vector}
    )

    :telemetry.execute(
      [:prismatic_detection_engine, :metrics, :throughput],
      %{count: 1},
      %{vector: vector}
    )

    case Map.get(metadata, :result_count, 0) do
      count when is_integer(count) ->
        :telemetry.execute(
          [:prismatic_detection_engine, :metrics, :results],
          %{count: count},
          %{vector: vector}
        )

      _ ->
        :ok
    end
  end

  def handle_event(
        [:prismatic_detection_engine, vector, :exception],
        measurements,
        metadata,
        _config
      ) do
    duration_ms = System.convert_time_unit(measurements.duration, :native, :millisecond)
    reason = sanitize_error_reason(metadata.reason)

    Logger.warning([
      "Detection failed: ",
      "vector=#{vector} ",
      "duration=#{duration_ms}ms ",
      "reason=#{reason} ",
      "kind=#{metadata.kind}"
    ])

    :telemetry.execute(
      [:prismatic_detection_engine, :metrics, :errors],
      %{count: 1},
      %{vector: vector, reason: reason}
    )
  end

  def handle_event(
        [:prismatic_detection_engine, vector, :start],
        _measurements,
        _metadata,
        _config
      ) do
    Logger.debug("Detection started: vector=#{vector}")
  end

  def handle_event(_event, _measurements, _metadata, _config) do
    # Ignore unknown events
    :ok
  end

  @doc """
  Wraps a function call with telemetry instrumentation.

  ## Examples:

      result = PrismaticDetectionEngine.Telemetry.with_telemetry(
        [:prismatic_detection_engine, :entity],
        %{entity_name: entity_name, domains: domains},
        fn ->
          EntityCorrelator.correlate_entities(params)
        end
      )
  """
  def with_telemetry(event_prefix, metadata, fun) when is_function(fun, 0) do
    start_time = System.monotonic_time()

    :telemetry.execute(
      event_prefix ++ [:start],
      %{system_time: System.system_time()},
      sanitize_metadata(metadata)
    )

    try do
      result = fun.()

      duration = System.monotonic_time() - start_time
      result_metadata = add_result_metadata(result, metadata)

      :telemetry.execute(
        event_prefix ++ [:stop],
        %{duration: duration},
        sanitize_metadata(result_metadata)
      )

      result
    rescue
      exception ->
        duration = System.monotonic_time() - start_time

        :telemetry.execute(
          event_prefix ++ [:exception],
          %{duration: duration},
          %{
            kind: :error,
            reason: exception,
            vector: get_vector_from_event(event_prefix)
          }
        )

        reraise(exception, __STACKTRACE__)
    end
  end

  @doc """
  Sets up telemetry handlers for the Detection Engine.

  Should be called during application startup.
  """
  def setup_handlers do
    events = [
      [:prismatic_detection_engine, :entity, :start],
      [:prismatic_detection_engine, :entity, :stop],
      [:prismatic_detection_engine, :entity, :exception],
      [:prismatic_detection_engine, :threat, :start],
      [:prismatic_detection_engine, :threat, :stop],
      [:prismatic_detection_engine, :threat, :exception],
      [:prismatic_detection_engine, :quality, :start],
      [:prismatic_detection_engine, :quality, :stop],
      [:prismatic_detection_engine, :quality, :exception],
      [:prismatic_detection_engine, :pattern, :start],
      [:prismatic_detection_engine, :pattern, :stop],
      [:prismatic_detection_engine, :pattern, :exception],
      [:prismatic_detection_engine, :competitive, :start],
      [:prismatic_detection_engine, :competitive, :stop],
      [:prismatic_detection_engine, :competitive, :exception],
      [:prismatic_detection_engine, :unified, :start],
      [:prismatic_detection_engine, :unified, :stop],
      [:prismatic_detection_engine, :unified, :exception]
    ]

    :telemetry.attach_many(
      "prismatic-detection-engine",
      events,
      &__MODULE__.handle_event/4,
      %{}
    )

    Logger.info("Detection Engine telemetry handlers attached for #{length(events)} events")
  end

  # Private functions

  defp sanitize_metadata(metadata) when is_map(metadata) do
    metadata
    |> Map.drop([:password, :secret, :token, :api_key, :private_key])
    |> Enum.reduce(%{}, fn
      {key, value}, acc when is_binary(value) and byte_size(value) > 1000 ->
        Map.put(acc, key, "<<large_binary_#{byte_size(value)}_bytes>>")

      {key, value}, acc when is_list(value) and length(value) > 100 ->
        Map.put(acc, key, "<<large_list_#{length(value)}_items>>")

      {key, value}, acc ->
        Map.put(acc, key, value)
    end)
  end

  defp sanitize_metadata(metadata), do: metadata

  defp sanitize_error_reason(%{message: message}) when is_binary(message) do
    String.slice(message, 0, 200)
  end

  defp sanitize_error_reason(reason) when is_atom(reason), do: reason

  defp sanitize_error_reason(reason) when is_binary(reason) do
    String.slice(reason, 0, 200)
  end

  defp sanitize_error_reason(_reason), do: "unknown_error"

  defp add_result_metadata({:ok, results}, metadata) when is_map(results) do
    result_count =
      case results do
        %{correlations: correlations} when is_list(correlations) -> length(correlations)
        %{anomalies: anomalies} when is_list(anomalies) -> length(anomalies)
        %{threats: threats} when is_list(threats) -> length(threats)
        %{quality_score: _} -> 1
        %{analysis: _} -> 1
        _ -> map_size(results)
      end

    Map.put(metadata, :result_count, result_count)
  end

  defp add_result_metadata({:ok, results}, metadata) when is_list(results) do
    Map.put(metadata, :result_count, length(results))
  end

  defp add_result_metadata({:error, _reason}, metadata) do
    Map.put(metadata, :result_count, 0)
  end

  defp add_result_metadata(_result, metadata), do: metadata

  defp get_vector_from_event([:prismatic_detection_engine, vector | _]), do: vector
  defp get_vector_from_event(_), do: :unknown
end
