defmodule PrismaticDd.SourceRegistry do
  @moduledoc """
  ETS-based registry for DD data sources.

  Manages the central registry of all DD source adapters,
  providing fast access to source configurations, search,
  filtering, and statistics. Sources self-register via the
  `PrismaticDd.Source` macro during compilation.

  ## Features

  - **ETS Storage**: Sub-millisecond access to all source configs
  - **Automatic Discovery**: Sources self-register via `PrismaticDd.Source` macro
  - **Group Indexing**: Fast lookups by source group
  - **Search & Filtering**: Content filtering across all sources
  - **Statistics**: Dashboard-ready aggregate stats
  - **Legacy Compatibility**: `sources_for/1`, `find_by_id/1` still work

  ## Usage

      {:ok, sources} = SourceRegistry.list_sources()
      {:ok, source} = SourceRegistry.get_source("forbes-cz")
      {:ok, sources} = SourceRegistry.sources_by_group(:forbes)
      {:ok, stats} = SourceRegistry.get_statistics()
  """

  use GenServer

  alias PrismaticDd.Source

  require Logger

  @sources_table :dd_sources
  @groups_table :dd_source_groups

  ## Public API

  @doc """
  Start the SourceRegistry GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a source in the registry.

  Called automatically by the Source macro during compilation.
  """
  @spec register_source(module(), map()) :: :ok
  def register_source(module, config) do
    if GenServer.whereis(__MODULE__) do
      GenServer.cast(__MODULE__, {:register_source, module, config})
    else
      :ok
    end
  end

  @doc """
  List all registered sources with optional filtering.
  """
  @spec list_sources(keyword()) :: {:ok, [{module(), map()}]}
  def list_sources(opts \\ []) do
    GenServer.call(__MODULE__, {:list_sources, opts}, 15_000)
  end

  @doc "Alias for list_sources/0 — returns all registered sources."
  @spec all_sources() :: {:ok, [{module(), map()}]}
  def all_sources, do: list_sources()

  @doc """
  Get a specific source by slug.
  """
  @spec get_source(String.t()) :: {:ok, {module(), map()}} | {:error, :not_found}
  def get_source(slug) when is_binary(slug) do
    GenServer.call(__MODULE__, {:get_source, slug}, 15_000)
  end

  @doc """
  Get all sources for a given group.
  """
  @spec sources_by_group(atom()) :: {:ok, [{module(), map()}]}
  def sources_by_group(group) when is_atom(group) do
    GenServer.call(__MODULE__, {:sources_by_group, group}, 15_000)
  end

  @doc """
  Get all registered groups with their source counts.
  """
  @spec get_groups() :: {:ok, [{atom(), non_neg_integer()}]}
  def get_groups do
    GenServer.call(__MODULE__, :get_groups, 15_000)
  end

  @doc """
  Get statistics for dashboard display.
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics, 15_000)
  end

  @doc """
  Search sources by query string.
  """
  @spec search_sources(String.t()) :: {:ok, [{module(), map()}]}
  def search_sources(query) when is_binary(query) do
    GenServer.call(__MODULE__, {:search_sources, query}, 15_000)
  end

  # -------------------------------------------------------
  # Legacy API (compatibility with old static SourceRegistry)
  # -------------------------------------------------------

  @doc """
  Returns sources applicable to a given target type.

  Legacy compatibility function.
  """
  @spec sources_for(atom()) :: [map()]
  def sources_for(target_type) do
    case list_sources() do
      {:ok, sources} ->
        sources
        |> Enum.filter(fn {_mod, config} ->
          entity_type = Map.get(config, :entity_type, :mixed)
          entity_type == :mixed or entity_type == target_type
        end)
        |> Enum.map(fn {module, config} ->
          %{
            module: module,
            id: config.slug,
            name: config.name,
            category: Atom.to_string(config.group),
            region: :czech,
            target_types: [Map.get(config, :entity_type, :mixed)],
            description: Map.get(config, :description, "")
          }
        end)

      _ ->
        []
    end
  end

  @doc """
  Finds a source entry by its slug ID.

  Legacy compatibility function.
  """
  @spec find_by_id(String.t()) :: {:ok, map()} | {:error, :not_found}
  def find_by_id(source_id) do
    case get_source(source_id) do
      {:ok, {module, config}} ->
        {:ok,
         %{
           module: module,
           id: config.slug,
           name: config.name,
           category: Atom.to_string(config.group),
           region: :czech,
           target_types: [Map.get(config, :entity_type, :mixed)],
           description: Map.get(config, :description, "")
         }}

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @doc """
  Returns source modules applicable to a given target type.

  Legacy compatibility function.
  """
  @spec source_modules_for(atom()) :: [module()]
  def source_modules_for(target_type) do
    target_type
    |> sources_for()
    |> Enum.map(& &1.module)
  end

  @doc """
  Converts a list of source IDs to their module atoms.

  Filters out any unknown source IDs silently.
  """
  @spec ids_to_modules([String.t()]) :: [module()]
  def ids_to_modules(source_ids) when is_list(source_ids) do
    source_ids
    |> Enum.map(&find_by_id/1)
    |> Enum.filter(&match?({:ok, _}, &1))
    |> Enum.map(fn {:ok, source} -> source.module end)
  end

  @doc """
  Returns sources grouped by category for UI display.

  Legacy compatibility function.
  """
  @spec sources_grouped_by_category(atom()) :: %{String.t() => [map()]}
  def sources_grouped_by_category(target_type) do
    target_type
    |> sources_for()
    |> Enum.group_by(& &1.category)
  end

  @doc """
  Returns the number of sources for a given target type.
  """
  @spec count_for(atom()) :: non_neg_integer()
  def count_for(target_type), do: length(sources_for(target_type))

  @doc """
  Returns the number of registered sources.
  """
  @spec count() :: non_neg_integer()
  def count do
    case list_sources() do
      {:ok, sources} -> length(sources)
      _ -> 0
    end
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    create_tables()

    # Scan and re-register all DD source modules on startup
    # This handles the case where SourceRegistry crashes and restarts
    scan_and_register_modules()

    source_count = :ets.info(@sources_table, :size)
    Logger.info("[DD.SourceRegistry] Started with #{source_count} sources")
    {:ok, %{}}
  end

  @impl true
  def handle_cast({:register_source, module, config}, state) do
    case Source.validate_config(config) do
      :ok ->
        register_source_internal(module, config)
        build_group_index(config)
        Logger.debug("[DD.SourceRegistry] Registered source: #{config.slug} (#{config.group})")

      {:error, reason} ->
        Logger.warning("[DD.SourceRegistry] Failed to register source from #{inspect(module)}: #{inspect(reason)}")
    end

    {:noreply, state}
  end

  @impl true
  def handle_call({:list_sources, opts}, _from, state) do
    sources = get_all_sources()

    filtered =
      case Keyword.get(opts, :group) do
        nil -> sources
        group -> Enum.filter(sources, fn {_mod, config} -> config.group == group end)
      end

    sorted = Enum.sort_by(filtered, fn {_mod, config} -> config.name end)
    {:reply, {:ok, sorted}, state}
  end

  @impl true
  def handle_call({:get_source, slug}, _from, state) do
    case :ets.lookup(@sources_table, slug) do
      [{^slug, module, config}] ->
        {:reply, {:ok, {module, config}}, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:sources_by_group, group}, _from, state) do
    slugs =
      @groups_table
      |> :ets.lookup(group)
      |> Enum.map(fn {_group, slug} -> slug end)

    sources =
      Enum.flat_map(slugs, fn slug ->
        case :ets.lookup(@sources_table, slug) do
          [{^slug, module, config}] -> [{module, config}]
          [] -> []
        end
      end)

    sorted = Enum.sort_by(sources, fn {_mod, config} -> config.name end)
    {:reply, {:ok, sorted}, state}
  end

  @impl true
  def handle_call(:get_groups, _from, state) do
    groups =
      get_all_sources()
      |> Enum.group_by(fn {_mod, config} -> config.group end)
      |> Enum.map(fn {group, sources} -> {group, length(sources)} end)
      |> Enum.sort_by(fn {_group, count} -> -count end)

    {:reply, {:ok, groups}, state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    sources = get_all_sources()

    group_distribution =
      sources
      |> Enum.group_by(fn {_mod, config} -> config.group end)
      |> Map.new(fn {group, list} -> {group, length(list)} end)

    total_estimated =
      sources
      |> Enum.map(fn {_mod, config} -> Map.get(config, :estimated_count, 0) end)
      |> Enum.sum()

    fallback_stats =
      sources
      |> Enum.split_with(fn {_mod, config} -> Map.get(config, :has_static_fallback, false) end)
      |> then(fn {with_fb, without_fb} ->
        %{with_fallback: length(with_fb), live_only: length(without_fb)}
      end)

    stats = %{
      total_sources: length(sources),
      total_estimated_entities: total_estimated,
      group_distribution: group_distribution,
      fallback_stats: fallback_stats
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call({:search_sources, query}, _from, state) do
    query_lower = String.downcase(query)

    matching =
      get_all_sources()
      |> Enum.filter(fn {_mod, config} ->
        searchable =
          [
            config.name,
            Map.get(config, :description, ""),
            Atom.to_string(config.group),
            Enum.join(Map.get(config, :tags, []), " ")
          ]
          |> Enum.join(" ")
          |> String.downcase()

        String.contains?(searchable, query_lower)
      end)

    {:reply, {:ok, matching}, state}
  end

  ## Private Functions

  defp create_tables do
    if :ets.info(@sources_table) == :undefined do
      :ets.new(@sources_table, [:named_table, :public, :set, {:read_concurrency, true}])
    end

    if :ets.info(@groups_table) == :undefined do
      :ets.new(@groups_table, [:named_table, :public, :bag, {:read_concurrency, true}])
    end
  end

  defp scan_and_register_modules do
    # Scan all loaded modules for DD sources
    :code.all_loaded()
    |> Enum.filter(fn {module, _} ->
      module_name = Atom.to_string(module)
      String.starts_with?(module_name, "Elixir.PrismaticDd.Sources.")
    end)
    |> Enum.each(fn {module, _} ->
      # Check if module implements Source behaviour and has configuration
      if function_exported?(module, :__dd_source_config__, 0) do
        try do
          config = apply(module, :__dd_source_config__, [])
          register_source_internal(module, config)
          build_group_index(config)
          Logger.debug("[DD.SourceRegistry] Re-registered source: #{config.slug}")
        rescue
          e ->
            Logger.warning("[DD.SourceRegistry] Failed to re-register #{inspect(module)}: #{inspect(e)}")
        end
      end
    end)
  rescue
    e ->
      Logger.warning("[DD.SourceRegistry] Module scanning failed: #{inspect(e)}")
  end

  defp register_source_internal(module, config) do
    :ets.insert(@sources_table, {config.slug, module, config})
  end

  defp build_group_index(config) do
    :ets.insert(@groups_table, {config.group, config.slug})
  end

  defp get_all_sources do
    @sources_table
    |> :ets.tab2list()
    |> Enum.map(fn {_slug, module, config} -> {module, config} end)
  end
end
