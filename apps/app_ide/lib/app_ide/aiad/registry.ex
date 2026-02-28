defmodule AppIde.AIAD.Registry do
  @moduledoc """
  ETS-backed registry for AIAD and Claude ecosystem resources.

  Provides fast indexed access to all discovered agents, commands, policies,
  pipelines, patterns, workflows, protocols, and session contexts. Supports
  full-text search, filtering by type, and category-based lookup.

  ## Architecture

  - ETS table `:app_ide_aiad_registry` stores all resources keyed by `{type, id}`
  - Secondary index `:app_ide_aiad_search` provides text search across name and description
  - Auto-populates on startup by scanning the project root
  - Hot-reloads when notified by the Watcher process

  ## Usage

      # Get all agents
      AppIde.AIAD.Registry.list(:agent)

      # Search across all types
      AppIde.AIAD.Registry.search("archer")

      # Get a specific resource
      AppIde.AIAD.Registry.get(:agent, "archer-supreme")

      # Get registry statistics
      AppIde.AIAD.Registry.stats()
  """

  use GenServer

  require Logger

  alias AppIde.AIAD.Scanner

  @default_registry_table :app_ide_aiad_registry
  @default_search_table :app_ide_aiad_search
  @default_stats_table :app_ide_aiad_stats

  @type filter_opts :: [
          type: Scanner.resource_type(),
          category: String.t(),
          status: String.t(),
          limit: pos_integer(),
          offset: non_neg_integer()
        ]

  # -------------------------------------------------------------------------
  # Client API
  # -------------------------------------------------------------------------

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Lists all resources of a given type.
  """
  @spec list(Scanner.resource_type(), atom()) :: [Scanner.resource()]
  def list(type, registry_table \\ @default_registry_table) do
    match_spec = [{{{type, :_}, :"$1"}, [], [:"$1"]}]

    case :ets.whereis(registry_table) do
      :undefined -> []
      _ref -> :ets.select(registry_table, match_spec)
    end
  end

  @doc """
  Lists all resources with optional filtering.
  """
  @spec list_all(filter_opts()) :: [Scanner.resource()]
  def list_all(opts \\ []) do
    registry_table = Keyword.get(opts, :registry_table, @default_registry_table)

    case :ets.whereis(registry_table) do
      :undefined ->
        []

      _ref ->
        resources =
          :ets.tab2list(registry_table)
          |> Enum.map(fn {_key, resource} -> resource end)

        resources = apply_filters(resources, opts)
        resources = apply_pagination(resources, opts)
        resources
    end
  end

  @doc """
  Gets a specific resource by type and id.
  """
  @spec get(Scanner.resource_type(), String.t(), atom()) ::
          {:ok, Scanner.resource()} | {:error, :not_found}
  def get(type, id, registry_table \\ @default_registry_table) do
    case :ets.whereis(registry_table) do
      :undefined ->
        {:error, :not_found}

      _ref ->
        case :ets.lookup(registry_table, {type, id}) do
          [{_key, resource}] -> {:ok, resource}
          [] -> {:error, :not_found}
        end
    end
  end

  @doc """
  Searches across all resources using a text query.

  Matches against resource name, id, and description.
  Case-insensitive substring match.
  """
  @spec search(String.t(), filter_opts()) :: [Scanner.resource()]
  def search(query, opts \\ []) do
    query_lower = String.downcase(query)
    search_table = Keyword.get(opts, :search_table, @default_search_table)

    case :ets.whereis(search_table) do
      :undefined ->
        []

      _ref ->
        :ets.tab2list(search_table)
        |> Enum.filter(fn {_key, search_text, _resource} ->
          String.contains?(search_text, query_lower)
        end)
        |> Enum.map(fn {_key, _search_text, resource} -> resource end)
        |> apply_filters(opts)
        |> apply_pagination(opts)
    end
  end

  @doc """
  Returns registry statistics.
  """
  @spec stats(atom()) :: map()
  def stats(stats_table \\ @default_stats_table) do
    case :ets.whereis(stats_table) do
      :undefined ->
        %{
          total: 0,
          by_type: %{},
          last_scan: nil,
          scan_duration_ms: 0,
          project_root: nil
        }

      _ref ->
        case :ets.lookup(stats_table, :stats) do
          [{:stats, stats}] -> stats
          [] -> %{total: 0, by_type: %{}, last_scan: nil, scan_duration_ms: 0, project_root: nil}
        end
    end
  end

  @doc """
  Triggers a full rescan of all AIAD resources.
  """
  @spec rescan() :: :ok
  def rescan do
    GenServer.cast(__MODULE__, :rescan)
  end

  @doc """
  Rescans a specific file that was changed.
  """
  @spec rescan_file(String.t()) :: :ok
  def rescan_file(file_path) do
    GenServer.cast(__MODULE__, {:rescan_file, file_path})
  end

  @doc """
  Returns the count of resources by type.
  """
  @spec count(Scanner.resource_type(), atom()) :: non_neg_integer()
  def count(type, registry_table \\ @default_registry_table) do
    list(type, registry_table) |> length()
  end

  @doc """
  Returns all unique categories across a resource type.
  """
  @spec categories(Scanner.resource_type(), atom()) :: [String.t()]
  def categories(type, registry_table \\ @default_registry_table) do
    list(type, registry_table)
    |> Enum.map(fn r -> Map.get(r.metadata, :category) || Map.get(r.metadata, :spec_category) end)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
    |> Enum.sort()
  end

  # -------------------------------------------------------------------------
  # Server callbacks
  # -------------------------------------------------------------------------

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(opts) do
    registry_table = Keyword.get(opts, :registry_table, @default_registry_table)
    search_table = Keyword.get(opts, :search_table, @default_search_table)
    stats_table = Keyword.get(opts, :stats_table, @default_stats_table)

    init_tables(registry_table, search_table, stats_table)

    project_root = Keyword.get(opts, :project_root, default_project_root())

    state = %{
      project_root: project_root,
      scan_in_progress: false,
      registry_table: registry_table,
      search_table: search_table,
      stats_table: stats_table
    }

    # Perform initial scan asynchronously
    send(self(), :initial_scan)

    Logger.info("[AppIde.AIAD.Registry] Initialized for project root: #{project_root}")
    {:ok, state}
  end

  @impl true
  def handle_cast(:rescan, state) do
    if state.scan_in_progress do
      {:noreply, state}
    else
      do_scan(state)
      {:noreply, state}
    end
  end

  @impl true
  def handle_cast({:rescan_file, file_path}, state) do
    case detect_resource_type(file_path) do
      {:ok, type} ->
        case Scanner.parse_file(file_path, type) do
          nil ->
            # File deleted or unreadable - remove from registry
            id = Path.basename(file_path) |> String.replace_suffix(".md", "")
            :ets.delete(state.registry_table, {type, id})
            :ets.delete(state.search_table, {type, id})

          resource ->
            store_resource(resource, state.registry_table, state.search_table)
        end

        update_stats(state)
        broadcast_update(type, state.stats_table)

      {:error, _reason} ->
        :ok
    end

    {:noreply, state}
  end

  @impl true
  def handle_info(:initial_scan, state) do
    do_scan(state)
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # -------------------------------------------------------------------------
  # Private functions
  # -------------------------------------------------------------------------

  defp init_tables(registry_table, search_table, stats_table) do
    ensure_table(registry_table, [:set, :public, :named_table, {:read_concurrency, true}])
    ensure_table(search_table, [:set, :public, :named_table, {:read_concurrency, true}])
    ensure_table(stats_table, [:set, :public, :named_table, {:read_concurrency, true}])
  end

  defp ensure_table(name, opts) do
    case :ets.whereis(name) do
      :undefined -> :ets.new(name, opts)
      ref -> ref
    end
  end

  defp do_scan(state) do
    start_time = System.monotonic_time(:millisecond)

    {:ok, resources} = Scanner.scan_all(state.project_root)

    # Clear existing data
    :ets.delete_all_objects(state.registry_table)
    :ets.delete_all_objects(state.search_table)

    # Store all resources
    Enum.each(resources, fn resource ->
      store_resource(resource, state.registry_table, state.search_table)
    end)

    duration = System.monotonic_time(:millisecond) - start_time
    update_stats(state, resources, duration)

    Logger.info(
      "[AppIde.AIAD.Registry] Scan complete: #{length(resources)} resources in #{duration}ms"
    )

    broadcast_update(:all, state.stats_table)
  end

  defp store_resource(resource, registry_table, search_table) do
    key = {resource.type, resource.id}
    :ets.insert(registry_table, {key, resource})

    # Build search index
    search_text =
      [
        resource.id,
        resource.name,
        resource.description,
        Map.get(resource.metadata, :category, ""),
        Map.get(resource.metadata, :spec_category, "")
      ]
      |> Enum.join(" ")
      |> String.downcase()

    :ets.insert(search_table, {key, search_text, resource})
  end

  defp update_stats(state, resources \\ nil, duration \\ 0) do
    resources = resources || list_all(registry_table: state.registry_table)

    by_type =
      resources
      |> Enum.group_by(& &1.type)
      |> Enum.map(fn {type, items} -> {type, length(items)} end)
      |> Map.new()

    stats = %{
      total: length(resources),
      by_type: by_type,
      last_scan: DateTime.utc_now(),
      scan_duration_ms: duration,
      project_root: state.project_root
    }

    :ets.insert(state.stats_table, {:stats, stats})
  end

  defp apply_filters(resources, opts) do
    resources
    |> filter_by_type(Keyword.get(opts, :type))
    |> filter_by_category(Keyword.get(opts, :category))
    |> filter_by_status(Keyword.get(opts, :status))
  end

  defp filter_by_type(resources, nil), do: resources
  defp filter_by_type(resources, type), do: Enum.filter(resources, &(&1.type == type))

  defp filter_by_category(resources, nil), do: resources

  defp filter_by_category(resources, category) do
    category_lower = String.downcase(category)

    Enum.filter(resources, fn r ->
      cat = Map.get(r.metadata, :category) || Map.get(r.metadata, :spec_category) || ""
      String.downcase(cat) == category_lower
    end)
  end

  defp filter_by_status(resources, nil), do: resources

  defp filter_by_status(resources, status) do
    status_lower = String.downcase(status)

    Enum.filter(resources, fn r ->
      s = Map.get(r.metadata, :status, "")
      String.downcase(s) == status_lower
    end)
  end

  defp apply_pagination(resources, opts) do
    offset = Keyword.get(opts, :offset, 0)
    limit = Keyword.get(opts, :limit, 10_000)

    resources
    |> Enum.drop(offset)
    |> Enum.take(limit)
  end

  defp detect_resource_type(file_path) do
    cond do
      String.contains?(file_path, ".aiad/agents/") -> {:ok, :agent}
      String.contains?(file_path, ".aiad/commands/") -> {:ok, :command}
      String.contains?(file_path, ".aiad/policies/") -> {:ok, :policy}
      String.contains?(file_path, ".aiad/pipelines/") -> {:ok, :pipeline}
      String.contains?(file_path, ".aiad/patterns/") -> {:ok, :pattern}
      String.contains?(file_path, ".claude/workflows/") -> {:ok, :workflow}
      String.contains?(file_path, ".claude/protocols/") -> {:ok, :protocol}
      String.contains?(file_path, ".claude/session-context/") -> {:ok, :session_context}
      true -> {:error, :unknown_path}
    end
  end

  defp default_project_root do
    Application.get_env(:app_ide, :aiad_project_root, File.cwd!())
  end

  defp broadcast_update(type, stats_table) do
    Phoenix.PubSub.broadcast(
      AppIde.PubSub,
      "aiad:registry",
      {:aiad_registry_updated, type, stats(stats_table)}
    )
  rescue
    _ -> :ok
  end
end
