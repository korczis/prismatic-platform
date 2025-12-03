defmodule Prismatic.Societies.RepairSociety do
  @moduledoc """
  Society specialized in epistemic coherence repair tasks.

  This society manages a cluster of repair agents that handle coherence violations
  detected by the CoherenceLoop. It bridges task requests from RepairQueue through
  BlackboardBridge and executes repair workflows using specialized agents.

  ## Architecture

      RepairQueue → BlackboardBridge → RepairSociety → Repair Agents
                           ↓                ↓             ↓
                    Task Registration  Coordination   Execution
                           ↓                ↓             ↓
                    PubSub Events    State Management  Results

  ## Repair Agent Types

  - **Belief Reconciler**: Resolves conflicting beliefs
  - **Confidence Adjuster**: Recalibrates confidence levels
  - **Evidence Evaluator**: Re-evaluates supporting evidence
  - **Node Validator**: Validates epistemic node integrity

  ## Usage

      # Society automatically listens for repair tasks from BlackboardBridge
      {:ok, _pid} = RepairSociety.start_link([])

      # Tasks arrive as society_events via PubSub:
      {:task_started, %{task_id: "repair-task-1", society_type: :repair_society, ...}}

  ## Task Flow

  1. **Task Reception** - Listen for :task_started events
  2. **Agent Assignment** - Route to appropriate repair agent
  3. **Repair Execution** - Execute coherence repair strategy
  4. **Progress Updates** - Report progress via RepairQueue.update_ticket_status
  5. **Completion** - Post results via BlackboardBridge.post_task_completion
  """

  use GenServer
  require Logger

  alias Prismatic.Societies.{BlackboardBridge, RepairQueue}

  @repair_agent_types [
    :belief_reconciler,
    :confidence_adjuster,
    :evidence_evaluator,
    :node_validator
  ]

  # GenServer state
  defstruct [
    :active_tasks,
    :repair_agents,
    :task_metrics,
    :started_at
  ]

  ## Public API

  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec metadata() :: term()
  def metadata do
    GenServer.call(__MODULE__, :metadata, 30_000)
  end

  @spec health_check() :: term()
  def health_check do
    GenServer.call(__MODULE__, :health_check, 30_000)
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    Logger.info(
      "[RepairSociety] Initializing repair society with #{length(@repair_agent_types)} agent types"
    )

    # Subscribe to society events from BlackboardBridge
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "society_events")

    state = %__MODULE__{
      active_tasks: %{},
      repair_agents: initialize_repair_agents(),
      task_metrics: %{
        total_received: 0,
        total_completed: 0,
        total_failed: 0,
        average_duration_ms: 0
      },
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info(
      "[RepairSociety] Successfully initialized with #{map_size(state.repair_agents)} repair agents"
    )

    {:ok, state}
  end

  @impl true
  def handle_call(:metadata, _from, state) do
    metadata = %{
      name: "Epistemic Repair Society",
      description: "Specialized society for coherence violation repair and belief reconciliation",
      ops_category: :repair,
      capabilities: [
        "Belief conflict resolution",
        "Confidence calibration",
        "Evidence re-evaluation",
        "Node integrity validation",
        "Epistemic graph healing"
      ],
      agent_count: length(@repair_agent_types)
    }

    {:reply, metadata, state}
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    online_agents =
      Enum.count(state.repair_agents, fn {_type, agent} ->
        agent.status == :active
      end)

    health = %{
      status: determine_health_status(state),
      agents_online: online_agents,
      last_activity: DateTime.utc_now() |> DateTime.truncate(:second),
      metrics: %{
        active_tasks: map_size(state.active_tasks),
        total_received: state.task_metrics.total_received,
        total_completed: state.task_metrics.total_completed,
        success_rate: calculate_success_rate(state.task_metrics)
      }
    }

    {:reply, health, state}
  end

  @impl true
  def handle_call({:execute_task, task}, _from, state) do
    Logger.info(
      "[RepairSociety] Executing repair task: #{inspect(Map.take(task, [:task_id, :type, :priority]))}"
    )

    case validate_task(task) do
      {:ok, validated_task} ->
        result = execute_repair_workflow(validated_task, state)
        {:reply, result, state}

      {:error, reason} = error ->
        Logger.error("[RepairSociety] Task validation failed: #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl true
  @spec terminate(term(), term()) :: term()
  @impl true
  def terminate(_reason, state) do
    Logger.info("[RepairSociety] Shutting down repair society")

    # Complete any active tasks
    Enum.each(state.active_tasks, fn {task_id, _task} ->
      Logger.warning("[RepairSociety] Forcefully completing active task: #{task_id}")
      # Mark as failed due to shutdown
      update_task_status(task_id, :failed, "Society shutdown", state)
    end)

    :ok
  end

  ## GenServer Info Callbacks

  @impl true
  def handle_info({:task_started, event}, state) do
    # Filter for repair society tasks
    if event.society_type == :repair_society do
      Logger.info("[RepairSociety] Received repair task: #{event.task_id}")

      # Extract task from BlackboardBridge event
      task_data = Map.get(event, :task_data, %{})

      # Ensure we have the repair_ticket_id in the context
      context =
        Map.get(task_data, :context, %{})
        |> ensure_ticket_id_mapping()

      task =
        task_data
        |> Map.put(:task_id, event.task_id)
        |> Map.put(:context, context)

      case execute_repair_workflow(task, state) do
        {:ok, _result} ->
          updated_metrics = increment_metric(state.task_metrics, :total_received)
          {:noreply, %{state | task_metrics: updated_metrics}}

        {:error, reason} ->
          Logger.error(
            "[RepairSociety] Failed to execute task #{event.task_id}: #{inspect(reason)}"
          )

          updated_metrics =
            state.task_metrics
            |> increment_metric(:total_received)
            |> increment_metric(:total_failed)

          {:noreply, %{state | task_metrics: updated_metrics}}
      end
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info({:ticket_assigned, _event}, state) do
    # Ignore - these are handled by RepairQueue
    {:noreply, state}
  end

  @impl true
  def handle_info(message, state) do
    Logger.debug("[RepairSociety] Unhandled message: #{inspect(message)}")
    {:noreply, state}
  end

  ## Private Functions

  defp ensure_ticket_id_mapping(context) do
    # If repair_ticket_id is missing, try to infer from other fields
    case Map.get(context, :repair_ticket_id) do
      nil ->
        # Try to use violation_id as fallback
        case Map.get(context, :violation_id) do
          nil ->
            # Generate a placeholder - this should be fixed in RepairQueue
            Logger.warning(
              "[RepairSociety] Missing repair_ticket_id in context, using placeholder"
            )

            Map.put(context, :repair_ticket_id, "unknown-ticket-#{System.unique_integer()}")

          violation_id ->
            # Use violation_id as fallback
            Map.put(context, :repair_ticket_id, violation_id)
        end

      _ticket_id ->
        # repair_ticket_id already present
        context
    end
  end

  defp initialize_repair_agents do
    @repair_agent_types
    |> Enum.map(fn type ->
      {type,
       %{
         status: :active,
         specialization: type,
         tasks_completed: 0,
         last_activity: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    end)
    |> Enum.into(%{})
  end

  defp validate_task(task) do
    required_fields = [:task_id, :type, :priority]

    case Enum.all?(required_fields, &Map.has_key?(task, &1)) do
      true ->
        if task.type == :coherence_repair do
          {:ok, task}
        else
          {:error, {:unsupported_task_type, task.type}}
        end

      false ->
        missing = Enum.filter(required_fields, &(!Map.has_key?(task, &1)))
        {:error, {:missing_fields, missing}}
    end
  end

  defp execute_repair_workflow(task, state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Step 1: Register task as active
      updated_state = register_active_task(task, state)

      # Step 2: Update ticket status to in_progress
      update_task_status(task.task_id, :in_progress, "Starting repair workflow", updated_state)

      # Step 3: Determine repair strategy
      repair_strategy = determine_repair_strategy(task)

      # Step 4: Select appropriate repair agent
      agent_type = select_repair_agent(repair_strategy)

      Logger.info(
        "[RepairSociety] Task #{task.task_id} assigned to #{agent_type} for #{repair_strategy}"
      )

      # Step 5: Execute repair logic
      repair_result = execute_repair_strategy(task, agent_type, repair_strategy)

      # Step 6: Calculate duration and quality
      duration_ms = System.monotonic_time(:millisecond) - start_time
      quality_score = calculate_repair_quality(repair_result)

      # Step 7: Complete task
      complete_task(task.task_id, repair_result, duration_ms, quality_score, updated_state)

      {:ok,
       %{
         task_id: task.task_id,
         result: repair_result,
         duration_ms: duration_ms,
         quality_score: quality_score,
         agent_type: agent_type
       }}
    rescue
      error ->
        Logger.error(
          "[RepairSociety] Repair workflow failed for task #{task.task_id}: #{inspect(error)}"
        )

        # Mark task as failed
        update_task_status(
          task.task_id,
          :failed,
          "Repair execution error: #{inspect(error)}",
          state
        )

        {:error, {:repair_execution_failed, error}}
    end
  end

  defp determine_repair_strategy(task) do
    context = Map.get(task, :context, %{})
    evidence = Map.get(context, :evidence, %{})

    cond do
      Map.has_key?(evidence, :confidence_mismatch) ->
        :confidence_reconciliation

      Map.has_key?(evidence, :belief_conflict) ->
        :belief_resolution

      Map.has_key?(evidence, :evidence_contradiction) ->
        :evidence_evaluation

      Map.get(context, :nodes_involved, []) |> length() > 1 ->
        :multi_node_validation

      true ->
        :general_repair
    end
  end

  defp select_repair_agent(repair_strategy) do
    case repair_strategy do
      :confidence_reconciliation -> :confidence_adjuster
      :belief_resolution -> :belief_reconciler
      :evidence_evaluation -> :evidence_evaluator
      :multi_node_validation -> :node_validator
      # Default
      :general_repair -> :belief_reconciler
    end
  end

  defp execute_repair_strategy(task, agent_type, strategy) do
    Logger.debug(
      "[RepairSociety] Executing #{strategy} with #{agent_type} for task #{task.task_id}"
    )

    # Simulate repair execution (Future: implement actual repair logic)
    context = Map.get(task, :context, %{})

    # Basic repair simulation based on strategy
    case strategy do
      :confidence_reconciliation ->
        %{
          strategy: strategy,
          action: "Recalibrated confidence levels",
          nodes_affected: Map.get(context, :nodes_involved, []),
          # Reduce overconfidence
          confidence_adjustment: -0.1,
          resolution: "Confidence levels normalized"
        }

      :belief_resolution ->
        %{
          strategy: strategy,
          action: "Resolved conflicting beliefs",
          nodes_affected: Map.get(context, :nodes_involved, []),
          beliefs_reconciled: length(Map.get(context, :nodes_involved, [])),
          resolution: "Belief conflicts resolved through evidence prioritization"
        }

      :evidence_evaluation ->
        %{
          strategy: strategy,
          action: "Re-evaluated supporting evidence",
          evidence_items_reviewed: map_size(Map.get(context, :evidence, %{})),
          evidence_strength_update: 0.8,
          resolution: "Evidence weights updated based on credibility"
        }

      :multi_node_validation ->
        %{
          strategy: strategy,
          action: "Validated node integrity",
          nodes_validated: length(Map.get(context, :nodes_involved, [])),
          integrity_score: 0.9,
          resolution: "All nodes validated and synchronized"
        }

      :general_repair ->
        %{
          strategy: strategy,
          action: "Applied general coherence repair",
          repairs_applied: 1,
          resolution: "General coherence violations addressed"
        }
    end
  end

  defp calculate_repair_quality(repair_result) do
    # Calculate quality score based on repair effectiveness
    base_quality = 0.7

    # Strategy-specific quality indicator
    strategy_quality =
      case Map.get(repair_result, :strategy) do
        :confidence_reconciliation -> 0.1
        :belief_resolution -> 0.15
        :evidence_evaluation -> 0.1
        :multi_node_validation -> 0.2
        _ -> 0.05
      end

    # Node count factor
    node_count = length(Map.get(repair_result, :nodes_affected, []))
    node_quality = min(node_count * 0.05, 0.15)

    # Resolution quality indicator
    resolution_quality =
      if String.contains?(Map.get(repair_result, :resolution, ""), [
           "resolved",
           "normalized",
           "validated"
         ]) do
        0.1
      else
        0.0
      end

    adjustments = [strategy_quality, node_quality, resolution_quality]

    (base_quality + Enum.sum(adjustments))
    # Cap at 1.0
    |> min(1.0)
    # Floor at 0.0
    |> max(0.0)
  end

  defp register_active_task(task, state) do
    active_tasks =
      Map.put(state.active_tasks, task.task_id, %{
        task: task,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        status: :in_progress
      })

    %{state | active_tasks: active_tasks}
  end

  defp update_task_status(task_id, new_status, notes, state) do
    # Find ticket_id from active task
    case Map.get(state.active_tasks, task_id) do
      %{task: task} ->
        # Extract ticket_id from task context
        ticket_id = get_in(task, [:context, :repair_ticket_id])

        if ticket_id do
          # Update ticket status in RepairQueue
          :ok = RepairQueue.update_ticket_status(ticket_id, new_status, notes)

          Logger.debug(
            "[RepairSociety] Updated ticket #{ticket_id} status: #{new_status} for task #{task_id}"
          )
        else
          Logger.warning("[RepairSociety] No ticket_id found for task #{task_id}")
        end

      nil ->
        Logger.warning("[RepairSociety] Task #{task_id} not found in active tasks")
    end
  end

  defp complete_task(task_id, repair_result, duration_ms, quality_score, state) do
    # Step 1: Update ticket to completed
    resolution_notes = Map.get(repair_result, :resolution, "Repair completed")
    update_task_status(task_id, :completed, resolution_notes, state)

    # Step 2: Post completion to BlackboardBridge
    result_data = %{
      status: :completed,
      repair_result: repair_result,
      quality_score: quality_score,
      summary: resolution_notes
    }

    BlackboardBridge.post_task_completion(
      task_id,
      :repair_society,
      result_data,
      duration_ms
    )

    # Step 3: Remove from active tasks
    updated_active_tasks = Map.delete(state.active_tasks, task_id)

    # Step 4: Update metrics
    updated_metrics =
      state.task_metrics
      |> increment_metric(:total_completed)
      |> update_average_duration(duration_ms)

    Logger.info(
      "[RepairSociety] Task #{task_id} completed in #{duration_ms}ms (quality: #{Float.round(quality_score, 2)})"
    )

    %{state | active_tasks: updated_active_tasks, task_metrics: updated_metrics}
  end

  defp determine_health_status(state) do
    active_count = map_size(state.active_tasks)
    agent_count = map_size(state.repair_agents)

    cond do
      # Overloaded
      active_count > agent_count * 2 -> :degraded
      state.task_metrics.total_failed > state.task_metrics.total_completed -> :degraded
      true -> :healthy
    end
  end

  defp calculate_success_rate(metrics) do
    total = metrics.total_completed + metrics.total_failed

    if total > 0 do
      metrics.total_completed / total
    else
      0.0
    end
  end

  defp increment_metric(metrics, field) do
    Map.update!(metrics, field, &(&1 + 1))
  end

  defp update_average_duration(metrics, new_duration_ms) do
    total_completed = metrics.total_completed
    current_avg = metrics.average_duration_ms

    new_avg =
      if total_completed == 0 do
        new_duration_ms
      else
        (current_avg * total_completed + new_duration_ms) / (total_completed + 1)
      end

    Map.put(metrics, :average_duration_ms, new_avg)
  end
end
