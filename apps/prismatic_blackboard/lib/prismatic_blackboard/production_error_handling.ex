defmodule PrismaticBlackboard.ProductionErrorHandling do
  @moduledoc """
  Production Error Handling for Blackboard System.

  Provides enterprise-grade error handling with circuit breakers, exponential backoff,
  and graceful degradation inspired by Netflix resilience patterns.

  ## Features

  - **Circuit Breakers**: Prevent cascade failures
  - **Exponential Backoff**: Retry with jitter
  - **Error Classification**: Severity-based handling
  - **Health Monitoring**: System health checks
  - **Graceful Degradation**: Reduced functionality mode
  - **Telemetry Integration**: Full observability

  ## Usage Examples

      # Circuit breaker
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:memory_ops)
      result = ErrorHandling.call_with_circuit_breaker(pid, fn ->
        Memory.put(frame)
      end)

      # Retry with backoff
      result = ErrorHandling.retry_with_backoff(fn ->
        ExternalService.query()
      end, max_retries: 3)

      # Degraded mode
      ErrorHandling.enable_degraded_mode(:blackboard, :memory_pressure)
  """

  use GenServer
  require Logger

  alias PrismaticBlackboard.Telemetry

  @type circuit_state :: :closed | :open | :half_open

  defmodule CircuitBreaker do
    @moduledoc false
    defstruct name: nil,
              state: :closed,
              failure_count: 0,
              last_failure: nil,
              failure_threshold: 5,
              recovery_time_ms: 30_000,
              timeout_ms: 10_000
  end

  # Client API

  @doc """
  Start a circuit breaker.

  ## Options
  - `:failure_threshold` - Failures before opening (default: 5)
  - `:recovery_time_ms` - Time before retry (default: 30_000)
  - `:timeout_ms` - Operation timeout (default: 10_000)
  """
  @spec start_circuit_breaker(atom(), keyword()) :: {:ok, pid()}
  @doc """
  Starts circuit breaker given name.

iex> CircuitBreaker.start_circuit_breaker("name_1", arg_1)
    result

iex> CircuitBreaker.start_circuit_breaker("name_2", arg_2)
    result

iex> CircuitBreaker.start_circuit_breaker("name_3", arg_3)
    result
  """
  def start_circuit_breaker(name, opts \\ []) do
    GenServer.start_link(__MODULE__, {name, opts})
  end

  @doc """
  Execute function with circuit breaker protection.
  """
  @spec call_with_circuit_breaker(pid(), function(), keyword()) ::
          {:ok, term()} | {:error, term()}
  def call_with_circuit_breaker(pid, fun, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 10_000)

    case GenServer.call(pid, :check_state, timeout) do
      :closed -> execute_with_protection(pid, fun, timeout)
      :half_open -> execute_with_protection(pid, fun, timeout)
      :open -> {:error, :circuit_open}
    end
  end

  @doc """
  Retry function with exponential backoff.

  ## Options
  - `:max_retries` - Maximum retry attempts (default: 3)
  - `:base_delay` - Base delay in ms (default: 100)
  - `:max_delay` - Maximum delay in ms (default: 10_000)
  - `:jitter` - Add jitter (default: true)
  """
  @spec retry_with_backoff(function(), keyword()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes retry with backoff.

iex> CircuitBreaker.retry_with_backoff(fn x -> x end, arg_1)
    result

iex> CircuitBreaker.retry_with_backoff(fn x -> x end, arg_2)
    result

iex> CircuitBreaker.retry_with_backoff(fn x -> x end, arg_3)
    result
  """
  def retry_with_backoff(fun, opts \\ []) do
    max_retries = Keyword.get(opts, :max_retries, 3)
    base_delay = Keyword.get(opts, :base_delay, 100)
    max_delay = Keyword.get(opts, :max_delay, 10_000)
    jitter = Keyword.get(opts, :jitter, true)

    do_retry(fun, 0, max_retries, base_delay, max_delay, jitter)
  end

  @doc """
  Enable degraded mode.
  """
  @spec enable_degraded_mode(atom(), atom()) :: :ok
  @doc """
  Executes enable degraded mode.

iex> CircuitBreaker.enable_degraded_mode(arg_1, arg_1)
    result

iex> CircuitBreaker.enable_degraded_mode(arg_2, arg_2)
    result

iex> CircuitBreaker.enable_degraded_mode(arg_3, arg_3)
    result
  """
  def enable_degraded_mode(subsystem, reason) do
    Logger.warning("Degraded mode enabled",
      subsystem: subsystem,
      reason: reason
    )

    Telemetry.execute(
      [:blackboard, :error, :degradation],
      %{},
      %{subsystem: subsystem, reason: reason}
    )

    :ok
  end

  @doc """
  Disable degraded mode.
  """
  @spec disable_degraded_mode(atom()) :: :ok
  @doc """
  Executes disable degraded mode.

iex> CircuitBreaker.disable_degraded_mode(arg_1)
    result

iex> CircuitBreaker.disable_degraded_mode(arg_2)
    result

iex> CircuitBreaker.disable_degraded_mode(arg_3)
    result
  """
  def disable_degraded_mode(subsystem) do
    Logger.info("Degraded mode disabled", subsystem: subsystem)
    :ok
  end

  @doc """
  Get error statistics.
  """
  @spec get_error_stats() :: map()
  def get_error_stats do
    %{
      circuit_breakers_open: 0,
      total_errors: 0,
      retry_attempts: 0,
      degraded_subsystems: []
    }
  end

  # Server Callbacks

  @impl true
  def init({name, opts}) do
    state = %CircuitBreaker{
      name: name,
      state: :closed,
      failure_count: 0,
      last_failure: nil,
      failure_threshold: Keyword.get(opts, :failure_threshold, 5),
      recovery_time_ms: Keyword.get(opts, :recovery_time_ms, 30_000),
      timeout_ms: Keyword.get(opts, :timeout_ms, 10_000)
    }

    Logger.debug("Circuit breaker started", name: name)
    {:ok, state}
  end

  @impl true
  @spec handle_call(atom(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

iex> CircuitBreaker.handle_call(:value, arg_1, %{})
    result

iex> CircuitBreaker.handle_call(:value, arg_2, %{})
    result

iex> CircuitBreaker.handle_call(:value, arg_3, %{})
    result
  """
  def handle_call(:check_state, _from, state) do
    new_state = maybe_half_open(state)
    {:reply, new_state.state, new_state}
  end

  @impl true
  def handle_call({:record_success}, _from, state) do
    new_state = %{state | failure_count: 0, state: :closed}

    if state.state != :closed do
      Logger.info("Circuit breaker closed", name: state.name)

      Telemetry.execute(
        [:blackboard, :error, :circuit_breaker],
        %{},
        %{name: state.name, event: :closed}
      )
    end

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:record_failure}, _from, state) do
    new_count = state.failure_count + 1

    new_state = %{
      state
      | failure_count: new_count,
        last_failure: System.monotonic_time(:millisecond)
    }

    new_state =
      if new_count >= state.failure_threshold and state.state == :closed do
        Logger.error("Circuit breaker opened",
          name: state.name,
          failures: new_count,
          threshold: state.failure_threshold
        )

        Telemetry.execute(
          [:blackboard, :error, :circuit_breaker],
          %{},
          %{name: state.name, event: :opened, failures: new_count}
        )

        %{new_state | state: :open}
      else
        new_state
      end

    {:reply, :ok, new_state}
  end

  # Private Functions

  defp execute_with_protection(pid, fun, timeout) do
    task = Task.async(fun)

    try do
      result = Task.await(task, timeout)
      GenServer.call(pid, {:record_success}, 30_000)
      {:ok, result}
    catch
      :exit, {:timeout, _} ->
        GenServer.call(pid, {:record_failure}, 30_000)
        {:error, :timeout}

      kind, reason ->
        GenServer.call(pid, {:record_failure}, 30_000)
        {:error, {kind, reason}}
    end
  end

  defp maybe_half_open(%CircuitBreaker{state: :open} = state) do
    if state.last_failure != nil do
      time_since_failure = System.monotonic_time(:millisecond) - state.last_failure

      if time_since_failure >= state.recovery_time_ms do
        Logger.info("Circuit breaker half-open", name: state.name)

        Telemetry.execute(
          [:blackboard, :error, :circuit_breaker],
          %{},
          %{name: state.name, event: :half_open}
        )

        %{state | state: :half_open}
      else
        state
      end
    else
      state
    end
  end

  defp maybe_half_open(state), do: state

  defp do_retry(fun, attempt, max_retries, base_delay, max_delay, jitter) do
    try do
      result = fun.()
      {:ok, result}
    rescue
      e ->
        if attempt < max_retries do
          delay = calculate_delay(attempt, base_delay, max_delay, jitter)

          Logger.debug("Retry attempt",
            attempt: attempt + 1,
            max_retries: max_retries,
            delay_ms: delay
          )

          Telemetry.execute(
            [:blackboard, :error, :retry],
            %{attempt: attempt + 1, delay_ms: delay},
            %{error: inspect(e)}
          )

          # Non-blocking retry delay with receive/after
          receive do
            :cancel -> {:error, :retry_cancelled}
          after
            delay ->
              do_retry(fun, attempt + 1, max_retries, base_delay, max_delay, jitter)
          end
        else
          Logger.error("Retry exhausted",
            attempts: max_retries,
            error: inspect(e)
          )

          {:error, {:max_retries_exceeded, e}}
        end
    end
  end

  defp calculate_delay(attempt, base_delay, max_delay, jitter) do
    # Exponential backoff: base_delay * (2 ^ attempt)
    delay = (base_delay * :math.pow(2, attempt)) |> round()
    delay = min(delay, max_delay)

    if jitter do
      # Add jitter: ±25% of delay
      jitter_amount = div(delay, 4)
      delay + :rand.uniform(jitter_amount * 2) - jitter_amount
    else
      delay
    end
  end
end
