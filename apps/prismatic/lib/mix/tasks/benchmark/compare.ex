defmodule Mix.Tasks.Benchmark.Compare do
  @moduledoc """
  Compares benchmark results against a baseline.

  This task loads a baseline file and compares current benchmark results
  to detect performance regressions.

  ## Usage

      mix benchmark.compare                       # Compare against latest baseline
      mix benchmark.compare --baseline 2025-12-28 # Compare against specific baseline
      mix benchmark.compare --threshold 0.10      # Custom regression threshold (10%)
      mix benchmark.compare --strict              # Fail on any regression
      mix benchmark.compare --json                # Output as JSON

  ## Options

    * `--baseline` - Baseline file or date (default: latest)
    * `--threshold` - Regression threshold as decimal (default: 0.05)
    * `--strict` - Fail on any regression (default: false)
    * `--verbose` - Verbose output
    * `--json` - Output results as JSON

  ## Exit Codes

    * 0 - No significant regressions
    * 1 - Critical regression detected (with --strict)
    * 2 - Baseline not found

  ## Doctrine

  **NO MERCY, NO DOUBTS** - Zero tolerance for performance regressions.
  """

  use Mix.Task

  require Logger

  @shortdoc "Compare benchmarks against baseline"

  @switches [
    baseline: :string,
    threshold: :float,
    strict: :boolean,
    verbose: :boolean,
    json: :boolean
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    opts =
      Keyword.merge(
        [
          baseline: "latest",
          threshold: 0.05,
          strict: false,
          verbose: false,
          json: false
        ],
        opts
      )

    Mix.Task.run("app.start", ["--no-start"])

    unless opts[:json] do
      print_header()
    end

    # Load baseline
    baseline_path = resolve_baseline_path(opts[:baseline])

    case Prismatic.AIAD.BencheeIntegration.load_baseline(baseline_path) do
      {:ok, baseline} ->
        compare_with_baseline(baseline, opts)

      {:error, :not_found} ->
        unless opts[:json] do
          IO.puts("\n\e[31mError: Baseline not found: #{baseline_path}\e[0m")
          IO.puts("\nTo create a baseline, run:")
          IO.puts("  mix benchmark.baseline --save")
        else
          IO.puts(Jason.encode!(%{error: "baseline_not_found", path: baseline_path}))
        end

        System.halt(2)
    end
  end

  defp print_header do
    IO.puts("")
    IO.puts("\e[1;35mBenchmark Comparison\e[0m")
    IO.puts("\e[90m" <> String.duplicate("=", 60) <> "\e[0m")
  end

  defp resolve_baseline_path(baseline) do
    case baseline do
      "latest" ->
        nil

      date when is_binary(date) ->
        if String.ends_with?(date, ".benchee") do
          Path.join([File.cwd!(), "benchmarks", "baselines", date])
        else
          Path.join([File.cwd!(), "benchmarks", "baselines", "#{date}.benchee"])
        end
    end
  end

  defp compare_with_baseline(baseline, opts) do
    unless opts[:json] do
      IO.puts("\n\e[1mLoaded baseline with #{length(baseline.scenarios)} scenarios\e[0m\n")
    end

    # Run current benchmarks
    scenarios = get_benchmark_scenarios()

    unless opts[:json] do
      IO.puts("Running current benchmarks...")
    end

    current = Prismatic.AIAD.BencheeIntegration.run(scenarios, time: 5, warmup: 1)

    # Compare
    comparisons = compare_scenarios(current.scenarios, baseline.scenarios, opts[:threshold])

    # Output results
    if opts[:json] do
      output_json(comparisons, opts)
    else
      output_console(comparisons, opts)
    end

    # Exit based on results
    critical_regressions = Enum.filter(comparisons, &(&1.status == :critical_regression))

    if opts[:strict] and Enum.any?(critical_regressions) do
      System.halt(1)
    else
      System.halt(0)
    end
  end

  defp get_benchmark_scenarios do
    %{
      "ETS read" => fn -> :ets.lookup(:benchmark_test, :key) end,
      "Map access" => fn -> Map.get(%{a: 1, b: 2, c: 3}, :b) end,
      "List operation" => fn -> Enum.sum(1..100) end,
      "String concat" => fn -> "hello" <> " " <> "world" end
    }
  end

  defp compare_scenarios(current_scenarios, baseline_scenarios, threshold) do
    baseline_map =
      Map.new(baseline_scenarios, fn s ->
        {s.name, s.run_time_data.statistics.median}
      end)

    Enum.map(current_scenarios, fn scenario ->
      current_median = scenario.run_time_data.statistics.median

      case Map.get(baseline_map, scenario.name) do
        nil ->
          %{
            name: scenario.name,
            current_ns: current_median,
            baseline_ns: nil,
            change_pct: nil,
            status: :new
          }

        baseline_median ->
          change_pct = (current_median / baseline_median - 1)

          status =
            cond do
              change_pct > 0.25 -> :critical_regression
              change_pct > threshold -> :regression
              change_pct < -threshold -> :improvement
              true -> :unchanged
            end

          %{
            name: scenario.name,
            current_ns: current_median,
            baseline_ns: baseline_median,
            change_pct: change_pct,
            status: status
          }
      end
    end)
  end

  defp output_json(comparisons, _opts) do
    output = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      comparisons:
        Enum.map(comparisons, fn c ->
          %{
            name: c.name,
            current_ms: Float.round(c.current_ns / 1_000_000, 3),
            baseline_ms:
              if(c.baseline_ns, do: Float.round(c.baseline_ns / 1_000_000, 3), else: nil),
            change_pct: if(c.change_pct, do: Float.round(c.change_pct * 100, 1), else: nil),
            status: c.status
          }
        end),
      summary: %{
        total: length(comparisons),
        regressions: Enum.count(comparisons, &(&1.status in [:regression, :critical_regression])),
        improvements: Enum.count(comparisons, &(&1.status == :improvement)),
        unchanged: Enum.count(comparisons, &(&1.status == :unchanged)),
        new: Enum.count(comparisons, &(&1.status == :new))
      }
    }

    IO.puts(Jason.encode!(output, pretty: true))
  end

  defp output_console(comparisons, opts) do
    IO.puts("\n\e[1mComparison Results:\e[0m")
    IO.puts("\e[90m" <> String.duplicate("-", 70) <> "\e[0m")

    IO.puts(
      String.pad_trailing("Scenario", 25) <>
        String.pad_trailing("Current", 12) <>
        String.pad_trailing("Baseline", 12) <>
        String.pad_trailing("Change", 12) <>
        "Status"
    )

    IO.puts("\e[90m" <> String.duplicate("-", 70) <> "\e[0m")

    Enum.each(comparisons, fn c ->
      current_str = format_time(c.current_ns)
      baseline_str = if c.baseline_ns, do: format_time(c.baseline_ns), else: "N/A"
      change_str = if c.change_pct, do: format_change(c.change_pct), else: "NEW"
      status_str = format_status(c.status)

      IO.puts(
        String.pad_trailing(c.name, 25) <>
          String.pad_trailing(current_str, 12) <>
          String.pad_trailing(baseline_str, 12) <>
          String.pad_trailing(change_str, 12) <>
          status_str
      )
    end)

    IO.puts("\e[90m" <> String.duplicate("-", 70) <> "\e[0m")

    # Summary
    regressions = Enum.count(comparisons, &(&1.status in [:regression, :critical_regression]))
    improvements = Enum.count(comparisons, &(&1.status == :improvement))

    IO.puts("\n\e[1mSummary:\e[0m")
    IO.puts("  Total scenarios: #{length(comparisons)}")
    IO.puts("  Regressions: #{format_count(regressions, :red)}")
    IO.puts("  Improvements: #{format_count(improvements, :green)}")
    IO.puts("  Unchanged: #{Enum.count(comparisons, &(&1.status == :unchanged))}")

    if regressions > 0 and opts[:verbose] do
      IO.puts("\n\e[1;31mRegression Details:\e[0m")

      comparisons
      |> Enum.filter(&(&1.status in [:regression, :critical_regression]))
      |> Enum.each(fn c ->
        IO.puts("  - #{c.name}: #{format_change(c.change_pct)}")
      end)
    end
  end

  defp format_time(ns) do
    ms = ns / 1_000_000

    cond do
      ms < 0.001 -> "#{Float.round(ns, 0)}ns"
      ms < 1.0 -> "#{Float.round(ms * 1000, 1)}us"
      true -> "#{Float.round(ms, 2)}ms"
    end
  end

  defp format_change(pct) do
    sign = if pct >= 0, do: "+", else: ""
    "#{sign}#{Float.round(pct * 100, 1)}%"
  end

  defp format_status(:critical_regression), do: "\e[31;1mCRITICAL\e[0m"
  defp format_status(:regression), do: "\e[31mREGRESSION\e[0m"
  defp format_status(:improvement), do: "\e[32mIMPROVED\e[0m"
  defp format_status(:unchanged), do: "\e[90mUNCHANGED\e[0m"
  defp format_status(:new), do: "\e[33mNEW\e[0m"

  defp format_count(0, _color), do: "0"
  defp format_count(n, :red), do: "\e[31m#{n}\e[0m"
  defp format_count(n, :green), do: "\e[32m#{n}\e[0m"
end
