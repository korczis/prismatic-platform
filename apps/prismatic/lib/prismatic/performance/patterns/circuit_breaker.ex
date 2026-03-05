defmodule Prismatic.Performance.Patterns.CircuitBreaker do
  @moduledoc """
  Circuit breaker pattern for graceful degradation and automatic recovery.

  Replaces sleep-based error handling with proper circuit breaker state management,
  providing immediate feedback and preventing cascading failures.

  ## Performance Characteristics

  **Sleep-Based Error Handling** (Blocking):
  ```elixir
  @spec call_external_service() :: term()
  def call_external_service do
    case HTTPClient.get(url) do
      {:ok, result} -> {:ok, result}
      {:error, _reason} ->
        Process.sleep(5000)  # Block for 5 seconds
        {:error, :service_unavailable}
    end
  end
  ```
  - Response time: Always 5+ seconds on failure
  - Resource waste: Process blocked during sleep
  - No degradation strategy

  **Circuit Breaker Pattern** (Non-Blocking):
  ```elixir
  @spec call_external_service() :: term()
  def call_external_service do
    CircuitBreaker.call(:external_api, fn ->
      HTTPClient.get(url)
    end)
  end
  ```
  - Response time: <1ms when circuit open (immediate failure)
  - Resource efficiency: No blocked processes
  - Automatic recovery testing (half-open state)
  - Graceful degradation with fallback

  ## Circuit States

  - **:closed** - Normal operation, all requests attempted
  - **:open** - Circuit broken, requests fail immediately (fast-fail)
  - **:half_open** - Testing recovery, limited requests allowed

  ## State Transitions

      closed --(failures >= threshold)--> open
      open --(timeout elapsed)--> half_open
      half_open --(success)--> closed
      half_open --(failure)--> open

  ## Usage

      # Start circuit breaker for a service
      {:ok, _pid} = CircuitBreaker.start_link(
        name: :external_api,
        failure_threshold: 5,
        timeout: 60_000
      )

      # Use circuit breaker
      case CircuitBreaker.call(:external_api, fn ->
        HTTPClient.get("https://external-api.com")
      end) do
        {:ok, result} ->
          handle_success(result)

        {:error, :circuit_breaker_open} ->
          # Service known to be failing, use fallback
          use_cached_data()

        {:error, reason} ->
          handle_error(reason)
      end

  ## Configuration Options

  - `:failure_threshold` - Failures before opening circuit (default: 5)
  - `:success_threshold` - Successes to close circuit from half-open (default: 2)
  - `:timeout` - Cooldown period in ms before testing recovery (default: 60000)
  - `:half_open_max_calls` - Max concurrent calls in half-open state (default: 1)
  - `:on_state_change` - Callback on state transitions
  - `:on_error` - Callback on errors
  - `:telemetry_prefix` - Telemetry event prefix

  ## Example with Fallback

      defmodule ExternalAPIClient do
        alias Prismatic.Performance.Patterns.CircuitBreaker

        @spec get_user_data(term()) :: {:ok, term()} | {:error, term()}
        def get_user_data(user_id) do
          case CircuitBreaker.call(:user_api, fn ->
            HTTPClient.get("/users/\#{user_id}")
          end) do
            {:ok, user_data} ->
              {:ok, user_data}

            {:error, :circuit_breaker_open} ->
              # Circuit open, use cache
              case Cache.get("user:\#{user_id}") do
                {:ok, cached_data} -> {:ok, cached_data}
                {:error, :not_found} -> {:error, :service_unavailable}
              end

            {:error, reason} ->
              {:error, reason}
          end
        end
      end

  ## Telemetry

  Emits telemetry events for monitoring:

  - `[:circuit_breaker, :state_change]` - Circuit state transitions
  - `[:circuit_breaker, :call, :success]` - Successful calls
  - `[:circuit_breaker, :call, :error]` - Failed calls
  - `[:circuit_breaker, :call, :rejected]` - Rejected calls (circuit open)
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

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

  require Logger

  @type state :: :closed | :open | :half_open
  @type circuit_name :: atom()
  @type operation :: (-> {:ok, term()} | {:error, term()})

  defstruct [
    :name,
    :failure_threshold,
    :success_threshold,
    :timeout,
    :half_open_max_calls,
    :on_state_change,
    :on_error,
    :telemetry_prefix,
    state: :closed,
    failure_count: 0,
    success_count: 0,
    last_failure_time: nil,
    half_open_calls: 0
  ]

  @default_failure_threshold 5
  @default_success_threshold 2
  @default_timeout :timer.minutes(1)
  @default_half_open_max_calls 1

  ## Client API

  @doc """
  Start a circuit breaker GenServer.

  ## Options

  - `:name` - Required. Circuit breaker name (atom)
  - `:failure_threshold` - Failures before opening (default: 5)
  - `:success_threshold` - Successes to close from half-open (default: 2)
  - `:timeout` - Cooldown in ms (default: 60000)
  - `:half_open_max_calls` - Max concurrent half-open calls (default: 1)
  - `:on_state_change` - State change callback
  - `:on_error` - Error callback
  - `:telemetry_prefix` - Telemetry prefix (default: [:circuit_breaker])
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    name = Keyword.fetch!(opts, :name)
    GenServer.start_link(__MODULE__, opts, name: via_tuple(name))
  end

  @doc """
  Execute operation through circuit breaker.

  ## Returns

  - `{:ok, result}` - Operation succeeded
  - `{:error, :circuit_breaker_open}` - Circuit open, operation rejected
  - `{:error, reason}` - Operation failed
  """
  @spec call(circuit_name(), operation()) :: {:ok, term()} | {:error, term()}
  def call(name, operation) when is_function(operation, 0) do
    GenServer.call(via_tuple(name), {:call, operation}, 10_000)
  end

  @doc """
  Get current circuit state.

  ## Returns

  - `:closed` - Normal operation
  - `:open` - Circuit broken
  - `:half_open` - Testing recovery
  """
  @spec get_state(circuit_name()) :: state()
  def get_state(name) do
    GenServer.call(via_tuple(name), :get_state, 5_000)
  end

  @doc """
  Get circuit statistics.

  Returns map with:
  - `:state` - Current state
  - `:failure_count` - Current failure count
  - `:success_count` - Current success count
  - `:last_failure_time` - Last failure timestamp
  """
  @spec get_stats(circuit_name()) :: map()
  def get_stats(name) do
    GenServer.call(via_tuple(name), :get_stats, 5_000)
  end

  @doc """
  Manually reset circuit to closed state.

  Use sparingly - automatic recovery is preferred.
  """
  @spec reset(circuit_name()) :: :ok
  def reset(name) do
    GenServer.cast(via_tuple(name), :reset)
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    name = Keyword.fetch!(opts, :name)

    state = %__MODULE__{
      name: name,
      failure_threshold: Keyword.get(opts, :failure_threshold, @default_failure_threshold),
      success_threshold: Keyword.get(opts, :success_threshold, @default_success_threshold),
      timeout: Keyword.get(opts, :timeout, @default_timeout),
      half_open_max_calls: Keyword.get(opts, :half_open_max_calls, @default_half_open_max_calls),
      on_state_change: Keyword.get(opts, :on_state_change),
      on_error: Keyword.get(opts, :on_error),
      telemetry_prefix: Keyword.get(opts, :telemetry_prefix, [:circuit_breaker])
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:call, operation}, _from, state) do
    case check_circuit_state(state) do
      {:ok, updated_state} ->
        execute_operation(operation, updated_state)

      {:error, :circuit_open, updated_state} ->
        emit_telemetry(state, :rejected)
        {:reply, {:error, :circuit_breaker_open}, updated_state}
    end
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state.state, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      state: state.state,
      failure_count: state.failure_count,
      success_count: state.success_count,
      last_failure_time: state.last_failure_time
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_cast(:reset, state) do
    new_state = %{
      state
      | state: :closed,
        failure_count: 0,
        success_count: 0,
        last_failure_time: nil
    }

    notify_state_change(state.state, :closed, state)
    {:noreply, new_state}
  end

  ## Private Functions

  defp via_tuple(name) do
    {:via, Registry, {Prismatic.Performance.CircuitBreakerRegistry, name}}
  end

  defp check_circuit_state(state) do
    case state.state do
      :closed ->
        {:ok, state}

      :open ->
        if should_attempt_reset?(state) do
          new_state = transition_to_half_open(state)
          {:ok, new_state}
        else
          {:error, :circuit_open, state}
        end

      :half_open ->
        if state.half_open_calls < state.half_open_max_calls do
          {:ok, %{state | half_open_calls: state.half_open_calls + 1}}
        else
          {:error, :circuit_open, state}
        end
    end
  end

  defp execute_operation(operation, state) do
    start_time = System.monotonic_time(:microsecond)

    try do
      case operation.() do
        {:ok, result} ->
          duration = System.monotonic_time(:microsecond) - start_time
          new_state = record_success(state)
          emit_telemetry(state, :success, %{duration: duration})
          {:reply, {:ok, result}, new_state}

        {:error, reason} ->
          duration = System.monotonic_time(:microsecond) - start_time
          new_state = record_failure(state, reason)
          emit_telemetry(state, :error, %{duration: duration, reason: reason})
          {:reply, {:error, reason}, new_state}
      end
    rescue
      e ->
        duration = System.monotonic_time(:microsecond) - start_time
        new_state = record_failure(state, e)
        emit_telemetry(state, :error, %{duration: duration, reason: e})
        {:reply, {:error, e}, new_state}
    end
  end

  defp record_success(state) do
    case state.state do
      :half_open ->
        new_success_count = state.success_count + 1

        if new_success_count >= state.success_threshold do
          transition_to_closed(state)
        else
          %{state | success_count: new_success_count, half_open_calls: state.half_open_calls - 1}
        end

      _other ->
        %{state | failure_count: 0}
    end
  end

  defp record_failure(state, reason) do
    if callback = state.on_error do
      callback.(state.name, reason)
    end

    new_failure_count = state.failure_count + 1

    new_state = %{
      state
      | failure_count: new_failure_count,
        last_failure_time: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    case state.state do
      :half_open ->
        transition_to_open(new_state)

      :closed ->
        if new_failure_count >= state.failure_threshold do
          transition_to_open(new_state)
        else
          new_state
        end

      :open ->
        new_state
    end
  end

  defp should_attempt_reset?(state) do
    if state.last_failure_time do
      elapsed_ms =
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.last_failure_time,
          :millisecond
        )

      elapsed_ms >= state.timeout
    else
      false
    end
  end

  defp transition_to_closed(state) do
    Logger.info("Circuit breaker #{state.name}: CLOSED (recovered)")
    notify_state_change(state.state, :closed, state)

    %{state | state: :closed, failure_count: 0, success_count: 0, half_open_calls: 0}
  end

  defp transition_to_open(state) do
    Logger.warning("Circuit breaker #{state.name}: OPEN (threshold exceeded)")
    notify_state_change(state.state, :open, state)

    %{state | state: :open, success_count: 0, half_open_calls: 0}
  end

  defp transition_to_half_open(state) do
    Logger.info("Circuit breaker #{state.name}: HALF_OPEN (testing recovery)")
    notify_state_change(state.state, :half_open, state)

    %{state | state: :half_open, failure_count: 0, success_count: 0, half_open_calls: 0}
  end

  defp notify_state_change(old_state, new_state, state) do
    if callback = state.on_state_change do
      callback.(state.name, old_state, new_state)
    end

    emit_telemetry(state, :state_change, %{from: old_state, to: new_state})
  end

  defp emit_telemetry(state, event_type, metadata \\ %{}) do
    :telemetry.execute(
      state.telemetry_prefix ++ [event_type],
      %{count: 1},
      Map.merge(%{circuit: state.name, state: state.state}, metadata)
    )
  end
end
