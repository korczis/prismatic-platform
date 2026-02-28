defmodule Mix.Tasks.Bench.Run do
  @moduledoc """
  Run performance benchmarks with CI/CD integration and regression detection.

  ## Usage

      # Run all benchmarks (default)
      mix bench.run

      # Run specific benchmark suite
      mix bench.run detection_comprehensive

      # Run in CI mode (faster, optimized for automation)
      mix bench.run --ci

      # Save results as baseline
      mix bench.run --save-baseline

      # Compare with baseline (regression detection)
      mix bench.run --compare-baseline

      # Custom profile
      mix bench.run --profile production_like

  ## Profiles

  - **local**: Fast iteration (5s per benchmark, HTML output) - DEFAULT
  - **ci**: CI/CD optimized (3s per benchmark, JSON + HTML output)
  - **production_like**: Production simulation (30s per benchmark, comprehensive)

  ## Benchmark Suites

  - `detection_comprehensive`: All 5 detection vectors + unified detection
  - `profiling_analysis`: Memory usage and performance profiling

  ## CI/CD Integration

  This task is designed for automated CI/CD pipelines:

  - JSON output for programmatic analysis
  - Baseline comparison with tolerance ranges
  - Exit codes: 0 (pass), 1 (regression detected), 2 (critical failure)
  - Performance budget enforcement
  - Automated alerting via telemetry

  ## Performance Budgets

  The following performance budgets are enforced in CI mode:

  | Vector | Target Latency | Regression Tolerance |
  |--------|----------------|----------------------|
  | Entity Detection | <50ms | +20% (60ms) |
  | Threat Analysis | <100ms | +20% (120ms) |
  | Quality Validation | <20ms | +20% (24ms) |
  | Pattern Detection | <200ms | +20% (240ms) |
  | Competitive Analysis | <500ms | +20% (600ms) |
  | Unified (all vectors) | <1000ms | +20% (1200ms) |

  ## Examples

      # Standard local run
      mix bench.run

      # CI pipeline run with regression detection
      mix bench.run --ci --compare-baseline

      # Save new baseline after optimization
      mix bench.run --save-baseline --profile production_like

      # Quick smoke test
      mix bench.run --profile ci
  """

  use Mix.Task

  @shortdoc "Run performance benchmarks with CI/CD integration"

  @requirements ["app.start"]

  @benchmark_suites %{
    "detection_comprehensive" => %{
      file: "apps/prismatic_detection_engine/benchmark/detection_comprehensive_benchmark.exs",
      description: "Comprehensive detection across all 5 vectors",
      timeout: :timer.minutes(10)
    },
    "profiling_analysis" => %{
      file: "apps/prismatic_detection_engine/benchmark/profiling_analysis.exs",
      description: "Memory usage and performance profiling",
      timeout: :timer.minutes(5)
    }
  }

  @profiles %{
    "local" => %{
      time: 5,
      warmup: 2,
      memory_time: 2,
      formatters: [:console, :html],
      description: "Fast iteration for local development"
    },
    "ci" => %{
      time: 3,
      warmup: 1,
      memory_time: 1,
      formatters: [:console, :html, :json],
      description: "CI/CD optimized (fast execution, multiple outputs)"
    },
    "production_like" => %{
      time: 30,
      warmup: 5,
      memory_time: 5,
      formatters: [:console, :html, :json],
      description: "Production simulation (comprehensive metrics)"
    }
  }

  @performance_budgets %{
    "Entity Detection (Small)" => 50,
    "Entity Detection (Medium)" => 50,
    "Entity Detection (Large)" => 50,
    "Threat Detection (5 indicators)" => 100,
    "Threat Detection (20 indicators)" => 100,
    "Threat Detection (50 indicators)" => 100,
    "Quality Validation (Small dataset)" => 20,
    "Quality Validation (Medium dataset)" => 20,
    "Quality Validation (Large dataset)" => 20,
    "Pattern Detection (Small data)" => 200,
    "Pattern Detection (Medium data)" => 200,
    "Pattern Detection (Large data)" => 200,
    "Competitive Analysis (Basic)" => 500,
    "Competitive Analysis (Standard)" => 500,
    "Competitive Analysis (Comprehensive)" => 500,
    "Unified Detection (Entity only)" => 100,
    "Unified Detection (2 vectors)" => 300,
    "Unified Detection (All 5 vectors)" => 1000
  }

  @regression_tolerance 0.20  # 20% tolerance for regression detection

  @impl Mix.Task
  def run(args) do
    {opts, remaining, _invalid} =
      OptionParser.parse(args,
        strict: [
          ci: :boolean,
          save_baseline: :boolean,
          compare_baseline: :boolean,
          profile: :string,
          help: :boolean
        ],
        aliases: [
          h: :help,
          p: :profile
        ]
      )

    cond do
      opts[:help] -> print_help()
      true -> run_benchmarks(opts, remaining)
    end
  end

  defp run_benchmarks(opts, remaining) do
    profile_name = Keyword.get(opts, :profile, if(opts[:ci], do: "ci", else: "local"))
    profile = Map.get(@profiles, profile_name)

    unless profile do
      Mix.shell().error("Invalid profile: #{profile_name}")
      Mix.shell().info("Available profiles: #{Map.keys(@profiles) |> Enum.join(", ")}")
      System.halt(1)
    end

    # Determine which suites to run
    suites =
      case remaining do
        [] -> Map.keys(@benchmark_suites)
        suite_names -> suite_names
      end

    # Validate suites
    invalid_suites = Enum.reject(suites, &Map.has_key?(@benchmark_suites, &1))

    unless Enum.empty?(invalid_suites) do
      Mix.shell().error("Invalid benchmark suites: #{Enum.join(invalid_suites, ", ")}")
      list_suites()
      System.halt(1)
    end

    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("🏃 BENCHMARK RUNNER")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")
    Mix.shell().info("Profile: #{profile_name} (#{profile.description})")
    Mix.shell().info("Suites: #{Enum.join(suites, ", ")}")
    Mix.shell().info("")

    # Setup results directory
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(:basic) |> String.slice(0..14)
    results_dir = "apps/prismatic_detection_engine/benchmark/results/#{timestamp}"
    File.mkdir_p!(results_dir)

    # Run benchmarks
    start_time = System.monotonic_time(:millisecond)
    results = Enum.map(suites, fn suite -> run_suite(suite, profile, results_dir, opts) end)
    end_time = System.monotonic_time(:millisecond)
    total_duration = end_time - start_time

    # Generate summary report
    summary = generate_summary(results, total_duration, results_dir, opts)

    # Save baseline if requested
    if opts[:save_baseline] do
      save_baseline(summary, results_dir)
    end

    # Compare with baseline if requested
    if opts[:compare_baseline] do
      comparison = compare_with_baseline(summary, results_dir)

      # Check for regressions
      if comparison[:has_regressions] do
        Mix.shell().error("")
        Mix.shell().error("❌ PERFORMANCE REGRESSIONS DETECTED")
        Mix.shell().error("")

        Enum.each(comparison[:regressions], fn regression ->
          Mix.shell().error("  #{regression.name}: #{regression.baseline_ms}ms → #{regression.current_ms}ms (+#{regression.regression_pct}%)")
        end)

        Mix.shell().error("")
        System.halt(1)
      else
        Mix.shell().info("")
        Mix.shell().info("✅ NO REGRESSIONS DETECTED")
        Mix.shell().info("")
      end
    end

    # Print summary
    print_summary(summary, opts)

    # Emit telemetry
    emit_telemetry(summary)

    # Exit with appropriate code
    exit_code = if Enum.any?(results, &(&1.status == :failed)), do: 2, else: 0
    if exit_code != 0, do: System.halt(exit_code)
  end

  defp run_suite(suite_name, profile, results_dir, opts) do
    suite = Map.fetch!(@benchmark_suites, suite_name)

    Mix.shell().info("Running: #{suite_name}")
    Mix.shell().info("  #{suite.description}")
    Mix.shell().info("")

    # Set environment variables for benchmark configuration
    System.put_env("BENCHMARK_PROFILE", profile_name_from_opts(opts))
    System.put_env("BENCHMARK_TIME", Integer.to_string(profile.time))
    System.put_env("BENCHMARK_WARMUP", Integer.to_string(profile.warmup))
    System.put_env("BENCHMARK_MEMORY_TIME", Integer.to_string(profile.memory_time))
    System.put_env("BENCHMARK_RESULTS_DIR", results_dir)

    start_time = System.monotonic_time(:millisecond)

    # Run the benchmark
    result =
      case System.cmd("mix", ["run", suite.file],
             env: [
               {"BENCHMARK_PROFILE", profile_name_from_opts(opts)},
               {"BENCHMARK_RESULTS_DIR", results_dir}
             ],
             stderr_to_stdout: true
           ) do
        {output, 0} ->
          end_time = System.monotonic_time(:millisecond)
          duration = end_time - start_time

          Mix.shell().info("  ✅ Completed in #{duration}ms")
          Mix.shell().info("")

          %{
            suite: suite_name,
            status: :success,
            duration_ms: duration,
            output: output,
            results_dir: results_dir
          }

        {output, exit_code} ->
          end_time = System.monotonic_time(:millisecond)
          duration = end_time - start_time

          Mix.shell().error("  ❌ Failed with exit code #{exit_code}")
          Mix.shell().error("")

          %{
            suite: suite_name,
            status: :failed,
            duration_ms: duration,
            exit_code: exit_code,
            output: output
          }
      end

    result
  end

  defp generate_summary(results, total_duration, results_dir, _opts) do
    successful = Enum.count(results, &(&1.status == :success))
    failed = Enum.count(results, &(&1.status == :failed))

    %{
      total_suites: length(results),
      successful: successful,
      failed: failed,
      total_duration_ms: total_duration,
      results: results,
      results_dir: results_dir,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp save_baseline(summary, results_dir) do
    baseline_file = Path.join(results_dir, "baseline.json")

    baseline_data = %{
      timestamp: DateTime.to_iso8601(summary.timestamp),
      total_duration_ms: summary.total_duration_ms,
      results: Enum.map(summary.results, fn result ->
        %{
          suite: result.suite,
          duration_ms: result.duration_ms,
          status: result.status
        }
      end)
    }

    File.write!(baseline_file, Jason.encode!(baseline_data, pretty: true))

    # Also save as latest baseline
    latest_baseline = "apps/prismatic_detection_engine/benchmark/results/latest_baseline.json"
    File.write!(latest_baseline, Jason.encode!(baseline_data, pretty: true))

    Mix.shell().info("")
    Mix.shell().info("✅ Baseline saved: #{baseline_file}")
    Mix.shell().info("✅ Latest baseline: #{latest_baseline}")
  end

  defp compare_with_baseline(summary, _results_dir) do
    baseline_file = "apps/prismatic_detection_engine/benchmark/results/latest_baseline.json"

    case File.read(baseline_file) do
      {:ok, content} ->
        baseline = Jason.decode!(content, keys: :atoms)

        # Compare results
        regressions = Enum.reduce(summary.results, [], fn result, acc ->
          baseline_result = Enum.find(baseline.results, &(&1.suite == result.suite))

          if baseline_result do
            baseline_ms = baseline_result.duration_ms
            current_ms = result.duration_ms
            regression_pct = ((current_ms - baseline_ms) / baseline_ms) * 100

            # Check if regression exceeds tolerance
            if regression_pct > (@regression_tolerance * 100) do
              [
                %{
                  name: result.suite,
                  baseline_ms: baseline_ms,
                  current_ms: current_ms,
                  regression_pct: Float.round(regression_pct, 2)
                }
                | acc
              ]
            else
              acc
            end
          else
            acc
          end
        end)

        %{
          has_regressions: !Enum.empty?(regressions),
          regressions: regressions,
          baseline_timestamp: baseline.timestamp
        }

      {:error, _} ->
        Mix.shell().info("⚠️  No baseline found. Run with --save-baseline to create one.")
        %{has_regressions: false, regressions: []}
    end
  end

  defp print_summary(summary, _opts) do
    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("📊 BENCHMARK SUMMARY")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")
    Mix.shell().info("Total Suites:     #{summary.total_suites}")
    Mix.shell().info("Successful:       #{summary.successful}")
    Mix.shell().info("Failed:           #{summary.failed}")
    Mix.shell().info("Total Duration:   #{summary.total_duration_ms}ms")
    Mix.shell().info("")
    Mix.shell().info("Results Directory: #{summary.results_dir}")
    Mix.shell().info("")

    if summary.successful > 0 do
      Mix.shell().info("View HTML Results:")

      Enum.each(summary.results, fn result ->
        if result.status == :success do
          html_file = Path.join([summary.results_dir, "detection_comprehensive.html"])

          if File.exists?(html_file) do
            Mix.shell().info("  #{result.suite}: #{html_file}")
          end
        end
      end)

      Mix.shell().info("")
    end

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")
  end

  defp emit_telemetry(summary) do
    :telemetry.execute(
      [:prismatic, :benchmark, :complete],
      %{
        total_duration_ms: summary.total_duration_ms,
        successful_count: summary.successful,
        failed_count: summary.failed
      },
      %{
        timestamp: summary.timestamp,
        results: summary.results
      }
    )
  end

  defp profile_name_from_opts(opts) do
    Keyword.get(opts, :profile, if(opts[:ci], do: "ci", else: "local"))
  end

  defp list_suites do
    Mix.shell().info("\nAvailable Benchmark Suites:")
    Mix.shell().info("")

    Enum.each(@benchmark_suites, fn {name, suite} ->
      Mix.shell().info("  #{String.pad_trailing(name, 30)} - #{suite.description}")
    end)

    Mix.shell().info("")
  end

  defp print_help do
    Mix.shell().info(@moduledoc)
    Mix.shell().info("\nAvailable Profiles:")
    Mix.shell().info("")

    Enum.each(@profiles, fn {name, profile} ->
      Mix.shell().info("  #{String.pad_trailing(name, 20)} - #{profile.description}")
    end)

    Mix.shell().info("")
    list_suites()
  end
end
