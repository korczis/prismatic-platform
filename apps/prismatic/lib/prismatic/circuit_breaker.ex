defmodule Prismatic.CircuitBreaker do
  @moduledoc """
  Circuit Breaker pattern implementation for fault-tolerant service calls.

  Protects the system from cascading failures by monitoring service health and
  automatically opening the circuit when failure thresholds are exceeded.

  ## States

  - **:closed** - Normal operation, all requests pass through
  - **:open** - Service failing, all requests return error immediately
  - **:half_open** - Testing recovery, limited requests allowed

  ## Configuration

      config :prismatic, :circuit_breaker,
        failure_threshold: 5,      # Open circuit after 5 failures
        recovery_timeout: 30_000,  # Try recovery after 30 seconds
        success_threshold: 3        # Close circuit after 3 successes

  ## Usage

      CircuitBreaker.call(:blackboard_service, fn ->
        Blackboard.post_frame(frame)
      end, fallback: fn -> {:ok, :fallback_value} end)

  ## Telemetry Events

  - `[:circuit_breaker, :state_change]` - Circuit state transitions
  - `[:circuit_breaker, :call, :start]` - Call started
  - `[:circuit_breaker, :call, :stop]` - Call completed
  - `[:circuit_breaker, :call, :exception]` - Call failed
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

  @type service_name :: atom()
  @type circuit_state :: :closed | :open | :half_open
  @type call_result :: {:ok, term()} | {:error, term()}

  defmodule State do
    @moduledoc false
    defstruct [
      :service_name,
      :status,
      :failure_count,
      :success_count,
      :last_failure_time,
      :failure_threshold,
      :recovery_timeout,
      :success_threshold
    ]

    @type t :: %__MODULE__{
            service_name: atom(),
            status: :closed | :open | :half_open,
            failure_count: non_neg_integer(),
            success_count: non_neg_integer(),
            last_failure_time: DateTime.t() | nil,
            failure_threshold: pos_integer(),
            recovery_timeout: pos_integer(),
            success_threshold: pos_integer()
          }
  end

  # Client API

  @doc """
  Starts the circuit breaker for a specific service.

  ## Options

  - `:failure_threshold` - Number of failures before opening (default: 5)
  - `:recovery_timeout` - Milliseconds before trying recovery (default: 30_000)
  - `:success_threshold` - Number of successes before closing (default: 3)
  """
  @spec start_link(service_name(), keyword()) :: GenServer.on_start()
  def start_link(service_name, opts \\ []) do
    GenServer.start_link(__MODULE__, {service_name, opts}, name: via_tuple(service_name))
  end

  @doc """
  Executes a function through the circuit breaker.

  Returns the function result if circuit is closed, or fallback value if open.

  ## Options

  - `:fallback` - Function to call when circuit is open (default: `{:error, :circuit_open}`)
  - `:timeout` - Maximum execution time in milliseconds (default: 5000)
  """
  @spec call(service_name(), (-> call_result()), keyword()) :: call_result()
  def call(service_name, fun, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5000)
    fallback = Keyword.get(opts, :fallback, fn -> {:error, :circuit_open} end)

    case GenServer.call(via_tuple(service_name), :check_status, timeout) do
      :allow ->
        execute_with_monitoring(service_name, fun, timeout)

      :reject ->
        Logger.debug("[CircuitBreaker:#{service_name}] Circuit OPEN - using fallback")
        fallback.()
    end
  end

  @doc """
  Gets the current status of a circuit breaker.
  """
  @spec status(service_name()) :: circuit_state()
  def status(service_name) do
    GenServer.call(via_tuple(service_name), :get_status, 5_000)
  end

  @doc """
  Resets a circuit breaker to closed state.
  """
  @spec reset(service_name()) :: :ok
  def reset(service_name) do
    GenServer.cast(via_tuple(service_name), :reset)
  end

  @doc """
  Gets circuit breaker statistics.
  """
  @spec stats(service_name()) :: map()
  def stats(service_name) do
    GenServer.call(via_tuple(service_name), :get_stats, 5_000)
  end

  # Server Callbacks

  @impl true
  def init({service_name, opts}) do
    state = %State{
      service_name: service_name,
      status: :closed,
      failure_count: 0,
      success_count: 0,
      last_failure_time: nil,
      failure_threshold: Keyword.get(opts, :failure_threshold, 5),
      recovery_timeout: Keyword.get(opts, :recovery_timeout, 30_000),
      success_threshold: Keyword.get(opts, :success_threshold, 3)
    }

    Logger.info(
      "[CircuitBreaker:#{service_name}] Initialized with threshold=#{state.failure_threshold}"
    )

    {:ok, state}
  end

  @impl true
  def handle_call(:check_status, _from, state) do
    case state.status do
      :closed ->
        {:reply, :allow, state}

      :open ->
        # Check if we should try recovery
        if should_attempt_recovery?(state) do
          new_state = transition_to_half_open(state)
          {:reply, :allow, new_state}
        else
          {:reply, :reject, state}
        end

      :half_open ->
        {:reply, :allow, state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    {:reply, state.status, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      service: state.service_name,
      status: state.status,
      failure_count: state.failure_count,
      success_count: state.success_count,
      last_failure: state.last_failure_time,
      thresholds: %{
        failure: state.failure_threshold,
        success: state.success_threshold,
        recovery_timeout_ms: state.recovery_timeout
      }
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_cast(:reset, state) do
    new_state = %{
      state
      | status: :closed,
        failure_count: 0,
        success_count: 0,
        last_failure_time: nil
    }

    emit_state_change(state, new_state, :manual_reset)
    Logger.info("[CircuitBreaker:#{state.service_name}] Reset to CLOSED")

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:record_success}, state) do
    new_state = handle_success(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:record_failure, error}, state) do
    new_state = handle_failure(state, error)
    {:noreply, new_state}
  end

  # Private Functions

  defp execute_with_monitoring(service_name, fun, timeout) do
    start_time = System.monotonic_time()

    emit_telemetry(:start, service_name, %{}, %{})

    try do
      task =
        Task.async(fn ->
          try do
            fun.()
          catch
            kind, reason ->
              {:error, {kind, reason, __STACKTRACE__}}
          end
        end)

      case Task.yield(task, timeout) || Task.shutdown(task) do
        {:ok, result} ->
          duration = System.monotonic_time() - start_time
          handle_call_result(service_name, result, duration)

        nil ->
          duration = System.monotonic_time() - start_time
          error = {:error, :timeout}
          handle_call_result(service_name, error, duration)
      end
    catch
      kind, reason ->
        duration = System.monotonic_time() - start_time
        error = {:error, {kind, reason}}

        emit_telemetry(:exception, service_name, %{duration: duration}, %{
          kind: kind,
          reason: reason,
          stacktrace: __STACKTRACE__
        })

        record_failure(service_name, error)
        error
    end
  end

  defp handle_call_result(service_name, result, duration) do
    case result do
      {:ok, _value} = success ->
        emit_telemetry(:stop, service_name, %{duration: duration}, %{result: :success})
        record_success(service_name)
        success

      {:error, _reason} = error ->
        emit_telemetry(:stop, service_name, %{duration: duration}, %{result: :error})
        record_failure(service_name, error)
        error

      other ->
        # Non-standard return, treat as success
        emit_telemetry(:stop, service_name, %{duration: duration}, %{result: :other})
        record_success(service_name)
        {:ok, other}
    end
  end

  defp record_success(service_name) do
    GenServer.cast(via_tuple(service_name), {:record_success})
  end

  defp record_failure(service_name, error) do
    GenServer.cast(via_tuple(service_name), {:record_failure, error})
  end

  defp handle_success(state) do
    case state.status do
      :closed ->
        # Already closed, reset failure count
        %{state | failure_count: 0}

      :half_open ->
        # Increment success count
        new_success_count = state.success_count + 1

        if new_success_count >= state.success_threshold do
          # Close the circuit
          new_state = %{
            state
            | status: :closed,
              failure_count: 0,
              success_count: 0,
              last_failure_time: nil
          }

          emit_state_change(state, new_state, :threshold_met)

          Logger.info(
            "[CircuitBreaker:#{state.service_name}] Circuit CLOSED (#{new_success_count} successes)"
          )

          new_state
        else
          %{state | success_count: new_success_count}
        end

      :open ->
        # Shouldn't happen, but handle gracefully
        state
    end
  end

  defp handle_failure(state, error) do
    Logger.debug("[CircuitBreaker:#{state.service_name}] Failure recorded: #{inspect(error)}")

    # Use microsecond precision internally to avoid timing edge cases
    # DateTime.truncate(:second) can lose up to 999ms which causes flaky recovery tests
    now = DateTime.utc_now() |> DateTime.truncate(:microsecond)

    case state.status do
      :closed ->
        new_failure_count = state.failure_count + 1

        if new_failure_count >= state.failure_threshold do
          # Open the circuit
          new_state = %{
            state
            | status: :open,
              failure_count: new_failure_count,
              last_failure_time: now
          }

          emit_state_change(state, new_state, :threshold_exceeded)

          Logger.debug(
            "[CircuitBreaker:#{state.service_name}] Circuit OPENED (#{new_failure_count} failures)"
          )

          new_state
        else
          %{state | failure_count: new_failure_count}
        end

      :half_open ->
        # Back to open state
        new_state = %{
          state
          | status: :open,
            failure_count: state.failure_count + 1,
            success_count: 0,
            last_failure_time: now
        }

        emit_state_change(state, new_state, :recovery_failed)

        Logger.warning(
          "[CircuitBreaker:#{state.service_name}] Circuit reopened (recovery failed)"
        )

        new_state

      :open ->
        # Update failure time
        %{state | last_failure_time: now}
    end
  end

  defp should_attempt_recovery?(state) do
    case state.last_failure_time do
      nil ->
        false

      last_failure ->
        # Use microsecond precision for accurate elapsed time calculation
        # This avoids timing edge cases caused by DateTime.truncate(:second)
        now = DateTime.utc_now() |> DateTime.truncate(:microsecond)

        elapsed =
          DateTime.diff(
            now,
            last_failure,
            :millisecond
          )

        elapsed >= state.recovery_timeout
    end
  end

  defp transition_to_half_open(state) do
    new_state = %{state | status: :half_open, success_count: 0}

    emit_state_change(state, new_state, :recovery_attempt)
    Logger.info("[CircuitBreaker:#{state.service_name}] Circuit HALF-OPEN (testing recovery)")

    new_state
  end

  defp emit_state_change(old_state, new_state, reason) do
    :telemetry.execute(
      [:prismatic, :circuit_breaker, :state_change],
      %{timestamp: System.system_time()},
      %{
        service: new_state.service_name,
        old_status: old_state.status,
        new_status: new_state.status,
        reason: reason,
        failure_count: new_state.failure_count,
        success_count: new_state.success_count
      }
    )
  end

  defp emit_telemetry(event_type, service_name, measurements, metadata) do
    :telemetry.execute(
      [:prismatic, :circuit_breaker, :call, event_type],
      measurements,
      Map.merge(metadata, %{service: service_name})
    )
  end

  defp via_tuple(service_name) do
    {:via, Registry, {Prismatic.CircuitBreakerRegistry, service_name}}
  end
end
