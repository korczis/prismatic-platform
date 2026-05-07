defmodule Sparkline.Perimeter.Risk.CircuitBreaker do
  @moduledoc """
  Circuit breaker pattern implementation for fault tolerance.

  Prevents cascading failures by temporarily disabling operations
  when error threshold is reached.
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

  defstruct [
    :name,
    :state,
    :failure_count,
    :success_count,
    :failure_threshold,
    :success_threshold,
    :timeout,
    :last_failure_time,
    :reset_timer
  ]

  # Client API

  def start_link(opts) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Execute function through circuit breaker.
  """
  def call(breaker_name) do
    GenServer.call(breaker_name, :check_state, 5_000)
  end

  @doc """
  Record a failure.
  """
  def record_failure(breaker_name) do
    GenServer.cast(breaker_name, :record_failure)
  end

  @doc """
  Record a success.
  """
  def record_success(breaker_name) do
    GenServer.cast(breaker_name, :record_success)
  end

  @doc """
  Get current circuit breaker status.
  """
  def status(breaker_name) do
    GenServer.call(breaker_name, :get_status, 5_000)
  end

  # Server callbacks

  @impl true
  def init(opts) do
    state = %__MODULE__{
      name: Keyword.get(opts, :name, __MODULE__),
      state: :closed,
      failure_count: 0,
      success_count: 0,
      failure_threshold: Keyword.get(opts, :failure_threshold, 5),
      success_threshold: Keyword.get(opts, :success_threshold, 2),
      timeout: Keyword.get(opts, :timeout, :timer.seconds(60)),
      last_failure_time: nil,
      reset_timer: nil
    }

    {:ok, state}
  end

  @impl true
  def handle_call(:check_state, _from, state) do
    case state.state do
      :closed ->
        {:reply, :ok, state}

      :open ->
        {:reply, :error, state}

      :half_open ->
        {:reply, :ok, state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    {:reply, state.state, state}
  end

  @impl true
  def handle_cast(:record_failure, state) do
    new_state = handle_failure(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast(:record_success, state) do
    new_state = handle_success(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:reset_to_half_open, state) do
    Logger.info("Circuit breaker #{state.name} transitioning to half-open")

    {:noreply, %{state | state: :half_open, failure_count: 0, success_count: 0, reset_timer: nil}}
  end

  # Private functions

  defp handle_failure(state) do
    new_failure_count = state.failure_count + 1

    case state.state do
      :closed when new_failure_count >= state.failure_threshold ->
        Logger.warning(
          "Circuit breaker #{state.name} opening due to #{new_failure_count} failures"
        )

        open_circuit(state, new_failure_count)

      :half_open ->
        Logger.warning(
          "Circuit breaker #{state.name} reopening due to failure in half-open state"
        )

        open_circuit(state, new_failure_count)

      _ ->
        %{state | failure_count: new_failure_count, last_failure_time: DateTime.utc_now()}
    end
  end

  defp handle_success(state) do
    new_success_count = state.success_count + 1

    case state.state do
      :half_open when new_success_count >= state.success_threshold ->
        Logger.info("Circuit breaker #{state.name} closing after #{new_success_count} successes")

        %{state | state: :closed, failure_count: 0, success_count: 0}

      _ ->
        %{state | success_count: new_success_count}
    end
  end

  defp open_circuit(state, failure_count) do
    # Cancel existing timer if any
    if state.reset_timer do
      Process.cancel_timer(state.reset_timer)
    end

    # Schedule reset to half-open
    timer = Process.send_after(self(), :reset_to_half_open, state.timeout)

    %{
      state
      | state: :open,
        failure_count: failure_count,
        success_count: 0,
        last_failure_time: DateTime.utc_now(),
        reset_timer: timer
    }
  end
end
