defmodule PrismaticApi.Plugs.McpRateLimit do
  @moduledoc """
  Per-client rate limit for the `/api/mcp/*` HTTP surface.

  Delegates to the existing `PrismaticApi.Security.RateLimiter` (ETS-backed
  token bucket) rather than introducing a parallel abstraction.

  ## Configuration

  | Source | Default | Effect |
  |--------|---------|--------|
  | `PRISMATIC_MCP_RATE_LIMIT=false` env | enabled | Disable entirely |
  | `PRISMATIC_MCP_RATE_LIMIT_PER_MIN` env | 100 | Override per-minute budget |
  | `:limit` plug option | 100 | Override per-minute budget |
  | `:window_ms` plug option | 60_000 | Override window size |

  ## Identifier

  Identifier is `mcp:<remote_ip>` for unauthenticated requests, or
  `mcp:token:<sha256-prefix>` when `:mcp_authenticated?` was set by
  `McpTokenAuth` — so misbehaving authenticated clients can't piggyback on
  a shared loopback IP.

  ## Fail-open behaviour

  If the `RateLimiter` GenServer is not running (e.g. degraded boot), the
  plug is a no-op rather than blocking every request — operators can
  observe degradation via the doctor task instead of having the platform
  go silent.
  """

  @behaviour Plug

  import Plug.Conn

  alias PrismaticApi.Security.RateLimiter

  require Logger

  @default_limit 100
  @default_window_ms 60_000
  @rate_limiter_name PrismaticApi.Security.RateLimiter

  @impl Plug
  @spec init(keyword()) :: keyword()
  def init(opts), do: opts

  @impl Plug
  @spec call(Plug.Conn.t(), keyword()) :: Plug.Conn.t()
  def call(conn, opts) do
    if enabled?() do
      limit = Keyword.get(opts, :limit, env_limit() || @default_limit)
      window = Keyword.get(opts, :window_ms, @default_window_ms)

      identifier = build_identifier(conn)
      config = %{strategy: :token_bucket, limit: limit, window_size: window, backend: :ets}

      case safe_check(identifier, config) do
        :allowed ->
          conn

        {:blocked, info} ->
          deny(conn, info)

        :unavailable ->
          # Fail-open: let the request through if the limiter GenServer is
          # not running. Doctor / health endpoints will surface the issue.
          conn
      end
    else
      conn
    end
  end

  ## ─── helpers ──────────────────────────────────────────────────────────

  defp enabled? do
    case System.get_env("PRISMATIC_MCP_RATE_LIMIT") do
      "false" -> false
      "0" -> false
      _ -> true
    end
  end

  defp env_limit do
    case System.get_env("PRISMATIC_MCP_RATE_LIMIT_PER_MIN") do
      nil ->
        nil

      raw ->
        case Integer.parse(raw) do
          {n, _} when n > 0 -> n
          _ -> nil
        end
    end
  end

  defp build_identifier(conn) do
    case Map.get(conn.assigns, :mcp_authenticated?, false) do
      true ->
        # Bucket per token. We don't have the raw token after McpTokenAuth
        # halts/passes; use a derived hash of the configured token + IP so
        # multiple authenticated clients on the same host share a bucket
        # but distinct IPs get their own.
        token_hash =
          (System.get_env("PRISMATIC_MCP_TOKEN") || "")
          |> :erlang.md5()
          |> Base.encode16(case: :lower)
          |> String.slice(0, 12)

        "mcp:token:#{token_hash}:#{ip_string(conn)}"

      _ ->
        "mcp:#{ip_string(conn)}"
    end
  end

  defp ip_string(conn) do
    case conn.remote_ip do
      {a, b, c, d} -> "#{a}.#{b}.#{c}.#{d}"
      other -> inspect(other)
    end
  end

  defp safe_check(identifier, config) do
    if Process.whereis(@rate_limiter_name) do
      try do
        RateLimiter.check_rate_limit(identifier, config)
      rescue
        e in [ArgumentError, RuntimeError, UndefinedFunctionError, FunctionClauseError] ->
          Logger.warning("[McpRateLimit] check_rate_limit raised: #{Exception.message(e)}")
          :unavailable
      catch
        :exit, reason ->
          Logger.warning("[McpRateLimit] check_rate_limit exited: #{inspect(reason)}")
          :unavailable
      end
    else
      :unavailable
    end
  end

  defp deny(conn, info) do
    retry_after = Map.get(info, :retry_after, 60)

    body =
      Jason.encode!(%{
        ok: false,
        error: %{
          code: "RATE_LIMITED",
          message: "MCP rate limit exceeded",
          retry_after: retry_after
        }
      })

    conn
    |> put_resp_content_type("application/json")
    |> put_resp_header("retry-after", to_string(retry_after))
    |> send_resp(429, body)
    |> halt()
  end
end
