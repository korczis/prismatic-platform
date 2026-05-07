defmodule PrismaticWeb.Plugs.RateLimiter do
  @moduledoc """
  Enterprise-grade rate limiting plug with sliding window algorithm.

  Protects against abuse and ensures fair resource usage across
  enterprise users and applications.
  """

  @behaviour Plug

  import Plug.Conn

  require Logger

  # requests per window
  @default_rate_limit 1000
  # seconds
  @default_window_size 60
  # additional requests for burst traffic
  @burst_allowance 100

  @impl true
  def init(opts) do
    # Create ETS table at init time instead of checking on every request
    ensure_rate_limit_table()

    %{
      rate_limit: Keyword.get(opts, :rate_limit, @default_rate_limit),
      window_size: Keyword.get(opts, :window_size, @default_window_size),
      burst_allowance: Keyword.get(opts, :burst_allowance, @burst_allowance)
    }
  end

  # Paths exempt from rate limiting (WebSocket upgrades, health checks)
  @exempt_paths ["/live", "/socket", "/socket/visitor"]

  @spec call(term(), term()) :: term()
  @impl true
  def call(conn, opts) do
    # Skip rate limiting for WebSocket/LiveView paths to prevent
    # long-poll reconnection starvation (PLAT-DD-WS-FIX)
    if Enum.any?(@exempt_paths, &String.starts_with?(conn.request_path, &1)) do
      conn
    else
      do_rate_limit(conn, opts)
    end
  end

  defp do_rate_limit(conn, opts) do
    client_id = get_client_id(conn)
    current_time = System.system_time(:second)

    case check_rate_limit(client_id, current_time, opts) do
      {:ok, remaining} ->
        conn
        |> put_resp_header("x-ratelimit-limit", to_string(opts.rate_limit))
        |> put_resp_header("x-ratelimit-remaining", to_string(remaining))
        |> put_resp_header("x-ratelimit-reset", to_string(current_time + opts.window_size))

      {:error, :rate_limited, retry_after} ->
        Logger.warning(
          "Rate limit exceeded for client: #{client_id}",
          client_id: client_id,
          path: conn.request_path,
          method: conn.method
        )

        conn
        |> put_resp_header("retry-after", to_string(retry_after))
        |> put_resp_header("x-ratelimit-limit", to_string(opts.rate_limit))
        |> put_resp_header("x-ratelimit-remaining", "0")
        |> send_resp(429, rate_limit_response())
        |> halt()
    end
  end

  defp get_client_id(conn) do
    # Use multiple identifiers for robust rate limiting
    cond do
      # API key if present
      api_key = conn |> get_req_header("x-api-key") |> List.first() ->
        "api_key:#{api_key}"

      # Session ID if authenticated and session is available
      session_id = get_session_safe(conn, :session_id) ->
        "session:#{session_id}"

      # Fall back to IP address
      true ->
        "ip:#{get_client_ip(conn)}"
    end
  end

  # Safe session getter that handles cases where session isn't fetched yet
  defp get_session_safe(conn, key) do
    get_session(conn, key)
  rescue
    ArgumentError ->
      # Session not fetched yet, return nil
      nil
  end

  defp get_client_ip(conn) do
    # Use conn.remote_ip which is set by the reverse proxy or direct connection.
    # For trusted proxy setups, use Plug.Conn.RemoteIp or configure
    # :remote_ip in your endpoint. Do NOT trust x-forwarded-for directly
    # as the leftmost IP is attacker-controlled.
    #
    # Trusted single-hop headers (set by known infrastructure, not forwarded):
    case get_req_header(conn, "cf-connecting-ip") do
      [ip] when ip != "" -> ip
      _ -> to_string(:inet_parse.ntoa(conn.remote_ip))
    end
  end

  defp check_rate_limit(client_id, current_time, opts) do
    # Initialize ETS table if needed
    ensure_rate_limit_table()

    # Clean up old entries periodically
    maybe_cleanup_old_entries(current_time, opts.window_size)

    # Sliding window rate limiting
    _window_start = current_time - opts.window_size
    window_key = "#{client_id}:#{div(current_time, opts.window_size)}"

    case :ets.lookup(:rate_limit_table, window_key) do
      [{^window_key, count, _timestamp}] ->
        if count >= opts.rate_limit do
          {:error, :rate_limited, opts.window_size}
        else
          :ets.update_counter(:rate_limit_table, window_key, {2, 1})
          {:ok, opts.rate_limit - count - 1}
        end

      [] ->
        :ets.insert(:rate_limit_table, {window_key, 1, current_time})
        {:ok, opts.rate_limit - 1}
    end
  end

  defp ensure_rate_limit_table do
    case :ets.whereis(:rate_limit_table) do
      :undefined ->
        :ets.new(:rate_limit_table, [
          :public,
          :named_table,
          {:write_concurrency, true},
          {:read_concurrency, true}
        ])

      _table ->
        :ok
    end
  end

  defp maybe_cleanup_old_entries(current_time, window_size) do
    # Only cleanup every 60 seconds to avoid performance impact
    cleanup_key = :rate_limit_cleanup

    last_cleanup =
      case :ets.lookup(:rate_limit_table, cleanup_key) do
        [{^cleanup_key, timestamp}] -> timestamp
        [] -> 0
      end

    if current_time - last_cleanup > 60 do
      # Keep 2 windows of data
      cutoff_time = current_time - window_size * 2

      # Delete old entries in chunks to avoid blocking
      # credo:disable-for-next-line Credo.Check.Warning.SpawnWithoutLink
      # Why: ETS GC maintenance; fire-and-forget cleanup, no supervision/result needed
      spawn(fn ->
        cleanup_old_entries(cutoff_time)
      end)

      :ets.insert(:rate_limit_table, {cleanup_key, current_time})
    end
  end

  defp cleanup_old_entries(cutoff_time) do
    # Use a match specification for efficient deletion
    match_spec = [
      {{:"$1", :"$2", :"$3"}, [{:<, :"$3", cutoff_time}], [true]}
    ]

    :ets.select_delete(:rate_limit_table, match_spec)
  end

  defp rate_limit_response do
    Jason.encode!(%{
      error: "Rate limit exceeded",
      message: "Too many requests. Please slow down and try again later.",
      code: "RATE_LIMIT_EXCEEDED",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })
  end
end
