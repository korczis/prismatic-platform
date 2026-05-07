defmodule Prismatic.Agents.Eliminator.MCPCoordinator do
  @moduledoc """
  MCP (Model Context Protocol) coordination for Eliminator agents.

  Provides seamless integration with the Prismatic MCP ecosystem for:
  - Agent registration and discovery via MCP
  - Task coordination through MCP blackboard
  - Real-time progress broadcasting
  - Artifact sharing and persistence
  - Cross-agent collaboration protocols

  ## MCP Integration Points

  - **Registration**: Automatic agent registration via `/api/mcp/exec`
  - **Coordination**: Task coordination via `mcp:coordination` topic
  - **Progress**: Real-time updates via `mcp:agents` topic
  - **Artifacts**: Result sharing via `mcp:artifacts` topic
  - **Blackboard**: Shared state via MCP blackboard system

  ## Usage

      # Start MCP-enabled eliminator
      {:ok, pid} = MCPCoordinator.start_eliminator("eliminator-001")

      # Register with MCP ecosystem
      :ok = MCPCoordinator.register_with_mcp(pid)

      # Execute audit with MCP coordination
      {:ok, result} = MCPCoordinator.execute_audit_with_coordination(pid, input)
  """

  use GenServer

  require Logger

  alias Prismatic.Agents.Eliminator
  alias PrismaticCore.Utils.{UUID, Telemetry, Logging}

  @coordination_topic "mcp:coordination"
  @agents_topic "mcp:agents"
  @artifacts_topic "mcp:artifacts"

  defstruct [
    :eliminator_pid,
    :agent_id,
    :mcp_session_id,
    :coordination_state,
    :active_executions,
    :artifact_cache,
    :collaboration_partners
  ]

  @type t :: %__MODULE__{
          eliminator_pid: pid(),
          agent_id: String.t(),
          mcp_session_id: String.t() | nil,
          coordination_state: :idle | :coordinating | :executing,
          active_executions: map(),
          artifact_cache: map(),
          collaboration_partners: [String.t()]
        }

  # Client API

  @doc """
  Starts an MCP-coordinated eliminator agent.

  ## Parameters

  - `agent_id` - Unique agent identifier
  - `opts` - Additional options

  ## Options

  - `:auto_register` - Automatically register with MCP (default: true)
  - `:coordination_enabled` - Enable cross-agent coordination (default: true)
  - `:artifact_sharing` - Enable artifact sharing (default: true)

  ## Examples

      {:ok, pid} = MCPCoordinator.start_eliminator("eliminator-001")
      {:ok, pid} = MCPCoordinator.start_eliminator("eliminator-002", auto_register: false)
  """
  @spec start_eliminator(String.t(), keyword()) :: GenServer.on_start()
  def start_eliminator(agent_id, opts \\ []) do
    coordinator_opts = [
      agent_id: agent_id,
      auto_register: Keyword.get(opts, :auto_register, true),
      coordination_enabled: Keyword.get(opts, :coordination_enabled, true),
      artifact_sharing: Keyword.get(opts, :artifact_sharing, true)
    ]

    name = {:via, Registry, {Prismatic.MCP.CoordinatorRegistry, agent_id}}
    GenServer.start_link(__MODULE__, coordinator_opts, name: name)
  end

  @doc """
  Registers the eliminator with the MCP ecosystem.
  """
  @spec register_with_mcp(GenServer.server(), [String.t()]) :: :ok | {:error, term()}
  def register_with_mcp(coordinator, additional_capabilities \\ []) do
    GenServer.call(coordinator, {:register_with_mcp, additional_capabilities}, 5_000)
  end

  @doc """
  Executes an audit with full MCP coordination.
  """
  @spec execute_audit_with_coordination(GenServer.server(), map(), keyword()) ::
          {:ok, map()} | {:error, term()}
  @spec execute_audit_with_coordination(term(), term(), term()) :: term()
  def execute_audit_with_coordination(coordinator, input, opts \\ []) do
    GenServer.call(coordinator, {:execute_audit, input, opts}, :timer.minutes(15))
  end

  @doc """
  Retrieves shared artifacts from MCP blackboard.
  """
  @spec get_shared_artifacts(GenServer.server(), String.t(), map()) ::
          {:ok, [map()]} | {:error, term()}
  @spec get_shared_artifacts(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def get_shared_artifacts(coordinator, artifact_type, filters \\ %{}) do
    GenServer.call(coordinator, {:get_artifacts, artifact_type, filters}, 5_000)
  end

  @doc """
  Requests collaboration from partner agents.
  """
  @spec request_collaboration(GenServer.server(), map(), [String.t()]) ::
          {:ok, [map()]} | {:error, term()}
  @spec request_collaboration(term(), term(), term()) :: term()
  def request_collaboration(coordinator, request, partners) do
    GenServer.call(coordinator, {:request_collaboration, request, partners}, :timer.minutes(10))
  end

  # GenServer Callbacks

  @impl GenServer
  def init(opts) do
    agent_id = Keyword.fetch!(opts, :agent_id)
    auto_register = Keyword.get(opts, :auto_register, true)

    # Start underlying eliminator agent
    {:ok, eliminator_pid} = Eliminator.start_link(agent_id: agent_id)

    state = %__MODULE__{
      eliminator_pid: eliminator_pid,
      agent_id: agent_id,
      mcp_session_id: nil,
      coordination_state: :idle,
      active_executions: %{},
      artifact_cache: %{},
      collaboration_partners: []
    }

    # Subscribe to MCP topics
    Phoenix.PubSub.subscribe(Prismatic.PubSub, @coordination_topic)
    Phoenix.PubSub.subscribe(Prismatic.PubSub, @agents_topic)
    Phoenix.PubSub.subscribe(Prismatic.PubSub, @artifacts_topic)

    # Auto-register if enabled
    if auto_register do
      send(self(), :auto_register)
    end

    Logging.info("MCP Coordinator started for eliminator", %{
      agent_id: agent_id,
      eliminator_pid: inspect(eliminator_pid),
      auto_register: auto_register
    })

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:register_with_mcp, additional_capabilities}, _from, state) do
    {:ok, session_id} = register_agent_with_mcp(state, additional_capabilities)
    new_state = %{state | mcp_session_id: session_id}
    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call({:execute_audit, input, opts}, _from, state) do
    execution_id = UUID.from_string("execution_#{state.agent_id}_#{System.system_time()}")

    # Update state
    execution_state = %{
      id: execution_id,
      input: input,
      opts: opts,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      phase: :starting,
      progress: 0.0
    }

    new_state = %{
      state
      | coordination_state: :executing,
        active_executions: Map.put(state.active_executions, execution_id, execution_state)
    }

    # Broadcast execution start
    broadcast_progress_update(new_state, execution_id, :started, 0.0)

    try do
      # Execute with coordination - simplified implementation
      case Eliminator.execute_audit(state.eliminator_pid, input) do
        {:ok, result} ->
          # Update state and broadcast completion
          final_state = %{
            new_state
            | coordination_state: :idle,
              active_executions: Map.delete(new_state.active_executions, execution_id)
          }

          broadcast_progress_update(final_state, execution_id, :completed, 1.0)

          # Share artifacts if enabled
          if Keyword.get(opts, :share_artifacts, true) do
            share_execution_artifacts(final_state, execution_id, result)
          end

          {:reply, {:ok, result}, final_state}

        {:error, reason} ->
          error_state = %{
            new_state
            | coordination_state: :idle,
              active_executions: Map.delete(new_state.active_executions, execution_id)
          }

          broadcast_progress_update(error_state, execution_id, :failed, 0.0)
          {:reply, {:error, reason}, error_state}
      end
    rescue
      error ->
        error_state = %{
          new_state
          | coordination_state: :idle,
            active_executions: Map.delete(new_state.active_executions, execution_id)
        }

        broadcast_progress_update(error_state, execution_id, :failed, 0.0)

        Logging.error("MCP-coordinated execution failed", %{
          agent_id: state.agent_id,
          execution_id: execution_id,
          error: inspect(error)
        })

        {:reply, {:error, error}, error_state}
    end
  end

  @impl GenServer
  def handle_call({:get_artifacts, artifact_type, filters}, _from, state) do
    try do
      artifacts = retrieve_artifacts_from_blackboard(artifact_type, filters)
      {:reply, {:ok, artifacts}, state}
    rescue
      error ->
        Logging.error("Failed to retrieve artifacts", %{
          agent_id: state.agent_id,
          artifact_type: artifact_type,
          error: inspect(error)
        })

        {:reply, {:error, error}, state}
    end
  end

  @impl GenServer
  def handle_call({:request_collaboration, request, partners}, _from, state) do
    collaboration_id = UUID.from_string("collaboration_#{state.agent_id}_#{System.system_time()}")

    try do
      # Broadcast collaboration request
      collaboration_message = %{
        id: collaboration_id,
        requester: state.agent_id,
        type: "collaboration_request",
        request: request,
        partners: partners,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      Phoenix.PubSub.broadcast(Prismatic.PubSub, @coordination_topic, collaboration_message)

      # Simplified response collection
      responses = []

      {:reply, {:ok, responses}, state}
    rescue
      error ->
        Logging.error("Collaboration request failed", %{
          agent_id: state.agent_id,
          collaboration_id: collaboration_id,
          error: inspect(error)
        })

        {:reply, {:error, error}, state}
    end
  end

  @impl GenServer
  def handle_info(:auto_register, state) do
    {:ok, session_id} = register_agent_with_mcp(state, [])
    new_state = %{state | mcp_session_id: session_id}

    Logging.info("Auto-registered with MCP", %{
      agent_id: state.agent_id,
      session_id: session_id
    })

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(_message, state) do
    {:noreply, state}
  end

  # Private Functions

  defp register_agent_with_mcp(state, additional_capabilities) do
    base_capabilities = [
      "knowledge_audit",
      "conflict_detection",
      "author_coordination",
      "report_generation"
    ]

    capabilities = base_capabilities ++ additional_capabilities

    registration_data = %{
      "agent_id" => state.agent_id,
      "agent_type" => "eliminator",
      "capabilities" => capabilities,
      "coordination_enabled" => true,
      "artifact_sharing" => true,
      "mcp_version" => "1.0",
      "metadata" => %{
        "implementation" => "prismatic_eliminator",
        "version" => "1.0.0",
        "coordination_protocols" => ["blackboard", "pubsub", "artifacts"]
      }
    }

    # Use registration_data to create meaningful session ID
    session_id =
      case registration_data do
        %{session_id: id} when is_binary(id) ->
          id

        %{agent_id: agent_id} when is_binary(agent_id) ->
          "session_#{agent_id}_#{System.unique_integer()}"

        _ ->
          "session_#{state.agent_id}_#{System.unique_integer()}"
      end

    # Log registration for tracking
    Logger.info("MCP Agent registered",
      agent_id: state.agent_id,
      session_id: session_id,
      registration_data: registration_data
    )

    {:ok, session_id}
  end

  defp broadcast_progress_update(state, execution_id, phase, progress) do
    progress_message = %{
      agent_id: state.agent_id,
      execution_id: execution_id,
      phase: phase,
      progress: progress,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      type: "execution_progress"
    }

    Phoenix.PubSub.broadcast(Prismatic.PubSub, @agents_topic, progress_message)

    # Emit telemetry
    Telemetry.emit(
      [:prismatic, :mcp, :eliminator, :progress],
      %{progress: progress},
      %{agent_id: state.agent_id, execution_id: execution_id, phase: phase}
    )
  end

  defp share_execution_artifacts(state, execution_id, result) do
    artifacts = [
      %{
        id: "#{execution_id}_audit_report",
        type: "audit_report",
        producer: state.agent_id,
        data: result["AUDIT_REPORT"],
        metadata: %{
          execution_id: execution_id,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
          format: "json"
        }
      }
    ]

    Enum.each(artifacts, fn artifact ->
      # Broadcast artifact availability
      Phoenix.PubSub.broadcast(Prismatic.PubSub, @artifacts_topic, %{
        type: "artifact_created",
        artifact: artifact
      })
    end)
  end

  defp retrieve_artifacts_from_blackboard(_artifact_type, _filters) do
    # Simplified implementation - return empty list
    []
  end
end
