defmodule PrismaticAgents.McpCoordinator do
  @moduledoc """
  MCP-Agent Coordinator - Seamless integration between Agent ecosystem and MCP infrastructure.

  This module provides a unified bridge between the 187+ agent ecosystem and the MCP (Model Context Protocol)
  infrastructure, enabling real-time coordination, state synchronization, and workflow management.

  ## Features

  - **Agent-MCP Registration**: Automatic agent registration in MCP Blackboard
  - **Real-time Synchronization**: Bidirectional state sync between agents and MCP
  - **Workflow Integration**: Native MCP support for agent workflows
  - **Tool Coordination**: Complete tool coordination via MCP ecosystem
  - **Performance Monitoring**: MCP-based performance metrics and health monitoring

  ## Architecture

      ┌─────────────────────────────────────────────────────────────┐
      │               PrismaticAgents.McpCoordinator                │
      │                                                             │
      │  ┌───────────────┐    ┌─────────────────┐    ┌───────────┐ │
      │  │ Agent Registry│◄──►│ MCP Blackboard  │◄──►│ Workflows │ │
      │  │               │    │                 │    │           │ │
      │  └───────────────┘    └─────────────────┘    └───────────┘ │
      │           ▲                     ▲                     ▲    │
      │           │                     │                     │    │
      │           ▼                     ▼                     ▼    │
      │  ┌───────────────┐    ┌─────────────────┐    ┌───────────┐ │
      │  │  187+ Agents  │    │   Claude Tools  │    │ External  │ │
      │  │               │    │                 │    │ MCP Svrs  │ │
      │  └───────────────┘    └─────────────────┘    └───────────┘ │
      └─────────────────────────────────────────────────────────────┘

  ## Usage

      # Start MCP coordinator
      {:ok, pid} = PrismaticAgents.McpCoordinator.start_link()

      # Register agent in MCP ecosystem
      :ok = PrismaticAgents.McpCoordinator.register_agent(agent_id, capabilities, metadata)

      # Coordinate task with MCP tracking
      {:ok, result} = PrismaticAgents.McpCoordinator.coordinate_task(
        task: :code_review,
        agents: ["qa_specialist", "security_expert"],
        mcp_tracking: true
      )

      # Get real-time agent status from MCP
      {:ok, status} = PrismaticAgents.McpCoordinator.get_agent_status(agent_id)

      # Sync workflow state to MCP
      :ok = PrismaticAgents.McpCoordinator.sync_workflow_state(workflow_id, state)
  """

  use GenServer
  require Logger

  # @registry_name __MODULE__  # Reserved for future registry integration
  @blackboard_agents_frame "agents"
  @blackboard_tasks_frame "tasks"
  @blackboard_workflows_frame "workflows"
  @blackboard_coordination_frame "coordinations"

  # Client API

  @doc "Start the MCP coordinator"
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Register an agent in the MCP ecosystem"
  @spec register_agent(String.t(), [String.t()], map()) :: :ok | {:error, term()}
  def register_agent(agent_id, capabilities, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:register_agent, agent_id, capabilities, metadata}, 30_000)
  end

  @doc "Unregister an agent from the MCP ecosystem"
  @spec unregister_agent(String.t()) :: :ok | {:error, term()}
  def unregister_agent(agent_id) do
    GenServer.call(__MODULE__, {:unregister_agent, agent_id}, 30_000)
  end

  @doc "Coordinate a task with MCP tracking and integration"
  @spec coordinate_task(keyword()) :: {:ok, term()} | {:error, term()}
  def coordinate_task(opts) do
    GenServer.call(__MODULE__, {:coordinate_task, opts}, :timer.minutes(10))
  end

  @doc "Get agent status from MCP Blackboard"
  @spec get_agent_status(String.t()) :: {:ok, map()} | {:error, term()}
  def get_agent_status(agent_id) do
    GenServer.call(__MODULE__, {:get_agent_status, agent_id}, 30_000)
  end

  @doc "Get all registered agents from MCP"
  @spec list_mcp_agents() :: {:ok, [map()]} | {:error, term()}
  def list_mcp_agents do
    GenServer.call(__MODULE__, :list_mcp_agents, 30_000)
  end

  @doc "Sync workflow state to MCP Blackboard"
  @spec sync_workflow_state(String.t(), map()) :: :ok | {:error, term()}
  def sync_workflow_state(workflow_id, state) do
    GenServer.call(__MODULE__, {:sync_workflow_state, workflow_id, state}, 30_000)
  end

  @doc "Update agent metrics in MCP"
  @spec update_agent_metrics(String.t(), map()) :: :ok | {:error, term()}
  def update_agent_metrics(agent_id, metrics) do
    GenServer.cast(__MODULE__, {:update_agent_metrics, agent_id, metrics})
  end

  @doc "Get comprehensive MCP ecosystem status"
  @spec get_ecosystem_status() :: {:ok, map()} | {:error, term()}
  def get_ecosystem_status do
    GenServer.call(__MODULE__, :get_ecosystem_status, 30_000)
  end

  # GenServer Implementation

  @impl true
  def init(_opts) do
    coordinator_id = "mcp-coordinator-#{:rand.uniform(100000)}"

    state = %{
      coordinator_id: coordinator_id,
      registered_agents: MapSet.new(),
      active_coordinations: %{},
      metrics: %{
        registrations: 0,
        coordinations: 0,
        sync_operations: 0
      },
      started_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    # Register coordinator itself in MCP Blackboard (graceful failure)
    case register_coordinator_in_mcp(coordinator_id) do
      :ok ->
        Logger.info("MCP Coordinator registered in Blackboard: #{coordinator_id}")
      {:error, reason} ->
        Logger.warning("MCP Coordinator could not register in Blackboard: #{inspect(reason)}")
    end

    # Setup periodic health sync
    schedule_health_sync()

    Logger.info("MCP Coordinator started: #{coordinator_id}")

    {:ok, state}
  end

  @impl true
  def handle_call({:register_agent, agent_id, capabilities, metadata}, _from, state) do
    Logger.info("Registering agent in MCP: #{agent_id} with capabilities: #{inspect(capabilities)}")

    agent_data = %{
      agent_id: agent_id,
      type: "prismatic_agent",
      capabilities: capabilities,
      metadata: metadata,
      status: :active,
      registered_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      last_heartbeat: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      metrics: %{
        tasks_completed: 0,
        total_duration_ms: 0,
        success_rate: 1.0,
        errors: []
      }
    }

    case store_in_mcp_blackboard(@blackboard_agents_frame, agent_id, agent_data) do
      :ok ->
        new_state = %{
          state |
          registered_agents: MapSet.put(state.registered_agents, agent_id),
          metrics: Map.update!(state.metrics, :registrations, &(&1 + 1))
        }

        Logger.debug("Agent #{agent_id} successfully registered in MCP ecosystem")
        {:reply, :ok, new_state}

      {:error, reason} ->
        Logger.error("Failed to register agent #{agent_id} in MCP: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:unregister_agent, agent_id}, _from, state) do
    case remove_from_mcp_blackboard(@blackboard_agents_frame, agent_id) do
      :ok ->
        new_state = %{
          state |
          registered_agents: MapSet.delete(state.registered_agents, agent_id)
        }

        Logger.debug("Agent #{agent_id} unregistered from MCP ecosystem")
        {:reply, :ok, new_state}

      {:error, reason} ->
        Logger.error("Failed to unregister agent #{agent_id} from MCP: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:coordinate_task, opts}, _from, state) do
    task = Keyword.get(opts, :task)
    agents = Keyword.get(opts, :agents, [])
    mcp_tracking = Keyword.get(opts, :mcp_tracking, true)
    priority = Keyword.get(opts, :priority, :normal)

    coordination_id = "coord-mcp-#{:rand.uniform(100000)}"

    Logger.info("Starting MCP-tracked coordination: #{coordination_id} for task: #{inspect(task)}")

    coordination_data = %{
      coordination_id: coordination_id,
      task: task,
      agents: agents,
      priority: priority,
      status: :initializing,
      started_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      mcp_tracking: mcp_tracking,
      results: %{},
      errors: []
    }

    # Store coordination in MCP Blackboard
    case store_in_mcp_blackboard(@blackboard_coordination_frame, coordination_id, coordination_data) do
      :ok ->
        # Execute coordination with MCP integration
        result = execute_mcp_coordination(coordination_id, opts, state)

        new_state = %{
          state |
          active_coordinations: Map.put(state.active_coordinations, coordination_id, coordination_data),
          metrics: Map.update!(state.metrics, :coordinations, &(&1 + 1))
        }

        {:reply, result, new_state}

      {:error, reason} ->
        Logger.error("Failed to start MCP coordination: #{inspect(reason)}")
        {:reply, {:error, {:mcp_coordination_failed, reason}}, state}
    end
  end

  @impl true
  def handle_call({:get_agent_status, agent_id}, _from, state) do
    case get_from_mcp_blackboard(@blackboard_agents_frame, agent_id) do
      {:ok, agent_data} ->
        {:reply, {:ok, agent_data}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:list_mcp_agents, _from, state) do
    case list_from_mcp_blackboard(@blackboard_agents_frame) do
      {:ok, agents} ->
        {:reply, {:ok, agents}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:sync_workflow_state, workflow_id, workflow_state}, _from, state) do
    workflow_data = Map.merge(workflow_state, %{
      workflow_id: workflow_id,
      synchronized_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      coordinator_id: state.coordinator_id
    })

    case store_in_mcp_blackboard(@blackboard_workflows_frame, workflow_id, workflow_data) do
      :ok ->
        new_state = %{
          state |
          metrics: Map.update!(state.metrics, :sync_operations, &(&1 + 1))
        }

        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_ecosystem_status, _from, state) do
    ecosystem_status = %{
      coordinator_id: state.coordinator_id,
      registered_agents: MapSet.size(state.registered_agents),
      active_coordinations: map_size(state.active_coordinations),
      metrics: state.metrics,
      started_at: state.started_at,
      uptime_seconds: DateTime.diff(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), state.started_at, :second),
      mcp_blackboard_status: get_mcp_blackboard_health(),
      frames: %{
        agents: get_frame_count(@blackboard_agents_frame),
        tasks: get_frame_count(@blackboard_tasks_frame),
        workflows: get_frame_count(@blackboard_workflows_frame),
        coordinations: get_frame_count(@blackboard_coordination_frame)
      }
    }

    {:reply, {:ok, ecosystem_status}, state}
  end

  @impl true
  def handle_cast({:update_agent_metrics, agent_id, metrics}, state) do
    if MapSet.member?(state.registered_agents, agent_id) do
      case update_agent_in_mcp(agent_id, %{
        metrics: metrics,
        last_heartbeat: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }) do
        :ok ->
          Logger.debug("Agent metrics updated in MCP: #{agent_id}")

        {:error, reason} ->
          Logger.warning("Failed to update agent metrics in MCP: #{inspect(reason)}")
      end
    end

    {:noreply, state}
  end

  @impl true
  def handle_info(:health_sync, state) do
    # Periodic health sync with MCP Blackboard
    perform_health_sync(state)
    schedule_health_sync()
    {:noreply, state}
  end

  # Private Functions

  defp register_coordinator_in_mcp(coordinator_id) do
    coordinator_data = %{
      type: "mcp_coordinator",
      status: :active,
      capabilities: ["agent_registration", "task_coordination", "workflow_synchronization"],
      started_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      registered_agents: 0,
      active_coordinations: 0
    }

    case store_in_mcp_blackboard(@blackboard_agents_frame, coordinator_id, coordinator_data) do
      :ok -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp execute_mcp_coordination(coordination_id, opts, _state) do
    try do
      # Update coordination status to running
      update_coordination_status(coordination_id, :running)

      # Get the actual coordination logic from the orchestrator
      task = Keyword.get(opts, :task)
      agents = Keyword.get(opts, :agents, [])

      # Use existing orchestrator for actual coordination
      result = if Code.ensure_loaded?(PrismaticAgents.Coordination.Orchestrator) do
        try do
          PrismaticAgents.Coordination.Orchestrator.coordinate(agents, %{task: task})
        rescue
          _ -> {:error, :orchestrator_call_failed}
        end
      else
        {:error, :orchestrator_not_available}
      end

      # Update coordination with result
      case result do
        {:ok, coordination_result} ->
          update_coordination_status(coordination_id, :completed, coordination_result)
          {:ok, %{coordination_id: coordination_id, result: coordination_result}}

        {:error, reason} ->
          update_coordination_status(coordination_id, :failed, %{error: reason})
          {:error, {:coordination_failed, reason}}
      end

    rescue
      error ->
        update_coordination_status(coordination_id, :error, %{error: error})
        {:error, {:coordination_exception, error}}
    end
  end

  defp update_coordination_status(coordination_id, status, result \\ nil) do
    updates = case result do
      nil -> %{status: status, updated_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)}
      _ -> %{status: status, updated_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), result: result}
    end

    update_in_mcp_blackboard(@blackboard_coordination_frame, coordination_id, updates)
  end

  defp schedule_health_sync do
    Process.send_after(self(), :health_sync, :timer.seconds(30))
  end

  defp perform_health_sync(state) do
    # Update coordinator status in MCP
    coordinator_data = %{
      status: :active,
      last_heartbeat: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      registered_agents: MapSet.size(state.registered_agents),
      active_coordinations: map_size(state.active_coordinations),
      metrics: state.metrics
    }

    update_in_mcp_blackboard(@blackboard_agents_frame, state.coordinator_id, coordinator_data)
  end

  # MCP Blackboard Helper Functions

  defp store_in_mcp_blackboard(frame, key, data) do
    case PrismaticKernel.MCPSafe.blackboard_put(frame, key, data, ttl: 86_400) do
      {:ok, _entry} -> :ok
      {:error, :mcp_disabled} -> {:error, :mcp_disabled}
      {:error, :blackboard_not_running} -> {:error, :blackboard_not_running}
      {:error, reason} -> {:error, reason}
    end
  end

  defp get_from_mcp_blackboard(frame, key) do
    case PrismaticKernel.MCPSafe.blackboard_get(frame, key) do
      {:ok, entry} when is_map(entry) and is_map_key(entry, :value) ->
        {:ok, entry.value}
      {:ok, value} ->
        {:ok, value}
      {:error, :mcp_disabled} -> {:error, :mcp_disabled}
      {:error, :blackboard_not_running} -> {:error, :blackboard_not_running}
      {:error, reason} -> {:error, reason}
    end
  end

  defp list_from_mcp_blackboard(frame) do
    case PrismaticKernel.MCPSafe.blackboard_query(frame, %{limit: 1000}) do
      {:ok, entries} when is_list(entries) ->
        values = Enum.map(entries, fn
          %{value: value} -> value
          entry -> entry
        end)
        {:ok, values}
      {:ok, entries} ->
        {:ok, entries}
      {:error, :mcp_disabled} -> {:error, :mcp_disabled}
      {:error, :blackboard_not_running} -> {:error, :blackboard_not_running}
      {:error, reason} -> {:error, reason}
    end
  end

  defp update_in_mcp_blackboard(frame, key, updates) do
    # Implement update as get-modify-put pattern using safe wrapper
    case PrismaticKernel.MCPSafe.blackboard_get(frame, key) do
      {:ok, %{value: current_data}} ->
        updated_data = Map.merge(current_data, updates)
        case PrismaticKernel.MCPSafe.blackboard_put(frame, key, updated_data) do
          {:ok, _} -> :ok
          {:error, reason} -> {:error, reason}
        end

      {:ok, current_data} when is_map(current_data) ->
        updated_data = Map.merge(current_data, updates)
        case PrismaticKernel.MCPSafe.blackboard_put(frame, key, updated_data) do
          {:ok, _} -> :ok
          {:error, reason} -> {:error, reason}
        end

      {:error, :not_found} ->
        # Key doesn't exist, create with updates
        case PrismaticKernel.MCPSafe.blackboard_put(frame, key, updates) do
          {:ok, _} -> :ok
          {:error, reason} -> {:error, reason}
        end

      {:error, :mcp_disabled} -> {:error, :mcp_disabled}
      {:error, :blackboard_not_running} -> {:error, :blackboard_not_running}
      {:error, reason} -> {:error, reason}
    end
  end

  defp remove_from_mcp_blackboard(frame, key) do
    case PrismaticKernel.MCPSafe.blackboard_delete(frame, key) do
      :ok -> :ok
      {:error, :mcp_disabled} -> {:error, :mcp_disabled}
      {:error, :blackboard_not_running} -> {:error, :blackboard_not_running}
      {:error, reason} -> {:error, reason}
    end
  end

  defp update_agent_in_mcp(agent_id, updates) do
    update_in_mcp_blackboard(@blackboard_agents_frame, agent_id, updates)
  end

  defp get_mcp_blackboard_health do
    case PrismaticKernel.MCPSafe.blackboard_stats() do
      {:ok, _stats} -> :healthy
      {:error, :mcp_disabled} -> :mcp_disabled
      {:error, :blackboard_not_running} -> :not_available
      {:error, _reason} -> :unhealthy
    end
  end

  defp get_frame_count(frame) do
    case PrismaticKernel.MCPSafe.blackboard_frame_stats(frame) do
      {:ok, stats} -> Map.get(stats, :count, 0)
      {:error, :mcp_disabled} -> 0
      {:error, :blackboard_not_running} -> 0
      {:error, _reason} -> 0
    end
  end
end
