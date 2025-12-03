defmodule PrismaticWeb.CzechLegal.CircuitBreaker do
  @moduledoc """
  Circuit breaker pattern for Czech Legal OSINT sources.

  Tracks source failures and temporarily disables sources that are consistently failing
  to prevent cascading failures and improve overall system resilience.

  ## States
  - `:closed` - Normal operation, requests allowed
  - `:open` - Too many failures, requests blocked
  - `:half_open` - Testing if source recovered, limited requests allowed

  ## Configuration
  - Failure threshold: 5 consecutive failures
  - Reset timeout: 60 seconds
  - Half-open test requests: 3
  """

  use GenServer

  require Logger

  @failure_threshold 5
  @reset_timeout to_timeout(minute: 1)
  @half_open_test_count 3

  # Client API

  @doc """
  Start the circuit breaker GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Check if requests are allowed for the given source.

  Returns `true` if the circuit is closed or half-open with remaining test requests.
  Returns `false` if the circuit is open.
  """
  def allow?(source) do
    GenServer.call(__MODULE__, {:allow?, source}, 30_000)
  end

  @doc """
  Record a successful request for the given source.

  In half-open state, this moves the circuit back to closed after enough successes.
  """
  @spec record_success(term()) :: term()
  def record_success(source) do
    GenServer.cast(__MODULE__, {:record_success, source})
  end

  @doc """
  Record a failed request for the given source.

  Increments failure count and may trip the circuit breaker to open state.
  """
  @spec record_failure(term()) :: term()
  def record_failure(source) do
    GenServer.cast(__MODULE__, {:record_failure, source})
  end

  @doc """
  Get current state for all sources or a specific source.
  """
  @spec get_state(term()) :: {:ok, term()} | {:error, term()}
  def get_state(source \\ :all) do
    GenServer.call(__MODULE__, {:get_state, source}, 30_000)
  end

  @doc """
  Reset circuit breaker for a specific source or all sources.
  """
  @spec reset(term()) :: term()
  def reset(source \\ :all) do
    GenServer.cast(__MODULE__, {:reset, source})
  end

  # Server Callbacks

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    state = %{
      circuits: %{},
      timers: %{}
    }

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call({:allow?, source}, _from, state) do
    circuit = get_circuit(state, source)

    result =
      case circuit.state do
        :closed -> true
        :open -> false
        :half_open -> circuit.test_requests_remaining > 0
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_state, :all}, _from, state) do
    {:reply, state.circuits, state}
  end

  @impl true
  def handle_call({:get_state, source}, _from, state) do
    circuit = get_circuit(state, source)
    {:reply, circuit, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_cast({:record_success, source}, state) do
    circuit = get_circuit(state, source)

    new_circuit =
      case circuit.state do
        :half_open ->
          test_remaining = circuit.test_requests_remaining - 1

          if test_remaining <= 0 do
            Logger.info("Circuit breaker for #{source} closing (recovered)")

            %{
              state: :closed,
              failure_count: 0,
              last_failure: nil,
              test_requests_remaining: 0
            }
          else
            %{circuit | test_requests_remaining: test_remaining}
          end

        :closed ->
          %{circuit | failure_count: 0}

        :open ->
          circuit
      end

    new_state = put_in(state, [:circuits, source], new_circuit)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:record_failure, source}, state) do
    circuit = get_circuit(state, source)
    new_failure_count = circuit.failure_count + 1

    {new_circuit, new_timers} =
      if new_failure_count >= @failure_threshold and circuit.state == :closed do
        Logger.warning("Circuit breaker for #{source} opening (#{new_failure_count} failures)")

        # Cancel existing timer if any
        if timer_ref = state.timers[source] do
          Process.cancel_timer(timer_ref)
        end

        # Schedule reset to half-open
        timer_ref = Process.send_after(self(), {:reset_to_half_open, source}, @reset_timeout)

        new_circuit = %{
          state: :open,
          failure_count: new_failure_count,
          last_failure: DateTime.truncate(DateTime.utc_now(), :second),
          test_requests_remaining: 0
        }

        new_timers = Map.put(state.timers, source, timer_ref)

        {new_circuit, new_timers}
      else
        new_circuit = %{
          circuit
          | failure_count: new_failure_count,
            last_failure: DateTime.truncate(DateTime.utc_now(), :second)
        }

        {new_circuit, state.timers}
      end

    new_state =
      state
      |> put_in([:circuits, source], new_circuit)
      |> Map.put(:timers, new_timers)

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:reset, :all}, state) do
    Enum.each(state.timers, fn {_source, timer_ref} ->
      Process.cancel_timer(timer_ref)
    end)

    {:noreply, %{circuits: %{}, timers: %{}}}
  end

  @impl true
  def handle_cast({:reset, source}, state) do
    # Cancel timer if exists
    if timer_ref = state.timers[source] do
      Process.cancel_timer(timer_ref)
    end

    new_state =
      state
      |> put_in([:circuits, source], default_circuit())
      |> update_in([:timers], &Map.delete(&1, source))

    {:noreply, new_state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info({:reset_to_half_open, source}, state) do
    Logger.info("Circuit breaker for #{source} moving to half-open (testing recovery)")

    circuit = get_circuit(state, source)

    new_circuit = %{
      circuit
      | state: :half_open,
        test_requests_remaining: @half_open_test_count
    }

    new_state =
      state
      |> put_in([:circuits, source], new_circuit)
      |> update_in([:timers], &Map.delete(&1, source))

    {:noreply, new_state}
  end

  # Private Helpers

  defp get_circuit(state, source) do
    Map.get(state.circuits, source, default_circuit())
  end

  defp default_circuit do
    %{
      state: :closed,
      failure_count: 0,
      last_failure: nil,
      test_requests_remaining: 0
    }
  end
end
