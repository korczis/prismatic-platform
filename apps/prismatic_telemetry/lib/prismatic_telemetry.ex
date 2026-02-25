defmodule PrismaticTelemetry do
  @moduledoc """
  Central telemetry and structured logging facade for the Prismatic Platform.

  This module provides a unified interface for structured logging, metrics collection,
  and observability across all 115 umbrella apps.

  ## Features

    * Structured JSON logging with contextual metadata
    * Centralized telemetry event collection
    * Performance metrics tracking
    * Error aggregation and alerting
    * Health monitoring and dashboards
    * Log aggregation and search

  ## Usage

      # Structured logging
      PrismaticTelemetry.info("Operation completed", %{
        operation: "storage.write",
        adapter: "ets",
        duration_ms: 45,
        record_count: 1_000
      })

      # Telemetry events
      PrismaticTelemetry.emit_event([:storage, :operation, :completed], %{
        duration: 45_000,  # microseconds
        count: 1_000
      }, %{adapter: :ets, type: :write})

      # Performance tracking
      result = PrismaticTelemetry.measure([:api, :request], %{path: "/health"}, fn ->
        # Expensive operation
        :timer.sleep(100)
        {:ok, "healthy"}
      end)

      # Error tracking
      PrismaticTelemetry.track_error(:storage_error, exception, %{
        adapter: :ets,
        operation: :write,
        context: "batch_insert"
      })
  """

  require Logger

  @type log_level :: :trace | :debug | :info | :notice | :warning | :error | :critical | :alert | :emergency
  @type metadata :: map()
  @type measurements :: map()
  @type event_name :: [atom()]

  # ============================================================================
  # Public API - Structured Logging
  # ============================================================================

  @doc """
  Emit structured log with trace level.
  """
  @spec trace(String.t(), metadata()) :: :ok
  def trace(message, metadata \\ %{}) do
    emit_structured_log(:debug, message, metadata)
  end

  @doc """
  Emit structured log with debug level.
  """
  @spec debug(String.t(), metadata()) :: :ok
  def debug(message, metadata \\ %{}) do
    emit_structured_log(:debug, message, metadata)
  end

  @doc """
  Emit structured log with info level.
  """
  @spec info(String.t(), metadata()) :: :ok
  def info(message, metadata \\ %{}) do
    emit_structured_log(:info, message, metadata)
  end

  @doc """
  Emit structured log with notice level.
  """
  @spec notice(String.t(), metadata()) :: :ok
  def notice(message, metadata \\ %{}) do
    emit_structured_log(:info, message, metadata)
  end

  @doc """
  Emit structured log with warning level.
  """
  @spec warning(String.t(), metadata()) :: :ok
  def warning(message, metadata \\ %{}) do
    emit_structured_log(:warning, message, metadata)
  end

  @doc """
  Emit structured log with error level.
  """
  @spec error(String.t(), metadata()) :: :ok
  def error(message, metadata \\ %{}) do
    emit_structured_log(:error, message, metadata)
  end

  @doc """
  Emit structured log with critical level.
  """
  @spec critical(String.t(), metadata()) :: :ok
  def critical(message, metadata \\ %{}) do
    emit_structured_log(:error, message, metadata)
  end

  @doc """
  Emit structured log with alert level.
  """
  @spec alert(String.t(), metadata()) :: :ok
  def alert(message, metadata \\ %{}) do
    emit_structured_log(:error, message, metadata)
  end

  @doc """
  Emit structured log with emergency level.
  """
  @spec emergency(String.t(), metadata()) :: :ok
  def emergency(message, metadata \\ %{}) do
    emit_structured_log(:error, message, metadata)
  end

  # ============================================================================
  # Public API - Telemetry Events (Enhanced)
  # ============================================================================

  @doc """
  Emit a telemetry event with measurements and metadata.
  """
  @spec emit_event(event_name(), measurements(), metadata()) :: :ok
  def emit_event(event_name, measurements \\ %{}, metadata \\ %{}) do
    normalized_event = [:prismatic | List.wrap(event_name)]
    enriched_metadata = enrich_metadata(metadata)

    :telemetry.execute(normalized_event, measurements, enriched_metadata)
  end

  @doc """
  Emit a telemetry event with metadata (legacy API).
  """
  @spec emit(event_name(), measurements(), metadata()) :: :ok
  def emit(event_name, measurements \\ %{}, metadata \\ %{}) do
    emit_event(event_name, measurements, metadata)
  end

  @doc """
  Emit a counter event.
  """
  @spec counter(String.t() | atom() | event_name(), pos_integer(), metadata()) :: :ok
  def counter(event_name, value \\ 1, metadata \\ %{}) do
    normalized_name = normalize_event_name(event_name)
    emit_event(normalized_name ++ [:counter], %{count: value}, metadata)
  end

  @doc """
  Emit a timing event.
  """
  @spec timing(String.t() | atom() | event_name(), pos_integer(), metadata()) :: :ok
  def timing(event_name, duration_ms, metadata \\ %{}) do
    normalized_name = normalize_event_name(event_name)
    emit_event(normalized_name ++ [:timing], %{duration: duration_ms}, metadata)
  end

  @doc """
  Emit a gauge event.
  """
  @spec gauge(String.t() | atom() | event_name(), number(), metadata()) :: :ok
  def gauge(event_name, value, metadata \\ %{}) do
    normalized_name = normalize_event_name(event_name)
    emit_event(normalized_name ++ [:gauge], %{value: value}, metadata)
  end

  @doc """
  Record a histogram metric value.
  """
  @spec histogram(String.t() | atom() | event_name(), number(), metadata()) :: :ok
  def histogram(event_name, value, metadata \\ %{}) do
    normalized_name = normalize_event_name(event_name)
    emit_event(normalized_name ++ [:histogram], %{value: value}, metadata)
  end

  @doc """
  Measure function execution time and emit timing event.
  """
  @spec measure(event_name(), metadata(), (-> result)) :: result when result: var
  def measure(event_name, metadata \\ %{}, fun) when is_function(fun) do
    PrismaticTelemetry.Measurement.span(event_name, metadata, fun)
  end

  @doc """
  Track an error with telemetry and structured logging.
  """
  @spec track_error(atom(), Exception.t(), metadata()) :: :ok
  def track_error(error_type, exception, metadata \\ %{}) do
    error_metadata = %{
      error_type: error_type,
      error_message: Exception.message(exception),
      error_kind: exception.__struct__
    }

    combined_metadata = Map.merge(metadata, error_metadata)

    # Emit error log
    error("Error tracked: #{error_type}", combined_metadata)

    # Emit telemetry event
    emit_event([:error, :tracked], %{count: 1}, combined_metadata)
  end

  # ============================================================================
  # Public API - Health and Status
  # ============================================================================

  @doc """
  Get telemetry system health status.
  """
  @spec health() :: :healthy | :degraded | :unhealthy
  def health do
    try do
      # Check if telemetry is functioning
      emit_event([:health, :check], %{timestamp: System.system_time()}, %{source: :health_check})
      :healthy
    catch
      _, _ -> :unhealthy
    end
  end

  @doc """
  Get comprehensive telemetry statistics.
  """
  @spec stats() :: map()
  def stats do
    %{
      node: Node.self(),
      uptime_ms: :erlang.statistics(:wall_clock) |> elem(0),
      process_count: :erlang.system_info(:process_count),
      memory: :erlang.memory(),
      telemetry_handlers: length(:telemetry.list_handlers([:prismatic]))
    }
  end

  @doc """
  Get list of active telemetry handlers.
  """
  @spec handlers() :: [map()]
  def handlers do
    :telemetry.list_handlers([:prismatic])
    |> Enum.map(fn {handler_id, event_name, module, config} ->
      %{
        id: handler_id,
        event: event_name,
        module: module,
        config: config
      }
    end)
  end

  @doc """
  Configure telemetry handlers for specific events.
  """
  @spec configure_handler(atom(), event_name(), module(), keyword()) :: :ok | {:error, term()}
  def configure_handler(handler_id, events, handler_module, config \\ []) do
    event_list = if is_list(events), do: events, else: [events]

    :telemetry.attach_many(
      handler_id,
      event_list,
      handler_module,
      config
    )
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  @spec emit_structured_log(log_level(), String.t(), metadata()) :: :ok
  defp emit_structured_log(level, message, metadata) do
    enriched_metadata =
      metadata
      |> enrich_metadata()
      |> Map.put(:structured, true)

    Logger.log(level, message, enriched_metadata)

    # Also emit as telemetry event for monitoring
    emit_event([:log, level], %{count: 1}, enriched_metadata)
  end

  @spec enrich_metadata(metadata()) :: metadata()
  defp enrich_metadata(metadata) do
    base_metadata = %{
      node: Node.self(),
      pid: self(),
      timestamp: System.system_time(:microsecond),
      module: get_caller_module()
    }

    Map.merge(base_metadata, metadata)
  end

  @spec get_caller_module() :: module() | nil
  defp get_caller_module do
    Process.info(self(), :current_stacktrace)
    |> case do
      {:current_stacktrace, [{mod, _fun, _arity, _info} | _]} -> mod
      _ -> nil
    end
  end

  @spec normalize_event_name(String.t() | atom() | event_name()) :: event_name()
  defp normalize_event_name(name) when is_binary(name) do
    name
    |> String.split(".")
    |> Enum.map(&String.to_existing_atom/1)
  end

  defp normalize_event_name(name) when is_atom(name), do: [name]
  defp normalize_event_name(name) when is_list(name), do: name
end
