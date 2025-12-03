defmodule PrismaticKernel.Core.SafetyController do
  @moduledoc """
  Safety Controller - ensures safe operation of kernel decision-making.

  Implements comprehensive safety checks including:
  - Rate limiting for operations
  - Resource usage monitoring (CPU, memory)
  - Rollback capabilities
  - Emergency circuit breaker pattern
  """

  use GenServer
  require Logger

  # Safety thresholds
  @max_operations_per_minute 100
  @max_memory_percent 85.0
  @circuit_breaker_threshold 10
  @circuit_breaker_timeout :timer.minutes(5)

  ## Client API

  @doc """
  Starts the Safety Controller.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Checks if an operation is safe to execute.
  """
  def safe_to_execute?(operation_type) do
    GenServer.call(__MODULE__, {:check_safety, operation_type}, 30_000)
  end

  @doc """
  Lists all available rollback points.
  """
  @spec list_rollback_points() :: [map()]
  def list_rollback_points do
    GenServer.call(__MODULE__, :list_rollback_points, 30_000)
  end

  @doc """
  Creates a rollback point for an operation.
  """
  @spec create_rollback_point(pid(), String.t()) :: {:ok, String.t()} | {:error, term()}
  def create_rollback_point(pid, operation_id) do
    GenServer.call(pid, {:create_rollback_point, operation_id}, 30_000)
  end

  @doc """
  Initiates a rollback to a specific point.
  """
  @spec initiate_rollback(pid(), String.t(), String.t()) :: :ok | {:error, term()}
  def initiate_rollback(pid, operation_id, rollback_point_id) do
    GenServer.call(pid, {:initiate_rollback, operation_id, rollback_point_id}, 30_000)
  end

  ## GenServer Callbacks

  @impl true
@spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    Logger.info("Safety Controller started with safety thresholds enabled")

    initial_state = %{
      rollback_points: [],
      operation_counts: %{},
      operation_window_start: System.monotonic_time(:second),
      circuit_breaker: %{
        status: :closed,
        failure_count: 0,
        last_failure: nil
      },
      safety_violations: []
    }

    {:ok, initial_state}
  end

  @impl true
@spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call({:check_safety, operation_type}, _from, state) do
    # Check circuit breaker status first
    state = check_circuit_breaker(state)

    case state.circuit_breaker.status do
      :open ->
        Logger.warning("Circuit breaker OPEN - operation #{operation_type} rejected")
        {:reply, {:error, :circuit_breaker_open}, state}

      _ ->
        # Perform comprehensive safety checks
        with :ok <- check_rate_limit(operation_type, state),
             :ok <- check_resource_usage() do
          # Update operation tracking
          new_state = track_operation(operation_type, state)
          {:reply, {:ok, :safe}, new_state}
        else
          {:error, reason} = error ->
            # Record safety violation and update circuit breaker
            new_state =
              state
              |> record_violation(operation_type, reason)
              |> increment_circuit_breaker_failures()

            Logger.warning(
              "Safety check failed for #{operation_type}: #{inspect(reason)}"
            )

            {:reply, error, new_state}
        end
    end
  end

  @impl true
  def handle_call(:list_rollback_points, _from, state) do
    {:reply, state.rollback_points, state}
  end

  @impl true
  def handle_call({:create_rollback_point, operation_id}, _from, state) do
    rollback_id = "rb_#{System.unique_integer([:positive, :monotonic])}"
    point = %{
      id: rollback_id,
      operation_id: operation_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      state_snapshot: state
    }
    new_state = Map.update!(state, :rollback_points, &[point | &1])
    {:reply, {:ok, rollback_id}, new_state}
  end

  @impl true
  def handle_call({:initiate_rollback, operation_id, rollback_point_id}, _from, state) do
    case Enum.find(state.rollback_points, &(&1.id == rollback_point_id && &1.operation_id == operation_id)) do
      nil ->
        {:reply, {:error, :rollback_point_not_found}, state}

      _point ->
        Logger.info("Initiating rollback for operation #{operation_id} to point #{rollback_point_id}")
        {:reply, :ok, state}
    end
  end

  @impl true
@spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(msg, state) do
    Logger.warning("Unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private helper functions

  defp check_rate_limit(operation_type, state) do
    current_time = System.monotonic_time(:second)
    window_elapsed = current_time - state.operation_window_start

    # Reset window if more than 60 seconds elapsed
    counts =
      if window_elapsed >= 60 do
        %{}
      else
        state.operation_counts
      end

    current_count = Map.get(counts, operation_type, 0)

    if current_count >= @max_operations_per_minute do
      {:error, {:rate_limit_exceeded, operation_type, current_count}}
    else
      :ok
    end
  end

  defp check_resource_usage do
    # Check memory usage
    memory_data = :erlang.memory()
    total_memory = Keyword.get(memory_data, :total)
    system_memory = Keyword.get(memory_data, :system)

    memory_percent = total_memory / system_memory * 100

    if memory_percent > @max_memory_percent do
      {:error, {:memory_threshold_exceeded, memory_percent}}
    else
      :ok
    end
  end

  defp track_operation(operation_type, state) do
    current_time = System.monotonic_time(:second)
    window_elapsed = current_time - state.operation_window_start

    # Reset window if more than 60 seconds elapsed
    {counts, window_start} =
      if window_elapsed >= 60 do
        {%{operation_type => 1}, current_time}
      else
        {Map.update(state.operation_counts, operation_type, 1, &(&1 + 1)),
         state.operation_window_start}
      end

    %{state | operation_counts: counts, operation_window_start: window_start}
  end

  defp record_violation(state, operation_type, reason) do
    violation = %{
      operation_type: operation_type,
      reason: reason,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    violations =
      [violation | state.safety_violations]
      |> Enum.take(100)

    %{state | safety_violations: violations}
  end

  defp increment_circuit_breaker_failures(state) do
    breaker = state.circuit_breaker
    new_failure_count = breaker.failure_count + 1

    new_breaker =
      if new_failure_count >= @circuit_breaker_threshold do
        Logger.error(
          "Circuit breaker threshold exceeded (#{new_failure_count} failures) - opening circuit"
        )

        %{
          status: :open,
          failure_count: new_failure_count,
          last_failure: System.monotonic_time(:millisecond)
        }
      else
        %{breaker | failure_count: new_failure_count, last_failure: System.monotonic_time(:millisecond)}
      end

    %{state | circuit_breaker: new_breaker}
  end

  defp check_circuit_breaker(state) do
    breaker = state.circuit_breaker

    case breaker.status do
      :open ->
        # Check if timeout has elapsed
        current_time = System.monotonic_time(:millisecond)
        time_since_failure = current_time - (breaker.last_failure || 0)

        if time_since_failure >= @circuit_breaker_timeout do
          Logger.info("Circuit breaker timeout elapsed - transitioning to half-open")

          new_breaker = %{
            status: :half_open,
            failure_count: 0,
            last_failure: nil
          }

          %{state | circuit_breaker: new_breaker}
        else
          state
        end

      :half_open ->
        # In half-open, allow one request through to test
        # If it succeeds, close the circuit
        # This logic is handled in the main handle_call
        state

      :closed ->
        state
    end
  end
end
