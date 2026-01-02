defmodule PVM.Scheduler.Adaptive do
  @moduledoc """
  Adaptive scheduler that uses cost estimation and runtime conditions
  to make intelligent scheduling decisions.

  PVM 3.0 Core Component - Phase 2

  ## Adaptive Features

  The adaptive scheduler goes beyond static scheduling by:
  - Using cost predictions from PVM.CostModel
  - Adapting to current system load and resource availability
  - Learning from historical execution patterns
  - Dynamic strategy selection based on goals

  ## Scheduling Strategies

  - `:cost_optimized` - Minimize total execution cost (financial + time)
  - `:time_optimized` - Minimize total execution time
  - `:balanced` - Balance cost and time with configurable weights
  - `:deadline_driven` - Meet deadline constraints first
  - `:resource_aware` - Adapt to current resource availability

  ## Example

      # Start adaptive scheduler
      {:ok, scheduler} = PVM.Scheduler.Adaptive.start_link([
        strategy: :cost_optimized,
        cost_weight: 0.7,
        time_weight: 0.3,
        adaptation_interval: 5000
      ])

      # Schedule with cost-awareness
      instruction = %PVM.Instruction{op: :http_fetch, ...}
      :ok = PVM.Scheduler.Adaptive.schedule(scheduler, instruction)

      # Scheduler automatically uses cost estimates to prioritize

  """

  use GenServer
  require Logger

  alias PVM.{CostModel, Instruction, Scheduler}
  alias PVM.CostModel.Estimate
  alias PVM.Scheduler.{CostBudget, StrategySelector}

  # ============================================================================
  # Types
  # ============================================================================

  @type strategy ::
    :cost_optimized
    | :time_optimized
    | :balanced
    | :deadline_driven
    | :resource_aware
    | :adaptive

  @type adaptation_config :: %{
    strategy: strategy(),
    cost_weight: float(),
    time_weight: float(),
    resource_weight: float(),
    deadline_weight: float(),
    adaptation_interval: pos_integer(),
    learning_enabled: boolean()
  }

  @type runtime_conditions :: %{
    system_load: float(),        # 0.0 - 1.0
    memory_usage: float(),       # 0.0 - 1.0
    cpu_usage: float(),          # 0.0 - 1.0
    network_latency: float(),    # milliseconds
    queue_depth: non_neg_integer(),
    active_workers: non_neg_integer()
  }

  @type scheduled_instruction :: %{
    instruction: Instruction.t(),
    estimated_cost: Estimate.t(),
    priority_score: float(),
    deadline: DateTime.t() | nil,
    scheduled_at: DateTime.t()
  }

  defmodule State do
    @moduledoc false

    defstruct [
      :adaptation_config,
      :current_strategy,
      :base_scheduler,
      :cost_queue,
      :runtime_conditions,
      :adaptation_timer,
      :stats,
      :learning_data,
      :strategy_history,
      :execution_history,
      :cost_budget
    ]

    @type t :: %__MODULE__{
      adaptation_config: PVM.Scheduler.Adaptive.adaptation_config(),
      current_strategy: PVM.Scheduler.Adaptive.strategy(),
      base_scheduler: pid() | nil,
      cost_queue: :queue.queue(),
      runtime_conditions: PVM.Scheduler.Adaptive.runtime_conditions(),
      adaptation_timer: reference() | nil,
      stats: map(),
      learning_data: list()
    }
  end

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the adaptive scheduler.

  ## Options

  - `:strategy` - Initial scheduling strategy (default: :balanced)
  - `:cost_weight` - Weight for cost optimization (default: 0.5)
  - `:time_weight` - Weight for time optimization (default: 0.5)
  - `:resource_weight` - Weight for resource efficiency (default: 0.3)
  - `:deadline_weight` - Weight for deadline adherence (default: 0.8)
  - `:adaptation_interval` - How often to re-evaluate strategy (default: 10000ms)
  - `:learning_enabled` - Enable learning from execution history (default: true)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> State.start_link(arg_1)
    result

    iex> State.start_link(arg_2)
    result

    iex> State.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    {name, opts} = Keyword.pop(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Schedules an instruction for execution with adaptive prioritization.

  The scheduler will:
  1. Estimate execution cost using PVM.CostModel
  2. Calculate priority based on current strategy
  3. Consider runtime conditions and deadlines
  4. Queue for optimal execution order
  """
  @spec schedule(GenServer.server(), Instruction.t(), keyword()) :: :ok | {:error, term()}
  @doc """
  Executes schedule.

    iex> State.schedule(arg_1, arg_1, arg_1)
    result

    iex> State.schedule(arg_2, arg_2, arg_2)
    result

    iex> State.schedule(arg_3, arg_3, arg_3)
    result
  """
  def schedule(scheduler, instruction, opts \\ []) do
    GenServer.call(scheduler, {:schedule, instruction, opts})
  end

  @doc """
  Gets the next instruction to execute based on current adaptive strategy.
  """
  @spec next(GenServer.server(), String.t()) :: {:ok, Instruction.t()} | {:error, :empty}
  @doc """
  Executes next.

    iex> State.next(arg_1, "id_1")
    result

    iex> State.next(arg_2, "id_2")
    result

    iex> State.next(arg_3, "id_3")
    result
  """
  def next(scheduler, worker_id) do
    GenServer.call(scheduler, {:next, worker_id})
  end

  @doc """
  Forces strategy adaptation based on current conditions.
  """
  @spec adapt_strategy(GenServer.server()) :: :ok
  @doc """
  Executes adapt strategy.

    iex> State.adapt_strategy(arg_1)
    result

    iex> State.adapt_strategy(arg_2)
    result

    iex> State.adapt_strategy(arg_3)
    result
  """
  def adapt_strategy(scheduler) do
    GenServer.cast(scheduler, :adapt_strategy)
  end

  @doc """
  Gets current runtime conditions and adaptation metrics.
  """
  @spec get_metrics(GenServer.server()) :: map()
  @doc """
  Gets metrics given scheduler.

    iex> State.get_metrics(arg_1)
    {:ok, result}

    iex> State.get_metrics(arg_2)
    {:ok, result}

    iex> State.get_metrics(arg_3)
    {:ok, result}
  """
  def get_metrics(scheduler) do
    GenServer.call(scheduler, :get_metrics)
  end

  @doc """
  Updates runtime conditions (called by system monitors).
  """
  @spec update_conditions(GenServer.server(), runtime_conditions()) :: :ok
  @doc """
  Updates conditions given scheduler and given conditions.

    iex> State.update_conditions(arg_1, arg_1)
    {:ok, updated}

    iex> State.update_conditions(arg_2, arg_2)
    {:ok, updated}

    iex> State.update_conditions(arg_3, arg_3)
    {:ok, updated}
  """
  def update_conditions(scheduler, conditions) do
    GenServer.cast(scheduler, {:update_conditions, conditions})
  end

  @doc """
  Sets a cost budget for the scheduler.

  Budget limits can include financial, compute, and time constraints.
  The scheduler will check instructions against the budget before scheduling.

  ## Options

  - `:financial_usd` - Maximum financial cost in USD
  - `:compute_units` - Maximum compute units
  - `:time_limit_ms` - Maximum execution time in milliseconds
  - `:priority_weight` - Weight multiplier for priority calculations

  ## Example

      :ok = Adaptive.set_budget(scheduler, %{financial_usd: 10.0, time_limit_ms: 60_000})

  """
  @spec set_budget(GenServer.server(), CostBudget.budget_config()) :: :ok | {:error, term()}
  @doc """
  Sets budget given scheduler and given budget config.

    iex> State.set_budget(arg_1, %{})
    result

    iex> State.set_budget(arg_2, %{})
    result

    iex> State.set_budget(arg_3, %{})
    result
  """
  def set_budget(scheduler, budget_config) do
    GenServer.call(scheduler, {:set_budget, budget_config})
  end

  @doc """
  Gets the current cost budget status.

  Returns detailed budget status including spent amounts, remaining percentages,
  and efficiency metrics.
  """
  @spec get_budget_status(GenServer.server()) :: {:ok, map()} | {:error, :no_budget}
  @doc """
  Gets budget status given scheduler.

    iex> State.get_budget_status(arg_1)
    {:ok, result}

    iex> State.get_budget_status(arg_2)
    {:ok, result}

    iex> State.get_budget_status(arg_3)
    {:ok, result}
  """
  def get_budget_status(scheduler) do
    GenServer.call(scheduler, :get_budget_status)
  end

  @doc """
  Clears the current cost budget.
  """
  @spec clear_budget(GenServer.server()) :: :ok
  @doc """
  Executes clear budget.

    iex> State.clear_budget(arg_1)
    result

    iex> State.clear_budget(arg_2)
    result

    iex> State.clear_budget(arg_3)
    result
  """
  def clear_budget(scheduler) do
    GenServer.call(scheduler, :clear_budget)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> State.init([])
    result

    iex> State.init([])
    result

    iex> State.init([])
    result
  """
  def init(opts) do
    config = build_adaptation_config(opts)

    # Start base scheduler for fallback without name (safer)
    {:ok, base_scheduler} = Scheduler.start_link(strategy: :priority_fair)

    # Schedule first adaptation
    adaptation_timer = schedule_adaptation(config.adaptation_interval)

    state = %State{
      adaptation_config: config,
      current_strategy: config.strategy,
      base_scheduler: base_scheduler,
      cost_queue: :queue.new(),
      runtime_conditions: default_runtime_conditions(),
      adaptation_timer: adaptation_timer,
      stats: %{
        instructions_scheduled: 0,
        instructions_executed: 0,
        adaptations_count: 0,
        average_cost_accuracy: 1.0,
        total_cost_usd: 0.0,
        total_time_ms: 0,
        last_execution_time: nil
      },
      learning_data: [],
      strategy_history: StrategySelector.new_history(),
      execution_history: :queue.new()
    }

    Logger.info("[PVM.Scheduler.Adaptive] Started with strategy: #{config.strategy}")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:schedule, instruction, opts}, _from, state) do
    case schedule_instruction(instruction, opts, state) do
      {:ok, new_state} ->
        {:reply, :ok, new_state}

      {:error, _reason} = error ->
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:next, worker_id}, _from, state) do
    case get_next_instruction(worker_id, state) do
      {:ok, instruction, new_state} ->
        {:reply, {:ok, instruction}, new_state}

      {:error, _reason} = error ->
        {:reply, error, state}
    end
  end

  @impl GenServer
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> State.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> State.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> State.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:get_metrics, _from, state) do
    metrics = %{
      current_strategy: state.current_strategy,
      queue_size: :queue.len(state.cost_queue),
      runtime_conditions: state.runtime_conditions,
      stats: state.stats,
      config: state.adaptation_config,
      budget_status: get_budget_status_internal(state)
    }

    {:reply, metrics, state}
  end

  @impl GenServer
  def handle_call({:set_budget, budget_config}, _from, state) do
    case CostBudget.new(budget_config) do
      {:ok, budget} ->
        Logger.info("[PVM.Scheduler.Adaptive] Budget set: #{inspect(budget_config)}")
        {:reply, :ok, %{state | cost_budget: budget}}

      {:error, _reason} = error ->
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call(:get_budget_status, _from, state) do
    case state.cost_budget do
      nil ->
        {:reply, {:error, :no_budget}, state}

      budget ->
        {:reply, {:ok, CostBudget.status(budget)}, state}
    end
  end

  @impl GenServer
  def handle_call(:clear_budget, _from, state) do
    Logger.info("[PVM.Scheduler.Adaptive] Budget cleared")
    {:reply, :ok, %{state | cost_budget: nil}}
  end

  @impl GenServer
  def handle_call(unknown_msg, _from, state) do
    Logger.warning("[PVM.Scheduler.Adaptive] Received unknown call: #{inspect(unknown_msg)}")
    {:reply, {:error, :unknown_call}, state}
  end

  @impl GenServer
  @spec handle_cast(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles cast given state.

    iex> State.handle_cast(:value, %{})
    result

    iex> State.handle_cast(:value, %{})
    result

    iex> State.handle_cast(:value, %{})
    result
  """
  def handle_cast(:adapt_strategy, state) do
    new_state = perform_adaptation(state)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_cast({:update_conditions, conditions}, state) do
    new_state = %{state | runtime_conditions: conditions}
    {:noreply, new_state}
  end

  @impl GenServer
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> State.handle_info(:value, %{})
    result

    iex> State.handle_info(:value, %{})
    result

    iex> State.handle_info(:value, %{})
    result
  """
  def handle_info(:perform_adaptation, state) do
    # Perform scheduled adaptation
    new_state = perform_adaptation(state)

    # Schedule next adaptation
    adaptation_timer = schedule_adaptation(state.adaptation_config.adaptation_interval)
    final_state = %{new_state | adaptation_timer: adaptation_timer}

    {:noreply, final_state}
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("[PVM.Scheduler.Adaptive] Unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp build_adaptation_config(opts) do
    %{
      strategy: Keyword.get(opts, :strategy, :balanced),
      cost_weight: Keyword.get(opts, :cost_weight, 0.5),
      time_weight: Keyword.get(opts, :time_weight, 0.5),
      resource_weight: Keyword.get(opts, :resource_weight, 0.3),
      deadline_weight: Keyword.get(opts, :deadline_weight, 0.8),
      adaptation_interval: Keyword.get(opts, :adaptation_interval, 10_000),
      learning_enabled: Keyword.get(opts, :learning_enabled, true)
    }
  end

  defp default_runtime_conditions do
    %{
      system_load: 0.5,
      memory_usage: 0.3,
      cpu_usage: 0.4,
      network_latency: 50.0,
      queue_depth: 0,
      active_workers: 4
    }
  end

  defp schedule_instruction(%Instruction{} = instruction, opts, state) do
    # Step 1: Estimate cost using PVM.CostModel
    estimated_cost = CostModel.estimate_instruction(instruction)

    # Step 2: Check budget constraints if budget is set
    case check_budget_constraints(state.cost_budget, estimated_cost) do
      :ok ->
        schedule_with_budget(instruction, estimated_cost, opts, state)

      {:ok, :approaching_limit} ->
        Logger.warning("[PVM.Scheduler.Adaptive] Approaching budget limit for #{instruction.id}")
        schedule_with_budget(instruction, estimated_cost, opts, state)

      {:error, reason} = error ->
        Logger.warning("[PVM.Scheduler.Adaptive] Budget exceeded for #{instruction.id}: #{reason}")
        error
    end
  end

  # Fallback for invalid instruction types
  defp schedule_instruction(invalid_instruction, _opts, _state) do
    Logger.warning("[PVM.Scheduler.Adaptive] Invalid instruction type: #{inspect(invalid_instruction)}")
    {:error, :invalid_instruction}
  end

  defp schedule_with_budget(instruction, estimated_cost, opts, state) do
    # Calculate priority score based on current strategy
    priority_score = calculate_priority_score(
      instruction,
      estimated_cost,
      state.current_strategy,
      state.adaptation_config,
      state.runtime_conditions,
      opts
    )

    # Apply budget-based priority modifier if budget exists
    final_priority = apply_budget_priority_modifier(priority_score, state.cost_budget, estimated_cost)

    # Create scheduled instruction
    deadline = Keyword.get(opts, :deadline)

    scheduled_instruction = %{
      instruction: instruction,
      estimated_cost: estimated_cost,
      priority_score: final_priority,
      deadline: deadline,
      scheduled_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Add to cost-aware queue
    new_queue = :queue.in(scheduled_instruction, state.cost_queue)

    # Update stats
    new_stats = %{
      state.stats
      | instructions_scheduled: state.stats.instructions_scheduled + 1
    }

    new_state = %{state | cost_queue: new_queue, stats: new_stats}

    Logger.debug("[PVM.Scheduler.Adaptive] Scheduled #{instruction.id} with priority #{Float.round(final_priority, 3)}")

    {:ok, new_state}
  end

  defp check_budget_constraints(nil, _estimated_cost), do: :ok
  defp check_budget_constraints(budget, estimated_cost) do
    case CostBudget.check_instruction(budget, estimated_cost) do
      {:ok, :within_budget} -> :ok
      {:ok, :approaching_limit} -> {:ok, :approaching_limit}
      {:error, _reason} = error -> error
    end
  end

  defp apply_budget_priority_modifier(priority, nil, _estimated_cost), do: priority
  defp apply_budget_priority_modifier(priority, budget, estimated_cost) do
    modifier = CostBudget.calculate_priority_modifier(budget, estimated_cost)
    priority * modifier
  end

  defp get_next_instruction(worker_id, state) do
    case :queue.out(state.cost_queue) do
      {{:value, scheduled_instruction}, new_queue} ->
        # Update state with queue change first
        state_with_queue = %{state | cost_queue: new_queue}

        # Record execution start for learning and update state
        final_state = if state.adaptation_config.learning_enabled do
          record_execution_start(scheduled_instruction, worker_id, state_with_queue)
        else
          state_with_queue
        end

        {:ok, scheduled_instruction.instruction, final_state}

      {:empty, _} ->
        # Fallback to base scheduler
        case Scheduler.next(state.base_scheduler, worker_id) do
          {:ok, instruction} ->
            {:ok, instruction, state}

          {:error, :empty} ->
            {:error, :empty}
        end
    end
  end

  defp calculate_priority_score(instruction, estimated_cost, strategy, config, conditions, opts) do
    base_score = case strategy do
      :cost_optimized ->
        # Lower cost = higher priority
        1.0 / max(estimated_cost.financial_usd + (estimated_cost.time_ms / 10000), 0.001)

      :time_optimized ->
        # Lower time = higher priority
        1.0 / max(estimated_cost.time_ms, 1)

      :balanced ->
        cost_component = (1.0 / max(estimated_cost.financial_usd + 0.001, 0.001)) * config.cost_weight
        time_component = (1.0 / max(estimated_cost.time_ms, 1)) * config.time_weight
        cost_component + time_component

      :deadline_driven ->
        case Keyword.get(opts, :deadline) do
          nil ->
            0.5  # Default priority for non-deadline instructions

          deadline ->
            now = DateTime.utc_now()
            time_until_deadline = DateTime.diff(deadline, now, :millisecond)

            if time_until_deadline <= 0 do
              1000.0  # Overdue - highest priority
            else
              # Higher priority as deadline approaches
              max_deadline = 24 * 60 * 60 * 1000  # 24 hours in ms
              urgency = (max_deadline - time_until_deadline) / max_deadline
              urgency * 10.0
            end
        end

      :resource_aware ->
        # Adapt to current system load
        load_factor = 1.0 - conditions.system_load
        memory_factor = 1.0 - conditions.memory_usage

        resource_efficiency = load_factor * memory_factor
        base_priority = 1.0 / max(estimated_cost.time_ms, 1)

        base_priority * resource_efficiency

      :adaptive ->
        # Use learned weights from historical performance
        calculate_adaptive_priority(instruction, estimated_cost, config, conditions)
    end

    # Apply deadline boost if present
    deadline_boost = case Keyword.get(opts, :deadline) do
      nil -> 1.0
      deadline ->
        now = DateTime.utc_now()
        time_until_deadline = DateTime.diff(deadline, now, :millisecond)

        if time_until_deadline <= 60_000 do  # 1 minute
          config.deadline_weight * 2.0
        else
          1.0
        end
    end

    # Apply confidence boost for high-confidence estimates
    confidence_boost = 1.0 + (estimated_cost.confidence - 0.5) * 0.2

    base_score * deadline_boost * confidence_boost
  end

  defp calculate_adaptive_priority(_instruction, estimated_cost, _config, _conditions) do
    # Placeholder for machine learning based priority calculation
    # In a full implementation, this would use historical data to learn optimal weights

    # For now, use a balanced approach
    cost_factor = 1.0 / max(estimated_cost.financial_usd + 0.001, 0.001)
    time_factor = 1.0 / max(estimated_cost.time_ms, 1)

    (cost_factor + time_factor) / 2.0
  end

  defp perform_adaptation(state) do
    # Analyze current performance metrics
    current_metrics = analyze_performance(state)

    # Use StrategySelector for intelligent strategy selection
    case StrategySelector.select_strategy(
      state.runtime_conditions,
      current_metrics,
      state.strategy_history
    ) do
      {:ok, selection} ->
        if selection.strategy != state.current_strategy and selection.expected_improvement > 0.05 do
          Logger.info("[PVM.Scheduler.Adaptive] Adapting strategy: #{state.current_strategy} -> #{selection.strategy} (reason: #{selection.reason}, confidence: #{Float.round(selection.confidence, 2)}, expected improvement: #{Float.round(selection.expected_improvement * 100, 1)}%)")

          # Update strategy history
          new_strategy_history = StrategySelector.record_strategy_change(
            selection.strategy,
            state.strategy_history
          )

          # Emit telemetry for strategy change
          emit_strategy_change_telemetry(
            state.current_strategy,
            selection.strategy,
            selection.reason,
            selection.confidence
          )

          new_stats = %{
            state.stats
            | adaptations_count: state.stats.adaptations_count + 1
          }

          %{state |
            current_strategy: selection.strategy,
            stats: new_stats,
            strategy_history: new_strategy_history
          }
        else
          # No change needed or improvement not significant
          state
        end
    end
  end

  defp analyze_performance(state) do
    # Calculate real performance metrics from execution history
    execution_entries = :queue.to_list(state.execution_history)

    average_latency_ms = if execution_entries != [] do
      total_latency = Enum.reduce(execution_entries, 0, fn entry, acc ->
        acc + Map.get(entry, :latency_ms, 0)
      end)
      total_latency / length(execution_entries)
    else
      50.0  # Default latency when no history
    end

    %{
      queue_efficiency: calculate_queue_efficiency(state),
      cost_accuracy: state.stats.average_cost_accuracy,
      throughput: calculate_throughput(state),
      resource_utilization: calculate_resource_utilization(state.runtime_conditions),
      average_latency_ms: average_latency_ms
    }
  end


  defp calculate_queue_efficiency(state) do
    # Calculate how well the queue is processing instructions
    queue_size = :queue.len(state.cost_queue)

    if queue_size == 0 do
      1.0
    else
      # Simplified efficiency metric
      max(0.0, 1.0 - (queue_size / 1000.0))
    end
  end

  defp calculate_throughput(state) do
    # Calculate instructions processed per second based on execution history
    case state.stats.last_execution_time do
      nil ->
        # No executions yet, use scheduled count as proxy
        max(state.stats.instructions_scheduled / 10.0, 0.1)

      last_time ->
        elapsed_seconds = DateTime.diff(DateTime.utc_now(), last_time, :millisecond) / 1000.0

        if elapsed_seconds > 0 do
          state.stats.instructions_executed / max(elapsed_seconds, 0.001)
        else
          state.stats.instructions_executed / 1.0
        end
    end
  end

  defp emit_strategy_change_telemetry(from_strategy, to_strategy, reason, confidence) do
    :telemetry.execute(
      [:pvm, :scheduler, :adaptive, :strategy_change],
      %{
        confidence: confidence,
        timestamp: System.system_time(:millisecond)
      },
      %{
        from_strategy: from_strategy,
        to_strategy: to_strategy,
        reason: reason
      }
    )
  end

  defp calculate_resource_utilization(conditions) do
    (conditions.system_load + conditions.memory_usage + conditions.cpu_usage) / 3.0
  end

  defp record_execution_start(scheduled_instruction, worker_id, state) do
    # Record execution start for learning and metrics tracking
    start_time = System.monotonic_time(:millisecond)

    execution_entry = %{
      instruction_id: scheduled_instruction.instruction.id,
      worker_id: worker_id,
      start_time: start_time,
      estimated_cost: scheduled_instruction.estimated_cost,
      priority_score: scheduled_instruction.priority_score,
      strategy_at_schedule: state.current_strategy,
      latency_ms: 0  # Will be updated on completion
    }

    # Add to execution history (bounded queue)
    new_history = bounded_queue_add(state.execution_history, execution_entry, 1000)

    # Update stats
    new_stats = %{
      state.stats |
      instructions_executed: state.stats.instructions_executed + 1,
      last_execution_time: DateTime.utc_now()
    }

    Logger.debug("[PVM.Scheduler.Adaptive] Started execution: #{scheduled_instruction.instruction.id} on worker #{worker_id}")

    %{state | execution_history: new_history, stats: new_stats}
  end

  defp bounded_queue_add(queue, item, max_size) do
    current_size = :queue.len(queue)

    new_queue = if current_size >= max_size do
      # Remove oldest entry before adding new one
      {_, trimmed_queue} = :queue.out(queue)
      :queue.in(item, trimmed_queue)
    else
      :queue.in(item, queue)
    end

    new_queue
  end

  defp schedule_adaptation(interval) do
    Process.send_after(self(), :perform_adaptation, interval)
  end

  defp get_budget_status_internal(%{cost_budget: nil}), do: nil
  defp get_budget_status_internal(%{cost_budget: budget}) do
    CostBudget.status(budget)
  end
end