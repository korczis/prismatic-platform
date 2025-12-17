defmodule PrismaticWeb.Plugs.HawkeyeRateLimiter do
  @moduledoc """
  Token bucket rate limiter using ETS for high performance.

  Limits:
  - 100 requests/min per API key for visitor endpoints
  - 1000 beacon events/hr per domain
  """
  import Phoenix.Controller, only: [json: 2]
  import Plug.Conn

  @visitor_rate_limit_per_minute 100
  @beacon_rate_limit_per_hour 1000
  @ets_table :hawkeye_rate_limits

  def init(opts) do
    # Create ETS table if it doesn't exist
    if :ets.info(@ets_table) == :undefined do
      :ets.new(@ets_table, [:set, :public, :named_table, read_concurrency: true])
    end

    opts
  end

  def call(conn, opts) do
    endpoint_type = Keyword.get(opts, :type, :visitor)

    case endpoint_type do
      :visitor -> check_visitor_rate_limit(conn)
      :beacon -> check_beacon_rate_limit(conn)
      _ -> conn
    end
  end

  # Visitor endpoints - rate limit per API key
  defp check_visitor_rate_limit(conn) do
    case conn.assigns[:api_key] do
      nil ->
        # No API key, no rate limiting (auth plug will handle this)
        conn

      api_key ->
        key = {:visitor, api_key.id}
        limit = api_key.rate_limit_per_minute || @visitor_rate_limit_per_minute
        # 1 minute
        window_ms = 60_000

        case check_rate_limit(key, limit, window_ms) do
          :ok ->
            conn

          {:error, retry_after} ->
            conn
            |> put_resp_header("retry-after", "#{retry_after}")
            |> put_resp_header("x-rate-limit-limit", "#{limit}")
            |> put_resp_header("x-rate-limit-remaining", "0")
            |> put_resp_header("x-rate-limit-reset", "#{System.system_time(:second) + retry_after}")
            |> put_status(429)
            |> json(%{error: "Rate limit exceeded. Please retry after #{retry_after} seconds."})
            |> halt()
        end
    end
  end

  # Beacon endpoints - rate limit per domain
  defp check_beacon_rate_limit(conn) do
    domain = extract_domain(conn)

    case domain do
      nil ->
        conn

      domain ->
        key = {:beacon, domain}
        limit = @beacon_rate_limit_per_hour
        # 1 hour
        window_ms = 3_600_000

        case check_rate_limit(key, limit, window_ms) do
          :ok ->
            conn

          {:error, retry_after} ->
            conn
            |> put_resp_header("retry-after", "#{retry_after}")
            |> put_status(429)
            |> json(%{error: "Rate limit exceeded for domain #{domain}"})
            |> halt()
        end
    end
  end

  # Token bucket implementation using ETS
  defp check_rate_limit(key, limit, window_ms) do
    now = System.system_time(:millisecond)
    window_start = now - window_ms

    case :ets.lookup(@ets_table, key) do
      [] ->
        # First request, initialize bucket
        :ets.insert(@ets_table, {key, [{now, 1}]})
        :ok

      [{^key, requests}] ->
        # Filter out requests outside the window
        recent_requests =
          Enum.filter(requests, fn {timestamp, _count} ->
            timestamp > window_start
          end)

        # Count total requests in window
        total = Enum.reduce(recent_requests, 0, fn {_ts, count}, acc -> acc + count end)

        if total < limit do
          # Add current request
          updated = [{now, 1} | recent_requests]
          :ets.insert(@ets_table, {key, updated})
          :ok
        else
          # Calculate retry after (when oldest request expires)
          {oldest_ts, _} = List.last(recent_requests)
          retry_after = div(oldest_ts + window_ms - now, 1000) + 1
          {:error, retry_after}
        end
    end
  end

  # Extract domain from request params or headers
  defp extract_domain(conn) do
    # Try to get domain from params first
    domain = conn.params["domain"] || conn.params["site_id"]

    # Fallback to referer header
    if domain do
      domain
    else
      case Plug.Conn.get_req_header(conn, "referer") do
        [referer] ->
          URI.parse(referer).host

        _ ->
          nil
      end
    end
  end

  @doc """
  Cleans up old entries from ETS table (should be called periodically).
  """
  def cleanup_old_entries(max_age_ms \\ 7_200_000) do
    now = System.system_time(:millisecond)
    cutoff = now - max_age_ms

    :ets.foldl(
      fn {key, requests}, acc ->
        recent = Enum.filter(requests, fn {timestamp, _} -> timestamp > cutoff end)

        if Enum.empty?(recent) do
          :ets.delete(@ets_table, key)
        else
          :ets.insert(@ets_table, {key, recent})
        end

        acc + 1
      end,
      0,
      @ets_table
    )
  end
end
