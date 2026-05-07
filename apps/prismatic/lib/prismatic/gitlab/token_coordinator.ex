defmodule Prismatic.GitLab.TokenCoordinator do
  @moduledoc """
  MCP-coordinated GitLab token management with security-first design.

  Fixes critical security issues:
  - Eliminates repeated System.get_env calls (caches in MCP Blackboard)
  - Sanitizes all token-related logs
  - Supports token rotation and refresh
  - Provides rate limiting per project
  - Integration with CircuitBreaker for API health
  """

  use GenServer
  require Logger

  alias Prismatic.GitLab.BoundedCoordinator
  alias Prismatic.MCP.Blackboard
  alias Prismatic.Mycelium.MCPBridge

  @token_frame "gitlab:tokens"
  # @rate_limit_frame "gitlab:rate_limits"  # Reserved for future rate limit persistence
  # 1 hour token cache
  @cache_ttl 3600
  # 60 second rate window
  @rate_window 60
  @max_requests_per_minute 100
  # @token_refresh_threshold 300  # Reserved for proactive token refresh

  defstruct [
    :token_cache,
    :rate_limiters,
    :last_health_check,
    :circuit_status
  ]

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get cached GitLab token with automatic refresh.

  This replaces all direct System.get_env("GITLAB_TOKEN") calls.
  """
  def get_token(project_id \\ :default) do
    BoundedCoordinator.safe_call(__MODULE__, {:get_token, project_id})
  end

  @doc """
  Track API request for rate limiting.

  Must be called after every GitLab API request.
  """
  def track_request(project_id \\ :default) do
    GenServer.cast(__MODULE__, {:track_request, project_id})
  end

  @doc """
  Check if request is allowed under rate limits.

  Call before making GitLab API requests.
  """
  def check_rate_limit(project_id \\ :default) do
    BoundedCoordinator.safe_call(__MODULE__, {:check_rate_limit, project_id})
  end

  @doc """
  Force token refresh (for rotation scenarios).
  """
  def refresh_token(project_id \\ :default) do
    GenServer.cast(__MODULE__, {:refresh_token, project_id})
  end

  @doc """
  Get sanitized status for monitoring (no tokens exposed).
  """
  def get_status do
    BoundedCoordinator.safe_call(__MODULE__, :get_status)
  end

  # GenServer Implementation

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      token_cache: %{},
      rate_limiters: %{},
      last_health_check: DateTime.utc_now() |> DateTime.truncate(:second),
      circuit_status: :closed
    }

    # Initialize MCP Blackboard frames
    ensure_frames_exist()

    # Schedule health check
    schedule_health_check()

    Logger.info("[TokenCoordinator] Started with MCP Blackboard integration")

    {:ok, state}
  end

  @impl true
  def handle_call({:get_token, project_id}, _from, state) do
    case get_cached_token_safe(project_id, state) do
      {:ok, token, new_state} ->
        {:reply, {:ok, token}, new_state}

      {:error, reason, new_state} ->
        Logger.error(
          "[TokenCoordinator] Failed to get token for #{inspect(project_id)}: #{inspect(reason)}"
        )

        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call({:check_rate_limit, project_id}, _from, state) do
    case check_project_rate_limit(project_id, state) do
      {:ok, :allowed, new_state} ->
        {:reply, {:ok, :allowed}, new_state}

      {:error, :rate_limited, new_state} ->
        Logger.warning(
          "[TokenCoordinator] Rate limit exceeded for project: #{inspect(project_id)}"
        )

        {:reply, {:error, :rate_limited}, new_state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    # Return sanitized status (no tokens!)
    status = %{
      cached_projects: Map.keys(state.token_cache),
      rate_limiters_count: map_size(state.rate_limiters),
      last_health_check: state.last_health_check,
      circuit_status: state.circuit_status
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_cast({:track_request, project_id}, state) do
    new_state = update_rate_limiter(project_id, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:refresh_token, project_id}, state) do
    new_state = force_token_refresh(project_id, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:health_check, state) do
    new_state = perform_health_check(state)
    schedule_health_check()
    {:noreply, new_state}
  end

  # Private functions

  defp get_cached_token_safe(project_id, state) do
    case Map.get(state.token_cache, project_id) do
      %{token: token, expires_at: expires_at} = _cache_entry ->
        if DateTime.compare(DateTime.utc_now(), expires_at) == :lt do
          # Token still valid
          {:ok, token, state}
        else
          # Token expired - refresh
          refresh_token_from_env(project_id, state)
        end

      nil ->
        # No cached token - fetch from env
        refresh_token_from_env(project_id, state)
    end
  end

  defp refresh_token_from_env(project_id, state) do
    env_var =
      case project_id do
        :default -> "GITLAB_TOKEN"
        project when is_binary(project) -> "GITLAB_TOKEN_#{String.upcase(project)}"
        _ -> "GITLAB_TOKEN"
      end

    case System.get_env(env_var) do
      nil ->
        {:error, :token_not_configured, state}

      token when is_binary(token) and byte_size(token) > 0 ->
        # Cache token with TTL
        cache_entry = %{
          token: token,
          created_at: DateTime.utc_now() |> DateTime.truncate(:second),
          expires_at: DateTime.add(DateTime.utc_now(), @cache_ttl, :second),
          project_id: project_id
        }

        # Store in MCP Blackboard (without exposing token in logs)
        store_token_metadata_in_blackboard(project_id, cache_entry)

        new_cache = Map.put(state.token_cache, project_id, cache_entry)
        new_state = %{state | token_cache: new_cache}

        # Log success without exposing token
        Logger.info("[TokenCoordinator] Token refreshed for project: #{inspect(project_id)}")

        {:ok, token, new_state}

      _ ->
        {:error, :invalid_token, state}
    end
  end

  defp check_project_rate_limit(project_id, state) do
    rate_limiter =
      Map.get(state.rate_limiters, project_id, %{
        requests: [],
        last_reset: DateTime.utc_now() |> DateTime.truncate(:second)
      })

    now = DateTime.utc_now() |> DateTime.truncate(:second)
    window_start = DateTime.add(now, -@rate_window, :second)

    # Remove requests outside the window
    recent_requests =
      Enum.filter(rate_limiter.requests, fn timestamp ->
        DateTime.compare(timestamp, window_start) == :gt
      end)

    if Enum.count(recent_requests) < @max_requests_per_minute do
      # Update rate limiter
      updated_limiter = %{rate_limiter | requests: recent_requests}
      new_limiters = Map.put(state.rate_limiters, project_id, updated_limiter)
      new_state = %{state | rate_limiters: new_limiters}

      {:ok, :allowed, new_state}
    else
      # Rate limited
      broadcast_rate_limit_warning(project_id)
      {:error, :rate_limited, state}
    end
  end

  defp update_rate_limiter(project_id, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    updated_limiter =
      case Map.get(state.rate_limiters, project_id) do
        nil ->
          %{requests: [now], last_reset: now}

        existing ->
          %{existing | requests: [now | existing.requests]}
      end

    new_limiters = Map.put(state.rate_limiters, project_id, updated_limiter)
    %{state | rate_limiters: new_limiters}
  end

  defp force_token_refresh(project_id, state) do
    # Remove from cache to force refresh
    new_cache = Map.delete(state.token_cache, project_id)
    new_state = %{state | token_cache: new_cache}

    Logger.info("[TokenCoordinator] Forced token refresh for project: #{inspect(project_id)}")
    new_state
  end

  defp perform_health_check(state) do
    # Check GitLab API health
    health_status = check_gitlab_api_health()

    # Update circuit status
    new_circuit_status =
      case health_status do
        :healthy -> :closed
        :degraded -> :half_open
        :unhealthy -> :open
      end

    # Broadcast health change if different
    if new_circuit_status != state.circuit_status do
      broadcast_health_change(state.circuit_status, new_circuit_status)
    end

    # Store health status in MCP Blackboard
    health_data = %{
      status: health_status,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      circuit_status: new_circuit_status
    }

    try do
      Blackboard.put("gitlab", "health", health_data, ttl: 120)
    rescue
      error ->
        Logger.debug("[TokenCoordinator] Could not store health in blackboard: #{inspect(error)}")
    end

    %{
      state
      | circuit_status: new_circuit_status,
        last_health_check: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp check_gitlab_api_health do
    # Simple health check - try to fetch user info with timeout
    case get_cached_token_safe(:default, %{token_cache: %{}, rate_limiters: %{}}) do
      {:ok, token, _state} ->
        try do
          headers = [{"PRIVATE-TOKEN", token}]

          case Req.get("https://gitlab.com/api/v4/user",
                 headers: headers,
                 receive_timeout: 10_000
               ) do
            {:ok, %{status: 200}} -> :healthy
            {:ok, %{status: status}} when status in 400..499 -> :degraded
            {:ok, _} -> :unhealthy
            {:error, _} -> :unhealthy
          end
        rescue
          _ -> :unhealthy
        end

      _ ->
        :unhealthy
    end
  end

  defp store_token_metadata_in_blackboard(project_id, cache_entry) do
    # Store metadata WITHOUT the actual token
    metadata = %{
      project_id: project_id,
      created_at: cache_entry.created_at,
      expires_at: cache_entry.expires_at,
      token_length: String.length(cache_entry.token),
      token_prefix: String.slice(cache_entry.token, 0, 8) <> "..."
    }

    try do
      Blackboard.put(@token_frame, "#{project_id}", metadata, ttl: @cache_ttl)
    rescue
      error ->
        Logger.debug("[TokenCoordinator] Could not store metadata: #{inspect(error)}")
    end
  end

  defp broadcast_rate_limit_warning(project_id) do
    try do
      MCPBridge.emit_signal_to_mcp(:gitlab_rate_warning, :moderate, %{
        project_id: project_id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    rescue
      _ ->
        # Graceful degradation if MCPBridge unavailable
        Logger.debug("[TokenCoordinator] Could not broadcast rate warning")
    end
  end

  defp broadcast_health_change(old_status, new_status) do
    Logger.info("[TokenCoordinator] GitLab health changed: #{old_status} -> #{new_status}")

    try do
      MCPBridge.emit_signal_to_mcp(:gitlab_health_change, :strong, %{
        old_status: old_status,
        new_status: new_status,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    rescue
      _ ->
        Logger.debug("[TokenCoordinator] Could not broadcast health change")
    end
  end

  defp ensure_frames_exist do
    # MCP Blackboard auto-creates frames on first put
    Logger.debug("[TokenCoordinator] MCP Blackboard frames will be auto-created")
  end

  defp schedule_health_check do
    # Every minute
    Process.send_after(self(), :health_check, 60_000)
  end
end
