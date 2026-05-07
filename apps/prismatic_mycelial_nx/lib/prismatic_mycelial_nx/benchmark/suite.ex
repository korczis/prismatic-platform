defmodule PrismaticMycelialNx.Benchmark.Suite do
  @moduledoc """
  Complete Benchee benchmark suite for Mycelial NX.

  Runs comprehensive benchmarks for all components:
  - Graph operations
  - Cache performance
  - Flow throughput
  - Affected analysis

  ## Usage

      # Run all benchmarks
      PrismaticMycelialNx.Benchmark.Suite.run_all()

      # Run specific suite
      PrismaticMycelialNx.Benchmark.Suite.run(:graph)

      # CI/CD mode
      PrismaticMycelialNx.Benchmark.Suite.run_ci(exit_on_regression: true)

  ## Regression Detection

  Compares against baseline and detects performance regressions:

      PrismaticMycelialNx.Benchmark.Suite.compare_baseline()

  ## Baseline Management

      # Save current results as baseline
      PrismaticMycelialNx.Benchmark.Suite.save_baseline()

      # Load and compare
      PrismaticMycelialNx.Benchmark.Suite.compare_baseline()
  """

  require Logger

  alias PrismaticMycelialNx.Cache.{Hasher, Store}
  alias PrismaticMycelialNx.Graph.{DAG, Edge, Node}

  @suites [:graph, :cache, :hash, :affected]
  @baseline_path "priv/benchmarks/mycelial_nx_baseline.json"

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
  Runs all benchmark suites.

  ## Options

  - `:warmup` - Warmup time in seconds (default: 2)
  - `:time` - Benchmark time in seconds (default: 5)
  - `:memory_time` - Memory measurement time (default: 2)
  - `:save_baseline` - Save results as new baseline (default: false)

  ## Returns

  `{:ok, results}` with benchmark results for all suites.
  """
  @spec run_all(keyword()) :: {:ok, map()}
  def run_all(opts \\ []) do
    Logger.info("[Benchmark] Starting comprehensive suite")

    results =
      Enum.reduce(@suites, %{}, fn suite, acc ->
        Logger.info("[Benchmark] Running #{suite} suite...")
        {:ok, result} = run(suite, opts)
        Map.put(acc, suite, result)
      end)

    if Keyword.get(opts, :save_baseline, false) do
      save_baseline(results)
    end

    Logger.info("[Benchmark] Complete")
    {:ok, results}
  end

  @doc """
  Runs a specific benchmark suite.

  ## Parameters

  - `suite` - Suite name (:graph, :cache, :hash, :affected)
  - `opts` - Benchee options

  ## Returns

  `{:ok, results}` with benchmark results.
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
      benchmark_result -> {:ok, extract_results(benchmark_result)}
    end
  end

  @doc """
  Runs CI/CD benchmark suite with regression detection.

  ## Options

  - `:exit_on_regression` - Exit with error on regression (default: false)
  - `:threshold` - Regression threshold percentage (default: 0.20 = 20%)

  ## Returns

  - `:ok` - No regressions detected
  - `{:error, :regression_detected}` - Regressions found
  """
  @spec run_ci(keyword()) :: :ok | {:error, :regression_detected}
  def run_ci(opts \\ []) do
    exit_on_regression = Keyword.get(opts, :exit_on_regression, false)
    threshold = Keyword.get(opts, :threshold, 0.20)

    # Run quick benchmarks
    {:ok, results} = run_all(warmup: 1, time: 3)

    # Compare with baseline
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
  Saves current benchmark results as baseline.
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

    path = @baseline_path
    dir = Path.dirname(path)

    with :ok <- File.mkdir_p(dir),
         json <- Jason.encode!(results, pretty: true),
         :ok <- File.write(path, json) do
      Logger.info("[Benchmark] Saved baseline to #{path}")
      :ok
    end
  end

  @doc """
  Compares current results against baseline.

  ## Parameters

  - `results` - Current benchmark results
  - `threshold` - Regression threshold (default: 0.20 = 20%)

  ## Returns

  - `{:ok, :no_regression}` - No regressions
  - `{:ok, :no_baseline}` - No baseline exists
  - `{:regression, regressions}` - List of regressions
  """
  @spec compare_baseline(map(), float()) ::
          {:ok, :no_regression | :no_baseline} | {:regression, list()}
  def compare_baseline(results, threshold \\ 0.20) do
    case load_baseline() do
      {:ok, baseline} ->
        regressions =
          Enum.flat_map(results, fn {suite, suite_results} ->
            baseline_suite = Map.get(baseline, Atom.to_string(suite), %{})

            suite_results
            |> Enum.filter(fn {name, current} ->
              case Map.get(baseline_suite, name) do
                nil ->
                  false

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

  @doc """
  Returns the list of available suites.
  """
  @spec suites() :: [atom()]
  def suites, do: @suites

  # ============================================================================
  # Benchmark Definitions
  # ============================================================================

  defp get_benchmarks(:graph) do
    # Generate test data
    {small_nodes, small_edges} = generate_graph_data(100)
    {medium_nodes, medium_edges} = generate_graph_data(1_000)
    {large_nodes, large_edges} = generate_graph_data(5_000)

    small_dag = build_dag(small_nodes, small_edges)
    medium_dag = build_dag(medium_nodes, medium_edges)

    %{
      "dag_build_100" => fn -> build_dag(small_nodes, small_edges) end,
      "dag_build_1000" => fn -> build_dag(medium_nodes, medium_edges) end,
      "dag_build_5000" => fn -> build_dag(large_nodes, large_edges) end,
      "dag_add_node" => fn ->
        DAG.add_node(small_dag, Node.new("new-node-#{:rand.uniform(1_000_000)}"))
      end,
      "dag_add_edge" => fn ->
        DAG.add_edge(small_dag, "node-1", "node-50")
      end,
      "dag_topological_sort_100" => fn -> DAG.topological_sort(small_dag) end,
      "dag_topological_sort_1000" => fn -> DAG.topological_sort(medium_dag) end,
      "dag_dependents_100" => fn -> DAG.dependents(small_dag, "node-1") end,
      "dag_dependents_1000" => fn -> DAG.dependents(medium_dag, "node-1") end
    }
  end

  defp get_benchmarks(:cache) do
    # Start a test cache
    cache_name = :"benchmark_cache_#{:rand.uniform(1_000_000)}"
    {:ok, _pid} = Store.start_link(name: cache_name)

    # Pre-populate
    for i <- 1..10_000 do
      Store.put(cache_name, "key-#{i}", %{data: i}, ttl: :infinity)
    end

    %{
      "cache_get_hit" => fn -> Store.get(cache_name, "key-5000") end,
      "cache_get_miss" => fn -> Store.get(cache_name, "nonexistent-#{:rand.uniform(1000)}") end,
      "cache_put" => fn ->
        key = "bench-#{:rand.uniform(1_000_000)}"
        Store.put(cache_name, key, %{data: 123}, ttl: 60_000)
      end,
      "cache_delete" => fn ->
        key = "bench-del-#{:rand.uniform(1_000_000)}"
        Store.delete(cache_name, key)
      end,
      "cache_exists_hit" => fn -> Store.exists?(cache_name, "key-5000") end,
      "cache_exists_miss" => fn -> Store.exists?(cache_name, "nonexistent") end
    }
  end

  defp get_benchmarks(:hash) do
    small_data = %{x: 1, y: 2}
    medium_data = %{x: 1, y: 2, z: Enum.to_list(1..100)}
    large_data = %{x: 1, y: 2, z: Enum.to_list(1..1000), w: String.duplicate("a", 1000)}

    nested_data = %{
      level1: %{
        level2: %{
          level3: %{data: Enum.to_list(1..50)}
        }
      }
    }

    %{
      "hash_small_map" => fn -> Hasher.hash(small_data) end,
      "hash_medium_map" => fn -> Hasher.hash(medium_data) end,
      "hash_large_map" => fn -> Hasher.hash(large_data) end,
      "hash_nested_map" => fn -> Hasher.hash(nested_data) end,
      "hash_hex_small" => fn -> Hasher.hash_hex(small_data) end,
      "hash_short_small" => fn -> Hasher.hash_short(small_data) end,
      "hash_combine" => fn ->
        h1 = Hasher.hash("a")
        h2 = Hasher.hash("b")
        h3 = Hasher.hash("c")
        Hasher.combine([h1, h2, h3])
      end,
      "hash_verify" => fn ->
        hash = Hasher.hash(small_data)
        Hasher.verify?(small_data, hash)
      end
    }
  end

  defp get_benchmarks(:affected) do
    {nodes_100, edges_100} = generate_graph_data(100)
    {nodes_500, edges_500} = generate_graph_data(500)

    dag_100 = build_dag(nodes_100, edges_100)
    dag_500 = build_dag(nodes_500, edges_500)

    alias PrismaticMycelialNx.Affected.Detector

    %{
      "affected_single_100" => fn -> Detector.detect(dag_100, ["node-1"]) end,
      "affected_single_500" => fn -> Detector.detect(dag_500, ["node-1"]) end,
      "affected_multi_100" => fn ->
        changes = for i <- 1..5, do: "node-#{i}"
        Detector.detect(dag_100, changes)
      end,
      "affected_multi_500" => fn ->
        changes = for i <- 1..10, do: "node-#{i}"
        Detector.detect(dag_500, changes)
      end,
      "affected_by_depth_100" => fn -> Detector.affected_by_depth(dag_100, ["node-1"]) end,
      "affected_estimate_500" => fn -> Detector.estimate_impact(dag_500, ["node-1"], 3) end
    }
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp generate_graph_data(size) do
    nodes = for i <- 1..size, do: Node.new("node-#{i}")

    edges =
      for i <- 1..(size - 1),
          j <- (i + 1)..min(i + 5, size),
          :rand.uniform() < 0.3 do
        Edge.new("node-#{i}", "node-#{j}")
      end

    {nodes, edges}
  end

  defp build_dag(nodes, edges) do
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

  defp extract_results(benchee_results) do
    benchee_results.scenarios
    |> Enum.map(fn scenario ->
      {scenario.name,
       %{
         ips: Float.round(scenario.run_time_data.statistics.ips, 2),
         average_us: Float.round(scenario.run_time_data.statistics.average / 1_000, 2),
         std_dev_us: Float.round(scenario.run_time_data.statistics.std_dev / 1_000, 2),
         memory_kb:
           Float.round((scenario.memory_usage_data.statistics.average || 0) / 1_024, 2)
       }}
    end)
    |> Map.new()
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

    Logger.error(
      "  [#{suite}] #{name}: #{baseline_avg}us -> #{current_avg}us (+#{change_pct}%)"
    )
  end
end
