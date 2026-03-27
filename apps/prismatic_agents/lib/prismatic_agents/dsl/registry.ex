defmodule PrismaticAgents.DSL.Registry do
  @moduledoc """
  ETS-backed registry for compile-time agent definitions.

  Agents are automatically registered via @after_compile when modules
  use PrismaticAgents.DSL.

  ## Examples

      iex> PrismaticAgents.DSL.Registry.list() |> length() >= 0
      true

  """

  use GenServer
  require Logger

  @table :prismatic_agent_dsl_registry

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register an agent definition from a compiled module.
  """
  @spec register(PrismaticAgents.DSL.AgentDefinition.t(), module()) :: :ok
  def register(agent_def, source_module) do
    ensure_table()

    :ets.insert(@table, {
      agent_def.id,
      %{
        definition: agent_def,
        source_module: source_module,
        registered_at: DateTime.utc_now()
      }
    })

    :ok
  end

  @doc """
  List all registered agent definitions.
  """
  @spec list() :: [PrismaticAgents.DSL.AgentDefinition.t()]
  def list do
    ensure_table()

    @table
    |> :ets.tab2list()
    |> Enum.map(fn {_id, entry} -> entry.definition end)
    |> Enum.sort_by(& &1.id)
  end

  @doc """
  Get an agent by ID.
  """
  @spec get(atom()) :: {:ok, PrismaticAgents.DSL.AgentDefinition.t()} | {:error, :not_found}
  def get(id) do
    ensure_table()

    case :ets.lookup(@table, id) do
      [{^id, entry}] -> {:ok, entry.definition}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Find agents by capability.
  """
  @spec find_by_capability(atom()) :: [PrismaticAgents.DSL.AgentDefinition.t()]
  def find_by_capability(capability) do
    list()
    |> Enum.filter(&(capability in &1.capabilities))
  end

  @doc """
  Find agents by tier.
  """
  @spec find_by_tier(atom()) :: [PrismaticAgents.DSL.AgentDefinition.t()]
  def find_by_tier(tier) do
    list()
    |> Enum.filter(&(&1.tier == tier))
  end

  @doc """
  Count of registered agents.
  """
  @spec count() :: non_neg_integer()
  def count do
    ensure_table()
    :ets.info(@table, :size)
  end

  # GenServer callbacks

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    ensure_table()
    {:ok, %{}}
  end

  @spec ensure_table() :: atom()
  defp ensure_table do
    case :ets.whereis(@table) do
      :undefined ->
        :ets.new(@table, [:set, :public, :named_table, read_concurrency: true])

      _ ->
        @table
    end
  end
end
