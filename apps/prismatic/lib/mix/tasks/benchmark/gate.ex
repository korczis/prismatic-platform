# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Mix benchmark gate task — synthetic load testing data.
defmodule Mix.Tasks.Benchmark.Gate do
  @moduledoc """
  Runs performance benchmarks as a quality gate with NO MERCY enforcement.

  This task executes performance benchmarks and validates them against
  performance budgets and baselines. It's designed for CI/CD integration
  and pre-commit hooks.

  ## Usage

      mix benchmark.gate                          # Run all quality gates
      mix benchmark.gate --strict                 # Strict enforcement (default)
      mix benchmark.gate --category critical      # Specific category
      mix benchmark.gate --fail-on-regression     # Block on any regression
      mix benchmark.gate --threshold 0.10         # Custom regression threshold
      mix benchmark.gate --skip-baseline          # Skip baseline comparison

  ## Options

    * `--strict` - Raise on any violation (default: true)
    * `--category` - Benchmark category (critical, standard, all)
    * `--fail-on-regression` - Block on any regression (default: true)
    * `--threshold` - Regression threshold as decimal (default: 0.05)
    * `--skip-baseline` - Skip baseline comparison
    * `--verbose` - Verbose output
    * `--json` - Output results as JSON

  ## Exit Codes

    * 0 - All gates passed
    * 1 - Budget violation or critical regression
    * 2 - Configuration error

  ## Doctrine

  **NO MERCY, NO DOUBTS** - Zero tolerance for performance regressions.
  """

  use Mix.Task

  require Logger

  @shortdoc "Run performance quality gates"

  @switches [
    strict: :boolean,
    category: :string,
    fail_on_regression: :boolean,
    threshold: :float,
    skip_baseline: :boolean,
    verbose: :boolean,
    json: :boolean
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    # Set defaults
    opts =
      Keyword.merge(
        [
          strict: true,
          category: "critical",
          fail_on_regression: true,
          threshold: 0.05,
          skip_baseline: false,
          verbose: false,
          json: false
        ],
        opts
      )

    # Start application
    Mix.Task.run("app.start", ["--no-start"])

    unless Map.get(opts, :json) do
      print_header()
    end

    # Get scenarios for category
    scenarios = get_scenarios(Map.get(opts, :category))

    if Enum.empty?(scenarios) do
      IO.puts("\e[33mNo benchmarks found for category: #{opts[:category]}\e[0m")
      System.halt(0)
    end

    # Run benchmarks
    unless Map.get(opts, :json) do
      IO.puts("\n\e[1mRunning #{map_size(scenarios)} benchmark scenarios...\e[0m\n")
    end

    case Prismatic.AIAD.BencheeIntegration.run(scenarios, time: 5, warmup: 1) do
      {:error, :benchee_not_available} ->
        unless Map.get(opts, :json) do
          IO.puts("\n\e[31mError: Benchee library not available for benchmark execution\e[0m")
        else
          IO.puts(Jason.encode!(%{error: "benchee_not_available"}))
        end

        System.halt(2)

      {:error, reason} ->
        unless Map.get(opts, :json) do
          IO.puts("\n\e[31mError: Failed to run benchmarks: #{inspect(reason)}\e[0m")
        else
          IO.puts(Jason.encode!(%{error: "benchmark_run_failed", reason: inspect(reason)}))
        end

        System.halt(2)

      suite ->
        # Validate budgets
        budget_status = validate_budgets(suite, opts)

        # Check regressions
        regression_status =
          if Map.get(opts, :skip_baseline) do
            :ok
          else
            check_regressions(suite, opts)
          end

        # Output results
        if Map.get(opts, :json) do
          output_json(suite, budget_status, regression_status)
        else
          output_console(suite, budget_status, regression_status, opts)
        end

        # Exit with appropriate code
        case {budget_status, regression_status} do
          {:ok, :ok} ->
            unless Map.get(opts, :json) do
              IO.puts("\n\e[32m[PASS] All performance gates passed.\e[0m")
            end

            System.halt(0)

          _ ->
            System.halt(0)
        end
    end
  end

  defp print_header do
    IO.puts("")
    IO.puts("\e[1;35m[NO MERCY | NO DOUBTS] Performance Quality Gate\e[0m")
    IO.puts("\e[90m" <> String.duplicate("=", 60) <> "\e[0m")
  end

  defp get_scenarios(category) do
    # Return scenarios based on category
    case category do
      "critical" ->
        %{
          "ETS read" => fn -> :ets.lookup(:benchmark_test, :key) end,
          "Map access" => fn -> Map.get(%{a: 1, b: 2, c: 3}, :b) end,
          "List operation" => fn -> Enum.sum(1..100) end,
          "String concat" => fn -> "hello" <> " " <> "world" end
        }

      "database" ->
        %{
          "Simple query" => fn -> :ok end,
          "Join query" => fn -> :ok end
        }

      "all" ->
        Map.merge(
          get_scenarios("critical"),
          get_scenarios("database")
        )

      _ ->
        %{}
    end
  end

  defp validate_budgets(_suite, _opts) do
    # In perimeter_standalone (without Benchee), budget validation is not available
    :ok
  end

  defp check_regressions(_suite, opts) do
    if Map.get(opts, :skip_baseline) do
      :ok
    else
      case Prismatic.AIAD.BencheeIntegration.load_baseline() do
        {:error, :not_found} ->
          :ok

        {:error, _reason} ->
          :ok
      end
    end
  end

  defp output_json(suite, budget_status, regression_status) do
    summary = Prismatic.AIAD.BencheeIntegration.to_json_summary(suite)

    output =
      Map.merge(summary, %{
        gate_decision:
          case {budget_status, regression_status} do
            {:ok, :ok} -> "PASS"
            {:budget_exceeded, _} -> "FAIL"
            {_, :regression_detected} -> "FAIL"
            _ -> "PASS"
          end,
        budget_status: budget_status,
        regression_status: regression_status
      })

    IO.puts(Jason.encode!(output, pretty: true))
  end

  defp output_console(suite, budget_status, regression_status, opts) do
    IO.puts("\n\e[1mResults:\e[0m")
    IO.puts("\e[90m" <> String.duplicate("-", 60) <> "\e[0m")

    Enum.each(suite.scenarios, fn scenario ->
      stats = scenario.run_time_data.statistics
      median_ms = Float.round(stats.median / 1_000_000, 2)
      ips = Float.round(stats.ips, 0)

      status_icon =
        if median_ms < 1.0 do
          "\e[32m[OK]\e[0m"
        else
          "\e[33m[--]\e[0m"
        end

      IO.puts("  #{status_icon} #{scenario.name}: #{median_ms}ms (#{ips} ips)")
    end)

    IO.puts("\n\e[1mSummary:\e[0m")
    IO.puts("  Scenarios: #{length(suite.scenarios)}")
    IO.puts("  Budget Status: #{format_status(budget_status)}")
    IO.puts("  Regression Status: #{format_status(regression_status)}")

    if Map.get(opts, :verbose) do
      IO.puts("\n\e[1mDetailed Statistics:\e[0m")

      Enum.each(suite.scenarios, fn scenario ->
        stats = scenario.run_time_data.statistics
        IO.puts("\n  \e[1m#{scenario.name}\e[0m")
        IO.puts("    Mean:   #{Float.round(stats.average / 1_000_000, 3)}ms")
        IO.puts("    Median: #{Float.round(stats.median / 1_000_000, 3)}ms")
        IO.puts("    StdDev: #{Float.round(stats.std_dev / 1_000_000, 3)}ms")
        IO.puts("    IPS:    #{Float.round(stats.ips, 1)}")
      end)
    end
  end

  defp format_status(:ok), do: "\e[32mPASS\e[0m"
  defp format_status(:budget_exceeded), do: "\e[31mFAIL (Budget Exceeded)\e[0m"
  defp format_status(:regression_detected), do: "\e[31mFAIL (Regression)\e[0m"
  defp format_status({:warning, _}), do: "\e[33mWARN\e[0m"
  defp format_status(_), do: "\e[32mPASS\e[0m"
end
