defmodule Mix.Tasks.MycelialNx.Test do
  @moduledoc """
  Mix task for running Mycelial NX test suites.

  ## Usage

      # Run all test suites
      mix mycelial_nx.test

      # Run specific suite
      mix mycelial_nx.test --suite unit
      mix mycelial_nx.test --suite property
      mix mycelial_nx.test --suite benchmark
      mix mycelial_nx.test --suite integration

      # CI mode
      mix mycelial_nx.test --ci

      # Coverage report
      mix mycelial_nx.test --coverage

      # Show statistics
      mix mycelial_nx.test --stats

  ## Options

      --suite SUITE    Run specific suite (unit, property, benchmark, integration)
      --ci             Run in CI/CD mode with quality gates
      --coverage       Generate coverage report
      --stats          Show test statistics
      --verbose        Verbose output
      --seed SEED      Random seed for reproducibility
      --max-failures N Stop after N failures

  ## Examples

      # Quick validation
      mix mycelial_nx.test --suite unit --max-failures 5

      # Full CI run
      mix mycelial_nx.test --ci

      # Property tests with seed
      mix mycelial_nx.test --suite property --seed 12345
  """

  use Mix.Task

  alias PrismaticMycelialNx.Testing.MasterRunner

  @shortdoc "Runs Mycelial NX test suites"

  @switches [
    suite: :string,
    ci: :boolean,
    coverage: :boolean,
    stats: :boolean,
    verbose: :boolean,
    seed: :integer,
    max_failures: :integer
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _rest, _invalid} = OptionParser.parse(args, switches: @switches)

    # Start required applications
    Mix.Task.run("app.start")

    cond do
      opts[:stats] ->
        run_stats()

      opts[:coverage] ->
        run_coverage(opts)

      opts[:ci] ->
        run_ci(opts)

      opts[:suite] ->
        run_suite(opts[:suite], opts)

      true ->
        run_all(opts)
    end
  end

  defp run_stats do
    stats = MasterRunner.stats()

    Mix.shell().info("""

    ================================================================================
                          MYCELIAL NX TEST STATISTICS
    ================================================================================

      Source Files:           #{stats.source_files}
      Test Files:             #{stats.test_files}
        - Unit Tests:         #{stats.integration_test_files}
        - Property Tests:     #{stats.property_test_files}
        - Benchmark Tests:    #{stats.benchmark_test_files}

      Test-to-Source Ratio:   #{stats.test_to_source_ratio}
      Estimated Coverage:     #{stats.estimated_coverage}%

    ================================================================================
    """)
  end

  defp run_coverage(opts) do
    Mix.shell().info("[MycelialNx.Test] Generating coverage report...")

    case MasterRunner.coverage_report(opts) do
      {:ok, stats} ->
        Mix.shell().info("""

        Coverage Report:
          Line Coverage:     #{stats.line_coverage}%
          Function Coverage: #{stats.function_coverage}%
          Module Coverage:   #{stats.module_coverage}%
        """)

      {:error, reason} ->
        Mix.shell().error("Coverage report failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp run_ci(opts) do
    Mix.shell().info("[MycelialNx.Test] Running CI/CD test suite...")

    case MasterRunner.run_ci(opts) do
      :ok ->
        Mix.shell().info("[CI] All quality gates passed")

      {:error, failures} ->
        Mix.shell().error("[CI] Quality gates failed:")

        Enum.each(failures, fn {gate, reason} ->
          Mix.shell().error("  - #{gate}: #{inspect(reason)}")
        end)

        exit({:shutdown, 1})
    end
  end

  defp run_suite(suite_name, opts) do
    suite = String.to_existing_atom(suite_name)

    unless suite in MasterRunner.suites() do
      Mix.shell().error("Unknown suite: #{suite_name}")
      Mix.shell().info("Available suites: #{inspect(MasterRunner.suites())}")
      exit({:shutdown, 1})
    end

    Mix.shell().info("[MycelialNx.Test] Running #{suite} suite...")

    result = MasterRunner.run(suite, build_opts(opts))

    if result.status == :passed do
      Mix.shell().info("[#{suite}] PASSED - #{result.tests} tests in #{result.duration_ms}ms")
    else
      Mix.shell().error("[#{suite}] FAILED - #{result.failures}/#{result.tests} failures")
      exit({:shutdown, 1})
    end
  end

  defp run_all(opts) do
    Mix.shell().info("[MycelialNx.Test] Running all test suites...")

    case MasterRunner.run_all(build_opts(opts)) do
      {:ok, results} ->
        failed_suites =
          results
          |> Enum.filter(fn
            {:total_duration_ms, _} -> false
            {_suite, %{status: :failed}} -> true
            _ -> false
          end)
          |> Enum.map(&elem(&1, 0))

        if Enum.empty?(failed_suites) do
          Mix.shell().info("[MycelialNx.Test] All suites passed")
        else
          Mix.shell().error("[MycelialNx.Test] Failed suites: #{inspect(failed_suites)}")
          exit({:shutdown, 1})
        end

      {:error, reason} ->
        Mix.shell().error("[MycelialNx.Test] Error: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp build_opts(opts) do
    []
    |> maybe_add(:verbose, opts[:verbose])
    |> maybe_add(:seed, opts[:seed])
    |> maybe_add(:max_failures, opts[:max_failures])
  end

  defp maybe_add(list, _key, nil), do: list
  defp maybe_add(list, key, value), do: Keyword.put(list, key, value)
end
