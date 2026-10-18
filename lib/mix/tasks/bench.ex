defmodule Mix.Tasks.Bench do
  @moduledoc """
  Run platform performance benchmarks.

  ## Usage

      # Run all benchmarks
      mix bench

      # Run specific category
      mix bench storage
      mix bench web
      mix bench agents
      mix bench intelligence
      mix bench infrastructure

      # Run in CI mode (faster)
      mix bench --ci

      # Save baseline for regression detection
      mix bench --save-baseline

      # Compare with baseline
      mix bench --compare-baseline

  ## Benchmark Categories

  - **storage**: ETS, Ecto, Meilisearch, KuzuDB, Redis adapters
  - **web**: LiveView rendering, PubSub, components
  - **agents**: Agent coordination, orchestration, load balancing
  - **intelligence**: OSINT collection, correlation, threat detection
  - **infrastructure**: Blackboard, NanoPubSub, mycelial event spine

  ## Performance Targets

  All benchmarks include performance budgets and regression detection.
  Results are saved to `benchmarks/results/` with HTML reports.

  ## CI/CD Integration

  Use `mix bench --ci` in CI pipeline for automated regression detection.
  """

  use Mix.Task

  @shortdoc "Run platform performance benchmarks"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    # Parse arguments
    {opts, remaining, _invalid} =
      OptionParser.parse(args,
        switches: [
          ci: :boolean,
          save_baseline: :boolean,
          compare_baseline: :boolean
        ]
      )

    category = List.first(remaining)

    # Build command arguments
    cmd_args =
      []
      |> maybe_add_category(category)
      |> maybe_add_flag(:ci, Keyword.get(opts, :ci))
      |> maybe_add_flag(:save_baseline, Keyword.get(opts, :save_baseline))
      |> maybe_add_flag(:compare_baseline, Keyword.get(opts, :compare_baseline))

    # Run benchmark suite
    # SEAL:CODE_INJECTION_OK - fixed, repository-local script path; developer-invoked mix task
    Code.eval_file("benchmarks/run_all_benchmarks.exs", cmd_args)
  end

  defp maybe_add_category(args, nil), do: args

  defp maybe_add_category(args, category) do
    args ++ ["--category", category]
  end

  defp maybe_add_flag(args, _flag, false), do: args
  defp maybe_add_flag(args, _flag, nil), do: args

  defp maybe_add_flag(args, flag, true) do
    args ++ ["--#{flag}"]
  end
end
