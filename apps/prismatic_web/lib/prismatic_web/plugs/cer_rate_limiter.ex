defmodule PrismaticWeb.Plugs.CerRateLimiter do
  @moduledoc """
  Rate limiting plug for CER API endpoints.

  Implements sliding window rate limiting with per-client and per-endpoint limits.

  ## Configuration

  Configure rate limits in your config:

      config :prismatic_cer, :rate_limits,
        default: 100,           # Default requests per minute
        screen: 100,            # Employee screening
        screen_batch: 10,       # Batch screening
        vet: 50,                # Supplier vetting
        report: 20              # Report generation

  ## Usage

  Add to your router pipeline after authentication:

      pipeline :cer_api do
        plug PrismaticWeb.Plugs.CerApiAuth
        plug PrismaticWeb.Plugs.CerRateLimiter
      end

  ## Rate Limit Headers

  Responses include rate limit information:
  - `X-RateLimit-Limit` - Maximum requests allowed
  - `X-RateLimit-Remaining` - Requests remaining in window
  - `X-RateLimit-Reset` - Unix timestamp when window resets
  """

  @behaviour Plug

  import Plug.Conn

  require Logger

  # Default rate limits per minute
  @default_limits %{
    default: 100,
    screen: 100,
    screen_batch: 10,
    vet: 50,
    report: 20,
    # Health checks are more permissive
    health: 1000
  }

  # Window size in seconds (1 minute)
  @window_size 60

  @impl true
  def init(opts) do
    %{
      endpoint: Keyword.get(opts, :endpoint),
      limit_override: Keyword.get(opts, :limit)
    }
  end

  @impl true
  def call(conn, opts) do
    client_id = conn.assigns[:cer_client_id] || get_client_identifier(conn)
    client_limit = conn.assigns[:cer_rate_limit] || @default_limits.default
    endpoint = opts.endpoint || detect_endpoint(conn)
    endpoint_limit = opts.limit_override || get_endpoint_limit(endpoint)

    # Use the more restrictive limit
    effective_limit = min(client_limit, endpoint_limit)

    case check_rate_limit(client_id, endpoint, effective_limit) do
      {:ok, remaining, reset_at} ->
        put_rate_limit_headers(conn, effective_limit, remaining, reset_at)

      {:error, :rate_limited, reset_at} ->
        rate_limited(conn, effective_limit, reset_at)
    end
  end

  defp get_client_identifier(conn) do
    # Use IP address as fallback identifier
    forwarded_for = get_req_header(conn, "x-forwarded-for")

    case forwarded_for do
      [ips] ->
        ips |> String.split(",") |> List.first() |> String.trim()

      _ ->
        conn.remote_ip
        |> :inet.ntoa()
        |> to_string()
    end
  end

  defp detect_endpoint(conn) do
    case {conn.method, conn.path_info} do
      {"POST", ["api", "cer", "screen", "batch"]} -> :screen_batch
      {"POST", ["api", "cer", "screen"]} -> :screen
      {"POST", ["api", "cer", "vet"]} -> :vet
      {"POST", ["api", "cer", "reports"]} -> :report
      {"POST", ["api", "cer", "risk"]} -> :vet
      {"GET", ["api", "cer", "health"]} -> :health
      {"GET", ["api", "cer", "screenings", _]} -> :screen
      {"GET", ["api", "cer", "vettings", _]} -> :vet
      _ -> :default
    end
  end

  defp get_endpoint_limit(endpoint) do
    configured = Application.get_env(:prismatic_cer, :rate_limits, %{})

    case Map.get(configured, endpoint) do
      nil -> Map.get(@default_limits, endpoint, @default_limits.default)
      limit -> limit
    end
  end

  defp check_rate_limit(client_id, endpoint, limit) do
    key = "cer_rate:#{client_id}:#{endpoint}"
    now = System.system_time(:second)
    window_start = now - @window_size

    # Use ETS for rate limiting storage
    ensure_table_exists()

    # Clean old entries and count current window
    current_count = get_and_cleanup_count(key, window_start)

    if current_count >= limit do
      reset_at = window_start + @window_size
      {:error, :rate_limited, reset_at}
    else
      # Record this request
      record_request(key, now)
      remaining = limit - current_count - 1
      reset_at = window_start + @window_size
      {:ok, remaining, reset_at}
    end
  end

  defp ensure_table_exists do
    case :ets.whereis(:cer_rate_limits) do
      :undefined ->
        :ets.new(:cer_rate_limits, [:named_table, :public, :bag])

      _ ->
        :ok
    end
  rescue
    ArgumentError ->
      # Table already exists, ignore
      :ok
  end

  defp get_and_cleanup_count(key, window_start) do
    # Get all entries for this key
    entries = :ets.lookup(:cer_rate_limits, key)

    # Filter to current window and count
    valid_entries =
      Enum.filter(entries, fn {_k, timestamp} ->
        timestamp >= window_start
      end)

    # Clean up old entries
    old_entries = entries -- valid_entries

    for entry <- old_entries do
      :ets.delete_object(:cer_rate_limits, entry)
    end

    length(valid_entries)
  rescue
    ArgumentError ->
      # Table doesn't exist yet
      0
  end

  defp record_request(key, timestamp) do
    :ets.insert(:cer_rate_limits, {key, timestamp})
  rescue
    ArgumentError ->
      # Table doesn't exist, create it and retry
      ensure_table_exists()
      :ets.insert(:cer_rate_limits, {key, timestamp})
  end

  defp put_rate_limit_headers(conn, limit, remaining, reset_at) do
    conn
    |> put_resp_header("x-ratelimit-limit", to_string(limit))
    |> put_resp_header("x-ratelimit-remaining", to_string(max(0, remaining)))
    |> put_resp_header("x-ratelimit-reset", to_string(reset_at))
  end

  defp rate_limited(conn, limit, reset_at) do
    retry_after = max(0, reset_at - System.system_time(:second))

    Logger.warning("[CerRateLimiter] Rate limit exceeded",
      client_id: conn.assigns[:cer_client_id],
      path: conn.request_path,
      limit: limit
    )

    conn
    |> put_status(429)
    |> put_resp_header("retry-after", to_string(retry_after))
    |> put_resp_header("x-ratelimit-limit", to_string(limit))
    |> put_resp_header("x-ratelimit-remaining", "0")
    |> put_resp_header("x-ratelimit-reset", to_string(reset_at))
    |> put_resp_content_type("application/json")
    |> send_resp(
      429,
      Jason.encode!(%{
        error: "Too Many Requests",
        message: "Rate limit exceeded. Please retry after #{retry_after} seconds.",
        code: "CER_RATE_001",
        retry_after: retry_after
      })
    )
    |> halt()
  end
end
