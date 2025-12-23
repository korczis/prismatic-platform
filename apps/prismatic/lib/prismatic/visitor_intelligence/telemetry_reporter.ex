defmodule Prismatic.VisitorIntelligence.TelemetryReporter do
  @moduledoc """
  Logger-based telemetry reporter for HAWKEYE Visitor Intelligence.

  This module attaches telemetry handlers that emit structured logs for all
  visitor intelligence events. The reporter is feature-flag gated and includes
  sampling support for high-volume events.

  ## Design Principles

  1. **PASSIVE**: Never crash or interfere with business logic
  2. **FEATURE GATED**: Respects vi_telemetry_enabled feature flag
  3. **STRUCTURED**: Emits JSON-compatible structured logs
  4. **SAMPLED**: Supports sampling for high-volume events
  5. **IDEMPOTENT**: Safe to call attach/0 multiple times

  ## Log Format

  All telemetry events are logged as structured maps with consistent fields:

      [info] VI_TELEMETRY event="ingest.received" workspace_id="ws_123" event_type="page_view" duration_ms=45

  ## Sampling

  High-volume events can be sampled to reduce log volume:
  - `ingest.received` - 1% sampling (configurable)
  - `rate_limit.allowed` - 1% sampling (configurable)
  - Other events - 100% (no sampling)

  ## Configuration

  The reporter can be configured via application environment:

      config :prismatic, Prismatic.VisitorIntelligence.TelemetryReporter,
        enabled: true,
        sample_rate_ingest: 0.01,      # 1% sampling for ingest events
        sample_rate_rate_limit: 0.01,  # 1% sampling for rate limit events
        log_level: :info

  """

  require Logger
  alias Prismatic.VisitorIntelligence.FeatureControl

  @handler_id :vi_telemetry_reporter

  # Event pattern to handler function mapping
  @telemetry_events [
    # Ingest events
    [:prismatic, :vi, :ingest, :received],
    [:prismatic, :vi, :ingest, :enqueued],
    [:prismatic, :vi, :ingest, :disabled],
    [:prismatic, :vi, :ingest, :error],

    # Pipeline events
    [:prismatic, :vi, :pipeline, :stage, :start],
    [:prismatic, :vi, :pipeline, :stage, :stop],
    [:prismatic, :vi, :pipeline, :stage, :error],

    # Rate limit events
    [:prismatic, :vi, :rate_limit, :allowed],
    [:prismatic, :vi, :rate_limit, :blocked],

    # Safety events
    [:prismatic, :vi, :safety, :fallback],
    [:prismatic, :vi, :safety, :malformed]
  ]

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Attach telemetry handlers for visitor intelligence events.

  This function is idempotent and safe to call multiple times. If handlers
  are already attached, they will be detached first to prevent duplicates.

  ## Configuration

  The function respects the following configuration options:
  - `:enabled` - Whether to attach handlers (default: true)
  - `:sample_rate_ingest` - Sample rate for ingest events (default: 0.01)
  - `:sample_rate_rate_limit` - Sample rate for rate limit events (default: 0.01)
  - `:log_level` - Log level for telemetry events (default: :info)

  ## Examples

      iex> TelemetryReporter.attach()
      :ok

      iex> TelemetryReporter.attach()
      :ok  # Safe to call multiple times
  """
  @spec attach() :: :ok
  def attach do
    config = get_config()

    # Skip if disabled via configuration
    if config[:enabled] do
      # Detach existing handlers to prevent duplicates
      detach()

      # Attach new handlers
      :telemetry.attach_many(
        @handler_id,
        @telemetry_events,
        &handle_event/4,
        config
      )

      Logger.info("VI telemetry reporter attached", events: length(@telemetry_events))
    else
      Logger.debug("VI telemetry reporter disabled via configuration")
    end

    :ok
  rescue
    exception ->
      # Never crash during telemetry setup
      Logger.warning("Failed to attach VI telemetry handlers",
        error: inspect(exception),
        events: length(@telemetry_events)
      )
      :ok
  end

  @doc """
  Detach all telemetry handlers.

  This function is safe to call even if no handlers are attached.

  ## Examples

      iex> TelemetryReporter.detach()
      :ok
  """
  @spec detach() :: :ok
  def detach do
    :telemetry.detach(@handler_id)
    :ok
  rescue
    # Detach can fail if handlers weren't attached - this is safe to ignore
    _exception -> :ok
  end

  @doc """
  Get current configuration for the telemetry reporter.

  Returns a keyword list with all configuration options.
  """
  @spec get_config() :: keyword()
  def get_config do
    # Defaults should be overridden by application config, not the other way around
    defaults = [
      enabled: true,
      sample_rate_ingest: 0.01,
      sample_rate_rate_limit: 0.01,
      log_level: :info
    ]

    app_config = Application.get_env(:prismatic, __MODULE__, [])
    Keyword.merge(defaults, app_config)
  end

  # ============================================================================
  # Telemetry Event Handlers
  # ============================================================================

  # Handle all telemetry events with the same interface
  @doc false
  def handle_event(event_name, measurements, metadata, config) do
    try do
      # Safely extract workspace_id
      workspace_id = case metadata do
        %{workspace_id: id} when is_binary(id) -> id
        map when is_map(map) -> Map.get(map, :workspace_id)
        _ -> nil
      end

      # Check if telemetry is enabled for this workspace
      if telemetry_enabled?(workspace_id) do
        # Apply sampling if configured for this event type
        if should_sample?(event_name, config) do
          log_telemetry_event(event_name, measurements, metadata, config)
        end
      end
    rescue
      exception ->
        # Telemetry handlers must NEVER crash
        Logger.warning("VI telemetry handler error",
          error: inspect(exception),
          event: event_name
        )
    end

    :ok
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  # Check if telemetry is enabled for a specific workspace
  defp telemetry_enabled?(workspace_id) when is_binary(workspace_id) do
    try do
      # Use feature control to check if telemetry is enabled
      FeatureControl.telemetry_enabled?(workspace_id)
    rescue
      # If feature control fails, default to disabled for safety
      _exception -> false
    end
  end

  # Handle case where workspace_id is nil/unknown
  defp telemetry_enabled?(_), do: false

  # Determine if an event should be sampled based on configuration
  defp should_sample?(event_name, config) do
    sample_rate = case event_name do
      [:prismatic, :vi, :ingest, :received] ->
        config[:sample_rate_ingest]
      [:prismatic, :vi, :rate_limit, :allowed] ->
        config[:sample_rate_rate_limit]
      _ ->
        # No sampling for other events
        1.0
    end

    :rand.uniform() <= sample_rate
  end

  # Log the telemetry event as structured data
  defp log_telemetry_event(event_name, measurements, metadata, config) do
    log_level = config[:log_level] || :info
    event_string = format_event_name(event_name)

    # Build structured log entry
    log_data = %{
      event: event_string,
      measurements: measurements,
      metadata: metadata
    }
    |> filter_sensitive_data()

    # Create human-readable message
    message = "VI_TELEMETRY event=#{inspect(event_string)}"

    # Add key fields to message for easy grep/search
    message_with_fields = [message]
    |> maybe_add_field("workspace_id", metadata[:workspace_id])
    |> maybe_add_field("event_type", metadata[:event_type])
    |> maybe_add_field("stage_name", metadata[:stage_name])
    |> maybe_add_field("endpoint", metadata[:endpoint])
    |> maybe_add_field("ip", metadata[:ip])
    |> maybe_add_duration(measurements)
    |> Enum.join(" ")

    # Emit structured log
    Logger.log(log_level, message_with_fields, log_data)
  end

  # Convert event name tuple to string
  defp format_event_name(event_name) do
    event_name
    |> Enum.drop(2)  # Remove [:prismatic, :vi] prefix
    |> Enum.join(".")
  end

  # Add field to message if value exists
  defp maybe_add_field(parts, _field_name, nil), do: parts
  defp maybe_add_field(parts, field_name, value) when is_binary(value) do
    parts ++ ["#{field_name}=#{inspect(value)}"]
  end
  defp maybe_add_field(parts, field_name, value) do
    parts ++ ["#{field_name}=#{value}"]
  end

  # Add duration information if available
  defp maybe_add_duration(parts, %{duration_ms: duration}) do
    parts ++ ["duration_ms=#{duration}"]
  end
  defp maybe_add_duration(parts, %{stage_duration_ms: duration}) do
    parts ++ ["stage_duration_ms=#{duration}"]
  end
  defp maybe_add_duration(parts, _), do: parts

  # Remove or mask sensitive data from logs
  defp filter_sensitive_data(log_data) do
    log_data
    |> update_in([:metadata], &filter_sensitive_metadata/1)
  end

  defp filter_sensitive_metadata(metadata) when is_map(metadata) do
    metadata
    |> Map.update(:ip, nil, &mask_ip/1)
    |> Map.drop([:password, :token, :secret, :key])
  end
  defp filter_sensitive_metadata(metadata), do: metadata

  # Mask IP address for privacy (keep first two octets)
  defp mask_ip(ip) when is_binary(ip) do
    case String.split(ip, ".") do
      [a, b, _c, _d] -> "#{a}.#{b}.*.* "
      _ -> "masked_ip"
    end
  end
  defp mask_ip(_), do: "masked_ip"
end