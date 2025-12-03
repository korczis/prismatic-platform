defmodule Prismatic.Cortex.Registry do
  @moduledoc """
  Registry for managing cognitive agents in the Cortex subsystem.

  This module provides a central registry for tracking all active agents,
  their status, and metadata. It uses an ETS table for efficient concurrent
  access and integrates with the Blackboard for coordination.
  """

  use GenServer
  require Logger

  alias Prismatic.Cortex.Types.AgentMeta

  @table_name :cortex_agent_registry

  # Client API

  @doc """
  Starts the Registry GenServer.

  ## Options
    * `:name` - The name to register the process under (optional)

  ## Examples

      iex> {:ok, pid} = Prismatic.Cortex.Registry.start_link()
      iex> is_pid(pid)
      true
  """
  @spec start_link(Keyword.t()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: Map.get(opts, :name) || __MODULE__)
  end

  @doc """
  Retrieves all registered agents.

  ## Examples

      iex> Prismatic.Cortex.Registry.all()
      [
        %Prismatic.Cortex.Types.AgentMeta{
          id: :quality_gate,
          name: "Quality Gatekeeper",
          status: :running
        }
      ]
  """
  @spec all() :: list(AgentMeta.t())
  def all do
    GenServer.call(__MODULE__, :all, 30_000)
  end

  @doc """
  Retrieves a specific agent by ID.

  ## Examples

      iex> Prismatic.Cortex.Registry.get(:quality_gate)
      {:ok, %Prismatic.Cortex.Types.AgentMeta{id: :quality_gate, name: "Quality Gatekeeper"}}

      iex> Prismatic.Cortex.Registry.get(:unknown)
      {:error, :not_found}
  """
  @spec get(atom()) :: {:ok, AgentMeta.t()} | {:error, :not_found}
  def get(agent_id) do
    GenServer.call(__MODULE__, {:get, agent_id}, 30_000)
  end

  @doc """
  Registers a new agent or updates an existing one.

  ## Examples

      iex> agent = %Prismatic.Cortex.Types.AgentMeta{id: :test, name: "Test Agent"}
      iex> Prismatic.Cortex.Registry.register(:test, agent)
      :ok
  """
  @spec register(atom(), AgentMeta.t()) :: :ok | {:error, term()}
  def register(agent_id, %AgentMeta{} = agent_meta) do
    GenServer.call(__MODULE__, {:register, agent_id, agent_meta}, 30_000)
  end

  @doc """
  Updates the status of an existing agent.

  ## Examples

      iex> Prismatic.Cortex.Registry.update_status(:quality_gate, :running)
      :ok

      iex> Prismatic.Cortex.Registry.update_status(:unknown, :running)
      {:error, :not_found}
  """
  @spec update_status(atom(), AgentMeta.status()) :: :ok | {:error, :not_found}
  def update_status(agent_id, status) when status in [:running, :idle, :failed] do
    GenServer.call(__MODULE__, {:update_status, agent_id, status}, 30_000)
  end

  @doc """
  Updates the last action timestamp for an agent.

  ## Examples

      iex> Prismatic.Cortex.Registry.update_last_action(:quality_gate, DateTime.utc_now() |> DateTime.truncate(:second))
      :ok
  """
  @spec update_last_action(atom(), DateTime.t()) :: :ok | {:error, :not_found}
  def update_last_action(agent_id, timestamp) do
    GenServer.call(__MODULE__, {:update_last_action, agent_id, timestamp}, 30_000)
  end

  @doc """
  Removes an agent from the registry.

  ## Examples

      iex> Prismatic.Cortex.Registry.unregister(:test_agent)
      :ok
  """
  @spec unregister(atom()) :: :ok
  def unregister(agent_id) do
    GenServer.call(__MODULE__, {:unregister, agent_id}, 30_000)
  end

  @doc """
  Gets the current registry statistics.

  ## Examples

      iex> Prismatic.Cortex.Registry.stats()
      %{
        total: 3,
        running: 2,
        idle: 1,
        failed: 0
      }
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS table for efficient concurrent access
    :ets.new(@table_name, [:set, :protected, :named_table, {:read_concurrency, true}])

    # Initialize with core agents
    initial_agents = [
      AgentMeta.new(:decider, "Cognitive Decider", status: :idle),
      AgentMeta.new(:executor, "Decision Executor", status: :idle),
      AgentMeta.new(:observer, "Metrics Observer", status: :idle)
    ]

    Enum.each(initial_agents, fn agent ->
      :ets.insert(@table_name, {agent.id, agent})
    end)

    # Register on Blackboard
    register_on_blackboard(initial_agents)

    # Emit telemetry event
    :telemetry.execute(
      [:cortex, :registry, :initialized],
      %{agent_count: length(initial_agents)},
      %{agents: Enum.map(initial_agents, & &1.id)}
    )

    Logger.info("Cortex Registry initialized with #{length(initial_agents)} agents")

    state = %{
      start_time: DateTime.utc_now() |> DateTime.truncate(:second),
      table: @table_name
    }

    {:ok, state}
  end

  @impl true
  def handle_call(:all, _from, state) do
    agents =
      :ets.tab2list(state.table)
      |> Enum.map(fn {_id, agent} -> agent end)
      |> Enum.sort_by(& &1.id)

    {:reply, agents, state}
  end

  @impl true
  def handle_call({:get, agent_id}, _from, state) do
    case :ets.lookup(state.table, agent_id) do
      [{^agent_id, agent}] -> {:reply, {:ok, agent}, state}
      [] -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:register, agent_id, %AgentMeta{} = agent_meta}, _from, state) do
    agent_with_id = %{agent_meta | id: agent_id}
    :ets.insert(state.table, {agent_id, agent_with_id})

    # Update Blackboard
    update_blackboard(state)

    # Emit telemetry
    :telemetry.execute(
      [:cortex, :registry, :agent_registered],
      %{},
      %{agent_id: agent_id, agent_name: agent_with_id.name}
    )

    Logger.debug("Registered agent: #{agent_id} (#{agent_with_id.name})")

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:update_status, agent_id, status}, _from, state) do
    case :ets.lookup(state.table, agent_id) do
      [{^agent_id, agent}] ->
        updated_agent = %{agent | status: status}
        :ets.insert(state.table, {agent_id, updated_agent})

        # Emit telemetry
        :telemetry.execute(
          [:cortex, :registry, :status_updated],
          %{},
          %{agent_id: agent_id, status: status}
        )

        # Update Blackboard
        update_blackboard(state)

        Logger.debug("Updated agent #{agent_id} status to #{status}")
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:update_last_action, agent_id, timestamp}, _from, state) do
    case :ets.lookup(state.table, agent_id) do
      [{^agent_id, agent}] ->
        updated_agent = %{agent | last_action: timestamp}
        :ets.insert(state.table, {agent_id, updated_agent})

        # Update Blackboard
        update_blackboard(state)

        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:unregister, agent_id}, _from, state) do
    :ets.delete(state.table, agent_id)

    # Update Blackboard
    update_blackboard(state)

    # Emit telemetry
    :telemetry.execute(
      [:cortex, :registry, :agent_unregistered],
      %{},
      %{agent_id: agent_id}
    )

    Logger.debug("Unregistered agent: #{agent_id}")

    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    agents = :ets.tab2list(state.table) |> Enum.map(fn {_id, agent} -> agent end)

    stats = %{
      total: length(agents),
      running: Enum.count(agents, &(&1.status == :running)),
      idle: Enum.count(agents, &(&1.status == :idle)),
      failed: Enum.count(agents, &(&1.status == :failed))
    }

    {:reply, stats, state}
  end

  # Private Functions

  defp register_on_blackboard(agents) do
    try do
      # Check if Blackboard module exists
      if Code.ensure_loaded?(Prismatic.Blackboard) do
        frame = %{
          id: "cortex:registry",
          type: :cortex_registry,
          content: %{
            agents: Enum.map(agents, & &1.id),
            status: :ready,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          }
        }

        Prismatic.Blackboard.post_frame(frame)
        Logger.debug("Registered Cortex Registry on Blackboard")
      else
        Logger.debug("Blackboard not available, skipping registration")
      end
    rescue
      error ->
        Logger.debug("Could not register on Blackboard: #{inspect(error)}")
    end
  end

  defp update_blackboard(state) do
    try do
      if Code.ensure_loaded?(Prismatic.Blackboard) do
        agents = :ets.tab2list(state.table) |> Enum.map(fn {_id, agent} -> agent end)

        frame = %{
          id: "cortex:registry",
          type: :cortex_registry,
          content: %{
            agents: Enum.map(agents, fn a -> {a.id, a.status} end),
            stats: %{
              total: length(agents),
              running: Enum.count(agents, &(&1.status == :running)),
              idle: Enum.count(agents, &(&1.status == :idle)),
              failed: Enum.count(agents, &(&1.status == :failed))
            },
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          }
        }

        Prismatic.Blackboard.update_frame("cortex:registry", frame)
      end
    rescue
      _error ->
        # Silently ignore Blackboard errors
        :ok
    end
  end
end
