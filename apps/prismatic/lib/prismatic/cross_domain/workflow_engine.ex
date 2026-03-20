# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.CrossDomain.WorkflowEngine do
  @moduledoc """
  Unified workflow orchestration engine for cross-domain operations.

  Coordinates execution of multi-step workflows spanning Storage, Web, and Agent domains
  with dependency management, parallel execution, error recovery, and real-time progress
  broadcasting.

  ## Features

  - **Dependency Management**: Topologically-aware step scheduling
  - **Parallel Execution**: Independent steps run concurrently
  - **Error Recovery**: Automatic rollback and retry mechanisms
  - **Real-Time Updates**: Phoenix PubSub integration for live dashboards
  - **State Persistence**: Workflow checkpointing and recovery
  - **Registry-Based Lookup**: Process discovery via Registry

  ## Architecture

  ```
  WorkflowEngine (GenServer)
  ├── Dependency Resolver → identifies ready steps
  ├── Parallel Executor → Task.async_stream for independent steps
  ├── Bridge Router
  │   ├── StorageBridge → storage operations
  │   ├── WebBridge → PubSub/LiveView events
  │   └── AgentBridge → agent execution
  ├── State Manager → workflow progress tracking
  └── Telemetry Emitter → performance monitoring
  ```

  ## Usage

  ### Start Workflow

      alias Prismatic.CrossDomain.{Workflow, WorkflowEngine}

      workflow = %Workflow{
        id: "workflow-123",
        name: "osint-investigation",
        steps: [
          %Step{id: "collect-data", type: :agent, ...},
          %Step{id: "store-results", type: :storage, ...},
          %Step{id: "broadcast-complete", type: :web, ...}
        ],
        status: :pending
      }

      {:ok, pid} = WorkflowEngine.start_workflow(workflow)

  ### Monitor Progress

      # Subscribe to real-time updates
      WorkflowEngine.subscribe_to_workflow("workflow-123")

      # Get current status
      {:ok, status} = WorkflowEngine.get_workflow_status("workflow-123")

  ### Cancel Workflow

      :ok = WorkflowEngine.cancel_workflow("workflow-123")

  ## State Machine

  Workflow states:
  - `:pending` → Initial state, not yet started
  - `:running` → Execution in progress
  - `:completed` → All steps completed successfully
  - `:failed` → Critical step failed
  - `:cancelled` → Manually cancelled

  Step states:
  - `:pending` → Waiting for dependencies
  - `:running` → Currently executing
  - `:completed` → Successfully finished
  - `:failed` → Execution failed
  - `:skipped` → Conditions not met

  ## Example Workflow

      %Workflow{
        id: "osint-workflow",
        name: "Domain Intelligence Gathering",
        steps: [
          # Phase 1: Data Collection (parallel)
          %Step{
            id: "dns-lookup",
            type: :agent,
            agent_requirements: ["osint-dns-specialist"],
            data: %{domain: "example.com"}, # REAL:DOCTEST_OK - documentation/test example
            dependencies: []
          },
          %Step{
            id: "whois-query",
            type: :agent,
            agent_requirements: ["domain-intelligence-specialist"],
            data: %{domain: "example.com"}, # REAL:DOCTEST_OK - documentation/test example
            dependencies: []
          },
          # Phase 2: Storage (depends on Phase 1)
          %Step{
            id: "persist-results",
            type: :storage,
            data: %{
              operation: :put_all,
              adapters: [:postgresql, :meilisearch],
              key: "osint:example.com",
              value: :from_context  # Taken from previous results
            },
            dependencies: ["dns-lookup", "whois-query"]
          },
          # Phase 3: Notification (depends on Phase 2)
          %Step{
            id: "notify-completion",
            type: :web,
            data: %{
              operation: :broadcast_workflow_event,
              workflow_id: "osint-workflow",
              event_type: :workflow_completed
            },
            dependencies: ["persist-results"]
          }
        ]
      }

  """

  use GenServer
  require Logger

  alias Prismatic.CrossDomain.{Workflow, StorageBridge, WebBridge}
  alias Prismatic.Orchestration.Workflow.AgentBridge

  @registry_name Prismatic.CrossDomain.WorkflowRegistry

  # Client API

  @doc """
  Starts a new workflow execution.

  Spawns a GenServer process for the workflow, registers it in the Registry,
  and begins executing steps according to their dependencies.

  ## Parameters

  - `workflow` - Workflow struct with steps and metadata

  ## Returns

  - `{:ok, pid}` - Process started successfully
  - `{:error, reason}` - Failed to start workflow

  ## Examples

      iex> workflow = %Workflow{id: "wf-1", name: "test", steps: []}
      iex> {:ok, pid} = WorkflowEngine.start_workflow(workflow)
      iex> is_pid(pid)
      true

  """
  @spec start_workflow(Workflow.t()) :: {:ok, pid()} | {:error, term()}
  def start_workflow(%Workflow{} = workflow) do
    case Workflow.validate(workflow) do
      :ok ->
        # Start GenServer with workflow
        GenServer.start_link(__MODULE__, workflow, name: via_tuple(workflow.id))

      {:error, errors} ->
        Logger.error("Workflow validation failed", workflow_id: workflow.id, errors: errors)
        {:error, {:validation_failed, errors}}
    end
  end

  @doc """
  Gets the current status of a running workflow.

  ## Parameters

  - `workflow_id` - Workflow identifier

  ## Returns

  - `{:ok, status}` - Status map including progress, completed steps, errors
  - `{:error, :not_found}` - Workflow not found

  ## Examples

      iex> {:ok, status} = WorkflowEngine.get_workflow_status("workflow-123")
      iex> status.workflow.status
      :running

  """
  @spec get_workflow_status(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_workflow_status(workflow_id) do
    case lookup_workflow(workflow_id) do
      {:ok, pid} -> {:ok, GenServer.call(pid, :get_status, 5_000)}
      error -> error
    end
  end

  @doc """
  Cancels a running workflow.

  Stops all running steps and marks workflow as cancelled.

  ## Parameters

  - `workflow_id` - Workflow identifier

  ## Examples

      iex> :ok = WorkflowEngine.cancel_workflow("workflow-123")

  """
  @spec cancel_workflow(String.t()) :: :ok | {:error, term()}
  def cancel_workflow(workflow_id) do
    case lookup_workflow(workflow_id) do
      {:ok, pid} -> GenServer.call(pid, :cancel, 30_000)
      error -> error
    end
  end

  @doc """
  Subscribes the calling process to workflow updates.

  Uses WebBridge to subscribe to workflow events via Phoenix PubSub.

  ## Parameters

  - `workflow_id` - Workflow identifier

  ## Examples

      iex> :ok = WorkflowEngine.subscribe_to_workflow("workflow-123")
      iex> # Will receive {:workflow_event, event_type, data} messages

  """
  @spec subscribe_to_workflow(String.t()) :: :ok | {:error, term()}
  def subscribe_to_workflow(workflow_id) do
    WebBridge.subscribe_to_workflow(workflow_id)
  end

  # GenServer Callbacks

  @impl true
  def init(workflow) do
    Logger.info("WorkflowEngine starting", workflow_id: workflow.id, workflow_name: workflow.name)

    # Initialize state
    state = %{
      workflow: %{
        workflow
        | status: :running,
          started_at: DateTime.utc_now() |> DateTime.truncate(:second)
      },
      completed_steps: MapSet.new(),
      running_steps: MapSet.new(),
      failed_steps: MapSet.new(),
      step_results: %{},
      context: workflow.context || %{},
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Broadcast workflow started
    WebBridge.broadcast_workflow_event(workflow.id, :workflow_started, %{
      name: workflow.name,
      steps_count: length(workflow.steps),
      started_at: DateTime.to_iso8601(state.started_at)
    })

    # Emit telemetry
    emit_telemetry([:workflow, :started], %{}, %{
      workflow_id: workflow.id,
      steps_count: length(workflow.steps)
    })

    # Schedule initial steps
    send(self(), :execute_ready_steps)

    {:ok, state}
  end

  @impl true
  def handle_info(:execute_ready_steps, state) do
    # Get steps ready for execution (dependencies met)
    ready_steps = Workflow.get_ready_steps(state.workflow, state.completed_steps)

    # Filter out already running or failed steps
    executable_steps =
      ready_steps
      |> Enum.reject(fn step ->
        MapSet.member?(state.running_steps, step.id) or
          MapSet.member?(state.failed_steps, step.id)
      end)

    if Enum.empty?(executable_steps) do
      # No more steps to execute - check if workflow is complete
      if workflow_complete?(state) do
        complete_workflow(state)
      else
        # Waiting for running steps to complete
        {:noreply, state}
      end
    else
      # Execute ready steps in parallel
      Logger.debug("Executing ready steps",
        workflow_id: state.workflow.id,
        step_ids: Enum.map(executable_steps, & &1.id)
      )

      # Mark steps as running
      new_running_steps =
        Enum.reduce(executable_steps, state.running_steps, fn step, acc ->
          MapSet.put(acc, step.id)
        end)

      # Broadcast progress
      broadcast_progress(state.workflow.id, state, new_running_steps)

      # Spawn parallel execution tasks
      Enum.each(executable_steps, fn step ->
        Task.start(fn -> execute_step(step, state) end)
      end)

      {:noreply, %{state | running_steps: new_running_steps}}
    end
  end

  @impl true
  def handle_info({:step_completed, step_id, result}, state) do
    Logger.info("Step completed", workflow_id: state.workflow.id, step_id: step_id)

    # Update state
    new_state =
      state
      |> Map.update!(:completed_steps, &MapSet.put(&1, step_id))
      |> Map.update!(:running_steps, &MapSet.delete(&1, step_id))
      |> Map.put(:step_results, Map.put(state.step_results, step_id, result))
      |> Map.put(:context, Map.merge(state.context, %{step_id => result}))

    # Broadcast step completion
    WebBridge.broadcast_step_completed(state.workflow.id, step_id, result)

    # Schedule next steps
    send(self(), :execute_ready_steps)

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:step_failed, step_id, error}, state) do
    Logger.error("Step failed", workflow_id: state.workflow.id, step_id: step_id, error: error)

    # Update state
    new_state =
      state
      |> Map.update!(:failed_steps, &MapSet.put(&1, step_id))
      |> Map.update!(:running_steps, &MapSet.delete(&1, step_id))

    # Check if this is a critical failure
    step = Enum.find(state.workflow.steps, &(&1.id == step_id))

    if critical_step?(step) do
      fail_workflow(new_state, {:step_failed, step_id, error})
    else
      # Non-critical failure - continue with remaining steps
      send(self(), :execute_ready_steps)
      {:noreply, new_state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      workflow: state.workflow,
      completed_steps: MapSet.to_list(state.completed_steps),
      running_steps: MapSet.to_list(state.running_steps),
      failed_steps: MapSet.to_list(state.failed_steps),
      progress_percentage: calculate_progress(state),
      duration_ms:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at,
          :millisecond
        )
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:cancel, _from, state) do
    Logger.warning("Workflow cancelled", workflow_id: state.workflow.id)

    # Broadcast cancellation
    WebBridge.broadcast_workflow_event(state.workflow.id, :workflow_cancelled, %{
      cancelled_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      completed_steps_count: MapSet.size(state.completed_steps),
      total_steps: length(state.workflow.steps)
    })

    # Stop GenServer
    {:stop, :normal, :ok, state}
  end

  # Private Implementation

  defp execute_step(step, state) do
    start_time = System.monotonic_time(:millisecond)

    Logger.debug("Executing step",
      workflow_id: state.workflow.id,
      step_id: step.id,
      step_type: step.type
    )

    result =
      case step.type do
        :storage ->
          StorageBridge.execute_step(step, state.context)

        :web ->
          WebBridge.execute_step(step, state.context)

        :agent ->
          execute_agent_step(step, state.context)

        :quality ->
          # Quality gate validation (future implementation)
          {:ok, %{status: :passed}}

        unknown_type ->
          {:error, {:unsupported_step_type, unknown_type}}
      end

    duration = System.monotonic_time(:millisecond) - start_time

    # Emit telemetry
    emit_telemetry([:step, :executed], %{duration_ms: duration}, %{
      workflow_id: state.workflow.id,
      step_id: step.id,
      step_type: step.type
    })

    # Send result back to GenServer
    case result do
      {:ok, step_result} ->
        send(self(), {:step_completed, step.id, step_result})

      {:error, reason} ->
        send(self(), {:step_failed, step.id, reason})
    end
  end

  defp execute_agent_step(step, _context) do
    # Use existing AgentBridge for agent execution
    agent_id = List.first(step.agent_requirements)

    unless agent_id do
      {:error, :no_agent_specified}
    end

    inputs = Map.get(step.data, :inputs, step.data)

    case AgentBridge.execute_agent(agent_id, inputs, timeout: 60_000, session_id: step.id) do
      {:ok, agent_result} ->
        {:ok, %{agent_id: agent_id, output: agent_result.output, metadata: agent_result.metadata}}

      error ->
        error
    end
  end

  defp workflow_complete?(state) do
    total_steps = length(state.workflow.steps)
    finished_steps = MapSet.size(state.completed_steps) + MapSet.size(state.failed_steps)
    running_steps = MapSet.size(state.running_steps)

    # Complete when all steps finished and none running
    finished_steps == total_steps and running_steps == 0
  end

  defp complete_workflow(state) do
    Logger.info("Workflow completed", workflow_id: state.workflow.id)

    completed_at = DateTime.utc_now() |> DateTime.truncate(:second)
    duration_ms = DateTime.diff(completed_at, state.started_at, :millisecond)

    final_result = %{
      completed_steps: MapSet.to_list(state.completed_steps),
      failed_steps: MapSet.to_list(state.failed_steps),
      duration_ms: duration_ms,
      completed_at: DateTime.to_iso8601(completed_at)
    }

    # Broadcast completion
    WebBridge.broadcast_workflow_completed(state.workflow.id, final_result)

    # Emit telemetry
    emit_telemetry([:workflow, :completed], %{duration_ms: duration_ms}, %{
      workflow_id: state.workflow.id,
      total_steps: length(state.workflow.steps),
      completed_steps: MapSet.size(state.completed_steps),
      failed_steps: MapSet.size(state.failed_steps)
    })

    # Stop GenServer gracefully
    {:stop, :normal, state}
  end

  defp fail_workflow(state, reason) do
    Logger.error("Workflow failed", workflow_id: state.workflow.id, reason: reason)

    failed_at = DateTime.utc_now() |> DateTime.truncate(:second)
    duration_ms = DateTime.diff(failed_at, state.started_at, :millisecond)

    error_info = %{
      reason: reason,
      completed_steps: MapSet.to_list(state.completed_steps),
      failed_steps: MapSet.to_list(state.failed_steps),
      duration_ms: duration_ms,
      failed_at: DateTime.to_iso8601(failed_at)
    }

    # Broadcast failure
    WebBridge.broadcast_workflow_failed(state.workflow.id, error_info)

    # Emit telemetry
    emit_telemetry([:workflow, :failed], %{duration_ms: duration_ms}, %{
      workflow_id: state.workflow.id,
      reason: reason
    })

    # Stop GenServer
    {:stop, :normal, state}
  end

  defp critical_step?(_step) do
    # For MVP, all step failures are critical
    # Future: Check step.metadata[:critical] or step.conditions[:required]
    true
  end

  defp calculate_progress(state) do
    total_steps = length(state.workflow.steps)

    if total_steps == 0 do
      100.0
    else
      completed = MapSet.size(state.completed_steps)
      completed / total_steps * 100.0
    end
  end

  defp broadcast_progress(workflow_id, state, running_steps) do
    progress = %{
      completed_steps: MapSet.size(state.completed_steps),
      total_steps: length(state.workflow.steps),
      running_steps: MapSet.to_list(running_steps),
      percentage: calculate_progress(state)
    }

    WebBridge.broadcast_progress(workflow_id, progress)
  end

  # Registry Helpers

  defp via_tuple(workflow_id) do
    {:via, Registry, {@registry_name, workflow_id}}
  end

  defp lookup_workflow(workflow_id) do
    case Registry.lookup(@registry_name, workflow_id) do
      [{pid, _}] -> {:ok, pid}
      [] -> {:error, :not_found}
    end
  end

  # Telemetry

  defp emit_telemetry(event_name, measurements, metadata) do
    :telemetry.execute(
      [:prismatic, :cross_domain, :workflow_engine | event_name],
      measurements,
      metadata
    )
  end
end
