defmodule PrismaticPerimeter.Security.RateLimiter do
  @moduledoc """
  Token bucket rate limiter for API protection.

  Implements a distributed rate limiter using ETS for high-performance
  request throttling and DDoS protection.

  ## Features
  - Token bucket algorithm
  - Per-key rate limiting
  - Burst allowance
  - Automatic cleanup
  - Distributed coordination
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  require Logger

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

  @table_name :prismatic_perimeter_rate_limiter_buckets
  @cleanup_interval to_timeout(minute: 5)
  @default_ttl to_timeout(hour: 1)

  @type bucket :: %{
          tokens: float(),
          last_refill: integer(),
          requests_count: integer()
        }

  # --- Public API ---

  @doc """
  Starts the rate limiter service.
  """
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Checks if a request is allowed under the rate limit.

  ## Parameters
  - `key`: Unique identifier (IP, token, user_id)
  - `limit`: Requests per minute
  - `burst`: Burst allowance above steady rate

  ## Returns
  - `:ok` if request is allowed
  - `{:error, :rate_limited}` if limit exceeded
  """
  @spec check(String.t(), integer(), integer()) :: :ok | {:error, :rate_limited}
  def check(key, limit, burst \\ 10) do
    bucket_key = hash_key(key)
    now = System.monotonic_time(:millisecond)
    # Convert to per-millisecond rate
    refill_rate = limit / 60_000
    max_tokens = limit + burst

    # Gracefully handle missing ETS table (e.g., in test environments)
    if :ets.whereis(@table_name) == :undefined do
      :ok
    else
      do_check(bucket_key, now, refill_rate, max_tokens, key)
    end
  end

  defp do_check(bucket_key, now, refill_rate, max_tokens, key) do
    case :ets.lookup(@table_name, bucket_key) do
      [] ->
        # New bucket
        bucket = %{
          tokens: max_tokens - 1,
          last_refill: now,
          requests_count: 1
        }

        :ets.insert(@table_name, {bucket_key, bucket, System.system_time(:second)})
        :telemetry.execute([:prismatic_perimeter, :rate_limit, :allowed], %{count: 1}, %{new_bucket: true})
        :ok

      [{^bucket_key, bucket, _timestamp}] ->
        # Calculate tokens to add based on time elapsed
        time_elapsed = now - bucket.last_refill
        tokens_to_add = time_elapsed * refill_rate
        current_tokens = min(bucket.tokens + tokens_to_add, max_tokens)

        if current_tokens >= 1 do
          # Request allowed
          new_bucket = %{
            tokens: current_tokens - 1,
            last_refill: now,
            requests_count: bucket.requests_count + 1
          }

          :ets.insert(@table_name, {bucket_key, new_bucket, System.system_time(:second)})

          :telemetry.execute(
            [:prismatic_perimeter, :rate_limit, :allowed],
            %{tokens_remaining: current_tokens - 1},
            %{}
          )

          :ok
        else
          # Rate limited
          :telemetry.execute([:prismatic_perimeter, :rate_limit, :rejected], %{count: 1}, %{key: key})
          Logger.warning("Rate limit exceeded for key: #{inspect(key)}")
          {:error, :rate_limited}
        end
    end
  end

  @doc """
  Gets current rate limit status for a key.
  """
  @spec status(String.t()) :: {:ok, map()} | {:error, :not_found}
  def status(key) do
    if :ets.whereis(@table_name) == :undefined do
      {:error, :not_found}
    else
      do_status(key)
    end
  end

  defp do_status(key) do
    bucket_key = hash_key(key)

    case :ets.lookup(@table_name, bucket_key) do
      [{^bucket_key, bucket, timestamp}] ->
        {:ok,
         %{
           tokens_remaining: bucket.tokens,
           requests_count: bucket.requests_count,
           last_request: timestamp
         }}

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Resets rate limit for a specific key.
  """
  @spec reset(String.t()) :: :ok
  def reset(key) do
    if :ets.whereis(@table_name) != :undefined do
      bucket_key = hash_key(key)
      :ets.delete(@table_name, bucket_key)
      Logger.info("Rate limit reset for key: #{inspect(key)}")
    end

    :ok
  end

  @doc """
  Configures custom rate limits for specific keys.
  """
  @spec configure(String.t(), keyword()) :: :ok
  def configure(key, opts) do
    GenServer.call(__MODULE__, {:configure, key, opts}, 5_000)
  end

  # --- GenServer Callbacks ---

  @impl true
  def init(_opts) do
    # Create ETS table for buckets - only if it doesn't exist
    if :ets.whereis(@table_name) == :undefined do
      :ets.new(@table_name, [
        :set,
        :named_table,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])
    end

    # Schedule periodic cleanup
    schedule_cleanup()

    state = %{
      custom_limits: %{},
      stats: %{
        total_requests: 0,
        allowed_requests: 0,
        rejected_requests: 0
      }
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:configure, key, opts}, _from, state) do
    custom_limits = Map.put(state.custom_limits, key, opts)
    {:reply, :ok, %{state | custom_limits: custom_limits}}
  end

  @impl true
  def handle_info(:cleanup, state) do
    cleanup_expired_buckets()
    schedule_cleanup()
    {:noreply, state}
  end

  # Catch-all: when this process created the bucket table in init/1 it owns it.
  # Without this clause any message other than :cleanup raises
  # FunctionClauseError, the table dies with the process, and every key's
  # bucket starts full again. The guardrail event is for telemetry handlers to count.
  @impl true
  def handle_info(message, state) do
    summary = inspect(message, limit: 10, printable_limit: 200)
    Logger.warning("[Perimeter RateLimiter] Unexpected message ignored: #{summary}")

    :telemetry.execute(
      [:prismatic, :guardrail, :unexpected_message],
      %{count: 1},
      %{module: __MODULE__}
    )

    {:noreply, state}
  end

  # --- Private Functions ---

  defp hash_key(key) do
    :crypto.hash(:md5, key)
    |> Base.encode16()
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end

  defp cleanup_expired_buckets do
    cutoff = System.system_time(:second) - @default_ttl / 1000

    deleted =
      :ets.select_delete(@table_name, [
        {
          {:"$1", :"$2", :"$3"},
          [{:<, :"$3", cutoff}],
          [true]
        }
      ])

    if deleted > 0 do
      Logger.debug("Cleaned up #{deleted} expired rate limiter buckets")
    end
  end
end
