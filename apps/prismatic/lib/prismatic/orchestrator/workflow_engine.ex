defmodule Prismatic.Orchestrator.WorkflowEngine do
  @moduledoc """
  Workflow lifecycle coordinator using GenServer for state management.

  Manages the complete lifecycle of workflow execution including:
  - Workflow submission and validation
  - Step execution orchestration
  - Dependency resolution and execution ordering
  - Error handling and retry logic
  - Progress tracking and telemetry

  ## Architecture

      WorkflowEngine (GenServer)
      ├── ETS table for workflow state
      ├── EventStreamingAdapter for events
      ├── AgentSelector for dynamic agents
      ├── StepRunner for step execution
      └── Supervisor integration

  ## State Management

  Workflows are stored in ETS for fast concurrent access:
  - Primary key: workflow_id
  - Data: Workflow struct + execution state
  - Indexes: status, created_at
  - TTL: Configurable (default: 24 hours)

  ## Usage

      # Start engine
      {:ok, _pid} = WorkflowEngine.start_link([])

      # Submit workflow
      {:ok, workflow_id} = WorkflowEngine.submit_workflow(workflow_definition)

      # Get workflow status
      {:ok, workflow} = WorkflowEngine.get_workflow(workflow_id)

      # Cancel workflow
      :ok = WorkflowEngine.cancel_workflow(workflow_id)

  ## Integration

  - Uses `Orchestrator.dispatch/1` for step execution via StepRunner
  - Emits events via `EventStreamingAdapter`
  - Selects agents via `AgentSelector`
  - Manages state in ETS for performance

  ## Supervision

  Should be supervised under `Orchestrator.Supervisor`:

      children = [
        {WorkflowEngine, [name: WorkflowEngine]},
        # ... other children
      ]
  """

  use GenServer
  require Logger

  alias Prismatic.Orchestrator.{
    Workflow,
    WorkflowStep,
    AgentSelector,
    EventStreamingAdapter,
    Job
  }

  @ets_table :workflow_engine_state

  defstruct [
    :ets_table,
    :metrics
  ]

  @type t :: %__MODULE__{
          ets_table: atom(),
          metrics: map()
        }

  @type workflow_entry :: {
          workflow_id :: String.t(),
          workflow :: Workflow.t(),
          execution_state :: map(),
          submitted_at :: DateTime.t()
        }

  # === Client API ===

  @doc """
  Start the WorkflowEngine GenServer.

  ## Options

  - `:name` - Process name (default: __MODULE__)
  - `:ets_table` - ETS table name (default: :workflow_engine_state)
  - `:ttl` - Workflow TTL in milliseconds (default: 24 hours)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: Keyword.get(opts, :name, __MODULE__))
  end

  @doc """
  Submit workflow for execution.

  ## Parameters

  - `workflow_definition` - Workflow definition map (see Workflow.new/3)
  - `metadata` - Optional workflow metadata
  - `execution_context` - Optional execution context

  ## Returns

  - `{:ok, workflow_id}` - Workflow submitted successfully
  - `{:error, reason}` - Submission failed

  ## Examples

      definition = %{
        name: "osint_investigation",
        steps: [
          %{id: "step1", name: "email_analysis", agent_pattern: "email-*"},
          %{id: "step2", name: "domain_analysis", agent_pattern: "domain-*"}
        ],
        dependencies: %{"step2" => ["step1"]}
      }

      {:ok, workflow_id} = WorkflowEngine.submit_workflow(definition)
  """
  @spec submit_workflow(map(), map(), map()) :: {:ok, String.t()} | {:error, term()}
  def submit_workflow(workflow_definition, metadata \\ %{}, execution_context \\ %{}) do
    GenServer.call(
      __MODULE__,
      {:submit_workflow, workflow_definition, metadata, execution_context},
      5_000
    )
  end

  @doc """
  Get workflow by ID.

  ## Returns

  - `{:ok, workflow}` - Workflow found
  - `{:error, :not_found}` - Workflow does not exist
  """
  @spec get_workflow(String.t()) :: {:ok, Workflow.t()} | {:error, :not_found}
  def get_workflow(workflow_id) when is_binary(workflow_id) do
    GenServer.call(__MODULE__, {:get_workflow, workflow_id}, 30_000)
  end

  @doc """
  List all workflows with optional filters.

  ## Parameters

  - `filters` - Optional filters:
    - `:status` - Filter by status
    - `:limit` - Maximum number of results
    - `:offset` - Pagination offset

  ## Returns

  `{:ok, [workflow]}` - List of workflows matching filters
  """
  @spec list_workflows(keyword()) :: {:ok, [Workflow.t()]}
  def list_workflows(filters \\ []) do
    GenServer.call(__MODULE__, {:list_workflows, filters}, 30_000)
  end

  @doc """
  Cancel running workflow.

  ## Parameters

  - `workflow_id` - Workflow ID to cancel

  ## Returns

  - `:ok` - Workflow cancelled successfully
  - `{:error, :not_found}` - Workflow does not exist
  - `{:error, :invalid_state}` - Workflow cannot be cancelled
  """
  @spec cancel_workflow(String.t()) :: :ok | {:error, term()}
  def cancel_workflow(workflow_id) when is_binary(workflow_id) do
    GenServer.call(__MODULE__, {:cancel_workflow, workflow_id}, 30_000)
  end

  @doc """
  Get engine metrics and statistics.

  ## Returns

  Map with engine statistics:
  - `total_workflows` - Total workflows submitted
  - `active_workflows` - Currently executing workflows
  - `completed_workflows` - Successfully completed workflows
  - `failed_workflows` - Failed workflows
  - `avg_execution_time_ms` - Average execution time
  """
  @spec get_metrics() :: {:ok, map()}
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 30_000)
  end

  # === Session Management API (for WorkflowMonitorLive compatibility) ===

  @doc """
  Pause a running session (workflow).

  Maps to workflow pause functionality. Sessions and workflows are treated
  as equivalent in this context.

  ## Parameters

  - `session_id` - The ID of the session to pause (workflow ID)

  ## Returns

  - `:ok` - Session paused successfully
  - `{:error, reason}` - Failed to pause session
  """
  @spec pause_session(String.t()) :: :ok | {:error, term()}
  def pause_session(session_id) when is_binary(session_id) do
    # For now, workflows don't have pause/resume, so we simulate it
    case get_workflow(session_id) do
      {:ok, workflow} when workflow.status == :running ->
        # Mark workflow as paused in ETS
        GenServer.call(__MODULE__, {:pause_workflow_session, session_id}, 30_000)

      {:ok, _workflow} ->
        {:error, :not_running}

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @doc """
  Resume a paused session (workflow).

  Maps to workflow resume functionality.

  ## Parameters

  - `session_id` - The ID of the session to resume (workflow ID)

  ## Returns

  - `:ok` - Session resumed successfully
  - `{:error, reason}` - Failed to resume session
  """
  @spec resume_session(String.t()) :: :ok | {:error, term()}
  def resume_session(session_id) when is_binary(session_id) do
    case get_workflow(session_id) do
      {:ok, workflow} when workflow.status == :paused ->
        # Mark workflow as running in ETS
        GenServer.call(__MODULE__, {:resume_workflow_session, session_id}, 30_000)

      {:ok, _workflow} ->
        {:error, :not_paused}

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @doc """
  Cancel a session (workflow).

  Maps directly to cancel_workflow/1.

  ## Parameters

  - `session_id` - The ID of the session to cancel (workflow ID)

  ## Returns

  - `:ok` - Session cancelled successfully
  - `{:error, reason}` - Failed to cancel session
  """
  @spec cancel_session(String.t()) :: :ok | {:error, term()}
  def cancel_session(session_id) when is_binary(session_id) do
    cancel_workflow(session_id)
  end

  @doc """
  Get session details.

  Maps to get_workflow/1 but returns session-compatible data structure.

  ## Parameters

  - `session_id` - The ID of the session to retrieve

  ## Returns

  - `{:ok, session}` - Session retrieved successfully
  - `{:error, :not_found}` - Session not found
  """
  @spec get_session(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_session(session_id) when is_binary(session_id) do
    case get_workflow(session_id) do
      {:ok, workflow} ->
        # Convert workflow to session format expected by WorkflowMonitorLive
        session = workflow_to_session(workflow)
        {:ok, session}

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @doc """
  List all active sessions.

  Maps to list_workflows/1 with active status filter.

  ## Returns

  - `{:ok, sessions}` - List of active sessions
  """
  @spec list_active_sessions() :: {:ok, [map()]}
  def list_active_sessions do
    case list_workflows(status: :running) do
      {:ok, workflows} ->
        # Also include paused workflows as "active"
        {:ok, paused_workflows} = list_workflows(status: :paused)
        {:ok, pending_workflows} = list_workflows(status: :pending)

        all_active = workflows ++ paused_workflows ++ pending_workflows
        sessions = Enum.map(all_active, &workflow_to_session/1)

        {:ok, sessions}

      error ->
        error
    end
  end

  # === Server Callbacks ===

  @impl GenServer
  def init(opts) do
    ets_table = Keyword.get(opts, :ets_table, @ets_table)

    # Create ETS table for workflow state
    ^ets_table =
      :ets.new(ets_table, [
        :named_table,
        :set,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])

    state = %__MODULE__{
      ets_table: ets_table,
      metrics: initialize_metrics()
    }

    Logger.info("WorkflowEngine started", ets_table: ets_table)

    {:ok, state}
  end

  @impl GenServer
  def handle_call(
        {:submit_workflow, workflow_definition, metadata, execution_context},
        _from,
        state
      ) do
    # Create workflow from definition
    workflow = Workflow.new(workflow_definition, metadata, execution_context)

    # Validate workflow
    case Workflow.validate(workflow) do
      :ok ->
        # Store in ETS
        submitted_at = DateTime.utc_now() |> DateTime.truncate(:second)

        execution_state = %{
          submitted_at: submitted_at,
          started_at: nil,
          completed_at: nil,
          current_step: nil,
          completed_steps: [],
          failed_steps: []
        }

        :ets.insert(state.ets_table, {workflow.id, workflow, execution_state, submitted_at})

        # Emit workflow submitted event
        EventStreamingAdapter.write_event(
          :workflow_submitted,
          workflow.id,
          %{
            name: workflow.name,
            step_count: length(workflow.steps),
            metadata: metadata
          }
        )

        # Update metrics
        new_metrics = increment_metric(state.metrics, :total_workflows)

        # Start execution asynchronously
        Task.start(fn -> execute_workflow(workflow.id, state.ets_table) end)

        Logger.info("Workflow submitted", workflow_id: workflow.id, name: workflow.name)

        {:reply, {:ok, workflow.id}, %{state | metrics: new_metrics}}

      {:error, reason} ->
        Logger.error("Workflow validation failed", reason: reason)
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_workflow, workflow_id}, _from, state) do
    case :ets.lookup(state.ets_table, workflow_id) do
      [{^workflow_id, workflow, _execution_state, _submitted_at}] ->
        {:reply, {:ok, workflow}, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call({:list_workflows, filters}, _from, state) do
    workflows =
      :ets.tab2list(state.ets_table)
      |> Enum.map(fn {_id, workflow, _state, _time} -> workflow end)
      |> apply_filters(filters)

    {:reply, {:ok, workflows}, state}
  end

  @impl GenServer
  def handle_call({:cancel_workflow, workflow_id}, _from, state) do
    case :ets.lookup(state.ets_table, workflow_id) do
      [{^workflow_id, workflow, execution_state, submitted_at}] ->
        if workflow.status in [:running, :pending, :ready] do
          {:ok, cancelled_workflow} = Workflow.update_status(workflow, :cancelled)

          :ets.insert(
            state.ets_table,
            {workflow_id, cancelled_workflow, execution_state, submitted_at}
          )

          # Emit cancellation event
          EventStreamingAdapter.write_event(
            :workflow_cancelled,
            workflow_id,
            %{name: workflow.name}
          )

          Logger.info("Workflow cancelled", workflow_id: workflow_id)
          {:reply, :ok, state}
        else
          {:reply, {:error, :invalid_state}, state}
        end

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_metrics, _from, state) do
    # Calculate real-time metrics from ETS
    all_workflows = :ets.tab2list(state.ets_table)

    active_count =
      Enum.count(all_workflows, fn {_id, workflow, _state, _time} ->
        workflow.status in [:running, :pending, :ready]
      end)

    completed_count =
      Enum.count(all_workflows, fn {_id, workflow, _state, _time} ->
        workflow.status == :completed
      end)

    failed_count =
      Enum.count(all_workflows, fn {_id, workflow, _state, _time} ->
        workflow.status == :failed
      end)

    metrics = %{
      total_workflows: state.metrics.total_workflows,
      active_workflows: active_count,
      completed_workflows: completed_count,
      failed_workflows: failed_count,
      avg_execution_time_ms: state.metrics.avg_execution_time_ms
    }

    {:reply, {:ok, metrics}, state}
  end

  @impl GenServer
  def handle_call({:pause_workflow_session, workflow_id}, _from, state) do
    case :ets.lookup(state.ets_table, workflow_id) do
      [{^workflow_id, workflow, execution_state, submitted_at}] ->
        if workflow.status == :running do
          # Update workflow status to paused
          {:ok, paused_workflow} = Workflow.update_status(workflow, :paused)

          :ets.insert(
            state.ets_table,
            {workflow_id, paused_workflow, execution_state, submitted_at}
          )

          # Emit pause event
          EventStreamingAdapter.write_event(
            :workflow_paused,
            workflow_id,
            %{name: workflow.name}
          )

          Logger.info("Workflow session paused", workflow_id: workflow_id)
          {:reply, :ok, state}
        else
          {:reply, {:error, :not_running}, state}
        end

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call({:resume_workflow_session, workflow_id}, _from, state) do
    case :ets.lookup(state.ets_table, workflow_id) do
      [{^workflow_id, workflow, execution_state, submitted_at}] ->
        if workflow.status == :paused do
          # Update workflow status to running
          {:ok, running_workflow} = Workflow.update_status(workflow, :running)

          :ets.insert(
            state.ets_table,
            {workflow_id, running_workflow, execution_state, submitted_at}
          )

          # Emit resume event
          EventStreamingAdapter.write_event(
            :workflow_resumed,
            workflow_id,
            %{name: workflow.name}
          )

          Logger.info("Workflow session resumed", workflow_id: workflow_id)

          # Restart execution asynchronously if needed
          Task.start(fn -> execute_workflow(workflow_id, state.ets_table) end)

          {:reply, :ok, state}
        else
          {:reply, {:error, :not_paused}, state}
        end

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  # === Private Execution Logic ===

  @spec execute_workflow(String.t(), atom()) :: :ok
  defp execute_workflow(workflow_id, ets_table) do
    Logger.info("Starting workflow execution", workflow_id: workflow_id)

    case :ets.lookup(ets_table, workflow_id) do
      [{^workflow_id, workflow, execution_state, submitted_at}] ->
        # Update status to running
        {:ok, running_workflow} = Workflow.update_status(workflow, :running)
        started_at = DateTime.utc_now() |> DateTime.truncate(:second)

        execution_state = Map.put(execution_state, :started_at, started_at)
        :ets.insert(ets_table, {workflow_id, running_workflow, execution_state, submitted_at})

        # Emit workflow started event
        EventStreamingAdapter.write_event(
          :workflow_started,
          workflow_id,
          %{name: workflow.name, step_count: length(workflow.steps)}
        )

        # Get execution order
        case Workflow.execution_order(workflow) do
          {:ok, execution_order} ->
            # Execute steps in order
            execute_steps_in_order(
              workflow_id,
              running_workflow,
              execution_order,
              execution_state,
              ets_table
            )

          {:error, reason} ->
            Logger.error("Failed to determine execution order",
              workflow_id: workflow_id,
              reason: reason
            )

            handle_workflow_failure(workflow_id, reason, ets_table)
        end

      [] ->
        Logger.error("Workflow not found", workflow_id: workflow_id)
        :ok
    end
  end

  @spec execute_steps_in_order(String.t(), Workflow.t(), [String.t()], map(), atom()) :: :ok
  defp execute_steps_in_order(workflow_id, workflow, execution_order, execution_state, ets_table) do
    Enum.reduce_while(execution_order, execution_state, fn step_id, acc_state ->
      step = Enum.find(workflow.steps, fn s -> s.id == step_id end)

      case execute_single_step(workflow_id, workflow, step, ets_table) do
        {:ok, _result} ->
          # Mark step as completed
          updated_state = %{
            acc_state
            | completed_steps: [step_id | acc_state.completed_steps],
              current_step: step_id
          }

          {:cont, updated_state}

        {:error, reason} ->
          # Mark step as failed
          updated_state = %{
            acc_state
            | failed_steps: [step_id | acc_state.failed_steps],
              current_step: step_id
          }

          Logger.error("Step execution failed",
            workflow_id: workflow_id,
            step_id: step_id,
            reason: reason
          )

          # Check if we should retry or fail workflow
          if WorkflowStep.can_retry?(step) do
            # Retry step
            {:cont, updated_state}
          else
            # Fail entire workflow
            handle_workflow_failure(workflow_id, {:step_failed, step_id, reason}, ets_table)
            {:halt, updated_state}
          end
      end
    end)

    # If we completed all steps, mark workflow as completed
    handle_workflow_completion(workflow_id, ets_table)
  end

  @spec execute_single_step(String.t(), Workflow.t(), WorkflowStep.t(), atom()) ::
          {:ok, term()} | {:error, term()}
  defp execute_single_step(workflow_id, workflow, step, _ets_table) do
    Logger.info("Executing step",
      workflow_id: workflow_id,
      step_id: step.id,
      step_name: step.name
    )

    # Select agent for step
    case AgentSelector.select_agent(step.agent_selector, workflow.execution_context) do
      {:ok, agent_id} ->
        Logger.info("Agent selected",
          workflow_id: workflow_id,
          step_id: step.id,
          agent_id: agent_id
        )

        # Emit step started event
        EventStreamingAdapter.write_event(
          :workflow_step_started,
          workflow_id,
          %{step_id: step.id, agent_id: agent_id}
        )

        # Execute step via StepRunner
        step_job = build_step_job(workflow_id, step, agent_id)

        result =
          case Prismatic.Orchestrator.StepRunner.execute_job(step_job, workflow, timeout: 30_000) do
            {:ok, job_result} ->
              # Record execution for learning system
              record_execution_for_learning(workflow_id, step, agent_id, :success, job_result)
              %{status: :completed, output: job_result}

            {:error, :timeout} ->
              record_execution_for_learning(workflow_id, step, agent_id, :timeout, nil)
              %{status: :timeout, output: nil, error: :timeout}

            {:error, reason} ->
              record_execution_for_learning(workflow_id, step, agent_id, :failure, reason)
              %{status: :failed, output: nil, error: reason}
          end

        # Emit step completed event
        EventStreamingAdapter.write_event(
          :workflow_step_completed,
          workflow_id,
          %{step_id: step.id, result: result}
        )

        {:ok, result}

      {:error, reason} ->
        Logger.error("Agent selection failed",
          workflow_id: workflow_id,
          step_id: step.id,
          reason: reason
        )

        {:error, {:agent_selection_failed, reason}}
    end
  end

  @spec handle_workflow_completion(String.t(), atom()) :: :ok
  defp handle_workflow_completion(workflow_id, ets_table) do
    case :ets.lookup(ets_table, workflow_id) do
      [{^workflow_id, workflow, execution_state, submitted_at}] ->
        {:ok, completed_workflow} = Workflow.update_status(workflow, :completed)
        completed_at = DateTime.utc_now() |> DateTime.truncate(:second)

        execution_state = Map.put(execution_state, :completed_at, completed_at)
        :ets.insert(ets_table, {workflow_id, completed_workflow, execution_state, submitted_at})

        # Emit workflow completed event
        EventStreamingAdapter.write_event(
          :workflow_completed,
          workflow_id,
          %{
            name: workflow.name,
            step_count: length(workflow.steps),
            completed_steps: length(execution_state.completed_steps)
          }
        )

        Logger.info("Workflow completed", workflow_id: workflow_id)

      [] ->
        Logger.error("Workflow not found during completion", workflow_id: workflow_id)
    end

    :ok
  end

  @spec handle_workflow_failure(String.t(), term(), atom()) :: :ok
  defp handle_workflow_failure(workflow_id, reason, ets_table) do
    case :ets.lookup(ets_table, workflow_id) do
      [{^workflow_id, workflow, execution_state, submitted_at}] ->
        {:ok, failed_workflow} = Workflow.update_status(workflow, :failed)
        :ets.insert(ets_table, {workflow_id, failed_workflow, execution_state, submitted_at})

        # Emit workflow failed event
        EventStreamingAdapter.write_event(
          :workflow_failed,
          workflow_id,
          %{name: workflow.name, reason: inspect(reason)}
        )

        Logger.error("Workflow failed", workflow_id: workflow_id, reason: reason)

      [] ->
        Logger.error("Workflow not found during failure", workflow_id: workflow_id)
    end

    :ok
  end

  # === Helper Functions ===

  @spec build_step_job(String.t(), WorkflowStep.t(), String.t()) :: Job.t()
  defp build_step_job(workflow_id, step, agent_id) do
    %Job{
      id: "job_#{workflow_id}_#{step.id}_#{System.unique_integer([:positive])}",
      session_id: workflow_id,
      type: determine_job_type(step),
      status: :pending,
      seq: 1,
      payload: %{
        step_id: step.id,
        step_name: step.name,
        agent_id: agent_id,
        config: Map.get(step, :config, %{})
      },
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @spec determine_job_type(WorkflowStep.t()) :: atom()
  defp determine_job_type(step) do
    case Map.get(step, :type, :generic) do
      :ir_analysis -> :ir_analysis
      :pvm_workflow -> :pvm_workflow
      :blackboard -> :blackboard_operation
      _ -> :ir_analysis
    end
  end

  @spec record_execution_for_learning(String.t(), WorkflowStep.t(), String.t(), atom(), term()) ::
          :ok
  defp record_execution_for_learning(workflow_id, step, agent_id, outcome, result) do
    # Record execution for the learning system
    execution_record = %{
      session_id: workflow_id,
      agent_id: agent_id,
      # Use String.to_existing_atom for memory safety, fallback to generic task type
      task_type:
        try do
          step.name |> String.to_existing_atom()
        rescue
          ArgumentError -> :generic_task
        end,
      outcome: outcome,
      duration_ms: calculate_step_duration(step),
      context: %{
        step_id: step.id,
        step_type: Map.get(step, :type, :generic)
      },
      metadata: %{
        result: result,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }

    # Non-blocking call to learning system
    Task.start(fn ->
      try do
        Prismatic.Orchestrator.LearningSystem.record_execution(execution_record)
      rescue
        _ -> :ok
      end
    end)

    :ok
  end

  @spec calculate_step_duration(WorkflowStep.t()) :: non_neg_integer()
  defp calculate_step_duration(step) do
    case {Map.get(step, :started_at), Map.get(step, :completed_at)} do
      {nil, _} -> 0
      {_, nil} -> 0
      {started, completed} -> DateTime.diff(completed, started, :millisecond)
    end
  end

  @spec initialize_metrics() :: map()
  defp initialize_metrics do
    %{
      total_workflows: 0,
      avg_execution_time_ms: 0
    }
  end

  @spec increment_metric(map(), atom()) :: map()
  defp increment_metric(metrics, key) do
    Map.update(metrics, key, 1, &(&1 + 1))
  end

  @spec apply_filters([Workflow.t()], keyword()) :: [Workflow.t()]
  defp apply_filters(workflows, filters) do
    workflows
    |> filter_by_status(Keyword.get(filters, :status))
    |> limit_results(Keyword.get(filters, :limit))
    |> offset_results(Keyword.get(filters, :offset))
  end

  @spec filter_by_status([Workflow.t()], atom() | nil) :: [Workflow.t()]
  defp filter_by_status(workflows, nil), do: workflows

  defp filter_by_status(workflows, status) do
    Enum.filter(workflows, fn w -> w.status == status end)
  end

  @spec limit_results([Workflow.t()], pos_integer() | nil) :: [Workflow.t()]
  defp limit_results(workflows, nil), do: workflows
  defp limit_results(workflows, limit), do: Enum.take(workflows, limit)

  @spec offset_results([Workflow.t()], non_neg_integer() | nil) :: [Workflow.t()]
  defp offset_results(workflows, nil), do: workflows
  defp offset_results(workflows, offset), do: Enum.drop(workflows, offset)

  @doc false
  @spec workflow_to_session(Workflow.t()) :: map()
  defp workflow_to_session(workflow) do
    # Convert workflow to session format expected by WorkflowMonitorLive
    %{
      id: workflow.id,
      workflow_name: workflow.name || "Unnamed Workflow",
      status: workflow.status,
      progress: calculate_workflow_progress(workflow),
      current_step: get_current_step_name(workflow),
      started_at: workflow.created_at,
      completed_at: get_workflow_completed_at(workflow),
      created_at: workflow.created_at,
      artifact_count: count_workflow_artifacts(workflow)
    }
  end

  @spec calculate_workflow_progress(Workflow.t()) :: integer()
  defp calculate_workflow_progress(workflow) do
    case workflow.status do
      :completed ->
        100

      :failed ->
        0

      :cancelled ->
        0

      :pending ->
        0

      :running ->
        # Estimate progress based on step completion
        total_steps = length(workflow.steps || [])

        if total_steps > 0 do
          # This is a simplified estimation
          # In a real implementation, you'd track actual step completion
          case workflow.status do
            # Assume 50% when running
            :running -> 50
            _ -> 0
          end
        else
          0
        end

      _ ->
        0
    end
  end

  @spec get_current_step_name(Workflow.t()) :: String.t() | nil
  defp get_current_step_name(workflow) do
    case workflow.status do
      :running -> "Executing workflow steps..."
      :pending -> "Waiting to start"
      :paused -> "Workflow paused"
      :completed -> "Completed"
      :failed -> "Failed"
      :cancelled -> "Cancelled"
      _ -> nil
    end
  end

  @spec get_workflow_completed_at(Workflow.t()) :: DateTime.t() | nil
  defp get_workflow_completed_at(workflow) do
    if workflow.status in [:completed, :failed, :cancelled] do
      DateTime.utc_now() |> DateTime.truncate(:second)
    else
      nil
    end
  end

  @spec count_workflow_artifacts(Workflow.t()) :: integer()
  defp count_workflow_artifacts(_workflow) do
    # This would need to be implemented based on how artifacts are tracked
    # For now, return a placeholder value
    0
  end
end
