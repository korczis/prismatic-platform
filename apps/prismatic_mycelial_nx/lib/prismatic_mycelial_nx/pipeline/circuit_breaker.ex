defmodule PrismaticMycelialNx.Pipeline.CircuitBreaker do
  @moduledoc """
  Circuit breaker with self-healing for pipeline resilience.

  Implements the circuit breaker pattern with three states:
  - **Closed**: Normal operation, failures tracked
  - **Open**: Failing fast, requests rejected
  - **Half-Open**: Testing recovery with limited requests

  ## State Machine

  ```
            success
    +----> CLOSED <-----+
    |        |          |
    |    failures       |
    |    exceed         |
    |    threshold      |
    |        |          |
    |        v     success
    |      OPEN --------> HALF_OPEN
    |        ^               |
    |        |    failure    |
    |        +---------------+
    |                        |
    +------------------------+
           recovery
  ```

  ## Usage

      # Create circuit breaker
      {:ok, breaker} = CircuitBreaker.start_link(
        name: :api_breaker,
        threshold: 5,
        timeout: :timer.seconds(30),
        half_open_max: 3
      )

      # Execute with protection
      case CircuitBreaker.call(breaker, fn -> risky_operation() end) do
        {:ok, result} -> handle_success(result)
        {:error, :circuit_open} -> handle_fallback()
        {:error, reason} -> handle_error(reason)
      end

      # Manual control
      CircuitBreaker.trip(breaker)
      CircuitBreaker.reset(breaker)

  ## Self-Healing

  The circuit breaker automatically attempts recovery:
  1. After timeout, transitions to half-open
  2. Allows limited test requests
  3. Closes on success, reopens on failure
  4. Exponential backoff on repeated failures

  ## Telemetry Events

  - `[:prismatic_mycelial_nx, :circuit_breaker, :state_change]`
  - `[:prismatic_mycelial_nx, :circuit_breaker, :call]`
  - `[:prismatic_mycelial_nx, :circuit_breaker, :trip]`
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  require Logger

  invariant(:circuit_breaker_state_bounded,
    level: :L1,
    description: "Circuit breaker state transitions are bounded to :closed, :open, :half_open",
    verification: :test
  )

  invariant(:failure_count_non_negative,
    level: :L1,
    description: "Failure count is always non-negative",
    verification: :test
  )

  # ============================================================================
  # Types
  # ============================================================================

  @type state_name :: :closed | :open | :half_open
  @type call_result :: {:ok, term()} | {:error, term()}

  @type opts :: [
          name: atom(),
          threshold: pos_integer(),
          timeout: pos_integer(),
          half_open_max: pos_integer(),
          on_state_change: (state_name(), state_name() -> any()) | nil
        ]

  @type t :: %{
          name: atom(),
          state: state_name(),
          failure_count: non_neg_integer(),
          success_count: non_neg_integer(),
          threshold: pos_integer(),
          timeout: pos_integer(),
          half_open_max: pos_integer(),
          half_open_count: non_neg_integer(),
          last_failure_time: integer() | nil,
          consecutive_failures: non_neg_integer(),
          on_state_change: (state_name(), state_name() -> any()) | nil,
          stats: map()
        }

  # ============================================================================
  # Constants
  # ============================================================================

  @default_threshold 5
  @default_timeout to_timeout(second: 30)
  @default_half_open_max 3

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the circuit breaker.

  ## Options

  - `:name` - Process name (required)
  - `:threshold` - Failure count to trip (default: 5)
  - `:timeout` - Time before recovery attempt in ms (default: 30s)
  - `:half_open_max` - Max requests in half-open state (default: 3)
  - `:on_state_change` - Callback on state changes

  ## Examples

      {:ok, _pid} = CircuitBreaker.start_link(
        name: :external_api,
        threshold: 3,
        timeout: :timer.seconds(60)
      )
  """
  @spec start_link(opts()) :: GenServer.on_start()
  def start_link(opts) do
    name = Keyword.fetch!(opts, :name)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Executes a function through the circuit breaker.

  ## Parameters

  - `breaker` - Circuit breaker name or pid
  - `fun` - Zero-arity function to execute
  - `timeout` - Call timeout (default: 5000ms)

  ## Returns

  - `{:ok, result}` - Function succeeded
  - `{:error, :circuit_open}` - Circuit is open
  - `{:error, reason}` - Function failed

  ## Examples

      case CircuitBreaker.call(:api_breaker, fn -> api_request() end) do
        {:ok, response} -> process_response(response)
        {:error, :circuit_open} -> fallback_response()
        {:error, reason} -> handle_error(reason)
      end
  """
  @spec call(GenServer.server(), (-> term()), timeout()) :: call_result()
  def call(breaker, fun, timeout \\ 5000) when is_function(fun, 0) do
    GenServer.call(breaker, {:call, fun}, timeout)
  end

  @doc """
  Manually trips the circuit breaker to open state.

  ## Examples

      :ok = CircuitBreaker.trip(:api_breaker)
  """
  @spec trip(GenServer.server()) :: :ok
  def trip(breaker) do
    GenServer.call(breaker, :trip, 15_000)
  end

  @doc """
  Manually resets the circuit breaker to closed state.

  ## Examples

      :ok = CircuitBreaker.reset(:api_breaker)
  """
  @spec reset(GenServer.server()) :: :ok
  def reset(breaker) do
    GenServer.call(breaker, :reset, 15_000)
  end

  @doc """
  Returns the current state of the circuit breaker.

  ## Returns

  - `:closed` - Normal operation
  - `:open` - Rejecting requests
  - `:half_open` - Testing recovery

  ## Examples

      :closed = CircuitBreaker.state(:api_breaker)
  """
  @spec state(GenServer.server()) :: state_name()
  def state(breaker) do
    GenServer.call(breaker, :state, 15_000)
  end

  @doc """
  Returns detailed circuit breaker statistics.

  ## Examples

      stats = CircuitBreaker.stats(:api_breaker)
      IO.puts("Failure rate: \#{stats.failure_rate}%")
  """
  @spec stats(GenServer.server()) :: map()
  def stats(breaker) do
    GenServer.call(breaker, :stats, 15_000)
  end

  @doc """
  Checks if the circuit breaker allows requests.

  ## Examples

      if CircuitBreaker.allow?(:api_breaker) do
        make_request()
      else
        use_fallback()
      end
  """
  @spec allow?(GenServer.server()) :: boolean()
  def allow?(breaker) do
    GenServer.call(breaker, :allow?, 15_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    name = Keyword.fetch!(opts, :name)
    threshold = Keyword.get(opts, :threshold, @default_threshold)
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    half_open_max = Keyword.get(opts, :half_open_max, @default_half_open_max)
    on_state_change = Keyword.get(opts, :on_state_change)

    state = %{
      name: name,
      state: :closed,
      failure_count: 0,
      success_count: 0,
      threshold: threshold,
      timeout: timeout,
      half_open_max: half_open_max,
      half_open_count: 0,
      last_failure_time: nil,
      consecutive_failures: 0,
      on_state_change: on_state_change,
      stats: %{
        total_calls: 0,
        total_successes: 0,
        total_failures: 0,
        trips: 0,
        recoveries: 0,
        started_at: System.monotonic_time(:millisecond)
      }
    }

    Logger.debug("[CircuitBreaker:#{name}] Started in closed state")

    {:ok, state}
  end

  @impl true
  def handle_call({:call, fun}, _from, state) do
    state = update_in(state, [:stats, :total_calls], &(&1 + 1))

    case check_state(state) do
      {:allow, state} ->
        {result, state} = execute_call(fun, state)
        {:reply, result, state}

      {:reject, state} ->
        emit_telemetry(state, :call, %{allowed: false, state: state.state})
        {:reply, {:error, :circuit_open}, state}
    end
  end

  @impl true
  def handle_call(:trip, _from, state) do
    state = transition_to(state, :open)
    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    state = transition_to(state, :closed)
    state = %{state | failure_count: 0, consecutive_failures: 0}
    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:state, _from, state) do
    {:reply, state.state, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    total = state.stats.total_successes + state.stats.total_failures

    stats =
      Map.merge(state.stats, %{
        current_state: state.state,
        failure_count: state.failure_count,
        threshold: state.threshold,
        timeout_ms: state.timeout,
        uptime_ms: System.monotonic_time(:millisecond) - state.stats.started_at,
        failure_rate:
          if total > 0 do
            Float.round(state.stats.total_failures / total * 100, 2)
          else
            0.0
          end
      })

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:allow?, _from, state) do
    case check_state(state) do
      {:allow, state} -> {:reply, true, state}
      {:reject, state} -> {:reply, false, state}
    end
  end

  @impl true
  def handle_info(:attempt_recovery, %{state: :open} = state) do
    Logger.info("[CircuitBreaker:#{state.name}] Attempting recovery -> half_open")
    state = transition_to(state, :half_open)
    {:noreply, state}
  end

  @impl true
  def handle_info(:attempt_recovery, state) do
    # Ignore if not in open state
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp check_state(%{state: :closed} = state), do: {:allow, state}

  defp check_state(%{state: :open} = state) do
    if should_attempt_recovery?(state) do
      state = transition_to(state, :half_open)
      {:allow, state}
    else
      {:reject, state}
    end
  end

  defp check_state(%{state: :half_open} = state) do
    if state.half_open_count < state.half_open_max do
      {:allow, %{state | half_open_count: state.half_open_count + 1}}
    else
      {:reject, state}
    end
  end

  defp should_attempt_recovery?(state) do
    case state.last_failure_time do
      nil ->
        true

      last_time ->
        # Apply exponential backoff based on consecutive failures
        backoff_multiplier = :math.pow(2, min(state.consecutive_failures, 5))
        effective_timeout = trunc(state.timeout * backoff_multiplier)
        elapsed = System.monotonic_time(:millisecond) - last_time
        elapsed >= effective_timeout
    end
  end

  defp execute_call(fun, state) do
    start_time = System.monotonic_time(:microsecond)

    try do
      result = fun.()
      elapsed = System.monotonic_time(:microsecond) - start_time

      state = record_success(state)

      emit_telemetry(state, :call, %{
        allowed: true,
        success: true,
        duration_us: elapsed,
        state: state.state
      })

      {{:ok, result}, state}
    rescue
      e ->
        elapsed = System.monotonic_time(:microsecond) - start_time

        state = record_failure(state)

        emit_telemetry(state, :call, %{
          allowed: true,
          success: false,
          duration_us: elapsed,
          state: state.state,
          error: Exception.message(e)
        })

        {{:error, Exception.message(e)}, state}
    catch
      :exit, reason ->
        state = record_failure(state)
        {{:error, {:exit, reason}}, state}
    end
  end

  defp record_success(state) do
    state = update_in(state, [:stats, :total_successes], &(&1 + 1))
    state = %{state | success_count: state.success_count + 1, consecutive_failures: 0}

    case state.state do
      :half_open ->
        # Recovery successful
        Logger.info("[CircuitBreaker:#{state.name}] Recovery successful -> closed")
        state = update_in(state, [:stats, :recoveries], &(&1 + 1))
        transition_to(state, :closed)

      _ ->
        state
    end
  end

  defp record_failure(state) do
    state = update_in(state, [:stats, :total_failures], &(&1 + 1))

    state = %{
      state
      | failure_count: state.failure_count + 1,
        consecutive_failures: state.consecutive_failures + 1,
        last_failure_time: System.monotonic_time(:millisecond)
    }

    case state.state do
      :closed when state.failure_count >= state.threshold ->
        Logger.warning("[CircuitBreaker:#{state.name}] Threshold reached (#{state.failure_count}) -> open")

        state = update_in(state, [:stats, :trips], &(&1 + 1))
        transition_to(state, :open)

      :half_open ->
        Logger.warning("[CircuitBreaker:#{state.name}] Recovery failed -> open")
        state = update_in(state, [:stats, :trips], &(&1 + 1))
        transition_to(state, :open)

      _ ->
        state
    end
  end

  defp transition_to(state, new_state) do
    old_state = state.state

    if old_state == new_state do
      state

      # Call callback if provided

      # Schedule recovery attempt if transitioning to open
    else
      Logger.debug("[CircuitBreaker:#{state.name}] #{old_state} -> #{new_state}")

      emit_telemetry(state, :state_change, %{
        from: old_state,
        to: new_state
      })

      if state.on_state_change do
        state.on_state_change.(old_state, new_state)
      end

      if new_state == :open do
        Process.send_after(self(), :attempt_recovery, state.timeout)
      end

      new_state_data =
        case new_state do
          :closed -> %{failure_count: 0, half_open_count: 0}
          :open -> %{half_open_count: 0}
          :half_open -> %{half_open_count: 0}
        end

      Map.merge(%{state | state: new_state}, new_state_data)
    end
  end

  defp emit_telemetry(state, event, measurements) do
    :telemetry.execute(
      [:prismatic_mycelial_nx, :circuit_breaker, event],
      Map.put(measurements, :timestamp, System.monotonic_time(:microsecond)),
      %{name: state.name}
    )
  end
end

# ============================================================================
# Circuit Breaker Registry
# ============================================================================

defmodule PrismaticMycelialNx.Pipeline.CircuitBreaker.Registry do
  @moduledoc """
  Registry for managing multiple circuit breakers.

  ## Usage

      # Start the registry
      {:ok, _pid} = Registry.start_link()

      # Create or get circuit breaker
      breaker = Registry.get_or_create(:api_breaker, threshold: 5)

      # List all breakers
      breakers = Registry.list()

      # Get all stats
      stats = Registry.all_stats()
  """

  use GenServer

  alias PrismaticMycelialNx.Pipeline.CircuitBreaker

  @doc """
  Starts the circuit breaker registry.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Gets or creates a circuit breaker by name.
  """
  @spec get_or_create(atom(), keyword()) :: pid()
  def get_or_create(name, opts \\ []) do
    GenServer.call(__MODULE__, {:get_or_create, name, opts}, 15_000)
  end

  @doc """
  Lists all registered circuit breakers.
  """
  @spec list() :: [atom()]
  def list do
    GenServer.call(__MODULE__, :list, 15_000)
  end

  @doc """
  Returns stats for all circuit breakers.
  """
  @spec all_stats() :: map()
  def all_stats do
    GenServer.call(__MODULE__, :all_stats, 15_000)
  end

  @impl true
  def init(_opts) do
    {:ok, %{breakers: %{}}}
  end

  @impl true
  def handle_call({:get_or_create, name, opts}, _from, state) do
    case Map.get(state.breakers, name) do
      nil ->
        {:ok, pid} = CircuitBreaker.start_link(Keyword.put(opts, :name, name))
        state = put_in(state, [:breakers, name], pid)
        {:reply, pid, state}

      pid ->
        {:reply, pid, state}
    end
  end

  @impl true
  def handle_call(:list, _from, state) do
    {:reply, Map.keys(state.breakers), state}
  end

  @impl true
  def handle_call(:all_stats, _from, state) do
    stats =
      state.breakers
      |> Map.new(fn {name, pid} ->
        {name, CircuitBreaker.stats(pid)}
      end)

    {:reply, stats, state}
  end
end
