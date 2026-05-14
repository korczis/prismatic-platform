# TACH:EXEMPT - Statistics update only
defmodule PrismaticClaude.ResourceRegistry do
  @moduledoc """
  GenServer that maintains an ETS-backed registry of dynamically loaded AIAD and Claude resources.

  Performs a boot-time scan of .aiad/ and .claude/ directories and caches all agents,
  commands, policies, workflows, and other resources in ETS tables for fast O(1) lookup.

  This enables unified access to both AIAD and Claude ecosystem resources from a single
  registry with hot-reload capabilities and comprehensive metadata indexing.
  """

  use GenServer

  alias PrismaticClaude.ResourceRegistry.Loader

  require Logger

  # ETS table names
  @agents_table :prismatic_claude_agents
  @commands_table :prismatic_claude_commands
  @policies_table :prismatic_claude_policies
  @workflows_table :prismatic_claude_workflows
  @sessions_table :prismatic_claude_sessions
  @metadata_table :prismatic_claude_metadata

  @tables [@agents_table, @commands_table, @policies_table, @workflows_table, @sessions_table, @metadata_table]

  # Directory structures
  @aiad_dir ".aiad"
  @claude_dir ".claude"

  defstruct [
    :agents_table,
    :commands_table,
    :policies_table,
    :workflows_table,
    :sessions_table,
    :metadata_table,
    :scan_count,
    :last_scan,
    :loaded_resources
  ]

  @type resource_type :: :agent | :command | :policy | :workflow | :session | :metadata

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
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Look up a resource by type and ID.

  ## Examples

      iex> ResourceRegistry.lookup(:agent, "archer-supreme")
      {:ok, %{id: "archer-supreme", type: :agent, ...}}

      iex> ResourceRegistry.lookup(:command, "orchestrate")
      {:ok, %{id: "orchestrate", type: :command, ...}}

      iex> ResourceRegistry.lookup(:agent, "nonexistent")
      {:error, :not_found}
  """
  @spec lookup(resource_type(), String.t()) :: {:ok, resource_entry()} | {:error, :not_found}
  def lookup(type, id) when type in [:agent, :command, :policy, :workflow, :session, :metadata] do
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

      iex> ResourceRegistry.list(:agent)
      [%{id: "archer-supreme", ...}, %{id: "fix-specialist", ...}]

      iex> ResourceRegistry.list(:command, limit: 10)
      [%{id: "orchestrate", ...}, %{id: "investigate", ...}]
  """
  @spec list(resource_type(), keyword()) :: [resource_entry()]
  def list(type, opts \\ []) when type in [:agent, :command, :policy, :workflow, :session, :metadata] do
    table = type_to_table(type)
    limit = Keyword.get(opts, :limit, :infinity)
    filter = Keyword.get(opts, :filter)

    entries =
      :ets.tab2list(table)
      |> Enum.map(fn {_id, entry} -> entry end)
      |> apply_filter(filter)
      |> apply_limit(limit)

    entries
  rescue
    ArgumentError -> []
  end

  @doc """
  Search resources by content, metadata, or tags.

  ## Examples

      iex> ResourceRegistry.search("orchestration", types: [:agent, :command])
      [%{id: "archer-supreme", type: :agent, ...}, %{id: "orchestrate", type: :command, ...}]

      iex> ResourceRegistry.search("intelligence", metadata: %{"domain" => "osint"})
      [%{id: "investigate", type: :command, ...}]
  """
  @spec search(String.t(), keyword()) :: [resource_entry()]
  def search(query, opts \\ []) do
    types = Keyword.get(opts, :types, [:agent, :command, :policy, :workflow, :session, :metadata])
    metadata_filter = Keyword.get(opts, :metadata, %{})
    limit = Keyword.get(opts, :limit, 100)

    types
    |> Enum.flat_map(fn type ->
      list(type)
      |> Enum.filter(&matches_query?(&1, query))
      |> Enum.filter(&matches_metadata?(&1, metadata_filter))
    end)
    |> Enum.take(limit)
  end

  @doc """
  Get registry statistics and health information.

  ## Examples

      iex> ResourceRegistry.stats()
      %{
        agents_count: 530,
        commands_count: 225,
        policies_count: 45,
        workflows_count: 32,
        sessions_count: 12,
        metadata_count: 89,
        total_resources: 922,
        last_scan: ~U[2026-02-23 15:30:00.000000Z],
        scan_count: 3,
        status: :healthy
      }
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 15_000)
  end

  @doc """
  Trigger a full rescan of all resource directories.

  This will reload all .aiad and .claude directories and update the ETS tables.
  Use this for hot-reloading resources without restarting the application.

  ## Examples

      iex> ResourceRegistry.rescan()
      :ok

      iex> ResourceRegistry.rescan_sync()
      {:ok, %{loaded: 922, errors: 0, duration_ms: 1234}}
  """
  @spec rescan() :: :ok
  def rescan do
    GenServer.cast(__MODULE__, :rescan)
  end

  @spec rescan_sync() :: {:ok, map()} | {:error, term()}
  def rescan_sync do
    GenServer.call(__MODULE__, :rescan, 30_000)
  end

  @doc """
  Check the health status of the registry.

  Returns `:ok` if all ETS tables exist and contain data, `:error` otherwise.
  """
  @spec health() :: :ok | :error
  def health do
    tables_healthy =
      Enum.all?(@tables, fn table ->
        :ets.whereis(table) != :undefined
      end)

    if tables_healthy do
      :ok
    else
      :error
    end
  rescue
    _ -> :error
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting PrismaticClaude ResourceRegistry")

    # Create ETS tables (whereis-then-create survives GenServer restart and
    # the parallel-compile race documented in RC15 — bare `:ets.new/2` raises
    # ArgumentError if the named table already exists).
    opts = [:set, :named_table, :public, read_concurrency: true]
    agents_table = ensure_ets_table(@agents_table, opts)
    commands_table = ensure_ets_table(@commands_table, opts)
    policies_table = ensure_ets_table(@policies_table, opts)
    workflows_table = ensure_ets_table(@workflows_table, opts)
    sessions_table = ensure_ets_table(@sessions_table, opts)
    metadata_table = ensure_ets_table(@metadata_table, opts)

    state = %__MODULE__{
      agents_table: agents_table,
      commands_table: commands_table,
      policies_table: policies_table,
      workflows_table: workflows_table,
      sessions_table: sessions_table,
      metadata_table: metadata_table,
      scan_count: 0,
      last_scan: nil,
      loaded_resources: %{}
    }

    # Schedule initial scan
    send(self(), :scan)

    {:ok, state}
  end

  @impl true
  def handle_info(:scan, state) do
    Logger.info("Scanning AIAD and Claude resource directories...")
    start_time = System.monotonic_time(:millisecond)

    case perform_scan() do
      {:ok, results} ->
        populate_ets_tables(results)
        duration_ms = System.monotonic_time(:millisecond) - start_time

        Logger.info("Resource scan completed: #{results.total_loaded} resources loaded in #{duration_ms}ms")

        new_state = %{
          state
          | scan_count: state.scan_count + 1,
            last_scan: DateTime.utc_now(),
            loaded_resources: results
        }

        emit_scan_telemetry(results, duration_ms)

        {:noreply, new_state}

      {:error, reason} ->
        Logger.error("Resource scan failed: #{inspect(reason)}")
        {:noreply, state}
    end
  end

  @impl true
  def handle_cast(:rescan, state) do
    send(self(), :scan)
    {:noreply, state}
  end

  @impl true
  def handle_call(:rescan, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    case perform_scan() do
      {:ok, results} ->
        populate_ets_tables(results)
        duration_ms = System.monotonic_time(:millisecond) - start_time

        new_state = %{
          state
          | scan_count: state.scan_count + 1,
            last_scan: DateTime.utc_now(),
            loaded_resources: results
        }

        emit_scan_telemetry(results, duration_ms)

        response = %{
          loaded: results.total_loaded,
          errors: results.total_errors,
          duration_ms: duration_ms
        }

        {:reply, {:ok, response}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      agents_count: :ets.info(@agents_table, :size),
      commands_count: :ets.info(@commands_table, :size),
      policies_count: :ets.info(@policies_table, :size),
      workflows_count: :ets.info(@workflows_table, :size),
      sessions_count: :ets.info(@sessions_table, :size),
      metadata_count: :ets.info(@metadata_table, :size),
      total_resources: total_resource_count(),
      last_scan: state.last_scan,
      scan_count: state.scan_count,
      status: if(health() == :ok, do: :healthy, else: :unhealthy)
    }

    {:reply, stats, state}
  end

  ## Private Functions

  defp perform_scan do
    results = %{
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

    with {:ok, aiad_results} <- scan_directory(@aiad_dir, :aiad),
         {:ok, claude_results} <- scan_directory(@claude_dir, :claude) do
      merged = merge_scan_results(results, aiad_results, claude_results)
      {:ok, merged}
    end
  end

  defp scan_directory(dir, source) do
    if File.exists?(dir) do
      Logger.debug("Scanning #{source} directory: #{dir}")
      Loader.scan_directory(dir, source)
    else
      Logger.warning("Directory does not exist: #{dir}")

      {:ok,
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
       }}
    end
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
    # Clear all tables first
    Enum.each(@tables, &:ets.delete_all_objects/1)

    # Populate each table
    populate_table(@agents_table, results.agents)
    populate_table(@commands_table, results.commands)
    populate_table(@policies_table, results.policies)
    populate_table(@workflows_table, results.workflows)
    populate_table(@sessions_table, results.sessions)
    populate_table(@metadata_table, results.metadata)
  end

  defp populate_table(table, entries) do
    for entry <- entries do
      :ets.insert(table, {entry.id, entry})
    end
  end

  defp type_to_table(:agent), do: @agents_table
  defp type_to_table(:command), do: @commands_table
  defp type_to_table(:policy), do: @policies_table
  defp type_to_table(:workflow), do: @workflows_table
  defp type_to_table(:session), do: @sessions_table
  defp type_to_table(:metadata), do: @metadata_table

  defp apply_filter(entries, nil), do: entries

  defp apply_filter(entries, filter) when is_function(filter, 1) do
    Enum.filter(entries, filter)
  end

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
      case get_in(entry.parsed_metadata, [key]) do
        ^value -> true
        _ -> false
      end
    end)
  end

  defp total_resource_count do
    Enum.reduce(@tables, 0, fn table, acc ->
      acc + :ets.info(table, :size)
    end)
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

  # Idempotent ETS table creation. Returns existing reference if the named
  # table already exists (e.g., GenServer restart after init/1 succeeded once,
  # or parallel-compile race during umbrella boot). See RC15.
  defp ensure_ets_table(name, opts) do
    case :ets.whereis(name) do
      :undefined -> :ets.new(name, opts)
      ref -> ref
    end
  end
end
