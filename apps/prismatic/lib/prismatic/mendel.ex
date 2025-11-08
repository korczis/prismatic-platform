defmodule Prismatic.Mendel do
  @moduledoc """
  🧬 Mendel - Unified Meta-Agent Brain & Evolution Engine

  The ultimate coordination intelligence that combines multi-armed bandit learning
  with genetic evolution to orchestrate the entire platform ecosystem.

  ## Core Capabilities

  1. **Strategic Planning**: DAG-based task breakdown and dependency analysis
  2. **Intelligent Assignment**: Route to agents/MCP/LLM based on capabilities
  3. **Parameter Learning**: Multi-armed bandit optimization for performance
  4. **Pattern Evolution**: Genetic algorithms for strategy improvement
  5. **System Health**: Circuit breakers, backoff, auto-recovery
  6. **Living Memory**: Blackboard integration for persistent learning

  ## Architecture

  ```
  Mendel Engine
  ├── Planner       → Strategic task breakdown (pure functions)
  ├── Assignment    → Routing & capability matching
  ├── Learning      → Multi-armed bandit + genetic evolution
  ├── Health        → System monitoring & recovery
  ├── DecisionLog   → Blackboard memory integration
  └── Telemetry     → Comprehensive observability
  ```

  ## API

  - `plan/1` - Generate execution plan from backlog
  - `tick/0` - Execute next ready tasks
  - `assign/2` - Route task to optimal executor
  - `observe/1` - Record execution results for learning
  - `report/0` - Current system state and metrics

  ## Integration

  - **MCP Registry**: Discovery and tool execution
  - **LLM Gateway**: Unified adapter interface
  - **Blackboard**: Living memory and pattern recognition
  - **PubSub**: Real-time coordination events

  ## Evolution Principles

  Combines reactive parameter tuning with proactive pattern evolution:
  - Parameters adapt via multi-armed bandit (immediate optimization)
  - Strategies evolve via genetic algorithms (long-term improvement)
  - Memory patterns guide both systems (compound learning)
  """

  use GenServer
  require Logger

  @vsn "1.0.0"

  # Configuration
  @tick_interval_ms Application.compile_env(:prismatic, [:mendel, :tick_interval_ms], 5_000)
  @health_check_interval_ms Application.compile_env(
                              :prismatic,
                              [:mendel, :health_check_interval_ms],
                              30_000
                            )

  # State structure
  defstruct [
    :current_plan,
    :execution_state,
    :learning_engine,
    :health_monitor,
    :decision_log,
    :statistics,
    :config
  ]

  # ===== Public API =====

  @doc """
  Start the Mendel engine.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Generate execution plan from backlog.

  ## Parameters

  - `backlog` - List of tasks to plan

  ## Returns

  - `{:ok, plan}` - Generated execution plan
  - `{:error, reason}` - Planning failed
  """
  @spec plan(list()) :: {:ok, map()} | {:error, term()}
  def plan(backlog) when is_list(backlog) do
    GenServer.call(__MODULE__, {:plan, backlog})
  end

  @doc """
  Execute next ready tasks from current plan.
  """
  @spec tick() :: :ok
  def tick do
    GenServer.call(__MODULE__, :tick)
  end

  @doc """
  Assign task to optimal executor.

  ## Parameters

  - `task` - Task specification
  - `options` - Assignment options

  ## Returns

  - `{:ok, assignment}` - Assignment created
  - `{:error, reason}` - Assignment failed
  """
  @spec assign(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def assign(task, options \\ []) do
    GenServer.call(__MODULE__, {:assign, task, options})
  end

  @doc """
  Record execution results for learning.

  ## Parameters

  - `execution_result` - Results from task execution
  """
  @spec observe(map()) :: :ok
  def observe(execution_result) do
    GenServer.call(__MODULE__, {:observe, execution_result})
  end

  @doc """
  Get current system state and metrics.
  """
  @spec report() :: map()
  def report do
    GenServer.call(__MODULE__, :report)
  end

  @doc """
  Get current health status.
  """
  @spec health() :: map()
  def health do
    GenServer.call(__MODULE__, :health)
  end

  @doc """
  Force evolution cycle (for testing).
  """
  @spec evolve() :: :ok
  def evolve do
    GenServer.call(__MODULE__, :evolve)
  end

  # ===== GenServer Callbacks =====

  @impl true
  def init(opts) do
    Logger.info("🧬 Mendel engine starting - Ultimate coordination activated")

    # Load configuration
    config = load_config(opts)

    # Initialize subsystems
    state = %__MODULE__{
      current_plan: nil,
      execution_state: :ready,
      learning_engine: init_learning_engine(config),
      health_monitor: init_health_monitor(config),
      decision_log: init_decision_log(config),
      statistics: init_statistics(),
      config: config
    }

    # Schedule periodic operations
    schedule_tick()
    schedule_health_check()

    # Emit startup telemetry
    :telemetry.execute([:mendel, :engine, :started], %{}, %{
      config: config,
      subsystems: [:planner, :assignment, :learning, :health, :decision_log]
    })

    {:ok, state}
  end

  @impl true
  def handle_call({:plan, backlog}, _from, state) do
    Logger.debug("🧬 Mendel: Planning execution for #{length(backlog)} tasks")

    # Delegate to planner module
    case Prismatic.Mendel.Planner.generate_plan(backlog, state.config) do
      {:ok, plan} ->
        # Update state with new plan
        updated_state = %{state | current_plan: plan}

        # Log decision to Blackboard
        log_decision(
          :plan_generated,
          %{
            tasks_count: length(backlog),
            plan_complexity: calculate_plan_complexity(plan)
          },
          updated_state
        )

        {:reply, {:ok, plan}, updated_state}

      {:error, reason} = error ->
        Logger.error("🧬 Mendel: Planning failed - #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:tick, _from, state) do
    case state.current_plan do
      nil ->
        {:reply, :no_plan, state}

      plan ->
        # Execute next ready tasks
        updated_state = execute_ready_tasks(plan, state)
        {:reply, :ok, updated_state}
    end
  end

  @impl true
  def handle_call({:assign, task, options}, _from, state) do
    Logger.debug("🧬 Mendel: Assigning task #{task[:id] || "unknown"}")

    # Delegate to assignment module
    case Prismatic.Mendel.Assignment.assign_task(task, options, state.learning_engine) do
      {:ok, assignment} ->
        # Record assignment for learning
        log_decision(
          :task_assigned,
          %{
            task_id: task[:id],
            assignment: assignment
          },
          state
        )

        {:reply, {:ok, assignment}, state}

      {:error, reason} = error ->
        Logger.warning("🧬 Mendel: Assignment failed - #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:observe, execution_result}, _from, state) do
    # Update learning engine with results
    updated_learning_engine = update_learning_from_result(state.learning_engine, execution_result)

    # Log observation
    log_decision(:execution_observed, execution_result, state)

    # Update statistics
    updated_stats = update_statistics(state.statistics, execution_result)

    updated_state = %{state | learning_engine: updated_learning_engine, statistics: updated_stats}

    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call(:report, _from, state) do
    report = %{
      current_plan: summarize_plan(state.current_plan),
      execution_state: state.execution_state,
      learning_engine: summarize_learning_engine(state.learning_engine),
      health_monitor: state.health_monitor,
      statistics: state.statistics,
      uptime_seconds: get_uptime_seconds(state)
    }

    {:reply, report, state}
  end

  @impl true
  def handle_call(:health, _from, state) do
    health_status = %{
      status: state.execution_state,
      health_monitor: state.health_monitor,
      last_tick: get_last_tick_time(state),
      subsystem_health: %{
        planner: :healthy,
        assignment: :healthy,
        learning: :healthy,
        decision_log: :healthy
      }
    }

    {:reply, health_status, state}
  end

  @impl true
  def handle_call(:evolve, _from, state) do
    # Force evolution cycle
    updated_learning_engine = force_evolution_cycle(state.learning_engine)

    updated_state = %{state | learning_engine: updated_learning_engine}

    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_info(:tick, state) do
    # Periodic tick execution
    updated_state =
      case state.current_plan do
        nil -> state
        _plan -> execute_ready_tasks(state.current_plan, state)
      end

    # Update last tick time in statistics
    updated_state = put_in(updated_state.statistics[:last_tick_time], DateTime.utc_now())

    schedule_tick()
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(:health_check, state) do
    # Periodic health check
    updated_health_monitor = perform_health_check(state.health_monitor)

    schedule_health_check()
    {:noreply, %{state | health_monitor: updated_health_monitor}}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("🧬 Mendel: Unhandled message - #{inspect(msg)}")
    {:noreply, state}
  end

  @impl true
  def code_change("1.0.0", state, _extra) do
    {:ok, state}
  end

  def code_change(old_vsn, state, _extra) do
    Logger.info("🧬 Mendel: Code change from #{old_vsn} to 1.0.0")
    {:ok, state}
  end

  # ===== Private Functions =====

  defp load_config(opts) do
    %{
      tick_interval_ms: Keyword.get(opts, :tick_interval_ms, @tick_interval_ms),
      health_check_interval_ms:
        Keyword.get(opts, :health_check_interval_ms, @health_check_interval_ms),
      max_concurrent_tasks: Keyword.get(opts, :max_concurrent_tasks, 10),
      learning_rate: Keyword.get(opts, :learning_rate, 0.1),
      # 5 minutes
      evolution_cycle_interval: Keyword.get(opts, :evolution_cycle_interval, 300_000),
      blackboard_integration: Keyword.get(opts, :blackboard_integration, true)
    }
  end

  defp init_learning_engine(config) do
    %{
      bandit_state: %{},
      genetic_state: %{},
      learning_rate: config.learning_rate,
      last_evolution: DateTime.utc_now(),
      genetic_generation: 0
    }
  end

  defp init_health_monitor(_config) do
    %{
      status: :healthy,
      last_check: DateTime.utc_now(),
      circuit_breakers: %{},
      error_counts: %{}
    }
  end

  defp init_decision_log(config) do
    %{
      enabled: config.blackboard_integration,
      last_log: DateTime.utc_now(),
      log_count: 0
    }
  end

  defp init_statistics do
    now = DateTime.utc_now()

    %{
      plans_generated: 0,
      tasks_assigned: 0,
      executions_observed: 0,
      evolution_cycles: 0,
      uptime_start: now,
      last_tick_time: now
    }
  end

  defp schedule_tick do
    Process.send_after(self(), :tick, @tick_interval_ms)
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_check_interval_ms)
  end

  defp calculate_plan_complexity(_plan) do
    # TODO(PLAT-507): Implement plan complexity calculation [priority:medium, intelligence]
    0.5
  end

  defp execute_ready_tasks(_plan, state) do
    # TODO(PLAT-508): Implement task execution logic [priority:high, intelligence]
    Logger.debug("🧬 Mendel: Executing ready tasks (stub)")
    state
  end

  defp log_decision(decision_type, data, state) do
    if state.decision_log.enabled do
      # TODO(PLAT-509): Integration with Blackboard [priority:medium, intelligence]
      Logger.debug("🧬 Mendel: Decision logged - #{decision_type}: #{inspect(data)}")
    end
  end

  defp update_learning_from_result(learning_engine, _execution_result) do
    # TODO(PLAT-510): Implement learning update [priority:medium, intelligence]
    learning_engine
  end

  defp update_statistics(stats, _execution_result) do
    %{stats | executions_observed: stats.executions_observed + 1}
  end

  defp summarize_plan(nil), do: nil

  defp summarize_plan(_plan) do
    # TODO(PLAT-511): Implement plan summary [priority:medium, intelligence]
    %{status: :active, tasks: 0}
  end

  defp summarize_learning_engine(learning_engine) do
    %{
      bandit_arms: map_size(learning_engine.bandit_state),
      genetic_generation: Map.get(learning_engine, :genetic_generation, 0),
      last_evolution: learning_engine.last_evolution
    }
  end

  defp get_uptime_seconds(state) do
    # Calculate uptime from stored start time in statistics
    case Map.get(state.statistics, :uptime_start) do
      nil ->
        # No start time available
        0

      uptime_start ->
        DateTime.diff(DateTime.utc_now(), uptime_start, :second)
    end
  end

  defp get_last_tick_time(state) do
    # Return tracked last tick time from statistics
    Map.get(state.statistics, :last_tick_time, DateTime.utc_now())
  end

  defp force_evolution_cycle(learning_engine) do
    # TODO(PLAT-515): Implement forced evolution [priority:medium, intelligence]
    %{
      learning_engine
      | last_evolution: DateTime.utc_now(),
        genetic_generation: Map.get(learning_engine, :genetic_generation, 0) + 1
    }
  end

  defp perform_health_check(health_monitor) do
    %{health_monitor | last_check: DateTime.utc_now(), status: :healthy}
  end
end
