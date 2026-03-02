defmodule PrismaticTrinityNexus.RateLimiter do
  @moduledoc """
  Application-level rate limiter for Trinity Nexus HTTP requests.

  Provides token-bucket rate limiting across all subsystems:
  - OSINT source queries (per-source and global limits)
  - AI API calls (per-model cost-aware throttling)
  - External service requests (per-endpoint limits)

  Uses ETS for O(1) bucket lookups with periodic cleanup
  of expired entries.
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  invariant :rate_limit_non_negative,
    level: :L1,
    description: "Rate limit counters are always non-negative",
    verification: :test

  invariant :token_replenishment_bounded,
    level: :L1,
    description: "Token replenishment does not exceed maximum capacity",
    verification: :test

  require Logger

  @type bucket_key :: String.t()
  @type bucket_config :: %{
          limit: pos_integer(),
          scale_ms: pos_integer(),
          tokens: non_neg_integer(),
          last_refill: integer()
        }

  @cleanup_interval 60_000
  @default_limit 100
  @default_scale_ms 60_000

  @default_buckets %{
    "global" => %{limit: 500, scale_ms: 60_000},
    "osint:default" => %{limit: 50, scale_ms: 60_000},
    "osint:haveibeenpwned" => %{limit: 1, scale_ms: 1_500},
    "osint:ares_cz" => %{limit: 10, scale_ms: 10_000},
    "osint:shodan" => %{limit: 1, scale_ms: 1_000},
    "ai:claude" => %{limit: 50, scale_ms: 60_000},
    "ai:openai" => %{limit: 60, scale_ms: 60_000},
    "ai:ollama" => %{limit: 1000, scale_ms: 60_000}
  }

  # --- Public API ---

  @doc """
  Checks whether a request for the given bucket key is allowed.

  Returns `:ok` if within limits, or `{:error, :rate_limited, retry_after_ms}`
  when the bucket is exhausted.
  """
  @spec check_rate(bucket_key()) :: :ok | {:error, :rate_limited, pos_integer()}
  def check_rate(bucket_key) do
    GenServer.call(__MODULE__, {:check_rate, bucket_key})
  end

  @doc """
  Checks rate and, if allowed, atomically consumes one token.

  Returns `{:ok, remaining_tokens}` or `{:error, :rate_limited, retry_after_ms}`.
  """
  @spec consume(bucket_key()) :: {:ok, non_neg_integer()} | {:error, :rate_limited, pos_integer()}
  def consume(bucket_key) do
    GenServer.call(__MODULE__, {:consume, bucket_key})
  end

  @doc """
  Returns current rate limit status for all tracked buckets.
  """
  @spec get_status() :: map()
  def get_status do
    GenServer.call(__MODULE__, :get_status)
  end

  @doc """
  Registers a custom rate limit bucket.

  ## Parameters

  - `bucket_key` - unique identifier for the bucket
  - `limit` - maximum number of requests per window
  - `scale_ms` - window size in milliseconds
  """
  @spec register_bucket(bucket_key(), pos_integer(), pos_integer()) :: :ok
  def register_bucket(bucket_key, limit, scale_ms) do
    GenServer.call(__MODULE__, {:register_bucket, bucket_key, limit, scale_ms})
  end

  @doc """
  Resets a specific bucket, restoring it to full capacity.
  """
  @spec reset_bucket(bucket_key()) :: :ok
  def reset_bucket(bucket_key) do
    GenServer.call(__MODULE__, {:reset_bucket, bucket_key})
  end

  # --- GenServer ---

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    table = :ets.new(:trinity_nexus_rate_limiter, [:set, :private])

    now = System.monotonic_time(:millisecond)

    Enum.each(@default_buckets, fn {key, config} ->
      bucket = %{
        limit: config.limit,
        scale_ms: config.scale_ms,
        tokens: config.limit,
        last_refill: now
      }

      :ets.insert(table, {key, bucket})
    end)

    schedule_cleanup()

    Logger.info("RateLimiter initialized with #{map_size(@default_buckets)} default buckets")

    {:ok, %{table: table}}
  end

  @impl true
  def handle_call({:check_rate, bucket_key}, _from, state) do
    bucket = get_or_create_bucket(bucket_key, state.table)
    refilled = refill_tokens(bucket)
    :ets.insert(state.table, {bucket_key, refilled})

    result =
      if refilled.tokens > 0 do
        :ok
      else
        retry_after = refilled.scale_ms - elapsed_ms(refilled.last_refill)
        {:error, :rate_limited, max(1, retry_after)}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:consume, bucket_key}, _from, state) do
    bucket = get_or_create_bucket(bucket_key, state.table)
    refilled = refill_tokens(bucket)

    result =
      if refilled.tokens > 0 do
        consumed = %{refilled | tokens: refilled.tokens - 1}
        :ets.insert(state.table, {bucket_key, consumed})
        {:ok, consumed.tokens}
      else
        :ets.insert(state.table, {bucket_key, refilled})
        retry_after = refilled.scale_ms - elapsed_ms(refilled.last_refill)
        {:error, :rate_limited, max(1, retry_after)}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    now = System.monotonic_time(:millisecond)

    status =
      :ets.tab2list(state.table)
      |> Enum.into(%{}, fn {key, bucket} ->
        refilled = refill_tokens(bucket)

        {key, %{
          limit: refilled.limit,
          remaining: refilled.tokens,
          window_ms: refilled.scale_ms,
          window_elapsed_ms: now - refilled.last_refill,
          utilization_pct: round((1 - refilled.tokens / max(refilled.limit, 1)) * 100)
        }}
      end)

    {:reply, status, state}
  end

  @impl true
  def handle_call({:register_bucket, bucket_key, limit, scale_ms}, _from, state) do
    now = System.monotonic_time(:millisecond)

    bucket = %{
      limit: limit,
      scale_ms: scale_ms,
      tokens: limit,
      last_refill: now
    }

    :ets.insert(state.table, {bucket_key, bucket})
    Logger.debug("Registered rate limit bucket: #{bucket_key} (#{limit}/#{scale_ms}ms)")
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:reset_bucket, bucket_key}, _from, state) do
    case :ets.lookup(state.table, bucket_key) do
      [{^bucket_key, bucket}] ->
        now = System.monotonic_time(:millisecond)
        reset = %{bucket | tokens: bucket.limit, last_refill: now}
        :ets.insert(state.table, {bucket_key, reset})

      [] ->
        :ok
    end

    {:reply, :ok, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    now = System.monotonic_time(:millisecond)
    stale_threshold = 5 * 60_000

    :ets.tab2list(state.table)
    |> Enum.each(fn {key, bucket} ->
      if now - bucket.last_refill > stale_threshold and
           bucket.tokens == bucket.limit and
           not Map.has_key?(@default_buckets, key) do
        :ets.delete(state.table, key)
      end
    end)

    schedule_cleanup()
    {:noreply, state}
  end

  # --- Private helpers ---

  @spec get_or_create_bucket(bucket_key(), :ets.tid()) :: bucket_config()
  defp get_or_create_bucket(bucket_key, table) do
    case :ets.lookup(table, bucket_key) do
      [{^bucket_key, bucket}] ->
        bucket

      [] ->
        now = System.monotonic_time(:millisecond)

        bucket = %{
          limit: @default_limit,
          scale_ms: @default_scale_ms,
          tokens: @default_limit,
          last_refill: now
        }

        :ets.insert(table, {bucket_key, bucket})
        bucket
    end
  end

  @spec refill_tokens(bucket_config()) :: bucket_config()
  defp refill_tokens(bucket) do
    elapsed = elapsed_ms(bucket.last_refill)

    if elapsed >= bucket.scale_ms do
      windows_elapsed = div(elapsed, bucket.scale_ms)
      tokens_to_add = windows_elapsed * bucket.limit
      new_last_refill = bucket.last_refill + windows_elapsed * bucket.scale_ms

      %{
        bucket
        | tokens: min(bucket.limit, bucket.tokens + tokens_to_add),
          last_refill: new_last_refill
      }
    else
      bucket
    end
  end

  @spec elapsed_ms(integer()) :: non_neg_integer()
  defp elapsed_ms(last_refill) do
    max(0, System.monotonic_time(:millisecond) - last_refill)
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end
end
