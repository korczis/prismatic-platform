defmodule AIAD.Network.Manager do
  @moduledoc """
  Network Manager for AIAD agent discovery, registry, and health monitoring.

  The Manager maintains a centralized registry of all active agents in the network,
  tracks their health and load status, and provides agent discovery by capability.

  ## Features

  - **Agent Registry**: ETS-based registry for fast lookups
  - **Capability Discovery**: Find agents by required capabilities
  - **Load Balancing**: Intelligent agent selection based on load metrics
  - **Health Monitoring**: Periodic health checks and circuit breaker integration
  - **Network Topology**: Manage agent connections and network structure

  ## Usage

      # Start manager
      {:ok, pid} = AIAD.Network.Manager.start_link()

      # Register agent
      :ok = AIAD.Network.Manager.register_agent(
        "email-intel.v1",
        capabilities: ["email_breach_lookup", "email_reputation"],
        roles: ["osint", "intelligence"],
        network_address: %{type: :local, address: inspect(self())}
      )

      # Discover agents by capability
      {:ok, agents} = AIAD.Network.Manager.find_agents_by_capability("email_breach_lookup")

      # Select best agent based on load
      {:ok, agent_id} = AIAD.Network.Manager.select_agent(
        capabilities: ["email_breach_lookup"],
        strategy: :load_balanced
      )

      # Get agent health
      {:ok, health} = AIAD.Network.Manager.get_agent_health("email-intel.v1")

      # Unregister agent
      :ok = AIAD.Network.Manager.unregister_agent("email-intel.v1")
  """

  use GenServer
  require Logger

  alias AIAD.Network.Protocol

  @registry_table :aiad_network_registry
  @health_check_interval :timer.seconds(30)

  @type agent_entry :: %{
    agent_id: String.t(),
    version: String.t(),
    capabilities: [String.t()],
    roles: [String.t()],
    status: :online | :offline | :busy | :degraded,
    health: health_status(),
    load: load_metrics(),
    network_address: network_address(),
    last_seen: DateTime.t(),
    metadata: map()
  }

  @type health_status :: %{
    status: :healthy | :degraded | :unhealthy,
    last_check: DateTime.t(),
    error_rate: float(),
    latency_ms: integer()
  }

  @type load_metrics :: %{
    cpu_percent: float(),
    memory_mb: integer(),
    active_tasks: integer(),
    queue_depth: integer(),
    capacity: float()
  }

  @type network_address :: %{
    type: :local | :remote | :mcp,
    address: String.t()
  }

  @type state :: %{
    registry_table: atom(),
    health_check_timer: reference() | nil,
    stats: map()
  }

  ## Client API

  @doc """
  Start the Network Manager.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register an agent in the network.

  ## Options

  - `:capabilities` - List of capability strings (required)
  - `:roles` - List of role strings (required)
  - `:network_address` - Network address map (required)
  - `:metadata` - Additional metadata (optional)
  """
  @spec register_agent(String.t(), keyword()) :: :ok | {:error, term()}
  def register_agent(agent_id, opts) do
    GenServer.call(__MODULE__, {:register_agent, agent_id, opts})
  end

  @doc """
  Unregister an agent from the network.
  """
  @spec unregister_agent(String.t()) :: :ok
  def unregister_agent(agent_id) do
    GenServer.call(__MODULE__, {:unregister_agent, agent_id})
  end

  @doc """
  Find agents by required capability.

  Returns list of agent IDs that have the specified capability.
  """
  @spec find_agents_by_capability(String.t()) :: {:ok, [String.t()]} | {:error, :not_found}
  def find_agents_by_capability(capability) do
    GenServer.call(__MODULE__, {:find_by_capability, capability})
  end

  @doc """
  Find agents by multiple capabilities (AND logic).

  Returns agents that have ALL specified capabilities.
  """
  @spec find_agents_by_capabilities([String.t()]) :: {:ok, [String.t()]} | {:error, :not_found}
  def find_agents_by_capabilities(capabilities) when is_list(capabilities) do
    GenServer.call(__MODULE__, {:find_by_capabilities, capabilities})
  end

  @doc """
  Select best agent based on strategy.

  ## Strategies

  - `:round_robin` - Simple round-robin selection
  - `:load_balanced` - Select agent with lowest load (default)
  - `:random` - Random selection

  ## Options

  - `:capabilities` - Required capabilities (optional)
  - `:roles` - Required roles (optional)
  - `:strategy` - Selection strategy (default: :load_balanced)
  """
  @spec select_agent(keyword()) :: {:ok, String.t()} | {:error, :no_agents_available}
  def select_agent(opts \\ []) do
    GenServer.call(__MODULE__, {:select_agent, opts})
  end

  @doc """
  Get agent entry from registry.
  """
  @spec get_agent(String.t()) :: {:ok, agent_entry()} | {:error, :not_found}
  def get_agent(agent_id) do
    case :ets.lookup(@registry_table, agent_id) do
      [{^agent_id, entry}] -> {:ok, entry}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Get agent health status.
  """
  @spec get_agent_health(String.t()) :: {:ok, health_status()} | {:error, :not_found}
  def get_agent_health(agent_id) do
    case get_agent(agent_id) do
      {:ok, entry} -> {:ok, entry.health}
      error -> error
    end
  end

  @doc """
  Update agent health after health check.
  """
  @spec update_agent_health(String.t(), health_status()) :: :ok | {:error, :not_found}
  def update_agent_health(agent_id, health) do
    GenServer.call(__MODULE__, {:update_health, agent_id, health})
  end

  @doc """
  Update agent load metrics.
  """
  @spec update_agent_load(String.t(), load_metrics()) :: :ok | {:error, :not_found}
  def update_agent_load(agent_id, load) do
    GenServer.call(__MODULE__, {:update_load, agent_id, load})
  end

  @doc """
  List all registered agents.
  """
  @spec list_agents() :: [agent_entry()]
  def list_agents do
    GenServer.call(__MODULE__, :list_agents)
  end

  @doc """
  Get network statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  ## GenServer Callbacks

  @impl GenServer
  def init(_opts) do
    Logger.info("Starting AIAD Network Manager")

    # Create ETS table for agent registry
    :ets.new(@registry_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    # Schedule periodic health checks
    timer = Process.send_after(self(), :health_check, @health_check_interval)

    state = %{
      registry_table: @registry_table,
      health_check_timer: timer,
      stats: %{
        agents_registered: 0,
        agents_unregistered: 0,
        health_checks_performed: 0,
        agent_selections: 0
      }
    }

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:register_agent, agent_id, opts}, _from, state) do
    Logger.info("Registering agent: #{agent_id}")

    [agent_name, version] = String.split(agent_id, ".", parts: 2)

    entry = %{
      agent_id: agent_id,
      version: version,
      capabilities: Keyword.fetch!(opts, :capabilities),
      roles: Keyword.fetch!(opts, :roles),
      status: :online,
      health: %{
        status: :healthy,
        last_check: DateTime.utc_now() |> DateTime.truncate(:second),
        error_rate: 0.0,
        latency_ms: 0
      },
      load: %{
        cpu_percent: 0.0,
        memory_mb: 0,
        active_tasks: 0,
        queue_depth: 0,
        capacity: 1.0
      },
      network_address: Keyword.fetch!(opts, :network_address),
      last_seen: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: Keyword.get(opts, :metadata, %{})
    }

    :ets.insert(@registry_table, {agent_id, entry})

    # Emit telemetry
    :telemetry.execute(
      [:aiad, :network, :agent, :registered],
      %{},
      %{agent_id: agent_id, capabilities: entry.capabilities, roles: entry.roles}
    )

    new_state = update_in(state.stats.agents_registered, &(&1 + 1))
    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call({:unregister_agent, agent_id}, _from, state) do
    Logger.info("Unregistering agent: #{agent_id}")

    :ets.delete(@registry_table, agent_id)

    # Emit telemetry
    :telemetry.execute(
      [:aiad, :network, :agent, :unregistered],
      %{},
      %{agent_id: agent_id}
    )

    new_state = update_in(state.stats.agents_unregistered, &(&1 + 1))
    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call({:find_by_capability, capability}, _from, state) do
    agents = :ets.foldl(fn {agent_id, entry}, acc ->
      if capability in entry.capabilities and entry.status == :online do
        [agent_id | acc]
      else
        acc
      end
    end, [], @registry_table)

    result = if agents == [], do: {:error, :not_found}, else: {:ok, agents}
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:find_by_capabilities, capabilities}, _from, state) do
    agents = :ets.foldl(fn {agent_id, entry}, acc ->
      if Enum.all?(capabilities, &(&1 in entry.capabilities)) and entry.status == :online do
        [agent_id | acc]
      else
        acc
      end
    end, [], @registry_table)

    result = if agents == [], do: {:error, :not_found}, else: {:ok, agents}
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:select_agent, opts}, _from, state) do
    capabilities = Keyword.get(opts, :capabilities, [])
    roles = Keyword.get(opts, :roles, [])
    strategy = Keyword.get(opts, :strategy, :load_balanced)

    # Find candidate agents
    candidates = :ets.foldl(fn {agent_id, entry}, acc ->
      capabilities_match = capabilities == [] or Enum.all?(capabilities, &(&1 in entry.capabilities))
      roles_match = roles == [] or Enum.any?(roles, &(&1 in entry.roles))
      is_online = entry.status == :online

      if capabilities_match and roles_match and is_online do
        [{agent_id, entry} | acc]
      else
        acc
      end
    end, [], @registry_table)

    result = case candidates do
      [] ->
        {:error, :no_agents_available}

      _ ->
        selected = apply_selection_strategy(candidates, strategy)

        # Emit telemetry
        :telemetry.execute(
          [:aiad, :network, :agent, :selected],
          %{candidates_count: length(candidates)},
          %{agent_id: selected, strategy: strategy}
        )

        {:ok, selected}
    end

    new_state = update_in(state.stats.agent_selections, &(&1 + 1))
    {:reply, result, new_state}
  end

  @impl GenServer
  def handle_call({:update_health, agent_id, health}, _from, state) do
    case :ets.lookup(@registry_table, agent_id) do
      [{^agent_id, entry}] ->
        updated_entry = %{entry | health: health, last_seen: DateTime.utc_now() |> DateTime.truncate(:second)}
        :ets.insert(@registry_table, {agent_id, updated_entry})
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call({:update_load, agent_id, load}, _from, state) do
    case :ets.lookup(@registry_table, agent_id) do
      [{^agent_id, entry}] ->
        updated_entry = %{entry | load: load, last_seen: DateTime.utc_now() |> DateTime.truncate(:second)}
        :ets.insert(@registry_table, {agent_id, updated_entry})
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call(:list_agents, _from, state) do
    agents = :ets.foldl(fn {_agent_id, entry}, acc -> [entry | acc] end, [], @registry_table)
    {:reply, agents, state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    agent_count = :ets.info(@registry_table, :size)
    stats = Map.put(state.stats, :current_agents, agent_count)
    {:reply, stats, state}
  end

  @impl GenServer
  def handle_info(:health_check, state) do
    Logger.debug("Performing periodic health checks")

    # Perform health checks for all agents
    health_check_count = perform_health_checks()

    # Schedule next health check
    timer = Process.send_after(self(), :health_check, @health_check_interval)

    new_state = state
      |> put_in([:health_check_timer], timer)
      |> update_in([:stats, :health_checks_performed], &(&1 + health_check_count))

    {:noreply, new_state}
  end

  ## Private Helpers

  defp apply_selection_strategy(candidates, :random) do
    {agent_id, _entry} = Enum.random(candidates)
    agent_id
  end

  defp apply_selection_strategy(candidates, :round_robin) do
    # Simple round-robin (first in list for now, could track counter)
    {agent_id, _entry} = List.first(candidates)
    agent_id
  end

  defp apply_selection_strategy(candidates, :load_balanced) do
    # Select agent with highest capacity (lowest load)
    {agent_id, _entry} = Enum.max_by(candidates, fn {_id, entry} -> entry.load.capacity end)
    agent_id
  end

  defp perform_health_checks do
    # For each online agent, perform lightweight health check
    :ets.foldl(fn {agent_id, entry}, acc ->
      if entry.status == :online do
        # Simple health check: verify last_seen is recent
        time_diff = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), entry.last_seen, :second)

        if time_diff > 300 do
          # Haven't seen agent in 5 minutes, mark as degraded
          Logger.warning("Agent #{agent_id} hasn't been seen in #{time_diff}s, marking as degraded")

          updated_health = %{entry.health | status: :degraded}
          updated_entry = %{entry | health: updated_health, status: :degraded}
          :ets.insert(@registry_table, {agent_id, updated_entry})
        end

        acc + 1
      else
        acc
      end
    end, 0, @registry_table)
  end
end
