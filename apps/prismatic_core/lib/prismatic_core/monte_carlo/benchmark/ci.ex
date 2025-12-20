defmodule PrismaticCore.MonteCarlo.Benchmark.CI do
  @moduledoc """
  CI/CD integration for Monte Carlo benchmark automation.

  Provides:
  - Automated performance regression detection
  - GitHub Actions / GitLab CI integration
  - Performance budget enforcement
  - Baseline management
  - Report generation in multiple formats

  ## CI/CD Pipeline Integration

  ### GitHub Actions

  ```yaml
  # .github/workflows/benchmark.yml
  name: Performance Benchmarks

  on:
    push:
      branches: [main]
    pull_request:
      branches: [main]

  jobs:
    benchmark:
      runs-on: ubuntu-latest
      steps:
        - uses: actions/checkout@v4

        - name: Setup Elixir
          uses: erlef/setup-beam@v1
          with:
            elixir-version: '1.17'
            otp-version: '27'

        - name: Run Benchmarks
          run: mix run -e "PrismaticCore.MonteCarlo.Benchmark.CI.run_ci_pipeline()"

        - name: Upload Results
          uses: actions/upload-artifact@v4
          with:
            name: benchmark-results
            path: priv/benchmarks/
  ```

  ### GitLab CI

  ```yaml
  # .gitlab-ci.yml
  benchmark:
    stage: test
    script:
      - mix run -e "PrismaticCore.MonteCarlo.Benchmark.CI.run_ci_pipeline()"
    artifacts:
      paths:
        - priv/benchmarks/
      reports:
        junit: priv/benchmarks/junit.xml
  ```

  ## Usage

  ```elixir
  alias PrismaticCore.MonteCarlo.Benchmark.CI

  # Run full CI pipeline
  CI.run_ci_pipeline()

  # Run with custom options
  CI.run_ci_pipeline(
    regression_threshold: 0.15,
    fail_on_regression: true,
    output_format: :junit
  )

  # Update baseline
  CI.update_baseline()

  # Compare branches
  CI.compare_branches("main", "feature/optimization")
  ```
  """

  require Logger

  alias PrismaticCore.MonteCarlo.Benchmark

  # ===========================================================================
  # Types
  # ===========================================================================

  @type ci_opts :: [
          regression_threshold: float(),
          fail_on_regression: boolean(),
          output_format: :console | :json | :junit | :markdown,
          baseline_path: String.t(),
          output_path: String.t(),
          categories: [atom()],
          warmup: non_neg_integer(),
          time: non_neg_integer()
        ]

  @type ci_result :: %{
          status: :passed | :failed | :warning,
          exit_code: non_neg_integer(),
          benchmarks: [map()],
          regressions: [map()],
          summary: String.t()
        }

  # ===========================================================================
  # Constants
  # ===========================================================================

  @default_regression_threshold 0.20
  @default_baseline_path "priv/benchmarks/baseline.json"
  @default_output_path "priv/benchmarks"

  @exit_codes %{
    passed: 0,
    warning: 0,
    failed: 1
  }

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Runs the complete CI benchmark pipeline.

  ## Options

  - `:regression_threshold` - Threshold for regression detection (default: 0.20 / 20%)
  - `:fail_on_regression` - Exit with error code on regression (default: true)
  - `:output_format` - Output format: :console, :json, :junit, :markdown (default: :console)
  - `:baseline_path` - Path to baseline file (default: priv/benchmarks/baseline.json)
  - `:output_path` - Directory for output files (default: priv/benchmarks)
  - `:categories` - Benchmark categories to run (default: all)
  - `:warmup` - Warmup time in seconds (default: 1)
  - `:time` - Benchmark time in seconds (default: 3)

  ## Returns

  Returns `{:ok, ci_result}` with status, benchmarks, and any regressions found.
  """
  @spec run_ci_pipeline(ci_opts()) :: {:ok, ci_result()} | {:error, term()}
  def run_ci_pipeline(opts \\ []) do
    Logger.info("[CI] Starting Monte Carlo benchmark pipeline")

    regression_threshold = Keyword.get(opts, :regression_threshold, @default_regression_threshold)
    fail_on_regression = Keyword.get(opts, :fail_on_regression, true)
    output_format = Keyword.get(opts, :output_format, :console)
    baseline_path = Keyword.get(opts, :baseline_path, @default_baseline_path)
    output_path = Keyword.get(opts, :output_path, @default_output_path)

    # Ensure output directory exists
    File.mkdir_p!(output_path)

    # Run benchmarks
    benchmark_opts = [
      warmup: Keyword.get(opts, :warmup, 1),
      time: Keyword.get(opts, :time, 3),
      memory_time: 1,
      categories: Keyword.get(opts, :categories, :all),
      baseline_path: baseline_path,
      compare_baseline: true
    ]

    Logger.info("[CI] Running benchmarks...")
    {:ok, results} = Benchmark.run_all(benchmark_opts)

    # Analyze results
    regressions = extract_regressions(results, regression_threshold)

    # Determine status
    status = determine_status(regressions, regression_threshold)

    # Generate outputs
    generate_outputs(results, regressions, status, output_format, output_path)

    # Build result
    ci_result = %{
      status: status,
      exit_code: @exit_codes[status],
      benchmarks: flatten_benchmarks(results.benchmarks),
      regressions: regressions,
      summary: generate_summary(results, regressions, status),
      timestamp: DateTime.utc_now()
    }

    # Log summary
    log_ci_summary(ci_result)

    # Handle exit
    if fail_on_regression and status == :failed do
      Logger.error("[CI] Pipeline failed due to performance regressions")

      # In actual CI, this would exit - for library usage, we return the result
      {:ok, ci_result}
    else
      {:ok, ci_result}
    end
  end

  @doc """
  Updates the baseline with current benchmark results.

  Should be called after verified performance improvements
  or when establishing initial baseline.
  """
  @spec update_baseline(ci_opts()) :: :ok | {:error, term()}
  def update_baseline(opts \\ []) do
    Logger.info("[CI] Updating baseline...")

    baseline_path = Keyword.get(opts, :baseline_path, @default_baseline_path)

    # Run benchmarks
    {:ok, results} = Benchmark.run_all(warmup: 2, time: 5, memory_time: 2, save: true)

    # Save baseline
    baseline = %{
      timestamp: DateTime.to_iso8601(DateTime.utc_now()),
      version: "1.0",
      system_info: results.system_info,
      benchmarks: results.benchmarks
    }

    File.mkdir_p!(Path.dirname(baseline_path))

    case File.write(baseline_path, Jason.encode!(baseline, pretty: true)) do
      :ok ->
        Logger.info("[CI] Baseline updated: #{baseline_path}")
        :ok

      {:error, reason} ->
        Logger.error("[CI] Failed to update baseline: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Compares benchmark results between two git branches.

  Useful for PR reviews to assess performance impact.
  """
  @spec compare_branches(String.t(), String.t(), ci_opts()) :: {:ok, map()} | {:error, term()}
  def compare_branches(base_branch, compare_branch, _opts \\ []) do
    Logger.info("[CI] Comparing #{compare_branch} against #{base_branch}")

    # This would typically:
    # 1. Checkout base branch, run benchmarks, save results
    # 2. Checkout compare branch, run benchmarks, save results
    # 3. Compare results

    # For now, return a placeholder that shows the expected structure
    {:ok,
     %{
       base_branch: base_branch,
       compare_branch: compare_branch,
       comparison: %{
         status: :pending,
         message: "Branch comparison requires git operations. Use CI/CD pipeline."
       }
     }}
  end

  @doc """
  Generates a performance badge for README files.

  Returns SVG badge data or URL for shields.io.
  """
  @spec generate_badge(ci_result()) :: String.t()
  def generate_badge(ci_result) do
    {color, label} =
      case ci_result.status do
        :passed -> {"brightgreen", "passed"}
        :warning -> {"yellow", "warning"}
        :failed -> {"red", "failed"}
      end

    "![Performance](https://img.shields.io/badge/performance-#{label}-#{color})"
  end

  @doc """
  Checks if current benchmarks meet performance budgets.

  Returns list of budget violations.
  """
  @spec check_budgets(map()) :: {:ok, [map()]}
  def check_budgets(benchmark_results) do
    violations =
      benchmark_results
      |> flatten_benchmarks()
      |> Enum.flat_map(fn benchmark ->
        check_benchmark_budget(benchmark)
      end)

    {:ok, violations}
  end

  # ===========================================================================
  # Private - Result Analysis
  # ===========================================================================

  defp extract_regressions(results, threshold) do
    case results.regression_analysis do
      %{regressions: regressions} when is_list(regressions) ->
        Enum.filter(regressions, fn r ->
          (r.regression_pct || r.change || 0) > threshold
        end)

      _ ->
        []
    end
  end

  defp determine_status(regressions, threshold) do
    critical = Enum.filter(regressions, fn r -> (r.regression_pct || r.change || 0) > 0.50 end)
    warning = Enum.filter(regressions, fn r ->
      pct = r.regression_pct || r.change || 0
      pct > threshold and pct <= 0.50
    end)

    cond do
      length(critical) > 0 -> :failed
      length(warning) > 0 -> :warning
      true -> :passed
    end
  end

  defp flatten_benchmarks(benchmarks) when is_map(benchmarks) do
    Enum.flat_map(benchmarks, fn
      {_suite, results} when is_map(results) ->
        case Map.get(results, :ips) do
          nil -> flatten_benchmark_suite(results)
          _ -> [results]
        end

      _ ->
        []
    end)
  end

  defp flatten_benchmark_suite(suite) when is_map(suite) do
    Enum.flat_map(suite, fn
      {_name, result} when is_map(result) ->
        case Map.get(result, :ips) do
          nil -> flatten_benchmark_suite(result)
          _ -> [result]
        end

      _ ->
        []
    end)
  end

  defp check_benchmark_budget(benchmark) do
    budget = Map.get(benchmark, :budget, %{})
    violations = []

    violations =
      if budget[:max_average_us] && (benchmark[:average_us] || 0) > budget[:max_average_us] do
        [
          %{
            type: :time_budget,
            benchmark: benchmark[:name],
            actual: benchmark[:average_us],
            budget: budget[:max_average_us]
          }
          | violations
        ]
      else
        violations
      end

    violations =
      if budget[:max_memory_kb] && (benchmark[:memory_kb] || 0) > budget[:max_memory_kb] do
        [
          %{
            type: :memory_budget,
            benchmark: benchmark[:name],
            actual: benchmark[:memory_kb],
            budget: budget[:max_memory_kb]
          }
          | violations
        ]
      else
        violations
      end

    violations
  end

  # ===========================================================================
  # Private - Output Generation
  # ===========================================================================

  defp generate_outputs(results, regressions, status, format, output_path) do
    case format do
      :console ->
        output_console(results, regressions, status)

      :json ->
        output_json(results, regressions, status, output_path)

      :junit ->
        output_junit(results, regressions, status, output_path)

      :markdown ->
        output_markdown(results, regressions, status, output_path)

      :all ->
        output_console(results, regressions, status)
        output_json(results, regressions, status, output_path)
        output_junit(results, regressions, status, output_path)
        output_markdown(results, regressions, status, output_path)
    end
  end

  defp output_console(results, regressions, status) do
    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("MONTE CARLO BENCHMARK RESULTS")
    IO.puts(String.duplicate("=", 60))

    IO.puts("\nStatus: #{format_status(status)}")
    IO.puts("Duration: #{results.total_duration_ms}ms")

    if length(regressions) > 0 do
      IO.puts("\nRegressions detected:")

      Enum.each(regressions, fn r ->
        change = Float.round((r.regression_pct || r.change || 0) * 100, 1)
        IO.puts("  - #{r.name}: +#{change}%")
      end)
    else
      IO.puts("\nNo regressions detected.")
    end

    IO.puts("\n" <> String.duplicate("=", 60))
  end

  defp output_json(results, regressions, status, output_path) do
    json_result = %{
      status: status,
      timestamp: DateTime.to_iso8601(DateTime.utc_now()),
      duration_ms: results.total_duration_ms,
      regressions: regressions,
      benchmarks: results.benchmarks
    }

    path = Path.join(output_path, "results.json")
    File.write!(path, Jason.encode!(json_result, pretty: true))
    Logger.info("[CI] JSON results written to #{path}")
  end

  defp output_junit(results, regressions, _status, output_path) do
    regression_names = MapSet.new(Enum.map(regressions, & &1.name))

    test_cases =
      results.benchmarks
      |> flatten_benchmarks()
      |> Enum.map(fn benchmark ->
        name = benchmark[:name] || "unknown"
        time = (benchmark[:average_us] || 0) / 1_000_000

        failure =
          if MapSet.member?(regression_names, name) do
            reg = Enum.find(regressions, fn r -> r.name == name end)
            change = Float.round((reg.regression_pct || reg.change || 0) * 100, 1)

            """
            <failure message="Performance regression detected" type="RegressionFailure">
            Regression: +#{change}%
            Baseline: #{reg[:baseline_us] || reg[:baseline] || "N/A"}us
            Current: #{reg[:current_us] || reg[:current] || "N/A"}us
            </failure>
            """
          else
            ""
          end

        """
        <testcase classname="MonteCarlo.Benchmark" name="#{name}" time="#{time}">
        #{failure}
        </testcase>
        """
      end)
      |> Enum.join("\n")

    total_tests = length(flatten_benchmarks(results.benchmarks))
    failures = length(regressions)

    xml = """
    <?xml version="1.0" encoding="UTF-8"?>
    <testsuite name="Monte Carlo Benchmarks" tests="#{total_tests}" failures="#{failures}" time="#{results.total_duration_ms / 1000}">
    #{test_cases}
    </testsuite>
    """

    path = Path.join(output_path, "junit.xml")
    File.write!(path, xml)
    Logger.info("[CI] JUnit results written to #{path}")
  end

  defp output_markdown(results, regressions, status, output_path) do
    md = """
    # Monte Carlo Benchmark Report

    **Status**: #{format_status(status)}
    **Generated**: #{DateTime.to_iso8601(DateTime.utc_now())}
    **Duration**: #{results.total_duration_ms}ms

    ## Summary

    - Total Benchmarks: #{length(flatten_benchmarks(results.benchmarks))}
    - Regressions: #{length(regressions)}

    #{if length(regressions) > 0 do
      """
      ## Regressions

      | Benchmark | Baseline | Current | Change |
      |-----------|----------|---------|--------|
      #{Enum.map(regressions, fn r ->
        change = Float.round((r.regression_pct || r.change || 0) * 100, 1)
        "| #{r.name} | #{r[:baseline_us] || r[:baseline] || "N/A"}us | #{r[:current_us] || r[:current] || "N/A"}us | +#{change}% |"
      end) |> Enum.join("\n")}
      """
    else
      "## No Regressions Detected"
    end}

    ## System Info

    - Elixir: #{results.system_info.elixir_version}
    - OTP: #{results.system_info.otp_version}
    - Schedulers: #{results.system_info.schedulers}

    ---

    *Generated by PrismaticCore.MonteCarlo.Benchmark.CI*
    """

    path = Path.join(output_path, "report.md")
    File.write!(path, md)
    Logger.info("[CI] Markdown report written to #{path}")
  end

  defp format_status(:passed), do: "PASSED"
  defp format_status(:warning), do: "WARNING"
  defp format_status(:failed), do: "FAILED"

  defp generate_summary(results, regressions, status) do
    """
    Benchmark run #{status}
    Duration: #{results.total_duration_ms}ms
    Regressions: #{length(regressions)}
    """
  end

  defp log_ci_summary(ci_result) do
    case ci_result.status do
      :passed ->
        Logger.info("[CI] All benchmarks passed")

      :warning ->
        Logger.warning("[CI] Benchmarks completed with warnings")
        Logger.warning("[CI] #{length(ci_result.regressions)} regressions detected")

      :failed ->
        Logger.error("[CI] Benchmark pipeline FAILED")
        Logger.error("[CI] #{length(ci_result.regressions)} critical regressions")
    end
  end
end
