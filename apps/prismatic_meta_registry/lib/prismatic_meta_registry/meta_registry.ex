defmodule PrismaticMetaRegistry.MetaRegistry do
  @moduledoc """
  Central GenServer providing unified access to all 700+ registered platform entities.

  Aggregates from:
  - PrismaticOsintCore.ToolRegistry (157+ OSINT tools)
  - PrismaticAcademy.TopicRegistry (20 topics)
  - PrismaticDd.SourceRegistry (4+ DD sources)
  - Direct MetaPattern registrations (future systems)

  ## ETS Tables

  - `:meta_entities`     - Primary: {type, slug} -> Entity.t()
  - `:meta_capabilities` - Index: capability_atom -> [{type, slug}]
  - `:meta_tags`         - Index: tag_string -> [{type, slug}]
  - `:meta_dependencies` - Graph: {type, slug} -> [dependency_slugs]

  ## Performance

  All reads go directly to ETS (read_concurrency: true).
  GenServer only handles writes and cross-registry discovery.
  """

  use GenServer

  alias PrismaticMetaRegistry.Entity

  require Logger

  @entities_table :meta_entities
  @capabilities_table :meta_capabilities
  @tags_table :meta_tags
  @dependencies_table :meta_dependencies

  @refresh_interval to_timeout(minute: 5)

  ## Public API — all reads are direct ETS, no GenServer bottleneck

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Register an entity from a direct MetaPattern implementor."
  @spec register_entity(module(), map()) :: :ok | {:error, term()}
  def register_entity(module, config) do
    if GenServer.whereis(__MODULE__) do
      GenServer.call(__MODULE__, {:register_entity, module, config}, 15_000)
    else
      :ok
    end
  end

  @doc "Get a single entity by type and slug."
  @spec get_entity(atom(), String.t()) :: {:ok, Entity.t()} | {:error, :not_found}
  def get_entity(type, slug) do
    case :ets.lookup(@entities_table, {type, slug}) do
      [{{^type, ^slug}, entity}] -> {:ok, entity}
      [] -> {:error, :not_found}
    end
  end

  @doc "Get all entities, optionally filtered by type."
  @spec get_all_entities(keyword()) :: {:ok, [Entity.t()]}
  def get_all_entities(opts \\ []) do
    entities =
      @entities_table
      |> :ets.tab2list()
      |> Enum.map(fn {_key, entity} -> entity end)

    result =
      case Keyword.get(opts, :type) do
        nil -> entities
        type -> Enum.filter(entities, &(&1.type == type))
      end

    {:ok, result}
  end

  @doc "Find entities by capability. Sub-millisecond via ETS index."
  @spec find_by_capability(atom()) :: {:ok, [Entity.t()]}
  def find_by_capability(capability) when is_atom(capability) do
    keys =
      @capabilities_table
      |> :ets.lookup(capability)
      |> Enum.map(fn {_cap, type_slug} -> type_slug end)

    entities =
      keys
      |> Enum.flat_map(fn {type, slug} ->
        case :ets.lookup(@entities_table, {type, slug}) do
          [{{^type, ^slug}, entity}] -> [entity]
          [] -> []
        end
      end)

    {:ok, entities}
  end

  @doc "Find entities by tag. Sub-millisecond via ETS index."
  @spec find_by_tag(String.t()) :: {:ok, [Entity.t()]}
  def find_by_tag(tag) when is_binary(tag) do
    keys =
      @tags_table
      |> :ets.lookup(tag)
      |> Enum.map(fn {_tag, type_slug} -> type_slug end)

    entities =
      keys
      |> Enum.flat_map(fn {type, slug} ->
        case :ets.lookup(@entities_table, {type, slug}) do
          [{{^type, ^slug}, entity}] -> [entity]
          [] -> []
        end
      end)

    {:ok, entities}
  end

  @doc "Search entities by query string across name, description, and tags."
  @spec search_entities(String.t()) :: {:ok, [Entity.t()]}
  def search_entities(query) when is_binary(query) do
    query_lower = String.downcase(query)

    {:ok, all} = get_all_entities()

    matching =
      Enum.filter(all, fn entity ->
        searchable =
          [entity.name, entity.description, Enum.join(entity.tags, " ")]
          |> Enum.join(" ")
          |> String.downcase()

        String.contains?(searchable, query_lower)
      end)

    {:ok, matching}
  end

  @doc "Resolve dependencies for a given entity slug."
  @spec resolve_dependencies(String.t()) :: {:ok, [Entity.t()]} | {:error, term()}
  def resolve_dependencies(slug) when is_binary(slug) do
    GenServer.call(__MODULE__, {:resolve_dependencies, slug}, 15_000)
  end

  @doc "Build a pipeline of entities covering the requested capability types."
  @spec create_pipeline([atom()]) :: {:ok, [Entity.t()]} | {:error, term()}
  def create_pipeline(capability_types) when is_list(capability_types) do
    GenServer.call(__MODULE__, {:create_pipeline, capability_types}, 15_000)
  end

  @doc "Get aggregated statistics across all registries."
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    {:ok, all} = get_all_entities()

    by_type =
      all
      |> Enum.group_by(& &1.type)
      |> Map.new(fn {type, list} -> {type, length(list)} end)

    by_capability =
      all
      |> Enum.flat_map(& &1.capabilities)
      |> Enum.frequencies()

    {:ok,
     %{
       total: length(all),
       by_type: by_type,
       by_capability: by_capability,
       last_refresh: GenServer.call(__MODULE__, :last_refresh, 15_000)
     }}
  end

  @doc "Trigger immediate re-discovery from all child registries."
  @spec refresh() :: :ok
  def refresh do
    GenServer.cast(__MODULE__, :refresh)
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    create_ets_tables()
    discover_all_entities()

    schedule_refresh()

    entity_count = :ets.info(@entities_table, :size)
    Logger.info("[MetaRegistry] Started with #{entity_count} entities across all registries")

    {:ok, %{last_refresh: DateTime.utc_now()}}
  end

  @impl true
  def handle_call({:register_entity, module, config}, _from, state) do
    case PrismaticMetaRegistry.MetaPattern.validate_config(config) do
      :ok ->
        entity = Entity.new(config.type, config.slug, module, config)
        insert_entity(entity)
        {:reply, :ok, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:resolve_dependencies, slug}, _from, state) do
    {:ok, all} = get_all_entities()
    target = Enum.find(all, &(&1.slug == slug))

    result =
      case target do
        nil ->
          {:error, :not_found}

        entity ->
          deps =
            entity.dependencies
            |> Enum.flat_map(fn dep_slug ->
              Enum.filter(all, &(&1.slug == dep_slug))
            end)

          {:ok, deps}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:create_pipeline, capability_types}, _from, state) do
    pipeline =
      capability_types
      |> Enum.flat_map(fn cap ->
        {:ok, entities} = find_by_capability(cap)
        Enum.take(entities, 1)
      end)
      |> Enum.uniq_by(& &1.slug)

    {:reply, {:ok, pipeline}, state}
  end

  @impl true
  def handle_call(:last_refresh, _from, state) do
    {:reply, state.last_refresh, state}
  end

  @impl true
  def handle_cast(:refresh, _state) do
    discover_all_entities()
    new_state = %{last_refresh: DateTime.utc_now()}
    entity_count = :ets.info(@entities_table, :size)
    Logger.debug("[MetaRegistry] Refreshed, #{entity_count} entities")
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:scheduled_refresh, state) do
    discover_all_entities()
    schedule_refresh()
    {:noreply, %{state | last_refresh: DateTime.utc_now()}}
  end

  ## Private Functions

  defp create_ets_tables do
    :ets.new(@entities_table, [:named_table, :public, :set, {:read_concurrency, true}])
    :ets.new(@capabilities_table, [:named_table, :public, :bag, {:read_concurrency, true}])
    :ets.new(@tags_table, [:named_table, :public, :bag, {:read_concurrency, true}])
    :ets.new(@dependencies_table, [:named_table, :public, :set, {:read_concurrency, true}])
  end

  defp discover_all_entities do
    :ets.delete_all_objects(@entities_table)
    :ets.delete_all_objects(@capabilities_table)
    :ets.delete_all_objects(@tags_table)
    :ets.delete_all_objects(@dependencies_table)

    PrismaticMetaRegistry.Bridges.OsintBridge.load_entities()
    PrismaticMetaRegistry.Bridges.AcademyBridge.load_entities()
    PrismaticMetaRegistry.Bridges.DdBridge.load_entities()
  end

  @doc false
  @spec insert_entity(Entity.t()) :: true
  def insert_entity(%Entity{} = entity) do
    key = {entity.type, entity.slug}
    :ets.insert(@entities_table, {key, entity})

    Enum.each(entity.capabilities, fn cap ->
      :ets.insert(@capabilities_table, {cap, key})
    end)

    Enum.each(entity.tags, fn tag ->
      :ets.insert(@tags_table, {tag, key})
    end)

    :ets.insert(@dependencies_table, {key, entity.dependencies})
    true
  end

  defp schedule_refresh do
    Process.send_after(self(), :scheduled_refresh, @refresh_interval)
  end
end
