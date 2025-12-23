defmodule Prismatic.VisitorIntelligence.Ingest do
  @moduledoc """
  Unified ingest entrypoint for visitor intelligence events.

  This module serves as the single entry point for all visitor intelligence data,
  ensuring consistent namespacing, validation, and Broadway pipeline integration.

  ## Contract

  All ingest operations return one of:
  - `:ok` - Event successfully enqueued
  - `{:error, :disabled}` - VI system disabled via feature flags
  - `{:error, :invalid_payload, reason}` - Payload validation failed
  - `{:error, :rate_limited, retry_after_seconds}` - Rate limit exceeded
  - `{:error, :enqueue_failed, reason}` - Broadway enqueue failed

  ## Session Namespacing

  Enforces consistent `workspace_id:session_id` namespacing pattern.
  If session_id already contains workspace prefix, it's left unchanged (idempotent).
  """

  require Logger
  alias Prismatic.VisitorIntelligence.FeatureControl
  alias Prismatic.VisitorIntelligence.Telemetry

  @required_keys ~w(session_id event_type timestamp)

  @doc """
  Process a visitor intelligence event through the Broadway pipeline.

  ## Parameters

  - `workspace_id` - The workspace identifier
  - `params` - Event data map containing session_id, event_type, timestamp, etc.

  ## Examples

      iex> process_event("ws_123", %{
      ...>   "session_id" => "sess_abc",
      ...>   "event_type" => "page_view",
      ...>   "timestamp" => "2025-12-22T10:00:00Z"
      ...> })
      :ok

      iex> process_event("ws_123", %{"invalid" => "data"})
      {:error, :invalid_payload, "Missing required keys: session_id, event_type, timestamp"}
  """
  @spec process_event(String.t(), map()) ::
          :ok
          | {:error, :disabled}
          | {:error, :invalid_payload, String.t()}
          | {:error, :rate_limited, integer()}
          | {:error, :enqueue_failed, String.t()}
  def process_event(workspace_id, params) when is_binary(workspace_id) and is_map(params) do
    # Emit telemetry for received event
    payload_size = try do
      byte_size(Jason.encode!(params))
    rescue
      _ -> 0
    end

    Telemetry.emit_ingest_received(workspace_id, params["event_type"], %{
      payload_size: payload_size
    })

    # Early feature flag checks - fail fast if disabled
    with :ok <- check_feature_flags(workspace_id),
         :ok <- validate_payload(params),
         namespaced_params <- enforce_session_namespacing(workspace_id, params),
         :ok <- enqueue_to_broadway(workspace_id, namespaced_params) do

      # Emit telemetry for successfully enqueued event
      Telemetry.emit_ingest_enqueued(workspace_id, params["event_type"])

      Logger.debug("VI event enqueued", workspace_id: workspace_id, event_type: params["event_type"])
      :ok
    else
      {:error, :disabled} = error ->
        # Emit telemetry for disabled attempts (for monitoring rollout)
        Telemetry.emit_ingest_disabled(workspace_id, params["event_type"])
        Logger.debug("VI ingest disabled by feature flags", workspace_id: workspace_id)
        error
      {:error, :invalid_payload, reason} = error ->
        Telemetry.emit_ingest_error(workspace_id, params["event_type"], "invalid_payload: #{reason}")
        Logger.warning("VI ingest failed", workspace_id: workspace_id, error: reason)
        error
      {:error, :enqueue_failed, reason} = error ->
        Telemetry.emit_ingest_error(workspace_id, params["event_type"], "enqueue_failed: #{reason}")
        Logger.warning("VI ingest failed", workspace_id: workspace_id, error: reason)
        error
      {:error, reason} = error ->
        Telemetry.emit_ingest_error(workspace_id, params["event_type"], "generic_error: #{inspect(reason)}")
        Logger.warning("VI ingest failed", workspace_id: workspace_id, error: reason)
        error
    end
  end

  def process_event(workspace_id, params) do
    Logger.warning("VI ingest called with invalid parameters",
      workspace_id_type: inspect(workspace_id),
      params_type: inspect(params)
    )
    {:error, :invalid_payload, "workspace_id must be string, params must be map"}
  end

  # Private functions

  @spec check_feature_flags(String.t()) :: :ok | {:error, :disabled}
  defp check_feature_flags(workspace_id) do
    cond do
      not FeatureControl.enabled?(workspace_id) ->
        {:error, :disabled}

      not FeatureControl.ingest_enabled?(workspace_id) ->
        {:error, :disabled}

      true ->
        :ok
    end
  end

  @spec validate_payload(map()) :: :ok | {:error, :invalid_payload, String.t()}
  defp validate_payload(params) do
    missing_keys = @required_keys -- Map.keys(params)

    case missing_keys do
      [] -> :ok
      keys -> {:error, :invalid_payload, "Missing required keys: #{Enum.join(keys, ", ")}"}
    end
  end

  @spec enforce_session_namespacing(String.t(), map()) :: map()
  defp enforce_session_namespacing(workspace_id, %{"session_id" => session_id} = params) do
    # Check if session_id already contains workspace prefix (idempotent)
    namespaced_session_id =
      if String.contains?(session_id, ":") do
        # Already namespaced, leave unchanged
        session_id
      else
        # Add workspace prefix
        "#{workspace_id}:#{session_id}"
      end

    Map.put(params, "session_id", namespaced_session_id)
  end

  defp enforce_session_namespacing(_workspace_id, params) do
    # session_id should be validated above, but handle gracefully
    params
  end

  @spec enqueue_to_broadway(String.t(), map()) :: :ok | {:error, :enqueue_failed, String.t()}
  defp enqueue_to_broadway(workspace_id, event_params) do
    try do
      # Get the Broadway pipeline producer
      producer = Prismatic.VisitorIntelligence.Broadway.Producer

      # Create event structure expected by Broadway
      event = %{
        data: event_params,
        metadata: %{
          timestamp: DateTime.utc_now(),
          source: "ingest",
          workspace_id: workspace_id
        }
      }

      # Push event to producer's queue
      case producer.push(event) do
        :ok -> :ok
        {:error, reason} -> {:error, :enqueue_failed, inspect(reason)}
      end
    rescue
      error ->
        {:error, :enqueue_failed, "Broadway enqueue exception: #{inspect(error)}"}
    end
  end
end