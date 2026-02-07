defmodule AppAiDriftWeb.Plugs.RateLimiter do
  @moduledoc """
  Token bucket rate limiting plug for AI Drift.

  Implements token bucket algorithm with:
  - Configurable rate limits per endpoint
  - ETS-based token storage
  - Automatic token refill
  - Per-IP and per-user limiting
  - Bypass for whitelisted IPs
  """

  import Plug.Conn
  require Logger

  @type conn :: Plug.Conn.t()
  @type opts :: keyword()
  @type bucket_key :: {String.t(), String.t()}

  # Default rate limits
  @default_requests_per_minute 60
  @default_burst_size 10
  @ets_table :ai_drift_rate_limiter

  def init(opts) do
    # Ensure ETS table exists
    ensure_ets_table()

    # Parse options
    %{
      requests_per_minute: Keyword.get(opts, :requests_per_minute, @default_requests_per_minute),
      burst_size: Keyword.get(opts, :burst_size, @default_burst_size),
      # :ip, :user, or :combined
      key_type: Keyword.get(opts, :key_type, :ip),
      whitelist: Keyword.get(opts, :whitelist, [])
    }
  end

  @spec call(conn(), map()) :: conn()
  def call(conn, opts) do
    # Check if rate limiting is enabled
    if rate_limiting_enabled?() do
      apply_rate_limit(conn, opts)
    else
      conn
    end
  end

  @spec apply_rate_limit(conn(), map()) :: conn()
  defp apply_rate_limit(conn, opts) do
    # Get the rate limit key
    key = get_rate_limit_key(conn, opts.key_type)

    # Check whitelist
    if whitelisted?(key, opts.whitelist) do
      conn
    else
      # Check and consume tokens
      case consume_token(key, opts) do
        {:ok, tokens_remaining} ->
          conn
          |> put_resp_header("x-ratelimit-limit", to_string(opts.requests_per_minute))
          |> put_resp_header("x-ratelimit-remaining", to_string(tokens_remaining))
          |> put_resp_header("x-ratelimit-reset", to_string(next_reset_time()))

        {:error, :rate_limited, retry_after} ->
          reject_rate_limited(conn, retry_after)
      end
    end
  end

  @spec get_rate_limit_key(conn(), atom()) :: bucket_key()
  defp get_rate_limit_key(conn, :ip) do
    ip = get_client_ip(conn)
    {"ip", ip}
  end

  defp get_rate_limit_key(conn, :user) do
    user = Map.get(conn.assigns, :current_user, "anonymous")
    {"user", to_string(user)}
  end

  defp get_rate_limit_key(conn, :combined) do
    ip = get_client_ip(conn)
    user = Map.get(conn.assigns, :current_user, "anonymous")
    {"combined", "#{user}:#{ip}"}
  end

  @spec get_client_ip(conn()) :: String.t()
  defp get_client_ip(conn) do
    # Check X-Forwarded-For header first (for proxies)
    case get_req_header(conn, "x-forwarded-for") do
      [forwarded | _] ->
        # Take the first IP from the list
        forwarded
        |> String.split(",")
        |> List.first()
        |> String.trim()

      [] ->
        # Fall back to remote_ip
        conn.remote_ip
        |> :inet.ntoa()
        |> to_string()
    end
  end

  @spec consume_token(bucket_key(), map()) ::
          {:ok, integer()} | {:error, :rate_limited, integer()}
  defp consume_token(key, opts) do
    now = System.system_time(:millisecond)
    # tokens per millisecond
    refill_rate = opts.requests_per_minute / 60_000
    max_tokens = opts.burst_size

    case :ets.lookup(@ets_table, key) do
      [] ->
        # First request, initialize bucket
        tokens = max_tokens - 1
        :ets.insert(@ets_table, {key, tokens, now})
        {:ok, tokens}

      [{^key, current_tokens, last_refill}] ->
        # Calculate tokens to add based on time passed
        time_passed = now - last_refill
        tokens_to_add = time_passed * refill_rate
        new_tokens = min(current_tokens + tokens_to_add, max_tokens)

        if new_tokens >= 1 do
          # Consume one token
          remaining = new_tokens - 1
          :ets.insert(@ets_table, {key, remaining, now})
          {:ok, trunc(remaining)}
        else
          # Rate limited - calculate retry after
          tokens_needed = 1 - new_tokens
          retry_after_ms = tokens_needed / refill_rate
          retry_after_seconds = ceil(retry_after_ms / 1000)
          {:error, :rate_limited, retry_after_seconds}
        end
    end
  end

  @spec whitelisted?(bucket_key(), list()) :: boolean()
  defp whitelisted?({_type, identifier}, whitelist) do
    identifier in whitelist
  end

  @spec reject_rate_limited(conn(), integer()) :: conn()
  defp reject_rate_limited(conn, retry_after) do
    Logger.warning("Rate limit exceeded",
      path: conn.request_path,
      method: conn.method,
      client: get_client_ip(conn)
    )

    conn
    |> put_status(429)
    |> put_resp_header("retry-after", to_string(retry_after))
    |> put_resp_header("x-ratelimit-limit", "0")
    |> put_resp_header("x-ratelimit-remaining", "0")
    |> put_resp_header("x-ratelimit-reset", to_string(next_reset_time()))
    |> put_resp_content_type("application/json")
    |> send_resp(
      429,
      Jason.encode!(%{
        error: "Too Many Requests",
        message: "Rate limit exceeded. Please retry after #{retry_after} seconds.",
        retry_after: retry_after,
        timestamp: DateTime.utc_now()
      })
    )
    |> halt()
  end

  @spec next_reset_time() :: integer()
  defp next_reset_time do
    # Next minute boundary
    now = System.system_time(:second)
    now + (60 - rem(now, 60))
  end

  @spec ensure_ets_table() :: :ok
  defp ensure_ets_table do
    case :ets.whereis(@ets_table) do
      :undefined ->
        :ets.new(@ets_table, [
          :set,
          :public,
          :named_table,
          {:read_concurrency, true},
          {:write_concurrency, true}
        ])

        Logger.info("Created ETS table for rate limiting: #{@ets_table}")
        schedule_cleanup()
        :ok

      _tid ->
        :ok
    end
  end

  @spec schedule_cleanup() :: reference()
  defp schedule_cleanup do
    # Clean up old entries every 5 minutes
    Process.send_after(self(), :cleanup_old_entries, 5 * 60 * 1000)
  end

  @spec rate_limiting_enabled?() :: boolean()
  defp rate_limiting_enabled? do
    System.get_env("AI_DRIFT_RATE_LIMITING") != "false"
  end

  # Cleanup process for old entries
  def handle_info(:cleanup_old_entries, state) do
    now = System.system_time(:millisecond)
    # 10 minutes ago
    cutoff = now - 10 * 60 * 1000

    # Delete entries older than cutoff
    :ets.select_delete(@ets_table, [
      {{:_, :_, :"$1"}, [{:<, :"$1", cutoff}], [true]}
    ])

    schedule_cleanup()
    {:noreply, state}
  end
end
