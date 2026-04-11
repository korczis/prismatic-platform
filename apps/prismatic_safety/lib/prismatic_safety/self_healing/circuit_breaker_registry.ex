defmodule Prismatic.Safety.SelfHealing.CircuitBreakerRegistry do
  @moduledoc """
  Circuit Breaker Registry - System-Wide Circuit Breaker Management

  ARCHER SUPREME Self-Healing Infrastructure: Manages circuit breakers across
  all platform components for cascade failure prevention.

  ## Purpose

  Provides circuit breaker coordination by:
  1. **Centralized Management** - Single source of truth for all circuit breakers
  2. **Cascade Prevention** - Prevent failure propagation across components
  3. **Coordinated Recovery** - Synchronize half-open transitions
  4. **Health Aggregation** - Platform-wide circuit health view
  5. **Automatic Tuning** - Adaptive threshold adjustment

  ## Architecture

  ```
  +-----------------------------------------------------------+
  |              CIRCUIT BREAKER REGISTRY                      |
  +-----------------------------------------------------------+
  |  Component A ----+                                         |
  |  Component B ----+-- Registry --> State Manager            |
  |  Component C ----+       |              |                  |
  |                         Health Monitor -- Coordinator      |
  |                              |              |              |
  |                         Telemetry <--- Auto-Tuner          |
  +-----------------------------------------------------------+
  ```

  ## Circuit States

  | State | Description | Behavior |
  |-------|-------------|----------|
  | :closed | Normal operation | All requests pass |
  | :open | Failure threshold exceeded | All requests rejected |
  | :half_open | Testing recovery | Limited requests pass |

  ## Thresholds

  - **Error Threshold** - Failures before opening (default: 5)
  - **Success Threshold** - Successes to close from half-open (default: 3)
  - **Reset Timeout** - Time before half-open transition (default: 30s)
  - **Volume Threshold** - Minimum requests to evaluate (default: 10)

  ## DOCTRINE

  NO MERCY, NO DOUBTS - Prevent cascades without compromise.

  AUTHORITY: ARCHER SUPREME (Cosmic Clearance)
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation
  require Logger

  invariant(:circuit_state_bounded,
    level: :L1,
    description:
      "Circuit breaker states must be one of :closed, :open, :half_open — no invalid states",
    verification: :test
  )

  invariant(:failure_count_monotonic,
    level: :L2,
    description:
      "Failure count must increase monotonically within a window and reset on state transition",
    verification: :metric
  )

  # ETS table for circuit breaker state
  @circuits_table :self_healing_circuit_breakers
  @metrics_table :self_healing_circuit_metrics

  # Default thresholds
  @default_error_threshold 5
  @default_success_threshold 3
  @default_reset_timeout_ms 30_000
  @default_volume_threshold 10

  # Periodic tasks
  @health_check_interval :timer.seconds(10)
  @metrics_aggregation_interval :timer.seconds(30)
  @tuning_interval :timer.minutes(5)

  # Type definitions
  @type circuit_state :: :closed | :open | :half_open

  @type circuit :: %{
          name: atom() | String.t(),
          state: circuit_state(),
          error_count: non_neg_integer(),
          success_count: non_neg_integer(),
          total_count: non_neg_integer(),
          last_failure_time: DateTime.t() | nil,
          last_state_change: DateTime.t(),
          config: circuit_config(),
          metadata: map()
        }

  @type circuit_config :: %{
          error_threshold: non_neg_integer(),
          success_threshold: non_neg_integer(),
          reset_timeout_ms: non_neg_integer(),
          volume_threshold: non_neg_integer(),
          auto_tune: boolean()
        }

  @type call_result :: :ok | {:error, :circuit_open} | {:error, term()}

  defstruct [
    :started_at,
    :circuit_count,
    :open_count,
    :half_open_count,
    :total_calls,
    :total_failures,
    :last_health_check,
    :config
  ]

  @type t :: %__MODULE__{
          started_at: DateTime.t(),
          circuit_count: non_neg_integer(),
          open_count: non_neg_integer(),
          half_open_count: non_neg_integer(),
          total_calls: non_neg_integer(),
          total_failures: non_neg_integer(),
          last_health_check: DateTime.t() | nil,
          config: map()
        }

  # ==========================================================================
  # Public API
  # ==========================================================================

  @doc """
  Start the Circuit Breaker Registry.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a new circuit breaker.

  ## Parameters

  - `name` - Unique circuit identifier
  - `config` - Optional circuit configuration

  ## Returns

  - `{:ok, circuit}` - Circuit registered successfully
  - `{:error, :already_exists}` - Circuit already registered
  """
  @spec register_circuit(atom() | String.t(), keyword()) :: {:ok, circuit()} | {:error, term()}
  def register_circuit(name, config \\ []) do
    GenServer.call(__MODULE__, {:register_circuit, name, config}, 15_000)
  end

  @doc """
  Execute a function through a circuit breaker.

  If the circuit is closed, the function is executed.
  If the circuit is open, returns {:error, :circuit_open}.
  If the circuit is half-open, allows limited executions.

  ## Parameters

  - `name` - Circuit identifier
  - `fun` - Function to execute

  ## Returns

  - Result of the function if successful
  - `{:error, :circuit_open}` if circuit is open
  - `{:error, :circuit_not_found}` if circuit doesn't exist
  """
  @spec call(atom() | String.t(), (-> any())) :: {:ok, any()} | {:error, term()}
  def call(name, fun) when is_function(fun, 0) do
    GenServer.call(__MODULE__, {:call, name, fun}, 60_000)
  end

  @doc """
  Record a successful operation for a circuit.
  """
  @spec record_success(atom() | String.t()) :: :ok | {:error, term()}
  def record_success(name) do
    GenServer.cast(__MODULE__, {:record_success, name})
  end

  @doc """
  Record a failed operation for a circuit.
  """
  @spec record_failure(atom() | String.t()) :: :ok | {:error, term()}
  def record_failure(name) do
    GenServer.cast(__MODULE__, {:record_failure, name})
  end

  @doc """
  Get the current state of a circuit.
  """
  @spec get_circuit(atom() | String.t()) :: {:ok, circuit()} | {:error, :not_found}
  def get_circuit(name) do
    GenServer.call(__MODULE__, {:get_circuit, name}, 15_000)
  end

  @doc """
  Get all registered circuits.
  """
  @spec get_all_circuits() :: {:ok, [circuit()]} | {:error, term()}
  def get_all_circuits do
    GenServer.call(__MODULE__, :get_all_circuits, 15_000)
  end

  @doc """
  Force a circuit to a specific state.

  Use with caution - this bypasses normal state transitions.
  """
  @spec force_state(atom() | String.t(), circuit_state()) :: :ok | {:error, term()}
  def force_state(name, state) when state in [:closed, :open, :half_open] do
    GenServer.call(__MODULE__, {:force_state, name, state}, 15_000)
  end

  @doc """
  Reset a circuit to its initial state.
  """
  @spec reset_circuit(atom() | String.t()) :: :ok | {:error, term()}
  def reset_circuit(name) do
    GenServer.call(__MODULE__, {:reset_circuit, name}, 15_000)
  end

  @doc """
  Get platform-wide circuit health summary.
  """
  @spec get_health_summary() :: {:ok, map()} | {:error, term()}
  def get_health_summary do
    GenServer.call(__MODULE__, :get_health_summary, 15_000)
  end

  @doc """
  Get circuit metrics for a specific circuit or all circuits.
  """
  @spec get_metrics(atom() | String.t() | nil) :: {:ok, map()} | {:error, term()}
  def get_metrics(name \\ nil) do
    GenServer.call(__MODULE__, {:get_metrics, name}, 15_000)
  end

  @doc """
  Get current registry status.
  """
  @spec get_status() :: {:ok, map()} | {:error, term()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 15_000)
  end

  @doc """
  Unregister a circuit breaker.
  """
  @spec unregister_circuit(atom() | String.t()) :: :ok | {:error, term()}
  def unregister_circuit(name) do
    GenServer.call(__MODULE__, {:unregister_circuit, name}, 15_000)
  end

  # ==========================================================================
  # GenServer Implementation
  # ==========================================================================

  @impl GenServer
  def init(opts) do
    Logger.info("[CircuitBreakerRegistry] Initializing circuit breaker management...")

    # Create ETS tables
    create_ets_tables()

    state = %__MODULE__{
      started_at: DateTime.utc_now(),
      circuit_count: 0,
      open_count: 0,
      half_open_count: 0,
      total_calls: 0,
      total_failures: 0,
      last_health_check: nil,
      config: %{
        default_error_threshold: Keyword.get(opts, :error_threshold, @default_error_threshold),
        default_success_threshold:
          Keyword.get(opts, :success_threshold, @default_success_threshold),
        default_reset_timeout: Keyword.get(opts, :reset_timeout_ms, @default_reset_timeout_ms),
        default_volume_threshold: Keyword.get(opts, :volume_threshold, @default_volume_threshold),
        enable_auto_tune: Keyword.get(opts, :auto_tune, true)
      }
    }

    # Schedule periodic tasks
    schedule_health_check()
    schedule_metrics_aggregation()

    if state.config.enable_auto_tune do
      schedule_tuning()
    end

    Logger.info("[CircuitBreakerRegistry] Initialized successfully")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:register_circuit, name, config}, _from, state) do
    case :ets.lookup(@circuits_table, name) do
      [{^name, _existing}] ->
        {:reply, {:error, :already_exists}, state}

      [] ->
        circuit = create_circuit(name, config, state.config)
        :ets.insert(@circuits_table, {name, circuit})

        # Initialize metrics
        :ets.insert(@metrics_table, {name, initial_metrics()})

        new_state = %{state | circuit_count: state.circuit_count + 1}
        {:reply, {:ok, circuit}, new_state}
    end
  end

  @impl GenServer
  def handle_call({:call, name, fun}, _from, state) do
    case :ets.lookup(@circuits_table, name) do
      [{^name, circuit}] ->
        {result, updated_circuit, new_state} = execute_through_circuit(circuit, fun, state)
        :ets.insert(@circuits_table, {name, updated_circuit})
        {:reply, result, new_state}

      [] ->
        {:reply, {:error, :circuit_not_found}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_circuit, name}, _from, state) do
    case :ets.lookup(@circuits_table, name) do
      [{^name, circuit}] -> {:reply, {:ok, circuit}, state}
      [] -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_all_circuits, _from, state) do
    circuits =
      :ets.tab2list(@circuits_table)
      |> Enum.map(fn {_name, circuit} -> circuit end)

    {:reply, {:ok, circuits}, state}
  end

  @impl GenServer
  def handle_call({:force_state, name, new_state_val}, _from, state) do
    case :ets.lookup(@circuits_table, name) do
      [{^name, circuit}] ->
        updated_circuit = %{
          circuit
          | state: new_state_val,
            last_state_change: DateTime.utc_now()
        }

        :ets.insert(@circuits_table, {name, updated_circuit})
        Logger.info("[CircuitBreakerRegistry] Forced #{name} to #{new_state_val}")
        {:reply, :ok, update_state_counts(state)}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call({:reset_circuit, name}, _from, state) do
    case :ets.lookup(@circuits_table, name) do
      [{^name, circuit}] ->
        reset_circuit_state = %{
          circuit
          | state: :closed,
            error_count: 0,
            success_count: 0,
            total_count: 0,
            last_failure_time: nil,
            last_state_change: DateTime.utc_now()
        }

        :ets.insert(@circuits_table, {name, reset_circuit_state})
        :ets.insert(@metrics_table, {name, initial_metrics()})
        Logger.info("[CircuitBreakerRegistry] Reset circuit: #{name}")
        {:reply, :ok, update_state_counts(state)}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_health_summary, _from, state) do
    summary = calculate_health_summary()
    {:reply, {:ok, summary}, state}
  end

  @impl GenServer
  def handle_call({:get_metrics, name}, _from, state) do
    metrics =
      if name do
        case :ets.lookup(@metrics_table, name) do
          [{^name, m}] -> m
          [] -> %{}
        end
      else
        :ets.tab2list(@metrics_table)
        |> Enum.map(fn {n, m} -> {n, m} end)
        |> Enum.into(%{})
      end

    {:reply, {:ok, metrics}, state}
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      started_at: state.started_at,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second),
      circuit_count: state.circuit_count,
      open_count: state.open_count,
      half_open_count: state.half_open_count,
      closed_count: state.circuit_count - state.open_count - state.half_open_count,
      total_calls: state.total_calls,
      total_failures: state.total_failures,
      failure_rate: calculate_failure_rate(state),
      last_health_check: state.last_health_check,
      config: state.config
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call({:unregister_circuit, name}, _from, state) do
    case :ets.lookup(@circuits_table, name) do
      [{^name, _circuit}] ->
        :ets.delete(@circuits_table, name)
        :ets.delete(@metrics_table, name)
        new_state = %{state | circuit_count: max(0, state.circuit_count - 1)}
        {:reply, :ok, update_state_counts(new_state)}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_cast({:record_success, name}, state) do
    case :ets.lookup(@circuits_table, name) do
      [{^name, circuit}] ->
        updated_circuit = handle_success(circuit)
        :ets.insert(@circuits_table, {name, updated_circuit})
        update_metrics(name, :success)
        {:noreply, state}

      [] ->
        {:noreply, state}
    end
  end

  @impl GenServer
  def handle_cast({:record_failure, name}, state) do
    case :ets.lookup(@circuits_table, name) do
      [{^name, circuit}] ->
        updated_circuit = handle_failure(circuit)
        :ets.insert(@circuits_table, {name, updated_circuit})
        update_metrics(name, :failure)
        new_state = %{state | total_failures: state.total_failures + 1}
        {:noreply, update_state_counts(new_state)}

      [] ->
        {:noreply, state}
    end
  end

  @impl GenServer
  def handle_info(:health_check, state) do
    perform_health_check(state)
    schedule_health_check()
    {:noreply, %{state | last_health_check: DateTime.utc_now()}}
  end

  @impl GenServer
  def handle_info(:aggregate_metrics, state) do
    aggregate_all_metrics()
    schedule_metrics_aggregation()
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:auto_tune, state) do
    if state.config.enable_auto_tune do
      perform_auto_tuning()
    end

    schedule_tuning()
    {:noreply, state}
  end

  @impl GenServer
  def handle_info({:check_half_open, name}, state) do
    case :ets.lookup(@circuits_table, name) do
      [{^name, circuit}] when circuit.state == :open ->
        # Transition to half-open for testing
        updated_circuit = %{
          circuit
          | state: :half_open,
            success_count: 0,
            last_state_change: DateTime.utc_now()
        }

        :ets.insert(@circuits_table, {name, updated_circuit})

        Logger.info("[CircuitBreakerRegistry] Circuit #{name} transitioned to half-open")
        emit_state_change_telemetry(name, :open, :half_open)

        {:noreply, update_state_counts(state)}

      _ ->
        {:noreply, state}
    end
  end

  # ==========================================================================
  # Private Implementation
  # ==========================================================================

  defp create_ets_tables do
    for table <- [@circuits_table, @metrics_table] do
      case :ets.whereis(table) do
        :undefined ->
          :ets.new(table, [:set, :named_table, :public, read_concurrency: true])

        _ref ->
          :ok
      end
    end
  end

  defp create_circuit(name, config, defaults) do
    %{
      name: name,
      state: :closed,
      error_count: 0,
      success_count: 0,
      total_count: 0,
      last_failure_time: nil,
      last_state_change: DateTime.utc_now(),
      config: %{
        error_threshold: Keyword.get(config, :error_threshold, defaults.default_error_threshold),
        success_threshold:
          Keyword.get(config, :success_threshold, defaults.default_success_threshold),
        reset_timeout_ms: Keyword.get(config, :reset_timeout_ms, defaults.default_reset_timeout),
        volume_threshold:
          Keyword.get(config, :volume_threshold, defaults.default_volume_threshold),
        auto_tune: Keyword.get(config, :auto_tune, true)
      },
      metadata: Keyword.get(config, :metadata, %{})
    }
  end

  defp initial_metrics do
    %{
      calls: 0,
      successes: 0,
      failures: 0,
      open_transitions: 0,
      half_open_transitions: 0,
      close_transitions: 0,
      last_call: nil,
      created_at: DateTime.utc_now()
    }
  end

  defp execute_through_circuit(circuit, fun, state) do
    case circuit.state do
      :closed ->
        execute_and_record(circuit, fun, state)

      :open ->
        # Check if we should transition to half-open
        if should_attempt_reset?(circuit) do
          updated_circuit = %{
            circuit
            | state: :half_open,
              success_count: 0,
              last_state_change: DateTime.utc_now()
          }

          execute_and_record(updated_circuit, fun, state)
        else
          {{:error, :circuit_open}, circuit, state}
        end

      :half_open ->
        execute_and_record(circuit, fun, state)
    end
  end

  defp execute_and_record(circuit, fun, state) do
    try do
      result = fun.()
      updated_circuit = handle_success(circuit)
      new_state = %{state | total_calls: state.total_calls + 1}
      {{:ok, result}, updated_circuit, new_state}
    rescue
      e ->
        updated_circuit = handle_failure(circuit)

        new_state = %{
          state
          | total_calls: state.total_calls + 1,
            total_failures: state.total_failures + 1
        }

        {{:error, e}, updated_circuit, new_state}
    catch
      :exit, reason ->
        updated_circuit = handle_failure(circuit)

        new_state = %{
          state
          | total_calls: state.total_calls + 1,
            total_failures: state.total_failures + 1
        }

        {{:error, {:exit, reason}}, updated_circuit, new_state}
    end
  end

  defp handle_success(circuit) do
    updated = %{
      circuit
      | success_count: circuit.success_count + 1,
        total_count: circuit.total_count + 1
    }

    case circuit.state do
      :half_open ->
        if updated.success_count >= circuit.config.success_threshold do
          # Transition to closed
          Logger.info("[CircuitBreakerRegistry] Circuit #{circuit.name} closed after recovery")
          emit_state_change_telemetry(circuit.name, :half_open, :closed)

          %{
            updated
            | state: :closed,
              error_count: 0,
              last_state_change: DateTime.utc_now()
          }
        else
          updated
        end

      :closed ->
        # Reset error count on success (sliding window effect)
        if updated.error_count > 0 do
          %{updated | error_count: max(0, updated.error_count - 1)}
        else
          updated
        end

      _ ->
        updated
    end
  end

  defp handle_failure(circuit) do
    updated = %{
      circuit
      | error_count: circuit.error_count + 1,
        total_count: circuit.total_count + 1,
        last_failure_time: DateTime.utc_now()
    }

    case circuit.state do
      :closed ->
        if should_open_circuit?(updated) do
          # Transition to open
          Logger.warning(
            "[CircuitBreakerRegistry] Circuit #{circuit.name} opened due to failures"
          )

          emit_state_change_telemetry(circuit.name, :closed, :open)

          # Schedule half-open check
          schedule_half_open_check(circuit.name, circuit.config.reset_timeout_ms)

          %{
            updated
            | state: :open,
              last_state_change: DateTime.utc_now()
          }
        else
          updated
        end

      :half_open ->
        # Any failure in half-open goes back to open
        Logger.warning(
          "[CircuitBreakerRegistry] Circuit #{circuit.name} reopened after half-open failure"
        )

        emit_state_change_telemetry(circuit.name, :half_open, :open)

        # Schedule another half-open check
        schedule_half_open_check(circuit.name, circuit.config.reset_timeout_ms)

        %{
          updated
          | state: :open,
            success_count: 0,
            last_state_change: DateTime.utc_now()
        }

      :open ->
        updated
    end
  end

  defp should_open_circuit?(circuit) do
    circuit.error_count >= circuit.config.error_threshold and
      circuit.total_count >= circuit.config.volume_threshold
  end

  defp should_attempt_reset?(circuit) do
    case circuit.last_state_change do
      nil ->
        false

      last_change ->
        elapsed = DateTime.diff(DateTime.utc_now(), last_change, :millisecond)
        elapsed >= circuit.config.reset_timeout_ms
    end
  end

  defp schedule_half_open_check(name, timeout_ms) do
    Process.send_after(self(), {:check_half_open, name}, timeout_ms)
  end

  defp update_metrics(name, type) do
    case :ets.lookup(@metrics_table, name) do
      [{^name, metrics}] ->
        updated =
          case type do
            :success ->
              %{metrics | calls: metrics.calls + 1, successes: metrics.successes + 1}

            :failure ->
              %{metrics | calls: metrics.calls + 1, failures: metrics.failures + 1}
          end

        :ets.insert(@metrics_table, {name, %{updated | last_call: DateTime.utc_now()}})

      [] ->
        :ok
    end
  end

  defp update_state_counts(state) do
    circuits = :ets.tab2list(@circuits_table)

    open_count = Enum.count(circuits, fn {_n, c} -> c.state == :open end)
    half_open_count = Enum.count(circuits, fn {_n, c} -> c.state == :half_open end)

    %{state | open_count: open_count, half_open_count: half_open_count}
  end

  defp calculate_health_summary do
    circuits = :ets.tab2list(@circuits_table)
    total = length(circuits)

    if total == 0 do
      %{
        status: :healthy,
        total_circuits: 0,
        open_circuits: [],
        half_open_circuits: [],
        health_percentage: 100.0
      }
    else
      open_circuits =
        circuits
        |> Enum.filter(fn {_n, c} -> c.state == :open end)
        |> Enum.map(fn {n, c} -> %{name: n, since: c.last_state_change} end)

      half_open_circuits =
        circuits
        |> Enum.filter(fn {_n, c} -> c.state == :half_open end)
        |> Enum.map(fn {n, _c} -> n end)

      closed_count = total - length(open_circuits) - length(half_open_circuits)
      health_percentage = closed_count / total * 100

      status =
        cond do
          length(open_circuits) > total * 0.3 -> :critical
          open_circuits != [] -> :degraded
          half_open_circuits != [] -> :recovering
          true -> :healthy
        end

      %{
        status: status,
        total_circuits: total,
        open_circuits: open_circuits,
        half_open_circuits: half_open_circuits,
        closed_count: closed_count,
        health_percentage: Float.round(health_percentage, 1)
      }
    end
  end

  defp calculate_failure_rate(state) do
    if state.total_calls > 0 do
      Float.round(state.total_failures / state.total_calls * 100, 2)
    else
      0.0
    end
  end

  defp perform_health_check(_state) do
    circuits = :ets.tab2list(@circuits_table)

    # Check for circuits that should transition to half-open
    Enum.each(circuits, fn {name, circuit} ->
      if circuit.state == :open and should_attempt_reset?(circuit) do
        send(self(), {:check_half_open, name})
      end
    end)

    # Emit health telemetry
    summary = calculate_health_summary()

    :telemetry.execute(
      [:prismatic, :self_healing, :circuit_breaker, :health_check],
      %{
        total_circuits: summary.total_circuits,
        open_circuits: length(summary.open_circuits),
        half_open_circuits: length(summary.half_open_circuits),
        health_percentage: summary.health_percentage
      },
      %{status: summary.status}
    )
  end

  defp aggregate_all_metrics do
    # Aggregate metrics across all circuits
    all_metrics =
      :ets.tab2list(@metrics_table)
      |> Enum.map(fn {_name, m} -> m end)

    total_calls = Enum.sum(Enum.map(all_metrics, & &1.calls))
    total_failures = Enum.sum(Enum.map(all_metrics, & &1.failures))

    :telemetry.execute(
      [:prismatic, :self_healing, :circuit_breaker, :aggregate],
      %{
        total_calls: total_calls,
        total_failures: total_failures,
        failure_rate: if(total_calls > 0, do: total_failures / total_calls * 100, else: 0.0)
      },
      %{}
    )
  end

  defp perform_auto_tuning do
    circuits = :ets.tab2list(@circuits_table)

    Enum.each(circuits, fn {name, circuit} ->
      if circuit.config.auto_tune do
        tune_circuit(name, circuit)
      end
    end)
  end

  defp tune_circuit(name, circuit) do
    case :ets.lookup(@metrics_table, name) do
      [{^name, metrics}] when metrics.calls > 100 ->
        failure_rate = metrics.failures / max(metrics.calls, 1)

        # Adjust thresholds based on observed behavior
        new_config =
          cond do
            # High failure rate - be more aggressive
            failure_rate > 0.3 ->
              %{
                circuit.config
                | error_threshold: max(3, circuit.config.error_threshold - 1)
              }

            # Low failure rate - be more lenient
            failure_rate < 0.05 and circuit.config.error_threshold < 10 ->
              %{
                circuit.config
                | error_threshold: min(10, circuit.config.error_threshold + 1)
              }

            true ->
              circuit.config
          end

        if new_config != circuit.config do
          updated_circuit = %{circuit | config: new_config}
          :ets.insert(@circuits_table, {name, updated_circuit})
          Logger.debug("[CircuitBreakerRegistry] Auto-tuned circuit #{name}")
        end

      _ ->
        :ok
    end
  end

  defp emit_state_change_telemetry(name, from_state, to_state) do
    :telemetry.execute(
      [:prismatic, :self_healing, :circuit_breaker, :state_change],
      %{count: 1},
      %{
        circuit: name,
        from_state: from_state,
        to_state: to_state
      }
    )
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_check_interval)
  end

  defp schedule_metrics_aggregation do
    Process.send_after(self(), :aggregate_metrics, @metrics_aggregation_interval)
  end

  defp schedule_tuning do
    Process.send_after(self(), :auto_tune, @tuning_interval)
  end
end
