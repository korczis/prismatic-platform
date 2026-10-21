defmodule Prismatic.MCP.RateLimiter do
  @moduledoc """
  ETS-based sliding window rate limiter for MCP endpoints.

  Implements token bucket algorithm with sliding window for accurate rate limiting:
  - Per-IP rate limiting
  - Per-user rate limiting (if authenticated)
  - Configurable window and max requests
  - Automatic cleanup of old entries
  - Distributed-ready design

  ## Algorithm

  Uses a sliding window approach:
  1. Record timestamp of each request in ETS
  2. Count requests within the window (now - window_ms)
  3. Allow if count < max, deny otherwise
  4. Cleanup old entries periodically

  ## Configuration

      config :prismatic, :mcp,
        rate_limit: %{
          window_ms: 60_000,  # 1 minute window
          max: 120            # 120 requests per window
        }

  ## Examples

      # Check rate limit
      case RateLimiter.check_rate_limit(identifier) do
        :ok -> # Allow request
        {:error, :rate_limit_exceeded, retry_after_ms} -> # Deny
      end
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  invariant(:rate_limit_non_negative,
    level: :L1,
    description: "Rate limit counters are always non-negative",
    verification: :test
  )

  invariant(:token_replenishment_bounded,
    level: :L1,
    description: "Token replenishment does not exceed maximum capacity",
    verification: :test
  )

  require Logger

  @table_name :mcp_rate_limiter
  @cleanup_interval :timer.minutes(1)

  @type rate_limit_identifier :: String.t()
  @type result :: :ok | {:error, :rate_limit_exceeded, retry_after_ms :: pos_integer()}

  ## Client API

  @doc """
  Start the rate limiter GenServer.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Check if a request is allowed within rate limits.

  ## Parameters

    * `identifier` - Unique identifier (IP address or user ID)
    * `opts` - Optional overrides for window_ms and max

  ## Returns

    * `:ok` - Request allowed
    * `{:error, :rate_limit_exceeded, retry_after_ms}` - Rate limit exceeded
  """
  @spec check_rate_limit(identifier(), keyword()) :: result()
  def check_rate_limit(identifier, opts \\ []) do
    window_ms = Keyword.get(opts, :window_ms, get_window_ms())
    max_requests = Keyword.get(opts, :max, get_max_requests())

    # Use microseconds for precise timestamps (prevents same-millisecond collisions)
    now_us = System.monotonic_time(:microsecond)
    now_ms = div(now_us, 1000)
    window_start_ms = now_ms - window_ms

    # Get all requests within the window
    requests = get_requests_in_window(identifier, window_start_ms)
    count = length(requests)

    if count >= max_requests do
      # Calculate retry_after based on oldest request in window
      oldest_request_us = List.first(requests)
      oldest_request_ms = div(oldest_request_us, 1000)
      retry_after_ms = max(0, oldest_request_ms + window_ms - now_ms)

      Logger.debug("Rate limit exceeded for #{identifier}: #{count}/#{max_requests}")

      {:error, :rate_limit_exceeded, retry_after_ms}
    else
      # Record this request with microsecond precision
      record_request(identifier, now_us)
      :ok
    end
  end

  @doc """
  Get current request count for an identifier within the window.

  ## Examples

      iex> RateLimiter.get_request_count("192.168.1.1")
      {:ok, 45}
  """
  @spec get_request_count(identifier()) :: {:ok, non_neg_integer()}
  def get_request_count(identifier) do
    window_ms = get_window_ms()
    now_ms = div(System.monotonic_time(:microsecond), 1000)
    window_start_ms = now_ms - window_ms

    count = length(get_requests_in_window(identifier, window_start_ms))
    {:ok, count}
  end

  @doc """
  Reset rate limit for an identifier (admin operation).

  ## Examples

      iex> RateLimiter.reset_rate_limit("192.168.1.1")
      :ok
  """
  @spec reset_rate_limit(identifier()) :: :ok
  def reset_rate_limit(identifier) do
    pattern = {{identifier, :_}, :_}
    :ets.match_delete(@table_name, pattern)
    Logger.info("Rate limit reset for #{identifier}")
    :ok
  end

  @doc """
  Get rate limit statistics.

  ## Examples

      iex> RateLimiter.get_stats()
      %{
        total_identifiers: 42,
        total_requests_tracked: 1234,
        window_ms: 60_000,
        max_requests: 120
      }
  """
  @spec get_stats() :: map()
  def get_stats do
    identifiers =
      :ets.tab2list(@table_name)
      |> Enum.map(fn {{identifier, _timestamp}, _} -> identifier end)
      |> Enum.uniq()

    %{
      total_identifiers: length(identifiers),
      total_requests_tracked: :ets.info(@table_name, :size),
      window_ms: get_window_ms(),
      max_requests: get_max_requests()
    }
  end

  ## GenServer Callbacks

  @impl true
  def init(_opts) do
    # Create ETS table for rate limiting
    :ets.new(@table_name, [
      :bag,
      :public,
      :named_table,
      read_concurrency: true,
      write_concurrency: true
    ])

    # Schedule periodic cleanup
    schedule_cleanup()

    Logger.info("MCP Rate Limiter started",
      window_ms: get_window_ms(),
      max_requests: get_max_requests()
    )

    {:ok, %{}}
  end

  @impl true
  def handle_info(:cleanup, state) do
    cleanup_old_entries()
    schedule_cleanup()
    {:noreply, state}
  end

  # Catch-all: this process owns the named ETS table that holds every request
  # timestamp. Without this clause any message other than :cleanup raises
  # FunctionClauseError, the table dies with the process, and every caller's
  # window is reset to zero. The guardrail event is for telemetry handlers to count.
  @impl true
  def handle_info(message, state) do
    summary = inspect(message, limit: 10, printable_limit: 200)
    Logger.warning("MCP Rate Limiter ignored an unexpected message: #{summary}")

    :telemetry.execute(
      [:prismatic, :guardrail, :unexpected_message],
      %{count: 1},
      %{module: __MODULE__}
    )

    {:noreply, state}
  end

  ## Private Functions

  defp get_requests_in_window(identifier, window_start_ms) do
    # Match pattern: {{identifier, timestamp_us}, _}
    # where timestamp (converted to ms) >= window_start_ms
    # Timestamps are stored in microseconds, window is in milliseconds
    window_start_us = window_start_ms * 1000

    :ets.tab2list(@table_name)
    |> Enum.filter(fn {{id, timestamp_us}, _} ->
      id == identifier and timestamp_us >= window_start_us
    end)
    |> Enum.map(fn {{_id, timestamp_us}, _} -> timestamp_us end)
    |> Enum.sort()
  end

  defp record_request(identifier, timestamp) do
    :ets.insert(@table_name, {{identifier, timestamp}, true})
  end

  defp cleanup_old_entries do
    window_ms = get_window_ms()
    now_us = System.monotonic_time(:microsecond)
    cutoff_us = now_us - window_ms * 1000

    # Delete all entries older than the window
    before_count = :ets.info(@table_name, :size)

    :ets.tab2list(@table_name)
    |> Enum.each(fn {{_identifier, timestamp_us}, _} = entry ->
      if timestamp_us < cutoff_us do
        :ets.delete_object(@table_name, entry)
      end
    end)

    after_count = :ets.info(@table_name, :size)
    deleted = before_count - after_count

    if deleted > 0 do
      Logger.debug("Rate limiter cleanup: removed #{deleted} old entries")
    end

    :ok
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end

  defp get_window_ms do
    Application.get_env(:prismatic, :mcp)[:rate_limit][:window_ms] || 60_000
  end

  defp get_max_requests do
    Application.get_env(:prismatic, :mcp)[:rate_limit][:max] || 120
  end
end
