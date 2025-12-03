defmodule Prismatic.Agents.Runtime.AgentCoordinator do
  @moduledoc """
  Agent Coordinator for managing enhanced agent lifecycle and coordination.

  The Agent Coordinator is a central registry and supervisor for all enhanced agents
  in the Living AI Society. It handles:

  - **Agent Registration** - Register and track all agents
  - **Lifecycle Management** - Start, stop, restart agents
  - **Discovery** - Find agents by ID, capability, or society
  - **Health Monitoring** - Track agent health and modalities
  - **Load Balancing** - Distribute tasks across agents
  - **Society Integration** - Coordinate agent societies

  ## Architecture

  - **GenServer** - Central coordination process
  - **DynamicSupervisor** - Supervises individual agent processes
  - **Registry** - Agent discovery via Registry
  - **ETS** - Fast agent metadata lookup
  - **PubSub** - Real-time coordination events

  ## Usage

      # Start coordinator
      {:ok, _pid} = AgentCoordinator.start_link([])

      # Register and start an agent
      {:ok, agent_pid} = AgentCoordinator.start_agent(%{
        agent_id: "analyst-001",
        llm_provider: :claude,
        capabilities: [:analysis, :research],
        modalities: [
          %{id: :focus, value: 0.8},
          %{id: :energy, value: 1.0}
        ]
      })

      # Find agents by capability
      {:ok, agents} = AgentCoordinator.find_agents_by_capability(:analysis)

      # Delegate task to best available agent
      {:ok, result} = AgentCoordinator.delegate_task(:analysis, task_data)

      # Get all agents in a society
      {:ok, agents} = AgentCoordinator.get_society_agents("epistemic-lab")
  """

  use GenServer
  require Logger

  alias Prismatic.Agents.Runtime.EnhancedAgent
  alias Prismatic.Modalities.Engine

  @ets_table :agent_coordinator_registry
  @supervisor_name Prismatic.Agents.Runtime.AgentSupervisor

  # Client API

  @doc """
  Starts the Agent Coordinator.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Starts a new enhanced agent.
  """
  @spec start_agent(map()) :: {:ok, pid()} | {:error, term()}
  def start_agent(agent_config) do
    GenServer.call(__MODULE__, {:start_agent, agent_config}, 30_000)
  end

  @doc """
  Stops an agent.
  """
  @spec stop_agent(String.t()) :: :ok | {:error, term()}
  def stop_agent(agent_id) do
    GenServer.call(__MODULE__, {:stop_agent, agent_id}, 30_000)
  end

  @doc """
  Gets information about an agent.
  """
  @spec get_agent_info(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_agent_info(agent_id) do
    case :ets.lookup(@ets_table, agent_id) do
      [{_key, info}] -> {:ok, info}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Lists all active agents.
  """
  @spec list_agents() :: [map()]
  def list_agents do
    :ets.tab2list(@ets_table)
    |> Enum.map(fn {_key, info} -> info end)
  end

  @doc """
  Finds agents by capability.
  """
  @spec find_agents_by_capability(atom()) :: {:ok, [map()]}
  def find_agents_by_capability(capability) do
    agents =
      :ets.tab2list(@ets_table)
      |> Enum.map(fn {_key, info} -> info end)
      |> Enum.filter(fn agent ->
        capability in (Map.get(agent, :capabilities) || [])
      end)

    {:ok, agents}
  end

  @doc """
  Gets all agents in a society.
  """
  @spec get_society_agents(String.t()) :: {:ok, [map()]}
  def get_society_agents(society_id) do
    agents =
      :ets.tab2list(@ets_table)
      |> Enum.map(fn {_key, info} -> info end)
      |> Enum.filter(fn agent ->
        society_id in (Map.get(agent, :societies) || [])
      end)

    {:ok, agents}
  end

  @doc """
  Delegates a task to the best available agent with given capability.
  """
  @spec delegate_task(atom(), map()) :: {:ok, any()} | {:error, term()}
  def delegate_task(capability, task_data) do
    GenServer.call(__MODULE__, {:delegate_task, capability, task_data}, 60_000)
  end

  # Server Callbacks

  @impl GenServer
  def init(_opts) do
    # Create ETS table for agent registry
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    # Start DynamicSupervisor for agents
    {:ok, supervisor} =
      DynamicSupervisor.start_link(
        strategy: :one_for_one,
        name: @supervisor_name
      )

    Logger.info("Agent Coordinator started")

    {:ok, %{supervisor: supervisor, agents: %{}}}
  end

  @impl GenServer
  def handle_call({:start_agent, config}, _from, state) do
    agent_id = Map.get(config, :agent_id) || generate_agent_id()

    # Prepare agent spec
    agent_spec = {
      EnhancedAgent,
      agent_id: agent_id,
      llm_provider: Map.get(config, :llm_provider, :claude),
      modalities: Map.get(config, :modalities) || [],
      societies: Map.get(config, :societies) || [],
      metadata: Map.get(config, :metadata) || %{}
    }

    case DynamicSupervisor.start_child(state.supervisor, agent_spec) do
      {:ok, pid} ->
        # Register in ETS
        agent_info = %{
          agent_id: agent_id,
          pid: pid,
          llm_provider: Map.get(config, :llm_provider),
          capabilities: Map.get(config, :capabilities, []),
          societies: Map.get(config, :societies, []),
          status: :active,
          started_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        :ets.insert(@ets_table, {agent_id, agent_info})

        # Broadcast agent started event
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "agents:system",
          {:agent_started, agent_info}
        )

        # Update state
        new_state = put_in(state, [:agents, agent_id], pid)

        Logger.info("Started agent #{agent_id}")

        {:reply, {:ok, pid}, new_state}

      {:error, reason} = error ->
        Logger.error("Failed to start agent #{agent_id}: #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:stop_agent, agent_id}, _from, state) do
    case Map.get(state.agents, agent_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      pid ->
        # Stop the agent process
        DynamicSupervisor.terminate_child(state.supervisor, pid)

        # Remove from ETS
        :ets.delete(@ets_table, agent_id)

        # Broadcast agent stopped event
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "agents:system",
          {:agent_stopped, %{agent_id: agent_id}}
        )

        # Update state
        new_state = update_in(state, [:agents], &Map.delete(&1, agent_id))

        Logger.info("Stopped agent #{agent_id}")

        {:reply, :ok, new_state}
    end
  end

  @impl GenServer
  def handle_call({:delegate_task, capability, task_data}, _from, state) do
    # Find best agent for the task
    case find_best_agent_for_task(capability) do
      {:ok, agent_id, agent_pid} ->
        Logger.info("Delegating #{capability} task to agent #{agent_id}")

        # Execute task
        result = EnhancedAgent.execute_task(agent_pid, task_data)

        {:reply, result, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_info({:DOWN, _ref, :process, pid, reason}, state) do
    # Handle agent process crash
    agent_id =
      Enum.find_value(state.agents, fn {id, agent_pid} ->
        if agent_pid == pid, do: id
      end)

    if agent_id do
      Logger.warning("Agent #{agent_id} crashed: #{inspect(reason)}")

      # Remove from registry
      :ets.delete(@ets_table, agent_id)

      # Update state
      new_state = update_in(state, [:agents], &Map.delete(&1, agent_id))

      {:noreply, new_state}
    else
      {:noreply, state}
    end
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("Agent Coordinator received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private Functions

  defp generate_agent_id do
    "agent-#{System.unique_integer([:positive, :monotonic])}"
  end

  defp find_best_agent_for_task(capability) do
    # Find all agents with the capability
    {:ok, candidates} = find_agents_by_capability(capability)

    case candidates do
      [] ->
        {:error, :no_capable_agent}

      agents ->
        # Score agents based on modalities and load
        scored_agents =
          Enum.map(agents, fn agent ->
            score = calculate_agent_score(agent)
            {agent, score}
          end)

        # Select agent with highest score
        {best_agent, _score} = Enum.max_by(scored_agents, fn {_agent, score} -> score end)

        case Registry.lookup(Prismatic.AgentRegistry, best_agent.agent_id) do
          [{pid, _}] -> {:ok, best_agent.agent_id, pid}
          [] -> {:error, :agent_not_found}
        end
    end
  end

  defp calculate_agent_score(agent) do
    # Get agent modalities
    modalities =
      case Engine.get_agent_modalities(agent.agent_id) do
        {:ok, mods} -> mods
        {:error, _} -> []
      end

    # Calculate score based on modalities
    energy = get_modality_value(modalities, :energy, 1.0)
    focus = get_modality_value(modalities, :focus, 1.0)
    stress = get_modality_value(modalities, :stress, 0.0)

    # Higher energy and focus, lower stress = better score
    energy * 0.4 + focus * 0.4 + (1.0 - stress) * 0.2
  end

  defp get_modality_value(modalities, modality_id, default) do
    case Enum.find(modalities, &(&1.id == modality_id)) do
      nil -> default
      modality -> modality.value
    end
  end
end
