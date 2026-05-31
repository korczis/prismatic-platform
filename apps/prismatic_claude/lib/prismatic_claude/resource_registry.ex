defmodule PrismaticClaude.ResourceRegistry do
  @moduledoc """
  GenServer that maintains an ETS-backed registry of dynamically loaded AIAD and Claude resources.

  ## Boot model

  Startup is incremental and non-blocking. The GenServer:

    1. creates the ETS lookup tables (hot O(1) read path),
    2. opens the DETS persistent snapshot (`Store`),
    3. loads the snapshot into ETS and starts serving lookups immediately,
    4. returns `{:ok, state}` to its supervisor without doing a full filesystem parse,
    5. runs an asynchronous incremental reconcile (`Reconciler`) that reads/parses only
       new or changed files and removes stale ones.

  First boot (empty snapshot) builds the snapshot asynchronously. Subsequent boots load
  the snapshot and reconcile incrementally — unchanged files are never re-read.

  If the persistent cache is disabled or the store fails to open, the registry degrades
  to the legacy ETS-only full scan (still asynchronous), preserving availability.

  ## Status states

    * `:cold` - no snapshot loaded yet (first boot, empty cache)
    * `:warm` - snapshot loaded into ETS, reconcile not yet finished
    * `:warming` - asynchronous reconcile in progress
    * `:ready` - reconcile complete, registry fully consistent
    * `:degraded` - persistent store unavailable; ETS-only operation
  """

  use GenServer

  alias PrismaticClaude.ResourceRegistry.{Loader, Reconciler, Store, Tables}

  require Logger

  # ETS table names + resource types are generated from a single source of truth
  # (`Tables`) so the registry, reconciler, and store cannot drift apart.
  @tables Tables.tables()
  @valid_types Tables.types()

  # Directory structures
  @aiad_dir ".aiad"
  @claude_dir ".claude"

  defstruct scan_count: 0,
            last_scan: nil,
            loaded_resources: %{},
            status: :cold,
            persistent_cache?: false,
            store_initialized?: false,
            snapshot_entries: 0,
            reconcile_running: false,
            last_reconcile: nil,
            last_reconcile_stats: %{},
            config: %{}

  @type resource_type :: :agent | :command | :policy | :workflow | :session | :metadata

  @type status :: :cold | :warm | :warming | :ready | :degraded

  @type resource_entry :: %{
          id: String.t(),
          type: resource_type(),
          name: String.t(),
          path: String.t(),
          source: :aiad | :claude,
          content: String.t(),
          metadata: map(),
          parsed_metadata: map(),
          hash: String.t(),
          loaded_at: DateTime.t(),
          file_modified_at: DateTime.t()
        }

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    {name, opts} = Keyword.pop(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Look up a resource by type and ID.

  ## Examples

      iex> ResourceRegistry.lookup(:agent, "archer-supreme")
      {:ok, %{id: "archer-supreme", type: :agent, ...}}

      iex> ResourceRegistry.lookup(:agent, "nonexistent")
      {:error, :not_found}
  """
  @spec lookup(resource_type(), String.t()) :: {:ok, resource_entry()} | {:error, :not_found}
  def lookup(type, id) when type in @valid_types do
    table = type_to_table(type)

    case :ets.lookup(table, id) do
      [{^id, entry}] -> {:ok, entry}
      [] -> {:error, :not_found}
    end
  rescue
    ArgumentError -> {:error, :not_found}
  end

  @doc """
  List all resources of a given type.

  ## Examples

      iex> ResourceRegistry.list(:agent, limit: 10)
      [%{id: "archer-supreme", ...}, ...]
  """
  @spec list(resource_type(), keyword()) :: [resource_entry()]
  def list(type, opts \\ []) when type in @valid_types do
    table = type_to_table(type)
    limit = Keyword.get(opts, :limit, :infinity)
    filter = Keyword.get(opts, :filter)

    table
    |> :ets.tab2list()
    |> Enum.map(fn {_id, entry} -> entry end)
    |> apply_filter(filter)
    |> apply_limit(limit)
  rescue
    ArgumentError -> []
  end

  @doc """
  Search resources by content, metadata, or tags.

  ## Examples

      iex> ResourceRegistry.search("orchestration", types: [:agent, :command])
      [%{id: "archer-supreme", type: :agent, ...}, ...]
  """
  @spec search(String.t(), keyword()) :: [resource_entry()]
  def search(query, opts \\ []) do
    types = Keyword.get(opts, :types, @valid_types)
    metadata_filter = Keyword.get(opts, :metadata, %{})
    limit = Keyword.get(opts, :limit, 100)

    types
    |> Enum.flat_map(fn type ->
      type
      |> list()
      |> Enum.filter(&matches_query?(&1, query))
      |> Enum.filter(&matches_metadata?(&1, metadata_filter))
    end)
    |> Enum.take(limit)
  end

  @doc """
  Get registry statistics and health information.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 15_000)
  end

  @doc "Cache-specific statistics (persistent store + reconcile state)."
  @spec cache_stats() :: map()
  def cache_stats do
    GenServer.call(__MODULE__, :cache_stats, 15_000)
  end

  @doc "Current registry status (`:cold | :warm | :warming | :ready | :degraded`)."
  @spec status() :: status()
  def status do
    GenServer.call(__MODULE__, :status, 5_000)
  end

  @doc "True once a snapshot has been loaded or a reconcile has produced data."
  @spec warm?() :: boolean()
  def warm? do
    GenServer.call(__MODULE__, :warm?, 5_000)
  end

  @doc """
  Trigger a full rescan (legacy full reload). Asynchronous.

  Preserved for backward compatibility — reloads every file and repopulates ETS.
  Prefer `reconcile/0` for incremental updates.
  """
  @spec rescan() :: :ok
  def rescan do
    GenServer.cast(__MODULE__, :scan)
  end

  @spec rescan_sync() :: {:ok, map()} | {:error, term()}
  def rescan_sync do
    GenServer.call(__MODULE__, :scan, 30_000)
  end

  @doc "Trigger an asynchronous incremental reconcile (reads only changed/new files)."
  @spec reconcile() :: :ok
  def reconcile do
    GenServer.cast(__MODULE__, :reconcile)
  end

  @doc "Run an incremental reconcile synchronously and return its stats."
  @spec reconcile_sync() :: {:ok, map()} | {:error, term()}
  def reconcile_sync do
    GenServer.call(__MODULE__, :reconcile_sync, 60_000)
  end

  @doc """
  Clear the persistent snapshot and ETS, then rebuild from scratch.

  This is the only path that wipes all ETS tables. Returns the reconcile stats.
  """
  @spec force_rebuild() :: {:ok, map()} | {:error, term()}
  def force_rebuild do
    GenServer.call(__MODULE__, :force_rebuild, 60_000)
  end

  @doc """
  Check the health status of the registry.

  Returns `:ok` if all ETS tables exist, `:error` otherwise.
  """
  @spec health() :: :ok | :error
  def health do
    if Enum.all?(@tables, fn table -> :ets.whereis(table) != :undefined end) do
      :ok
    else
      :error
    end
  rescue
    _ -> :error
  end

  ## Server Callbacks

  @impl true
  def init(opts) do
    Logger.info("Starting PrismaticClaude ResourceRegistry")

    ets_opts = [:set, :named_table, :public, read_concurrency: true]
    Enum.each(@tables, &ensure_ets_table(&1, ets_opts))

    config = load_config(opts)

    state = %__MODULE__{
      status: :cold,
      config: config,
      persistent_cache?: config.persistent_cache?
    }

    {:ok, state, {:continue, :bootstrap}}
  end

  @impl true
  def handle_continue(:bootstrap, %{persistent_cache?: true} = state) do
    {:noreply, bootstrap_persistent(state)}
  end

  def handle_continue(:bootstrap, state) do
    # Legacy / persistence-disabled mode: asynchronous full scan.
    send(self(), :scan)
    {:noreply, state}
  end

  @impl true
  def handle_info(:scan, state) do
    case run_full_scan(state) do
      {:ok, new_state, _summary} -> {:noreply, new_state}
      {:error, _reason} -> {:noreply, state}
    end
  end

  def handle_info({:reconcile_done, {:ok, stats}}, state) do
    {:noreply,
     %{
       state
       | status: :ready,
         reconcile_running: false,
         last_reconcile: DateTime.utc_now(),
         last_reconcile_stats: stats,
         snapshot_entries: total_resource_count()
     }}
  end

  def handle_info({:reconcile_done, {:error, reason}}, state) do
    Logger.error("ResourceRegistry async reconcile failed: #{inspect(reason)}")
    status = if state.snapshot_entries > 0, do: :ready, else: :degraded
    {:noreply, %{state | status: status, reconcile_running: false}}
  end

  @impl true
  def handle_cast(:scan, state) do
    send(self(), :scan)
    {:noreply, state}
  end

  def handle_cast(:reconcile, state) do
    {:noreply, start_async_reconcile(state)}
  end

  @impl true
  def handle_call(:scan, _from, state) do
    case run_full_scan(state) do
      {:ok, new_state, summary} -> {:reply, {:ok, summary}, new_state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  def handle_call(:reconcile_sync, _from, state) do
    case Reconciler.reconcile(reconcile_opts(state)) do
      {:ok, stats} ->
        new_state = %{
          state
          | status: :ready,
            reconcile_running: false,
            last_reconcile: DateTime.utc_now(),
            last_reconcile_stats: stats,
            snapshot_entries: total_resource_count()
        }

        {:reply, {:ok, stats}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call(:force_rebuild, _from, state) do
    Enum.each(@tables, &:ets.delete_all_objects/1)

    if state.persistent_cache? do
      Store.init(snapshot_dir: state.config.snapshot_dir, force_rebuild: true)
    end

    case Reconciler.reconcile(reconcile_opts(state)) do
      {:ok, stats} ->
        new_state = %{
          state
          | status: :ready,
            reconcile_running: false,
            last_reconcile: DateTime.utc_now(),
            last_reconcile_stats: stats,
            snapshot_entries: total_resource_count(),
            scan_count: state.scan_count + 1
        }

        {:reply, {:ok, stats}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, %{state | status: :degraded}}
    end
  end

  def handle_call(:status, _from, state), do: {:reply, state.status, state}

  def handle_call(:warm?, _from, state) do
    {:reply, state.status in [:warm, :warming, :ready], state}
  end

  def handle_call(:stats, _from, state) do
    stats = %{
      agents_count: count(:agent),
      commands_count: count(:command),
      policies_count: count(:policy),
      workflows_count: count(:workflow),
      sessions_count: count(:session),
      metadata_count: count(:metadata),
      total_resources: total_resource_count(),
      last_scan: state.last_scan,
      scan_count: state.scan_count,
      status: state.status,
      persistent_cache_enabled: state.persistent_cache?,
      snapshot_loaded: state.snapshot_entries > 0,
      snapshot_entries: state.snapshot_entries,
      reconcile_running: state.reconcile_running,
      last_reconcile: state.last_reconcile,
      last_reconcile_duration_ms: Map.get(state.last_reconcile_stats, :duration_ms),
      files_seen: Map.get(state.last_reconcile_stats, :files_seen),
      files_skipped: Map.get(state.last_reconcile_stats, :files_unchanged),
      files_read: Map.get(state.last_reconcile_stats, :files_read),
      files_parsed: Map.get(state.last_reconcile_stats, :files_parsed),
      health: if(health() == :ok, do: :healthy, else: :unhealthy)
    }

    {:reply, stats, state}
  end

  def handle_call(:cache_stats, _from, state) do
    store_stats = if state.persistent_cache?, do: Store.stats(), else: %{entries: 0, fingerprints: 0}

    cache_stats = %{
      status: state.status,
      persistent_cache_enabled: state.persistent_cache?,
      store_initialized: state.store_initialized?,
      snapshot_entries: state.snapshot_entries,
      reconcile_running: state.reconcile_running,
      last_reconcile: state.last_reconcile,
      last_reconcile_stats: state.last_reconcile_stats,
      store: store_stats
    }

    {:reply, cache_stats, state}
  end

  @impl true
  def terminate(_reason, %{persistent_cache?: true}) do
    Store.close()
    :ok
  end

  def terminate(_reason, _state), do: :ok

  ## Private — bootstrap & reconcile orchestration

  defp bootstrap_persistent(state) do
    case Store.init(snapshot_dir: state.config.snapshot_dir, force_rebuild: state.config.force_rebuild?) do
      {:ok, _} ->
        {count, loaded_status} = load_snapshot_into_ets()

        :telemetry.execute(
          [:prismatic_claude, :resource_registry, :startup_snapshot_load],
          %{entries: count},
          %{status: loaded_status}
        )

        state = %{state | store_initialized?: true, snapshot_entries: count, status: loaded_status}
        maybe_schedule_reconcile(state)

      {:error, reason} ->
        Logger.warning(
          "ResourceRegistry persistent cache unavailable (#{inspect(reason)}); " <>
            "degrading to ETS-only full scan"
        )

        send(self(), :scan)
        %{state | status: :degraded, store_initialized?: false}
    end
  end

  defp load_snapshot_into_ets do
    case Store.load_snapshot() do
      {:ok, []} ->
        {0, :cold}

      {:ok, entries} ->
        Enum.each(entries, fn entry ->
          case type_to_table_safe(entry.type) do
            nil -> :noop
            table -> :ets.insert(table, {entry.id, entry})
          end
        end)

        {length(entries), :warm}

      {:error, _reason} ->
        {0, :cold}
    end
  end

  defp maybe_schedule_reconcile(state) do
    cond do
      state.config.reconcile_on_start? ->
        start_async_reconcile(state)

      state.snapshot_entries > 0 ->
        %{state | status: :ready}

      true ->
        %{state | status: :cold}
    end
  end

  defp start_async_reconcile(state) do
    registry = self()
    opts = reconcile_opts(state)

    Task.Supervisor.start_child(PrismaticClaude.TaskSup, fn ->
      send(registry, {:reconcile_done, Reconciler.reconcile(opts)})
    end)

    %{state | status: :warming, reconcile_running: true}
  end

  defp reconcile_opts(state) do
    base = [
      parser_version: state.config.parser_version,
      schema_version: state.config.schema_version
    ]

    case state.config.scan_roots do
      nil -> base
      roots -> Keyword.put(base, :roots, roots)
    end
  end

  # Legacy full scan: reads every file, wipes and repopulates ETS. Used when the
  # persistent cache is disabled or the store is unavailable, and by `rescan/0`.
  defp run_full_scan(state) do
    Logger.info("Scanning AIAD and Claude resource directories (full scan)...")
    start_time = System.monotonic_time(:millisecond)

    case perform_scan() do
      {:ok, results} ->
        populate_ets_tables(results)
        duration_ms = System.monotonic_time(:millisecond) - start_time

        Logger.info("Resource scan completed: #{results.total_loaded} resources loaded in #{duration_ms}ms")
        emit_scan_telemetry(results, duration_ms)

        new_state = %{
          state
          | scan_count: state.scan_count + 1,
            last_scan: DateTime.utc_now(),
            loaded_resources: results,
            status: :ready,
            snapshot_entries: total_resource_count()
        }

        summary = %{
          loaded: results.total_loaded,
          errors: results.total_errors,
          duration_ms: duration_ms
        }

        {:ok, new_state, summary}

      {:error, reason} ->
        Logger.error("Resource scan failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  ## Private — config

  defp load_config(opts) do
    env = Application.get_env(:prismatic_claude, __MODULE__, [])

    %{
      persistent_cache?: fetch(opts, env, :persistent_cache?, true),
      reconcile_on_start?: fetch(opts, env, :reconcile_on_start?, true),
      force_rebuild?: fetch(opts, env, :force_rebuild?, false),
      snapshot_dir: fetch(opts, env, :snapshot_dir, ".cache/prismatic_claude/resource_registry"),
      parser_version: fetch(opts, env, :parser_version, 1),
      schema_version: fetch(opts, env, :schema_version, 1),
      scan_roots: fetch(opts, env, :scan_roots, nil),
      strict_cache_startup?: fetch(opts, env, :strict_cache_startup?, false)
    }
  end

  defp fetch(opts, env, key, default) do
    Keyword.get(opts, key, Keyword.get(env, key, default))
  end

  ## Private — full scan helpers (legacy path)

  defp perform_scan do
    empty = empty_results()

    with {:ok, aiad_results} <- scan_directory(@aiad_dir, :aiad),
         {:ok, claude_results} <- scan_directory(@claude_dir, :claude) do
      {:ok, merge_scan_results(empty, aiad_results, claude_results)}
    end
  end

  defp scan_directory(dir, source) do
    if File.exists?(dir) do
      Logger.debug("Scanning #{source} directory: #{dir}")
      Loader.scan_directory(dir, source)
    else
      Logger.warning("Directory does not exist: #{dir}")
      {:ok, empty_results()}
    end
  end

  defp empty_results do
    %{
      agents: [],
      commands: [],
      policies: [],
      workflows: [],
      sessions: [],
      metadata: [],
      total_loaded: 0,
      total_errors: 0,
      errors: []
    }
  end

  defp merge_scan_results(base, aiad_results, claude_results) do
    %{
      agents: base.agents ++ aiad_results.agents ++ claude_results.agents,
      commands: base.commands ++ aiad_results.commands ++ claude_results.commands,
      policies: base.policies ++ aiad_results.policies ++ claude_results.policies,
      workflows: base.workflows ++ aiad_results.workflows ++ claude_results.workflows,
      sessions: base.sessions ++ aiad_results.sessions ++ claude_results.sessions,
      metadata: base.metadata ++ aiad_results.metadata ++ claude_results.metadata,
      total_loaded: aiad_results.total_loaded + claude_results.total_loaded,
      total_errors: aiad_results.total_errors + claude_results.total_errors,
      errors: aiad_results.errors ++ claude_results.errors
    }
  end

  defp populate_ets_tables(results) do
    Enum.each(@tables, &:ets.delete_all_objects/1)

    populate_table(Tables.table_for(:agent), results.agents)
    populate_table(Tables.table_for(:command), results.commands)
    populate_table(Tables.table_for(:policy), results.policies)
    populate_table(Tables.table_for(:workflow), results.workflows)
    populate_table(Tables.table_for(:session), results.sessions)
    populate_table(Tables.table_for(:metadata), results.metadata)
  end

  defp populate_table(table, entries) do
    Enum.each(entries, fn entry -> :ets.insert(table, {entry.id, entry}) end)
  end

  ## Private — shared helpers

  defp type_to_table(type), do: Tables.table_for(type)

  defp type_to_table_safe(type), do: Tables.table_for(type)

  defp count(type), do: table_size(Tables.table_for(type))

  defp apply_filter(entries, nil), do: entries
  defp apply_filter(entries, filter) when is_function(filter, 1), do: Enum.filter(entries, filter)

  defp apply_limit(entries, :infinity), do: entries

  defp apply_limit(entries, limit) when is_integer(limit) and limit > 0 do
    Enum.take(entries, limit)
  end

  defp matches_query?(entry, query) do
    query_lower = String.downcase(query)

    String.contains?(String.downcase(entry.name), query_lower) or
      String.contains?(String.downcase(entry.content), query_lower) or
      String.contains?(String.downcase(inspect(entry.metadata)), query_lower)
  end

  defp matches_metadata?(_entry, metadata_filter) when metadata_filter == %{}, do: true

  defp matches_metadata?(entry, metadata_filter) do
    Enum.all?(metadata_filter, fn {key, value} ->
      get_in(entry.parsed_metadata, [key]) == value
    end)
  end

  defp total_resource_count do
    Enum.reduce(@tables, 0, fn table, acc -> acc + table_size(table) end)
  end

  defp table_size(table) do
    case :ets.info(table, :size) do
      n when is_integer(n) -> n
      _ -> 0
    end
  end

  defp emit_scan_telemetry(results, duration_ms) do
    :telemetry.execute(
      [:prismatic_claude, :resource_registry, :scan_complete],
      %{
        duration_ms: duration_ms,
        total_loaded: results.total_loaded,
        total_errors: results.total_errors
      },
      %{
        agents_count: length(results.agents),
        commands_count: length(results.commands),
        policies_count: length(results.policies),
        workflows_count: length(results.workflows),
        sessions_count: length(results.sessions),
        metadata_count: length(results.metadata)
      }
    )
  end

  # Idempotent ETS table creation. Returns the existing reference if the named table
  # already exists (GenServer restart, or the parallel-compile race documented in RC15 —
  # bare `:ets.new/2` raises ArgumentError if the named table already exists).
  defp ensure_ets_table(name, opts) do
    case :ets.whereis(name) do
      :undefined -> :ets.new(name, opts)
      ref -> ref
    end
  end
end
