defmodule PrismaticWeb.Plugs.LLMRateLimit do
  @moduledoc """
  Plug for rate limiting LLM requests.

  This plug enforces rate limits on LLM API endpoints using the RateLimiter module.
  Returns HTTP 429 Too Many Requests when limits are exceeded.

  ## Usage

  Add to router pipeline:

      pipeline :llm_api do
        plug PrismaticWeb.Plugs.LLMRateLimit
      end

  Or use in specific routes:

      scope "/llm", PrismaticWeb do
        pipe_through [:api, PrismaticWeb.Plugs.LLMRateLimit]

        post "/chat", LLMController, :chat
        get "/models", LLMController, :models
      end

  ## Headers

  The plug adds the following response headers:

  - `X-RateLimit-Limit` - Maximum requests per window
  - `X-RateLimit-Remaining` - Remaining requests in current window
  - `X-RateLimit-Reset` - Unix timestamp when limit resets
  - `Retry-After` - Seconds to wait before retrying (on 429 only)

  ## Configuration

  Inherits configuration from `PrismaticWeb.LLM.RateLimiter`:

      config :prismatic_web, PrismaticWeb.LLM.RateLimiter,
        enabled: true,
        per_user_limit: 100,
        per_ip_limit: 1000

  ## Response

  When rate limited, returns:

      {
        "error": "rate_limited",
        "message": "Too many requests. Please try again in 60 seconds.",
        "retry_after": 60,
        "limit": 100,
        "remaining": 0
      }
  """

  @behaviour Plug

  import Plug.Conn

  alias PrismaticWeb.LLM.RateLimiter

  require Logger

  @impl true
  def init(opts), do: opts

  @impl true
  @spec call(term(), term()) :: term()
  def call(conn, _opts) do
    user_id = get_user_id(conn)
    ip_address = get_ip_address(conn)

    case RateLimiter.check_rate_limit(user_id, ip_address) do
      :ok ->
        # Request allowed - add rate limit headers
        add_rate_limit_headers(conn, user_id, ip_address)

      {:error, :rate_limited, retry_after} ->
        # Rate limited - return 429
        handle_rate_limited(conn, user_id, ip_address, retry_after)
    end
  end

  # ----------------------------------------------------------------------------
  # Private Functions
  # ----------------------------------------------------------------------------

  defp get_user_id(conn) do
    # Try to extract user ID from various sources
    cond do
      # Check session
      Map.has_key?(conn.assigns, :current_user) ->
        conn.assigns.current_user.id

      # Check JWT token
      Map.has_key?(conn.assigns, :user_id) ->
        conn.assigns.user_id

        # Check basic auth
        case get_req_header(conn, "authorization") do
          ["Basic " <> _credentials] ->
            # Extract username from basic auth
            extract_basic_auth_username(conn)

          ["Bearer " <> token] ->
            # Use token hash as user identifier
            :sha256 |> :crypto.hash(token) |> Base.encode16(case: :lower)

          _ ->
            nil
        end

      true ->
        nil
    end
  end

  defp extract_basic_auth_username(conn) do
    case get_req_header(conn, "authorization") do
      ["Basic " <> credentials] ->
        case Base.decode64(credentials) do
          {:ok, decoded} ->
            decoded
            |> String.split(":", parts: 2)
            |> List.first()

          _ ->
            nil
        end

      _ ->
        nil
    end
  end

  defp get_ip_address(conn) do
    # Check for forwarded IP (behind proxy)
    case get_req_header(conn, "x-forwarded-for") do
      [ip | _] ->
        # Take first IP from comma-separated list
        ip
        |> String.split(",", parts: 2)
        |> List.first()
        |> String.trim()

      [] ->
        # Use direct connection IP
        conn.remote_ip
        |> :inet.ntoa()
        |> to_string()
    end
  end

  defp add_rate_limit_headers(conn, user_id, ip_address) do
    # Get current bucket status
    status =
      if user_id do
        RateLimiter.get_user_status(user_id)
      else
        RateLimiter.get_ip_status(ip_address)
      end

    # Calculate reset timestamp (1 minute from last refill)
    reset_timestamp =
      if status.last_refill do
        status.last_refill
        |> DateTime.add(60, :second)
        |> DateTime.to_unix()
      else
        DateTime.utc_now()
        |> DateTime.truncate(:second)
        |> DateTime.add(60, :second)
        |> DateTime.to_unix()
      end

    conn
    |> put_resp_header("x-ratelimit-limit", Integer.to_string(status.limit))
    |> put_resp_header("x-ratelimit-remaining", Integer.to_string(max(status.tokens, 0)))
    |> put_resp_header("x-ratelimit-reset", Integer.to_string(reset_timestamp))
  end

  defp handle_rate_limited(conn, user_id, ip_address, retry_after) do
    Logger.warning(
      "[RateLimiter] Request blocked - user: #{inspect(user_id)}, ip: #{ip_address}, retry_after: #{retry_after}s"
    )

    # Get limit for response
    limit =
      if user_id do
        :prismatic_web
        |> Application.get_env(RateLimiter, [])
        |> Keyword.get(:per_user_limit, 100)
      else
        :prismatic_web
        |> Application.get_env(RateLimiter, [])
        |> Keyword.get(:per_ip_limit, 1000)
      end

    error_response = %{
      error: "rate_limited",
      message: "Too many requests. Please try again in #{retry_after} seconds.",
      retry_after: retry_after,
      limit: limit,
      remaining: 0
    }

    conn
    |> put_resp_header("retry-after", Integer.to_string(retry_after))
    |> put_resp_header("x-ratelimit-limit", Integer.to_string(limit))
    |> put_resp_header("x-ratelimit-remaining", "0")
    |> put_resp_header(
      "x-ratelimit-reset",
      DateTime.utc_now()
      |> DateTime.truncate(:second)
      |> DateTime.add(retry_after, :second)
      |> DateTime.to_unix()
      |> Integer.to_string()
    )
    |> put_resp_content_type("application/json")
    |> send_resp(429, Jason.encode!(error_response))
    |> halt()
  end
end
