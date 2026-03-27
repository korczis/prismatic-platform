# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintCore.RateLimiter.TestMode do
  @moduledoc """
  Test Mode for Rate Limiter - Enables E2E Testing Under Simulated Rate Limits.

  ## ARCHER SUPREME TEST MODE ARCHITECTURE

  Enables full E2E integration testing even when external APIs have rate limits:
  - **Simulation Control**: Configure rate limit simulation probability
  - **Delay Simulation**: Add realistic delays to match production behavior
  - **Circuit Breaker Testing**: Test circuit breaker behavior under load
  - **Backpressure Testing**: Verify Broadway/GenStage backpressure handling
  - **Recovery Testing**: Test recovery from rate limit scenarios

  ## Features

  - **Configurable Simulation**: Control what percentage of requests are rate limited
  - **Realistic Delays**: Add delays that match real API behavior
  - **Deterministic Testing**: Seed-based reproducible test scenarios
  - **Telemetry Integration**: Track simulated vs real rate limits
  - **Circuit Breaker Testing**: Force circuit breaker state changes
  - **Backpressure Verification**: Test Broadway pipeline behavior under pressure

  ## Usage

      # Enable test mode with 30% rate limit simulation
      TestMode.enable(
        simulate_rate_limit: 0.3,
        simulate_delays: true,
        min_delay: 100,
        max_delay: 1000,
        seed: 12345  # For reproducible tests
      )

      # Test circuit breaker behavior
      TestMode.force_circuit_breaker(:open)

      # Test recovery scenarios
      TestMode.simulate_recovery_period(5_000)

      # Run integration tests - now they work even with rate limited APIs
      {:ok, details} = EmailIntelligence.get_details("test@example.com")

      # Disable test mode
      TestMode.disable()

  ## Integration Test Examples

      # Test Broadway pipeline under rate pressure
      test "broadway pipeline handles rate limiting gracefully" do
        TestMode.enable(simulate_rate_limit: 0.8)  # 80% rate limited

        emails = ["test1@example.com", "test2@example.com", "test3@example.com"]
        results = Broadway.process_emails(emails)

        # All emails should eventually be processed
        assert length(results) == length(emails)
        # Should have backpressure telemetry events
        assert_received {:telemetry_event, [:broadway, :backpressure], _}
      end
  """

  use GenServer
  require Logger

  @table_name :rate_limiter_test_mode

  @type test_mode_config :: %{
          enabled: boolean(),
          simulate_rate_limit: float(),
          simulate_delays: boolean(),
          min_delay: pos_integer(),
          max_delay: pos_integer(),
          circuit_breaker_state: :closed | :open | :half_open,
          seed: integer() | nil,
          recovery_period: pos_integer() | nil,
          recovery_start_time: integer() | nil
        }

  @default_config %{
    enabled: false,
    simulate_rate_limit: 0.0,
    simulate_delays: false,
    min_delay: 100,
    max_delay: 1000,
    circuit_breaker_state: :closed,
    seed: nil,
    recovery_period: nil,
    recovery_start_time: nil
  }

  # =============================================================================
  # Public API
  # =============================================================================

  @doc "Starts the TestMode GenServer."
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec enable(keyword()) :: :ok
  @doc "Enable test mode with configuration."
  def enable(opts \\ []) do
    config = Enum.into(opts, @default_config) |> Map.put(:enabled, true)

    # Set random seed if provided
    if config.seed do
      :rand.seed(:exsplus, {config.seed, config.seed, config.seed})
    end

    ensure_ets_table()
    :ets.insert(@table_name, {:config, config})

    Logger.info("Rate Limiter Test Mode enabled: #{inspect(opts)}")

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_osint, :rate_limiter, :test_mode_enabled],
      %{},
      config
    )

    :ok
  end

  @spec disable() :: :ok
  @doc "Disable test mode."
  def disable do
    ensure_ets_table()
    :ets.insert(@table_name, {:config, %{@default_config | enabled: false}})

    Logger.info("Rate Limiter Test Mode disabled")

    :telemetry.execute(
      [:prismatic_osint, :rate_limiter, :test_mode_disabled],
      %{},
      %{}
    )

    :ok
  end

  @spec should_simulate_rate_limit?() :: boolean()
  @doc "Check if request should be rate limited in test mode."
  def should_simulate_rate_limit? do
    case get_config() do
      %{enabled: true, simulate_rate_limit: rate} when rate > 0.0 ->
        # Check if we're in recovery period
        if in_recovery_period?() do
          false
        else
          random_value = :rand.uniform()
          should_limit = random_value < rate

          if should_limit do
            emit_simulated_rate_limit()
          end

          should_limit
        end

      _ ->
        false
    end
  end

  @spec get_simulated_delay() :: pos_integer()
  @doc "Get simulated delay if delay simulation is enabled."
  def get_simulated_delay do
    case get_config() do
      %{enabled: true, simulate_delays: true, min_delay: min, max_delay: max} ->
        min + :rand.uniform(max - min)

      _ ->
        0
    end
  end

  @spec force_circuit_breaker(:open | :closed | :half_open) :: :ok
  @doc "Force circuit breaker to specific state for testing."
  def force_circuit_breaker(state) when state in [:open, :closed, :half_open] do
    config = get_config()
    new_config = %{config | circuit_breaker_state: state}
    update_config(new_config)

    Logger.info("Circuit breaker forced to state: #{state}")

    :telemetry.execute(
      [:prismatic_osint, :rate_limiter, :circuit_breaker_forced],
      %{},
      %{state: state}
    )

    :ok
  end

  @spec simulate_recovery_period(pos_integer()) :: :ok
  @doc "Simulate recovery period where rate limiting is temporarily disabled."
  # REAL:DEMO_OK - demo/simulation data generator
  def simulate_recovery_period(duration_ms) when is_integer(duration_ms) and duration_ms > 0 do
    config = get_config()

    new_config = %{
      config
      | recovery_period: duration_ms,
        recovery_start_time: System.monotonic_time(:millisecond)
    }

    update_config(new_config)

    # Schedule recovery period end
    Process.send_after(__MODULE__, :end_recovery_period, duration_ms)

    Logger.info("Recovery period started: #{duration_ms}ms")

    :telemetry.execute(
      [:prismatic_osint, :rate_limiter, :recovery_period_started],
      %{duration: duration_ms},
      %{}
    )

    :ok
  end

  @spec get_status() :: map()
  @doc "Get current test mode configuration."
  def get_status do
    config = get_config()

    %{
      enabled: config.enabled,
      rate_limit_simulation: config.simulate_rate_limit,
      delay_simulation: config.simulate_delays,
      circuit_breaker_state: config.circuit_breaker_state,
      in_recovery: in_recovery_period?(),
      recovery_remaining: recovery_time_remaining()
    }
  end

  @spec reset() :: :ok
  @doc "Reset test mode to default configuration."
  def reset do
    ensure_ets_table()
    :ets.insert(@table_name, {:config, @default_config})
    Logger.info("Rate Limiter Test Mode reset to defaults")
    :ok
  end

  # =============================================================================
  # GenServer Implementation
  # =============================================================================

  @doc false
  @impl GenServer
  def init(_opts) do
    ensure_ets_table()
    {:ok, %{}}
  end

  @doc false
  @impl GenServer
  def handle_info(:end_recovery_period, state) do
    config = get_config()

    new_config = %{
      config
      | recovery_period: nil,
        recovery_start_time: nil
    }

    update_config(new_config)

    Logger.info("Recovery period ended")

    :telemetry.execute(
      [:prismatic_osint, :rate_limiter, :recovery_period_ended],
      %{},
      %{}
    )

    {:noreply, state}
  end

  # =============================================================================
  # Private Functions
  # =============================================================================

  defp ensure_ets_table do
    unless :ets.whereis(@table_name) != :undefined do
      :ets.new(@table_name, [:set, :public, :named_table, read_concurrency: true])
      :ets.insert(@table_name, {:config, @default_config})
    end
  end

  defp get_config do
    ensure_ets_table()

    case :ets.lookup(@table_name, :config) do
      [{:config, config}] -> config
      [] -> @default_config
    end
  end

  defp update_config(config) do
    ensure_ets_table()
    :ets.insert(@table_name, {:config, config})
  end

  defp in_recovery_period? do
    config = get_config()

    case config do
      %{recovery_period: period, recovery_start_time: start_time}
      when is_integer(period) and is_integer(start_time) ->
        current_time = System.monotonic_time(:millisecond)
        current_time - start_time < period

      _ ->
        false
    end
  end

  defp recovery_time_remaining do
    config = get_config()

    case config do
      %{recovery_period: period, recovery_start_time: start_time}
      when is_integer(period) and is_integer(start_time) ->
        current_time = System.monotonic_time(:millisecond)
        remaining = period - (current_time - start_time)
        max(0, remaining)

      _ ->
        0
    end
  end

  defp emit_simulated_rate_limit do
    :telemetry.execute(
      [:prismatic_osint, :rate_limiter, :simulated_rate_limit],
      %{},
      %{type: :test_mode}
    )
  end

  # =============================================================================
  # Test Helpers
  # =============================================================================

  @spec with_seed(integer(), (-> term())) :: term()
  @doc "Helper for deterministic testing with seed."
  def with_seed(seed, fun) when is_function(fun, 0) do
    old_seed = :rand.export_seed()

    try do
      :rand.seed(:exsplus, {seed, seed, seed})
      fun.()
    after
      :rand.seed(old_seed)
    end
  end

  @spec simulate_sequence([term()]) :: true
  @doc "Simulate a sequence of rate limit responses for testing."
  # REAL:DEMO_OK - demo/simulation data generator
  def simulate_sequence(responses) when is_list(responses) do
    config = get_config()

    # Create deterministic sequence
    sequence_config = Map.put(config, :response_sequence, responses)
    update_config(sequence_config)
  end

  @spec with_config(keyword() | map(), (-> term())) :: term()
  @doc "Helper to run test with specific rate limit configuration."
  def with_config(config, fun) when is_function(fun, 0) do
    old_config = get_config()

    try do
      new_config = Map.merge(old_config, Enum.into(config, %{}))
      update_config(new_config)
      fun.()
    after
      update_config(old_config)
    end
  end
end
