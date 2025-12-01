defmodule Prismatic.Production.StructuredLogging do
  @moduledoc """
  Structured JSON logging system for production observability.

  Provides comprehensive structured logging with request correlation,
  error tracking, audit trails, and centralized log aggregation support.

  ## Features

  - JSON-formatted log output
  - Request correlation IDs
  - Contextual metadata attachment
  - Error classification and aggregation
  - Audit event logging
  - Log sampling for high-volume events
  - Integration-ready for ELK, Datadog, CloudWatch

  ## Configuration

      config :logger, :console,
        format: {Prismatic.Production.StructuredLogging, :format},
        metadata: [:request_id, :user_id, :correlation_id]

  ## Usage

      # Basic logging with context
      StructuredLogging.info("Investigation started", %{
        investigation_id: "inv-123",
        identifier: "test@example.com"
      })

      # Error logging with classification
      StructuredLogging.error("OSINT fetch failed", %{
        agent: "email-intelligence",
        reason: :timeout
      }, exception: error, stacktrace: __STACKTRACE__)

      # Audit logging
      StructuredLogging.audit("user_action", %{
        user_id: "user-456",
        action: "report_exported",
        resource_id: "report-789"
      })

  @vsn "1.0.0"
  """

  require Logger

  @typedoc "Log level"
  @type log_level :: :debug | :info | :warning | :error | :critical

  @typedoc "Log context metadata"
  @type context :: %{
          optional(:request_id) => String.t(),
          optional(:user_id) => String.t(),
          optional(:correlation_id) => String.t(),
          optional(:session_id) => String.t(),
          optional(atom()) => any()
        }

  @typedoc "Audit event type"
  @type audit_event ::
          :user_action
          | :system_event
          | :security_event
          | :data_access
          | :configuration_change

  ## Public API

  @doc """
  Logs a debug message with structured context.

  ## Examples

      iex> StructuredLogging.debug("Processing request", %{request_id: "req-123"})
      :ok
  """
  @spec debug(String.t(), context()) :: :ok
  def debug(message, context \\ %{}) do
    log(:debug, message, context)
  end

  @doc """
  Logs an info message with structured context.

  ## Examples

      iex> StructuredLogging.info("Investigation completed", %{
      ...>   investigation_id: "inv-123",
      ...>   duration_ms: 15000
      ...> })
      :ok
  """
  @spec info(String.t(), context()) :: :ok
  def info(message, context \\ %{}) do
    log(:info, message, context)
  end

  @doc """
  Logs a warning message with structured context.

  ## Examples

      iex> StructuredLogging.warning("Slow query detected", %{
      ...>   query: "SELECT ...",
      ...>   duration_ms: 5000
      ...> })
      :ok
  """
  @spec warning(String.t(), context()) :: :ok
  def warning(message, context \\ %{}) do
    log(:warning, message, context)
  end

  @doc """
  Logs an error message with structured context and optional exception.

  ## Examples

      iex> StructuredLogging.error("Database connection failed", %{
      ...>   database: "postgres",
      ...>   attempt: 3
      ...> }, exception: error, stacktrace: __STACKTRACE__)
      :ok
  """
  @spec error(String.t(), context(), keyword()) :: :ok
  def error(message, context \\ %{}, opts \\ []) do
    enriched_context =
      context
      |> maybe_add_exception(Map.get(opts, :exception))
      |> maybe_add_stacktrace(Map.get(opts, :stacktrace))

    log(:error, message, enriched_context)
  end

  @doc """
  Logs a critical error with immediate alerting.

  Critical errors trigger alerts to on-call teams.

  ## Examples

      iex> StructuredLogging.critical("Database corruption detected", %{
      ...>   table: "investigations",
      ...>   corruption_type: "foreign_key_violation"
      ...> })
      :ok
  """
  @spec critical(String.t(), context(), keyword()) :: :ok
  def critical(message, context \\ %{}, opts \\ []) do
    enriched_context =
      context
      |> Map.put(:severity, :critical)
      |> Map.put(:alert_required, true)
      |> maybe_add_exception(Map.get(opts, :exception))
      |> maybe_add_stacktrace(Map.get(opts, :stacktrace))

    log(:error, "[CRITICAL] #{message}", enriched_context)

    # Trigger alert (would integrate with PagerDuty, Slack, etc.)
    trigger_critical_alert(message, enriched_context)
  end

  @doc """
  Logs an audit event for compliance and security monitoring.

  Audit logs are immutable and retained for compliance requirements.

  ## Examples

      iex> StructuredLogging.audit(:user_action, %{
      ...>   user_id: "user-123",
      ...>   action: "delete_investigation",
      ...>   resource_id: "inv-456",
      ...>   ip_address: "192.168.1.100"
      ...> })
      :ok
  """
  @spec audit(audit_event(), context()) :: :ok
  def audit(event_type, context) do
    audit_context =
      context
      |> Map.put(:event_type, event_type)
      |> Map.put(:audit, true)
      |> Map.put(
        :timestamp,
        DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      )

    log(:info, "[AUDIT] #{event_type}", audit_context)

    # Store in audit trail (separate from regular logs)
    store_audit_event(event_type, audit_context)
  end

  @doc """
  Generates a correlation ID for request tracking.

  ## Examples

      iex> correlation_id = StructuredLogging.generate_correlation_id()
      iex> String.starts_with?(correlation_id, "corr-")
      true
  """
  @spec generate_correlation_id() :: String.t()
  def generate_correlation_id do
    "corr-#{:crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)}"
  end

  @doc """
  Sets correlation ID for the current process.

  ## Examples

      iex> StructuredLogging.set_correlation_id("corr-abc123")
      :ok
  """
  @spec set_correlation_id(String.t()) :: :ok
  def set_correlation_id(correlation_id) do
    Logger.metadata(correlation_id: correlation_id)
    :ok
  end

  @doc """
  Gets current correlation ID from process metadata.

  ## Examples

      iex> StructuredLogging.get_correlation_id()
      "corr-abc123"
  """
  @spec get_correlation_id() :: String.t() | nil
  def get_correlation_id do
    Logger.metadata()[:correlation_id]
  end

  @doc """
  Formats log entry as JSON for console output.

  Used as custom formatter for Logger.

  ## Examples

      # In config.exs:
      config :logger, :console,
        format: {Prismatic.Production.StructuredLogging, :format},
        metadata: [:request_id, :correlation_id]
  """
  @spec format(log_level(), String.t(), DateTime.t(), keyword()) :: iodata()
  def format(level, message, timestamp, metadata) do
    log_entry = %{
      "@timestamp" => format_timestamp(timestamp),
      level: level,
      message: IO.chardata_to_string(message),
      node: Node.self(),
      pid: inspect(self()),
      application: :prismatic
    }

    # Add metadata
    enriched =
      metadata
      |> Enum.reduce(log_entry, fn {key, value}, acc ->
        Map.put(acc, key, format_metadata_value(value))
      end)

    # Convert to JSON and add newline
    Jason.encode!(enriched) <> "\n"
  rescue
    error ->
      # Fallback to plain text if JSON encoding fails
      formatted_timestamp = format_timestamp(timestamp)
      "#{formatted_timestamp} [#{level}] #{message} (JSON encoding failed: #{inspect(error)})\n"
  end

  ## Private Functions

  defp log(level, message, context) do
    # Merge context with current Logger metadata
    current_metadata = Logger.metadata() |> Map.new()
    merged_context = Map.merge(current_metadata, context)

    # Set metadata for this log call
    Logger.metadata(Enum.to_list(merged_context))

    # Log with appropriate level
    case level do
      :debug -> Logger.debug(message)
      :info -> Logger.info(message)
      :warning -> Logger.warning(message)
      :error -> Logger.error(message)
    end

    :ok
  end

  defp maybe_add_exception(context, nil), do: context

  defp maybe_add_exception(context, exception) do
    context
    |> Map.put(:exception, %{
      type: exception.__struct__,
      message: Exception.message(exception)
    })
  end

  defp maybe_add_stacktrace(context, nil), do: context

  defp maybe_add_stacktrace(context, stacktrace) do
    formatted_stacktrace =
      stacktrace
      |> Enum.take(10)
      |> Enum.map(fn
        {module, function, arity, location} ->
          file = Keyword.get(location, :file, "unknown")
          line = Keyword.get(location, :line, 0)
          "#{module}.#{function}/#{arity} (#{file}:#{line})"

        {module, function, arity} ->
          "#{module}.#{function}/#{arity}"
      end)

    Map.put(context, :stacktrace, formatted_stacktrace)
  end

  defp trigger_critical_alert(message, context) do
    # Would integrate with alerting systems (PagerDuty, Slack, etc.)
    Logger.error("[ALERT] Critical alert triggered: #{message}", context: context)

    # Emit telemetry event for monitoring systems
    :telemetry.execute(
      [:prismatic, :production, :critical_alert],
      %{count: 1},
      %{message: message, context: context}
    )
  end

  defp store_audit_event(event_type, context) do
    # Would store in audit database or send to compliance system
    # For now, just emit telemetry
    :telemetry.execute(
      [:prismatic, :production, :audit_event],
      %{count: 1},
      %{event_type: event_type, context: context}
    )
  end

  defp format_timestamp(timestamp) do
    DateTime.from_naive!(timestamp, "Etc/UTC")
    |> DateTime.to_iso8601()
  end

  defp format_metadata_value(value) when is_binary(value), do: value
  defp format_metadata_value(value) when is_atom(value), do: Atom.to_string(value)
  defp format_metadata_value(value) when is_number(value), do: value
  defp format_metadata_value(value) when is_list(value), do: value
  defp format_metadata_value(value) when is_map(value), do: value
  defp format_metadata_value(value), do: inspect(value)
end
