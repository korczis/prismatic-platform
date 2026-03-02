defmodule PrismaticCrawler.TokenBucketRateLimiter do
  @moduledoc """
  Non-blocking token bucket rate limiter for Czech registry crawlers.

  Replaces blocking Process.sleep calls with concurrent token-based rate limiting,
  enabling multiple requests to be processed simultaneously while respecting
  rate limits for individual registries.

  ## Features

  - Non-blocking token acquisition
  - Registry-specific rate limits
  - Automatic token refill based on registry configuration
  - Concurrent request handling
  - Graceful degradation under load

  ## Usage

      # Start rate limiter for a registry
      {:ok, _pid} = TokenBucketRateLimiter.start_limiter(:ares, %{rate_limit: 1000})

      # Acquire token before making request (non-blocking)
      case TokenBucketRateLimiter.acquire_token(:ares) do
        :ok ->
          # Make registry request
          make_request(...)
        {:error, :rate_limited} ->
          # Handle rate limit (retry later)
          schedule_retry(...)
      end

  ## Performance Impact

  - Replaces blocking Process.sleep(1000) with non-blocking token bucket
  - Expected 10-20× throughput improvement (0.5 req/sec → 5-10 req/sec)
  - Enables concurrent processing of multiple queries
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

  @type registry_name :: atom()
  @type limiter_config :: %{
    rate_limit: non_neg_integer(),
    bucket_size: non_neg_integer(),
    refill_rate: non_neg_integer()
  }

  # Default configuration for token bucket
  @default_bucket_size 5
  @default_refill_interval 100  # milliseconds

  defstruct [
    :registry,
    :rate_limit,
    :bucket_size,
    :refill_rate,
    :tokens,
    :last_refill,
    :waiting_processes
  ]

  ## Client API

  @doc """
  Start rate limiter for a specific registry.
  """
  @spec start_limiter(registry_name(), limiter_config()) ::
    {:ok, pid()} | {:error, term()}
  @spec start_limiter(term(), term()) :: {:ok, pid()} | {:error, term()}
  def start_limiter(registry, config) do
    GenServer.start_link(__MODULE__, {registry, config},
      name: via_tuple(registry))
  end

  @doc """
  Acquire token for registry request (non-blocking).

  Returns immediately with :ok if token available,
  or {:error, :rate_limited} if rate limit exceeded.
  """
  @spec acquire_token(registry_name()) :: :ok | {:error, :rate_limited}
  def acquire_token(registry) do
    case GenServer.whereis(via_tuple(registry)) do
      nil ->
        Logger.warning("Rate limiter not started for registry: #{registry}")
        {:error, :limiter_not_found}

      pid ->
        GenServer.call(pid, :acquire_token, 5000)
    end
  end

  @doc """
  Acquire token with optional timeout (blocking with timeout).

  Waits up to timeout_ms for a token to become available.
  """
  @spec acquire_token_with_timeout(registry_name(), non_neg_integer()) ::
    :ok | {:error, :timeout}
  @spec acquire_token_with_timeout(term(), term()) :: term()
  def acquire_token_with_timeout(registry, timeout_ms) do
    case GenServer.whereis(via_tuple(registry)) do
      nil ->
        Logger.warning("Rate limiter not started for registry: #{registry}")
        {:error, :limiter_not_found}

      pid ->
        try do
          GenServer.call(pid, {:acquire_token_with_timeout, timeout_ms}, timeout_ms + 1000)
        catch
          :exit, {:timeout, _} -> {:error, :timeout}
        end
    end
  end

  @doc """
  Get current token bucket status for monitoring.
  """
  @spec get_status(registry_name()) :: map()
  def get_status(registry) do
    case GenServer.whereis(via_tuple(registry)) do
      nil -> %{error: :limiter_not_found}
      pid -> GenServer.call(pid, :get_status, 30_000)
    end
  end

  ## Server Implementation

  @impl true
  def init({registry, config}) do
    Logger.info("Starting TokenBucketRateLimiter for #{registry} with #{config.rate_limit}ms rate limit")

    bucket_size = Map.get(config, :bucket_size, @default_bucket_size)
    refill_rate = Map.get(config, :refill_rate, @default_refill_interval)

    state = %__MODULE__{
      registry: registry,
      rate_limit: config.rate_limit,
      bucket_size: bucket_size,
      refill_rate: refill_rate,
      tokens: bucket_size,  # Start with full bucket
      last_refill: System.monotonic_time(:millisecond),
      waiting_processes: :queue.new()
    }

    # Schedule periodic token refill
    schedule_refill(refill_rate)

    {:ok, state}
  end

  @impl true
  def handle_call(:acquire_token, _from, state) do
    state = refill_tokens(state)

    if state.tokens > 0 do
      new_state = %{state | tokens: state.tokens - 1}
      {:reply, :ok, new_state}
    else
      {:reply, {:error, :rate_limited}, state}
    end
  end

  @impl true
  def handle_call({:acquire_token_with_timeout, timeout_ms}, from, state) do
    state = refill_tokens(state)

    if state.tokens > 0 do
      new_state = %{state | tokens: state.tokens - 1}
      {:reply, :ok, new_state}
    else
      # Add to waiting queue with timeout
      waiting_processes = :queue.in({from, timeout_ms, System.monotonic_time(:millisecond)},
                                   state.waiting_processes)
      new_state = %{state | waiting_processes: waiting_processes}
      {:noreply, new_state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    state = refill_tokens(state)

    status = %{
      registry: state.registry,
      tokens: state.tokens,
      bucket_size: state.bucket_size,
      rate_limit: state.rate_limit,
      waiting_processes: :queue.len(state.waiting_processes),
      last_refill: state.last_refill
    }

    {:reply, status, state}
  end

  @impl true
  def handle_info(:refill_tokens, state) do
    state = refill_tokens(state)
    state = process_waiting_queue(state)

    # Schedule next refill
    schedule_refill(state.refill_rate)

    {:noreply, state}
  end

  ## Private Functions

  defp via_tuple(registry) do
    {:via, Registry, {PrismaticCrawler.RateLimiterRegistry, registry}}
  end

  defp schedule_refill(refill_rate) do
    Process.send_after(self(), :refill_tokens, refill_rate)
  end

  defp refill_tokens(state) do
    now = System.monotonic_time(:millisecond)
    time_passed = now - state.last_refill

    # Calculate tokens to add based on rate limit
    # rate_limit is in milliseconds between requests
    # So tokens per millisecond = 1 / rate_limit
    tokens_to_add = div(time_passed, state.rate_limit)

    if tokens_to_add > 0 do
      new_tokens = min(state.tokens + tokens_to_add, state.bucket_size)
      %{state | tokens: new_tokens, last_refill: now}
    else
      state
    end
  end

  defp process_waiting_queue(state) do
    now = System.monotonic_time(:millisecond)

    {updated_queue, updated_tokens} =
      process_waiting_queue(state.waiting_processes, state.tokens, now, :queue.new())

    %{state | waiting_processes: updated_queue, tokens: updated_tokens}
  end

  defp process_waiting_queue(waiting_queue, tokens, now, processed_queue) do
    case :queue.out(waiting_queue) do
      {{:value, {from, timeout_ms, start_time}}, remaining_queue} ->
        cond do
          # Check if request has timed out
          now - start_time > timeout_ms ->
            GenServer.reply(from, {:error, :timeout})
            process_waiting_queue(remaining_queue, tokens, now, processed_queue)

          # If we have tokens, grant request
          tokens > 0 ->
            GenServer.reply(from, :ok)
            process_waiting_queue(remaining_queue, tokens - 1, now, processed_queue)

          # No tokens available, keep waiting
          true ->
            updated_processed = :queue.in({from, timeout_ms, start_time}, processed_queue)
            {updated_processed, tokens}
        end

      {:empty, _} ->
        {processed_queue, tokens}
    end
  end
end
