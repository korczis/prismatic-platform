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

    unless Map.get(opts, :json) do
      print_header()
    end

    # Load baseline
    baseline_path = resolve_baseline_path(Map.get(opts, :baseline))

    case Prismatic.AIAD.BencheeIntegration.load_baseline(baseline_path) do
      {:error, :not_found} ->
        unless Map.get(opts, :json) do
          IO.puts("\n\e[31mError: Baseline not found: #{baseline_path}\e[0m")
          IO.puts("\nTo create a baseline, run:")
          IO.puts("  mix benchmark.baseline --save")
        else
          IO.puts(Jason.encode!(%{error: "baseline_not_found", path: baseline_path}))
        end

        System.halt(2)

      {:error, reason} ->
        unless Map.get(opts, :json) do
          IO.puts("\n\e[31mError: Failed to load baseline: #{inspect(reason)}\e[0m")
        else
          IO.puts(Jason.encode!(%{error: "baseline_load_failed", reason: inspect(reason)}))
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
end
