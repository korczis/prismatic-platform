defmodule Prismatic.Investigations.TaskCoordinator do
  @moduledoc """
  Coordinates between DAGExecutor and AgentTaskQueue systems.

  Handles task dispatch from DAG execution plans to agent task queues,
  manages task completion callbacks, and maintains execution state consistency.

  ## Features

  - **DAG-to-Queue Integration**: Dispatches ready DAG nodes to agent queues
  - **Agent Selection**: Determines appropriate agent type for each task
  - **Priority Mapping**: Maps DAG task urgency to queue priorities
  - **Completion Callbacks**: Updates DAG execution state on task completion
  - **Error Handling**: Propagates task failures back to DAG executor
  - **Load Balancing**: Distributes tasks across agent queues

  ## Usage

      # Initialize coordinator with execution state
      {:ok, coordinator} = TaskCoordinator.start_coordination(execution_state)

      # Dispatch ready nodes to queues
      :ok = TaskCoordinator.dispatch_ready_nodes(coordinator)

      # Handle task completion
      :ok = TaskCoordinator.handle_task_completion(
        coordinator,
        "node-123",
        {:ok, result}
      )

  ## Integration Flow

  1. DAGExecutor identifies ready nodes
  2. TaskCoordinator determines agent type for each node
  3. Tasks enqueued to appropriate AgentTaskQueue
  4. Agent processes task and returns result
  5. TaskCoordinator updates DAGExecutor state
  6. DAGExecutor identifies next ready nodes
  7. Repeat until execution complete

  ## Example

      alias Prismatic.Investigations.{DAGExecutor, TaskCoordinator}

      # Create execution plan
      {:ok, plan} = DAGExecutor.create_execution_plan(ir_case)
      state = DAGExecutor.init_execution_state(plan)

      # Start coordination
      {:ok, coordinator} = TaskCoordinator.start_coordination(state)

      # Main dispatch loop
      defp dispatch_loop(coordinator) do
        ready_nodes = TaskCoordinator.get_ready_nodes(coordinator)

        if ready_nodes != [] do
          :ok = TaskCoordinator.dispatch_nodes(coordinator, ready_nodes)
          Process.send_after(self(), :dispatch_tick, 1000)
        end

        # Handle completion via callbacks...
      end
  """

  require Logger

  alias Prismatic.Investigations.{AgentTaskQueue, DAGExecutor, QueueRegistry}

  @type coordinator :: %{
          execution_state: DAGExecutor.execution_state(),
          callbacks: map(),
          options: keyword()
        }

  @type dispatch_result :: %{
          dispatched: [DAGExecutor.node_id()],
          failed: [{DAGExecutor.node_id(), term()}]
        }

  ## Client API

  @doc """
  Start coordination for DAG execution.

  Initializes coordinator state and ensures QueueRegistry is running.

  ## Parameters

  - `execution_state` - DAGExecutor execution state
  - `opts` - Optional keyword list
    - `:callback` - Function called on task completion: (node_id, result) -> any()

  ## Examples

      {:ok, coordinator} = TaskCoordinator.start_coordination(execution_state)
      {:ok, coordinator} = TaskCoordinator.start_coordination(
        execution_state,
        callback: fn node_id, result -> handle_result(node_id, result) end
      )
  """
  @spec start_coordination(DAGExecutor.execution_state(), keyword()) :: {:ok, coordinator()}
  def start_coordination(execution_state, opts \\ []) do
    # Ensure QueueRegistry is running
    case Process.whereis(QueueRegistry) do
      nil ->
        {:ok, _pid} = QueueRegistry.start_link([])

      _pid ->
        :ok
    end

    coordinator = %{
      execution_state: execution_state,
      callbacks: %{},
      options: opts
    }

    {:ok, coordinator}
  end

  @doc """
  Get ready nodes from current execution state.

  Delegates to DAGExecutor.get_ready_nodes/1.

  ## Examples

      ready = TaskCoordinator.get_ready_nodes(coordinator)
      # => ["osint_collection_node", "domain_analysis_node"]
  """
  @spec get_ready_nodes(coordinator()) :: [DAGExecutor.node_id()]
  def get_ready_nodes(coordinator) do
    DAGExecutor.get_ready_nodes(coordinator.execution_state)
  end

  @doc """
  Dispatch ready nodes to agent task queues.

  For each ready node:
  1. Determine agent type from node metadata
  2. Build task from node specification
  3. Enqueue to appropriate agent queue
  4. Mark node as started in execution state

  ## Parameters

  - `coordinator` - Coordinator state
  - `ready_nodes` - List of node IDs ready for execution

  ## Examples

      ready_nodes = ["osint_collection", "email_analysis"]
      {:ok, result, updated_coordinator} = TaskCoordinator.dispatch_nodes(coordinator, ready_nodes)

      result.dispatched
      # => ["osint_collection", "email_analysis"]

  ## Returns

  - `{:ok, dispatch_result, updated_coordinator}`
  """
  @spec dispatch_nodes(coordinator(), [DAGExecutor.node_id()]) ::
          {:ok, dispatch_result(), coordinator()}
  def dispatch_nodes(coordinator, ready_nodes) do
    Logger.info("Dispatching #{length(ready_nodes)} ready nodes")

    {dispatched, failed, updated_state} =
      Enum.reduce(ready_nodes, {[], [], coordinator.execution_state}, fn node_id,
                                                                         {disp, fail, state} ->
        case dispatch_node(state, node_id) do
          {:ok, new_state} ->
            {[node_id | disp], fail, new_state}

          {:error, reason} ->
            Logger.error("Failed to dispatch node #{node_id}: #{inspect(reason)}")
            {disp, [{node_id, reason} | fail], state}
        end
      end)

    result = %{
      dispatched: Enum.reverse(dispatched),
      failed: Enum.reverse(failed)
    }

    updated_coordinator = %{coordinator | execution_state: updated_state}

    {:ok, result, updated_coordinator}
  end

  @doc """
  Handle task completion from agent.

  Updates DAG execution state based on task result (success or failure).

  ## Parameters

  - `coordinator` - Coordinator state
  - `node_id` - DAG node identifier
  - `result` - Task result: `{:ok, result}` or `{:error, reason}`

  ## Examples

      # Successful completion
      {:ok, updated_coordinator} = TaskCoordinator.handle_task_completion(
        coordinator,
        "osint_collection",
        {:ok, %{data: [...]}}
      )

      # Failed task
      {:ok, updated_coordinator} = TaskCoordinator.handle_task_completion(
        coordinator,
        "osint_collection",
        {:error, :timeout}
      )
  """
  @spec handle_task_completion(
          coordinator(),
          DAGExecutor.node_id(),
          {:ok, term()} | {:error, term()}
        ) ::
          {:ok, coordinator()}
  def handle_task_completion(coordinator, node_id, result) do
    updated_state =
      case result do
        {:ok, task_result} ->
          Logger.info("Task completed successfully: #{node_id}")
          DAGExecutor.mark_node_completed(coordinator.execution_state, node_id, task_result)

        {:error, reason} ->
          Logger.error("Task failed: #{node_id}, reason: #{inspect(reason)}")
          DAGExecutor.mark_node_failed(coordinator.execution_state, node_id, reason)
      end

    # Call user callback if provided
    if callback = Keyword.get(coordinator.options, :callback) do
      callback.(node_id, result)
    end

    # Mark task as completed/failed in queue
    agent_type = determine_agent_type_for_node(coordinator.execution_state, node_id)

    case result do
      {:ok, _} -> AgentTaskQueue.mark_completed(agent_type, node_id)
      {:error, _} -> AgentTaskQueue.mark_failed(agent_type, node_id)
    end

    updated_coordinator = %{coordinator | execution_state: updated_state}
    {:ok, updated_coordinator}
  end

  @doc """
  Check if execution is complete.

  ## Examples

      if TaskCoordinator.execution_complete?(coordinator) do
        IO.puts("Execution finished!")
      end
  """
  @spec execution_complete?(coordinator()) :: boolean()
  def execution_complete?(coordinator) do
    DAGExecutor.execution_complete?(coordinator.execution_state)
  end

  @doc """
  Get execution summary statistics.

  ## Examples

      summary = TaskCoordinator.execution_summary(coordinator)
      # => %{
      #   total: 5,
      #   completed: 3,
      #   running: 1,
      #   pending: 1,
      #   errors: 0,
      #   completion_pct: 60.0
      # }
  """
  @spec execution_summary(coordinator()) :: map()
  def execution_summary(coordinator) do
    DAGExecutor.execution_summary(coordinator.execution_state)
  end

  ## Private Functions

  defp dispatch_node(execution_state, node_id) do
    # Determine agent type
    agent_type = determine_agent_type_for_node(execution_state, node_id)

    # Build task from node metadata
    task = build_task_from_node(execution_state, node_id)

    # Determine priority
    priority = determine_priority(execution_state, node_id)

    # Get or create queue for agent
    {:ok, _pid} = QueueRegistry.get_queue(agent_type)

    # Enqueue task
    case AgentTaskQueue.enqueue(agent_type, task, node_id, priority: priority) do
      :ok ->
        # Mark node as started
        updated_state = DAGExecutor.mark_node_started(execution_state, node_id)
        {:ok, updated_state}

      {:error, _reason} = error ->
        error
    end
  end

  defp determine_agent_type_for_node(execution_state, node_id) do
    metadata = execution_state.plan.node_metadata[node_id]

    # Use 'op' field from node metadata to determine agent type
    # This maps DAG operation types to agent specialists
    case metadata.op do
      "osint_collection" -> "osint-engines-specialist"
      "email_intelligence" -> "email-intelligence-specialist"
      "domain_analysis" -> "domain-analysis-expert"
      "risk_analysis" -> "risk-intelligence-commander"
      "identity_verification" -> "identity-intelligence-commander"
      "czech_business_lookup" -> "czech-business-intelligence-specialist"
      "report_synthesis" -> "report-synthesis-specialist"
      # Default fallback
      _ -> "general-intelligence-specialist"
    end
  end

  defp build_task_from_node(execution_state, node_id) do
    metadata = execution_state.plan.node_metadata[node_id]

    # Gather dependencies' results (artifacts)
    dependencies = DAGExecutor.get_node_dependencies(execution_state.plan, node_id)

    dependency_results =
      dependencies
      |> Enum.map(fn dep_id ->
        {dep_id, Map.get(execution_state.results, dep_id)}
      end)
      |> Enum.reject(fn {_id, result} -> is_nil(result) end)
      |> Map.new()

    # Build task structure
    %{
      node_id: node_id,
      operation: metadata.op,
      params: metadata.params || %{},
      constraints: metadata.constraints || %{},
      tags: metadata.tags || [],
      dependency_results: dependency_results,
      metadata: metadata
    }
  end

  defp determine_priority(_execution_state, _node_id) do
    # Default priority mapping - could be enhanced with metadata
    # For now, all tasks are normal priority
    :normal
  end
end
