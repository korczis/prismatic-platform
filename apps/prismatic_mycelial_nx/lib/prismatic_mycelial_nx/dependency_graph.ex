defmodule PrismaticMycelialNx.DependencyGraph do
  @moduledoc """
  NX-style dependency graf system pro Prismatic platform.

  Komplexni system pro sledovani a analyzu zavislosti pres cely
  umbrella projekt s podporou inkrementalni affected analyzy.

  ## Vlastnosti

  - **NX-Inspired Affected Analysis**: Detekce vsech ovlivnenych modulu
  - **Static Analysis**: AST analyza Elixir modulu pro extrakci zavislosti
  - **Runtime Tracking**: Sledovani zavislosti za behu pomoci telemetry
  - **Git Integration**: Detekce zmen pomoci git diff
  - **Content Hashing**: Inkrementalni vypocet pomoci hashu
  - **Flow/Broadway**: Integrace s data pipelines

  ## Architektura

  ```
  +================================================================================+
  |                      DEPENDENCY GRAPH SYSTEM                                   |
  |================================================================================|
  |                                                                                |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |  |  ANALYZER         |    |   AFFECTED ENGINE   |    |  GIT INTEGRATION     |  |
  |  |  - AST Parse      |    |   - BFS Traversal   |    |  - Change Detection  |  |
  |  |  - Module Deps    |    |   - Hash Snapshots  |    |  - PR Impact         |  |
  |  |  - File Hashing   |    |   - Partitioning    |    |  - git ls-tree       |  |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |                                                                                |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |  |  FLOW INTEGRATION |    |  BROADWAY PIPELINE  |    |  BENCHMARK SUITE     |  |
  |  |  - filter_affected|    |  - Graph Producer   |    |  - Large Graphs      |  |
  |  |  - from_graph     |    |  - Affected Events  |    |  - Regression Test   |  |
  |  |  - partition      |    |  - Batch Processing |    |  - CI Mode           |  |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |                                                                                |
  +================================================================================+
  ```

  ## Quick Start

  ### Analyza projektu

      # Analyzuj cely umbrella
      {:ok, graph} = DependencyGraph.analyze_project()

      # Analyzuj konkretni aplikaci
      {:ok, graph} = DependencyGraph.analyze_app(:prismatic_core)

  ### Affected analyza

      # Zjisti ovlivnene moduly
      {:ok, result} = DependencyGraph.affected_by_files(graph, ["lib/my_module.ex"])
      result.affected
      # => MapSet.new([MyModule, DependentModule, ...])

      # Inkrementalni analyza
      {:ok, result} = DependencyGraph.incremental_affected(graph)

  ### Git integrace

      # Zmeny od posledniho commitu
      {:ok, result} = DependencyGraph.affected_since_head(graph)

      # PR impact analyza
      {:ok, impact} = DependencyGraph.pr_impact(graph, "main", "feature/branch")

  ### Flow zpracovani

      # Zpracuj pouze ovlivnene moduly
      DependencyGraph.process_affected(graph, changed_modules, &compile_module/1)

  ## Konfigurace

      config :prismatic_mycelial_nx, :dependency_graph,
        cache_ttl: :timer.hours(1),
        parallel_analysis: true,
        git_integration: true

  ## Performance

  | Operace | 1k modulu | 10k modulu |
  |---------|-----------|------------|
  | analyze_project | ~5s | ~50s |
  | affected_by_files | ~5ms | ~50ms |
  | incremental_affected | ~2ms | ~20ms |
  | pr_impact | ~10ms | ~100ms |
  """

  alias PrismaticMycelialNx.DependencyGraph.{AffectedEngine, Analyzer, FlowIntegration, GitIntegration}
  alias PrismaticMycelialNx.Graph.DAG

  @type module_name :: atom()
  @type file_path :: String.t()

  # ============================================================================
  # Public API - Analysis
  # ============================================================================

  @doc """
  Analyzuje cely projekt a vytvori dependency graf.

  ## Parametry

  - `opts` - Moznosti:
    - `:root_path` - Cesta k projektu (default: aktualni adresar)
    - `:parallel` - Paralelni analyza (default: true)
    - `:force` - Ignoruj cache (default: false)

  ## Vraci

  - `{:ok, dag}` - Dependency graf
  - `{:error, reason}` - Chyba

  ## Priklady

      {:ok, graph} = DependencyGraph.analyze_project()
      DAG.node_count(graph)
      # => 4370
  """
  @spec analyze_project(keyword()) :: {:ok, DAG.t()} | {:error, term()}
  def analyze_project(opts \\ []) do
    root_path = Keyword.get(opts, :root_path, File.cwd!())
    Analyzer.analyze_umbrella(root_path, opts)
  end

  @doc """
  Analyzuje konkretni aplikaci.

  ## Parametry

  - `app` - Nazev aplikace nebo cesta
  - `opts` - Moznosti

  ## Vraci

  - `{:ok, dag}` - Dependency graf aplikace
  """
  @spec analyze_app(atom() | file_path(), keyword()) :: {:ok, DAG.t()} | {:error, term()}
  def analyze_app(app, opts \\ []) do
    Analyzer.analyze_app(app, opts)
  end

  # ============================================================================
  # Public API - Affected Analysis
  # ============================================================================

  @doc """
  Zjisti vsechny moduly ovlivnene zmenami v souborech.

  ## Parametry

  - `graph` - Dependency DAG
  - `changed_files` - Seznam zmenenych souboru
  - `opts` - Moznosti:
    - `:include_self` - Zahrnout zmenene moduly (default: true)
    - `:apps` - Omez na specificke aplikace
    - `:max_depth` - Maximalni hloubka traversalu

  ## Vraci

  - `{:ok, result}` - Vysledek affected analyzy

  ## Priklady

      {:ok, result} = DependencyGraph.affected_by_files(graph, ["lib/my_module.ex"])
      result.affected
      # => MapSet.new([MyModule, DependentModule, ...])
  """
  @spec affected_by_files(DAG.t(), [file_path()], keyword()) ::
          {:ok, AffectedEngine.affected_result()} | {:error, term()}
  def affected_by_files(graph, changed_files, opts \\ []) do
    AffectedEngine.affected_by_changes(graph, changed_files, opts)
  end

  @doc """
  Zjisti vsechny moduly ovlivnene zmenami v modulech.

  ## Parametry

  - `graph` - Dependency DAG
  - `changed_modules` - Seznam zmenenych modulu
  - `opts` - Moznosti

  ## Vraci

  - `{:ok, result}` - Vysledek affected analyzy
  """
  @spec affected_by_modules(DAG.t(), [module_name()], keyword()) ::
          {:ok, AffectedEngine.affected_result()} | {:error, term()}
  def affected_by_modules(graph, changed_modules, opts \\ []) do
    # Map modules to files
    files =
      changed_modules
      |> Enum.map(fn mod ->
        case DAG.get_node(graph, mod) do
          {:ok, node} when is_map(node.metadata) ->
            Map.get(node.metadata, :file)

          _ ->
            nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    AffectedEngine.affected_by_changes(graph, files, opts)
  end

  @doc """
  Inkrementalni affected analyza porovnanim hashu.

  ## Parametry

  - `graph` - Dependency DAG
  - `old_hashes` - Mapa modul -> hash (nebo nazev snapshotu)
  - `new_hashes` - Mapa modul -> hash (nebo "current" pro aktualni stav)
  - `opts` - Moznosti

  ## Vraci

  - `{:ok, result}` - Vysledek affected analyzy
  """
  @spec incremental_affected(DAG.t(), map() | String.t(), map() | String.t(), keyword()) ::
          {:ok, AffectedEngine.affected_result()} | {:error, term()}
  def incremental_affected(graph, old_hashes \\ "latest", new_hashes \\ %{}, opts \\ [])

  def incremental_affected(graph, old_snapshot, new_hashes, opts) when is_binary(old_snapshot) do
    case AffectedEngine.load_hash_snapshot(old_snapshot) do
      {:ok, old_hashes} ->
        incremental_affected(graph, old_hashes, new_hashes, opts)

      error ->
        error
    end
  end

  def incremental_affected(graph, old_hashes, new_hashes, opts) when is_map(old_hashes) and is_map(new_hashes) do
    AffectedEngine.incremental_affected(graph, old_hashes, new_hashes, opts)
  end

  @doc """
  Odhad dopadu zmen bez uplneho traversalu.

  ## Parametry

  - `graph` - Dependency DAG
  - `changed_modules` - Seznam zmenenych modulu
  - `opts` - Moznosti:
    - `:max_depth` - Maximalni hloubka (default: 3)

  ## Vraci

  - `{:ok, impact}` - Odhad dopadu
  """
  @spec estimate_impact(DAG.t(), [module_name()], keyword()) :: {:ok, map()}
  def estimate_impact(graph, changed_modules, opts \\ []) do
    AffectedEngine.estimate_impact(graph, changed_modules, opts)
  end

  # ============================================================================
  # Public API - Git Integration
  # ============================================================================

  @doc """
  Zjisti ovlivnene moduly od posledniho commitu.

  ## Parametry

  - `graph` - Dependency DAG
  - `opts` - Moznosti:
    - `:staged_only` - Pouze staged zmeny (default: false)

  ## Vraci

  - `{:ok, result}` - Vysledek affected analyzy
  """
  @spec affected_since_head(DAG.t(), keyword()) ::
          {:ok, AffectedEngine.affected_result()} | {:error, term()}
  def affected_since_head(graph, opts \\ []) do
    with {:ok, changes} <- GitIntegration.changes_since_head(opts) do
      files = Enum.map(changes, & &1.path)
      affected_by_files(graph, files, opts)
    end
  end

  @doc """
  Zjisti ovlivnene moduly mezi dvema Git referencemi.

  ## Parametry

  - `graph` - Dependency DAG
  - `base_ref` - Zakladni reference (branch, tag, commit)
  - `head_ref` - Cilova reference (default: "HEAD")
  - `opts` - Moznosti

  ## Vraci

  - `{:ok, result}` - Vysledek affected analyzy
  """
  @spec affected_between(DAG.t(), String.t(), String.t(), keyword()) ::
          {:ok, AffectedEngine.affected_result()} | {:error, term()}
  def affected_between(graph, base_ref, head_ref \\ "HEAD", opts \\ []) do
    with {:ok, changes} <- GitIntegration.changes_between(base_ref, head_ref, opts) do
      files = Enum.map(changes, & &1.path)
      affected_by_files(graph, files, opts)
    end
  end

  @doc """
  Analyzuje dopad pull requestu.

  ## Parametry

  - `graph` - Dependency DAG
  - `base_branch` - Zakladni branch (napr. "main")
  - `head_branch` - PR branch
  - `opts` - Moznosti

  ## Vraci

  - `{:ok, impact}` - Analyza dopadu PR
  """
  @spec pr_impact(DAG.t(), String.t(), String.t(), keyword()) :: {:ok, map()}
  def pr_impact(graph, base_branch, head_branch, opts \\ []) do
    GitIntegration.pr_impact(graph, base_branch, head_branch, opts)
  end

  @doc """
  Zjisti ktere testy spustit na zaklade zmen.

  ## Parametry

  - `graph` - Dependency DAG
  - `opts` - Moznosti

  ## Vraci

  - `{:ok, tests}` - Seznam testu ke spusteni
  """
  @spec tests_to_run(DAG.t(), keyword()) :: {:ok, [String.t()]}
  def tests_to_run(graph, opts \\ []) do
    GitIntegration.tests_to_run(graph, nil, opts)
  end

  # ============================================================================
  # Public API - Flow Processing
  # ============================================================================

  @doc """
  Zpracuje pouze ovlivnene moduly pomoci Flow.

  ## Parametry

  - `graph` - Dependency DAG
  - `changed_modules` - Seznam zmenenych modulu
  - `processor` - Funkce pro zpracovani
  - `opts` - Moznosti

  ## Vraci

  Seznam zpracovanych vysledku.

  ## Priklady

      results = DependencyGraph.process_affected(graph, [:my_module], &compile_module/1)
  """
  @spec process_affected(DAG.t(), [module_name()], (term() -> term()), keyword()) :: [term()]
  def process_affected(graph, changed_modules, processor, opts \\ []) do
    FlowIntegration.from_affected(graph, changed_modules, opts)
    |> Flow.map(processor)
    |> Enum.to_list()
  end

  @doc """
  Vytvori Flow z ovlivnenych uzlu.

  ## Parametry

  - `graph` - Dependency DAG
  - `changed_modules` - Seznam zmenenych modulu
  - `opts` - Moznosti

  ## Vraci

  Flow s ovlivnenymi uzly.
  """
  @spec affected_flow(DAG.t(), [module_name()], keyword()) :: Flow.t()
  def affected_flow(graph, changed_modules, opts \\ []) do
    FlowIntegration.from_affected(graph, changed_modules, opts)
  end

  @doc """
  Vytvori Flow z celeho grafu v topologickem poradi.

  ## Parametry

  - `graph` - Dependency DAG
  - `opts` - Moznosti

  ## Vraci

  Flow se vsemi uzly.
  """
  @spec graph_flow(DAG.t(), keyword()) :: Flow.t()
  def graph_flow(graph, opts \\ []) do
    FlowIntegration.from_graph(graph, opts)
  end

  # ============================================================================
  # Public API - Utilities
  # ============================================================================

  @doc """
  Ulozi hash snapshot pro pozdejsi porovnani.

  ## Parametry

  - `graph` - Dependency DAG
  - `name` - Nazev snapshotu (default: "latest")
  - `opts` - Moznosti

  ## Vraci

  - `{:ok, count}` - Pocet ulozenych hashu
  """
  @spec save_snapshot(DAG.t(), String.t(), keyword()) :: {:ok, non_neg_integer()}
  def save_snapshot(graph, name \\ "latest", opts \\ []) do
    root_path = Keyword.get(opts, :root_path, File.cwd!())
    AffectedEngine.save_hash_snapshot(graph, root_path, name)
  end

  @doc """
  Porovnej dva snapshoty.

  ## Parametry

  - `snapshot1` - Prvni snapshot (nazev nebo mapa)
  - `snapshot2` - Druhy snapshot (nazev nebo mapa)

  ## Vraci

  - `{:ok, diff}` - Rozdily
  """
  @spec diff_snapshots(String.t() | map(), String.t() | map()) :: {:ok, map()}
  def diff_snapshots(snapshot1, snapshot2) do
    AffectedEngine.diff_snapshots(snapshot1, snapshot2)
  end

  @doc """
  Vrati statistiky Git repozitare.

  ## Vraci

  - `{:ok, stats}` - Statistiky
  """
  @spec git_stats() :: {:ok, map()} | {:error, term()}
  def git_stats do
    GitIntegration.repo_stats()
  end

  @doc """
  Inicializuje dependency graph system.

  ## Parametry

  - `opts` - Konfigurace

  ## Priklady

      DependencyGraph.init()
  """
  @spec init(keyword()) :: :ok
  def init(opts \\ []) do
    # Initialize AffectedEngine
    AffectedEngine.init(opts)

    # Start Analyzer if not running
    case Process.whereis(Analyzer) do
      nil -> Analyzer.start_link(opts)
      _ -> :ok
    end

    :ok
  end
end
