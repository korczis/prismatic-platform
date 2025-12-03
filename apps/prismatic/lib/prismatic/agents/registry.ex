defmodule Prismatic.Agents.Registry do
  @moduledoc """
  Agent registry for managing and discovering agents in the Prismatic Platform.

  Provides centralized agent registration, discovery, and metadata management
  integrated with the MCP coordination protocol.
  """

  use GenServer
  require Logger

  @registry_table :agent_registry
  @type agent_id :: String.t()
  @type agent_type :: atom()

  defstruct [
    :ets_table,
    :agents,
    :last_updated
  ]

  # Client API

  @doc """
  Start the agent registry GenServer.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  List all registered agents.

  Returns a list of agent metadata maps.

  ## Examples

      iex> Prismatic.Agents.Registry.list_agents()
      [
        %{id: "agent-1", type: :strategic_command, status: :active, capabilities: [...]},
        %{id: "agent-2", type: :tactical_command, status: :active, capabilities: [...]}
      ]
  """
  @spec list_agents() :: [map()]
  def list_agents do
    GenServer.call(__MODULE__, :list_agents, 1_000)
  end

  @doc """
  Get agent metadata by agent ID.

  ## Examples

      iex> Prismatic.Agents.Registry.get_agent("agent-1")
      {:ok, %{id: "agent-1", type: :strategic_command, status: :active}}

      iex> Prismatic.Agents.Registry.get_agent("nonexistent")
      {:error, :not_found}
  """
  @spec get_agent(agent_id()) :: {:ok, map()} | {:error, :not_found}
  def get_agent(agent_id) do
    GenServer.call(__MODULE__, {:get_agent, agent_id}, 1_000)
  end

  @doc """
  Get agent process PID by agent ID.

  ## Examples

      iex> Prismatic.Agents.Registry.get_agent_pid("agent-1")
      {:ok, #PID<0.123.0>}

      iex> Prismatic.Agents.Registry.get_agent_pid("nonexistent")
      {:error, :not_found}
  """
  @spec get_agent_pid(agent_id()) :: {:ok, pid()} | {:error, :not_found}
  def get_agent_pid(agent_id) do
    GenServer.call(__MODULE__, {:get_agent_pid, agent_id}, 1_000)
  end

  @doc """
  Register a new agent in the registry.

  ## Parameters

    * `agent_id` - Unique agent identifier
    * `metadata` - Agent metadata map with type, capabilities, etc.

  ## Examples

      iex> Prismatic.Agents.Registry.register_agent("agent-1", %{
      ...>   type: :strategic_command,
      ...>   capabilities: [:planning, :coordination],
      ...>   pid: self()
      ...> })
      :ok
  """
  @spec register_agent(agent_id(), map()) :: :ok | {:error, term()}
  def register_agent(agent_id, metadata) do
    GenServer.call(__MODULE__, {:register_agent, agent_id, metadata}, 5_000)
  end

  @doc """
  Unregister an agent from the registry.

  ## Examples

      iex> Prismatic.Agents.Registry.unregister_agent("agent-1")
      :ok
  """
  @spec unregister_agent(agent_id()) :: :ok
  def unregister_agent(agent_id) do
    GenServer.call(__MODULE__, {:unregister_agent, agent_id}, 5_000)
  end

  @doc """
  Find agents by type.

  ## Examples

      iex> Prismatic.Agents.Registry.find_by_type(:strategic_command)
      [%{id: "agent-1", type: :strategic_command, ...}]
  """
  @spec find_by_type(agent_type()) :: [map()]
  def find_by_type(agent_type) do
    GenServer.call(__MODULE__, {:find_by_type, agent_type}, 1_000)
  end

  @doc """
  Find agents by capability.

  ## Examples

      iex> Prismatic.Agents.Registry.find_by_capability(:planning)
      [%{id: "agent-1", capabilities: [:planning, :coordination], ...}]
  """
  @spec find_by_capability(atom()) :: [map()]
  def find_by_capability(capability) do
    GenServer.call(__MODULE__, {:find_by_capability, capability}, 1_000)
  end

  @doc """
  Update agent status.

  ## Examples

      iex> Prismatic.Agents.Registry.update_status("agent-1", :busy)
      :ok
  """
  @spec update_status(agent_id(), atom()) :: :ok | {:error, :not_found}
  def update_status(agent_id, status) do
    GenServer.call(__MODULE__, {:update_status, agent_id, status}, 5_000)
  end

  @doc """
  Get the total count of registered agents.

  ## Examples

      iex> Prismatic.Agents.Registry.get_agent_count()
      5
  """
  @spec get_agent_count() :: non_neg_integer()
  def get_agent_count do
    GenServer.call(__MODULE__, :get_agent_count, 1_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS table for fast agent lookup
    ets_table =
      :ets.new(@registry_table, [
        :set,
        :named_table,
        :public,
        read_concurrency: true
      ])

    state = %__MODULE__{
      ets_table: ets_table,
      agents: %{},
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Load persisted agents if available
    state = load_persisted_agents(state)

    Logger.info("Agent Registry started with #{map_size(state.agents)} agents")

    {:ok, state}
  end

  @impl true
  def handle_call(:list_agents, _from, state) do
    agents = Map.values(state.agents)
    {:reply, agents, state}
  end

  @impl true
  def handle_call({:get_agent, agent_id}, _from, state) do
    case Map.get(state.agents, agent_id) do
      nil -> {:reply, {:error, :not_found}, state}
      agent -> {:reply, {:ok, agent}, state}
    end
  end

  @impl true
  def handle_call({:get_agent_pid, agent_id}, _from, state) do
    case Map.get(state.agents, agent_id) do
      nil -> {:reply, {:error, :not_found}, state}
      agent -> {:reply, {:ok, agent.pid}, state}
    end
  end

  @impl true
  def handle_call({:register_agent, agent_id, metadata}, _from, state) do
    agent_data =
      metadata
      |> Map.put(:id, agent_id)
      |> Map.put_new(:status, :active)
      |> Map.put_new(:registered_at, DateTime.utc_now() |> DateTime.truncate(:second))

    # Store in ETS for fast lookup
    :ets.insert(@registry_table, {agent_id, agent_data})

    # Store in state
    state = %{state | agents: Map.put(state.agents, agent_id, agent_data)}

    Logger.info("Registered agent: #{agent_id} (#{Map.get(metadata, :type)})")

    # Broadcast registration event via MCP
    broadcast_agent_event(:registered, agent_data)

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:unregister_agent, agent_id}, _from, state) do
    # Remove from ETS
    :ets.delete(@registry_table, agent_id)

    # Remove from state
    state = %{state | agents: Map.delete(state.agents, agent_id)}

    Logger.info("Unregistered agent: #{agent_id}")

    # Broadcast unregistration event via MCP
    broadcast_agent_event(:unregistered, %{id: agent_id})

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:find_by_type, agent_type}, _from, state) do
    agents =
      state.agents
      |> Map.values()
      |> Enum.filter(fn agent -> agent.type == agent_type end)

    {:reply, agents, state}
  end

  @impl true
  def handle_call({:find_by_capability, capability}, _from, state) do
    agents =
      state.agents
      |> Map.values()
      |> Enum.filter(fn agent ->
        capabilities = Map.get(agent, :capabilities, [])
        capability in capabilities
      end)

    {:reply, agents, state}
  end

  @impl true
  def handle_call({:update_status, agent_id, status}, _from, state) do
    case Map.get(state.agents, agent_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      agent ->
        updated_agent = Map.put(agent, :status, status)

        # Update ETS
        :ets.insert(@registry_table, {agent_id, updated_agent})

        # Update state
        state = %{state | agents: Map.put(state.agents, agent_id, updated_agent)}

        {:reply, :ok, state}
    end
  end

  @impl true
  def handle_call(:get_agent_count, _from, state) do
    count = map_size(state.agents)
    {:reply, count, state}
  end

  # Private Functions

  defp load_persisted_agents(state) do
    # Agent persistence is INTENTIONALLY in-memory only for the agent registry.
    # This design decision provides fast registration/lookup without database overhead.
    #
    # RATIONALE:
    # 1. Agent registry is a coordination mechanism, not a data store
    # 2. Agents can re-register on startup (idempotent registration)
    # 3. Database persistence exists in separate schemas:
    #    - PrismaticWeb.Agents.Schema.AgentRegistry (agent metadata)
    #    - PrismaticWeb.Agents.Schema.AgentExecution (execution history)
    #    - PrismaticWeb.Agents.Schema.AgentMetric (performance metrics)
    # 4. In-memory registry provides millisecond lookup latency vs 10-50ms DB queries
    #
    # For durability, use the schema modules above for agent history and analytics.
    state
  end

  defp broadcast_agent_event(event_type, agent_data) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mcp:agents",
      {:agent_event, event_type, agent_data}
    )
  end
end
