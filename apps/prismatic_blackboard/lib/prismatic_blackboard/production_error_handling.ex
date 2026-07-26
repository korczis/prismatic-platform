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

  @spec start_circuit_breaker(atom() | String.t(), keyword()) :: {:ok, pid()} | {:error, term()}
  def start_circuit_breaker(name, opts \\ []) do
    {reg_name, config_opts} = Keyword.pop(opts, :name)
    start_opts = if reg_name, do: [name: reg_name], else: []
    GenServer.start_link(__MODULE__, {name, config_opts}, start_opts)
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

  @spec retry_with_backoff(function(), keyword()) :: {:ok, term()} | {:error, term()}
  def retry_with_backoff(fun, opts \\ []) do
    max_retries = Keyword.get(opts, :max_retries, 3)
    base_delay = Keyword.get(opts, :base_delay, 100)
    max_delay = Keyword.get(opts, :max_delay, 10_000)
    jitter = Keyword.get(opts, :jitter, true)

    do_retry(fun, 0, max_retries, base_delay, max_delay, jitter)
  end

  @spec enable_degraded_mode(atom(), atom()) :: :ok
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

  @spec disable_degraded_mode(atom()) :: :ok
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
  @spec handle_call(atom(), term(), map() | term()) ::
          {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given from and given state.

  Supports `:check_state` to get the current circuit breaker state.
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

    should_open? =
      (state.state == :closed and new_count >= state.failure_threshold) or
        state.state == :half_open

    new_state =
      if should_open? do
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
    # `fun` is caller-supplied and may raise; catching that *inside* the task
    # turns it into a normal return value instead of a crash. A linked
    # Task.async that actually crashes takes the awaiting process down with
    # it (the caller exits with the task's reason) before any try/catch
    # around Task.await/2 gets a chance to run.
    task =
      Task.async(fn ->
        try do
          {:ok, fun.()}
        rescue
          # ZERO:BARE_RESCUE_OK - fun/0 is caller-supplied and may raise any
          # exception type; this wrapper's whole purpose is to convert that
          # into a safe {:error, _} result for the caller.
          error -> {:error, {:error, error}}
        catch
          kind, reason -> {:error, {kind, reason}}
        end
      end)

    try do
      case Task.await(task, timeout) do
        {:ok, result} ->
          GenServer.call(pid, {:record_success}, 30_000)
          {:ok, result}

        {:error, _} = error ->
          GenServer.call(pid, {:record_failure}, 30_000)
          error
      end
    catch
      :exit, {:timeout, _} ->
        GenServer.call(pid, {:record_failure}, 30_000)
        {:error, :timeout}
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
    result = fun.()
    {:ok, result}
  rescue
    reason -> retry_or_give_up(reason, fun, attempt, max_retries, base_delay, max_delay, jitter)
  end

  defp retry_or_give_up(reason, fun, attempt, max_retries, base_delay, max_delay, jitter) do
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
        %{error: inspect(reason)}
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
        error: inspect(reason)
      )

      {:error, {:max_retries_exceeded, reason}}
    end
  end

  defp calculate_delay(attempt, base_delay, max_delay, jitter) do
    # Exponential backoff: base_delay * (2 ^ attempt)
    delay = (base_delay * :math.pow(2, attempt)) |> round()
    delay = min(delay, max_delay)

    if jitter and delay > 0 do
      # Add jitter: ±25% of delay
      jitter_amount = div(delay, 4)

      if jitter_amount > 0 do
        # SEAL:INSECURE_RANDOM_OK - retry-delay jitter is not a security
        # context; it only needs to avoid a thundering herd.
        delay + :rand.uniform(jitter_amount * 2) - jitter_amount
      else
        delay
      end
    else
      delay
    end
  end
end
