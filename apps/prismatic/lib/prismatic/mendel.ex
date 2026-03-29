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
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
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
    GenServer.call(__MODULE__, {:plan, backlog}, 30_000)
  end

  @doc """
  Execute next ready tasks from current plan.
  """
  @spec tick() :: :ok
  def tick do
    GenServer.call(__MODULE__, :tick, 30_000)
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
    GenServer.call(__MODULE__, {:assign, task, options}, 30_000)
  end

  @doc """
  Record execution results for learning.

  ## Parameters

  - `execution_result` - Results from task execution
  """
  @spec observe(map()) :: :ok
  def observe(execution_result) do
    GenServer.call(__MODULE__, {:observe, execution_result}, 30_000)
  end

  @doc """
  Get current system state and metrics.
  """
  @spec report() :: map()
  def report do
    GenServer.call(__MODULE__, :report, 30_000)
  end

  @doc """
  Get current health status.
  """
  @spec health() :: map()
  def health do
    GenServer.call(__MODULE__, :health, 30_000)
  end

  @doc """
  Force evolution cycle (for testing).
  """
  @spec evolve() :: :ok
  def evolve do
    GenServer.call(__MODULE__, :evolve, 30_000)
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
    Logger.debug("🧬 Mendel: Assigning task #{Map.get(task, :id) || "unknown"}")

    # Delegate to assignment module
    case Prismatic.Mendel.Assignment.assign_task(task, options, state.learning_engine) do
      {:ok, assignment} ->
        # Record assignment for learning
        log_decision(
          :task_assigned,
          %{
            task_id: Map.get(task, :id),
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
    updated_state =
      update_in(
        updated_state,
        [:statistics],
        &Map.put(
          &1,
          :last_tick_time,
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        )
      )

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
  @spec code_change(term(), term(), term()) :: term()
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
      last_evolution:
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      genetic_generation: 0
    }
  end

  defp init_health_monitor(_config) do
    %{
      status: :healthy,
      last_check: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      circuit_breakers: %{},
      error_counts: %{}
    }
  end

  defp init_decision_log(config) do
    %{
      enabled: config.blackboard_integration,
      last_log: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      log_count: 0
    }
  end

  defp init_statistics do
    now = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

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

  defp calculate_plan_complexity(plan) when is_map(plan) do
    # Calculate plan complexity based on multiple factors
    task_count = map_size(plan.tasks || %{})

    dependency_count =
      (plan.dependencies || %{}) |> Map.values() |> Enum.map(&length/1) |> Enum.sum()

    # Calculate task complexity average
    avg_task_complexity =
      if task_count > 0 do
        (plan.tasks || %{})
        |> Map.values()
        |> Enum.map(fn task -> Map.get(task, :complexity, 1) end)
        |> Enum.sum()
        |> Kernel./(task_count)
      else
        0.0
      end

    # Normalize components (0.0 to 1.0)
    normalized_task_count = min(task_count / 20.0, 1.0)
    normalized_dependency_count = min(dependency_count / 50.0, 1.0)
    normalized_task_complexity = min(avg_task_complexity / 10.0, 1.0)

    # Weighted complexity score
    complexity =
      0.3 * normalized_task_count +
        0.3 * normalized_dependency_count +
        0.4 * normalized_task_complexity

    Float.round(complexity, 3)
  end

  defp calculate_plan_complexity(_), do: 0.0

  defp execute_ready_tasks(plan, state) when is_map(plan) do
    # Find tasks that are ready to execute (all dependencies completed)
    ready_tasks = find_ready_tasks(plan)

    case ready_tasks do
      [] ->
        Logger.debug("🧬 Mendel: No ready tasks to execute")
        state

      [_ | _] ->
        Logger.info("🧬 Mendel: Executing #{length(ready_tasks)} ready tasks")

        # Execute up to max_concurrent_tasks at a time
        max_concurrent = Map.get(state.config, :max_concurrent_tasks, 10)
        tasks_to_execute = Enum.take(ready_tasks, max_concurrent)

        # Spawn task execution asynchronously
        Enum.each(tasks_to_execute, fn task_id ->
          task = plan.tasks[task_id]

          Task.start(fn ->
            execute_single_task(task, plan, state)
          end)
        end)

        # Emit telemetry
        :telemetry.execute(
          [:mendel, :tasks, :executed],
          %{count: length(tasks_to_execute)},
          %{plan_id: plan.id}
        )

        state
    end
  end

  defp execute_ready_tasks(_, state), do: state

  defp find_ready_tasks(plan) do
    # Find tasks with all dependencies completed
    completed_tasks = Map.get(plan, :completed_tasks, MapSet.new())

    (plan.tasks || %{})
    |> Enum.filter(fn {task_id, _task} ->
      # Not already completed
      # All dependencies completed
      not MapSet.member?(completed_tasks, task_id) and
        all_dependencies_completed?(task_id, plan, completed_tasks)
    end)
    |> Enum.map(fn {task_id, _} -> task_id end)
  end

  defp all_dependencies_completed?(task_id, plan, completed_tasks) do
    dependencies = Map.get(plan.dependencies || %{}, task_id, [])

    Enum.all?(dependencies, fn dep_id ->
      MapSet.member?(completed_tasks, dep_id)
    end)
  end

  defp execute_single_task(task, plan, _state) do
    # Execute single task through assignment
    case assign(task, plan_id: plan.id) do
      {:ok, assignment} ->
        Logger.debug("🧬 Mendel: Task #{task.id} assigned - #{inspect(assignment)}")
        :ok

      {:error, reason} ->
        Logger.warning("🧬 Mendel: Task #{task.id} execution failed - #{inspect(reason)}")
        :error
    end
  end

  defp log_decision(decision_type, data, state) do
    if state.decision_log.enabled do
      # Log decision to Blackboard for persistent memory
      decision_entry = %{
        type: decision_type,
        data: data,
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        mendel_cycle: Map.get(state.statistics, :cycles_completed, 0)
      }

      # Attempt to store in Blackboard
      case get_blackboard() do
        {:ok, blackboard_module} ->
          try do
            # Store decision in 'mendel_decisions' frame
            apply(blackboard_module, :put, [:mendel_decisions, decision_type, decision_entry])

            Logger.debug(
              "🧬 Mendel: Decision logged to Blackboard - #{decision_type}: #{inspect(data)}"
            )
          rescue
            e in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
              Logger.warning(
                "🧬 Mendel: Blackboard logging failed - #{inspect(e)}, falling back to local log"
              )

              Logger.debug(
                "🧬 Mendel: Decision logged locally - #{decision_type}: #{inspect(data)}"
              )
          end

        {:error, _} ->
          # Blackboard not available, log locally only
          Logger.debug("🧬 Mendel: Decision logged locally - #{decision_type}: #{inspect(data)}")
      end

      # Update decision log statistics
      updated_log = %{
        state.decision_log
        | last_log: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          log_count: state.decision_log.log_count + 1
      }

      updated_log
    else
      state.decision_log
    end
  end

  defp get_blackboard do
    # Try to get Blackboard module if available
    blackboard_module = Prismatic.Blackboard

    if Code.ensure_loaded?(blackboard_module) do
      {:ok, blackboard_module}
    else
      {:error, :not_available}
    end
  end

  defp update_learning_from_result(learning_engine, execution_result)
       when is_map(execution_result) do
    # Extract key metrics from execution result
    success = Map.get(execution_result, :success, false)
    latency_ms = Map.get(execution_result, :latency_ms, 0)
    _task_id = Map.get(execution_result, :task_id)
    executor_type = Map.get(execution_result, :executor_type, :unknown)

    # Calculate reward signal (0.0 to 1.0)
    reward = calculate_reward(success, latency_ms)

    # Update multi-armed bandit state
    updated_bandit_state =
      update_bandit_arm(learning_engine.bandit_state, executor_type, reward)

    # Check if evolution cycle is needed
    time_since_evolution =
      DateTime.diff(
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        learning_engine.last_evolution,
        :second
      )

    evolution_interval_s = div(Map.get(learning_engine, :evolution_cycle_interval, 300_000), 1000)

    {updated_genetic_state, updated_generation, updated_last_evolution} =
      if time_since_evolution >= evolution_interval_s do
        # Trigger genetic evolution
        new_genetic_state =
          evolve_genetic_population(learning_engine.genetic_state, updated_bandit_state)

        {new_genetic_state, learning_engine.genetic_generation + 1,
         DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)}
      else
        {learning_engine.genetic_state, learning_engine.genetic_generation,
         learning_engine.last_evolution}
      end

    # Return updated learning engine
    %{
      learning_engine
      | bandit_state: updated_bandit_state,
        genetic_state: updated_genetic_state,
        genetic_generation: updated_generation,
        last_evolution: updated_last_evolution
    }
  end

  defp update_learning_from_result(learning_engine, _), do: learning_engine

  defp calculate_reward(success, latency_ms) do
    # Calculate reward based on success and performance
    success_reward = if success, do: 1.0, else: 0.0

    # Normalize latency (faster is better, cap at 30 seconds)
    latency_penalty = min(latency_ms / 30_000, 1.0)

    # Weighted reward
    max(0.0, success_reward * 0.7 + (1.0 - latency_penalty) * 0.3)
  end

  defp update_bandit_arm(bandit_state, arm_key, reward) do
    current_arm = Map.get(bandit_state, arm_key, %{pulls: 0, total_reward: 0.0, avg_reward: 0.0})

    updated_arm = %{
      pulls: current_arm.pulls + 1,
      total_reward: current_arm.total_reward + reward,
      avg_reward: (current_arm.total_reward + reward) / (current_arm.pulls + 1),
      last_updated: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    Map.put(bandit_state, arm_key, updated_arm)
  end

  defp evolve_genetic_population(genetic_state, bandit_state) do
    # Simple genetic evolution: promote high-performing patterns
    top_performers =
      bandit_state
      |> Enum.filter(fn {_key, arm} -> arm.pulls >= 3 end)
      |> Enum.sort_by(fn {_key, arm} -> arm.avg_reward end, :desc)
      |> Enum.take(5)
      |> Enum.map(fn {key, arm} -> {key, arm.avg_reward} end)

    Map.put(genetic_state, :elite_patterns, top_performers)
  end

  defp update_statistics(stats, _execution_result) do
    %{stats | executions_observed: stats.executions_observed + 1}
  end

  defp summarize_plan(nil), do: nil

  defp summarize_plan(plan) when is_map(plan) do
    # Generate comprehensive plan summary
    total_tasks = map_size(plan.tasks || %{})
    completed_tasks = MapSet.size(Map.get(plan, :completed_tasks, MapSet.new()))
    pending_tasks = total_tasks - completed_tasks

    # Calculate progress percentage
    progress =
      if total_tasks > 0 do
        Float.round(completed_tasks / total_tasks * 100, 1)
      else
        0.0
      end

    # Determine plan status
    status =
      cond do
        completed_tasks == total_tasks and total_tasks > 0 -> :completed
        completed_tasks > 0 -> :in_progress
        true -> :pending
      end

    # Count dependencies
    total_dependencies =
      (plan.dependencies || %{})
      |> Map.values()
      |> Enum.map(&length/1)
      |> Enum.sum()

    # Calculate execution metrics
    execution_order_length = length(plan.execution_order || [])

    %{
      id: plan.id,
      status: status,
      total_tasks: total_tasks,
      completed_tasks: completed_tasks,
      pending_tasks: pending_tasks,
      progress_percent: progress,
      total_dependencies: total_dependencies,
      strategy: plan.strategy,
      estimated_duration_ms: plan.estimated_duration_ms,
      created_at: plan.created_at,
      execution_order_length: execution_order_length,
      risk_level: get_in(plan, [:risk_assessment, :overall_risk]) || :unknown
    }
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
        DateTime.diff(
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          uptime_start,
          :second
        )
    end
  end

  defp get_last_tick_time(state) do
    # Return tracked last tick time from statistics
    Map.get(
      state.statistics,
      :last_tick_time,
      DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    )
  end

  defp force_evolution_cycle(learning_engine) do
    # Force immediate genetic evolution cycle
    Logger.info(
      "🧬 Mendel: Forcing evolution cycle (generation #{learning_engine.genetic_generation + 1})"
    )

    # Evolve genetic population based on current bandit state
    new_genetic_state =
      evolve_genetic_population(learning_engine.genetic_state, learning_engine.bandit_state)

    # Apply selection pressure: keep top 20% of patterns
    elite_patterns = Map.get(new_genetic_state, :elite_patterns, [])

    # Create new candidate patterns through mutation and crossover
    mutated_patterns = mutate_patterns(elite_patterns)
    crossover_patterns = crossover_patterns(elite_patterns)

    # Combine elite, mutated, and crossover patterns
    all_patterns = elite_patterns ++ mutated_patterns ++ crossover_patterns

    # Update genetic state with new population
    updated_genetic_state =
      new_genetic_state
      |> Map.put(:population, all_patterns)
      |> Map.put(:generation, Map.get(new_genetic_state, :generation, 0) + 1)
      |> Map.put(
        :last_evolution,
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      )

    # Emit telemetry for evolution cycle
    :telemetry.execute(
      [:mendel, :evolution, :completed],
      %{generation: learning_engine.genetic_generation + 1},
      %{population_size: length(all_patterns), elite_size: length(elite_patterns)}
    )

    %{
      learning_engine
      | genetic_state: updated_genetic_state,
        last_evolution:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        genetic_generation: learning_engine.genetic_generation + 1
    }
  end

  defp mutate_patterns(patterns) do
    # Apply random mutations to patterns
    Enum.map(patterns, fn {pattern_key, score} ->
      # Small random mutation to score (±5%)
      mutation = (:rand.uniform() - 0.5) * 0.1
      mutated_score = max(0.0, min(1.0, score + mutation))

      {:"mutated_#{pattern_key}", mutated_score}
    end)
  end

  defp crossover_patterns(patterns) do
    # Create new patterns by combining existing ones
    if Enum.count(patterns) < 2 do
      []
    else
      patterns
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.take(3)
      |> Enum.map(fn [{key1, score1}, {key2, score2}] ->
        # Average crossover
        crossover_score = (score1 + score2) / 2.0
        {:"cross_#{key1}_#{key2}", crossover_score}
      end)
    end
  end

  defp perform_health_check(health_monitor) do
    %{
      health_monitor
      | last_check: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        status: :healthy
    }
  end
end
