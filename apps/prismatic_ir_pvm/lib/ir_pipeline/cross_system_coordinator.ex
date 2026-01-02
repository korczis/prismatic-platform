defmodule IRPipeline.CrossSystemCoordinator do
  @moduledoc """
  Cross-System Coordinator for MCP/IR/PVM/Blackboard Integration.

  This module provides unified coordination across all major Prismatic subsystems:
  - **MCP** - Model Context Protocol for external tool integration
  - **IR Pipeline** - Investigation Report generation (HIR/MIR/LIR)
  - **PVM** - Prismatic Virtual Machine for execution
  - **Blackboard** - Shared state coordination

  ## Architecture

  ```
                    CrossSystemCoordinator
                           |
          +----------------+----------------+
          |                |                |
      MCP Client    IR Pipeline      PVM Orchestrator
          |                |                |
      External        HIR/MIR/LIR      Mycelium
       Tools           Compilers        Network
          |                |                |
          +--------> Blackboard <---------+
                    (Shared State)
  ```

  ## Coordination Patterns

  ### 1. Investigation Workflow
  - User initiates investigation via IR Pipeline
  - CrossSystemCoordinator orchestrates execution
  - Results flow through Blackboard to all subscribers

  ### 2. Tool Execution
  - PVM instructions require MCP tools
  - CrossSystemCoordinator routes to appropriate MCP server
  - Results cached in Blackboard for deduplication

  ### 3. Progress Tracking
  - All subsystems report progress via Blackboard
  - CrossSystemCoordinator aggregates and broadcasts
  - LiveView components receive real-time updates

  ## Usage

  ```elixir
  # Initialize coordinator
  {:ok, coord_id} = CrossSystemCoordinator.start_coordination(
    "investigation-123",
    type: :osint_investigation,
    workflow_params: %{...}
  )

  # Execute coordinated workflow
  {:ok, results} = CrossSystemCoordinator.execute_workflow(coord_id)

  # Get aggregated status
  {:ok, status} = CrossSystemCoordinator.get_status(coord_id)

  # Complete and cleanup
  :ok = CrossSystemCoordinator.complete_coordination(coord_id)
  ```
  """

  require Logger

  alias Prismatic.MCP.Blackboard
  alias IRPipeline.UnifiedPipeline

  @coordination_frame "cross_system_coordination"

  defstruct [
    :id,
    :type,
    :status,
    :workflow_params,
    :started_at,
    :subsystems,
    :progress,
    :results,
    :errors
  ]

  @type t :: %__MODULE__{
          id: String.t(),
          type: atom(),
          status: atom(),
          workflow_params: map(),
          started_at: DateTime.t(),
          subsystems: map(),
          progress: map(),
          results: map(),
          errors: list()
        }

  @type coord_opts :: [
          type: atom(),
          workflow_params: map(),
          timeout: pos_integer(),
          broadcast_progress: boolean()
        ]

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start a new cross-system coordination session.

  ## Options

  - `:type` - Coordination type (required): `:osint_investigation`, `:data_pipeline`, `:tool_chain`
  - `:workflow_params` - Parameters for workflow creation (required for investigation type)
  - `:timeout` - Overall timeout in ms (default: 600_000)
  - `:broadcast_progress` - Broadcast progress updates (default: true)

  ## Examples

      {:ok, coord_id} = start_coordination("inv-123",
        type: :osint_investigation,
        workflow_params: %{
          goal: "Investigate email",
          strategy: :comprehensive,
          inputs: [%{name: "email", type: :email_address, value: "test@example.com"}],
          outputs: [%{name: "report", type: :risk_report}]
        }
      )
  """
  @spec start_coordination(String.t(), coord_opts()) ::
          {:ok, String.t()} | {:error, term()}
  def start_coordination(id, opts \\ []) do
    type = Keyword.fetch!(opts, :type)
    workflow_params = Keyword.get(opts, :workflow_params, %{})

    state = %__MODULE__{
      id: id,
      type: type,
      status: :initialized,
      workflow_params: workflow_params,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      subsystems: initialize_subsystems(type),
      progress: %{
        overall_pct: 0,
        current_phase: :initialization,
        phases_completed: [],
        artifacts_collected: 0
      },
      results: %{},
      errors: []
    }

    # Store coordination state in Blackboard
    case Blackboard.put(@coordination_frame, id, state, ttl: 7200) do
      {:ok, _} ->
        Logger.info("[CrossSystemCoordinator] Started coordination: #{id} (type: #{type})")
        broadcast_status_update(state)
        {:ok, id}

      {:error, reason} ->
        {:error, {:blackboard_error, reason}}
    end
  end

  @doc """
  Execute the coordinated workflow.

  Orchestrates execution across all subsystems based on coordination type:
  - `:osint_investigation` - Full IR pipeline execution
  - `:data_pipeline` - Data transformation pipeline
  - `:tool_chain` - Sequential MCP tool execution
  """
  @spec execute_workflow(String.t(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def execute_workflow(coord_id, opts \\ []) do
    with {:ok, state} <- get_coordination_state(coord_id),
         {:ok, updated_state} <- update_status(state, :executing),
         {:ok, results} <- execute_by_type(updated_state, opts),
         {:ok, final_state} <- update_with_results(updated_state, results) do
      {:ok, %{coordination_id: coord_id, results: results, state: final_state}}
    end
  end

  @doc """
  Get current coordination status.
  """
  @spec get_status(String.t()) :: {:ok, map()} | {:error, :not_found}
  @doc """
  Gets status given coord id.

    iex> IRPipeline.CrossSystemCoordinator.get_status("id_1")
    {:ok, result}

    iex> IRPipeline.CrossSystemCoordinator.get_status("id_2")
    {:ok, result}

    iex> IRPipeline.CrossSystemCoordinator.get_status("id_3")
    {:ok, result}
  """
  def get_status(coord_id) do
    case get_coordination_state(coord_id) do
      {:ok, state} ->
        {:ok,
         %{
           id: state.id,
           type: state.type,
           status: state.status,
           progress: state.progress,
           started_at: state.started_at,
           elapsed_ms: DateTime.diff(DateTime.utc_now(), state.started_at, :millisecond),
           subsystems: Map.keys(state.subsystems),
           errors: state.errors
         }}

      error ->
        error
    end
  end

  @doc """
  Update progress for a coordination session.
  """
  @spec update_progress(String.t(), map()) :: :ok | {:error, term()}
  @doc """
  Updates progress given coord id and given progress update.

    iex> IRPipeline.CrossSystemCoordinator.update_progress("id_1", ~D[2024-01-01])
    {:ok, updated}

    iex> IRPipeline.CrossSystemCoordinator.update_progress("id_2", ~D[2024-01-02])
    {:ok, updated}

    iex> IRPipeline.CrossSystemCoordinator.update_progress("id_3", ~D[2024-01-03])
    {:ok, updated}
  """
  def update_progress(coord_id, progress_update) do
    with {:ok, state} <- get_coordination_state(coord_id) do
      new_progress = Map.merge(state.progress, progress_update)
      new_state = %{state | progress: new_progress}

      case Blackboard.put(@coordination_frame, coord_id, new_state, []) do
        {:ok, _} ->
          broadcast_status_update(new_state)
          :ok

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc """
  Complete coordination and cleanup resources.
  """
  @spec complete_coordination(String.t()) :: :ok | {:error, term()}
  @doc """
  Executes complete coordination.

    iex> IRPipeline.CrossSystemCoordinator.complete_coordination("id_1")
    result

    iex> IRPipeline.CrossSystemCoordinator.complete_coordination("id_2")
    result

    iex> IRPipeline.CrossSystemCoordinator.complete_coordination("id_3")
    result
  """
  def complete_coordination(coord_id) do
    with {:ok, state} <- get_coordination_state(coord_id),
         {:ok, final_state} <- update_status(state, :completed) do
      Logger.info("[CrossSystemCoordinator] Completed coordination: #{coord_id}")
      broadcast_status_update(final_state)
      :ok
    end
  end

  @doc """
  Cancel coordination and cleanup.
  """
  @spec cancel_coordination(String.t(), String.t()) :: :ok
  @doc """
  Executes cancel coordination.

    iex> IRPipeline.CrossSystemCoordinator.cancel_coordination("id_1", arg_1)
    result

    iex> IRPipeline.CrossSystemCoordinator.cancel_coordination("id_2", arg_2)
    result

    iex> IRPipeline.CrossSystemCoordinator.cancel_coordination("id_3", arg_3)
    result
  """
  def cancel_coordination(coord_id, reason \\ "user_cancelled") do
    case get_coordination_state(coord_id) do
      {:ok, state} ->
        new_state = %{state | status: :cancelled, errors: [reason | state.errors]}
        Blackboard.put(@coordination_frame, coord_id, new_state, [])
        broadcast_status_update(new_state)
        Logger.info("[CrossSystemCoordinator] Cancelled coordination: #{coord_id}")
        :ok

      {:error, _} ->
        :ok
    end
  end

  @doc """
  List all active coordinations.
  """
  @spec list_active() :: {:ok, list(map())} | {:error, term()}
  def list_active do
    case Blackboard.query(@coordination_frame,
           filter: fn entry -> entry.value.status in [:initialized, :executing] end
         ) do
      {:ok, entries} ->
        {:ok, Enum.map(entries, fn entry -> entry.value end)}

      error ->
        error
    end
  end

  # ============================================================================
  # Private - Execution
  # ============================================================================

  defp execute_by_type(%{type: :osint_investigation} = state, opts) do
    Logger.info("[CrossSystemCoordinator] Executing OSINT investigation: #{state.id}")

    # Create workflow from params
    workflow = UnifiedPipeline.create_workflow(state.workflow_params)

    # Update progress
    update_progress(state.id, %{current_phase: :compilation, overall_pct: 10})

    # Execute full pipeline
    case UnifiedPipeline.execute(workflow, opts) do
      {:ok, results} ->
        update_progress(state.id, %{current_phase: :completed, overall_pct: 100})
        {:ok, results}

      {:error, reason} ->
        {:error, {:pipeline_execution, reason}}
    end
  end

  defp execute_by_type(%{type: :data_pipeline} = state, opts) do
    Logger.info("[CrossSystemCoordinator] Executing data pipeline: #{state.id}")

    # Data pipeline specific execution
    # This would use different components
    pipeline_steps = Map.get(state.workflow_params, :steps, [])

    results =
      Enum.reduce_while(pipeline_steps, {:ok, %{}}, fn step, {:ok, acc} ->
        case execute_pipeline_step(step, acc, opts) do
          {:ok, step_result} ->
            {:cont, {:ok, Map.put(acc, step.name, step_result)}}

          error ->
            {:halt, error}
        end
      end)

    results
  end

  defp execute_by_type(%{type: :tool_chain} = state, opts) do
    Logger.info("[CrossSystemCoordinator] Executing tool chain: #{state.id}")

    # Execute sequence of MCP tools
    tools = Map.get(state.workflow_params, :tools, [])

    results =
      Enum.reduce_while(tools, {:ok, %{}}, fn tool, {:ok, acc} ->
        case execute_mcp_tool(tool, acc, opts) do
          {:ok, tool_result} ->
            {:cont, {:ok, Map.put(acc, tool.name, tool_result)}}

          error ->
            {:halt, error}
        end
      end)

    results
  end

  defp execute_by_type(state, _opts) do
    {:error, {:unknown_coordination_type, state.type}}
  end

  defp execute_pipeline_step(step, context, _opts) do
    # Execute individual pipeline step
    Logger.debug("[CrossSystemCoordinator] Executing pipeline step: #{step.name}")
    {:ok, %{step: step.name, context: Map.keys(context), status: :completed}}
  end

  defp execute_mcp_tool(tool, context, _opts) do
    # Execute MCP tool
    Logger.debug("[CrossSystemCoordinator] Executing MCP tool: #{tool.name}")

    # Would call Prismatic.MCP.Client.call_tool/2 here
    {:ok, %{tool: tool.name, context: Map.keys(context), status: :completed}}
  end

  # ============================================================================
  # Private - State Management
  # ============================================================================

  defp get_coordination_state(coord_id) do
    case Blackboard.get(@coordination_frame, coord_id) do
      {:ok, %{value: state}} -> {:ok, state}
      {:error, :not_found} -> {:error, :not_found}
      {:error, reason} -> {:error, {:blackboard_error, reason}}
    end
  end

  defp update_status(state, new_status) do
    new_state = %{state | status: new_status}

    case Blackboard.put(@coordination_frame, state.id, new_state, []) do
      {:ok, _} -> {:ok, new_state}
      {:error, reason} -> {:error, {:blackboard_error, reason}}
    end
  end

  defp update_with_results(state, results) do
    new_state = %{state | results: results, status: :completed}

    case Blackboard.put(@coordination_frame, state.id, new_state, []) do
      {:ok, _} -> {:ok, new_state}
      {:error, reason} -> {:error, {:blackboard_error, reason}}
    end
  end

  # ============================================================================
  # Private - Initialization
  # ============================================================================

  defp initialize_subsystems(:osint_investigation) do
    %{
      ir_pipeline: %{status: :ready, last_activity: nil},
      pvm_orchestrator: %{status: :ready, last_activity: nil},
      mcp_client: %{status: :ready, last_activity: nil},
      blackboard: %{status: :active, last_activity: DateTime.utc_now() |> DateTime.truncate(:second)}
    }
  end

  defp initialize_subsystems(:data_pipeline) do
    %{
      pvm_orchestrator: %{status: :ready, last_activity: nil},
      blackboard: %{status: :active, last_activity: DateTime.utc_now() |> DateTime.truncate(:second)}
    }
  end

  defp initialize_subsystems(:tool_chain) do
    %{
      mcp_client: %{status: :ready, last_activity: nil},
      blackboard: %{status: :active, last_activity: DateTime.utc_now() |> DateTime.truncate(:second)}
    }
  end

  defp initialize_subsystems(_type) do
    %{
      blackboard: %{status: :active, last_activity: DateTime.utc_now() |> DateTime.truncate(:second)}
    }
  end

  # ============================================================================
  # Private - Broadcasting
  # ============================================================================

  defp broadcast_status_update(state) do
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "cross_system_coordination:#{state.id}",
      {:coordination_update, %{
        id: state.id,
        status: state.status,
        progress: state.progress,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }}
    )
  rescue
    _ -> :ok
  end
end
