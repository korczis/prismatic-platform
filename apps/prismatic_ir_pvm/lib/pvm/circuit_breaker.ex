defmodule PVM.CircuitBreaker do
  @moduledoc """
  Circuit Breaker pattern implementation for PVM external service protection.

  Protects PVM executions from cascading failures when external services become
  unreliable. Implements the classic three-state circuit breaker pattern:

  - **Closed**: Normal operation, requests pass through
  - **Open**: Service is failing, requests fail fast
  - **Half-Open**: Testing if service has recovered

  ## Features

  - Configurable failure thresholds and timeouts
  - Exponential backoff for retry attempts
  - Health checking and service validation
  - Comprehensive telemetry and monitoring
  - Integration with PVM execution pipeline

  ## Usage

      {:ok, breaker} = CircuitBreaker.start_link(
        name: :runtime_ets_breaker,
        failure_threshold: 5,
        recovery_timeout: 60_000,
        health_check_interval: 30_000
      )

      result = CircuitBreaker.call(breaker, fn ->
        # Protected operation
        RuntimeETS.get_register(execution_id, :r1)
      end)

  ## Configuration

  - `failure_threshold`: Number of consecutive failures before opening circuit
  - `recovery_timeout`: Time to wait before attempting recovery (milliseconds)
  - `success_threshold`: Successful calls needed to close circuit from half-open
  - `health_check_interval`: Interval between health checks (milliseconds)
  - `max_retry_delay`: Maximum delay for exponential backoff (milliseconds)

  ## State Transitions

      [Closed] --failures--> [Open] --timeout--> [Half-Open] --success--> [Closed]
                                 ^                    |
                                 +----failure--------+
  """

  use GenServer
  require Logger

  # Circuit breaker states
  @state_closed :closed
  @state_open :open
  @state_half_open :half_open

  # Default configuration
  @default_failure_threshold 5
  @default_recovery_timeout 60_000  # 1 minute
  @default_success_threshold 3
  @default_health_check_interval 30_000  # 30 seconds
  @default_max_retry_delay 300_000  # 5 minutes

  # Telemetry events
  @circuit_opened_event [:pvm, :circuit_breaker, :opened]
  @circuit_closed_event [:pvm, :circuit_breaker, :closed]
  @circuit_half_open_event [:pvm, :circuit_breaker, :half_open]
  @call_success_event [:pvm, :circuit_breaker, :call, :success]
  @call_failure_event [:pvm, :circuit_breaker, :call, :failure]
  @call_rejected_event [:pvm, :circuit_breaker, :call, :rejected]
  @health_check_event [:pvm, :circuit_breaker, :health_check]

  @typedoc "Circuit breaker state"
  @type state :: :closed | :open | :half_open

  @typedoc "Circuit breaker configuration"
  @type config :: %{
    name: atom(),
    failure_threshold: pos_integer(),
    recovery_timeout: pos_integer(),
    success_threshold: pos_integer(),
    health_check_interval: pos_integer(),
    max_retry_delay: pos_integer()
  }

  @typedoc "Circuit breaker statistics"
  @type stats :: %{
    state: state(),
    failure_count: non_neg_integer(),
    success_count: non_neg_integer(),
    last_failure_time: DateTime.t() | nil,
    last_success_time: DateTime.t() | nil,
    total_calls: non_neg_integer(),
    total_failures: non_neg_integer(),
    total_rejections: non_neg_integer()
  }

  @typedoc "Internal circuit breaker state"
  @type circuit_state :: %{
    name: atom(),
    state: state(),
    failure_count: non_neg_integer(),
    success_count: non_neg_integer(),
    last_failure_time: DateTime.t() | nil,
    last_success_time: DateTime.t() | nil,
    next_attempt_time: DateTime.t() | nil,
    config: config(),
    stats: %{
      total_calls: non_neg_integer(),
      total_failures: non_neg_integer(),
      total_successes: non_neg_integer(),
      total_rejections: non_neg_integer(),
      state_changes: non_neg_integer()
    },
    health_check_timer: reference() | nil
  }

  # Public API

  @doc """
  Starts a circuit breaker with the given configuration.

  ## Options

  - `:name` - Required. Unique name for the circuit breaker
  - `:failure_threshold` - Number of failures before opening (default: 5)
  - `:recovery_timeout` - Recovery timeout in ms (default: 60,000)
  - `:success_threshold` - Successes needed to close from half-open (default: 3)
  - `:health_check_interval` - Health check interval in ms (default: 30,000)
  - `:max_retry_delay` - Maximum retry delay in ms (default: 300,000)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link given opts.

    iex> PVM.CircuitBreaker.start_link([])
    result

    iex> PVM.CircuitBreaker.start_link([])
    result

    iex> PVM.CircuitBreaker.start_link([])
    result
  """
  def start_link(opts) do
    name = Keyword.fetch!(opts, :name)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Executes a function through the circuit breaker.

  Returns the result of the function if the circuit is closed or half-open
  and the call succeeds. Fails fast if the circuit is open.

  ## Examples

      # Successful call
      {:ok, result} = CircuitBreaker.call(breaker, fn ->
        RuntimeETS.get_register(exec_id, :r1)
      end)

      # Circuit open - fails fast
      {:error, :circuit_open} = CircuitBreaker.call(breaker, fn ->
        failing_operation()
      end)
  """
  @spec call(GenServer.server(), (-> any())) :: {:ok, any()} | {:error, term()}
  @doc """
  Executes call.

    iex> PVM.CircuitBreaker.call(arg_1, fn x -> x end)
    result

    iex> PVM.CircuitBreaker.call(arg_2, fn x -> x end)
    result

    iex> PVM.CircuitBreaker.call(arg_3, fn x -> x end)
    result
  """
  def call(breaker, fun) when is_function(fun, 0) do
    GenServer.call(breaker, {:call, fun})
  end

  @doc """
  Gets the current state of the circuit breaker.
  """
  @spec get_state(GenServer.server()) :: state()
  @doc """
  Gets state given breaker.

    iex> PVM.CircuitBreaker.get_state(arg_1)
    {:ok, result}

    iex> PVM.CircuitBreaker.get_state(arg_2)
    {:ok, result}

    iex> PVM.CircuitBreaker.get_state(arg_3)
    {:ok, result}
  """
  def get_state(breaker) do
    GenServer.call(breaker, :get_state)
  end

  @doc """
  Gets comprehensive statistics about the circuit breaker.
  """
  @spec get_stats(GenServer.server()) :: stats()
  @doc """
  Gets stats given breaker.

    iex> PVM.CircuitBreaker.get_stats(arg_1)
    {:ok, result}

    iex> PVM.CircuitBreaker.get_stats(arg_2)
    {:ok, result}

    iex> PVM.CircuitBreaker.get_stats(arg_3)
    {:ok, result}
  """
  def get_stats(breaker) do
    GenServer.call(breaker, :get_stats)
  end

  @doc """
  Manually resets the circuit breaker to closed state.

  This should be used carefully and typically only for testing
  or administrative purposes.
  """
  @spec reset(GenServer.server()) :: :ok
  @doc """
  Executes reset.

    iex> PVM.CircuitBreaker.reset(arg_1)
    result

    iex> PVM.CircuitBreaker.reset(arg_2)
    result

    iex> PVM.CircuitBreaker.reset(arg_3)
    result
  """
  def reset(breaker) do
    GenServer.call(breaker, :reset)
  end

  @doc """
  Manually opens the circuit breaker.

  Useful for maintenance or emergency situations where you need
  to prevent all calls to a service.
  """
  @spec open(GenServer.server()) :: :ok
  @doc """
  Executes open.

    iex> PVM.CircuitBreaker.open(arg_1)
    result

    iex> PVM.CircuitBreaker.open(arg_2)
    result

    iex> PVM.CircuitBreaker.open(arg_3)
    result
  """
  def open(breaker) do
    GenServer.call(breaker, :open)
  end

  @doc """
  Performs a health check on the protected service.

  This is typically called automatically by the circuit breaker,
  but can be manually triggered for testing.
  """
  @spec health_check(GenServer.server(), (-> boolean())) :: :ok
  @doc """
  Executes health check.

    iex> PVM.CircuitBreaker.health_check(arg_1, fn x -> x end)
    result

    iex> PVM.CircuitBreaker.health_check(arg_2, fn x -> x end)
    result

    iex> PVM.CircuitBreaker.health_check(arg_3, fn x -> x end)
    result
  """
  def health_check(breaker, health_check_fun) do
    GenServer.cast(breaker, {:health_check, health_check_fun})
  end

  @doc """
  Stops the circuit breaker gracefully.

  Terminates the circuit breaker process, which will stop
  health checking and cleanup timers.

  ## Examples

      :ok = CircuitBreaker.stop(breaker)
  """
  @spec stop(GenServer.server()) :: :ok
  @doc """
  Executes stop.

    iex> PVM.CircuitBreaker.stop(arg_1)
    result

    iex> PVM.CircuitBreaker.stop(arg_2)
    result

    iex> PVM.CircuitBreaker.stop(arg_3)
    result
  """
  def stop(breaker) do
    GenServer.stop(breaker, :normal, 5000)
  end

  # GenServer implementation

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PVM.CircuitBreaker.init([])
    result

    iex> PVM.CircuitBreaker.init([])
    result

    iex> PVM.CircuitBreaker.init([])
    result
  """
  def init(opts) do
    name = Keyword.fetch!(opts, :name)

    config = %{
      name: name,
      failure_threshold: Keyword.get(opts, :failure_threshold, @default_failure_threshold),
      recovery_timeout: Keyword.get(opts, :recovery_timeout, @default_recovery_timeout),
      success_threshold: Keyword.get(opts, :success_threshold, @default_success_threshold),
      health_check_interval: Keyword.get(opts, :health_check_interval, @default_health_check_interval),
      max_retry_delay: Keyword.get(opts, :max_retry_delay, @default_max_retry_delay)
    }

    state = %{
      name: name,
      state: @state_closed,
      failure_count: 0,
      success_count: 0,
      last_failure_time: nil,
      last_success_time: nil,
      next_attempt_time: nil,
      config: config,
      stats: %{
        total_calls: 0,
        total_failures: 0,
        total_successes: 0,
        total_rejections: 0,
        state_changes: 0
      },
      health_check_timer: nil
    }

    # Start health check timer
    timer_ref = schedule_health_check(config.health_check_interval)
    state = %{state | health_check_timer: timer_ref}

    Logger.info("Circuit breaker '#{name}' initialized in closed state")

    {:ok, state}
  end

  @impl true
  def handle_call({:call, fun}, _from, state) do
    case can_execute?(state) do
      true ->
        execute_call(fun, state)
      false ->
        record_rejection(state)
    end
  end

  @impl true
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PVM.CircuitBreaker.handle_call(arg_1, arg_1, %{})
    result

    iex> PVM.CircuitBreaker.handle_call(arg_2, arg_2, %{})
    result

    iex> PVM.CircuitBreaker.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:get_state, _from, state) do
    {:reply, state.state, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      state: state.state,
      failure_count: state.failure_count,
      success_count: state.success_count,
      last_failure_time: state.last_failure_time,
      last_success_time: state.last_success_time,
      total_calls: state.stats.total_calls,
      total_failures: state.stats.total_failures,
      total_rejections: state.stats.total_rejections
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    new_state = reset_circuit(state)
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:open, _from, state) do
    new_state = transition_to_open(state, "manually opened")
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_cast({:health_check, health_check_fun}, state) do
    health_check_start = System.monotonic_time(:microsecond)

    try do
      is_healthy = health_check_fun.()
      duration = System.monotonic_time(:microsecond) - health_check_start

      :telemetry.execute(@health_check_event, %{
        duration_microseconds: duration,
        healthy: is_healthy
      }, %{
        circuit_breaker: state.name,
        state: state.state
      })

      new_state = handle_health_check_result(state, is_healthy)
      {:noreply, new_state}
    catch
      kind, error ->
        duration = System.monotonic_time(:microsecond) - health_check_start

        :telemetry.execute(@health_check_event, %{
          duration_microseconds: duration,
          healthy: false,
          error: true
        }, %{
          circuit_breaker: state.name,
          state: state.state,
          error_kind: kind
        })

        Logger.warning("Health check failed for circuit breaker '#{state.name}': #{inspect(error)}")
        {:noreply, state}
    end
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PVM.CircuitBreaker.handle_info(:value, %{})
    result

    iex> PVM.CircuitBreaker.handle_info(:value, %{})
    result

    iex> PVM.CircuitBreaker.handle_info(:value, %{})
    result
  """
  def handle_info(:health_check_timer, state) do
    # Schedule next health check
    timer_ref = schedule_health_check(state.config.health_check_interval)
    state = %{state | health_check_timer: timer_ref}

    # Perform automatic recovery check if circuit is open
    new_state = maybe_attempt_recovery(state)

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:timeout, _timer_ref, :recovery_attempt}, state) do
    new_state = transition_to_half_open(state)
    {:noreply, new_state}
  end

  # Private helper functions

  defp can_execute?(%{state: @state_closed}), do: true
  defp can_execute?(%{state: @state_half_open}), do: true
  defp can_execute?(%{state: @state_open, next_attempt_time: nil}), do: false
  defp can_execute?(%{state: @state_open, next_attempt_time: next_time}) do
    DateTime.compare(DateTime.utc_now() |> DateTime.truncate(:second), next_time) != :lt
  end

  defp execute_call(fun, state) do
    call_start = System.monotonic_time(:microsecond)

    try do
      result = fun.()
      duration = System.monotonic_time(:microsecond) - call_start

      :telemetry.execute(@call_success_event, %{duration_microseconds: duration}, %{
        circuit_breaker: state.name,
        state: state.state
      })

      new_state = record_success(state)
      {:reply, {:ok, result}, new_state}
    catch
      kind, error ->
        duration = System.monotonic_time(:microsecond) - call_start

        :telemetry.execute(@call_failure_event, %{duration_microseconds: duration}, %{
          circuit_breaker: state.name,
          state: state.state,
          error_kind: kind
        })

        new_state = record_failure(state)
        {:reply, {:error, {kind, error}}, new_state}
    end
  end

  defp record_success(state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    new_stats = %{state.stats |
      total_calls: state.stats.total_calls + 1,
      total_successes: state.stats.total_successes + 1
    }

    state = %{state |
      success_count: state.success_count + 1,
      last_success_time: now,
      stats: new_stats
    }

    maybe_transition_to_closed(state)
  end

  defp record_failure(state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    new_stats = %{state.stats |
      total_calls: state.stats.total_calls + 1,
      total_failures: state.stats.total_failures + 1
    }

    state = %{state |
      failure_count: state.failure_count + 1,
      success_count: 0,  # Reset success count on failure
      last_failure_time: now,
      stats: new_stats
    }

    maybe_transition_to_open(state)
  end

  defp record_rejection(state) do
    :telemetry.execute(@call_rejected_event, %{}, %{
      circuit_breaker: state.name,
      state: state.state
    })

    new_stats = %{state.stats |
      total_rejections: state.stats.total_rejections + 1
    }

    state = %{state | stats: new_stats}

    {:reply, {:error, :circuit_open}, state}
  end

  defp maybe_transition_to_open(state) do
    if state.failure_count >= state.config.failure_threshold do
      transition_to_open(state, "failure threshold reached")
    else
      state
    end
  end

  defp maybe_transition_to_closed(state) do
    if state.state == @state_half_open and
       state.success_count >= state.config.success_threshold do
      transition_to_closed(state)
    else
      state
    end
  end

  defp transition_to_open(state, reason) do
    if state.state != @state_open do
      Logger.warning("Circuit breaker '#{state.name}' opening: #{reason}")

      :telemetry.execute(@circuit_opened_event, %{
        failure_count: state.failure_count
      }, %{
        circuit_breaker: state.name,
        reason: reason
      })
    end

    # Calculate exponential backoff delay
    delay = calculate_recovery_delay(state.failure_count, state.config.recovery_timeout, state.config.max_retry_delay)
    next_attempt_time = DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), delay, :millisecond)

    new_stats = %{state.stats | state_changes: state.stats.state_changes + 1}

    %{state |
      state: @state_open,
      next_attempt_time: next_attempt_time,
      stats: new_stats
    }
  end

  defp transition_to_half_open(state) do
    if state.state != @state_half_open do
      Logger.info("Circuit breaker '#{state.name}' transitioning to half-open")

      :telemetry.execute(@circuit_half_open_event, %{}, %{
        circuit_breaker: state.name
      })
    end

    new_stats = %{state.stats | state_changes: state.stats.state_changes + 1}

    %{state |
      state: @state_half_open,
      success_count: 0,
      next_attempt_time: nil,
      stats: new_stats
    }
  end

  defp transition_to_closed(state) do
    if state.state != @state_closed do
      Logger.info("Circuit breaker '#{state.name}' closing - service recovered")

      :telemetry.execute(@circuit_closed_event, %{
        success_count: state.success_count
      }, %{
        circuit_breaker: state.name
      })
    end

    new_stats = %{state.stats | state_changes: state.stats.state_changes + 1}

    %{state |
      state: @state_closed,
      failure_count: 0,
      success_count: 0,
      next_attempt_time: nil,
      stats: new_stats
    }
  end

  defp reset_circuit(state) do
    Logger.info("Circuit breaker '#{state.name}' manually reset")

    %{state |
      state: @state_closed,
      failure_count: 0,
      success_count: 0,
      last_failure_time: nil,
      next_attempt_time: nil
    }
  end

  defp maybe_attempt_recovery(state) do
    case state.state do
      @state_open ->
        if state.next_attempt_time &&
           DateTime.compare(DateTime.utc_now() |> DateTime.truncate(:second), state.next_attempt_time) != :lt do
          transition_to_half_open(state)
        else
          state
        end
      _ ->
        state
    end
  end

  defp handle_health_check_result(state, is_healthy) do
    case {state.state, is_healthy} do
      {@state_open, true} ->
        Logger.info("Circuit breaker '#{state.name}' detected service recovery via health check")
        transition_to_half_open(state)
      {@state_half_open, false} ->
        Logger.warning("Circuit breaker '#{state.name}' detected service failure via health check")
        transition_to_open(state, "health check failed")
      {_, _} ->
        state
    end
  end

  defp calculate_recovery_delay(failure_count, base_timeout, max_delay) do
    # Exponential backoff with jitter
    exponential_delay = base_timeout * :math.pow(2, min(failure_count - 1, 10))
    jitter = :rand.uniform(trunc(exponential_delay * 0.1))

    min(trunc(exponential_delay + jitter), max_delay)
  end

  defp schedule_health_check(interval) do
    Process.send_after(self(), :health_check_timer, interval)
  end
end
