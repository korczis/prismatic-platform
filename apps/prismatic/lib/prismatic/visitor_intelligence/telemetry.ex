defmodule Prismatic.VisitorIntelligence.Telemetry do
  @moduledoc """
  Centralized telemetry emission for HAWKEYE Visitor Intelligence.

  This module provides a unified interface for emitting telemetry events across
  the visitor intelligence system. All telemetry calls are passive and will
  never raise exceptions or cause system failures.

  ## Design Principles

  1. **PASSIVE**: Never crash or raise exceptions
  2. **ZERO SIDE EFFECTS**: No impact on business logic
  3. **STRUCTURED**: Consistent metadata and measurement patterns
  4. **PERFORMANT**: Minimal overhead on hot paths

  ## Event Categories

  ### Ingest Events
  - `[:prismatic, :vi, :ingest, :received]` - Event received at entry point
  - `[:prismatic, :vi, :ingest, :enqueued]` - Event successfully enqueued to Broadway
  - `[:prismatic, :vi, :ingest, :disabled]` - Event rejected due to feature flags
  - `[:prismatic, :vi, :ingest, :error]` - Error during ingest processing

  ### Pipeline Events
  - `[:prismatic, :vi, :pipeline, :stage, :start]` - Stage processing started
  - `[:prismatic, :vi, :pipeline, :stage, :stop]` - Stage processing completed
  - `[:prismatic, :vi, :pipeline, :stage, :error]` - Stage processing failed

  ### Rate Limit Events
  - `[:prismatic, :vi, :rate_limit, :allowed]` - Request allowed through rate limiter
  - `[:prismatic, :vi, :rate_limit, :blocked]` - Request blocked by rate limiter

  ### Safety Events
  - `[:prismatic, :vi, :safety, :fallback]` - Fallback behavior triggered
  - `[:prismatic, :vi, :safety, :malformed]` - Malformed payload detected

  ## Usage Examples

      # Ingest events
      Telemetry.emit_ingest_received("workspace_1", "page_view", %{payload_size: 1024})
      Telemetry.emit_ingest_enqueued("workspace_1", "page_view", 45)

      # Pipeline events
      Telemetry.emit_stage_start("workspace_1", "validation", "msg_123")
      Telemetry.emit_stage_stop("workspace_1", "validation", "msg_123", 25)
      Telemetry.emit_stage_error("workspace_1", "enrichment", "msg_123", "api_timeout")

      # Rate limiting
      Telemetry.emit_rate_limit_allowed("192.168.1.1", "workspace_1", "/api/beacon")
      Telemetry.emit_rate_limit_blocked("192.168.1.1", "workspace_1", "/api/beacon", :ip, 45)

  """

  @type workspace_id :: String.t()
  @type event_type :: String.t()
  @type stage_name :: String.t()
  @type message_id :: String.t()
  @type ip_address :: String.t()
  @type endpoint :: String.t()
  @type limit_type :: :ip | :workspace
  @type duration_ms :: non_neg_integer()
  @type retry_after_seconds :: non_neg_integer()

  # ============================================================================
  # Ingest Telemetry
  # ============================================================================

  @doc """
  Emit telemetry for an event received at the ingest entry point.

  ## Parameters
  - `workspace_id` - The workspace identifier
  - `event_type` - Type of event (e.g., "page_view", "click")
  - `metadata` - Additional context (optional)
  """
  @spec emit_ingest_received(workspace_id(), event_type(), map()) :: :ok
  def emit_ingest_received(workspace_id, event_type, metadata \\ %{}) do
    safe_execute(
      [:prismatic, :vi, :ingest, :received],
      %{count: 1},
      %{
        workspace_id: workspace_id,
        event_type: event_type
      }
      |> Map.merge(metadata)
    )
  end

  @doc """
  Emit telemetry for an event successfully enqueued to Broadway pipeline.

  ## Parameters
  - `workspace_id` - The workspace identifier
  - `event_type` - Type of event
  - `duration_ms` - Time taken to process and enqueue (optional)
  """
  @spec emit_ingest_enqueued(workspace_id(), event_type(), duration_ms() | nil) :: :ok
  def emit_ingest_enqueued(workspace_id, event_type, duration_ms \\ nil) do
    measurements = %{count: 1}
    measurements = if duration_ms, do: Map.put(measurements, :duration_ms, duration_ms), else: measurements

    safe_execute(
      [:prismatic, :vi, :ingest, :enqueued],
      measurements,
      %{
        workspace_id: workspace_id,
        event_type: event_type
      }
    )
  end

  @doc """
  Emit telemetry for an event rejected due to feature flags being disabled.

  ## Parameters
  - `workspace_id` - The workspace identifier
  - `event_type` - Type of event (if available)
  """
  @spec emit_ingest_disabled(workspace_id(), event_type() | nil) :: :ok
  def emit_ingest_disabled(workspace_id, event_type \\ nil) do
    safe_execute(
      [:prismatic, :vi, :ingest, :disabled],
      %{count: 1},
      %{
        workspace_id: workspace_id,
        event_type: event_type
      }
    )
  end

  @doc """
  Emit telemetry for an error during ingest processing.

  ## Parameters
  - `workspace_id` - The workspace identifier
  - `event_type` - Type of event (if available)
  - `error_reason` - Description of the error
  - `duration_ms` - Time taken before error (optional)
  """
  @spec emit_ingest_error(workspace_id(), event_type() | nil, String.t(), duration_ms() | nil) :: :ok
  def emit_ingest_error(workspace_id, event_type, error_reason, duration_ms \\ nil) do
    measurements = %{count: 1}
    measurements = if duration_ms, do: Map.put(measurements, :duration_ms, duration_ms), else: measurements

    safe_execute(
      [:prismatic, :vi, :ingest, :error],
      measurements,
      %{
        workspace_id: workspace_id,
        event_type: event_type,
        error_reason: error_reason
      }
    )
  end

  # ============================================================================
  # Pipeline Telemetry
  # ============================================================================

  @doc """
  Emit telemetry for the start of a pipeline stage.

  ## Parameters
  - `workspace_id` - The workspace identifier
  - `stage_name` - Name of the processing stage
  - `message_id` - Unique identifier for the message
  """
  @spec emit_stage_start(workspace_id(), stage_name(), message_id()) :: :ok
  def emit_stage_start(workspace_id, stage_name, message_id) do
    safe_execute(
      [:prismatic, :vi, :pipeline, :stage, :start],
      %{count: 1},
      %{
        workspace_id: workspace_id,
        stage_name: stage_name,
        message_id: message_id
      }
    )
  end

  @doc """
  Emit telemetry for the successful completion of a pipeline stage.

  ## Parameters
  - `workspace_id` - The workspace identifier
  - `stage_name` - Name of the processing stage
  - `message_id` - Unique identifier for the message
  - `duration_ms` - Time taken to process the stage
  """
  @spec emit_stage_stop(workspace_id(), stage_name(), message_id(), duration_ms()) :: :ok
  def emit_stage_stop(workspace_id, stage_name, message_id, duration_ms) do
    safe_execute(
      [:prismatic, :vi, :pipeline, :stage, :stop],
      %{count: 1, stage_duration_ms: duration_ms},
      %{
        workspace_id: workspace_id,
        stage_name: stage_name,
        message_id: message_id
      }
    )
  end

  @doc """
  Emit telemetry for an error during pipeline stage processing.

  ## Parameters
  - `workspace_id` - The workspace identifier
  - `stage_name` - Name of the processing stage
  - `message_id` - Unique identifier for the message
  - `failure_reason` - Description of the failure
  - `duration_ms` - Time taken before failure (optional)
  """
  @spec emit_stage_error(workspace_id(), stage_name(), message_id(), String.t(), duration_ms() | nil) :: :ok
  def emit_stage_error(workspace_id, stage_name, message_id, failure_reason, duration_ms \\ nil) do
    measurements = %{count: 1}
    measurements = if duration_ms, do: Map.put(measurements, :stage_duration_ms, duration_ms), else: measurements

    safe_execute(
      [:prismatic, :vi, :pipeline, :stage, :error],
      measurements,
      %{
        workspace_id: workspace_id,
        stage_name: stage_name,
        message_id: message_id,
        failure_reason: failure_reason
      }
    )
  end

  # ============================================================================
  # Rate Limiting Telemetry
  # ============================================================================

  @doc """
  Emit telemetry for a request allowed through the rate limiter.

  ## Parameters
  - `ip` - Client IP address
  - `workspace_id` - The workspace identifier
  - `endpoint` - The endpoint being accessed
  """
  @spec emit_rate_limit_allowed(ip_address(), workspace_id(), endpoint()) :: :ok
  def emit_rate_limit_allowed(ip, workspace_id, endpoint) do
    safe_execute(
      [:prismatic, :vi, :rate_limit, :allowed],
      %{count: 1},
      %{
        ip: ip,
        workspace_id: workspace_id,
        endpoint: endpoint
      }
    )
  end

  @doc """
  Emit telemetry for a request blocked by the rate limiter.

  ## Parameters
  - `ip` - Client IP address
  - `workspace_id` - The workspace identifier
  - `endpoint` - The endpoint being accessed
  - `limit_type` - Type of limit that was exceeded (:ip or :workspace)
  - `retry_after` - Seconds until client can retry
  """
  @spec emit_rate_limit_blocked(ip_address(), workspace_id(), endpoint(), limit_type(), retry_after_seconds()) :: :ok
  def emit_rate_limit_blocked(ip, workspace_id, endpoint, limit_type, retry_after) do
    safe_execute(
      [:prismatic, :vi, :rate_limit, :blocked],
      %{count: 1},
      %{
        ip: ip,
        workspace_id: workspace_id,
        endpoint: endpoint,
        limit_type: limit_type,
        retry_after: retry_after
      }
    )
  end

  # ============================================================================
  # Safety Telemetry
  # ============================================================================

  @doc """
  Emit telemetry for fallback behavior being triggered.

  ## Parameters
  - `workspace_id` - The workspace identifier (may be "unknown" or "default")
  - `fallback_type` - Type of fallback used
  - `reason` - Why fallback was necessary
  """
  @spec emit_safety_fallback(workspace_id(), String.t(), String.t()) :: :ok
  def emit_safety_fallback(workspace_id, fallback_type, reason) do
    safe_execute(
      [:prismatic, :vi, :safety, :fallback],
      %{count: 1},
      %{
        workspace_id: workspace_id,
        fallback_type: fallback_type,
        reason: reason
      }
    )
  end

  @doc """
  Emit telemetry for malformed payload detection.

  ## Parameters
  - `workspace_id` - The workspace identifier (if extractable)
  - `payload_type` - Type of payload that was malformed
  - `validation_error` - Description of the validation error
  """
  @spec emit_safety_malformed(workspace_id() | nil, String.t(), String.t()) :: :ok
  def emit_safety_malformed(workspace_id, payload_type, validation_error) do
    safe_execute(
      [:prismatic, :vi, :safety, :malformed],
      %{count: 1},
      %{
        workspace_id: workspace_id,
        payload_type: payload_type,
        validation_error: validation_error
      }
    )
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  # Safe wrapper around :telemetry.execute/3 that never raises exceptions
  defp safe_execute(event_name, measurements, metadata) do
    try do
      :telemetry.execute(event_name, measurements, metadata)
    rescue
      # Telemetry must NEVER cause system failures
      _exception -> :ok
    catch
      # Handle any throws as well
      _value -> :ok
    end

    :ok
  end
end