defmodule PrismaticAgents.Capability.Registry do
  @moduledoc """
  ETS-backed registry for agent capabilities.

  Tracks agent capabilities, metadata, and execution statistics
  to enable intelligent task routing.

  ## Data Structure

  Each agent entry contains:
  - `agent_id` - Unique agent identifier
  - `capabilities` - List of capabilities (e.g., ["osint", "analysis"])
  - `metadata` - Additional agent metadata
  - `stats` - Execution statistics (success count, avg duration, etc.)
  """

  use GenServer

  require Logger

  @table_name :capability_registry
  @stats_table :capability_stats

  @doc """
  Starts the Capability Registry.
  """
  @spec start_link(term()) :: GenServer.on_start()
  def start_link(init_arg) do
    GenServer.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @doc """
  Registers an agent with its capabilities.
  """
  @spec register(String.t(), [String.t()], map()) :: :ok
  def register(agent_id, capabilities, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:register, agent_id, capabilities, metadata})
  end

  @doc """
  Unregisters an agent.
  """
  @spec unregister(String.t()) :: :ok
  def unregister(agent_id) do
    GenServer.call(__MODULE__, {:unregister, agent_id})
  end

  @doc """
  Finds agents that have all the required capabilities.
  """
  @spec find_by_capabilities([String.t()]) :: [map()]
  def find_by_capabilities(required_capabilities) do
    GenServer.call(__MODULE__, {:find_by_capabilities, required_capabilities})
  end

  @doc """
  Gets agent information by ID.
  """
  @spec get(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get(agent_id) do
    case :ets.lookup(@table_name, agent_id) do
      [{^agent_id, capabilities, metadata}] ->
        stats = get_stats(agent_id)
        {:ok, %{agent_id: agent_id, capabilities: capabilities, metadata: metadata, stats: stats}}

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Records execution statistics for an agent.
  """
  @spec record_execution(String.t(), :success | :error, non_neg_integer()) :: :ok
  def record_execution(agent_id, result, duration_ms) do
    GenServer.cast(__MODULE__, {:record_execution, agent_id, result, duration_ms})
  end

  @doc """
  Lists all registered agents.
  """
  @spec list_all() :: [map()]
  def list_all do
    GenServer.call(__MODULE__, :list_all)
  end

  # Server callbacks

  @impl true
  def init(_init_arg) do
    # Create ETS tables
    :ets.new(@table_name, [:set, :public, :named_table, read_concurrency: true])
    :ets.new(@stats_table, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true])

    Logger.info("[Capability.Registry] Started successfully")

    :telemetry.execute(
      [:prismatic_agents, :capability_registry, :started],
      %{count: 1},
      %{}
    )

    {:ok, %{}}
  end

  @impl true
  def handle_call({:register, agent_id, capabilities, metadata}, _from, state) do
    :ets.insert(@table_name, {agent_id, capabilities, metadata})

    # Initialize stats if not present
    case :ets.lookup(@stats_table, agent_id) do
      [] ->
        :ets.insert(@stats_table, {agent_id, 0, 0, 0, 0})

      _ ->
        :ok
    end

    :telemetry.execute(
      [:prismatic_agents, :capability_registry, :agent_registered],
      %{count: 1},
      %{agent_id: agent_id, capabilities: capabilities}
    )

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:unregister, agent_id}, _from, state) do
    :ets.delete(@table_name, agent_id)
    :ets.delete(@stats_table, agent_id)
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:find_by_capabilities, required_capabilities}, _from, state) do
    required_set = MapSet.new(required_capabilities)

    agents =
      :ets.tab2list(@table_name)
      |> Enum.filter(fn {_id, caps, _meta} ->
        agent_caps = MapSet.new(caps)
        MapSet.subset?(required_set, agent_caps)
      end)
      |> Enum.map(fn {id, caps, meta} ->
        stats = get_stats(id)
        %{agent_id: id, capabilities: caps, metadata: meta, stats: stats}
      end)

    {:reply, agents, state}
  end

  @impl true
  def handle_call(:list_all, _from, state) do
    agents =
      :ets.tab2list(@table_name)
      |> Enum.map(fn {id, caps, meta} ->
        stats = get_stats(id)
        %{agent_id: id, capabilities: caps, metadata: meta, stats: stats}
      end)

    {:reply, agents, state}
  end

  @impl true
  def handle_cast({:record_execution, agent_id, result, duration_ms}, state) do
    case :ets.lookup(@stats_table, agent_id) do
      [{^agent_id, success_count, error_count, total_duration, execution_count}] ->
        new_stats =
          case result do
            :success ->
              {agent_id, success_count + 1, error_count, total_duration + duration_ms, execution_count + 1}

            :error ->
              {agent_id, success_count, error_count + 1, total_duration + duration_ms, execution_count + 1}
          end

        :ets.insert(@stats_table, new_stats)

        :telemetry.execute(
          [:prismatic_agents, :capability_registry, :execution_recorded],
          %{duration: duration_ms},
          %{agent_id: agent_id, result: result}
        )

      [] ->
        # Agent not registered, initialize stats
        initial =
          case result do
            :success -> {agent_id, 1, 0, duration_ms, 1}
            :error -> {agent_id, 0, 1, duration_ms, 1}
          end

        :ets.insert(@stats_table, initial)
    end

    {:noreply, state}
  end

  defp get_stats(agent_id) do
    case :ets.lookup(@stats_table, agent_id) do
      [{^agent_id, success_count, error_count, total_duration, execution_count}] ->
        avg_duration = if execution_count > 0, do: total_duration / execution_count, else: 0

        success_rate =
          if execution_count > 0, do: success_count / execution_count, else: 1.0

        %{
          success_count: success_count,
          error_count: error_count,
          total_duration: total_duration,
          execution_count: execution_count,
          avg_duration: avg_duration,
          success_rate: success_rate
        }

      [] ->
        %{
          success_count: 0,
          error_count: 0,
          total_duration: 0,
          execution_count: 0,
          avg_duration: 0,
          success_rate: 1.0
        }
    end
  end
end
