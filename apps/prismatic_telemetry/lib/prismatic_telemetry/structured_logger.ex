defmodule PrismaticTelemetry.StructuredLogger do
  @moduledoc """
  Structured JSON logging backend for Prismatic Platform.

  Provides consistent structured logging with metadata enrichment,
  correlation IDs, and centralized log aggregation support.
  """

  @behaviour :gen_event

  require Logger

  @type log_level :: :trace | :debug | :info | :notice | :warning | :error | :critical | :alert | :emergency
  @type metadata :: map()

  # ============================================================================
  # GenEvent Behaviour Callbacks
  # ============================================================================

  @impl :gen_event
  def init(_args) do
    {:ok, %{}}
  end

  @impl :gen_event
  def handle_event({_level, _leader_pid, {Logger, _msg, _ts, _meta}} = _event, state) do
    # Handle Logger events if needed
    {:ok, state}
  end

  def handle_event(_event, state) do
    # Handle other events
    {:ok, state}
  end

  @impl :gen_event
  def handle_call(_request, state) do
    {:ok, :ok, state}
  end

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Emit a structured log entry with enriched metadata.
  """
  @spec emit(log_level(), String.t(), metadata()) :: :ok
  def emit(level, message, metadata \\ %{}) do
    enriched_metadata = enrich_metadata(metadata)

    log_entry = %{
      "@timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
      "@version" => "1",
      level: level,
      message: message,
      node: Node.self(),
      pid: inspect(self()),
      module: get_caller_module(),
      correlation_id: get_correlation_id(),
      request_id: get_request_id(),
      trace_id: get_trace_id()
    }

    final_entry = Map.merge(log_entry, enriched_metadata)

    # Emit to Logger with structured metadata
    Logger.log(level, Jason.encode!(final_entry), final_entry)

    # Also emit telemetry event for log monitoring
    :telemetry.execute(
      [:prismatic, :log, :structured],
      %{count: 1},
      %{level: level, source: :structured_logger}
    )
  end

  @doc """
  Configure structured logging for the application.
  """
  @spec configure() :: :ok
  def configure do
    # Configure JSON formatter for console
    Logger.configure_backend(:console,
      format: {__MODULE__, :format},
      metadata: [:correlation_id, :request_id, :trace_id, :module, :function, :line]
    )

    :ok
  end

  @doc """
  Custom formatter for structured JSON output.
  """
  def format(level, message, timestamp, metadata) do
    %{
      "@timestamp" => format_timestamp(timestamp),
      "@version" => "1",
      level: level,
      message: IO.chardata_to_string(message),
      node: Node.self(),
      metadata: metadata
    }
    |> Jason.encode!()
    |> Kernel.<>("\n")
  rescue
    _ ->
      "#{inspect(level)} #{IO.chardata_to_string(message)}\n"
  end

  @spec format_timestamp(term()) :: String.t()
  defp format_timestamp({{year, month, day}, {hour, minute, second, microsecond}}) do
    {:ok, naive} = NaiveDateTime.new(year, month, day, hour, minute, second, {microsecond, 6})

    naive
    |> NaiveDateTime.to_iso8601()
  end

  defp format_timestamp(timestamp) when is_tuple(timestamp) do
    inspect(timestamp)
  end

  # ============================================================================
  # Correlation and Tracing
  # ============================================================================

  @doc """
  Set correlation ID for current process.
  """
  @spec set_correlation_id(String.t()) :: :ok
  def set_correlation_id(correlation_id) do
    Process.put(:correlation_id, correlation_id)
    :ok
  end

  @doc """
  Set request ID for current process.
  """
  @spec set_request_id(String.t()) :: :ok
  def set_request_id(request_id) do
    Process.put(:request_id, request_id)
    :ok
  end

  @doc """
  Set trace ID for current process.
  """
  @spec set_trace_id(String.t()) :: :ok
  def set_trace_id(trace_id) do
    Process.put(:trace_id, trace_id)
    :ok
  end

  @doc """
  Generate and set new correlation ID.
  """
  @spec generate_correlation_id() :: String.t()
  def generate_correlation_id do
    correlation_id = generate_id()
    set_correlation_id(correlation_id)
    correlation_id
  end

  @doc """
  Clear all tracing context from current process.
  """
  @spec clear_context() :: :ok
  def clear_context do
    Process.delete(:correlation_id)
    Process.delete(:request_id)
    Process.delete(:trace_id)
    :ok
  end

  # ============================================================================
  # Log Event Handlers
  # ============================================================================

  @doc """
  Attach structured logging handlers to telemetry events.
  """
  @spec attach_handlers() :: :ok
  def attach_handlers do
    events = [
      [:prismatic, :storage, :operation],
      [:prismatic, :api, :request],
      [:prismatic, :agent, :execution],
      [:prismatic, :osint, :tool],
      [:prismatic, :perimeter, :scan],
      [:prismatic, :error]
    ]

    :telemetry.attach_many(
      :structured_logger,
      events,
      &__MODULE__.handle_telemetry_event/4,
      %{}
    )
  end

  @doc """
  Handle telemetry events and emit structured logs.
  """
  def handle_telemetry_event(event, measurements, metadata, _config) do
    level = determine_log_level(event, measurements, metadata)

    message = format_telemetry_message(event, measurements, metadata)

    log_metadata = %{
      telemetry_event: event,
      measurements: measurements,
      telemetry_metadata: metadata
    }

    emit(level, message, log_metadata)
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  @spec enrich_metadata(metadata()) :: metadata()
  defp enrich_metadata(metadata) do
    base_metadata = %{
      node: Node.self(),
      pid: inspect(self()),
      timestamp: System.system_time(:microsecond),
      vm_memory: :erlang.memory(:total),
      process_count: :erlang.system_info(:process_count)
    }

    Map.merge(base_metadata, metadata)
  end

  @spec get_caller_module() :: module() | nil
  defp get_caller_module do
    case Process.info(self(), :current_stacktrace) do
      {:current_stacktrace, [{module, _function, _arity, _location} | _]} ->
        module

      _ ->
        nil
    end
  end

  @spec get_correlation_id() :: String.t() | nil
  defp get_correlation_id do
    Process.get(:correlation_id)
  end

  @spec get_request_id() :: String.t() | nil
  defp get_request_id do
    Process.get(:request_id)
  end

  @spec get_trace_id() :: String.t() | nil
  defp get_trace_id do
    Process.get(:trace_id)
  end

  @spec generate_id() :: String.t()
  defp generate_id do
    :crypto.strong_rand_bytes(16)
    |> Base.encode16(case: :lower)
  end

  @spec determine_log_level([atom()], map(), map()) :: atom()
  defp determine_log_level(event, measurements, metadata) do
    cond do
      :error in event -> :error
      :warning in event -> :warning
      Map.get(metadata, :error) -> :error
      Map.get(measurements, :error_count, 0) > 0 -> :warning
      true -> :info
    end
  end

  @spec format_telemetry_message([atom()], map(), map()) :: String.t()
  defp format_telemetry_message(event, measurements, _metadata) do
    event_name = Enum.join(event, ".")

    case Map.get(measurements, :duration) do
      nil ->
        "Telemetry event: #{event_name}"

      duration when is_integer(duration) ->
        duration_ms = System.convert_time_unit(duration, :native, :millisecond)
        "Telemetry event: #{event_name} (#{duration_ms}ms)"
    end
  end
end
