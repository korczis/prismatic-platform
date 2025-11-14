defmodule Prismatic.WebFetch.RateLimiter do
  @moduledoc """
  Token bucket rate limiter for web requests.

  Implements a token bucket algorithm with support for:
  - Configurable sustained rate (tokens per second)
  - Burst capacity for handling traffic spikes
  - Priority-based token allocation
  - Real-time rate monitoring and statistics
  - Graceful degradation under high load

  The token bucket refills at a steady rate up to the burst capacity,
  allowing for natural request bursts while maintaining overall rate limits.

  Gray zone operations compatible - aggressive rate limiting can be disabled.
  """

  use GenServer

  require Logger

  @type priority :: :low | :normal | :high
  @type token_result :: :ok | {:error, :rate_limited}

  # GenServer state
  defstruct [
    :requests_per_second,
    :burst_capacity,
    :tokens,
    :last_refill,
    stats: %{
      total_requests: 0,
      granted_requests: 0,
      denied_requests: 0,
      high_priority_requests: 0,
      normal_priority_requests: 0,
      low_priority_requests: 0
    }
  ]

  ## Public API

  @doc """
  Starts the rate limiter GenServer.

  ## Options
    - `:requests_per_second` - Sustained rate limit (default: 10)
    - `:burst_capacity` - Maximum tokens in bucket (default: 50)
    - `:name` - Process name (default: auto-generated)

  ## Examples
      iex> RateLimiter.start_link(requests_per_second: 20, burst_capacity: 100)
      {:ok, #PID<0.123.0>}
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    requests_per_second = Keyword.get(opts, :requests_per_second, 10)
    burst_capacity = Keyword.get(opts, :burst_capacity, 50)
    name = Keyword.get(opts, :name)

    init_args = %{
      requests_per_second: requests_per_second,
      burst_capacity: burst_capacity
    }

    if name do
      GenServer.start_link(__MODULE__, init_args, name: name)
    else
      GenServer.start_link(__MODULE__, init_args)
    end
  end

  @doc """
  Attempts to acquire a token from the bucket.

  Blocks if no tokens available and priority is :high.
  Returns immediately for :normal and :low priority requests.

  ## Parameters
    - pid: Rate limiter process PID
    - priority: Request priority (:low | :normal | :high)

  ## Returns
    - `:ok` if token acquired
    - `{:error, :rate_limited}` if no tokens available

  ## Examples
      iex> RateLimiter.acquire_token(pid, :high)
      :ok

      iex> RateLimiter.acquire_token(pid, :low)
      {:error, :rate_limited}
  """
  @spec acquire_token(pid(), priority()) :: token_result()
  def acquire_token(pid, priority \\ :normal) do
    GenServer.call(pid, {:acquire_token, priority})
  end

  @doc """
  Gets current rate limiter statistics and status.

  Returns bucket state, rate metrics, and request statistics
  for monitoring and debugging.

  ## Returns
    Map with current statistics and bucket status
  """
  @spec get_stats(pid()) :: map()
  def get_stats(pid) do
    GenServer.call(pid, :get_stats)
  end

  @doc """
  Resets rate limiter statistics (primarily for testing).
  """
  @spec reset_stats(pid()) :: :ok
  def reset_stats(pid) do
    GenServer.call(pid, :reset_stats)
  end

  @doc """
  Performs health check of the rate limiter.

  Verifies bucket state is consistent and refill mechanism is working.

  ## Returns
    - `:ok` if rate limiter is healthy
    - `{:error, reason}` if issues detected
  """
  @spec health_check(pid()) :: :ok | {:error, term()}
  def health_check(pid) do
    GenServer.call(pid, :health_check)
  end

  @doc """
  Updates rate limiter configuration dynamically.

  Allows changing rate limits without restarting the process.
  Useful for adaptive rate limiting based on server response.

  ## Parameters
    - pid: Rate limiter process PID
    - opts: New configuration options

  ## Options
    - `:requests_per_second` - New sustained rate
    - `:burst_capacity` - New burst capacity

  ## Examples
      iex> RateLimiter.update_config(pid, requests_per_second: 5)
      :ok
  """
  @spec update_config(pid(), keyword()) :: :ok
  def update_config(pid, opts) do
    GenServer.call(pid, {:update_config, opts})
  end

  ## GenServer Implementation

  @impl true
  def init(args) do
    state = %__MODULE__{
      requests_per_second: args.requests_per_second,
      burst_capacity: args.burst_capacity,
      # Start with full bucket
      tokens: args.burst_capacity,
      last_refill: System.monotonic_time(:millisecond)
    }

    # Schedule periodic refill
    schedule_refill()

    Logger.info(
      "Rate limiter started: #{args.requests_per_second} req/s, burst: #{args.burst_capacity}"
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:acquire_token, priority}, _from, state) do
    state = refill_tokens(state)

    {result, new_state} = try_acquire_token(state, priority)

    # Update statistics
    updated_stats = update_request_stats(new_state.stats, priority, result)
    final_state = %{new_state | stats: updated_stats}

    {:reply, result, final_state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    current_state = refill_tokens(state)

    stats =
      Map.merge(current_state.stats, %{
        current_tokens: current_state.tokens,
        bucket_capacity: current_state.burst_capacity,
        refill_rate: current_state.requests_per_second,
        bucket_fill_percentage: current_state.tokens / current_state.burst_capacity * 100,
        last_refill: current_state.last_refill
      })

    {:reply, stats, current_state}
  end

  @impl true
  def handle_call(:reset_stats, _from, state) do
    new_state = %{
      state
      | stats: %{
          total_requests: 0,
          granted_requests: 0,
          denied_requests: 0,
          high_priority_requests: 0,
          normal_priority_requests: 0,
          low_priority_requests: 0
        }
    }

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    current_state = refill_tokens(state)

    issues = []

    # Check if tokens are within valid range
    issues =
      if current_state.tokens < 0 || current_state.tokens > current_state.burst_capacity do
        [:invalid_token_count | issues]
      else
        issues
      end

    # Check if refill is working (tokens should increase over time if below capacity)
    time_since_last_refill = System.monotonic_time(:millisecond) - current_state.last_refill

    issues =
      if current_state.tokens < current_state.burst_capacity && time_since_last_refill > 10_000 do
        [:refill_not_working | issues]
      else
        issues
      end

    # Check configuration validity
    issues =
      if current_state.requests_per_second <= 0 || current_state.burst_capacity <= 0 do
        [:invalid_configuration | issues]
      else
        issues
      end

    result = if Enum.empty?(issues), do: :ok, else: {:error, issues}
    {:reply, result, current_state}
  end

  @impl true
  def handle_call({:update_config, opts}, _from, state) do
    new_requests_per_second = Keyword.get(opts, :requests_per_second, state.requests_per_second)
    new_burst_capacity = Keyword.get(opts, :burst_capacity, state.burst_capacity)

    # Adjust current tokens if burst capacity changed
    adjusted_tokens =
      if new_burst_capacity != state.burst_capacity do
        min(state.tokens, new_burst_capacity)
      else
        state.tokens
      end

    new_state = %{
      state
      | requests_per_second: new_requests_per_second,
        burst_capacity: new_burst_capacity,
        tokens: adjusted_tokens
    }

    Logger.info(
      "Rate limiter config updated: #{new_requests_per_second} req/s, burst: #{new_burst_capacity}"
    )

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_info(:refill, state) do
    new_state = refill_tokens(state)
    schedule_refill()
    {:noreply, new_state}
  end

  ## Private Functions

  @spec refill_tokens(%__MODULE__{}) :: %__MODULE__{}
  defp refill_tokens(state) do
    current_time = System.monotonic_time(:millisecond)
    time_elapsed = current_time - state.last_refill

    # Refill every 100ms for smooth operation
    if time_elapsed >= 100 do
      # Calculate tokens to add based on elapsed time and rate
      tokens_to_add = time_elapsed / 1000 * state.requests_per_second
      new_token_count = min(state.tokens + tokens_to_add, state.burst_capacity)

      %{state | tokens: new_token_count, last_refill: current_time}
    else
      state
    end
  end

  @spec try_acquire_token(%__MODULE__{}, priority()) :: {token_result(), %__MODULE__{}}
  defp try_acquire_token(state, priority) do
    cond do
      state.tokens >= 1 ->
        # Token available - grant it
        new_state = %{state | tokens: state.tokens - 1}
        {:ok, new_state}

      priority == :high ->
        # High priority requests can overdraw the bucket slightly
        # This allows important requests through even when rate limited
        # Allow up to 2 tokens overdraft for high priority
        if state.tokens >= -2 do
          new_state = %{state | tokens: state.tokens - 1}
          {:ok, new_state}
        else
          {{:error, :rate_limited}, state}
        end

      true ->
        # No tokens available for normal/low priority
        {{:error, :rate_limited}, state}
    end
  end

  @spec update_request_stats(map(), priority(), token_result()) :: map()
  defp update_request_stats(stats, priority, result) do
    stats
    |> Map.update!(:total_requests, &(&1 + 1))
    |> update_priority_stats(priority)
    |> update_result_stats(result)
  end

  @spec update_priority_stats(map(), priority()) :: map()
  defp update_priority_stats(stats, :high) do
    Map.update!(stats, :high_priority_requests, &(&1 + 1))
  end

  defp update_priority_stats(stats, :normal) do
    Map.update!(stats, :normal_priority_requests, &(&1 + 1))
  end

  defp update_priority_stats(stats, :low) do
    Map.update!(stats, :low_priority_requests, &(&1 + 1))
  end

  @spec update_result_stats(map(), token_result()) :: map()
  defp update_result_stats(stats, :ok) do
    Map.update!(stats, :granted_requests, &(&1 + 1))
  end

  defp update_result_stats(stats, {:error, :rate_limited}) do
    Map.update!(stats, :denied_requests, &(&1 + 1))
  end

  @spec schedule_refill() :: reference()
  defp schedule_refill do
    # Refill every 100ms
    Process.send_after(self(), :refill, 100)
  end
end
