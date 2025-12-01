defmodule PrismaticAgents.Mycelium do
  @moduledoc """
  Mycelial network coordination for Prismatic Agents.

  Provides a distributed coordination layer inspired by mycelial networks in nature,
  enabling agents to discover, communicate, and coordinate with each other through
  a decentralized pub/sub architecture.

  ## Architecture

  The Mycelium module implements a bio-inspired coordination pattern:

  - **Agents as Nodes** - Each agent is a network node with unique capabilities
  - **Connections as Hyphae** - Dynamic peer-to-peer connections between agents
  - **Messages as Nutrients** - Information flows through the network
  - **Discovery as Growth** - Agents discover and connect to relevant peers

  ## Features

  - Agent discovery and registration
  - Capability-based routing
  - Multi-agent coordination workflows
  - Distributed task delegation
  - Network health monitoring

  ## Usage

      # Announce agent to the network
      Mycelium.announce_agent("osint-specialist", %{
        capabilities: [:osint, :web_scraping, :analysis]
      })

      # Find agents with specific capabilities
      {:ok, agents} = Mycelium.find_agents([:osint, :correlation])

      # Coordinate multi-agent task
      {:ok, result} = Mycelium.coordinate_task([
        {:osint, "osint-specialist", %{target: "example.com"}},
        {:correlate, "correlation-agent", %{sources: :previous}}
      ])

      # Signal agent departure
      Mycelium.agent_departing("osint-specialist")

  ## Network State

  The mycelial network maintains:
  - Active agent registry (ETS-backed)
  - Capability index for fast lookup
  - Connection topology graph
  - Message routing tables
  - Health status per agent
  """

  use GenServer

  require Logger

  @type agent_id :: String.t() | atom()
  @type capabilities :: [atom()]
  @type agent_state :: map()
  @type coordination_request :: term()
  @type network_stats :: map()

  ## Client API

  @doc """
  Starts the Mycelium coordination server.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Announces an agent's presence to the mycelial network.

  The agent becomes discoverable by other agents and can participate in
  coordination workflows.

  ## Parameters

  - `agent_id` - Unique agent identifier
  - `state` - Agent state including capabilities, metadata, etc.

  ## Examples

      iex> Mycelium.announce_agent("osint-specialist", %{
      ...>   capabilities: [:osint, :web_scraping],
      ...>   status: :active
      ...> })
      :ok
  """
  @spec announce_agent(agent_id(), agent_state()) :: :ok
  def announce_agent(agent_id, state) do
    GenServer.cast(__MODULE__, {:announce, agent_id, state})
  end

  @doc """
  Signals that an agent is departing from the network.

  Removes the agent from the active registry and updates routing tables.

  ## Examples

      iex> Mycelium.agent_departing("osint-specialist")
      :ok
  """
  @spec agent_departing(agent_id()) :: :ok
  def agent_departing(agent_id) do
    GenServer.cast(__MODULE__, {:departing, agent_id})
  end

  @doc """
  Finds agents with specific capabilities.

  Returns a list of agent IDs that match all requested capabilities.

  ## Examples

      iex> Mycelium.find_agents([:osint, :correlation])
      {:ok, ["osint-specialist", "intel-analyst"]}
  """
  @spec find_agents(capabilities()) :: {:ok, [agent_id()]} | {:error, term()}
  def find_agents(capabilities) do
    GenServer.call(__MODULE__, {:find_agents, capabilities})
  end

  @doc """
  Retrieves network statistics and health information.

  ## Examples

      iex> Mycelium.network_stats()
      {:ok, %{
        total_agents: 105,
        active_connections: 234,
        message_throughput: 1523.5,
        avg_latency_ms: 12.3
      }}
  """
  @spec network_stats() :: {:ok, network_stats()}
  def network_stats do
    GenServer.call(__MODULE__, :network_stats)
  end

  @doc """
  Coordinates a multi-agent task workflow.

  Executes a sequence of tasks across multiple agents, passing results
  between stages.

  ## Examples

      iex> Mycelium.coordinate_task([
      ...>   {:gather, "osint-specialist", %{target: "example.com"}},
      ...>   {:analyze, "correlation-agent", %{data: :previous}}
      ...> ])
      {:ok, %{status: :completed, results: [...]}}
  """
  @spec coordinate_task([{atom(), agent_id(), map()}]) :: {:ok, term()} | {:error, term()}
  def coordinate_task(workflow) do
    GenServer.call(__MODULE__, {:coordinate, workflow}, 60_000)
  end

  ## Server Callbacks

  @impl GenServer
  def init(_opts) do
    # Initialize ETS tables for agent registry
    agents_table = :ets.new(:mycelium_agents, [
      :set,
      :public,
      :named_table,
      read_concurrency: true,
      write_concurrency: true
    ])

    capabilities_table = :ets.new(:mycelium_capabilities, [
      :bag,
      :public,
      :named_table,
      read_concurrency: true
    ])

    state = %{
      agents: agents_table,
      capabilities: capabilities_table,
      connections: %{},
      message_count: 0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("Mycelium network initialized")

    {:ok, state}
  end

  @impl GenServer
  def handle_cast({:announce, agent_id, agent_state}, state) do
    normalized_id = normalize_agent_id(agent_id)

    # Store agent in registry
    :ets.insert(:mycelium_agents, {normalized_id, agent_state, DateTime.utc_now() |> DateTime.truncate(:second)})

    # Index capabilities
    capabilities = Map.get(agent_state, :capabilities, [])

    Enum.each(capabilities, fn capability ->
      :ets.insert(:mycelium_capabilities, {capability, normalized_id})
    end)

    Logger.debug("Agent announced: #{normalized_id}, capabilities: #{inspect(capabilities)}")

    {:noreply, state}
  end

  @impl GenServer
  def handle_cast({:departing, agent_id}, state) do
    normalized_id = normalize_agent_id(agent_id)

    # Remove from agent registry
    case :ets.lookup(:mycelium_agents, normalized_id) do
      [{^normalized_id, agent_state, _timestamp}] ->
        # Remove capability indexes
        capabilities = Map.get(agent_state, :capabilities, [])

        Enum.each(capabilities, fn capability ->
          :ets.match_delete(:mycelium_capabilities, {capability, normalized_id})
        end)

        :ets.delete(:mycelium_agents, normalized_id)

        Logger.debug("Agent departed: #{normalized_id}")

      [] ->
        Logger.debug("Agent departure ignored (not registered): #{normalized_id}")
    end

    {:noreply, state}
  end

  @impl GenServer
  def handle_call({:find_agents, capabilities}, _from, state) do
    # Find agents that have ALL requested capabilities
    matching_agents =
      capabilities
      |> Enum.map(fn capability ->
        :ets.lookup(:mycelium_capabilities, capability)
        |> Enum.map(fn {_cap, agent_id} -> agent_id end)
        |> MapSet.new()
      end)
      |> case do
        [] ->
          []

        [first | rest] ->
          Enum.reduce(rest, first, &MapSet.intersection/2)
          |> MapSet.to_list()
      end

    {:reply, {:ok, matching_agents}, state}
  end

  @impl GenServer
  def handle_call(:network_stats, _from, state) do
    total_agents = :ets.info(:mycelium_agents, :size) || 0

    stats = %{
      total_agents: total_agents,
      active_connections: map_size(state.connections),
      message_count: state.message_count,
      uptime_seconds: DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at),
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl GenServer
  def handle_call({:coordinate, workflow}, _from, state) do
    # TODO(AGENT-7059): Implement multi-agent workflow coordination [priority:low]
    # For now, return stub response

    Logger.debug("Coordination workflow requested: #{inspect(workflow)}")

    result = %{
      status: :not_implemented,
      message: "Multi-agent coordination workflow not yet implemented",
      workflow: workflow
    }

    {:reply, {:ok, result}, state}
  end

  ## Private Functions

  @spec normalize_agent_id(agent_id()) :: String.t()
  defp normalize_agent_id(agent_id) when is_atom(agent_id) do
    Atom.to_string(agent_id)
  end

  defp normalize_agent_id(agent_id) when is_binary(agent_id) do
    agent_id
  end

  defp normalize_agent_id(agent_id) do
    inspect(agent_id)
  end
end
