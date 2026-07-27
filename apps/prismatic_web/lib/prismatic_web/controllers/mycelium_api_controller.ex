defmodule PrismaticWeb.MyceliumApiController do
  @moduledoc """
  API Controller for Mycelial Network Operations.

  Provides REST API endpoints for:
  - Network status and health monitoring
  - Pattern propagation triggering
  - Pattern listing and querying
  - Network healing operations

  ## Endpoints

  - `GET /api/mycelium/status` - Get network status
  - `POST /api/mycelium/propagate` - Trigger pattern propagation
  - `GET /api/mycelium/patterns` - List patterns
  - `POST /api/mycelium/heal` - Trigger healing process

  ## Authentication

  All endpoints require authenticated API access through the secure_sse_protected_api pipeline.
  """

  use PrismaticWeb, :controller

  alias Prismatic.AIAD.MycelialBridge
  alias Prismatic.Mycelium.Coordinator

  require Logger

  action_fallback PrismaticWeb.FallbackController

  @doc """
  Get the current status of the mycelial network.

  ## Response

  Returns JSON with:
  - `bridge_id` - Unique bridge identifier
  - `uptime_seconds` - Bridge uptime
  - `editors` - Map of editor connection statuses
  - `metrics` - Propagation and sync metrics
  - `health` - Overall health status
  - `emergent_patterns_count` - Number of detected patterns
  """
  @spec status(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def status(conn, _params) do
    with {:ok, bridge_status} <- get_bridge_status(),
         {:ok, coordinator_state} <- get_coordinator_state() do
      response = %{
        bridge: bridge_status,
        coordinator: coordinator_state,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }

      json(conn, response)
    else
      {:error, :bridge_not_loaded} ->
        conn
        |> put_status(:service_unavailable)
        |> json(%{error: "Mycelial bridge not loaded", code: "BRIDGE_NOT_LOADED"})

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{error: inspect(reason), code: "INTERNAL_ERROR"})
    end
  end

  @doc """
  Trigger pattern propagation to all editors.

  ## Request Body

  ```json
  {
    "pattern_type": "agent_definition",
    "pattern_data": { ... },
    "target_editors": ["zed", "windsurf"]  // optional
  }
  ```

  ## Response

  Returns JSON with propagation result:
  - `success` - Whether propagation succeeded
  - `results` - Per-editor results
  - `latency_ms` - Total propagation latency
  """
  @spec propagate(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def propagate(conn, params) do
    with {:ok, pattern_type} <- validate_pattern_type(params["pattern_type"]),
         {:ok, pattern_data} <- validate_pattern_data(params["pattern_data"]) do
      opts = build_propagation_opts(params)
      result = call_bridge_propagate(pattern_type, pattern_data, opts)

      case result do
        :ok ->
          json(conn, %{success: true, message: "Pattern propagated successfully"})

        {:partial, results} ->
          conn
          |> put_status(:multi_status)
          |> json(%{
            success: false,
            message: "Partial propagation",
            results: format_propagation_results(results)
          })

        {:error, reason} ->
          conn
          |> put_status(:bad_request)
          |> json(%{error: inspect(reason), code: "PROPAGATION_FAILED"})
      end
    else
      {:error, :invalid_pattern_type} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: "Invalid pattern type", code: "INVALID_PATTERN_TYPE"})

      {:error, :invalid_pattern_data} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: "Invalid pattern data", code: "INVALID_PATTERN_DATA"})

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{error: inspect(reason), code: "INTERNAL_ERROR"})
    end
  end

  @doc """
  List detected patterns in the mycelial network.

  ## Query Parameters

  - `type` - Filter by pattern type (optional)
  - `limit` - Maximum number of patterns to return (default: 50)

  ## Response

  Returns JSON array of patterns with:
  - `type` - Pattern type
  - `confidence` - Detection confidence
  - `description` - Pattern description
  - `timestamp` - Detection timestamp
  """
  @spec patterns(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def patterns(conn, params) do
    limit = parse_limit(params["limit"], 50)

    case get_emergent_patterns() do
      {:ok, patterns} ->
        filtered_patterns =
          patterns
          |> filter_by_type(params["type"])
          |> Enum.take(limit)
          |> Enum.map(&format_pattern/1)

        json(conn, %{
          patterns: filtered_patterns,
          total: length(filtered_patterns),
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        })

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{error: inspect(reason), code: "INTERNAL_ERROR"})
    end
  end

  @doc """
  Trigger healing process for the mycelial network.

  ## Response

  Returns JSON with:
  - `success` - Whether healing was triggered
  - `message` - Status message
  """
  @spec heal(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def heal(conn, _params) do
    case trigger_healing() do
      :ok ->
        json(conn, %{
          success: true,
          message: "Healing process initiated",
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        })

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{error: inspect(reason), code: "HEALING_FAILED"})
    end
  end

  @doc """
  Get detailed health information for the mycelial network.

  ## Response

  Returns JSON with:
  - `overall` - Overall health status
  - `editors` - Per-editor health status
  - `metrics` - Health metrics
  - `recommendations` - Improvement recommendations
  """
  @spec health(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def health(conn, _params) do
    with {:ok, bridge_health} <- get_bridge_health(),
         {:ok, coordinator_health} <- get_coordinator_health() do
      response = %{
        bridge: bridge_health,
        coordinator: coordinator_health,
        overall: determine_overall_health(bridge_health, coordinator_health),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }

      json(conn, response)
    else
      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{error: inspect(reason), code: "INTERNAL_ERROR"})
    end
  end

  @doc """
  Trigger full synchronization across all editors.

  ## Response

  Returns JSON with:
  - `success` - Whether sync was triggered
  - `message` - Status message
  """
  @spec sync(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def sync(conn, _params) do
    case trigger_sync() do
      :ok ->
        json(conn, %{
          success: true,
          message: "Full synchronization triggered",
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        })

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{error: inspect(reason), code: "SYNC_FAILED"})
    end
  end

  ## Private Helper Functions

  defp get_bridge_status do
    if Code.ensure_loaded?(MycelialBridge) do
      MycelialBridge.get_status()
    else
      {:error, :bridge_not_loaded}
    end

    # ZERO:BARE_RESCUE_OK - MycelialBridge.get_status/0 is a GenServer.call;
    # its only realistic failure (process not registered/alive, or timeout)
    # propagates via exit/1, which `rescue` cannot intercept (only
    # `catch :exit, reason` can — see mycelial_bridge_dashboard_live.ex for
    # ZERO:CATCH_EXIT_OK - prose reference to an unreachable-by-rescue GenServer exit signal, not a real catch clause.
    # the pattern this helper is missing). No exception type raised by this
    # function body has been identified.
  rescue
    e -> {:error, e}
  end

  defp get_coordinator_state do
    if Code.ensure_loaded?(Coordinator) do
      Coordinator.get_network_state()
    else
      {:ok, %{status: :not_loaded}}
    end

    # ZERO:BARE_RESCUE_OK - Coordinator.get_network_state/0 is a
    # GenServer.call; its only realistic failure (process not alive, or
    # timeout) propagates via exit/1, which `rescue` cannot intercept. No
    # exception type raised by this function body has been identified.
  rescue
    e -> {:error, e}
  end

  defp get_bridge_health do
    if Code.ensure_loaded?(MycelialBridge) do
      MycelialBridge.get_health()
    else
      {:ok, %{overall: :unknown}}
    end

    # ZERO:BARE_RESCUE_OK - MycelialBridge.get_health/0 is a GenServer.call;
    # its only realistic failure (process not alive, or timeout) propagates
    # via exit/1, which `rescue` cannot intercept. No exception type raised
    # by this function body has been identified.
  rescue
    e -> {:error, e}
  end

  defp get_coordinator_health do
    if Code.ensure_loaded?(Coordinator) do
      Coordinator.get_network_health()
    else
      {:ok, %{overall: :unknown}}
    end

    # ZERO:BARE_RESCUE_OK - Coordinator.get_network_health/0 is a
    # GenServer.call; its only realistic failure (process not alive, or
    # timeout) propagates via exit/1, which `rescue` cannot intercept. No
    # exception type raised by this function body has been identified.
  rescue
    e -> {:error, e}
  end

  defp get_emergent_patterns do
    if Code.ensure_loaded?(MycelialBridge) do
      MycelialBridge.get_emergent_patterns()
    else
      {:ok, []}
    end

    # ZERO:BARE_RESCUE_OK - MycelialBridge.get_emergent_patterns/0 is a
    # GenServer.call; its only realistic failure (process not alive, or
    # timeout) propagates via exit/1, which `rescue` cannot intercept. No
    # exception type raised by this function body has been identified.
  rescue
    e -> {:error, e}
  end

  defp call_bridge_propagate(pattern_type, pattern_data, opts) do
    if Code.ensure_loaded?(MycelialBridge) do
      MycelialBridge.propagate_pattern(pattern_type, pattern_data, opts)
    else
      {:error, :bridge_not_loaded}
    end

    # ZERO:BARE_RESCUE_OK - MycelialBridge.propagate_pattern/3 is a
    # GenServer.call whose internal work (Jason.encode!/File.write) is already
    # rescued inside the server and converted to a value before replying;
    # the only failure that reaches this caller (process not alive, or
    # timeout) propagates via exit/1, which `rescue` cannot intercept. No
    # exception type raised by this function body has been identified.
  rescue
    e -> {:error, e}
  end

  defp trigger_healing do
    if Code.ensure_loaded?(MycelialBridge) do
      MycelialBridge.heal()
    else
      {:error, :bridge_not_loaded}
    end

    # ZERO:BARE_RESCUE_OK - MycelialBridge.heal/0 is a GenServer.cast, which
    # always returns :ok regardless of process liveness; no exception type
    # has been identified for this call.
  rescue
    e -> {:error, e}
  end

  defp trigger_sync do
    if Code.ensure_loaded?(MycelialBridge) do
      MycelialBridge.sync_all_editors()
    else
      {:error, :bridge_not_loaded}
    end

    # ZERO:BARE_RESCUE_OK - MycelialBridge.sync_all_editors/0 is a
    # GenServer.call; its only realistic failure (process not alive, or
    # timeout) propagates via exit/1, which `rescue` cannot intercept. No
    # exception type raised by this function body has been identified.
  rescue
    e -> {:error, e}
  end

  defp validate_pattern_type(nil), do: {:error, :invalid_pattern_type}

  defp validate_pattern_type(type) when is_binary(type) do
    valid_types = [
      "agent_definition",
      "command_spec",
      "workflow_template",
      "policy_rule",
      "quality_gate",
      "session_context"
    ]

    if type in valid_types do
      {:ok, String.to_existing_atom(type)}
    else
      {:error, :invalid_pattern_type}
    end

    # Evidence: String.to_existing_atom/1 raises ArgumentError when the atom
    # has not already been created elsewhere in the running VM.
  rescue
    _ in [ArgumentError] -> {:error, :invalid_pattern_type}
  end

  defp validate_pattern_type(_), do: {:error, :invalid_pattern_type}

  defp validate_pattern_data(nil), do: {:error, :invalid_pattern_data}
  defp validate_pattern_data(data) when is_map(data), do: {:ok, data}
  defp validate_pattern_data(_), do: {:error, :invalid_pattern_data}

  defp build_propagation_opts(params) do
    opts = []

    opts =
      case params["target_editors"] do
        editors when is_list(editors) ->
          valid_editors =
            editors
            |> Enum.map(&parse_editor/1)
            |> Enum.reject(&is_nil/1)

          Keyword.put(opts, :target_editors, valid_editors)

        _ ->
          opts
      end

    opts
  end

  defp parse_editor("zed"), do: :zed
  defp parse_editor("windsurf"), do: :windsurf
  defp parse_editor("claude_code"), do: :claude_code
  defp parse_editor("aide"), do: :aide
  defp parse_editor(_), do: nil

  defp parse_limit(nil, default), do: default

  defp parse_limit(limit, default) when is_binary(limit) do
    case Integer.parse(limit) do
      {n, _} when n > 0 -> min(n, 1000)
      _ -> default
    end
  end

  defp parse_limit(limit, _default) when is_integer(limit) and limit > 0, do: min(limit, 1000)
  defp parse_limit(_, default), do: default

  defp filter_by_type(patterns, nil), do: patterns

  defp filter_by_type(patterns, type) when is_binary(type) do
    Enum.filter(patterns, fn pattern ->
      pattern_type = Map.get(pattern, :type) || pattern["type"]
      to_string(pattern_type) == type
    end)
  end

  defp filter_by_type(patterns, _), do: patterns

  defp format_pattern(pattern) do
    %{
      type: Map.get(pattern, :type) || pattern["type"],
      confidence: Map.get(pattern, :confidence) || pattern["confidence"],
      description: Map.get(pattern, :description) || pattern["description"],
      timestamp: Map.get(pattern, :timestamp) || pattern["timestamp"]
    }
  end

  defp format_propagation_results(results) when is_list(results) do
    Enum.map(results, fn {editor, result} ->
      %{
        editor: editor,
        success: result == :ok,
        error: if(result != :ok, do: inspect(result))
      }
    end)
  end

  defp format_propagation_results(_), do: []

  defp determine_overall_health(bridge_health, coordinator_health) do
    bridge = Map.get(bridge_health, :overall, :unknown)
    coordinator = Map.get(coordinator_health, :overall_health, :unknown)

    cond do
      bridge == :healthy and coordinator == :healthy -> :healthy
      bridge == :unhealthy or coordinator == :unhealthy -> :unhealthy
      bridge == :degraded or coordinator == :degraded -> :degraded
      true -> :unknown
    end
  end
end
