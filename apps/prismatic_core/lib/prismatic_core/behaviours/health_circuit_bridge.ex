defmodule PrismaticCore.Behaviours.HealthCircuitBridge do
  @moduledoc """
  Health-to-Circuit Breaker Bridge - Cross-Domain Fault Tolerance.

  This behaviour provides a standardized interface for bridging health monitoring
  systems to circuit breaker implementations, enabling automatic circuit control
  based on health metrics across all Prismatic Platform domains.

  ## Design Principles

  1. **Bidirectional Coordination**: Health → Circuit and Circuit → Health
  2. **Threshold-Based Control**: Configurable thresholds for state transitions
  3. **Hysteresis Prevention**: Debouncing to prevent state oscillation
  4. **Domain-Agnostic**: Works with any health check and circuit breaker
  5. **Observable**: Full telemetry integration for monitoring

  ## Architecture

  ```
  ┌─────────────────┐     ┌──────────────────────┐     ┌───────────────────┐
  │  Health Check   │────►│  Health-Circuit      │────►│  Circuit Breaker  │
  │  Systems        │     │  Bridge              │     │  Instances        │
  │  (Multiple)     │◄────│                      │◄────│  (Multiple)       │
  └─────────────────┘     └──────────────────────┘     └───────────────────┘
         ▲                         │                           ▲
         │                         ▼                           │
         │              ┌──────────────────┐                   │
         └──────────────│   Telemetry &    │───────────────────┘
                        │   Metrics        │
                        └──────────────────┘
  ```

  ## Health-to-Circuit Mapping

  | Health Status | Health Score | Circuit Action |
  |---------------|--------------|----------------|
  | :healthy      | >= 80        | Close circuit  |
  | :degraded     | 50-79        | Half-open      |
  | :unhealthy    | < 50         | Open circuit   |

  ## Callbacks

  Required:
  - `health_check/0` - Perform health check, return status
  - `circuit_status/0` - Get current circuit breaker state
  - `trip_circuit/1` - Open the circuit breaker
  - `reset_circuit/0` - Close the circuit breaker

  Optional:
  - `half_open_circuit/0` - Set circuit to half-open
  - `on_state_change/2` - Callback for state transitions
  - `config/0` - Get bridge configuration

  ## Implementation Example

      defmodule MyService.HealthCircuitBridge do
        use PrismaticCore.Behaviours.HealthCircuitBridge,
          service: :my_service,
          healthy_threshold: 80,
          degraded_threshold: 50

        @impl true
        def health_check do
          MyService.HealthCheck.comprehensive_health_check()
        end

        @impl true
        def circuit_status do
          MyService.CircuitBreaker.status()
        end

        @impl true
        def trip_circuit(reason) do
          MyService.CircuitBreaker.open(reason)
        end

        @impl true
        def reset_circuit do
          MyService.CircuitBreaker.reset()
        end
      end

  ## Usage

      # Sync circuit state based on health
      bridge = MyService.HealthCircuitBridge.sync()

      # Create health-aware circuit wrapper
      result = HealthCircuitBridge.execute(bridge, fn ->
        MyService.risky_operation()
      end)

  """

  require Logger

  # ===========================================================================
  # Type Definitions
  # ===========================================================================

  @typedoc "Health status from health check"
  @type health_status :: :healthy | :degraded | :unhealthy | :unknown

  @typedoc "Circuit breaker state"
  @type circuit_state :: :closed | :open | :half_open

  @typedoc "Health score (0-100)"
  @type health_score :: non_neg_integer()

  @typedoc "Service identifier"
  @type service_name :: atom()

  @typedoc "Bridge state"
  @type bridge_state :: %{
          service: service_name(),
          last_health: health_status(),
          last_score: health_score(),
          last_circuit: circuit_state(),
          sync_count: non_neg_integer(),
          last_sync: DateTime.t() | nil,
          state_changes: non_neg_integer(),
          config: config()
        }

  @typedoc "Bridge configuration"
  @type config :: %{
          healthy_threshold: health_score(),
          degraded_threshold: health_score(),
          debounce_ms: non_neg_integer(),
          auto_sync: boolean(),
          sync_interval_ms: non_neg_integer()
        }

  @typedoc "State transition reason"
  @type transition_reason ::
          :health_degraded
          | :health_recovered
          | :health_critical
          | :manual_reset
          | :debounce_delay
          | :sync_triggered

  # ===========================================================================
  # Required Callbacks
  # ===========================================================================

  @doc """
  Perform a health check and return the result.

  Should return a map with at least `:status` and `:score` keys.

  ## Returns

  Map with health information including status and score.
  """
  @callback health_check() :: %{status: health_status(), score: health_score()}

  @doc """
  Get the current circuit breaker state.

  ## Returns

  Current circuit state atom.
  """
  @callback circuit_status() :: circuit_state()

  @doc """
  Trip (open) the circuit breaker.

  ## Parameters

  - `reason` - Reason for tripping the circuit

  ## Returns

  `:ok` or `{:error, reason}`.
  """
  @callback trip_circuit(transition_reason()) :: :ok | {:error, term()}

  @doc """
  Reset (close) the circuit breaker.

  ## Returns

  `:ok` or `{:error, reason}`.
  """
  @callback reset_circuit() :: :ok | {:error, term()}

  # ===========================================================================
  # Optional Callbacks
  # ===========================================================================

  @doc """
  Set circuit to half-open state (testing recovery).

  Default: same as trip_circuit with :testing_recovery reason.
  """
  @callback half_open_circuit() :: :ok | {:error, term()}

  @doc """
  Called when state transitions occur.

  ## Parameters

  - `old_state` - Previous bridge state
  - `new_state` - New bridge state
  """
  @callback on_state_change(bridge_state(), bridge_state()) :: :ok

  @doc """
  Get bridge configuration.

  ## Returns

  Configuration map.
  """
  @callback config() :: config()

  @optional_callbacks [half_open_circuit: 0, on_state_change: 2, config: 0]

  # ===========================================================================
  # Default Configuration
  # ===========================================================================

  @default_config %{
    healthy_threshold: 80,
    degraded_threshold: 50,
    debounce_ms: 5_000,
    auto_sync: false,
    sync_interval_ms: 30_000
  }

  # ===========================================================================
  # Using Macro
  # ===========================================================================

  @doc """
  Use this module to implement the HealthCircuitBridge behaviour.

  ## Options

  - `:service` - Service name (required)
  - `:healthy_threshold` - Score threshold for healthy status (default: 80)
  - `:degraded_threshold` - Score threshold for degraded status (default: 50)
  - `:debounce_ms` - Debounce time to prevent oscillation (default: 5000)
  - `:auto_sync` - Enable automatic synchronization (default: false)
  """
  defmacro __using__(opts) do
    service = Keyword.fetch!(opts, :service)

    config =
      Map.merge(@default_config, %{
        healthy_threshold: Keyword.get(opts, :healthy_threshold, 80),
        degraded_threshold: Keyword.get(opts, :degraded_threshold, 50),
        debounce_ms: Keyword.get(opts, :debounce_ms, 5_000),
        auto_sync: Keyword.get(opts, :auto_sync, false),
        sync_interval_ms: Keyword.get(opts, :sync_interval_ms, 30_000)
      })

    quote do
      @behaviour PrismaticCore.Behaviours.HealthCircuitBridge

      @bridge_service unquote(service)
      @bridge_config unquote(Macro.escape(config))

      @doc """
      Get the service name for this bridge.
      """
      @spec service() :: atom()
      def service, do: @bridge_service

      @doc """
      Get bridge configuration.
      """
      @impl PrismaticCore.Behaviours.HealthCircuitBridge
      def config, do: @bridge_config

      @doc """
      Set circuit to half-open state.
      Default: calls trip_circuit with :testing_recovery.
      """
      @impl PrismaticCore.Behaviours.HealthCircuitBridge
      def half_open_circuit do
        trip_circuit(:testing_recovery)
      end

      @doc """
      State change callback.
      Default: logs the transition.
      """
      @impl PrismaticCore.Behaviours.HealthCircuitBridge
      def on_state_change(old_state, new_state) do
        require Logger

        if old_state.last_health != new_state.last_health or
             old_state.last_circuit != new_state.last_circuit do
          Logger.info(
            "[HealthCircuitBridge:#{@bridge_service}] State change: " <>
              "health #{old_state.last_health} → #{new_state.last_health}, " <>
              "circuit #{old_state.last_circuit} → #{new_state.last_circuit}"
          )
        end

        :ok
      end

      @doc """
      Synchronize circuit breaker state based on health.

      Returns updated bridge state.
      """
      @spec sync() :: PrismaticCore.Behaviours.HealthCircuitBridge.bridge_state()
      def sync do
        PrismaticCore.Behaviours.HealthCircuitBridge.sync(__MODULE__)
      end

      @doc """
      Execute a function with health-aware circuit protection.

      ## Parameters

      - `fun` - Function to execute
      - `opts` - Options (fallback, timeout)

      ## Returns

      Function result or fallback value.
      """
      @spec execute((-> term()), keyword()) :: {:ok, term()} | {:error, term()}
      def execute(fun, opts \\ []) do
        PrismaticCore.Behaviours.HealthCircuitBridge.execute(__MODULE__, fun, opts)
      end

      @doc """
      Get current bridge state.
      """
      @spec state() :: PrismaticCore.Behaviours.HealthCircuitBridge.bridge_state()
      def state do
        PrismaticCore.Behaviours.HealthCircuitBridge.get_state(__MODULE__)
      end

      defoverridable half_open_circuit: 0, on_state_change: 2, config: 0
    end
  end

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Synchronize circuit breaker state based on current health.

  This is the core function that bridges health to circuit state.

  ## Parameters

  - `module` - Bridge implementation module

  ## Returns

  Updated bridge state.
  """
  @spec sync(module()) :: bridge_state()
  @doc """
  Executes sync.

    iex> PrismaticCore.Behaviours.HealthCircuitBridge.sync(arg_1)
    result

    iex> PrismaticCore.Behaviours.HealthCircuitBridge.sync(arg_2)
    result

    iex> PrismaticCore.Behaviours.HealthCircuitBridge.sync(arg_3)
    result
  """
  def sync(module) do
    config = module.config()

    # Get current health and circuit state
    health_result = module.health_check()
    circuit_state = module.circuit_status()

    health_status = Map.get(health_result, :status, :unknown)
    health_score = Map.get(health_result, :score, 0)

    # Determine target circuit state based on health
    target_circuit = determine_target_circuit(health_status, health_score, config)

    # Get previous state for comparison
    old_state = get_state(module)

    # Apply circuit state change if needed
    new_circuit =
      if should_transition?(circuit_state, target_circuit, old_state, config) do
        apply_circuit_transition(module, circuit_state, target_circuit)
      else
        circuit_state
      end

    # Build new state
    new_state = %{
      service: module.service(),
      last_health: health_status,
      last_score: health_score,
      last_circuit: new_circuit,
      sync_count: old_state.sync_count + 1,
      last_sync: DateTime.utc_now() |> DateTime.truncate(:second),
      state_changes:
        if(old_state.last_circuit != new_circuit,
          do: old_state.state_changes + 1,
          else: old_state.state_changes
        ),
      config: config
    }

    # Store state
    put_state(module, new_state)

    # Emit telemetry
    emit_sync_telemetry(module, old_state, new_state)

    # Call state change callback
    if old_state.last_health != new_state.last_health or
         old_state.last_circuit != new_state.last_circuit do
      module.on_state_change(old_state, new_state)
    end

    new_state
  end

  @doc """
  Execute a function with health-aware circuit protection.

  First syncs health to circuit state, then executes through circuit breaker.

  ## Parameters

  - `module` - Bridge implementation module
  - `fun` - Function to execute
  - `opts` - Options

  ## Options

  - `:fallback` - Function to call when circuit is open
  - `:timeout` - Execution timeout in milliseconds

  ## Returns

  `{:ok, result}` or `{:error, reason}`.
  """
  @spec execute(module(), (-> term()), keyword()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes execute.

    iex> PrismaticCore.Behaviours.HealthCircuitBridge.execute(arg_1, fn x -> x end, arg_1)
    result

    iex> PrismaticCore.Behaviours.HealthCircuitBridge.execute(arg_2, fn x -> x end, arg_2)
    result

    iex> PrismaticCore.Behaviours.HealthCircuitBridge.execute(arg_3, fn x -> x end, arg_3)
    result
  """
  def execute(module, fun, opts \\ []) do
    fallback = Keyword.get(opts, :fallback, fn -> {:error, :circuit_open} end)
    timeout = Keyword.get(opts, :timeout, 5_000)

    # Sync health to circuit first
    state = sync(module)

    case state.last_circuit do
      :closed ->
        # Circuit closed - execute function
        execute_with_timeout(fun, timeout)

      :half_open ->
        # Circuit half-open - execute but monitor closely
        result = execute_with_timeout(fun, timeout)

        case result do
          {:ok, _} ->
            # Success - try to close circuit
            module.reset_circuit()
            result

          {:error, _} = error ->
            # Failure - trip circuit
            module.trip_circuit(:health_degraded)
            error
        end

      :open ->
        # Circuit open - use fallback
        {:error, {:circuit_open, fallback.()}}
    end
  end

  @doc """
  Get the current bridge state for a module.

  ## Parameters

  - `module` - Bridge implementation module

  ## Returns

  Current bridge state.
  """
  @spec get_state(module()) :: bridge_state()
  @doc """
  Gets state given module.

    iex> PrismaticCore.Behaviours.HealthCircuitBridge.get_state(arg_1)
    {:ok, result}

    iex> PrismaticCore.Behaviours.HealthCircuitBridge.get_state(arg_2)
    {:ok, result}

    iex> PrismaticCore.Behaviours.HealthCircuitBridge.get_state(arg_3)
    {:ok, result}
  """
  def get_state(module) do
    key = state_key(module)

    case :persistent_term.get(key, nil) do
      nil -> initial_state(module)
      state -> state
    end
  end

  @doc """
  Create a monitoring process that periodically syncs health to circuit.

  ## Parameters

  - `module` - Bridge implementation module
  - `opts` - Options

  ## Options

  - `:interval_ms` - Sync interval (default from config)
  - `:name` - Process name

  ## Returns

  `{:ok, pid}` or `{:error, reason}`.
  """
  @spec start_monitor(module(), keyword()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts monitor given module.

    iex> PrismaticCore.Behaviours.HealthCircuitBridge.start_monitor(arg_1, arg_1)
    result

    iex> PrismaticCore.Behaviours.HealthCircuitBridge.start_monitor(arg_2, arg_2)
    result

    iex> PrismaticCore.Behaviours.HealthCircuitBridge.start_monitor(arg_3, arg_3)
    result
  """
  def start_monitor(module, opts \\ []) do
    config = module.config()
    interval = Keyword.get(opts, :interval_ms, config.sync_interval_ms)
    _name = Keyword.get(opts, :name)

    Task.start_link(fn ->
      monitor_loop(module, interval)
    end)
  end

  @doc """
  Aggregate health from multiple bridge modules.

  ## Parameters

  - `modules` - List of bridge modules

  ## Returns

  Aggregated health status.
  """
  @spec aggregate_health([module()]) :: %{
          overall_status: health_status(),
          overall_score: health_score(),
          services: [bridge_state()]
        }
  def aggregate_health(modules) do
    states = Enum.map(modules, &get_state/1)

    {score_sum, count} =
      Enum.reduce(states, {0, 0}, fn state, {sum, cnt} ->
        {sum + state.last_score, cnt + 1}
      end)

    overall_score = if count > 0, do: div(score_sum, count), else: 0

    overall_status =
      cond do
        overall_score >= 80 -> :healthy
        overall_score >= 50 -> :degraded
        true -> :unhealthy
      end

    %{
      overall_status: overall_status,
      overall_score: overall_score,
      services: states
    }
  end

  @doc """
  Check if all circuits are closed.

  ## Parameters

  - `modules` - List of bridge modules

  ## Returns

  `true` if all circuits are closed.
  """
  @spec all_circuits_closed?([module()]) :: boolean()
  def all_circuits_closed?(modules) do
    Enum.all?(modules, fn module ->
      get_state(module).last_circuit == :closed
    end)
  end

  @doc """
  Check if any circuit is open.

  ## Parameters

  - `modules` - List of bridge modules

  ## Returns

  `true` if any circuit is open.
  """
  @spec any_circuit_open?([module()]) :: boolean()
  def any_circuit_open?(modules) do
    Enum.any?(modules, fn module ->
      get_state(module).last_circuit == :open
    end)
  end

  # ===========================================================================
  # Private Functions
  # ===========================================================================

  defp initial_state(module) do
    %{
      service: module.service(),
      last_health: :unknown,
      last_score: 0,
      last_circuit: :closed,
      sync_count: 0,
      last_sync: nil,
      state_changes: 0,
      config: module.config()
    }
  end

  defp state_key(module) do
    {:health_circuit_bridge, module}
  end

  defp put_state(module, state) do
    :persistent_term.put(state_key(module), state)
  end

  defp determine_target_circuit(health_status, score, config) do
    cond do
      health_status == :healthy and score >= config.healthy_threshold ->
        :closed

      health_status == :degraded or
          (score >= config.degraded_threshold and score < config.healthy_threshold) ->
        :half_open

      health_status == :unhealthy or score < config.degraded_threshold ->
        :open

      true ->
        # Unknown state - maintain current
        :closed
    end
  end

  defp should_transition?(current, target, old_state, config) do
    # Don't transition to same state
    if current == target do
      false
    else
      # Check debounce
      case old_state.last_sync do
        nil ->
          true

        last_sync ->
          elapsed = DateTime.diff(DateTime.utc_now(), last_sync, :millisecond)
          elapsed >= config.debounce_ms
      end
    end
  end

  defp apply_circuit_transition(module, current, target) do
    result =
      case {current, target} do
        {_, :open} ->
          module.trip_circuit(:health_critical)

        {_, :half_open} ->
          module.half_open_circuit()

        {_, :closed} ->
          module.reset_circuit()
      end

    case result do
      :ok -> target
      {:error, _} -> current
    end
  end

  defp execute_with_timeout(fun, timeout) do
    task = Task.async(fn -> fun.() end)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, result} ->
        case result do
          {:ok, _} = success -> success
          {:error, _} = error -> error
          other -> {:ok, other}
        end

      nil ->
        {:error, :timeout}
    end
  end

  defp monitor_loop(module, interval) do
    sync(module)
    # Use Process.send_after for non-blocking monitoring instead of Process.sleep
    Process.send_after(self(), {:continue_monitor, module, interval}, interval)
    receive do
      {:continue_monitor, mod, int} -> monitor_loop(mod, int)
    end
  end

  defp emit_sync_telemetry(module, old_state, new_state) do
    measurements = %{
      health_score: new_state.last_score,
      sync_count: new_state.sync_count,
      state_changes: new_state.state_changes
    }

    metadata = %{
      service: module.service(),
      health_status: new_state.last_health,
      circuit_state: new_state.last_circuit,
      health_changed: old_state.last_health != new_state.last_health,
      circuit_changed: old_state.last_circuit != new_state.last_circuit
    }

    :telemetry.execute(
      [:prismatic, :health_circuit_bridge, :sync],
      measurements,
      metadata
    )

    if old_state.last_circuit != new_state.last_circuit do
      :telemetry.execute(
        [:prismatic, :health_circuit_bridge, :circuit_transition],
        %{timestamp: System.system_time()},
        %{
          service: module.service(),
          from: old_state.last_circuit,
          to: new_state.last_circuit,
          reason: transition_reason(old_state, new_state)
        }
      )
    end
  end

  defp transition_reason(old_state, new_state) do
    cond do
      new_state.last_health == :unhealthy -> :health_critical
      new_state.last_health == :degraded and old_state.last_health == :healthy -> :health_degraded
      new_state.last_health == :healthy and old_state.last_health != :healthy -> :health_recovered
      true -> :sync_triggered
    end
  end
end
