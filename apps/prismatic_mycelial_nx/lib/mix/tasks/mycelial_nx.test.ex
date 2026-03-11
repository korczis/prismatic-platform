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

  @shortdoc "Runs Mycelial NX test suites"

  # Available test suites
  @available_suites [:unit, :property, :benchmark, :integration]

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

    # Ensure we're in test environment
    unless Mix.env() == :test do
      Mix.shell().error("""
      This task requires test environment.
      Please run: MIX_ENV=test mix mycelial_nx.test
      """)

      exit({:shutdown, 1})
    end

    cond do
      Map.get(opts, :stats) ->
        run_stats()

      Map.get(opts, :coverage) ->
        run_coverage(opts)

      Map.get(opts, :ci) ->
        run_ci(opts)

      Map.get(opts, :suite) ->
        run_suite(Map.get(opts, :suite), opts)

      true ->
        run_all(opts)
    end
  end

  defp run_stats do
    stats = compute_stats()

    Mix.shell().info("""

    ================================================================================
                          MYCELIAL NX TEST STATISTICS
    ================================================================================

      Source Files:           #{stats.source_files}
      Test Files:             #{stats.test_files}
        - Unit Tests:         #{stats.unit_test_files}
        - Property Tests:     #{stats.property_test_files}
        - Benchmark Tests:    #{stats.benchmark_test_files}

      Test-to-Source Ratio:   #{stats.test_to_source_ratio}
      Estimated Coverage:     #{stats.estimated_coverage}%

    ================================================================================
    """)
  end

  defp compute_stats do
    app_path = Path.join([File.cwd!(), "apps", "prismatic_mycelial_nx"])
    lib_path = Path.join(app_path, "lib")
    test_path = Path.join(app_path, "test")

    source_files = count_files(lib_path, "*.ex")
    test_files = count_files(test_path, "*_test.exs")
    unit_files = count_files(Path.join(test_path, "unit"), "*_test.exs")
    property_files = count_files(Path.join(test_path, "property"), "*_test.exs")
    benchmark_files = count_files(Path.join(test_path, "benchmarks"), "*.exs")

    ratio = if source_files > 0, do: Float.round(test_files / source_files, 2), else: 0.0

    %{
      source_files: source_files,
      test_files: test_files,
      unit_test_files: unit_files,
      property_test_files: property_files,
      benchmark_test_files: benchmark_files,
      test_to_source_ratio: ratio,
      estimated_coverage: estimate_coverage(test_files, source_files)
    }
  end

  defp count_files(path, pattern) do
    if File.dir?(path) do
      Path.wildcard(Path.join([path, "**", pattern])) |> length()
    else
      0
    end
  end

  defp estimate_coverage(test_files, source_files) do
    if source_files > 0 do
      min(100, round(test_files / source_files * 100))
    else
      0
    end
  end

  defp run_coverage(opts) do
    Mix.shell().info("[MycelialNx.Test] Generating coverage report...")

    # Run tests with coverage
    args = ["--cover"] ++ build_test_args(opts)

    case Mix.Task.run("test", args) do
      :ok ->
        Mix.shell().info("""

        Coverage Report:
          Run 'mix test --cover' to see detailed coverage
        """)

      _ ->
        Mix.shell().error("Coverage report failed")
        exit({:shutdown, 1})
    end
  end

  defp run_ci(opts) do
    Mix.shell().info("[MycelialNx.Test] Running CI/CD test suite...")

    args = build_test_args(opts)

    case Mix.Task.run("test", args) do
      :ok ->
        Mix.shell().info("[CI] All quality gates passed")

      _ ->
        Mix.shell().error("[CI] Quality gates failed")
        exit({:shutdown, 1})
    end
  end

  defp run_suite(suite_name, opts) do
    suite =
      try do
        String.to_existing_atom(suite_name)
      rescue
        ArgumentError -> nil
      end

    unless suite in @available_suites do
      Mix.shell().error("Unknown suite: #{suite_name}")
      Mix.shell().info("Available suites: #{inspect(@available_suites)}")
      exit({:shutdown, 1})
    end

    Mix.shell().info("[MycelialNx.Test] Running #{suite} suite...")

    test_path =
      case suite do
        :unit -> "test/unit"
        :property -> "test/property"
        :benchmark -> "test/benchmarks"
        :integration -> "test/integration"
      end

    args = [test_path] ++ build_test_args(opts)

    case Mix.Task.run("test", args) do
      :ok ->
        Mix.shell().info("[#{suite}] PASSED")

      _ ->
        Mix.shell().error("[#{suite}] FAILED")
        exit({:shutdown, 1})
    end
  end

  defp run_all(opts) do
    Mix.shell().info("[MycelialNx.Test] Running all test suites...")

    args = build_test_args(opts)

    case Mix.Task.run("test", args) do
      :ok ->
        Mix.shell().info("[MycelialNx.Test] All suites passed")

      _ ->
        Mix.shell().error("[MycelialNx.Test] Some tests failed")
        exit({:shutdown, 1})
    end
  end

  defp build_test_args(opts) do
    []
    |> maybe_add_arg("--seed", Map.get(opts, :seed))
    |> maybe_add_arg("--max-failures", Map.get(opts, :max_failures))
  end

  defp maybe_add_arg(args, _flag, nil), do: args
  defp maybe_add_arg(args, flag, value), do: args ++ [flag, to_string(value)]
end
