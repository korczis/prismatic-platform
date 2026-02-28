defmodule Prismatic.Healing.TelemetryErrorHandler do
  @moduledoc """
  Telemetry event handler that captures runtime errors, exceptions, and crashes
  across the platform and routes them to the Warning Auto-Storage system.

  Attaches to telemetry events and automatically converts them to warnings
  for storage, analysis, and auto-fixing.
  """

  require Logger
  alias Prismatic.Healing.WarningStore

  @doc """
  Attach to all error-related telemetry events across the platform.
  """
  def attach_all do
    # Attach to runtime error events
    attach_to_runtime_errors()
    attach_to_process_crashes()
    attach_to_application_errors()
    attach_to_performance_errors()
    attach_to_custom_errors()

    Logger.info("[TelemetryErrorHandler] Attached to all error telemetry events")
  end

  @doc """
  Detach from all telemetry events (useful for testing).
  """
  def detach_all do
    events = [
      "prismatic-healing-runtime-errors",
      "prismatic-healing-process-crashes",
      "prismatic-healing-application-errors",
      "prismatic-healing-performance-errors",
      "prismatic-healing-custom-errors"
    ]

    Enum.each(events, fn event_id ->
      case :telemetry.detach(event_id) do
        :ok ->
          :ok

        {:error, :not_found} ->
          :ok

        {:error, reason} ->
          Logger.warning(
            "[TelemetryErrorHandler] Failed to detach #{event_id}: #{inspect(reason)}"
          )
      end
    end)

    Logger.info("[TelemetryErrorHandler] Detached from all error telemetry events")
  end

  # Private functions

  defp attach_to_runtime_errors do
    :telemetry.attach_many(
      "prismatic-healing-runtime-errors",
      [
        # Generic error events
        [:error],
        [:exception],
        [:crash],
        [:failure],

        # Prismatic-specific error events
        [:prismatic, :error],
        [:prismatic, :exception],
        [:prismatic, :failure],

        # Process-level errors
        [:vm, :process, :crashed],
        [:vm, :process, :exit],

        # OTP errors
        [:otp, :supervisor, :failed],
        [:otp, :genserver, :crashed],
        [:otp, :application, :failed],

        # Common library errors
        [:ecto, :error],
        [:phoenix, :error],
        [:finch, :error],
        [:req, :error]
      ],
      &__MODULE__.handle_runtime_error/4,
      []
    )
  end

  defp attach_to_process_crashes do
    :telemetry.attach_many(
      "prismatic-healing-process-crashes",
      [
        # Process monitoring
        [:prismatic, :process, :exit],
        [:prismatic, :process, :crash],
        [:prismatic, :genserver, :terminate],
        [:prismatic, :supervisor, :child_terminated],

        # Task failures
        [:task, :error],
        [:task, :exit],
        [:task, :crash]
      ],
      &__MODULE__.handle_process_crash/4,
      []
    )
  end

  defp attach_to_application_errors do
    :telemetry.attach_many(
      "prismatic-healing-application-errors",
      [
        # Application lifecycle errors
        [:application, :start, :error],
        [:application, :stop, :error],

        # Prismatic applications
        [:prismatic, :application, :error],
        [:prismatic_web, :application, :error],
        [:prismatic_agents, :application, :error],

        # HTTP errors
        [:phoenix, :endpoint, :error],
        [:plug, :error],
        [:cowboy, :error],

        # Database errors
        [:ecto, :repo, :query, :error],
        [:postgrex, :error],

        # MCP errors
        [:prismatic, :mcp, :error],
        [:prismatic, :mcp, :exec, :error],
        [:prismatic, :mcp, :tool, :error]
      ],
      &__MODULE__.handle_application_error/4,
      []
    )
  end

  defp attach_to_performance_errors do
    :telemetry.attach_many(
      "prismatic-healing-performance-errors",
      [
        # Timeout errors
        [:timeout],
        [:timeout, :error],
        [:genserver, :timeout],

        # Memory/performance issues
        [:vm, :memory, :high],
        [:vm, :memory, :critical],
        [:vm, :cpu, :high],
        [:vm, :process_count, :high],

        # Query performance
        [:ecto, :repo, :query, :slow],
        [:prismatic, :database, :slow_query],

        # Circuit breaker activations
        [:circuit_breaker, :open],
        [:circuit_breaker, :error]
      ],
      &__MODULE__.handle_performance_error/4,
      []
    )
  end

  defp attach_to_custom_errors do
    :telemetry.attach_many(
      "prismatic-healing-custom-errors",
      [
        # Agent execution errors
        [:prismatic, :agents, :execution, :error],
        [:prismatic, :agents, :coordination, :error],

        # OSINT errors
        [:prismatic, :osint, :error],
        [:prismatic, :osint, :provider, :error],
        [:prismatic, :investigations, :error],

        # Storage errors
        [:prismatic, :storage, :error],
        [:prismatic, :storage, :adapter, :error],
        [:prismatic, :storage, :migration, :error],

        # Healing system errors (meta!)
        [:prismatic, :healing, :error],
        [:prismatic, :healing, :aggregator, :error],
        [:prismatic, :healing, :auto_fixer, :error],

        # Mycelium network errors
        [:prismatic, :mycelium, :error],
        [:prismatic, :mycelium, :propagation, :error]
      ],
      &__MODULE__.handle_custom_error/4,
      []
    )
  end

  # Telemetry event handlers

  def handle_runtime_error(event, measurements, metadata, _config) do
    process_telemetry_error(:runtime_error, event, measurements, metadata)
  end

  def handle_process_crash(event, measurements, metadata, _config) do
    process_telemetry_error(:process_crash, event, measurements, metadata)
  end

  def handle_application_error(event, measurements, metadata, _config) do
    process_telemetry_error(:application_error, event, measurements, metadata)
  end

  def handle_performance_error(event, measurements, metadata, _config) do
    process_telemetry_error(:performance_error, event, measurements, metadata)
  end

  def handle_custom_error(event, measurements, metadata, _config) do
    process_telemetry_error(:custom_error, event, measurements, metadata)
  end

  # Core error processing

  defp process_telemetry_error(error_type, event, measurements, metadata) do
    # Use Task.start to avoid blocking telemetry
    Task.start(fn ->
      try do
        warning = build_warning_from_telemetry(error_type, event, measurements, metadata)

        # Store in WarningStore for automatic fixing
        case WarningStore.store_warning(warning) do
          {:ok, _stored_warning} ->
            # Emit telemetry for successful capture
            :telemetry.execute(
              [:prismatic, :healing, :telemetry_error, :captured],
              %{count: 1},
              %{error_type: error_type, event: event}
            )

          {:error, reason} ->
            Logger.warning(
              "[TelemetryErrorHandler] Failed to store telemetry error: #{inspect(reason)}"
            )
        end
      rescue
        error ->
          # Don't crash telemetry - log and continue
          Logger.warning("[TelemetryErrorHandler] Error processing telemetry: #{inspect(error)}")
      end
    end)
  end

  defp build_warning_from_telemetry(error_type, event, measurements, metadata) do
    event_name = Enum.join(event, ".")
    duration_ms = Map.get(measurements, :duration, 0) |> convert_duration_to_ms()

    # Extract error details
    {error_message, error_reason} = extract_error_details(metadata)

    # Build comprehensive warning message
    message = build_error_message(error_type, event_name, error_message, duration_ms)

    # Extract source information
    {source_file, source_line, source_function, module} = extract_source_info(metadata)

    %{
      message: message,
      category: classify_error_category(error_type, event),
      source_file: source_file,
      source_line: source_line,
      source_function: source_function,
      module: module,
      metadata: %{
        error_type: error_type,
        telemetry_event: event_name,
        duration_ms: duration_ms,
        error_reason: error_reason,
        measurements: measurements,
        metadata: metadata,
        captured_at: DateTime.utc_now() |> DateTime.truncate(:second),
        source: :telemetry_error_handler
      }
    }
  end

  defp convert_duration_to_ms(duration) when is_integer(duration) do
    # Convert from native time units to milliseconds
    System.convert_time_unit(duration, :native, :millisecond)
  end

  defp convert_duration_to_ms(_), do: 0

  defp extract_error_details(metadata) do
    error_message =
      metadata[:error] ||
        metadata[:reason] ||
        metadata[:exception] ||
        metadata[:message] ||
        "Unknown telemetry error"

    error_reason =
      metadata[:reason] ||
        metadata[:error_reason] ||
        metadata[:cause] ||
        :unknown

    {to_string(error_message), error_reason}
  end

  defp extract_source_info(metadata) do
    source_file = metadata[:file] || Map.get(metadata, :source_file)
    source_line = metadata[:line] || Map.get(metadata, :source_line)
    source_function = metadata[:function] || Map.get(metadata, :source_function)
    module = metadata[:module] || Map.get(metadata, :error_module)

    {source_file, source_line, source_function, module}
  end

  defp build_error_message(error_type, event_name, error_message, duration_ms) do
    base_message = "[#{error_type}] #{event_name}: #{error_message}"

    if duration_ms > 0 do
      "#{base_message} (duration: #{duration_ms}ms)"
    else
      base_message
    end
  end

  defp classify_error_category(error_type, event) do
    cond do
      error_type == :performance_error -> :performance
      error_type == :process_crash -> :critical
      Enum.any?(event, &String.contains?(to_string(&1), "database")) -> :database
      Enum.any?(event, &String.contains?(to_string(&1), "network")) -> :network
      Enum.any?(event, &String.contains?(to_string(&1), "mcp")) -> :platform
      true -> :general
    end
  end
end
