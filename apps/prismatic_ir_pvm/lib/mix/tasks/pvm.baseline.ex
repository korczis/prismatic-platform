defmodule Mix.Tasks.Pvm.Baseline do
  @moduledoc """
  Establishes PVM performance baseline measurements.

  Runs comprehensive benchmark suite and generates baseline performance report.
  This provides the foundation for measuring optimization improvements.

  ## Usage

      # Run all baseline benchmarks
      mix pvm.baseline

      # Run specific category
      mix pvm.baseline --category runtime_ets
      mix pvm.baseline --category parallel_executor

      # Run with custom iterations
      mix pvm.baseline --iterations 5000

      # Generate detailed report
      mix pvm.baseline --detailed

      # Save baseline for comparison
      mix pvm.baseline --save baseline-2025-11-19

  ## Baseline Categories

  - RuntimeETS operations
  - ParallelExecutor execution
  - CircuitBreaker overhead
  - ExecutionCoordinator coordination
  - End-to-end workflows

  ## Output

  Generates baseline report in:
  - `.claude/reports/YYYY-MM-DD-pvm-baseline-report.md`
  - Console output with formatted tables

  Optionally saves baseline data for future comparison.
  """

  use Mix.Task

  alias PVM.{Benchmark, MemoryAnalyzer}

  require Logger

  @shortdoc "Establishes PVM performance baseline measurements"

  @impl Mix.Task
  @spec run(list()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Pvm.Baseline.run(arg_1)
    result

    iex> Mix.Tasks.Pvm.Baseline.run(arg_2)
    result

    iex> Mix.Tasks.Pvm.Baseline.run(arg_3)
    result
  """
  def run(args) do
    # Start required applications
    Mix.Task.run("app.start")

    {opts, _args, _invalid} =
      OptionParser.parse(args,
        switches: [
          category: :string,
          iterations: :integer,
          detailed: :boolean,
          save: :string,
          output: :string
        ],
        aliases: [
          c: :category,
          i: :iterations,
          d: :detailed,
          s: :save,
          o: :output
        ]
      )

    category = parse_category(Map.get(opts, :category))
    iterations = Map.get(opts, :iterations) || 1_000
    detailed = Map.get(opts, :detailed, false)
    save_name = Map.get(opts, :save)
    output_path = Map.get(opts, :output)

    Mix.shell().info("Starting PVM baseline measurement...")
    Mix.shell().info("Category: #{category || "all"}")
    Mix.shell().info("Iterations: #{iterations}")
    Mix.shell().info("")

    # Take initial memory snapshot
    {:ok, memory_analyzer} = MemoryAnalyzer.start_link()
    initial_memory = MemoryAnalyzer.take_snapshot(memory_analyzer)

    Mix.shell().info("Initial memory: #{initial_memory.total_memory_kb} KB")
    Mix.shell().info("")

    # Run benchmarks
    Mix.shell().info("Running benchmarks...")

    benchmark_opts = [iterations: iterations, report: false]

    results =
      if category do
        Benchmark.run(category, benchmark_opts)
      else
        Benchmark.run_all(benchmark_opts)
      end

    # Take final memory snapshot
    final_memory = MemoryAnalyzer.take_snapshot(memory_analyzer)

    Mix.shell().info("")
    Mix.shell().info("Final memory: #{final_memory.total_memory_kb} KB")
    Mix.shell().info("Memory change: #{final_memory.total_memory_kb - initial_memory.total_memory_kb} KB")
    Mix.shell().info("")

    # Generate baseline report
    report = generate_baseline_report(results, initial_memory, final_memory, detailed)

    # Display report
    display_report(report)

    # Save baseline if requested
    if save_name do
      save_baseline(save_name, results)
      Mix.shell().info("\nBaseline saved: #{save_name}")
    end

    # Save report to file
    report_path = output_path || generate_report_path()
    save_report(report_path, report, results)
    Mix.shell().info("\nReport saved: #{report_path}")

    # Cleanup
    MemoryAnalyzer.stop(memory_analyzer)

    Mix.shell().info("\n✅ Baseline measurement complete")
  end

  defp parse_category(nil), do: nil

  defp parse_category(category_str) do
    case category_str do
      "runtime_ets" -> :runtime_ets
      "parallel_executor" -> :parallel_executor
      "circuit_breaker" -> :circuit_breaker
      "execution_coordinator" -> :execution_coordinator
      "end_to_end" -> :end_to_end
      "all" -> nil
      _ ->
        Mix.shell().error("Unknown category: #{category_str}")
        Mix.shell().error("Valid categories: runtime_ets, parallel_executor, circuit_breaker, execution_coordinator, end_to_end, all")
        exit(:normal)
    end
  end

  defp generate_baseline_report(results, initial_memory, final_memory, detailed) do
    # Group by category
    grouped = Enum.group_by(results, & &1.category)

    # Calculate summary statistics
    summary = %{
      total_benchmarks: length(results),
      categories: map_size(grouped),
      memory_delta_kb: final_memory.total_memory_kb - initial_memory.total_memory_kb,
      fastest_benchmark: find_fastest(results),
      slowest_benchmark: find_slowest(results),
      highest_throughput: find_highest_throughput(results)
    }

    %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      summary: summary,
      categories: grouped,
      initial_memory: initial_memory,
      final_memory: final_memory,
      detailed: detailed
    }
  end

  defp find_fastest(results) do
    results
    |> Enum.min_by(& &1.avg_time_us)
    |> Map.take([:name, :avg_time_us])
  end

  defp find_slowest(results) do
    results
    |> Enum.max_by(& &1.avg_time_us)
    |> Map.take([:name, :avg_time_us])
  end

  defp find_highest_throughput(results) do
    results
    |> Enum.max_by(& &1.throughput_ops_sec)
    |> Map.take([:name, :throughput_ops_sec])
  end

  defp display_report(report) do
    Mix.shell().info("\n" <> String.duplicate("=", 80))
    Mix.shell().info("PVM BASELINE PERFORMANCE REPORT")
    Mix.shell().info(String.duplicate("=", 80))
    Mix.shell().info("")

    # Summary
    Mix.shell().info("📊 SUMMARY")
    Mix.shell().info("  Timestamp: #{report.timestamp}")
    Mix.shell().info("  Total Benchmarks: #{report.summary.total_benchmarks}")
    Mix.shell().info("  Categories: #{report.summary.categories}")
    Mix.shell().info("  Memory Delta: #{report.summary.memory_delta_kb} KB")
    Mix.shell().info("")

    Mix.shell().info("⚡ HIGHLIGHTS")
    Mix.shell().info("  Fastest: #{report.summary.fastest_benchmark.name} (#{format_time(report.summary.fastest_benchmark.avg_time_us)})")
    Mix.shell().info("  Slowest: #{report.summary.slowest_benchmark.name} (#{format_time(report.summary.slowest_benchmark.avg_time_us)})")
    Mix.shell().info("  Highest Throughput: #{report.summary.highest_throughput.name} (#{format_throughput(report.summary.highest_throughput.throughput_ops_sec)} ops/sec)")
    Mix.shell().info("")

    # Category results
    Enum.each([:runtime_ets, :parallel_executor, :circuit_breaker, :execution_coordinator, :end_to_end], fn category ->
      if Map.has_key?(report.categories, category) do
        display_category_results(category, report.categories[category], report.detailed)
      end
    end)

    Mix.shell().info(String.duplicate("=", 80))
  end

  defp display_category_results(category, results, detailed) do
    Mix.shell().info("#{format_category_name(category)}")
    Mix.shell().info(String.duplicate("-", 80))

    Enum.each(results, fn result ->
      Mix.shell().info("  #{result.name}")
      Mix.shell().info("    Avg: #{format_time(result.avg_time_us)} | Median: #{format_time(result.median_time_us)} | P95: #{format_time(result.p95_time_us)}")
      Mix.shell().info("    Throughput: #{format_throughput(result.throughput_ops_sec)} ops/sec")

      if detailed do
        Mix.shell().info("    Min: #{format_time(result.min_time_us)} | Max: #{format_time(result.max_time_us)} | P99: #{format_time(result.p99_time_us)}")
        Mix.shell().info("    Memory: #{result.memory_kb} KB")
      end
    end)

    Mix.shell().info("")
  end

  defp format_category_name(category) do
    case category do
      :runtime_ets -> "📊 RuntimeETS Benchmarks"
      :parallel_executor -> "⚡ ParallelExecutor Benchmarks"
      :circuit_breaker -> "🔌 CircuitBreaker Benchmarks"
      :execution_coordinator -> "🎯 ExecutionCoordinator Benchmarks"
      :end_to_end -> "🚀 End-to-End Workflow Benchmarks"
      _ -> "Unknown Category"
    end
  end

  defp format_time(microseconds) when microseconds < 1000 do
    "#{:erlang.float_to_binary(microseconds, decimals: 2)}μs"
  end

  defp format_time(microseconds) when microseconds < 1_000_000 do
    ms = microseconds / 1000
    "#{:erlang.float_to_binary(ms, decimals: 2)}ms"
  end

  defp format_time(microseconds) do
    seconds = microseconds / 1_000_000
    "#{:erlang.float_to_binary(seconds, decimals: 2)}s"
  end

  defp format_throughput(ops_per_sec) when ops_per_sec < 1_000 do
    "#{:erlang.float_to_binary(ops_per_sec, decimals: 2)}"
  end

  defp format_throughput(ops_per_sec) when ops_per_sec < 1_000_000 do
    k_ops = ops_per_sec / 1_000
    "#{:erlang.float_to_binary(k_ops, decimals: 2)}K"
  end

  defp format_throughput(ops_per_sec) do
    m_ops = ops_per_sec / 1_000_000
    "#{:erlang.float_to_binary(m_ops, decimals: 2)}M"
  end

  defp save_baseline(name, results) do
    baseline_dir = ".claude/baselines"
    File.mkdir_p!(baseline_dir)

    baseline_data = %{
      name: name,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      results: results
    }

    baseline_path = Path.join(baseline_dir, "#{name}.json")
    json = Jason.encode!(baseline_data, pretty: true)
    File.write!(baseline_path, json)
  end

  defp generate_report_path do
    date = Date.utc_today() |> Date.to_iso8601()
    ".claude/reports/#{date}-pvm-baseline-report.md"
  end

  defp save_report(path, report, results) do
    File.mkdir_p!(Path.dirname(path))

    content = generate_report_markdown(report, results)
    File.write!(path, content)
  end

  defp generate_report_markdown(report, results) do
    """
    # PVM Performance Baseline Report

    **Date**: #{DateTime.to_date(report.timestamp)}
    **Time**: #{DateTime.to_time(report.timestamp)}
    **Status**: BASELINE ESTABLISHED

    ---

    ## Executive Summary

    **Total Benchmarks**: #{report.summary.total_benchmarks}
    **Categories Tested**: #{report.summary.categories}
    **Memory Delta**: #{report.summary.memory_delta_kb} KB

    ### Performance Highlights

    - **Fastest Operation**: #{report.summary.fastest_benchmark.name} (#{format_time(report.summary.fastest_benchmark.avg_time_us)})
    - **Slowest Operation**: #{report.summary.slowest_benchmark.name} (#{format_time(report.summary.slowest_benchmark.avg_time_us)})
    - **Highest Throughput**: #{report.summary.highest_throughput.name} (#{format_throughput(report.summary.highest_throughput.throughput_ops_sec)} ops/sec)

    ---

    ## Detailed Benchmark Results

    #{generate_category_markdown(results)}

    ---

    ## Memory Analysis

    **Initial Memory**: #{report.initial_memory.total_memory_kb} KB
    **Final Memory**: #{report.final_memory.total_memory_kb} KB
    **Memory Change**: #{report.final_memory.total_memory_kb - report.initial_memory.total_memory_kb} KB

    ### System Memory Breakdown

    - **Total**: #{report.final_memory.system.total_kb} KB
    - **Processes**: #{report.final_memory.system.processes_kb} KB
    - **System**: #{report.final_memory.system.system_kb} KB
    - **ETS**: #{report.final_memory.system.ets_kb} KB
    - **Binary**: #{report.final_memory.system.binary_kb} KB
    - **Code**: #{report.final_memory.system.code_kb} KB

    ---

    ## Optimization Opportunities

    #{generate_optimization_opportunities(results)}

    ---

    **Baseline established and ready for optimization comparison.**

    🤖 Generated with [Claude Code](https://claude.com/claude-code)

    Co-Authored-By: Claude <noreply@anthropic.com>
    """
  end

  defp generate_category_markdown(results) do
    grouped = Enum.group_by(results, & &1.category)

    [:runtime_ets, :parallel_executor, :circuit_breaker, :execution_coordinator, :end_to_end]
    |> Enum.filter(&Map.has_key?(grouped, &1))
    |> Enum.map(fn category ->
      category_results = grouped[category]

      """
      ### #{format_category_name(category)}

      | Benchmark | Avg Time | Median | P95 | Throughput |
      |-----------|----------|--------|-----|------------|
      #{Enum.map(category_results, fn r ->
        "| #{r.name} | #{format_time(r.avg_time_us)} | #{format_time(r.median_time_us)} | #{format_time(r.p95_time_us)} | #{format_throughput(r.throughput_ops_sec)} ops/sec |"
      end) |> Enum.join("\n")}
      """
    end)
    |> Enum.join("\n")
  end

  defp generate_optimization_opportunities(results) do
    # Find slowest operations
    slowest = results
    |> Enum.sort_by(& &1.avg_time_us, :desc)
    |> Enum.take(5)

    # Find lowest throughput
    lowest_throughput = results
    |> Enum.sort_by(& &1.throughput_ops_sec, :asc)
    |> Enum.take(5)

    """
    ### Slowest Operations (Top 5)

    #{Enum.map_join(slowest, "\n", fn r ->
      "- **#{r.name}**: #{format_time(r.avg_time_us)} - Candidate for optimization"
    end)}

    ### Lowest Throughput (Top 5)

    #{Enum.map_join(lowest_throughput, "\n", fn r ->
      "- **#{r.name}**: #{format_throughput(r.throughput_ops_sec)} ops/sec - Bottleneck candidate"
    end)}

    ### Recommendations

    1. Focus optimization efforts on slowest operations
    2. Investigate low throughput bottlenecks
    3. Profile hot paths for optimization opportunities
    4. Consider parallelization for sequential operations
    5. Review memory allocation patterns in high-memory benchmarks
    """
  end
end
