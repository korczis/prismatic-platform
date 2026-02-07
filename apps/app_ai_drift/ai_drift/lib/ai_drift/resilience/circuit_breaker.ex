defmodule AppAiDrift.Resilience.CircuitBreaker do
  @moduledoc """
  Circuit breaker implementation for fault tolerance.

  Provides automatic failure detection and recovery with three states:
  - Closed: Normal operation
  - Open: Failing, all requests fail fast
  - Half-Open: Testing recovery

  ## Example

      CircuitBreaker.call(:external_api, fn ->
        # Make external call
      end)
  """

  use GenServer
  require Logger

  @type state :: :closed | :open | :half_open
  @type circuit_name :: atom()

  defstruct [
    :name,
    :state,
    :failure_count,
    :success_count,
    :last_failure_time,
    :config
  ]

  # Client API

  @doc """
  Starts a circuit breaker with given configuration.
  """
  def start_link(opts) do
    name = Keyword.fetch!(opts, :name)
    GenServer.start_link(__MODULE__, opts, name: via_tuple(name))
  end

  @doc """
  Executes a function through the circuit breaker.
  """
  @spec call(circuit_name(), function(), timeout()) ::
          {:ok, any()} | {:error, :circuit_open} | {:error, any()}
  def call(circuit_name, fun, timeout \\ 5000) do
    GenServer.call(via_tuple(circuit_name), {:call, fun}, timeout)
  catch
    :exit, {:noproc, _} ->
      # Circuit breaker not started, execute directly
      Logger.warning("Circuit breaker #{circuit_name} not started, executing directly")
      execute_function(fun)
  end

  @doc """
  Gets the current state of a circuit breaker.
  """
  @spec get_state(circuit_name()) :: state()
  def get_state(circuit_name) do
    GenServer.call(via_tuple(circuit_name), :get_state)
  end

  @doc """
  Manually resets a circuit breaker to closed state.
  """
  @spec reset(circuit_name()) :: :ok
  def reset(circuit_name) do
    GenServer.cast(via_tuple(circuit_name), :reset)
  end

  # Server callbacks

  @impl true
  def init(opts) do
    name = Keyword.fetch!(opts, :name)

    config = %{
      failure_threshold: Keyword.get(opts, :failure_threshold, 5),
      reset_timeout: Keyword.get(opts, :reset_timeout, 60_000),
      half_open_requests: Keyword.get(opts, :half_open_requests, 3)
    }

    state = %__MODULE__{
      name: name,
      state: :closed,
      failure_count: 0,
      success_count: 0,
      last_failure_time: nil,
      config: config
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:call, fun}, _from, %{state: :open} = state) do
    # Check if we should transition to half-open
    if should_attempt_reset?(state) do
      new_state = %{state | state: :half_open, success_count: 0}
      execute_and_update(fun, new_state)
    else
      {:reply, {:error, :circuit_open}, state}
    end
  end

  def handle_call({:call, fun}, _from, %{state: :closed} = state) do
    execute_and_update(fun, state)
  end

  def handle_call({:call, fun}, _from, %{state: :half_open} = state) do
    execute_and_update(fun, state)
  end

  def handle_call(:get_state, _from, state) do
    {:reply, state.state, state}
  end

  @impl true
  def handle_cast(:reset, state) do
    new_state = %{state | state: :closed, failure_count: 0, success_count: 0}
    Logger.info("Circuit breaker #{state.name} manually reset to closed")
    {:noreply, new_state}
  end

  # Private functions

  defp via_tuple(name) do
    {:via, Registry, {AppAiDrift.CircuitBreakerRegistry, name}}
  end

  defp execute_and_update(fun, state) do
    case execute_function(fun) do
      {:ok, result} ->
        new_state = handle_success(state)
        {:reply, {:ok, result}, new_state}

      {:error, _reason} = error ->
        new_state = handle_failure(state)
        {:reply, error, new_state}
    end
  end

  defp execute_function(fun) do
    {:ok, fun.()}
  rescue
    e ->
      {:error, e}
  catch
    :exit, reason -> {:error, {:exit, reason}}
    :throw, reason -> {:error, {:throw, reason}}
  end

  defp handle_success(%{state: :half_open} = state) do
    success_count = state.success_count + 1

    if success_count >= state.config.half_open_requests do
      Logger.info("Circuit breaker #{state.name} recovered, transitioning to closed")
      %{state | state: :closed, failure_count: 0, success_count: 0}
    else
      %{state | success_count: success_count}
    end
  end

  defp handle_success(state) do
    # Reset failure count on success in closed state
    %{state | failure_count: 0}
  end

  defp handle_failure(%{state: :half_open} = state) do
    Logger.warning("Circuit breaker #{state.name} failed in half-open, reopening")
    %{state | state: :open, last_failure_time: System.monotonic_time(:millisecond)}
  end

  defp handle_failure(%{state: :closed} = state) do
    failure_count = state.failure_count + 1

    if failure_count >= state.config.failure_threshold do
      Logger.error("Circuit breaker #{state.name} opened after #{failure_count} failures")

      %{
        state
        | state: :open,
          failure_count: failure_count,
          last_failure_time: System.monotonic_time(:millisecond)
      }
    else
      %{state | failure_count: failure_count}
    end
  end

  defp handle_failure(state), do: state

  defp should_attempt_reset?(%{last_failure_time: nil}), do: false

  defp should_attempt_reset?(%{last_failure_time: last_failure, config: config}) do
    current_time = System.monotonic_time(:millisecond)
    current_time - last_failure >= config.reset_timeout
  end
end
