defmodule PrismaticWeb.LLM.Client.CircuitBreaker do
  @moduledoc """
  Circuit Breaker pattern implementation for LLM backends.

  Prevents cascading failures by failing fast when a backend is unavailable.
  Implements the classic circuit breaker state machine:

  ## States

  - `:closed` - Normal operation, requests pass through
  - `:open` - Backend failing, requests rejected immediately
  - `:half_open` - Testing recovery, limited requests allowed

  ## State Transitions

      :closed ──[failures >= threshold]──> :open
         ▲                                   │
         │                                   │
         └──────[success]──────┐             │
                                │             │
      :half_open <──[timeout]──┘             │
         │                                   │
         └────[failure]────────────────────┘

  ## Configuration

  - `failure_threshold`: Number of failures before opening (default: 5)
  - `reset_timeout`: Time to wait before half-open (default: 30_000ms)
  - `half_open_max_requests`: Max requests in half-open state (default: 3)

  ## Telemetry

  Emits events:
  - `[:app, :llm, :circuit_breaker, :open]` - Circuit opened due to failures
  - `[:app, :llm, :circuit_breaker, :close]` - Circuit closed after recovery
  - `[:app, :llm, :circuit_breaker, :half_open]` - Circuit testing recovery

  ## Usage

      # Check if request should proceed
      case CircuitBreaker.check(:ollama) do
        :ok -> make_request()
        {:error, :circuit_open} -> {:error, :backend_unavailable}
      end

      # Record success/failure
      CircuitBreaker.record_success(:ollama)
      CircuitBreaker.record_failure(:ollama)
  """

  use GenServer

  require Logger

  @type backend :: :ollama | :lmstudio
  @type state :: :closed | :open | :half_open

  @failure_threshold 5
  @reset_timeout 30_000
  @half_open_max_requests 3

  # Client API

  @doc """
  Start the circuit breaker GenServer.

  Called by application supervision tree.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Check if a request to the backend should proceed.

  ## Returns

  - `:ok` - Request should proceed (circuit closed or half-open)
  - `{:error, :circuit_open}` - Request rejected (circuit open)
  """
  @spec check(backend) :: :ok | {:error, :circuit_open}
  def check(backend) do
    GenServer.call(__MODULE__, {:check, backend}, 30_000)
  end

  @doc """
  Record a successful request to the backend.

  Decrements failure count and may close the circuit if in half-open state.
  """
  @spec record_success(backend) :: :ok
  def record_success(backend) do
    GenServer.cast(__MODULE__, {:record_success, backend})
  end

  @doc """
  Record a failed request to the backend.

  Increments failure count and may open the circuit if threshold exceeded.
  """
  @spec record_failure(backend) :: :ok
  def record_failure(backend) do
    GenServer.cast(__MODULE__, {:record_failure, backend})
  end

  @doc """
  Get current state of a backend's circuit breaker.

  ## Returns

  Map with:
  - `:state` - Current state (`:closed` | `:open` | `:half_open`)
  - `:failures` - Current failure count
  - `:opened_at` - Timestamp when circuit opened (if open)
  """
  @spec get_state(backend) :: map()
  def get_state(backend) do
    GenServer.call(__MODULE__, {:get_state, backend}, 30_000)
  end

  @doc """
  Reset circuit breaker for a backend (for testing/manual intervention).
  """
  @spec reset(backend) :: :ok
  def reset(backend) do
    GenServer.cast(__MODULE__, {:reset, backend})
  end

  @doc """
  Force circuit breaker to open state (for testing only).
  """
  @spec force_open(backend) :: :ok
  def force_open(backend) do
    GenServer.cast(__MODULE__, {:force_open, backend})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Initialize state for each backend
    state = %{
      ollama: %{
        state: :closed,
        failures: 0,
        opened_at: nil,
        half_open_successes: 0
      },
      lmstudio: %{
        state: :closed,
        failures: 0,
        opened_at: nil,
        half_open_successes: 0
      }
    }

    Logger.info("Circuit Breaker initialized for LLM backends")
    {:ok, state}
  end

  @impl true
  def handle_call({:check, backend}, _from, state) do
    backend_state = Map.get(state, backend)

    case backend_state.state do
      :closed ->
        {:reply, :ok, state}

      :open ->
        # Check if reset timeout has elapsed
        if should_transition_to_half_open?(backend_state) do
          new_state = transition_to_half_open(state, backend)
          {:reply, :ok, new_state}
        else
          {:reply, {:error, :circuit_open}, state}
        end

      :half_open ->
        # Allow limited requests in half-open state
        if backend_state.half_open_successes < @half_open_max_requests do
          {:reply, :ok, state}
        else
          {:reply, {:error, :circuit_open}, state}
        end
    end
  end

  @impl true
  def handle_call({:get_state, backend}, _from, state) do
    backend_state = Map.get(state, backend)
    {:reply, backend_state, state}
  end

  @impl true
  def handle_cast({:record_success, backend}, state) do
    backend_state = Map.get(state, backend)

    new_backend_state =
      case backend_state.state do
        :closed ->
          # Reset failure count on success
          %{backend_state | failures: 0}

        :half_open ->
          # Increment success count in half-open
          new_successes = backend_state.half_open_successes + 1

          if new_successes >= @half_open_max_requests do
            # Enough successful requests, close circuit
            Logger.info("Circuit breaker CLOSED for #{backend} after recovery")

            :telemetry.execute(
              [:app, :llm, :circuit_breaker, :close],
              %{timestamp: System.system_time(:millisecond)},
              %{backend: backend}
            )

            %{
              state: :closed,
              failures: 0,
              opened_at: nil,
              half_open_successes: 0
            }
          else
            %{backend_state | half_open_successes: new_successes}
          end

        :open ->
          # Success while open shouldn't happen, but reset anyway
          backend_state
      end

    new_state = Map.put(state, backend, new_backend_state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:record_failure, backend}, state) do
    backend_state = Map.get(state, backend)
    new_failures = backend_state.failures + 1

    new_backend_state =
      case backend_state.state do
        :closed ->
          if new_failures >= @failure_threshold do
            # Open circuit
            Logger.warning("Circuit breaker OPENED for #{backend} (#{new_failures} failures)")

            :telemetry.execute(
              [:app, :llm, :circuit_breaker, :open],
              %{failures: new_failures},
              %{backend: backend}
            )

            %{
              state: :open,
              failures: new_failures,
              opened_at: System.monotonic_time(:millisecond),
              half_open_successes: 0
            }
          else
            %{backend_state | failures: new_failures}
          end

        :half_open ->
          # Failure in half-open, go back to open
          Logger.warning("Circuit breaker returned to OPEN for #{backend} (failure in half-open state)")

          :telemetry.execute(
            [:app, :llm, :circuit_breaker, :open],
            %{failures: new_failures},
            %{backend: backend, reason: :half_open_failure}
          )

          %{
            state: :open,
            failures: new_failures,
            opened_at: System.monotonic_time(:millisecond),
            half_open_successes: 0
          }

        :open ->
          # Already open, just increment count
          %{backend_state | failures: new_failures}
      end

    new_state = Map.put(state, backend, new_backend_state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:reset, backend}, state) do
    Logger.info("Circuit breaker RESET for #{backend} (manual)")

    new_backend_state = %{
      state: :closed,
      failures: 0,
      opened_at: nil,
      half_open_successes: 0
    }

    new_state = Map.put(state, backend, new_backend_state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:force_open, backend}, state) do
    Logger.warning("Circuit breaker FORCED OPEN for #{backend} (testing only)")

    backend_state = Map.get(state, backend)

    new_backend_state = %{
      backend_state
      | state: :open,
        failures: @failure_threshold,
        opened_at: System.system_time(:millisecond)
    }

    new_state = Map.put(state, backend, new_backend_state)
    {:noreply, new_state}
  end

  # Private functions

  defp should_transition_to_half_open?(backend_state) do
    if backend_state.state == :open and backend_state.opened_at do
      elapsed = System.monotonic_time(:millisecond) - backend_state.opened_at
      elapsed >= @reset_timeout
    else
      false
    end
  end

  defp transition_to_half_open(state, backend) do
    backend_state = Map.get(state, backend)

    Logger.info("Circuit breaker transitioning to HALF-OPEN for #{backend}")

    :telemetry.execute(
      [:app, :llm, :circuit_breaker, :half_open],
      %{timestamp: System.system_time(:millisecond)},
      %{backend: backend}
    )

    new_backend_state = %{
      backend_state
      | state: :half_open,
        half_open_successes: 0
    }

    Map.put(state, backend, new_backend_state)
  end
end
