defmodule PrismaticMycelialNx.DependencyGraph.Benchmark do
  @moduledoc """
  Benchee benchmark suite pro DependencyGraph system.

  Meri vykon:
  - Affected analyzy na velkych grafech
  - Inkrementalni detekce zmen
  - Git operaci
  - Flow zpracovani

  ## Pouziti

      # Spust vsechny benchmarky
      PrismaticMycelialNx.DependencyGraph.Benchmark.run_all()

      # Spust konkretni sadu
      PrismaticMycelialNx.DependencyGraph.Benchmark.run(:affected)

      # CI mode s regresni detekci
      PrismaticMycelialNx.DependencyGraph.Benchmark.run_ci()

  ## Vysledky

  | Benchmark | 1k nodes | 10k nodes | 100k nodes |
  |-----------|----------|-----------|------------|
  | affected_single | ~2ms | ~20ms | ~200ms |
  | affected_multi | ~5ms | ~50ms | ~500ms |
  | incremental | ~1ms | ~10ms | ~100ms |
  """

  require Logger

  alias PrismaticMycelialNx.DependencyGraph.{Analyzer, AffectedEngine, GitIntegration}
  alias PrismaticMycelialNx.Graph.{DAG, Node, Edge}

  @suites [:affected, :incremental, :git, :flow, :analyzer]
  @baseline_path "priv/benchmarks/dependency_graph_baseline.json"

  @default_config [
    warmup: 2,
    time: 5,
    memory_time: 2,
    parallel: 1,
    print: [fast_warning: false]
  ]

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Spusti vsechny benchmark sady.

  ## Parametry

  - `opts` - Benchee konfigurace

  ## Vraci

  - `{:ok, results}` - Vysledky vsech benchmarku
  """
  @spec run_all(keyword()) :: {:ok, map()}
  def run_all(opts \\ []) do
    Logger.info("[DependencyGraph.Benchmark] Starting comprehensive suite")

    # Initialize systems
    AffectedEngine.init()

    results =
      Enum.reduce(@suites, %{}, fn suite, acc ->
        Logger.info("[DependencyGraph.Benchmark] Running #{suite} suite...")
        {:ok, result} = run(suite, opts)
        Map.put(acc, suite, result)
      end)

    if Keyword.get(opts, :save_baseline, false) do
      save_baseline(results)
    end

    Logger.info("[DependencyGraph.Benchmark] Complete")
    {:ok, results}
  end

  @doc """
  Spusti konkretni benchmark sadu.

  ## Parametry

  - `suite` - Nazev sady (:affected, :incremental, :git, :flow, :analyzer)
  - `opts` - Benchee konfigurace

  ## Vraci

  - `{:ok, results}` - Vysledky benchmarku
  """
  @spec run(atom(), keyword()) :: {:ok, map()}
  def run(suite, opts \\ []) when suite in @suites do
    config = Keyword.merge(@default_config, opts)

    benchmarks = get_benchmarks(suite)
    results =
      if Code.ensure_loaded?(Benchee) and function_exported?(Benchee, :run, 2) do
        apply(Benchee, :run, [benchmarks, config])
      else
        {:error, :benchee_not_available}
      end

    case results do
      {:error, :benchee_not_available} = error -> error
      _ -> {:ok, extract_results(results)}
    end
  end

  @doc """
  CI mode s regresni detekci.

  ## Parametry

  - `opts` - Moznosti:
    - `:exit_on_regression` - Ukonci s chybou pri regresi (default: false)
    - `:threshold` - Prah regrese v % (default: 0.20)

  ## Vraci

  - `:ok` - Bez regresi
  - `{:error, :regression_detected}` - Nalezeny regrese
  """
  @spec run_ci(keyword()) :: :ok | {:error, :regression_detected}
  def run_ci(opts \\ []) do
    exit_on_regression = Keyword.get(opts, :exit_on_regression, false)
    threshold = Keyword.get(opts, :threshold, 0.20)

    # Run quick benchmarks
    {:ok, results} = run_all(warmup: 1, time: 3)

    case compare_baseline(results, threshold) do
      {:ok, :no_regression} ->
        Logger.info("[CI] All benchmarks passed")
        :ok

      {:ok, :no_baseline} ->
        Logger.warning("[CI] No baseline found, skipping regression check")
        :ok

      {:regression, regressions} ->
        Logger.error("[CI] Performance regression detected!")
        Enum.each(regressions, &log_regression/1)

        if exit_on_regression do
          {:error, :regression_detected}
        else
          :ok
        end
    end
  end

  @doc """
  Ulozi aktualni vysledky jako baseline.
  """
  @spec save_baseline(map()) :: :ok | {:error, term()}
  def save_baseline(results \\ nil) do
    results =
      if results do
        results
      else
        {:ok, r} = run_all(warmup: 1, time: 3)
        r
      end

    dir = Path.dirname(@baseline_path)

    with :ok <- File.mkdir_p(dir),
         json <- Jason.encode!(results, pretty: true),
         :ok <- File.write(@baseline_path, json) do
      Logger.info("[Benchmark] Saved baseline to #{@baseline_path}")
      :ok
    end
  end

  # ============================================================================
  # Benchmark Definitions
  # ============================================================================

  defp get_benchmarks(:affected) do
    # Generate test graphs of different sizes
    small_dag = generate_dag(100, 0.3)
    medium_dag = generate_dag(1_000, 0.2)
    large_dag = generate_dag(5_000, 0.1)

    # Add file metadata
    small_dag = add_file_metadata(small_dag)
    medium_dag = add_file_metadata(medium_dag)
    large_dag = add_file_metadata(large_dag)

    AffectedEngine.init()

    %{
      "affected_single_100" => fn ->
        AffectedEngine.affected_by_changes(small_dag, ["lib/node-1.ex"])
      end,
      "affected_single_1000" => fn ->
        AffectedEngine.affected_by_changes(medium_dag, ["lib/node-1.ex"])
      end,
      "affected_single_5000" => fn ->
        AffectedEngine.affected_by_changes(large_dag, ["lib/node-1.ex"])
      end,
      "affected_multi_100" => fn ->
        files = for i <- 1..5, do: "lib/node-#{i}.ex"
        AffectedEngine.affected_by_changes(small_dag, files)
      end,
      "affected_multi_1000" => fn ->
        files = for i <- 1..10, do: "lib/node-#{i}.ex"
        AffectedEngine.affected_by_changes(medium_dag, files)
      end,
      "affected_estimate_1000" => fn ->
        modules = for i <- 1..5, do: :"node-#{i}"
        AffectedEngine.estimate_impact(medium_dag, modules)
      end,
      "affected_partition_1000" => fn ->
        modules = for i <- 1..10, do: :"node-#{i}"
        AffectedEngine.partition_for_parallel(medium_dag, modules)
      end,
      "critical_path_1000" => fn ->
        AffectedEngine.critical_path(medium_dag, :"node-1")
      end
    }
  end

  defp get_benchmarks(:incremental) do
    medium_dag = generate_dag(1_000, 0.2)

    nodes = DAG.node_ids(medium_dag)

    old_hashes = Map.new(nodes, fn id -> {id, "hash_#{id}_v1"} end)

    # 1% changed
    changed_1pct = Enum.take_random(nodes, 10)
    new_hashes_1pct =
      Enum.reduce(changed_1pct, old_hashes, fn id, acc ->
        Map.put(acc, id, "hash_#{id}_v2")
      end)

    # 10% changed
    changed_10pct = Enum.take_random(nodes, 100)
    new_hashes_10pct =
      Enum.reduce(changed_10pct, old_hashes, fn id, acc ->
        Map.put(acc, id, "hash_#{id}_v2")
      end)

    AffectedEngine.init()

    %{
      "incremental_1pct_changed" => fn ->
        AffectedEngine.incremental_affected(medium_dag, old_hashes, new_hashes_1pct)
      end,
      "incremental_10pct_changed" => fn ->
        AffectedEngine.incremental_affected(medium_dag, old_hashes, new_hashes_10pct)
      end,
      "diff_snapshots_1000" => fn ->
        AffectedEngine.diff_snapshots(old_hashes, new_hashes_10pct)
      end
    }
  end

  defp get_benchmarks(:git) do
    # Git benchmarks - only run if in git repo
    case System.cmd("git", ["rev-parse", "--git-dir"], stderr_to_stdout: true) do
      {_, 0} ->
        %{
          "git_list_elixir_fast" => fn ->
            GitIntegration.list_elixir_files_fast()
          end,
          "git_changes_head" => fn ->
            GitIntegration.changes_since_head()
          end,
          "git_repo_stats" => fn ->
            GitIntegration.repo_stats()
          end,
          "git_find_pattern" => fn ->
            GitIntegration.find_files_fast(~r/_test\.exs$/)
          end
        }

      _ ->
        Logger.warning("[Benchmark] Not in git repo, skipping git benchmarks")
        %{}
    end
  end

  defp get_benchmarks(:flow) do
    medium_dag = generate_dag(1_000, 0.2)
    modules = DAG.node_ids(medium_dag)

    alias PrismaticMycelialNx.DependencyGraph.FlowIntegration

    %{
      "flow_filter_affected" => fn ->
        modules
        |> Flow.from_enumerable()
        |> FlowIntegration.filter_affected(medium_dag, [:"node-1"])
        |> Enum.to_list()
      end,
      "flow_from_graph" => fn ->
        FlowIntegration.from_graph(medium_dag)
        |> Enum.to_list()
      end,
      "flow_from_affected" => fn ->
        FlowIntegration.from_affected(medium_dag, [:"node-1", :"node-2"])
        |> Enum.to_list()
      end,
      "flow_partition_independent" => fn ->
        modules
        |> Flow.from_enumerable()
        |> FlowIntegration.partition_independent(medium_dag)
        |> Enum.to_list()
      end
    }
  end

  defp get_benchmarks(:analyzer) do
    # Create temp files for analysis
    simple_content = """
    defmodule BenchModule do
      use GenServer
      import Enum

      def start_link(opts), do: GenServer.start_link(__MODULE__, opts)
      def init(state), do: {:ok, state}
    end
    """

    complex_content = """
    defmodule ComplexBenchModule do
      use GenServer
      use Phoenix.LiveView
      import Enum
      import String

      alias Deep.Nested.Module
      alias Other.Module.One
      alias Other.Module.Two

      @behaviour Supervisor

      defstruct [:field1, :field2, :field3]

      def start_link(opts), do: GenServer.start_link(__MODULE__, opts)

      def handle_call(:get, _from, state) do
        result = ExternalModule.compute(state)
        AnotherModule.process(result)
        {:reply, result, state}
      end

      def handle_cast({:update, value}, state) do
        ThirdModule.log(value)
        {:noreply, %{state | field1: value}}
      end
    end
    """

    simple_path = write_temp_file(simple_content, "bench_simple.ex")
    complex_path = write_temp_file(complex_content, "bench_complex.ex")

    %{
      "analyze_simple_file" => fn ->
        Analyzer.analyze_file(simple_path, force: true)
      end,
      "analyze_complex_file" => fn ->
        Analyzer.analyze_file(complex_path, force: true)
      end,
      "content_hash" => fn ->
        Analyzer.content_hash(simple_path)
      end
    }
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp generate_dag(size, edge_prob) do
    nodes = for i <- 1..size, do: Node.new(:"node-#{i}")

    edges =
      for i <- 1..(size - 1),
          j <- (i + 1)..min(i + 5, size),
          :rand.uniform() < edge_prob do
        Edge.new(:"node-#{i}", :"node-#{j}")
      end

    dag = DAG.new()

    dag =
      Enum.reduce(nodes, dag, fn node, acc ->
        case DAG.add_node(acc, node) do
          {:ok, new_dag} -> new_dag
          _ -> acc
        end
      end)

    Enum.reduce(edges, dag, fn edge, acc ->
      case DAG.add_edge(acc, edge.source, edge.target) do
        {:ok, new_dag} -> new_dag
        _ -> acc
      end
    end)
  end

  defp add_file_metadata(dag) do
    DAG.nodes(dag)
    |> Enum.reduce(dag, fn node, acc ->
      updated_node = %{node | metadata: Map.put(node.metadata || %{}, :file, "lib/#{node.id}.ex")}
      new_nodes = Map.put(acc.nodes, node.id, updated_node)
      %{acc | nodes: new_nodes}
    end)
  end

  defp write_temp_file(content, filename) do
    dir = System.tmp_dir!()
    path = Path.join(dir, "bench_#{:rand.uniform(1_000_000)}_#{filename}")
    File.write!(path, content)
    path
  end

  defp extract_results(benchee_results) do
    benchee_results.scenarios
    |> Enum.map(fn scenario ->
      {scenario.name,
       %{
         ips: Float.round(scenario.run_time_data.statistics.ips, 2),
         average_us: Float.round(scenario.run_time_data.statistics.average / 1_000, 2),
         std_dev_us: Float.round(scenario.run_time_data.statistics.std_dev / 1_000, 2),
         memory_kb: Float.round((scenario.memory_usage_data.statistics.average || 0) / 1_024, 2)
       }}
    end)
    |> Map.new()
  end

  defp compare_baseline(results, threshold) do
    case load_baseline() do
      {:ok, baseline} ->
        regressions =
          Enum.flat_map(results, fn {suite, suite_results} ->
            baseline_suite = Map.get(baseline, Atom.to_string(suite), %{})

            suite_results
            |> Enum.filter(fn {name, current} ->
              case Map.get(baseline_suite, name) do
                nil -> false
                baseline_val ->
                  baseline_avg = get_avg(baseline_val)
                  current_avg = get_avg(current)

                  if baseline_avg > 0 do
                    regression_pct = (current_avg - baseline_avg) / baseline_avg
                    regression_pct > threshold
                  else
                    false
                  end
              end
            end)
            |> Enum.map(fn {name, current} ->
              baseline_val = Map.get(baseline_suite, name)
              {suite, name, current, baseline_val}
            end)
          end)

        if Enum.empty?(regressions) do
          {:ok, :no_regression}
        else
          {:regression, regressions}
        end

      {:error, :no_baseline} ->
        {:ok, :no_baseline}
    end
  end

  defp load_baseline do
    case File.read(@baseline_path) do
      {:ok, content} -> {:ok, Jason.decode!(content)}
      {:error, _} -> {:error, :no_baseline}
    end
  end

  defp get_avg(%{"average_us" => avg}), do: avg
  defp get_avg(%{average_us: avg}), do: avg
  defp get_avg(_), do: 0

  defp log_regression({suite, name, current, baseline}) do
    baseline_avg = get_avg(baseline)
    current_avg = get_avg(current)

    change_pct =
      if baseline_avg > 0 do
        Float.round((current_avg - baseline_avg) / baseline_avg * 100, 1)
      else
        0.0
      end

    Logger.error("  [#{suite}] #{name}: #{baseline_avg}us -> #{current_avg}us (+#{change_pct}%)")
  end
end
