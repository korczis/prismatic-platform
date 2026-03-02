defmodule PrismaticHealth.CircuitBreaker do
  @moduledoc """
  Circuit breaker pattern implementation for health checks.

  Prevents cascading failures by stopping calls to failing services
  and allowing them time to recover. Uses three states:
  - `:closed` - Normal operation, calls are allowed
  - `:open` - Service is failing, calls are blocked
  - `:half_open` - Testing if service has recovered

  ## Features
  - Configurable failure threshold and timeout
  - Automatic state transitions
  - Comprehensive telemetry and logging
  - Thread-safe operation using ETS
  - Graceful degradation patterns

  ## Configuration
  - `failure_threshold` - Number of failures before opening (default: 5)
  - `reset_timeout` - Time to wait before testing recovery (default: 30_000ms)
  - `success_threshold` - Successes needed to close from half-open (default: 3)
  - `timeout` - Maximum time to wait for operation (default: 5_000ms)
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

  alias PrismaticHealth.Telemetry

  @type circuit_state :: :closed | :open | :half_open
  @type circuit_key :: term()
  @type circuit_result :: {:ok, term()} | {:error, term()}

  @default_config %{
    failure_threshold: 5,
    reset_timeout: 30_000,
    success_threshold: 3,
    timeout: 5_000
  }

  @ets_table :prismatic_health_circuits

  ## Public API

  @doc """
  Start the circuit breaker GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Execute a function with circuit breaker protection.

  ## Examples

      iex> CircuitBreaker.call(:my_service, fn -> {:ok, "result"} end)
      {:ok, "result"}

      iex> CircuitBreaker.call(:failing_service, fn -> raise "error" end)
      {:error, :circuit_open}
  """
  @spec call(circuit_key(), function(), keyword()) :: circuit_result()
  def call(key, fun, opts \\ []) when is_function(fun, 0) do
    config = build_config(opts)

    case get_circuit_state(key) do
      :closed ->
        execute_with_tracking(key, fun, config)

      :open ->
        if should_attempt_reset?(key, config) do
          transition_to_half_open(key)
          execute_with_tracking(key, fun, config)
        else
          Telemetry.emit([:circuit_breaker, :call, :blocked], %{
            key: key,
            state: :open
          })
          {:error, :circuit_open}
        end

      :half_open ->
        execute_with_tracking(key, fun, config)
    end
  end

  @doc """
  Get the current state of a circuit breaker.
  """
  @spec get_state(circuit_key()) :: circuit_state()
  def get_state(key) do
    get_circuit_state(key)
  end

  @doc """
  Reset a circuit breaker to closed state.
  """
  @spec reset(circuit_key()) :: :ok
  def reset(key) do
    GenServer.call(__MODULE__, {:reset, key})
  end

  @doc """
  Get statistics for a circuit breaker.
  """
  @spec get_stats(circuit_key()) :: map()
  def get_stats(key) do
    case :ets.lookup(@ets_table, key) do
      [{^key, circuit}] ->
        %{
          state: circuit.state,
          failure_count: circuit.failure_count,
          success_count: circuit.success_count,
          last_failure: circuit.last_failure,
          last_success: circuit.last_success,
          state_changed_at: circuit.state_changed_at
        }

      [] ->
        %{
          state: :closed,
          failure_count: 0,
          success_count: 0,
          last_failure: nil,
          last_success: nil,
          state_changed_at: nil
        }
    end
  end

  @doc """
  List all circuit breakers and their states.
  """
  @spec list_circuits() :: [map()]
  def list_circuits do
    :ets.tab2list(@ets_table)
    |> Enum.map(fn {key, _circuit} ->
      Map.put(get_stats(key), :key, key)
    end)
  end

  ## GenServer Callbacks

  @impl true
  def init(_opts) do
    # Create ETS table for circuit state storage
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    # Schedule cleanup of old circuits
    schedule_cleanup()

    {:ok, %{}}
  end

  @impl true
  def handle_call({:reset, key}, _from, state) do
    reset_circuit(key)
    {:reply, :ok, state}
  end

  @impl true
  def handle_info(:cleanup_circuits, state) do
    cleanup_old_circuits()
    schedule_cleanup()
    {:noreply, state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.warning("Unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  ## Private Implementation

  defp get_circuit_state(key) do
    case :ets.lookup(@ets_table, key) do
      [{^key, circuit}] -> circuit.state
      [] -> :closed
    end
  end

  defp execute_with_tracking(key, fun, config) do
    start_time = System.monotonic_time()

    try do
      # Execute with timeout protection
      task = Task.async(fun)
      result = Task.await(task, config.timeout)

      duration = System.monotonic_time() - start_time

      record_success(key, config, duration)
      Telemetry.emit([:circuit_breaker, :call, :success], %{
        key: key,
        duration: duration
      })

      {:ok, result}

    catch
      :exit, {:timeout, _} ->
        duration = System.monotonic_time() - start_time
        record_failure(key, config, :timeout, duration)
        {:error, :timeout}

      kind, error ->
        duration = System.monotonic_time() - start_time
        record_failure(key, config, {kind, error}, duration)
        {:error, error}
    end
  end

  defp record_success(key, config, duration) do
    now = DateTime.utc_now()

    circuit = get_or_create_circuit(key)
    new_circuit = %{circuit |
      success_count: circuit.success_count + 1,
      last_success: now
    }

    # Handle state transitions for successful calls
    final_circuit = case circuit.state do
      :half_open ->
        if new_circuit.success_count >= config.success_threshold do
          %{new_circuit |
            state: :closed,
            failure_count: 0,
            success_count: 0,
            state_changed_at: now
          }
        else
          new_circuit
        end

      _ ->
        new_circuit
    end

    :ets.insert(@ets_table, {key, final_circuit})

    if final_circuit.state != circuit.state do
      Telemetry.emit([:circuit_breaker, :state_change], %{
        key: key,
        from: circuit.state,
        to: final_circuit.state,
        duration: duration
      })
    end
  end

  defp record_failure(key, config, reason, duration) do
    now = DateTime.utc_now()

    circuit = get_or_create_circuit(key)
    new_circuit = %{circuit |
      failure_count: circuit.failure_count + 1,
      last_failure: now
    }

    # Handle state transitions for failed calls
    final_circuit = case circuit.state do
      :closed ->
        if new_circuit.failure_count >= config.failure_threshold do
          %{new_circuit |
            state: :open,
            state_changed_at: now,
            success_count: 0
          }
        else
          new_circuit
        end

      :half_open ->
        %{new_circuit |
          state: :open,
          state_changed_at: now,
          success_count: 0
        }

      :open ->
        new_circuit
    end

    :ets.insert(@ets_table, {key, final_circuit})

    Telemetry.emit([:circuit_breaker, :call, :failure], %{
      key: key,
      reason: reason,
      duration: duration,
      failure_count: final_circuit.failure_count
    })

    if final_circuit.state != circuit.state do
      Telemetry.emit([:circuit_breaker, :state_change], %{
        key: key,
        from: circuit.state,
        to: final_circuit.state,
        duration: duration
      })
    end
  end

  defp get_or_create_circuit(key) do
    case :ets.lookup(@ets_table, key) do
      [{^key, circuit}] ->
        circuit

      [] ->
        circuit = %{
          state: :closed,
          failure_count: 0,
          success_count: 0,
          last_failure: nil,
          last_success: nil,
          state_changed_at: DateTime.utc_now()
        }
        :ets.insert(@ets_table, {key, circuit})
        circuit
    end
  end

  defp should_attempt_reset?(key, config) do
    case :ets.lookup(@ets_table, key) do
      [{^key, circuit}] ->
        if circuit.state_changed_at do
          elapsed = DateTime.diff(DateTime.utc_now(), circuit.state_changed_at, :millisecond)
          elapsed >= config.reset_timeout
        else
          true
        end

      [] ->
        true
    end
  end

  defp transition_to_half_open(key) do
    case :ets.lookup(@ets_table, key) do
      [{^key, circuit}] ->
        new_circuit = %{circuit |
          state: :half_open,
          state_changed_at: DateTime.utc_now(),
          success_count: 0
        }
        :ets.insert(@ets_table, {key, new_circuit})

        Telemetry.emit([:circuit_breaker, :state_change], %{
          key: key,
          from: :open,
          to: :half_open
        })

      [] ->
        :ok
    end
  end

  defp reset_circuit(key) do
    circuit = %{
      state: :closed,
      failure_count: 0,
      success_count: 0,
      last_failure: nil,
      last_success: nil,
      state_changed_at: DateTime.utc_now()
    }

    :ets.insert(@ets_table, {key, circuit})

    Telemetry.emit([:circuit_breaker, :reset], %{key: key})
  end

  defp build_config(opts) do
    Enum.reduce(opts, @default_config, fn
      {key, value}, acc when is_atom(key) ->
        Map.put(acc, key, value)
      _, acc ->
        acc
    end)
  end

  defp schedule_cleanup do
    # Clean up old circuits every 5 minutes
    Process.send_after(self(), :cleanup_circuits, 300_000)
  end

  defp cleanup_old_circuits do
    cutoff = DateTime.add(DateTime.utc_now(), -3600, :second)  # 1 hour ago

    circuits_to_remove =
      :ets.tab2list(@ets_table)
      |> Enum.filter(fn {_key, circuit} ->
        case circuit.state_changed_at do
          nil -> false
          timestamp -> DateTime.compare(timestamp, cutoff) == :lt
        end
      end)
      |> Enum.map(fn {key, _circuit} -> key end)

    Enum.each(circuits_to_remove, fn key ->
      :ets.delete(@ets_table, key)
    end)

    if length(circuits_to_remove) > 0 do
      Logger.debug("Cleaned up #{length(circuits_to_remove)} old circuit breakers")
    end
  end
end