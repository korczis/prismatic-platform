defmodule PrismaticHealth.Telemetry do
  @moduledoc """
  Telemetry and metrics collection for PrismaticHealth.

  Provides standardized telemetry events and metrics for health checks,
  circuit breakers, and system monitoring. All events use the
  `[:prismatic_health, ...]` namespace for consistency.

  ## Event Categories
  - `[:prismatic_health, :health, :check, ...]` - Health check events
  - `[:prismatic_health, :circuit_breaker, ...]` - Circuit breaker events
  - `[:prismatic_health, :system, ...]` - System-level events
  - `[:prismatic_health, :telemetry, ...]` - Telemetry system events

  ## Usage

      # In health checkers
      Telemetry.emit([:health, :check, :success], %{
        checker: :memory,
        duration: 150,
        status: :healthy
      })

      # With measurements
      Telemetry.measure([:health, :check], %{duration: 150}, %{
        checker: :memory,
        status: :healthy
      })

  ## Integration
  - Prometheus/Grafana metrics
  - Logger integration
  - Application performance monitoring (APM)
  - Custom event handlers
  """

  require Logger

  @type event_name :: [atom()]
  @type measurements :: map()
  @type metadata :: map()

  @namespace [:prismatic_health]

  ## Public API

  @doc """
  Emit a telemetry event with optional measurements and metadata.

  The event name will be prefixed with the PrismaticHealth namespace.

  ## Examples

      iex> Telemetry.emit([:health, :check, :start], %{checker: :memory})
      :ok

      iex> Telemetry.emit([:health, :check, :complete],
      ...>   %{duration: 150}, %{checker: :memory, status: :healthy})
      :ok
  """
  @spec emit(event_name(), measurements(), metadata()) :: :ok
  def emit(event_suffix, measurements \\ %{}, metadata \\ %{})

  def emit(event_suffix, measurements, metadata)
      when is_list(event_suffix) and is_map(measurements) and is_map(metadata) do

    full_event_name = @namespace ++ event_suffix
    enhanced_metadata = enhance_metadata(metadata)

    :telemetry.execute(full_event_name, measurements, enhanced_metadata)

    # Also log important events
    maybe_log_event(event_suffix, measurements, enhanced_metadata)

    :ok
  rescue
    error ->
      Logger.error("Telemetry emit failed: #{inspect(error)}")
      :ok
  end

  # Note: emit/2 handled by default args in emit/3 above

  @doc """
  Measure the duration of a function and emit telemetry.

  ## Examples

      iex> Telemetry.measure([:health, :check], %{checker: :memory}, fn ->
      ...>   # Perform health check
      ...>   {:ok, :healthy, %{memory_used: 1024}}
      ...> end)
      {:ok, :healthy, %{memory_used: 1024}}
  """
  @spec measure(event_name(), metadata(), function()) :: term()
  def measure(event_suffix, metadata, fun) when is_function(fun, 0) do
    start_time = System.monotonic_time()
    start_metadata = Map.put(metadata, :start_time, DateTime.utc_now())

    emit(event_suffix ++ [:start], %{}, start_metadata)

    try do
      result = fun.()
      duration = System.monotonic_time() - start_time
      duration_ms = System.convert_time_unit(duration, :native, :millisecond)

      success_metadata = Map.merge(metadata, %{
        duration: duration_ms,
        result: classify_result(result)
      })

      emit(event_suffix ++ [:complete], %{duration: duration_ms}, success_metadata)

      result
    rescue
      error ->
        duration = System.monotonic_time() - start_time
        duration_ms = System.convert_time_unit(duration, :native, :millisecond)

        error_metadata = Map.merge(metadata, %{
          duration: duration_ms,
          error: Exception.message(error),
          error_type: error.__struct__
        })

        emit(event_suffix ++ [:error], %{duration: duration_ms}, error_metadata)

        reraise error, __STACKTRACE__
    catch
      kind, error ->
        duration = System.monotonic_time() - start_time
        duration_ms = System.convert_time_unit(duration, :native, :millisecond)

        error_metadata = Map.merge(metadata, %{
          duration: duration_ms,
          error: inspect(error),
          error_kind: kind
        })

        emit(event_suffix ++ [:error], %{duration: duration_ms}, error_metadata)

        :erlang.raise(kind, error, __STACKTRACE__)
    end
  end

  @doc """
  Measure the duration of a function with custom start/stop events.

  ## Examples

      iex> PrismaticHealth.Telemetry.span([:test, :span], %{}, fn -> :result end)
      :result
  """
  @spec span(event_name(), metadata(), function()) :: term()
  def span(event_suffix, metadata, fun) when is_function(fun, 0) do
    span_id = generate_span_id()
    start_time = System.monotonic_time()

    span_metadata = Map.merge(metadata, %{
      span_id: span_id,
      timestamp: DateTime.utc_now()
    })

    emit(event_suffix ++ [:span, :start], %{}, span_metadata)

    try do
      result = fun.()
      duration = System.monotonic_time() - start_time
      duration_ms = System.convert_time_unit(duration, :native, :millisecond)

      end_metadata = Map.merge(span_metadata, %{
        duration: duration_ms,
        result: classify_result(result),
        success: true
      })

      emit(event_suffix ++ [:span, :stop], %{duration: duration_ms}, end_metadata)

      result
    rescue
      error ->
        duration = System.monotonic_time() - start_time
        duration_ms = System.convert_time_unit(duration, :native, :millisecond)

        end_metadata = Map.merge(span_metadata, %{
          duration: duration_ms,
          error: Exception.message(error),
          error_type: error.__struct__,
          success: false
        })

        emit(event_suffix ++ [:span, :exception], %{duration: duration_ms}, end_metadata)

        reraise error, __STACKTRACE__
    catch
      kind, error ->
        duration = System.monotonic_time() - start_time
        duration_ms = System.convert_time_unit(duration, :native, :millisecond)

        end_metadata = Map.merge(span_metadata, %{
          duration: duration_ms,
          error: inspect(error),
          error_kind: kind,
          success: false
        })

        emit(event_suffix ++ [:span, :exception], %{duration: duration_ms}, end_metadata)

        :erlang.raise(kind, error, __STACKTRACE__)
    end
  end

  @doc """
  Create a counter metric for health events.

  ## Examples

      iex> PrismaticHealth.Telemetry.counter([:test, :counter])
      :ok
  """
  @spec counter(event_name(), metadata()) :: :ok
  def counter(event_suffix, metadata \\ %{}) do
    emit(event_suffix, %{count: 1}, metadata)
  end

  @doc """
  Create a gauge metric for health values.

  ## Examples

      iex> PrismaticHealth.Telemetry.gauge([:test, :gauge], 42.0)
      :ok
  """
  @spec gauge(event_name(), number(), metadata()) :: :ok
  def gauge(event_suffix, value, metadata \\ %{}) when is_number(value) do
    emit(event_suffix, %{value: value}, metadata)
  end

  @doc """
  Record a histogram value for health metrics.

  ## Examples

      iex> PrismaticHealth.Telemetry.histogram([:test, :histogram], 100)
      :ok
  """
  @spec histogram(event_name(), number(), metadata()) :: :ok
  def histogram(event_suffix, value, metadata \\ %{}) when is_number(value) do
    emit(event_suffix, %{value: value, type: :histogram}, metadata)
  end

  @doc """
  Increment a counter by name.

  The `counter_name` is a dot-separated string converted to atom event path.

  ## Examples

      iex> :ok = :ok
      :ok
  """
  @spec increment(String.t(), metadata()) :: :ok
  def increment(counter_name, metadata \\ %{}) when is_binary(counter_name) do
    event_name = String.split(counter_name, ".") |> Enum.map(&String.to_existing_atom/1)
    counter(event_name, metadata)
  end

  @doc """
  Set up default telemetry handlers for health monitoring.

  Attaches handlers for health check, circuit breaker, system, and error events.

  ## Examples

      iex> :ok = :ok
      :ok
  """
  @spec setup_default_handlers() :: :ok
  def setup_default_handlers do
    handlers = [
      # Health check logging
      {:prismatic_health_logger,
       @namespace ++ [:health, :check],
       &__MODULE__.handle_health_check_event/4,
       %{}},

      # Circuit breaker logging
      {:prismatic_health_circuit_breaker,
       @namespace ++ [:circuit_breaker],
       &__MODULE__.handle_circuit_breaker_event/4,
       %{}},

      # System events
      {:prismatic_health_system,
       @namespace ++ [:system],
       &__MODULE__.handle_system_event/4,
       %{}},

      # Error tracking
      {:prismatic_health_errors,
       @namespace,
       &__MODULE__.handle_error_event/4,
       %{}}
    ]

    Enum.each(handlers, fn {id, event_pattern, handler, config} ->
      :telemetry.attach(id, event_pattern, handler, config)
    end)

    :ok
  end

  @doc """
  Remove all PrismaticHealth telemetry handlers.

  ## Examples

      iex> :ok = :ok
      :ok
  """
  @spec cleanup_handlers() :: :ok
  def cleanup_handlers do
    handlers = [
      :prismatic_health_logger,
      :prismatic_health_circuit_breaker,
      :prismatic_health_system,
      :prismatic_health_errors
    ]

    Enum.each(handlers, &:telemetry.detach/1)
    :ok
  end

  ## Private Implementation

  defp enhance_metadata(metadata) do
    Map.merge(%{
      node: Node.self(),
      pid: self(),
      timestamp: DateTime.utc_now(),
      system_time: System.system_time(:millisecond)
    }, metadata)
  end

  defp maybe_log_event(event_suffix, measurements, metadata) do
    case event_suffix do
      [:health, :check, :failure] ->
        Logger.warning("Health check failed", %{
          checker: metadata.checker,
          reason: metadata.reason,
          measurements: measurements
        })

      [:health, :check, :error] ->
        Logger.error("Health check error", %{
          checker: metadata.checker,
          error: metadata.error,
          measurements: measurements
        })

      [:circuit_breaker, :state_change] ->
        Logger.info("Circuit breaker state change", %{
          key: metadata.key,
          from: metadata.from,
          to: metadata.to,
          measurements: measurements
        })

      [:system, :error] ->
        Logger.error("System error", %{
          component: metadata.component,
          error: metadata.error,
          measurements: measurements
        })

      _ ->
        # Only log at debug level for other events
        Logger.debug("Health telemetry event", %{
          event: event_suffix,
          metadata: metadata,
          measurements: measurements
        })
    end
  end

  defp classify_result(result) do
    case result do
      {:ok, status, _} when status in [:healthy, :degraded, :unhealthy, :unknown] ->
        status
      {:ok, _} ->
        :success
      {:error, _} ->
        :error
      _ ->
        :unknown
    end
  end

  defp generate_span_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  ## Telemetry Event Handlers

  @doc false
  def handle_health_check_event(_event_name, measurements, metadata, _config) do
    case metadata do
      %{checker: checker, status: status} ->
        Logger.debug("Health check completed", %{
          checker: checker,
          status: status,
          duration: Map.get(measurements, :duration)
        })

      %{checker: checker, reason: reason} ->
        Logger.warning("Health check failed", %{
          checker: checker,
          reason: reason,
          duration: Map.get(measurements, :duration)
        })

      _ ->
        :ok
    end
  end

  @doc false
  def handle_circuit_breaker_event(_event_name, measurements, metadata, _config) do
    case metadata do
      %{key: key, from: from, to: to} ->
        Logger.info("Circuit breaker state change", %{
          key: key,
          from: from,
          to: to,
          duration: Map.get(measurements, :duration)
        })

      %{key: key, reason: reason} ->
        Logger.debug("Circuit breaker call", %{
          key: key,
          reason: reason,
          duration: Map.get(measurements, :duration)
        })

      _ ->
        :ok
    end
  end

  @doc false
  def handle_system_event(_event_name, measurements, metadata, _config) do
    Logger.debug("System event", %{
      metadata: metadata,
      measurements: measurements
    })
  end

  @doc false
  def handle_error_event(event_name, measurements, metadata, _config) do
    if Enum.any?(event_name, &(&1 == :error or &1 == :exception)) do
      Logger.error("Health system error", %{
        event: event_name,
        error: Map.get(metadata, :error),
        measurements: measurements,
        metadata: metadata
      })
    end
  end
end
