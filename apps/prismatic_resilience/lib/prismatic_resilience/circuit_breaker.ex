defmodule PrismaticResilience.CircuitBreaker do
  @moduledoc """
  GenServer-based circuit breaker with three states: closed, open, half_open.

  Monitors function calls and trips open after a configurable failure threshold,
  preventing cascading failures. After a reset timeout, allows a single probe
  request through (half_open) to test recovery.

  ## Options

    * `:name` - Required. Atom name for this breaker instance.
    * `:threshold` - Failure count to trip open. Default: 5.
    * `:reset_timeout` - Milliseconds before transitioning open -> half_open. Default: 30_000.
    * `:call_timeout` - Timeout for the wrapped function call. Default: 10_000.

  ## Usage

      {:ok, _} = PrismaticResilience.CircuitBreaker.start_link(
        name: :external_api,
        threshold: 5,
        reset_timeout: 30_000
      )

      case PrismaticResilience.CircuitBreaker.call(:external_api, fn ->
        HTTPClient.get("https://api.example.com/data")
      end) do
        {:ok, response} -> handle_response(response)
        {:error, :circuit_open} -> handle_degraded()
        {:error, reason} -> handle_error(reason)
      end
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

  @default_threshold 5
  @default_reset_timeout 30_000
  @default_call_timeout 10_000

  defstruct [
    :name,
    :threshold,
    :reset_timeout,
    :call_timeout,
    :reset_timer_ref,
    state: :closed,
    failure_count: 0,
    success_count: 0,
    last_failure_time: nil,
    last_failure_reason: nil
  ]

  @type state :: :closed | :open | :half_open

  # Public API

  @doc """
  Start a circuit breaker process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    name = Keyword.fetch!(opts, :name)
    GenServer.start_link(__MODULE__, opts, name: via(name))
  end

  @doc """
  Execute a function through the named circuit breaker.
  """
  @spec call(atom(), (-> term()), keyword()) :: {:ok, term()} | {:error, term()}
  def call(name, fun, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @default_call_timeout)
    GenServer.call(via(name), {:call, fun, timeout}, timeout + 5_000)
  end

  @doc """
  Get the current state of a circuit breaker.
  """
  @spec get_state(atom()) :: map()
  def get_state(name) do
    GenServer.call(via(name), :get_state, 15_000)
  end

  @doc """
  Manually reset a circuit breaker to closed state.
  """
  @spec reset(atom()) :: :ok
  def reset(name) do
    GenServer.call(via(name), :reset, 15_000)
  end

  # GenServer Callbacks

  @impl true
  def init(opts) do
    name = Keyword.fetch!(opts, :name)

    state = %__MODULE__{
      name: name,
      threshold: Keyword.get(opts, :threshold, @default_threshold),
      reset_timeout: Keyword.get(opts, :reset_timeout, @default_reset_timeout),
      call_timeout: Keyword.get(opts, :call_timeout, @default_call_timeout)
    }

    emit_telemetry(:init, %{name: name, threshold: state.threshold})

    {:ok, state}
  end

  @impl true
  def handle_call({:call, _fun, _timeout}, _from, %{state: :open} = state) do
    emit_telemetry(:rejected, %{name: state.name, reason: :circuit_open})
    {:reply, {:error, :circuit_open}, state}
  end

  def handle_call({:call, fun, timeout}, _from, %{state: cb_state} = state)
      when cb_state in [:closed, :half_open] do
    {result, new_state} = execute_call(fun, timeout, state)
    {:reply, result, new_state}
  end

  def handle_call(:get_state, _from, state) do
    info = %{
      name: state.name,
      state: state.state,
      failure_count: state.failure_count,
      success_count: state.success_count,
      threshold: state.threshold,
      reset_timeout: state.reset_timeout,
      last_failure_time: state.last_failure_time,
      last_failure_reason: state.last_failure_reason
    }

    {:reply, info, state}
  end

  def handle_call(:reset, _from, state) do
    new_state = transition_to_closed(state)
    emit_telemetry(:manual_reset, %{name: state.name})
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_info(:reset_timeout, %{state: :open} = state) do
    emit_telemetry(:half_open, %{name: state.name})
    {:noreply, %{state | state: :half_open, reset_timer_ref: nil}}
  end

  def handle_info(:reset_timeout, state) do
    {:noreply, %{state | reset_timer_ref: nil}}
  end

  # Private Functions

  defp execute_call(fun, timeout, state) do
    task = Task.async(fn -> fun.() end)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, {:ok, _} = result} ->
        {result, record_success(state)}

      {:ok, {:error, _} = result} ->
        {result, record_failure(state, result)}

      {:ok, other} ->
        {{:ok, other}, record_success(state)}

      nil ->
        result = {:error, :timeout}
        {result, record_failure(state, :timeout)}

      {:exit, reason} ->
        result = {:error, {:exit, reason}}
        {result, record_failure(state, reason)}
    end
  end

  defp record_success(%{state: :half_open} = state) do
    new_state = transition_to_closed(state)
    emit_telemetry(:closed, %{name: state.name, reason: :probe_success})
    new_state
  end

  defp record_success(state) do
    %{state | success_count: state.success_count + 1}
  end

  defp record_failure(%{state: :half_open} = state, reason) do
    new_state = transition_to_open(state, reason)
    emit_telemetry(:open, %{name: state.name, reason: :probe_failed})
    new_state
  end

  defp record_failure(state, reason) do
    new_count = state.failure_count + 1

    new_state = %{
      state
      | failure_count: new_count,
        last_failure_time: System.monotonic_time(),
        last_failure_reason: reason
    }

    if new_count >= state.threshold do
      final = transition_to_open(new_state, reason)

      emit_telemetry(:open, %{
        name: state.name,
        failure_count: new_count,
        threshold: state.threshold
      })

      final
    else
      new_state
    end
  end

  defp transition_to_open(state, _reason) do
    cancel_timer(state.reset_timer_ref)
    ref = Process.send_after(self(), :reset_timeout, state.reset_timeout)
    %{state | state: :open, reset_timer_ref: ref}
  end

  defp transition_to_closed(state) do
    cancel_timer(state.reset_timer_ref)
    %{state | state: :closed, failure_count: 0, reset_timer_ref: nil}
  end

  defp cancel_timer(nil), do: :ok
  defp cancel_timer(ref), do: Process.cancel_timer(ref)

  defp via(name), do: {:via, Registry, {PrismaticResilience.Registry, {:circuit_breaker, name}}}

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_resilience, :circuit_breaker, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end
