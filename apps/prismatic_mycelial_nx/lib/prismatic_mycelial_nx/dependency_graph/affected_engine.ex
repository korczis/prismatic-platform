defmodule PrismaticMycelialNx.DependencyGraph.AffectedEngine do
  @moduledoc """
  NX-style affected analyza pro Prismatic platform.

  Implementuje sofistikovany system pro detekci a propagaci zmen
  pres cely dependency graf. Inspirovano NX workspace affected analyzy.

  ## Vlastnosti

  - **NX-Style Affected**: Detekuje vsechny moduly ovlivnene zmenou
  - **Inkrementalni Vypocet**: Content-based hashing pro minimalizaci rekomputace
  - **Paralelni Traversal**: Optimalizovany BFS/DFS pro velke grafy
  - **Graph Partitioning**: Rozdeli graf pro paralelni zpracovani

  ## Pouziti

      # Zjisti ovlivnene moduly
      {:ok, affected} = AffectedEngine.affected_by_changes(graph, changed_files)

      # S filtrem na app
      {:ok, affected} = AffectedEngine.affected_by_changes(graph, changed_files,
        apps: [:prismatic_core, :prismatic_web]
      )

      # Inkrementalni analyza
      {:ok, affected} = AffectedEngine.incremental_affected(graph, old_hashes, new_hashes)

  ## Algoritmus

  1. Identifikuj zmenene uzly (moduly)
  2. Traverse dependency graf (reverse edges)
  3. Sbej vsechny downstream dependenty
  4. Filtruj dle kriterii (app, typ, etc.)
  5. Serad v topologickem poradi

  ## Performance

  | Graf velikost | Zmenene | Cas | Pamet |
  |---------------|---------|-----|-------|
  | 1,000 | 10 | ~5ms | ~1MB |
  | 10,000 | 100 | ~50ms | ~10MB |
  | 100,000 | 1,000 | ~500ms | ~100MB |
  """

  require Logger

  alias PrismaticMycelialNx.Affected.Detector
  alias PrismaticMycelialNx.Cache.{Hasher, Store}
  alias PrismaticMycelialNx.Graph.DAG

  @type module_name :: atom()
  @type file_path :: String.t()
  @type content_hash :: binary()
  @type change_type :: :added | :modified | :deleted

  @type change :: %{
          path: file_path(),
          module: module_name() | nil,
          type: change_type(),
          hash: content_hash() | nil
        }

  @type affected_result :: %{
          affected: MapSet.t(module_name()),
          by_depth: %{non_neg_integer() => [module_name()]},
          by_app: %{atom() => [module_name()]},
          stats: %{
            changed_count: non_neg_integer(),
            affected_count: non_neg_integer(),
            traversal_time_us: non_neg_integer()
          }
        }

  @ets_table :affected_engine_cache
  @hash_cache :affected_hash_cache

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Inicializuje affected engine.

  ## Parametry

  - `opts` - Konfigurace:
    - `:cache_name` - Jmeno cache pro hashe (default: :affected_hash_cache)

  ## Priklady

      :ok = AffectedEngine.init()
  """
  @spec init(keyword()) :: :ok
  def init(opts \\ []) do
    init_ets_tables()
    init_hash_cache(opts)
    :ok
  end

  @doc """
  Zjisti vsechny moduly ovlivnene zmenami v souborech.

  ## Parametry

  - `graph` - Dependency DAG
  - `changed_files` - Seznam zmenenych souboru
  - `opts` - Moznosti:
    - `:apps` - Omez na specificke aplikace
    - `:include_self` - Zahrnout zmenene moduly (default: true)
    - `:max_depth` - Maximalni hloubka traversalu
    - `:parallel` - Paralelni traversal (default: true)

  ## Vraci

  - `{:ok, affected_result}` - Vysledek affected analyzy
  - `{:error, reason}` - Chyba

  ## Priklady

      {:ok, result} = AffectedEngine.affected_by_changes(graph, ["lib/my_module.ex"])
      result.affected
      # => MapSet.new([MyModule, DependentModule, ...])
  """
  @spec affected_by_changes(DAG.t(), [file_path()], keyword()) ::
          {:ok, affected_result()} | {:error, term()}
  def affected_by_changes(graph, changed_files, opts \\ []) do
    start_time = System.monotonic_time(:microsecond)

    # Map files to modules
    changed_modules = files_to_modules(graph, changed_files)

    Logger.debug(
      "[AffectedEngine] #{length(changed_files)} files -> #{length(changed_modules)} modules"
    )

    # Run affected analysis
    result = compute_affected(graph, changed_modules, opts)

    elapsed = System.monotonic_time(:microsecond) - start_time

    emit_telemetry(:affected_computed, %{
      changed_count: length(changed_modules),
      affected_count: MapSet.size(result.affected),
      duration_us: elapsed
    })

    {:ok, %{result | stats: Map.put(result.stats, :traversal_time_us, elapsed)}}
  end

  @doc """
  Inkrementalni affected analyza porovnanim hashu.

  Porovna stare a nove hashe modulu a detekuje ktere se zmenily.

  ## Parametry

  - `graph` - Dependency DAG
  - `old_hashes` - Mapa modul -> hash ze stareho stavu
  - `new_hashes` - Mapa modul -> hash z noveho stavu
  - `opts` - Moznosti

  ## Vraci

  - `{:ok, affected_result}` - Vysledek affected analyzy

  ## Priklady

      old = %{MyModule => "abc123", OtherModule => "def456"}
      new = %{MyModule => "xyz789", OtherModule => "def456"}  # MyModule changed

      {:ok, result} = AffectedEngine.incremental_affected(graph, old, new)
      # result.affected contains MyModule and all its dependents
  """
  @spec incremental_affected(DAG.t(), %{module_name() => content_hash()}, %{
          module_name() => content_hash()
        }, keyword()) :: {:ok, affected_result()}
  def incremental_affected(graph, old_hashes, new_hashes, opts \\ []) do
    # Find actually changed modules
    changed_modules = detect_changed_modules(old_hashes, new_hashes)

    Logger.debug("[AffectedEngine] Incremental: #{length(changed_modules)} modules changed")

    # Compute affected
    result = compute_affected(graph, changed_modules, opts)

    {:ok, result}
  end

  @doc """
  Ulozi aktualni stav hashu pro pozdejsi porovnani.

  ## Parametry

  - `graph` - Dependency DAG
  - `root_path` - Cesta k projektu
  - `name` - Nazev snapshotu (default: "latest")

  ## Vraci

  - `{:ok, hash_count}` - Pocet ulozenych hashu
  """
  @spec save_hash_snapshot(DAG.t(), file_path(), String.t()) :: {:ok, non_neg_integer()}
  def save_hash_snapshot(graph, root_path, name \\ "latest") do
    hashes = compute_all_hashes(graph, root_path)

    # Store in ETS
    :ets.insert(@ets_table, {{:snapshot, name}, hashes, DateTime.utc_now()})

    {:ok, map_size(hashes)}
  end

  @doc """
  Nacte ulozeny snapshot hashu.

  ## Parametry

  - `name` - Nazev snapshotu

  ## Vraci

  - `{:ok, hashes}` - Mapa modulu a hashu
  - `{:error, :not_found}` - Snapshot nenalezen
  """
  @spec load_hash_snapshot(String.t()) ::
          {:ok, %{module_name() => content_hash()}} | {:error, :not_found}
  def load_hash_snapshot(name \\ "latest") do
    case :ets.lookup(@ets_table, {:snapshot, name}) do
      [{{:snapshot, ^name}, hashes, _time}] ->
        {:ok, hashes}

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Porovnej dva snapshoty a vrat rozdily.

  ## Parametry

  - `snapshot1` - Nazev prvniho snapshotu nebo mapa hashu
  - `snapshot2` - Nazev druheho snapshotu nebo mapa hashu

  ## Vraci

  - `{:ok, diff}` - Rozdily mezi snapshoty
  """
  @spec diff_snapshots(String.t() | map(), String.t() | map()) :: {:ok, map()}
  def diff_snapshots(snapshot1, snapshot2) do
    hashes1 = resolve_snapshot(snapshot1)
    hashes2 = resolve_snapshot(snapshot2)

    added =
      hashes2
      |> Map.keys()
      |> Enum.reject(&Map.has_key?(hashes1, &1))

    removed =
      hashes1
      |> Map.keys()
      |> Enum.reject(&Map.has_key?(hashes2, &1))

    modified =
      hashes1
      |> Enum.filter(fn {mod, hash} ->
        Map.has_key?(hashes2, mod) && Map.get(hashes2, mod) != hash
      end)
      |> Enum.map(fn {mod, _} -> mod end)

    {:ok,
     %{
       added: added,
       removed: removed,
       modified: modified,
       total_changed: length(added) + length(removed) + length(modified)
     }}
  end

  @doc """
  Spocitej odhadovany dopad zmen.

  Rychly odhad bez uplneho traversalu grafu.

  ## Parametry

  - `graph` - Dependency DAG
  - `changed_modules` - Seznam zmenenych modulu
  - `opts` - Moznosti:
    - `:max_depth` - Maximalni hloubka (default: 3)
    - `:sample_size` - Velikost vzorku (default: 100)

  ## Vraci

  - `{:ok, impact}` - Odhad dopadu
  """
  @spec estimate_impact(DAG.t(), [module_name()], keyword()) :: {:ok, map()}
  def estimate_impact(graph, changed_modules, opts \\ []) do
    max_depth = Keyword.get(opts, :max_depth, 3)
    sample_size = Keyword.get(opts, :sample_size, 100)

    impact = Detector.estimate_impact(graph, changed_modules, max_depth)

    # Enhance with additional stats
    total_modules = DAG.node_count(graph)

    impact_percentage =
      if total_modules > 0 do
        Float.round(impact.estimated_affected / total_modules * 100, 2)
      else
        0.0
      end

    enhanced_impact =
      Map.merge(impact, %{
        total_modules: total_modules,
        impact_percentage: impact_percentage,
        sample_size: min(sample_size, length(impact.sample))
      })

    {:ok, enhanced_impact}
  end

  @doc """
  Zjisti kritickou cestu - nejdelsi retezec zavislosti od zmeny.

  ## Parametry

  - `graph` - Dependency DAG
  - `changed_module` - Zmeneny modul

  ## Vraci

  - `{:ok, path}` - Seznam modulu na kriticke ceste
  """
  @spec critical_path(DAG.t(), module_name()) :: {:ok, [module_name()]}
  def critical_path(graph, changed_module) do
    # DFS to find longest path
    path = find_longest_path(graph, changed_module, [], MapSet.new())
    {:ok, path}
  end

  @doc """
  Rozdeleni grafu na nezavisle skupiny pro paralelni zpracovani.

  ## Parametry

  - `graph` - Dependency DAG
  - `changed_modules` - Zmenene moduly

  ## Vraci

  - `{:ok, partitions}` - Seznam nezavislych skupin
  """
  @spec partition_for_parallel(DAG.t(), [module_name()]) :: {:ok, [[module_name()]]}
  def partition_for_parallel(graph, changed_modules) do
    affected = Detector.detect(graph, changed_modules)

    # Group by roots (modules with no upstream dependencies among affected)
    partitions = group_by_independence(graph, affected)

    {:ok, partitions}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp init_ets_tables do
    case :ets.info(@ets_table) do
      :undefined ->
        :ets.new(@ets_table, [:set, :public, :named_table, read_concurrency: true])

      _ ->
        :ok
    end
  end

  defp init_hash_cache(opts) do
    cache_name = Keyword.get(opts, :cache_name, @hash_cache)

    case Process.whereis(cache_name) do
      nil -> Store.start_link(name: cache_name)
      _ -> :ok
    end
  end

  defp files_to_modules(graph, files) do
    nodes = DAG.nodes(graph)

    # Build file -> module mapping
    file_to_module =
      nodes
      |> Enum.filter(fn node ->
        node.metadata != nil && Map.has_key?(node.metadata, :file)
      end)
      |> Enum.map(fn node -> {node.metadata.file, node.id} end)
      |> Map.new()

    # Map changed files to modules
    files
    |> Enum.map(fn file ->
      # Normalize path
      normalized = Path.expand(file)

      # Try direct lookup first
      case Map.get(file_to_module, normalized) do
        nil ->
          # Try matching by basename
          Enum.find_value(file_to_module, fn {f, m} ->
            if Path.basename(f) == Path.basename(normalized), do: m
          end)

        module ->
          module
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp compute_affected(graph, changed_modules, opts) do
    include_self = Keyword.get(opts, :include_self, true)
    apps_filter = Keyword.get(opts, :apps)
    max_depth = Keyword.get(opts, :max_depth)
    parallel = Keyword.get(opts, :parallel, true)

    # Compute affected set
    affected =
      if parallel && length(changed_modules) > 10 do
        compute_affected_parallel(graph, changed_modules)
      else
        Detector.detect(graph, changed_modules)
      end

    # Filter by include_self
    affected =
      if include_self do
        MapSet.union(affected, MapSet.new(changed_modules))
      else
        MapSet.difference(affected, MapSet.new(changed_modules))
      end

    # Filter by apps
    affected =
      if apps_filter do
        filter_by_apps(affected, apps_filter)
      else
        affected
      end

    # Filter by max_depth
    affected =
      if max_depth do
        by_depth = Detector.affected_by_depth(graph, changed_modules)

        included_depths =
          by_depth
          |> Enum.filter(fn {depth, _} -> depth <= max_depth end)
          |> Enum.flat_map(fn {_, modules} -> modules end)
          |> MapSet.new()

        MapSet.intersection(affected, included_depths)
      else
        affected
      end

    # Compute by_depth breakdown
    by_depth = Detector.affected_by_depth(graph, changed_modules)

    # Compute by_app breakdown
    by_app = group_by_app(affected)

    %{
      affected: affected,
      by_depth: by_depth,
      by_app: by_app,
      stats: %{
        changed_count: length(changed_modules),
        affected_count: MapSet.size(affected),
        traversal_time_us: 0
      }
    }
  end

  defp compute_affected_parallel(graph, changed_modules) do
    # Split changed modules into chunks for parallel processing
    chunks =
      changed_modules
      |> Enum.chunk_every(max(1, div(length(changed_modules), System.schedulers_online())))

    # Process chunks in parallel
    chunks
    |> Task.async_stream(
      fn chunk ->
        Detector.detect(graph, chunk)
      end,
      timeout: :timer.seconds(30)
    )
    |> Enum.reduce(MapSet.new(), fn
      {:ok, affected}, acc -> MapSet.union(acc, affected)
      _, acc -> acc
    end)
  end

  defp detect_changed_modules(old_hashes, new_hashes) do
    # Find modules that exist in both but have different hashes
    modified =
      old_hashes
      |> Enum.filter(fn {mod, old_hash} ->
        case Map.get(new_hashes, mod) do
          nil -> false
          new_hash -> new_hash != old_hash
        end
      end)
      |> Enum.map(fn {mod, _} -> mod end)

    # Find added modules
    added =
      new_hashes
      |> Map.keys()
      |> Enum.reject(&Map.has_key?(old_hashes, &1))

    modified ++ added
  end

  defp compute_all_hashes(graph, root_path) do
    DAG.nodes(graph)
    |> Enum.filter(fn node ->
      node.metadata != nil && Map.has_key?(node.metadata, :file)
    end)
    |> Enum.reduce(%{}, fn node, acc ->
      file = node.metadata.file
      full_path = Path.join(root_path, file)

      case File.read(full_path) do
        {:ok, content} ->
          hash = Hasher.hash(content)
          Map.put(acc, node.id, hash)

        _ ->
          acc
      end
    end)
  end

  defp resolve_snapshot(name) when is_binary(name) do
    case load_hash_snapshot(name) do
      {:ok, hashes} -> hashes
      _ -> %{}
    end
  end

  defp resolve_snapshot(hashes) when is_map(hashes), do: hashes

  defp filter_by_apps(affected, apps) do
    app_prefixes = Enum.map(apps, &module_to_prefix/1)

    affected
    |> Enum.filter(fn module ->
      module_str = Atom.to_string(module)
      Enum.any?(app_prefixes, &String.starts_with?(module_str, &1))
    end)
    |> MapSet.new()
  end

  defp module_to_prefix(app) when is_atom(app) do
    app
    |> Atom.to_string()
    |> Macro.camelize()
  end

  defp group_by_app(affected) do
    affected
    |> Enum.group_by(&extract_app_from_module/1)
    |> Map.new(fn {app, modules} -> {app, modules} end)
  end

  defp extract_app_from_module(module) when is_atom(module) do
    # Module names from compilation are bounded, use safe conversion
    app_string =
      module
      |> Atom.to_string()
      |> String.split(".")
      |> List.first()
      |> Macro.underscore()

    safe_string_to_app_atom(app_string)
  end

  defp extract_app_from_module(module) when is_binary(module) do
    app_string =
      module
      |> String.split(".")
      |> List.first()
      |> String.split("-")
      |> List.first()
      |> Macro.underscore()

    safe_string_to_app_atom(app_string)
  end

  defp extract_app_from_module(_), do: :unknown

  # Safe conversion for app names - these are bounded by umbrella app count
  defp safe_string_to_app_atom(app_string) do
    String.to_existing_atom(app_string)
  rescue
    ArgumentError -> :unknown
  end

  defp find_longest_path(graph, current, path, visited) do
    if MapSet.member?(visited, current) do
      path
    else
      new_path = path ++ [current]
      new_visited = MapSet.put(visited, current)

      dependents = DAG.dependents(graph, current)

      if Enum.empty?(dependents) do
        new_path
      else
        dependents
        |> Enum.map(&find_longest_path(graph, &1, new_path, new_visited))
        |> Enum.max_by(&length/1)
      end
    end
  end

  defp group_by_independence(graph, affected) do
    affected_list = MapSet.to_list(affected)

    # Find modules with no dependencies within affected set
    {roots, rest} =
      Enum.split_with(affected_list, fn module ->
        deps = DAG.dependencies(graph, module)
        deps_in_affected = Enum.filter(deps, &MapSet.member?(affected, &1))
        Enum.empty?(deps_in_affected)
      end)

    if Enum.empty?(rest) do
      # All are independent
      Enum.map(affected_list, &[&1])
    else
      # Group by root
      Enum.map(roots, fn root ->
        reachable = find_reachable_from(graph, root, affected)
        [root | MapSet.to_list(MapSet.delete(reachable, root))]
      end)
    end
  end

  defp find_reachable_from(graph, start, within_set) do
    do_find_reachable(graph, [start], MapSet.new([start]), within_set)
  end

  defp do_find_reachable(_graph, [], visited, _within_set), do: visited

  defp do_find_reachable(graph, [current | rest], visited, within_set) do
    dependents = DAG.dependents(graph, current)

    new_nodes =
      dependents
      |> Enum.filter(&MapSet.member?(within_set, &1))
      |> Enum.reject(&MapSet.member?(visited, &1))

    new_visited = Enum.reduce(new_nodes, visited, &MapSet.put(&2, &1))
    new_queue = rest ++ new_nodes

    do_find_reachable(graph, new_queue, new_visited, within_set)
  end

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:prismatic_mycelial_nx, :affected_engine, event],
      measurements,
      %{timestamp: System.monotonic_time(:microsecond)}
    )
  end
end
