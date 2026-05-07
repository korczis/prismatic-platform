defmodule PrismaticPatterns.CircuitBreaker do
  @moduledoc """
  Simple circuit breaker implementation for external service calls.

  Prevents cascading failures by tracking success/failure rates and
  temporarily stopping calls to failing services.
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  invariant :circuit_breaker_state_bounded,
    level: :L1,
    description: "Circuit breaker state transitions are bounded to :closed, :open, :half_open",
    verification: :test

  invariant :failure_count_non_negative,
    level: :L1,
    description: "Failure count is always non-negative",
    verification: :test

  require Logger

  defstruct [
    :name,
    :failure_threshold,
    :reset_timeout,
    :state,
    :failure_count,
    :last_failure_time,
    :success_count
  ]

  @type state :: :closed | :open | :half_open
  @type call_result :: {:ok, term()} | {:error, term()}

  # Client API

  def start_link(opts) do
    name = Keyword.fetch!(opts, :name)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Executes a function call through the circuit breaker.
  """
  @spec call(atom(), function()) :: call_result()
  def call(circuit_breaker, fun) when is_function(fun, 0) do
    GenServer.call(circuit_breaker, {:call, fun}, 5_000)
  end

  @doc """
  Gets the current state of the circuit breaker.
  """
  @spec get_state(atom()) :: state()
  def get_state(circuit_breaker) do
    GenServer.call(circuit_breaker, :get_state, 5_000)
  end

  # GenServer implementation

  @impl true
  def init(opts) do
    name = Keyword.fetch!(opts, :name)
    failure_threshold = Keyword.get(opts, :failure_threshold, 5)
    reset_timeout = Keyword.get(opts, :reset_timeout, 60_000)

    state = %__MODULE__{
      name: name,
      failure_threshold: failure_threshold,
      reset_timeout: reset_timeout,
      state: :closed,
      failure_count: 0,
      last_failure_time: nil,
      success_count: 0
    }

    Logger.debug("Circuit breaker #{name} initialized")
    {:ok, state}
  end

  @impl true
  def handle_call({:call, fun}, _from, state) do
    case state.state do
      :closed ->
        execute_call(fun, state)

      :open ->
        if should_attempt_reset?(state) do
          new_state = %{state | state: :half_open}
          Logger.info("Circuit breaker #{state.name} moving to half-open")
          execute_call(fun, new_state)
        else
          {:reply, {:error, :circuit_breaker_open}, state}
        end

      :half_open ->
        execute_call(fun, state)
    end
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state.state, state}
  end

  # Private implementation

  defp execute_call(fun, state) do
    try do
      result = fun.()
      handle_success(result, state)
    rescue
      error ->
        handle_failure(error, state)
    end
  end

  defp handle_success(result, state) do
    new_state = %{state |
      success_count: state.success_count + 1,
      failure_count: 0,
      state: :closed
    }

    if state.state == :half_open do
      Logger.info("Circuit breaker #{state.name} reset to closed after successful call")
    end

    {:reply, {:ok, result}, new_state}
  end

  defp handle_failure(error, state) do
    new_failure_count = state.failure_count + 1
    new_state = %{state |
      failure_count: new_failure_count,
      last_failure_time: System.monotonic_time(:millisecond)
    }

    new_state =
      if new_failure_count >= state.failure_threshold do
        Logger.warning("Circuit breaker #{state.name} opened due to #{new_failure_count} failures")
        %{new_state | state: :open}
      else
        new_state
      end

    {:reply, {:error, error}, new_state}
  end

  defp should_attempt_reset?(state) do
    current_time = System.monotonic_time(:millisecond)
    current_time - state.last_failure_time >= state.reset_timeout
  end
end
