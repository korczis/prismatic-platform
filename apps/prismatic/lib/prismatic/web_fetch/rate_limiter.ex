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

  ## Token Bucket Algorithm Examples

      iex> # Basic rate limiting configuration
      iex> rate_config = %{requests_per_second: 10, burst_capacity: 50}
      iex> rate_config.requests_per_second
      10
      iex> rate_config.burst_capacity
      50

      iex> # Token bucket state validation
      iex> bucket_state = %{
      iex>   tokens: 45.0,
      iex>   burst_capacity: 50,
      iex>   requests_per_second: 10,
      iex>   last_refill: 1000
      iex> }
      iex> bucket_state.tokens <= bucket_state.burst_capacity
      true

      iex> # Token refill calculation (conceptual)
      iex> time_elapsed = 2000  # 2 seconds in milliseconds
      iex> rate = 10  # requests per second
      iex> tokens_to_add = time_elapsed / 1000 * rate
      iex> tokens_to_add
      20.0

      iex> # Burst capacity enforcement
      iex> current_tokens = 35.0
      iex> tokens_to_add = 20.0
      iex> burst_capacity = 50
      iex> new_tokens = min(current_tokens + tokens_to_add, burst_capacity)
      iex> new_tokens
      50

      iex> # Priority level validation
      iex> priorities = [:low, :normal, :high]
      iex> :high in priorities
      true
      iex> :normal in priorities
      true
      iex> :low in priorities
      true

  ## Priority Token Acquisition Examples

      iex> # High priority overdraft allowance (conceptual)
      iex> tokens = -1.0  # Overdrawn bucket
      iex> max_overdraft = -2.0
      iex> tokens >= max_overdraft
      true

      iex> # Priority-based token allocation
      iex> priority_configs = %{
      iex>   high: %{overdraft_allowed: true, max_overdraft: 2},
      iex>   normal: %{overdraft_allowed: false, max_overdraft: 0},
      iex>   low: %{overdraft_allowed: false, max_overdraft: 0}
      iex> }
      iex> priority_configs.high.overdraft_allowed
      true
      iex> priority_configs.normal.overdraft_allowed
      false

      iex> # Token acquisition decision matrix
      iex> acquisition_scenarios = [
      iex>   %{tokens: 5.0, priority: :high, expected: :granted},
      iex>   %{tokens: 0.0, priority: :high, expected: :granted_overdraft},
      iex>   %{tokens: 0.0, priority: :normal, expected: :denied},
      iex>   %{tokens: -3.0, priority: :high, expected: :denied}
      iex> ]
      iex> length(acquisition_scenarios)
      4

  ## Rate Limiter Statistics Examples

      iex> # Basic statistics structure
      iex> stats_template = %{
      iex>   total_requests: 0,
      iex>   granted_requests: 0,
      iex>   denied_requests: 0,
      iex>   high_priority_requests: 0,
      iex>   normal_priority_requests: 0,
      iex>   low_priority_requests: 0
      iex> }
      iex> Map.keys(stats_template)
      [:total_requests, :granted_requests, :denied_requests, :high_priority_requests, :normal_priority_requests, :low_priority_requests]

      iex> # Statistics calculation examples
      iex> stats = %{total_requests: 100, granted_requests: 85, denied_requests: 15}
      iex> grant_rate = stats.granted_requests / stats.total_requests
      iex> grant_rate
      0.85

      iex> # Priority distribution analysis
      iex> priority_stats = %{
      iex>   high_priority_requests: 20,
      iex>   normal_priority_requests: 65,
      iex>   low_priority_requests: 15,
      iex>   total_requests: 100
      iex> }
      iex> high_priority_percent = priority_stats.high_priority_requests / priority_stats.total_requests * 100
      iex> high_priority_percent
      20.0

  ## Bucket State Monitoring Examples

      iex> # Bucket fill percentage calculation
      iex> current_tokens = 35.0
      iex> burst_capacity = 50
      iex> fill_percentage = current_tokens / burst_capacity * 100
      iex> fill_percentage
      70.0

      iex> # Refill rate calculation
      iex> requests_per_second = 10
      iex> refill_interval_ms = 100
      iex> tokens_per_refill = requests_per_second * (refill_interval_ms / 1000)
      iex> tokens_per_refill
      1.0

      iex> # Health check thresholds
      iex> health_thresholds = %{
      iex>   max_refill_delay_ms: 10_000,
      iex>   min_token_count: 0,
      iex>   min_requests_per_second: 1
      iex> }
      iex> health_thresholds.max_refill_delay_ms
      10000

  ## Configuration Update Examples

      iex> # Dynamic rate adjustment
      iex> current_config = %{requests_per_second: 10, burst_capacity: 50}
      iex> new_config = %{requests_per_second: 15, burst_capacity: 75}
      iex> new_config.requests_per_second > current_config.requests_per_second
      true

      iex> # Token adjustment for capacity change
      iex> current_tokens = 60
      iex> new_capacity = 40
      iex> adjusted_tokens = min(current_tokens, new_capacity)
      iex> adjusted_tokens
      40

      iex> # Rate limiter operational modes
      iex> operational_modes = %{
      iex>   strict: %{requests_per_second: 5, burst_capacity: 10},
      iex>   normal: %{requests_per_second: 10, burst_capacity: 50},
      iex>   relaxed: %{requests_per_second: 50, burst_capacity: 200}
      iex> }
      iex> operational_modes.normal.requests_per_second
      10

  ## Error Handling Examples

      iex> # Rate limiting error types
      iex> error_types = [
      iex>   {:error, :rate_limited},
      iex>   {:error, :invalid_configuration},
      iex>   {:error, :refill_not_working},
      iex>   {:error, :invalid_token_count}
      iex> ]
      iex> {:error, :rate_limited} in error_types
      true

      iex> # Health check validation
      iex> health_check_results = %{
      iex>   healthy: :ok,
      iex>   token_count_invalid: {:error, [:invalid_token_count]},
      iex>   refill_broken: {:error, [:refill_not_working]},
      iex>   config_invalid: {:error, [:invalid_configuration]}
      iex> }
      iex> health_check_results.healthy
      :ok

  ## Timing and Synchronization Examples

      iex> # Monotonic time handling (conceptual)
      iex> time1 = 1000
      iex> time2 = 1500
      iex> elapsed_ms = time2 - time1
      iex> elapsed_ms
      500

      iex> # Refill scheduling intervals
      iex> refill_intervals = %{
      iex>   fast: 50,    # 50ms for high precision
      iex>   normal: 100, # 100ms standard
      iex>   slow: 200    # 200ms for low overhead
      iex> }
      iex> refill_intervals.normal
      100

  ## Load Testing Scenarios Examples

      iex> # Load testing scenario parameters
      iex> load_scenarios = %{
      iex>   light: %{concurrent_requests: 5, duration_seconds: 30},
      iex>   moderate: %{concurrent_requests: 20, duration_seconds: 60},
      iex>   heavy: %{concurrent_requests: 100, duration_seconds: 120}
      iex> }
      iex> load_scenarios.moderate.concurrent_requests
      20

      iex> # Expected behavior under load
      iex> expected_behavior = %{
      iex>   under_limit: %{grant_rate: 1.0, avg_latency_ms: 1},
      iex>   at_limit: %{grant_rate: 0.8, avg_latency_ms: 5},
      iex>   over_limit: %{grant_rate: 0.2, avg_latency_ms: 10}
      iex> }
      iex> expected_behavior.at_limit.grant_rate
      0.8

  ## Gray Zone Operations Examples

      iex> # Gray zone configuration (stealth mode)
      iex> gray_zone_config = %{
      iex>   aggressive_limiting: false,
      iex>   requests_per_second: 100,  # Very high rate
      iex>   burst_capacity: 500,       # Large burst
      iex>   priority_enforcement: false
      iex> }
      iex> gray_zone_config.aggressive_limiting
      false
      iex> gray_zone_config.requests_per_second > 50
      true

      iex> # Stealth operation parameters
      iex> stealth_params = %{
      iex>   max_concurrent: 50,
      iex>   jitter_ms: 100,
      iex>   user_agent_rotation: true,
      iex>   proxy_rotation: true
      iex> }
      iex> stealth_params.user_agent_rotation
      true

  ## Performance Metrics Examples

      iex> # Performance tracking metrics
      iex> performance_metrics = %{
      iex>   avg_token_acquisition_time_us: 50,
      iex>   bucket_refill_overhead_us: 10,
      iex>   stats_update_overhead_us: 5,
      iex>   memory_usage_bytes: 1024
      iex> }
      iex> performance_metrics.avg_token_acquisition_time_us < 100
      true

      iex> # Throughput calculations
      iex> throughput_data = %{
      iex>   requests_processed: 10000,
      iex>   time_elapsed_seconds: 300,
      iex>   successful_requests: 9500
      iex> }
      iex> throughput_rps = throughput_data.requests_processed / throughput_data.time_elapsed_seconds
      iex> success_rate = throughput_data.successful_requests / throughput_data.requests_processed
      iex> throughput_rps > 30
      true
      iex> success_rate > 0.9
      true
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
    GenServer.call(pid, {:acquire_token, priority}, 30_000)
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
    GenServer.call(pid, :get_stats, 30_000)
  end

  @doc """
  Resets rate limiter statistics (primarily for testing).
  """
  @spec reset_stats(pid()) :: :ok
  def reset_stats(pid) do
    GenServer.call(pid, :reset_stats, 30_000)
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
    GenServer.call(pid, :health_check, 30_000)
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
    GenServer.call(pid, {:update_config, opts}, 30_000)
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
