defmodule PrismaticWeb.MCP.Auth do
  @moduledoc """
  Shared authentication and authorization logic for MCP controllers.

  Provides plugs and helpers for:
  - Feature flag enforcement (MCP enabled/disabled)
  - Rate limiting (user + IP strategies)
  - Authentication (token-based)
  - Authorization (permission checks)
  - Audit logging

  ## Usage

      defmodule PrismaticWeb.MCP.SomeController do
        use PrismaticWeb, :controller
        import PrismaticWeb.MCP.Auth

        plug :ensure_mcp_enabled
        plug :rate_limit_mcp
        plug :authenticate_mcp when action in [:secure_action]
        plug :authorize_mcp_exec when action in [:exec_action]

        @spec secure_action(term(), term()) :: term()
        def secure_action(conn, _params) do
          # conn.assigns.mcp_user available here
          json(conn, %{user: Map.get(conn.assigns, :mcp_user)})
        end
      end
  """

  import Phoenix.Controller
  import Plug.Conn

  alias Prismatic.MCP.Audit
  alias Prismatic.MCP.Auth, as: AuthService
  alias PrismaticCore.Auth.RateLimiterHelpers

  require Logger

  @doc """
  Plug to ensure MCP functionality is enabled.

  Returns 404 if MCP is disabled in configuration.

  ## Configuration

      config :prismatic, :mcp,
        enabled: true
  """
  @spec ensure_mcp_enabled(term(), term()) :: term()
  def ensure_mcp_enabled(conn, _opts) do
    mcp_config = Application.get_env(:prismatic, :mcp, [])

    if get_config_value(mcp_config, :enabled) do
      conn
    else
      conn
      |> put_status(:not_found)
      |> json(%{error: %{type: "not_found", message: "MCP endpoint not available"}})
      |> halt()
    end
  end

  @doc """
  Plug to apply rate limiting to MCP endpoints.

  Implements multi-strategy rate limiting:
  - **Authenticated users**: 120 req/min by user + 36 req/min by IP (30% of user limit)
  - **Unauthenticated**: 120 req/min by IP only
  - **Test environment**: Bypassed when `require_auth: false`

  Returns 429 Too Many Requests when limit exceeded.

  ## Configuration

      config :prismatic, :mcp,
        rate_limit_max_requests: 120,  # requests per minute
        require_auth: true
  """
  @spec rate_limit_mcp(term(), term()) :: term()
  def rate_limit_mcp(conn, _opts) do
    # Bypass rate limiting in test environment when configured
    env = System.get_env("MIX_ENV") || "dev"

    mcp_config = Application.get_env(:prismatic, :mcp, [])

    if env == "test" and get_config_value(mcp_config, :require_auth) == false do
      conn
    else
      apply_mcp_rate_limiting(conn)
    end
  end

  defp apply_mcp_rate_limiting(conn) do
    # Use multi-strategy rate limiting (user + IP)
    # - If authenticated: primary limit by user, secondary by IP (30% of user limit)
    # - If not authenticated: limit by IP only
    strategies = if Map.get(conn.assigns, :mcp_user), do: [:user, :ip], else: [:ip]

    # MCP endpoints get 120 requests per minute (configurable)
    mcp_rate_config = Application.get_env(:prismatic, :mcp, [])
    max_requests = get_config_value(mcp_rate_config, :rate_limit_max_requests, 120)

    case RateLimiterHelpers.rate_limit_request(conn, "mcp:api",
           strategies: strategies,
           max_requests: max_requests,
           window_ms: 60_000,
           user_multiplier: 1.0,
           ip_multiplier: 0.3
         ) do
      :ok ->
        conn

      {:error, :rate_limited, retry_after_ms} ->
        # Log rate limit event
        Audit.log_rate_limit(%{
          user: Map.get(conn.assigns, :mcp_user),
          endpoint: conn.request_path,
          limit_hit: true,
          retry_after_ms: retry_after_ms
        })

        # Return custom error response with proper Plug.Conn
        conn
        |> put_resp_header("retry-after", to_string(div(retry_after_ms, 1000)))
        |> put_resp_header(
          "x-ratelimit-reset",
          to_string(System.system_time(:second) + div(retry_after_ms, 1000))
        )
        |> put_status(:too_many_requests)
        |> json(%{
          error: %{
            type: "rate_limit_exceeded",
            message: "Rate limit exceeded. Please retry after #{div(retry_after_ms, 1000)} seconds.",
            retry_after_ms: retry_after_ms
          }
        })
        |> halt()

      {:error, :disabled} ->
        # Rate limiting is disabled, allow request
        conn
    end
  end

  @doc """
  Plug to authenticate MCP requests.

  Validates authentication token and assigns user info to conn.assigns.mcp_user.
  Returns 401 Unauthorized if authentication fails.

  ## Configuration

      config :prismatic, :mcp,
        require_auth: true

  ## Connection Assigns

  On successful authentication, assigns:
  - `conn.assigns.mcp_user` - User information map
  """
  @spec authenticate_mcp(term(), term()) :: term()
  def authenticate_mcp(conn, _opts) do
    mcp_auth_config = Application.get_env(:prismatic, :mcp, [])
    require_auth = get_config_value(mcp_auth_config, :require_auth)

    if require_auth do
      case AuthService.authenticate(conn) do
        {:ok, user_info} ->
          assign(conn, :mcp_user, user_info)

        {:error, _reason} ->
          conn
          |> put_status(:unauthorized)
          |> json(%{error: %{type: "unauthorized", message: "Authentication required"}})
          |> halt()
      end
    else
      conn
    end
  end

  @doc """
  Plug to authorize MCP execution permissions.

  Requires `:mcp_user` assign from `authenticate_mcp/2`.
  Returns 403 Forbidden if user lacks execution permissions.

  ## Configuration

      config :prismatic, :mcp,
        require_auth: true

  ## Required Assigns

  - `conn.assigns.mcp_user` - Set by `authenticate_mcp/2`
  """
  @spec authorize_mcp_exec(term(), term()) :: term()
  def authorize_mcp_exec(conn, _opts) do
    mcp_exec_config = Application.get_env(:prismatic, :mcp, [])
    require_auth = get_config_value(mcp_exec_config, :require_auth)

    if require_auth do
      case AuthService.authorize_exec(Map.get(conn.assigns, :mcp_user)) do
        :ok ->
          conn

        {:error, _reason} ->
          conn
          |> put_status(:forbidden)
          |> json(%{error: %{type: "forbidden", message: "Insufficient permissions for exec"}})
          |> halt()
      end
    else
      # Bypass authorization when auth is disabled (test/dev environments)
      conn
    end
  end

  @doc """
  Extract caller information from connection for audit logging.

  Returns map with:
  - `ip` - Client IP address as string
  - `user_agent` - User-Agent header value
  - `user` - Authenticated user info (if available)

  ## Examples

      iex> get_caller_info(conn)
      %{
        ip: "127.0.0.1",
        user_agent: "Mozilla/5.0...",
        user: %{id: "user_123", email: "user@example.com"}
      }
  """
  @spec get_caller_info(term()) :: {:ok, term()} | {:error, term()}
  def get_caller_info(conn) do
    %{
      ip: conn.remote_ip |> :inet.ntoa() |> to_string(),
      user_agent: conn |> get_req_header("user-agent") |> List.first(),
      user: Map.get(conn.assigns, :mcp_user)
    }
  end

  # Helper to get config values from either keyword list or map
  # MCP config can be keyword list (from config files) or map (from runtime)
  defp get_config_value(config, key, default \\ nil)

  defp get_config_value(config, key, default) when is_list(config) do
    Keyword.get(config, key, default)
  end

  defp get_config_value(config, key, default) when is_map(config) do
    Map.get(config, key, default)
  end

  defp get_config_value(nil, _key, default), do: default
end
