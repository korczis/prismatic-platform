defmodule PrismaticResilience.RateLimiter do
  @moduledoc """
  GenServer-based rate limiter supporting token bucket and sliding window algorithms.

  ## Algorithms

    * `:token_bucket` - Tokens refill at a fixed rate. Each request consumes one token.
    * `:sliding_window` - Counts requests in a sliding time window.

  ## Options

    * `:name` - Required. Atom name for this limiter instance.
    * `:algorithm` - `:token_bucket` (default) or `:sliding_window`.
    * `:max_tokens` - Maximum tokens / max requests per window. Default: 100.
    * `:refill_rate` - Tokens added per refill (token_bucket only). Default: 10.
    * `:refill_interval` - Milliseconds between refills (token_bucket only). Default: 1_000.
    * `:window_ms` - Window size in ms (sliding_window only). Default: 60_000.

  ## Usage

      {:ok, _} = PrismaticResilience.RateLimiter.start_link(
        name: :api_limiter,
        algorithm: :token_bucket,
        max_tokens: 100,
        refill_rate: 10,
        refill_interval: 1_000
      )

      case PrismaticResilience.RateLimiter.check(:api_limiter, "user:123") do
        :ok -> proceed()
        {:error, :rate_limited, retry_after_ms} -> reject(retry_after_ms)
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

  @default_max_tokens 100
  @default_refill_rate 10
  @default_refill_interval 1_000
  @default_window_ms 60_000

  defstruct [
    :name,
    :algorithm,
    :max_tokens,
    :refill_rate,
    :refill_interval,
    :window_ms,
    :table
  ]

  # Public API

  @doc """
  Start a rate limiter process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    name = Keyword.fetch!(opts, :name)
    GenServer.start_link(__MODULE__, opts, name: via(name))
  end

  @doc """
  Check if a request for the given key is allowed.
  """
  @spec check(atom(), String.t(), keyword()) :: :ok | {:error, :rate_limited, non_neg_integer()}
  def check(name, key, opts \\ []) do
    cost = Keyword.get(opts, :cost, 1)
    GenServer.call(via(name), {:check, key, cost}, 15_000)
  end

  @doc """
  Get current state for a key (remaining tokens / request count).
  """
  @spec get_info(atom(), String.t()) :: map()
  def get_info(name, key) do
    GenServer.call(via(name), {:get_info, key}, 15_000)
  end

  @doc """
  Reset rate limit state for a specific key.
  """
  @spec reset_key(atom(), String.t()) :: :ok
  def reset_key(name, key) do
    GenServer.call(via(name), {:reset_key, key}, 15_000)
  end

  # GenServer Callbacks

  @impl true
  def init(opts) do
    name = Keyword.fetch!(opts, :name)
    algorithm = Keyword.get(opts, :algorithm, :token_bucket)
    table_name = :"prismatic_rl_#{name}"

    case :ets.whereis(table_name) do
      :undefined ->
        :ets.new(table_name, [:named_table, :set, :public, read_concurrency: true])

      _existing ->
        :ok
    end

    state = %__MODULE__{
      name: name,
      algorithm: algorithm,
      max_tokens: Keyword.get(opts, :max_tokens, @default_max_tokens),
      refill_rate: Keyword.get(opts, :refill_rate, @default_refill_rate),
      refill_interval: Keyword.get(opts, :refill_interval, @default_refill_interval),
      window_ms: Keyword.get(opts, :window_ms, @default_window_ms),
      table: table_name
    }

    if algorithm == :token_bucket do
      schedule_refill(state.refill_interval)
    end

    emit_telemetry(:init, %{name: name, algorithm: algorithm, max_tokens: state.max_tokens})

    {:ok, state}
  end

  @impl true
  def terminate(_reason, state) do
    if :ets.whereis(state.table) != :undefined, do: :ets.delete(state.table)
    :ok
  rescue
    ArgumentError -> :ok
  end

  @impl true
  def handle_call({:check, key, cost}, _from, %{algorithm: :token_bucket} = state) do
    result = token_bucket_check(state, key, cost)
    {:reply, result, state}
  end

  def handle_call({:check, key, cost}, _from, %{algorithm: :sliding_window} = state) do
    result = sliding_window_check(state, key, cost)
    {:reply, result, state}
  end

  def handle_call({:get_info, key}, _from, %{algorithm: :token_bucket} = state) do
    info = token_bucket_info(state, key)
    {:reply, info, state}
  end

  def handle_call({:get_info, key}, _from, %{algorithm: :sliding_window} = state) do
    info = sliding_window_info(state, key)
    {:reply, info, state}
  end

  def handle_call({:reset_key, key}, _from, state) do
    :ets.delete(state.table, key)
    {:reply, :ok, state}
  end

  @impl true
  def handle_info(:refill, state) do
    refill_all_buckets(state)
    schedule_refill(state.refill_interval)
    {:noreply, state}
  end

  # Token Bucket Implementation

  defp token_bucket_check(state, key, cost) do
    now = System.monotonic_time(:millisecond)

    case :ets.lookup(state.table, key) do
      [{^key, tokens, _last_update}] when tokens >= cost ->
        :ets.insert(state.table, {key, tokens - cost, now})
        emit_telemetry(:allowed, %{name: state.name, key: key, remaining: tokens - cost})
        :ok

      [{^key, tokens, _last_update}] ->
        retry_after = estimate_refill_time(state, cost - tokens)
        emit_telemetry(:rejected, %{name: state.name, key: key, retry_after: retry_after})
        {:error, :rate_limited, retry_after}

      [] ->
        # First request - initialize bucket
        new_tokens = state.max_tokens - cost
        :ets.insert(state.table, {key, new_tokens, now})
        emit_telemetry(:allowed, %{name: state.name, key: key, remaining: new_tokens})
        :ok
    end
  end

  defp token_bucket_info(state, key) do
    case :ets.lookup(state.table, key) do
      [{^key, tokens, last_update}] ->
        %{
          key: key,
          algorithm: :token_bucket,
          remaining_tokens: tokens,
          max_tokens: state.max_tokens,
          last_update: last_update
        }

      [] ->
        %{
          key: key,
          algorithm: :token_bucket,
          remaining_tokens: state.max_tokens,
          max_tokens: state.max_tokens,
          last_update: nil
        }
    end
  end

  defp refill_all_buckets(state) do
    :ets.foldl(
      fn {key, tokens, last_update}, _acc ->
        new_tokens = min(tokens + state.refill_rate, state.max_tokens)
        :ets.insert(state.table, {key, new_tokens, last_update})
        :ok
      end,
      :ok,
      state.table
    )
  end

  defp estimate_refill_time(state, tokens_needed) do
    intervals_needed = ceil(tokens_needed / state.refill_rate)
    intervals_needed * state.refill_interval
  end

  # Sliding Window Implementation

  defp sliding_window_check(state, key, cost) do
    now = System.monotonic_time(:millisecond)
    window_start = now - state.window_ms

    case :ets.lookup(state.table, key) do
      [{^key, timestamps}] ->
        # Prune old timestamps
        active = Enum.filter(timestamps, &(&1 > window_start))
        count = length(active)

        if count + cost <= state.max_tokens do
          new_timestamps = List.duplicate(now, cost) ++ active
          :ets.insert(state.table, {key, new_timestamps})
          emit_telemetry(:allowed, %{name: state.name, key: key, count: count + cost})
          :ok
        else
          oldest = Enum.min(active)
          retry_after = oldest + state.window_ms - now
          emit_telemetry(:rejected, %{name: state.name, key: key, retry_after: retry_after})
          {:error, :rate_limited, max(retry_after, 0)}
        end

      [] ->
        :ets.insert(state.table, {key, List.duplicate(now, cost)})
        emit_telemetry(:allowed, %{name: state.name, key: key, count: cost})
        :ok
    end
  end

  defp sliding_window_info(state, key) do
    now = System.monotonic_time(:millisecond)
    window_start = now - state.window_ms

    case :ets.lookup(state.table, key) do
      [{^key, timestamps}] ->
        active = Enum.filter(timestamps, &(&1 > window_start))

        %{
          key: key,
          algorithm: :sliding_window,
          current_count: length(active),
          max_requests: state.max_tokens,
          window_ms: state.window_ms
        }

      [] ->
        %{
          key: key,
          algorithm: :sliding_window,
          current_count: 0,
          max_requests: state.max_tokens,
          window_ms: state.window_ms
        }
    end
  end

  # Helpers

  defp schedule_refill(interval) do
    Process.send_after(self(), :refill, interval)
  end

  defp via(name), do: {:via, Registry, {PrismaticResilience.Registry, {:rate_limiter, name}}}

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_resilience, :rate_limiter, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end
