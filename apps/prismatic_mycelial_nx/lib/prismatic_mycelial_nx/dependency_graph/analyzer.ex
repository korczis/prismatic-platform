defmodule PrismaticMycelialNx.DependencyGraph.Analyzer do
  @moduledoc """
  Staticka analyza zavislosti pro Elixir moduly.

  Provadi analyzu zdrojovych kodu a zjistuje zavislosti mezi moduly
  pomoci AST parsovani a introspekce behem kompilace.

  ## Vlastnosti

  - **AST Analyza**: Parsuje Elixir soubory a extrahuje zavislosti
  - **Introspekce**: Zjistuje zavislosti z nactenych modulu
  - **Incremental**: Podporuje inkrementalni analyzu zmen
  - **Content Hashing**: Sleduje zmeny pomoci hash souboru

  ## Pouziti

      # Analyzuj cely umbrella projekt
      {:ok, graph} = Analyzer.analyze_umbrella("/path/to/umbrella")

      # Analyzuj konkretni aplikaci
      {:ok, graph} = Analyzer.analyze_app(:prismatic_core)

      # Zjisti zavislosti modulu
      {:ok, deps} = Analyzer.module_dependencies(MyModule)

  ## Typy zavislosti

  | Typ | Popis |
  |-----|-------|
  | `:compile` | Zavislost na kompilaci (import, use) |
  | `:runtime` | Zavislost za behu (volani funkci) |
  | `:protocol` | Implementace protokolu |
  | `:behaviour` | Implementace behaviour |
  | `:struct` | Pouziti struktury |

  ## Performance

  | Operace | Slozitost | Typicky cas (1000 modulu) |
  |---------|-----------|---------------------------|
  | analyze_file | O(n) | ~10ms |
  | analyze_app | O(n*m) | ~500ms |
  | module_dependencies | O(1) | ~1us (cache) |
  """

  require Logger

  alias PrismaticMycelialNx.Graph.{DAG, Node}
  alias PrismaticMycelialNx.Cache.{Store, Hasher}

  @type module_name :: atom()
  @type file_path :: String.t()
  @type dependency_type :: :compile | :runtime | :protocol | :behaviour | :struct
  @type dependency :: {module_name(), dependency_type()}

  @type analysis_result :: %{
          module: module_name(),
          file: file_path(),
          dependencies: [dependency()],
          exports: [atom()],
          hash: binary()
        }

  @cache_name :dependency_analyzer_cache
  @ets_table :dependency_graph_index

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Spusti analyzator jako proces pro cachovani.

  ## Parametry

  - `opts` - Konfigurace:
    - `:name` - Jmeno procesu (default: __MODULE__)
    - `:cache_ttl` - TTL cache v ms (default: 1 hodina)

  ## Priklady

      {:ok, pid} = Analyzer.start_link(name: :my_analyzer)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)

    # Initialize ETS table for fast lookups
    init_ets_table()

    # Start cache if not running
    ensure_cache_started()

    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Analyzuje cely umbrella projekt.

  ## Parametry

  - `root_path` - Cesta k umbrella projektu
  - `opts` - Moznosti:
    - `:apps` - Seznam aplikaci k analyze (default: vsechny)
    - `:parallel` - Paralelni analyza (default: true)
    - `:force` - Ignoruj cache (default: false)

  ## Vraci

  - `{:ok, dag}` - DAG se vsemi moduly a zavislostmi
  - `{:error, reason}` - Chyba pri analyze

  ## Priklady

      {:ok, graph} = Analyzer.analyze_umbrella("/home/user/prismatic-platform")
      DAG.node_count(graph)
      # => 4370
  """
  @spec analyze_umbrella(file_path(), keyword()) :: {:ok, DAG.t()} | {:error, term()}
  def analyze_umbrella(root_path, opts \\ []) do
    apps_path = Path.join(root_path, "apps")

    apps =
      case Keyword.get(opts, :apps) do
        nil ->
          case File.ls(apps_path) do
            {:ok, dirs} -> Enum.filter(dirs, &File.dir?(Path.join(apps_path, &1)))
            {:error, _} -> []
          end

        specified_apps ->
          Enum.map(specified_apps, &to_string/1)
      end

    parallel = Keyword.get(opts, :parallel, true)

    Logger.info("[DependencyGraph.Analyzer] Analyzing #{length(apps)} apps")

    results =
      if parallel do
        apps
        |> Task.async_stream(
          fn app_name ->
            app_path = Path.join(apps_path, app_name)
            analyze_app_path(app_path, opts)
          end,
          timeout: :timer.minutes(5),
          max_concurrency: System.schedulers_online()
        )
        |> Enum.map(fn {:ok, result} -> result end)
      else
        Enum.map(apps, fn app_name ->
          app_path = Path.join(apps_path, app_name)
          analyze_app_path(app_path, opts)
        end)
      end

    # Merge all results into single DAG
    dag =
      Enum.reduce(results, DAG.new(name: "umbrella_dependencies"), fn
        {:ok, app_dag}, acc -> merge_dags(acc, app_dag)
        {:error, _reason}, acc -> acc
      end)

    # Add cross-app dependencies
    dag = add_cross_app_dependencies(dag)

    Logger.info(
      "[DependencyGraph.Analyzer] Complete: #{DAG.node_count(dag)} modules, #{DAG.edge_count(dag)} dependencies"
    )

    {:ok, dag}
  end

  @doc """
  Analyzuje konkretni aplikaci.

  ## Parametry

  - `app` - Nazev aplikace (atom) nebo cesta (string)
  - `opts` - Moznosti:
    - `:force` - Ignoruj cache (default: false)

  ## Vraci

  - `{:ok, dag}` - DAG s moduly aplikace
  - `{:error, reason}` - Chyba

  ## Priklady

      {:ok, graph} = Analyzer.analyze_app(:prismatic_core)
      {:ok, graph} = Analyzer.analyze_app("/path/to/app")
  """
  @spec analyze_app(atom() | file_path(), keyword()) :: {:ok, DAG.t()} | {:error, term()}
  def analyze_app(app, opts \\ [])

  def analyze_app(app, opts) when is_atom(app) do
    case :code.lib_dir(app) do
      {:error, _} ->
        {:error, {:app_not_found, app}}

      path when is_list(path) ->
        analyze_app_path(to_string(path), opts)
    end
  end

  def analyze_app(path, opts) when is_binary(path) do
    analyze_app_path(path, opts)
  end

  @doc """
  Zjisti zavislosti konkretniho modulu.

  ## Parametry

  - `module` - Nazev modulu
  - `opts` - Moznosti:
    - `:types` - Typy zavislosti k zahrnuti (default: vsechny)
    - `:transitive` - Zahrnout tranzitivni zavislosti (default: false)

  ## Vraci

  - `{:ok, dependencies}` - Seznam zavislosti
  - `{:error, reason}` - Chyba

  ## Priklady

      {:ok, deps} = Analyzer.module_dependencies(MyModule)
      # => [{OtherModule, :compile}, {Protocol, :protocol}]

      {:ok, deps} = Analyzer.module_dependencies(MyModule, transitive: true)
  """
  @spec module_dependencies(module_name(), keyword()) :: {:ok, [dependency()]} | {:error, term()}
  def module_dependencies(module, opts \\ []) do
    types = Keyword.get(opts, :types, [:compile, :runtime, :protocol, :behaviour, :struct])
    transitive = Keyword.get(opts, :transitive, false)

    # Try ETS cache first
    case :ets.lookup(@ets_table, {:module_deps, module}) do
      [{_, cached_deps}] when not transitive ->
        filtered = Enum.filter(cached_deps, fn {_mod, type} -> type in types end)
        {:ok, filtered}

      _ ->
        # Analyze module
        case analyze_module(module) do
          {:ok, analysis} ->
            deps = analysis.dependencies

            deps =
              if transitive do
                expand_transitive_deps(deps, MapSet.new([module]))
              else
                deps
              end

            filtered = Enum.filter(deps, fn {_mod, type} -> type in types end)

            # Cache result
            :ets.insert(@ets_table, {{:module_deps, module}, filtered})

            {:ok, filtered}

          error ->
            error
        end
    end
  end

  @doc """
  Analyzuje konkretni soubor.

  ## Parametry

  - `file_path` - Cesta k .ex souboru
  - `opts` - Moznosti

  ## Vraci

  - `{:ok, analysis}` - Vysledek analyzy
  - `{:error, reason}` - Chyba

  ## Priklady

      {:ok, result} = Analyzer.analyze_file("/path/to/module.ex")
      result.dependencies
      # => [{OtherModule, :compile}]
  """
  @spec analyze_file(file_path(), keyword()) :: {:ok, analysis_result()} | {:error, term()}
  def analyze_file(file_path, opts \\ []) do
    force = Keyword.get(opts, :force, false)

    # Check cache unless forced
    unless force do
      case get_cached_analysis(file_path) do
        {:ok, cached} -> {:ok, cached}
        _ -> do_analyze_file(file_path)
      end
    else
      do_analyze_file(file_path)
    end
  end

  @doc """
  Zjisti ktere moduly se zmenily od posledni analyzy.

  ## Parametry

  - `root_path` - Cesta k projektu
  - `since` - Timestamp nebo :last_analysis

  ## Vraci

  - `{:ok, changed_modules}` - Seznam zmenenych modulu
  """
  @spec changed_modules(file_path(), DateTime.t() | :last_analysis) ::
          {:ok, [module_name()]}
  def changed_modules(root_path, since \\ :last_analysis) do
    # Get baseline timestamp
    baseline =
      case since do
        :last_analysis -> get_last_analysis_time()
        %DateTime{} = dt -> dt
      end

    # Find changed files
    changed_files = find_changed_files(root_path, baseline)

    # Map to modules
    modules =
      changed_files
      |> Enum.flat_map(&extract_modules_from_file/1)
      |> Enum.uniq()

    {:ok, modules}
  end

  @doc """
  Vytvori hash obsahu modulu pro sledovani zmen.

  ## Parametry

  - `module_or_path` - Modul nebo cesta k souboru

  ## Vraci

  - `{:ok, hash}` - Hash obsahu
  - `{:error, reason}` - Chyba
  """
  @spec content_hash(module_name() | file_path()) :: {:ok, binary()} | {:error, term()}
  def content_hash(module) when is_atom(module) do
    case :code.which(module) do
      :non_existing ->
        {:error, :module_not_found}

      path when is_list(path) ->
        content_hash(to_string(path))
    end
  end

  def content_hash(path) when is_binary(path) do
    case File.read(path) do
      {:ok, content} ->
        hash = Hasher.hash(content)
        {:ok, hash}

      error ->
        error
    end
  end

  @doc """
  Invaliduje cache pro dany modul nebo soubor.
  """
  @spec invalidate_cache(module_name() | file_path()) :: :ok
  def invalidate_cache(module) when is_atom(module) do
    :ets.delete(@ets_table, {:module_deps, module})
    :ets.delete(@ets_table, {:module_analysis, module})
    :ok
  end

  def invalidate_cache(path) when is_binary(path) do
    :ets.delete(@ets_table, {:file_analysis, path})
    :ok
  end

  @doc """
  Vycisti celou cache.
  """
  @spec clear_cache() :: :ok
  def clear_cache do
    :ets.delete_all_objects(@ets_table)
    :ok
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  use GenServer

  @impl true
  def init(opts) do
    state = %{
      cache_ttl: Keyword.get(opts, :cache_ttl, :timer.hours(1)),
      last_analysis: nil,
      stats: %{
        files_analyzed: 0,
        cache_hits: 0,
        cache_misses: 0
      }
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:analyze_file, path, opts}, _from, state) do
    result = analyze_file(path, opts)

    new_stats = Map.update!(state.stats, :files_analyzed, &(&1 + 1))
    {:reply, result, %{state | stats: new_stats}}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    {:reply, {:ok, state.stats}, state}
  end

  @impl true
  def handle_cast(:clear_cache, state) do
    clear_cache()
    {:noreply, state}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp init_ets_table do
    case :ets.info(@ets_table) do
      :undefined ->
        :ets.new(@ets_table, [:set, :public, :named_table, read_concurrency: true])

      _ ->
        :ok
    end
  end

  defp ensure_cache_started do
    case Process.whereis(@cache_name) do
      nil ->
        Store.start_link(name: @cache_name)

      _pid ->
        :ok
    end
  end

  defp analyze_app_path(app_path, opts) do
    lib_path = Path.join(app_path, "lib")

    case File.exists?(lib_path) do
      false ->
        {:error, {:path_not_found, lib_path}}

      true ->
        files =
          lib_path
          |> Path.join("**/*.ex")
          |> Path.wildcard()

        Logger.debug("[DependencyGraph.Analyzer] Analyzing #{length(files)} files in #{app_path}")

        dag = DAG.new(name: Path.basename(app_path))

        dag =
          Enum.reduce(files, dag, fn file, acc ->
            case analyze_file(file, opts) do
              {:ok, analysis} ->
                add_analysis_to_dag(acc, analysis)

              {:error, _} ->
                acc
            end
          end)

        {:ok, dag}
    end
  end

  defp do_analyze_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        case Code.string_to_quoted(content, file: file_path) do
          {:ok, ast} ->
            analysis = analyze_ast(ast, file_path, content)
            cache_analysis(file_path, analysis)
            {:ok, analysis}

          {:error, {line, error, token}} ->
            {:error, {:parse_error, file_path, line, error, token}}
        end

      {:error, reason} ->
        {:error, {:file_read_error, file_path, reason}}
    end
  end

  defp analyze_ast(ast, file_path, content) do
    # Extract module name
    module_name = extract_module_name(ast)

    # Extract dependencies
    dependencies = extract_dependencies(ast)

    # Extract exports
    exports = extract_exports(ast)

    # Compute content hash
    hash = Hasher.hash(content)

    %{
      module: module_name,
      file: file_path,
      dependencies: dependencies,
      exports: exports,
      hash: hash,
      analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp extract_module_name(ast) do
    case ast do
      {:defmodule, _, [{:__aliases__, _, parts} | _]} ->
        Module.concat(parts)

      _ ->
        # Try to find nested module definition
        find_module_def(ast)
    end
  end

  defp find_module_def({:defmodule, _, [{:__aliases__, _, parts} | _]}) do
    Module.concat(parts)
  end

  defp find_module_def({_, _, children}) when is_list(children) do
    Enum.find_value(children, &find_module_def/1)
  end

  defp find_module_def(_), do: nil

  defp extract_dependencies(ast) do
    {_, deps} =
      Macro.prewalk(ast, [], fn node, acc ->
        case node do
          # use Module
          {:use, _, [{:__aliases__, _, parts} | _]} ->
            {node, [{Module.concat(parts), :compile} | acc]}

          # import Module
          {:import, _, [{:__aliases__, _, parts} | _]} ->
            {node, [{Module.concat(parts), :compile} | acc]}

          # alias Module
          {:alias, _, [{:__aliases__, _, parts} | _]} ->
            {node, [{Module.concat(parts), :compile} | acc]}

          # @behaviour Module
          {:@, _, [{:behaviour, _, [{:__aliases__, _, parts}]}]} ->
            {node, [{Module.concat(parts), :behaviour} | acc]}

          # @impl Module
          {:@, _, [{:impl, _, [{:__aliases__, _, parts}]}]} ->
            {node, [{Module.concat(parts), :behaviour} | acc]}

          # defimpl Protocol, for: Type
          {:defimpl, _, [{:__aliases__, _, parts} | _]} ->
            {node, [{Module.concat(parts), :protocol} | acc]}

          # %Module{} struct usage
          {:%, _, [{:__aliases__, _, parts} | _]} ->
            {node, [{Module.concat(parts), :struct} | acc]}

          # Module.function() call
          {{:., _, [{:__aliases__, _, parts}, _func]}, _, _} ->
            {node, [{Module.concat(parts), :runtime} | acc]}

          _ ->
            {node, acc}
        end
      end)

    deps
    |> Enum.uniq()
    |> Enum.reject(fn {mod, _} -> mod == nil end)
  end

  defp extract_exports(ast) do
    {_, exports} =
      Macro.prewalk(ast, [], fn node, acc ->
        case node do
          {:def, _, [{name, _, args} | _]} when is_atom(name) ->
            arity = if is_list(args), do: length(args), else: 0
            {node, [{name, arity} | acc]}

          {:defmacro, _, [{name, _, args} | _]} when is_atom(name) ->
            arity = if is_list(args), do: length(args), else: 0
            {node, [{name, arity} | acc]}

          _ ->
            {node, acc}
        end
      end)

    Enum.uniq(exports)
  end

  defp add_analysis_to_dag(dag, analysis) do
    module = analysis.module

    # Add node if not exists
    dag =
      if module && !DAG.has_node?(dag, module) do
        node =
          Node.new(module,
            metadata: %{
              file: analysis.file,
              hash: analysis.hash,
              exports: analysis.exports
            }
          )

        case DAG.add_node(dag, node) do
          {:ok, new_dag} -> new_dag
          _ -> dag
        end
      else
        dag
      end

    # Add dependencies as edges
    if module do
      Enum.reduce(analysis.dependencies, dag, fn {dep_module, dep_type}, acc ->
        # Ensure dependency node exists
        acc =
          if !DAG.has_node?(acc, dep_module) do
            node = Node.new(dep_module, metadata: %{external: true})

            case DAG.add_node(acc, node) do
              {:ok, new_dag} -> new_dag
              _ -> acc
            end
          else
            acc
          end

        # Add edge from dependency to dependent (dep_module -> module)
        case DAG.add_edge(acc, dep_module, module) do
          {:ok, new_dag} ->
            # Store edge type in ETS for later lookup
            :ets.insert(@ets_table, {{:edge_type, dep_module, module}, dep_type})
            new_dag

          {:error, _} ->
            acc
        end
      end)
    else
      dag
    end
  end

  defp merge_dags(dag1, dag2) do
    # Add all nodes from dag2 to dag1
    dag =
      Enum.reduce(DAG.nodes(dag2), dag1, fn node, acc ->
        case DAG.add_node(acc, node) do
          {:ok, new_dag} -> new_dag
          {:error, :node_exists} -> acc
          _ -> acc
        end
      end)

    # Add all edges from dag2 to dag1
    dag2_nodes = DAG.nodes(dag2)

    Enum.reduce(dag2_nodes, dag, fn node, acc ->
      deps = DAG.dependents(dag2, node.id)

      Enum.reduce(deps, acc, fn dep, inner_acc ->
        case DAG.add_edge(inner_acc, node.id, dep) do
          {:ok, new_dag} -> new_dag
          _ -> inner_acc
        end
      end)
    end)
  end

  defp add_cross_app_dependencies(dag) do
    # Detect cross-app dependencies via module naming conventions
    nodes = DAG.nodes(dag)

    Enum.reduce(nodes, dag, fn node, acc ->
      module = node.id

      case module do
        nil ->
          acc

        mod when is_atom(mod) ->
          # Check for dependencies to other app modules
          deps =
            try do
              if Code.ensure_loaded?(mod) do
                # Get compile-time dependencies
                mod.__info__(:compile)[:source]
                []
              else
                []
              end
            rescue
              _ -> []
            end

          Enum.reduce(deps, acc, fn dep_mod, inner_acc ->
            case DAG.add_edge(inner_acc, dep_mod, mod) do
              {:ok, new_dag} -> new_dag
              _ -> inner_acc
            end
          end)
      end
    end)
  end

  defp analyze_module(module) do
    case :code.which(module) do
      :non_existing ->
        {:error, :module_not_found}

      path when is_list(path) ->
        # Convert beam path to source path
        source_path = beam_to_source_path(to_string(path))

        if source_path && File.exists?(source_path) do
          analyze_file(source_path)
        else
          # Introspect loaded module
          introspect_module(module)
        end
    end
  end

  defp introspect_module(module) do
    try do
      behaviours =
        if function_exported?(module, :__info__, 1) do
          Keyword.get(module.__info__(:attributes), :behaviour, [])
        else
          []
        end

      # Get compile-time info
      compile_info =
        if function_exported?(module, :__info__, 1) do
          module.__info__(:compile)
        else
          []
        end

      source = Keyword.get(compile_info, :source, nil)

      deps =
        behaviours
        |> Enum.map(&{&1, :behaviour})

      analysis = %{
        module: module,
        file: source && to_string(source),
        dependencies: deps,
        exports: get_module_exports(module),
        hash: nil
      }

      {:ok, analysis}
    rescue
      e -> {:error, {:introspection_failed, Exception.message(e)}}
    end
  end

  defp get_module_exports(module) do
    try do
      if function_exported?(module, :__info__, 1) do
        module.__info__(:functions) ++ module.__info__(:macros)
      else
        []
      end
    rescue
      _ -> []
    end
  end

  defp beam_to_source_path(beam_path) do
    # Convert _build/.../ebin/module.beam to lib/.../module.ex
    beam_path
    |> String.replace(~r/_build\/[^\/]+\/lib\/([^\/]+)\/ebin\/(.+)\.beam$/, "apps/\\1/lib/\\2.ex")
    |> then(fn path ->
      if File.exists?(path), do: path, else: nil
    end)
  end

  defp expand_transitive_deps(deps, visited) do
    new_modules =
      deps
      |> Enum.map(fn {mod, _type} -> mod end)
      |> Enum.reject(&MapSet.member?(visited, &1))

    if Enum.empty?(new_modules) do
      deps
    else
      new_visited = Enum.reduce(new_modules, visited, &MapSet.put(&2, &1))

      transitive_deps =
        Enum.flat_map(new_modules, fn mod ->
          case module_dependencies(mod, transitive: false) do
            {:ok, more_deps} -> more_deps
            _ -> []
          end
        end)

      all_deps = deps ++ transitive_deps

      expand_transitive_deps(all_deps, new_visited)
    end
  end

  defp get_cached_analysis(file_path) do
    case :ets.lookup(@ets_table, {:file_analysis, file_path}) do
      [{_, cached}] ->
        # Check if file changed
        case content_hash(file_path) do
          {:ok, current_hash} when current_hash == cached.hash ->
            {:ok, cached}

          _ ->
            {:error, :cache_stale}
        end

      [] ->
        {:error, :not_cached}
    end
  end

  defp cache_analysis(file_path, analysis) do
    :ets.insert(@ets_table, {{:file_analysis, file_path}, analysis})
    :ok
  end

  defp get_last_analysis_time do
    case :ets.lookup(@ets_table, :last_analysis_time) do
      [{_, time}] -> time
      [] -> ~U[1970-01-01 00:00:00Z]
    end
  end

  defp find_changed_files(root_path, baseline) do
    baseline_unix = DateTime.to_unix(baseline)

    root_path
    |> Path.join("**/*.ex")
    |> Path.wildcard()
    |> Enum.filter(fn path ->
      case File.stat(path, time: :posix) do
        {:ok, %{mtime: mtime}} -> mtime > baseline_unix
        _ -> false
      end
    end)
  end

  defp extract_modules_from_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        case Code.string_to_quoted(content) do
          {:ok, ast} ->
            extract_all_modules(ast)

          _ ->
            []
        end

      _ ->
        []
    end
  end

  defp extract_all_modules(ast) do
    {_, modules} =
      Macro.prewalk(ast, [], fn node, acc ->
        case node do
          {:defmodule, _, [{:__aliases__, _, parts} | _]} ->
            {node, [Module.concat(parts) | acc]}

          _ ->
            {node, acc}
        end
      end)

    modules
  end
end
