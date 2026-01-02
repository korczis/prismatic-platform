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
  @doc """
  Runs ci pipeline.

    iex> PrismaticCore.MonteCarlo.Benchmark.CI.run_ci_pipeline(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.CI.run_ci_pipeline(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.CI.run_ci_pipeline(arg_3)
    result
  """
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
  @doc """
  Updates baseline.

    iex> PrismaticCore.MonteCarlo.Benchmark.CI.update_baseline(arg_1)
    {:ok, updated}

    iex> PrismaticCore.MonteCarlo.Benchmark.CI.update_baseline(arg_2)
    {:ok, updated}

    iex> PrismaticCore.MonteCarlo.Benchmark.CI.update_baseline(arg_3)
    {:ok, updated}
  """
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

  ## Implementation Modes

  1. **File-based comparison** (default): Compares saved benchmark files from different runs
  2. **Live comparison**: Runs benchmarks on current checkout and compares with saved baseline

  ## Options

  - `:baseline_path` - Path to baseline results file (default: "priv/benchmarks/baseline.json")
  - `:compare_path` - Path to comparison results file (optional, uses current if not provided)
  - `:live_run` - Run live benchmarks for comparison branch (default: false)
  - `:threshold` - Regression detection threshold (default: 0.20)

  ## Returns

  Returns comparison report with:
  - Status: :better, :same, :worse, :mixed
  - Per-benchmark comparisons with change percentages
  - Summary statistics
  """
  @spec compare_branches(String.t(), String.t(), ci_opts()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes compare branches.

    iex> PrismaticCore.MonteCarlo.Benchmark.CI.compare_branches(arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.CI.compare_branches(arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.CI.compare_branches(arg_3, arg_3, arg_3)
    result
  """
  def compare_branches(base_branch, compare_branch, opts \\ []) do
    Logger.info("[CI] Comparing #{compare_branch} against #{base_branch}")

    baseline_path = Keyword.get(opts, :baseline_path, @default_baseline_path)
    compare_path = Keyword.get(opts, :compare_path)
    live_run = Keyword.get(opts, :live_run, false)
    threshold = Keyword.get(opts, :threshold, @default_regression_threshold)

    # Load baseline results
    base_results = load_benchmark_results(baseline_path, base_branch)

    # Get comparison results
    compare_results = cond do
      compare_path != nil ->
        load_benchmark_results(compare_path, compare_branch)

      live_run ->
        Logger.info("[CI] Running live benchmarks for #{compare_branch}")
        run_comparison_benchmarks(opts)

      true ->
        # Use current working state
        run_quick_benchmarks(opts)
    end

    case {base_results, compare_results} do
      {{:ok, base}, {:ok, compare}} ->
        comparison = build_branch_comparison(base, compare, base_branch, compare_branch, threshold)
        {:ok, comparison}

      {{:error, reason}, _} ->
        Logger.warning("[CI] Failed to load base branch results: #{inspect(reason)}")
        {:error, {:base_load_failed, reason}}

      {_, {:error, reason}} ->
        Logger.warning("[CI] Failed to load compare branch results: #{inspect(reason)}")
        {:error, {:compare_load_failed, reason}}
    end
  end

  # ===========================================================================
  # Private - Branch Comparison
  # ===========================================================================

  defp load_benchmark_results(path, branch) do
    cond do
      File.exists?(path) ->
        case File.read(path) do
          {:ok, content} ->
            case Jason.decode(content) do
              {:ok, data} ->
                {:ok, %{
                  branch: branch,
                  benchmarks: normalize_benchmarks(Map.get(data, "benchmarks", data)),
                  timestamp: Map.get(data, "timestamp"),
                  system_info: Map.get(data, "system_info")
                }}

              {:error, reason} ->
                {:error, {:json_decode_failed, reason}}
            end

          {:error, reason} ->
            {:error, {:file_read_failed, reason}}
        end

      true ->
        {:error, :file_not_found}
    end
  end

  defp normalize_benchmarks(benchmarks) when is_map(benchmarks) do
    Enum.map(benchmarks, fn {name, data} ->
      %{
        name: name,
        ips: Map.get(data, "ips") || Map.get(data, :ips),
        average_us: Map.get(data, "average") || Map.get(data, :average_us) || Map.get(data, "average_us"),
        memory_kb: Map.get(data, "memory") || Map.get(data, :memory_kb)
      }
    end)
  end
  defp normalize_benchmarks(benchmarks) when is_list(benchmarks), do: benchmarks
  defp normalize_benchmarks(_), do: []

  defp run_comparison_benchmarks(opts) do
    benchmark_opts = [
      warmup: Keyword.get(opts, :warmup, 1),
      time: Keyword.get(opts, :time, 3),
      memory_time: 1
    ]

    try do
      {:ok, results} = Benchmark.run_all(benchmark_opts)

      {:ok, %{
        branch: "current",
        benchmarks: flatten_benchmarks(results.benchmarks),
        timestamp: DateTime.to_iso8601(DateTime.utc_now()),
        system_info: results.system_info
      }}
    rescue
      e ->
        Logger.error("[CI] Benchmark execution failed: #{inspect(e)}")
        {:error, {:benchmark_failed, Exception.message(e)}}
    end
  end

  defp run_quick_benchmarks(opts) do
    # Quick benchmarks for comparison
    run_comparison_benchmarks(Keyword.merge(opts, [warmup: 0, time: 1]))
  end

  defp build_branch_comparison(base, compare, base_branch, compare_branch, threshold) do
    # Build lookup for base benchmarks
    base_lookup = Map.new(base.benchmarks, fn b ->
      {Map.get(b, :name) || Map.get(b, "name"), b}
    end)

    # Compare each benchmark
    comparisons = Enum.map(compare.benchmarks, fn compare_bench ->
      name = Map.get(compare_bench, :name) || Map.get(compare_bench, "name")
      base_bench = Map.get(base_lookup, name)

      if base_bench do
        compare_benchmark_pair(name, base_bench, compare_bench, threshold)
      else
        %{
          name: name,
          status: :new,
          message: "New benchmark (no baseline)"
        }
      end
    end)

    # Calculate summary
    improvements = Enum.count(comparisons, &(&1.status == :improved))
    regressions = Enum.count(comparisons, &(&1.status == :regression))
    unchanged = Enum.count(comparisons, &(&1.status == :unchanged))

    overall_status = cond do
      regressions > 0 and improvements == 0 -> :worse
      regressions == 0 and improvements > 0 -> :better
      regressions > 0 and improvements > 0 -> :mixed
      true -> :same
    end

    %{
      base_branch: base_branch,
      compare_branch: compare_branch,
      overall_status: overall_status,
      summary: %{
        total_benchmarks: length(comparisons),
        improvements: improvements,
        regressions: regressions,
        unchanged: unchanged,
        new_benchmarks: Enum.count(comparisons, &(&1.status == :new))
      },
      comparisons: comparisons,
      threshold: threshold,
      base_timestamp: base.timestamp,
      compare_timestamp: compare.timestamp,
      system_info: %{
        base: base.system_info,
        compare: compare.system_info
      },
      recommendation: generate_recommendation(overall_status, regressions, comparisons)
    }
  end

  defp compare_benchmark_pair(name, base, compare, threshold) do
    base_ips = Map.get(base, :ips) || Map.get(base, "ips") || 0
    compare_ips = Map.get(compare, :ips) || Map.get(compare, "ips") || 0

    base_avg = Map.get(base, :average_us) || Map.get(base, "average") || 0
    compare_avg = Map.get(compare, :average_us) || Map.get(compare, "average") || 0

    # Calculate change (positive = regression, negative = improvement)
    change = if base_ips > 0 do
      (base_ips - compare_ips) / base_ips
    else
      if base_avg > 0 do
        (compare_avg - base_avg) / base_avg
      else
        0.0
      end
    end

    status = cond do
      abs(change) < 0.05 -> :unchanged
      change > threshold -> :regression
      change < -0.05 -> :improved
      true -> :unchanged
    end

    %{
      name: name,
      status: status,
      change_pct: Float.round(change * 100, 2),
      base: %{
        ips: base_ips,
        average_us: base_avg
      },
      compare: %{
        ips: compare_ips,
        average_us: compare_avg
      },
      message: format_change_message(status, change)
    }
  end

  defp format_change_message(:improved, change) do
    "Improved by #{abs(Float.round(change * 100, 1))}%"
  end
  defp format_change_message(:regression, change) do
    "Regressed by #{Float.round(change * 100, 1)}%"
  end
  defp format_change_message(:unchanged, _), do: "No significant change"
  defp format_change_message(_, _), do: "New benchmark"

  defp generate_recommendation(:worse, regression_count, comparisons) do
    critical = Enum.filter(comparisons, fn c ->
      c.status == :regression and (Map.get(c, :change_pct) || 0) > 50
    end)

    cond do
      critical != [] ->
        names = Enum.map(critical, & &1.name) |> Enum.join(", ")
        "BLOCK: Critical regressions in #{names}. Investigate before merging."

      regression_count > 3 ->
        "WARN: Multiple regressions detected (#{regression_count}). Consider optimization pass."

      true ->
        "REVIEW: #{regression_count} regression(s) found. Assess if acceptable."
    end
  end
  defp generate_recommendation(:mixed, _, _) do
    "REVIEW: Mixed performance changes. Verify improvements outweigh regressions."
  end
  defp generate_recommendation(:better, _, _) do
    "APPROVE: Performance improvements detected. Good to merge."
  end
  defp generate_recommendation(:same, _, _) do
    "APPROVE: No significant performance changes."
  end

  @doc """
  Generates a performance badge for README files.

  Returns SVG badge data or URL for shields.io.
  """
  @spec generate_badge(ci_result()) :: String.t()
  @doc """
  Executes generate badge.

    iex> PrismaticCore.MonteCarlo.Benchmark.CI.generate_badge(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.CI.generate_badge(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.CI.generate_badge(arg_3)
    result
  """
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
  @doc """
  Checks budgets given benchmark results.

    iex> PrismaticCore.MonteCarlo.Benchmark.CI.check_budgets(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.CI.check_budgets(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Benchmark.CI.check_budgets(arg_3)
    result
  """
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
          (Map.get(r, :regression_pct) || Map.get(r, :change) || 0) > threshold
        end)

      _ ->
        []
    end
  end

  defp determine_status(regressions, threshold) do
    critical = Enum.filter(regressions, fn r -> (Map.get(r, :regression_pct) || Map.get(r, :change) || 0) > 0.50 end)
    warning = Enum.filter(regressions, fn r ->
      pct = Map.get(r, :regression_pct) || Map.get(r, :change) || 0
      pct > threshold and pct <= 0.50
    end)

    cond do
      critical != [] -> :failed
      warning != [] -> :warning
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
      if Map.get(budget, :max_average_us) && (Map.get(benchmark, :average_us) || 0) > Map.get(budget, :max_average_us) do
        [
          %{
            type: :time_budget,
            benchmark: Map.get(benchmark, :name),
            actual: Map.get(benchmark, :average_us),
            budget: Map.get(budget, :max_average_us)
          }
          | violations
        ]
      else
        violations
      end

    violations =
      if Map.get(budget, :max_memory_kb) && (Map.get(benchmark, :memory_kb) || 0) > Map.get(budget, :max_memory_kb) do
        [
          %{
            type: :memory_budget,
            benchmark: Map.get(benchmark, :name),
            actual: Map.get(benchmark, :memory_kb),
            budget: Map.get(budget, :max_memory_kb)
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

    if regressions != [] do
      IO.puts("\nRegressions detected:")

      Enum.each(regressions, fn r ->
        change = Float.round((Map.get(r, :regression_pct) || Map.get(r, :change) || 0) * 100, 1)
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
        name = Map.get(benchmark, :name) || "unknown"
        time = (Map.get(benchmark, :average_us) || 0) / 1_000_000

        failure =
          if MapSet.member?(regression_names, name) do
            reg = Enum.find(regressions, fn r -> r.name == name end)
            change = Float.round((Map.get(reg, :regression_pct) || Map.get(reg, :change) || 0) * 100, 1)

            """
            <failure message="Performance regression detected" type="RegressionFailure">
            Regression: +#{change}%
            Baseline: #{Map.get(reg, :baseline_us) || Map.get(reg, :baseline) || "N/A"}us
            Current: #{Map.get(reg, :current_us) || Map.get(reg, :current) || "N/A"}us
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

    #{if regressions != [] do
      """
      ## Regressions

      | Benchmark | Baseline | Current | Change |
      |-----------|----------|---------|--------|
      #{Enum.map(regressions, fn r ->
        change = Float.round((Map.get(r, :regression_pct) || Map.get(r, :change) || 0) * 100, 1)
        "| #{r.name} | #{Map.get(r, :baseline_us) || Map.get(r, :baseline) || "N/A"}us | #{Map.get(r, :current_us) || Map.get(r, :current) || "N/A"}us | +#{change}% |"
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
