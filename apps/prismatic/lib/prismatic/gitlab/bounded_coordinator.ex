defmodule Prismatic.GitLab.BoundedCoordinator do
  @moduledoc """
  Fixes infinite timeout issues in GitLab operations.

  Replaces all :infinity GenServer.call timeouts with bounded, circuit-broken calls.
  Provides graceful degradation when operations take too long.
  """

  use GenServer
  require Logger

  alias Prismatic.MCP.Blackboard

  # 30 seconds max
  @default_timeout 30_000
  # Open circuit after 5 failures
  @circuit_threshold 5
  # 5 minute circuit recovery
  @circuit_timeout 300_000

  defstruct [
    :circuits,
    :operation_counts,
    :last_health_check
  ]

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Execute a GenServer call with bounded timeout and circuit breaker protection.

  Replaces unbounded GenServer.call with safe bounded call.
  Instead of: `GenServer.call(server, request, 5_000)` (or infinite timeout)
  Use: `BoundedCoordinator.safe_call(server, request, opts)`
  """
  def safe_call(server, request, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    operation_key = "#{inspect(server)}_#{inspect(elem(request, 0))}"

    GenServer.call(
      __MODULE__,
      {:safe_call, server, request, timeout, operation_key},
      timeout + 1000
    )
  end

  @doc """
  Get circuit breaker status for monitoring.
  """
  def get_circuit_status do
    GenServer.call(__MODULE__, :get_circuit_status, 5_000)
  end

  # GenServer Implementation

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      circuits: %{},
      operation_counts: %{},
      last_health_check: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Store initial state in MCP Blackboard for monitoring
    store_circuit_status(state)

    {:ok, state}
  end

  @impl true
  def handle_call({:safe_call, server, request, timeout, operation_key}, _from, state) do
    case get_circuit_state(state.circuits, operation_key) do
      :open ->
        Logger.warning("[BoundedCoordinator] Circuit OPEN for #{operation_key}")
        {:reply, {:error, :circuit_open}, state}

      :half_open ->
        execute_test_call(server, request, timeout, operation_key, state)

      :closed ->
        execute_normal_call(server, request, timeout, operation_key, state)
    end
  end

  @impl true
  def handle_call(:get_circuit_status, _from, state) do
    status = %{
      total_circuits: map_size(state.circuits),
      open_circuits: count_open_circuits(state.circuits),
      operation_counts: state.operation_counts,
      last_health_check: state.last_health_check
    }

    {:reply, {:ok, status}, state}
  end

  # Private functions

  defp execute_normal_call(server, request, timeout, operation_key, state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Execute with bounded timeout
      result = GenServer.call(server, request, timeout)

      # Record success
      duration = System.monotonic_time(:millisecond) - start_time
      new_state = record_success(state, operation_key, duration)

      {:reply, {:ok, result}, new_state}
    catch
      :exit, {:timeout, _} ->
        Logger.error("[BoundedCoordinator] Timeout for #{operation_key} after #{timeout}ms")
        new_state = record_failure(state, operation_key, :timeout)
        {:reply, {:error, :timeout}, new_state}

      :exit, reason ->
        Logger.error("[BoundedCoordinator] Exit for #{operation_key}: #{inspect(reason)}")
        new_state = record_failure(state, operation_key, reason)
        {:reply, {:error, {:exit, reason}}, new_state}
    end
  end

  defp execute_test_call(server, request, timeout, operation_key, state) do
    # In half-open state, try one call to test recovery
    case execute_normal_call(server, request, timeout, operation_key, state) do
      {:reply, {:ok, result}, new_state} ->
        # Success - close circuit
        updated_circuits =
          Map.put(new_state.circuits, operation_key, %{
            state: :closed,
            failure_count: 0,
            last_failure: nil,
            opened_at: nil
          })

        Logger.info("[BoundedCoordinator] Circuit CLOSED for #{operation_key} - recovered")
        final_state = %{new_state | circuits: updated_circuits}
        store_circuit_status(final_state)

        {:reply, {:ok, result}, final_state}

      error_response ->
        error_response
    end
  end

  defp record_success(state, operation_key, duration) do
    # Reset failure count on success
    updated_circuits =
      Map.put(state.circuits, operation_key, %{
        state: :closed,
        failure_count: 0,
        last_failure: nil,
        opened_at: nil
      })

    updated_counts =
      Map.update(
        state.operation_counts,
        operation_key,
        %{
          successes: 1,
          failures: 0,
          avg_duration: duration
        },
        fn existing ->
          %{
            existing
            | successes: existing.successes + 1,
              avg_duration: (existing.avg_duration + duration) / 2
          }
        end
      )

    new_state = %{state | circuits: updated_circuits, operation_counts: updated_counts}

    store_circuit_status(new_state)
    new_state
  end

  defp record_failure(state, operation_key, reason) do
    current_circuit =
      Map.get(state.circuits, operation_key, %{
        state: :closed,
        failure_count: 0,
        last_failure: nil,
        opened_at: nil
      })

    new_failure_count = current_circuit.failure_count + 1

    {new_state, opened_at} =
      if new_failure_count >= @circuit_threshold do
        Logger.error(
          "[BoundedCoordinator] Circuit OPEN for #{operation_key} - #{new_failure_count} failures"
        )

        {:open, DateTime.utc_now() |> DateTime.truncate(:second)}
      else
        {current_circuit.state, current_circuit.opened_at}
      end

    updated_circuits =
      Map.put(state.circuits, operation_key, %{
        state: new_state,
        failure_count: new_failure_count,
        last_failure: reason,
        opened_at: opened_at
      })

    updated_counts =
      Map.update(
        state.operation_counts,
        operation_key,
        %{
          successes: 0,
          failures: 1,
          avg_duration: 0
        },
        fn existing ->
          %{existing | failures: existing.failures + 1}
        end
      )

    final_state = %{
      state
      | circuits: updated_circuits,
        operation_counts: updated_counts,
        last_health_check: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    store_circuit_status(final_state)
    final_state
  end

  defp get_circuit_state(circuits, operation_key) do
    case Map.get(circuits, operation_key) do
      nil ->
        :closed

      %{state: :open, opened_at: opened_at} ->
        # Check if circuit should transition to half-open
        if DateTime.diff(DateTime.utc_now(), opened_at, :millisecond) > @circuit_timeout do
          :half_open
        else
          :open
        end

      %{state: state} ->
        state
    end
  end

  defp count_open_circuits(circuits) do
    circuits
    |> Enum.count(fn {_key, circuit} -> circuit.state == :open end)
  end

  defp store_circuit_status(state) do
    status_data = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      total_circuits: map_size(state.circuits),
      open_circuits: count_open_circuits(state.circuits),
      circuits: sanitize_circuits_for_storage(state.circuits)
    }

    try do
      Blackboard.put("gitlab", "circuit_status", status_data, ttl: 300)
    rescue
      _ ->
        # Graceful degradation if blackboard is unavailable
        Logger.debug("[BoundedCoordinator] Could not store status in blackboard")
    end
  end

  defp sanitize_circuits_for_storage(circuits) do
    # Remove sensitive data from circuits before storing
    circuits
    |> Enum.map(fn {key, circuit} ->
      {key, Map.drop(circuit, [:last_failure])}
    end)
    |> Enum.into(%{})
  end
end
