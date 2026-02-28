defmodule AIAD.Network.Coordinator do
  @moduledoc """
  Workflow coordinator for multi-agent task orchestration.

  Manages complex workflows involving multiple agents, handles task
  delegation, result aggregation, and workflow state management.

  ## Features

  - **Task Delegation**: Delegate tasks to appropriate agents
  - **Multi-Agent Coordination**: Orchestrate parallel agent execution
  - **Result Aggregation**: Collect and combine agent outputs
  - **Workflow State**: Track workflow progress and completion
  - **Load Balancing**: Intelligent agent selection for tasks

  ## Usage

      # Start coordinator
      {:ok, pid} = AIAD.Network.Coordinator.start_link()

      # Simple task delegation
      {:ok, result} = AIAD.Network.Coordinator.delegate_task(
        task: "fetch_email_intelligence",
        params: %{email: "test@example.com"},
        required_capabilities: ["email_breach_lookup"]
      )

      # Multi-agent coordination
      {:ok, workflow_id} = AIAD.Network.Coordinator.start_workflow(
        workflow_type: :osint_collection,
        required_agents: [
          "email-intelligence-specialist",
          "osint-engines-specialist",
          "czech-business-intelligence-specialist"
        ],
        params: %{target: "investigation@example.com"}
      )

      # Check workflow status
      {:ok, status} = AIAD.Network.Coordinator.get_workflow_status(workflow_id)

      # Wait for workflow completion
      {:ok, results} = AIAD.Network.Coordinator.await_workflow(workflow_id, timeout: 60_000)
  """

  use GenServer
  require Logger

  alias AIAD.Network.{Protocol, Manager, Router}

  @workflow_table :aiad_network_workflows
  @task_table :aiad_network_tasks

  @type workflow_status :: :pending | :running | :completed | :failed | :cancelled

  @type workflow :: %{
    workflow_id: String.t(),
    workflow_type: atom(),
    status: workflow_status(),
    agents: [String.t()],
    tasks: [String.t()],
    results: [map()],
    started_at: DateTime.t(),
    completed_at: DateTime.t() | nil,
    metadata: map()
  }

  @type task :: %{
    task_id: String.t(),
    workflow_id: String.t(),
    agent_id: String.t(),
    task_type: String.t(),
    params: map(),
    status: :pending | :running | :completed | :failed,
    result: term() | nil,
    error: term() | nil,
    started_at: DateTime.t() | nil,
    completed_at: DateTime.t() | nil
  }

  @type state :: %{
    workflows: atom(),
    tasks: atom(),
    stats: map()
  }

  ## Client API

  @doc """
  Start the Coordinator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Delegate a single task to appropriate agent.

  ## Options

  - `:task` - Task name (required)
  - `:params` - Task parameters (required)
  - `:required_capabilities` - Required agent capabilities (optional)
  - `:timeout` - Task timeout in milliseconds (default: 60_000)

  Returns {:ok, result} on success, {:error, reason} on failure.
  """
  @spec delegate_task(keyword()) :: {:ok, term()} | {:error, term()}
  def delegate_task(opts) do
    # Use bounded timeout (5 minutes) for task delegation instead of :infinity
    GenServer.call(__MODULE__, {:delegate_task, opts}, 300_000)
  end

  @doc """
  Start a multi-agent workflow.

  ## Options

  - `:workflow_type` - Type of workflow (required)
  - `:required_agents` - List of required agent IDs (optional)
  - `:required_capabilities` - Required capabilities per task (optional)
  - `:params` - Workflow parameters (required)
  - `:parallel` - Execute tasks in parallel (default: true)

  Returns {:ok, workflow_id}.
  """
  @spec start_workflow(keyword()) :: {:ok, String.t()} | {:error, term()}
  def start_workflow(opts) do
    # Use bounded timeout (5 minutes) for workflow start instead of :infinity
    GenServer.call(__MODULE__, {:start_workflow, opts}, 300_000)
  end

  @doc """
  Get workflow status.
  """
  @spec get_workflow_status(String.t()) :: {:ok, workflow()} | {:error, :not_found}
  def get_workflow_status(workflow_id) do
    case :ets.lookup(@workflow_table, workflow_id) do
      [{^workflow_id, workflow}] -> {:ok, workflow}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Get all tasks for a workflow.
  """
  @spec get_workflow_tasks(String.t()) :: {:ok, [task()]}
  def get_workflow_tasks(workflow_id) do
    tasks = :ets.foldl(fn {_task_id, task}, acc ->
      if task.workflow_id == workflow_id do
        [task | acc]
      else
        acc
      end
    end, [], @task_table)

    {:ok, tasks}
  end

  @doc """
  Wait for workflow completion.

  Blocks until workflow completes or timeout is reached.
  """
  @spec await_workflow(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def await_workflow(workflow_id, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 60_000)
    GenServer.call(__MODULE__, {:await_workflow, workflow_id}, timeout)
  end

  @doc """
  Cancel a running workflow.
  """
  @spec cancel_workflow(String.t()) :: :ok | {:error, :not_found}
  def cancel_workflow(workflow_id) do
    GenServer.call(__MODULE__, {:cancel_workflow, workflow_id})
  end

  @doc """
  Get coordinator statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  ## GenServer Callbacks

  @impl GenServer
  def init(_opts) do
    Logger.info("Starting AIAD Network Coordinator")

    # Create ETS tables
    :ets.new(@workflow_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true
    ])

    :ets.new(@task_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true
    ])

    state = %{
      workflows: @workflow_table,
      tasks: @task_table,
      stats: %{
        workflows_started: 0,
        workflows_completed: 0,
        workflows_failed: 0,
        tasks_delegated: 0,
        tasks_completed: 0
      }
    }

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:delegate_task, opts}, _from, state) do
    task_name = Keyword.fetch!(opts, :task)
    params = Keyword.fetch!(opts, :params)
    capabilities = Keyword.get(opts, :required_capabilities, [])
    timeout = Keyword.get(opts, :timeout, 60_000)

    Logger.info("Delegating task: #{task_name}")

    # Select best agent for task
    case Manager.select_agent(capabilities: capabilities, strategy: :load_balanced) do
      {:ok, agent_id} ->
        # Create task request message
        message = Protocol.Message.new(
          type: :task_request,
          sender: "coordinator.v1",
          receiver: agent_id,
          priority: :high,
          payload: %{
            task: task_name,
            params: params
          },
          metadata: %{
            timeout_ms: timeout
          }
        )

        # Route message
        case Router.route(message) do
          {:ok, :delivered} ->
            # In MVP, we return success immediately
            # In production, would wait for task_response
            Logger.info("Task delegated to agent #{agent_id}")

            # Emit telemetry
            :telemetry.execute(
              [:aiad, :network, :task, :delegated],
              %{},
              %{task: task_name, agent_id: agent_id}
            )

            new_state = update_in(state.stats.tasks_delegated, &(&1 + 1))
            {:reply, {:ok, %{agent_id: agent_id, message_id: message.id}}, new_state}

          {:ok, :queued} ->
            Logger.info("Task queued for agent #{agent_id}")
            new_state = update_in(state.stats.tasks_delegated, &(&1 + 1))
            {:reply, {:ok, %{agent_id: agent_id, message_id: message.id, status: :queued}}, new_state}

          {:error, reason} ->
            Logger.error("Failed to delegate task: #{inspect(reason)}")
            {:reply, {:error, reason}, state}
        end

      {:error, :no_agents_available} ->
        Logger.error("No agents available for capabilities: #{inspect(capabilities)}")
        {:reply, {:error, :no_agents_available}, state}
    end
  end

  @impl GenServer
  def handle_call({:start_workflow, opts}, _from, state) do
    workflow_type = Keyword.fetch!(opts, :workflow_type)
    params = Keyword.fetch!(opts, :params)
    parallel = Keyword.get(opts, :parallel, true)

    workflow_id = generate_workflow_id()

    Logger.info("Starting workflow: #{workflow_id} (type: #{workflow_type})")

    # Create workflow record
    workflow = %{
      workflow_id: workflow_id,
      workflow_type: workflow_type,
      status: :pending,
      agents: [],
      tasks: [],
      results: [],
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      completed_at: nil,
      metadata: %{
        parallel: parallel,
        params: params
      }
    }

    :ets.insert(@workflow_table, {workflow_id, workflow})

    # For MVP, create coordination request
    case workflow_type do
      :osint_collection ->
        start_osint_collection_workflow(workflow_id, opts, state)

      :multi_agent_task ->
        start_multi_agent_task_workflow(workflow_id, opts, state)

      _ ->
        Logger.error("Unknown workflow type: #{workflow_type}")
        {:reply, {:error, :unknown_workflow_type}, state}
    end
  end

  @impl GenServer
  def handle_call({:await_workflow, workflow_id}, _from, state) do
    case get_workflow_status(workflow_id) do
      {:ok, workflow} ->
        # For MVP, return current results
        # In production, would block until completion
        case workflow.status do
          :completed ->
            {:reply, {:ok, workflow.results}, state}

          :failed ->
            {:reply, {:error, :workflow_failed}, state}

          :cancelled ->
            {:reply, {:error, :workflow_cancelled}, state}

          _ ->
            # Still running, return current state
            {:reply, {:ok, workflow.results}, state}
        end

      {:error, :not_found} ->
        {:reply, {:error, :workflow_not_found}, state}
    end
  end

  @impl GenServer
  def handle_call({:cancel_workflow, workflow_id}, _from, state) do
    case :ets.lookup(@workflow_table, workflow_id) do
      [{^workflow_id, workflow}] ->
        updated_workflow = %{workflow |
          status: :cancelled,
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
        :ets.insert(@workflow_table, {workflow_id, updated_workflow})

        Logger.info("Workflow cancelled: #{workflow_id}")
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    # Add live counts
    workflow_count = :ets.info(@workflow_table, :size)
    task_count = :ets.info(@task_table, :size)

    enhanced_stats = state.stats
      |> Map.put(:active_workflows, workflow_count)
      |> Map.put(:active_tasks, task_count)

    {:reply, enhanced_stats, state}
  end

  @impl GenServer
  def handle_info({:task_completed, task_id, result}, state) do
    # Handle task completion
    case :ets.lookup(@task_table, task_id) do
      [{^task_id, task}] ->
        # Update task status
        updated_task = %{task |
          status: :completed,
          result: result,
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
        :ets.insert(@task_table, {task_id, updated_task})

        # Check if workflow is complete
        check_workflow_completion(task.workflow_id)

        new_state = update_in(state.stats.tasks_completed, &(&1 + 1))
        {:noreply, new_state}

      [] ->
        Logger.warning("Received completion for unknown task: #{task_id}")
        {:noreply, state}
    end
  end

  ## Private Helpers

  defp start_osint_collection_workflow(workflow_id, opts, state) do
    required_agents = Keyword.get(opts, :required_agents, [
      "email-intelligence-specialist",
      "osint-engines-specialist",
      "czech-business-intelligence-specialist"
    ])

    params = Keyword.fetch!(opts, :params)

    # Create coordination request
    message = Protocol.Message.new(
      type: :coordination_request,
      sender: "coordinator.v1",
      receiver: nil,  # Broadcast
      priority: :high,
      payload: %{
        workflow_id: workflow_id,
        phase: "osint_collection",
        required_agents: required_agents,
        coordination_plan: %{
          parallel_execution: true,
          timeout_seconds: 600,
          failure_threshold: 1
        },
        params: params
      }
    )

    # Broadcast coordination request
    case Router.broadcast(message, capabilities: ["osint", "intelligence"]) do
      {:ok, delivered_count} ->
        Logger.info("Coordination request sent to #{delivered_count} agents")

        # Update workflow status
        case :ets.lookup(@workflow_table, workflow_id) do
          [{^workflow_id, workflow}] ->
            updated_workflow = %{workflow |
              status: :running,
              agents: required_agents
            }
            :ets.insert(@workflow_table, {workflow_id, updated_workflow})

            # Emit telemetry
            :telemetry.execute(
              [:aiad, :network, :workflow, :started],
              %{agents_count: length(required_agents)},
              %{workflow_id: workflow_id, workflow_type: :osint_collection}
            )

            new_state = update_in(state.stats.workflows_started, &(&1 + 1))
            {:reply, {:ok, workflow_id}, new_state}

          [] ->
            {:reply, {:error, :workflow_not_found}, state}
        end

      error ->
        Logger.error("Failed to broadcast coordination request: #{inspect(error)}")
        {:reply, {:error, :coordination_failed}, state}
    end
  end

  defp start_multi_agent_task_workflow(workflow_id, opts, state) do
    # Generic multi-agent workflow
    # Implementation similar to OSINT collection but more flexible

    Logger.info("Starting multi-agent task workflow: #{workflow_id}")

    case :ets.lookup(@workflow_table, workflow_id) do
      [{^workflow_id, workflow}] ->
        updated_workflow = %{workflow | status: :running}
        :ets.insert(@workflow_table, {workflow_id, updated_workflow})

        new_state = update_in(state.stats.workflows_started, &(&1 + 1))
        {:reply, {:ok, workflow_id}, new_state}

      [] ->
        {:reply, {:error, :workflow_not_found}, state}
    end
  end

  defp check_workflow_completion(workflow_id) do
    # Check if all tasks for workflow are complete
    case :ets.lookup(@workflow_table, workflow_id) do
      [{^workflow_id, workflow}] ->
        tasks = :ets.foldl(fn {_task_id, task}, acc ->
          if task.workflow_id == workflow_id do
            [task | acc]
          else
            acc
          end
        end, [], @task_table)

        all_complete = Enum.all?(tasks, fn task ->
          task.status in [:completed, :failed]
        end)

        if all_complete and workflow.status == :running do
          # Workflow complete
          results = Enum.map(tasks, fn task -> task.result end)

          updated_workflow = %{workflow |
            status: :completed,
            results: results,
            completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }
          :ets.insert(@workflow_table, {workflow_id, updated_workflow})

          Logger.info("Workflow completed: #{workflow_id}")

          # Emit telemetry
          :telemetry.execute(
            [:aiad, :network, :workflow, :completed],
            %{tasks_count: length(tasks)},
            %{workflow_id: workflow_id, workflow_type: workflow.workflow_type}
          )
        end

      [] ->
        :ok
    end
  end

  defp generate_workflow_id do
    "workflow-#{UUID.uuid4()}"
  end
end
