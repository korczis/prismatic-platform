# Master Benchmark Runner
#
# Runs all benchmark suites and generates consolidated reports.
#
# Usage:
#   # Run all benchmarks
#   mix run benchmarks/run_all_benchmarks.exs
#
#   # Run specific category
#   mix run benchmarks/run_all_benchmarks.exs --category storage
#   mix run benchmarks/run_all_benchmarks.exs --category web
#   mix run benchmarks/run_all_benchmarks.exs --category agents
#   mix run benchmarks/run_all_benchmarks.exs --category intelligence
#   mix run benchmarks/run_all_benchmarks.exs --category infrastructure
#
#   # Run in CI mode (faster, less detailed)
#   mix run benchmarks/run_all_benchmarks.exs --ci
#
#   # Save baseline for regression detection
#   mix run benchmarks/run_all_benchmarks.exs --save-baseline

defmodule BenchmarkRunner do
  @moduledoc """
  Master benchmark orchestrator for running and reporting on all platform benchmarks.
  """

  def run(args \\ []) do
    {opts, _remaining, _invalid} =
      OptionParser.parse(args,
        switches: [
          category: :string,
          ci: :boolean,
          save_baseline: :boolean,
          compare_baseline: :boolean
        ]
      )

    IO.puts("""
    ╔════════════════════════════════════════════════════════════════════════════╗
    ║                                                                            ║
    ║  PRISMATIC PLATFORM - COMPREHENSIVE BENCHMARK SUITE                        ║
    ║  Performance Testing Across All Critical Components                        ║
    ║                                                                            ║
    ╚════════════════════════════════════════════════════════════════════════════╝

    Running comprehensive performance benchmarks...
    Start Time: #{DateTime.utc_now() |> DateTime.to_string()}
    """)

    category = Keyword.get(opts, :category)
    ci_mode = Keyword.get(opts, :ci, false)
    save_baseline = Keyword.get(opts, :save_baseline, false)
    compare_baseline = Keyword.get(opts, :compare_baseline, false)

    # Ensure results directory exists
    File.mkdir_p!("benchmarks/results")

    # Run benchmarks based on category
    benchmarks =
      case category do
        "storage" -> [storage: run_storage_benchmarks()]
        "web" -> [web: run_web_benchmarks()]
        "agents" -> [agents: run_agent_benchmarks()]
        "intelligence" -> [intelligence: run_intelligence_benchmarks()]
        "infrastructure" -> [infrastructure: run_infrastructure_benchmarks()]
        nil -> run_all_benchmarks()
        _ ->
          IO.puts("❌ Unknown category: #{category}")
          IO.puts("   Valid categories: storage, web, agents, intelligence, infrastructure")
          System.halt(1)
      end

    # Generate consolidated report
    report = generate_consolidated_report(benchmarks)

    # Save baseline if requested
    if save_baseline do
      save_baseline_results(report)
    end

    # Compare with baseline if requested
    if compare_baseline do
      compare_with_baseline(report)
    end

    # Print summary
    print_summary(report)

    IO.puts("""

    ╔════════════════════════════════════════════════════════════════════════════╗
    ║  BENCHMARK SUITE COMPLETE                                                  ║
    ╚════════════════════════════════════════════════════════════════════════════╝

    End Time: #{DateTime.utc_now() |> DateTime.to_string()}
    Total Duration: #{format_duration(report.duration_ms)}

    Results saved to: benchmarks/results/

    Individual Reports:
    #{format_report_list(benchmarks)}

    Next Steps:
    1. Review HTML reports for detailed metrics
    2. Compare with baseline (if saved): --compare-baseline
    3. Save current run as baseline: --save-baseline
    4. Integrate into CI/CD pipeline for regression detection
    """)
  end

  defp run_all_benchmarks do
    [
      storage: run_storage_benchmarks(),
      web: run_web_benchmarks(),
      agents: run_agent_benchmarks(),
      intelligence: run_intelligence_benchmarks(),
      infrastructure: run_infrastructure_benchmarks()
    ]
  end

  defp run_storage_benchmarks do
    IO.puts("\n🔷 Running STORAGE benchmarks...")

    run_benchmark_file("benchmarks/storage/storage_adapters_benchmark.exs")
  end

  defp run_web_benchmarks do
    IO.puts("\n🔷 Running WEB benchmarks...")

    run_benchmark_file("benchmarks/web/liveview_performance_benchmark.exs")
  end

  defp run_agent_benchmarks do
    IO.puts("\n🔷 Running AGENT benchmarks...")

    run_benchmark_file("benchmarks/agents/agent_coordination_benchmark.exs")
  end

  defp run_intelligence_benchmarks do
    IO.puts("\n🔷 Running INTELLIGENCE benchmarks...")

    run_benchmark_file("benchmarks/intelligence/intelligence_processing_benchmark.exs")
  end

  defp run_infrastructure_benchmarks do
    IO.puts("\n🔷 Running INFRASTRUCTURE benchmarks...")

    results = [
      run_benchmark_file("benchmarks/infrastructure/blackboard_benchmark.exs"),
      run_benchmark_file("benchmarks/infrastructure/mycelial_event_spine_benchmark.exs")
    ]

    # Return combined results
    Enum.reduce(results, %{}, &Map.merge/2)
  end

  defp run_benchmark_file(file_path) do
    IO.puts("   Running: #{file_path}")

    try do
      Code.eval_file(file_path)
      %{status: :success, file: file_path, timestamp: DateTime.utc_now()}
    rescue
      error ->
        IO.puts("   ⚠️  Failed: #{inspect(error)}")
        %{status: :failed, file: file_path, error: error, timestamp: DateTime.utc_now()}
    end
  end

  defp generate_consolidated_report(benchmarks) do
    %{
      timestamp: DateTime.utc_now(),
      benchmarks: benchmarks,
      duration_ms: 0,
      # Would be calculated
      summary: %{
        total_suites: length(benchmarks),
        successful: count_successful(benchmarks),
        failed: count_failed(benchmarks)
      }
    }
  end

  defp count_successful(benchmarks) do
    benchmarks
    |> Enum.flat_map(fn {_category, results} ->
      if is_list(results), do: results, else: [results]
    end)
    |> Enum.count(&(&1.status == :success))
  end

  defp count_failed(benchmarks) do
    benchmarks
    |> Enum.flat_map(fn {_category, results} ->
      if is_list(results), do: results, else: [results]
    end)
    |> Enum.count(&(&1.status == :failed))
  end

  defp save_baseline_results(report) do
    baseline_file = "benchmarks/baselines/baseline_#{Date.utc_today()}.json"
    File.mkdir_p!("benchmarks/baselines")

    json = Jason.encode!(report, pretty: true)
    File.write!(baseline_file, json)

    IO.puts("\n✅ Baseline saved to: #{baseline_file}")
  end

  defp compare_with_baseline(report) do
    baseline_files = File.ls!("benchmarks/baselines")

    if Enum.empty?(baseline_files) do
      IO.puts("\n⚠️  No baseline found. Run with --save-baseline first.")
    else
      latest_baseline = Enum.max(baseline_files)
      baseline_path = "benchmarks/baselines/#{latest_baseline}"

      IO.puts("\n📊 Comparing with baseline: #{latest_baseline}")
      # Comparison logic would go here
    end
  end

  defp print_summary(report) do
    IO.puts("""

    ╔════════════════════════════════════════════════════════════════════════════╗
    ║  BENCHMARK SUMMARY                                                         ║
    ╚════════════════════════════════════════════════════════════════════════════╝

    Total Suites:    #{report.summary.total_suites}
    ✅ Successful:   #{report.summary.successful}
    ❌ Failed:       #{report.summary.failed}
    """)
  end

  defp format_duration(ms) when ms < 1000, do: "#{ms}ms"
  defp format_duration(ms) when ms < 60_000, do: "#{Float.round(ms / 1000, 2)}s"
  defp format_duration(ms), do: "#{Float.round(ms / 60_000, 2)}m"

  defp format_report_list(benchmarks) do
    benchmarks
    |> Enum.flat_map(fn {_category, results} ->
      if is_list(results), do: results, else: [results]
    end)
    |> Enum.map(fn result ->
      status_icon = if result.status == :success, do: "✅", else: "❌"
      "    #{status_icon} #{result.file}"
    end)
    |> Enum.join("\n")
  end
end

# Run the benchmark suite
System.argv() |> BenchmarkRunner.run()
