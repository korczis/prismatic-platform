defmodule Mix.Tasks.Benchmark do
  @moduledoc """
  Run platform benchmarks.

  ## Usage

      # Run all TIER 1 benchmarks
      mix benchmark

      # Run with specific profile
      mix benchmark --profile production

      # Run specific suite
      mix benchmark --suite storage_adapters

      # Run multiple suites
      mix benchmark --suite storage_adapters,blackboard_ops

      # List available suites
      mix benchmark --list

  ## Profiles

  - `local` - Fast iteration (5s per benchmark, HTML output)
  - `ci` - CI/CD optimized (3s per benchmark, JSON output)
  - `production` - Production-like (30s per benchmark, comprehensive output)

  ## Available Suites

  - `storage_adapters` - Storage adapter performance comparison
  - `database_cache` - Database query cache performance
  - `agent_coordination` - Agent communication and orchestration
  - `meilisearch_indexing` - Meilisearch index and search performance
  - `blackboard_ops` - Blackboard system operations
  """

  use Mix.Task

  @shortdoc "Run platform benchmarks"

  @suites [
    "storage_adapters",
    "database_cache",
    "agent_coordination",
    "meilisearch_indexing",
    "blackboard_ops"
  ]

  @profiles ["local", "ci", "production_like"]

  @impl Mix.Task
  def run(args) do
    {opts, _remaining, _invalid} =
      OptionParser.parse(args,
        strict: [
          profile: :string,
          suite: :string,
          list: :boolean,
          help: :boolean
        ],
        aliases: [
          p: :profile,
          s: :suite,
          l: :list,
          h: :help
        ]
      )

    cond do
      opts[:help] -> print_help()
      opts[:list] -> list_suites()
      true -> run_benchmarks(opts)
    end
  end

  defp run_benchmarks(opts) do
    profile = Keyword.get(opts, :profile, "local")
    suite_arg = Keyword.get(opts, :suite)

    # Validate profile
    unless profile in @profiles do
      Mix.shell().error("Invalid profile: #{profile}")
      Mix.shell().info("Available profiles: #{Enum.join(@profiles, ", ")}")
      System.halt(1)
    end

    # Determine which suites to run
    suites =
      if suite_arg do
        String.split(suite_arg, ",")
      else
        @suites
      end

    # Validate suites
    invalid_suites = Enum.reject(suites, &(&1 in @suites))

    unless Enum.empty?(invalid_suites) do
      Mix.shell().error("Invalid suites: #{Enum.join(invalid_suites, ", ")}")
      list_suites()
      System.halt(1)
    end

    # Setup environment
    Mix.shell().info("Setting up benchmark environment...")
    System.put_env("BENCHMARK_PROFILE", profile)

    # Create results directory with timestamp
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601() |> String.slice(0..9)
    results_dir = Path.join(["benchmarks", "results", timestamp])
    File.mkdir_p!(results_dir)

    # Create/update latest symlink
    latest_link = Path.join(["benchmarks", "results", "latest"])

    if File.exists?(latest_link) do
      File.rm_rf!(latest_link)
    end

    File.ln_s!(results_dir, latest_link)

    # Run each suite
    Mix.shell().info("\nRunning #{length(suites)} benchmark suite(s) with profile: #{profile}")
    Mix.shell().info("Results will be saved to: #{results_dir}\n")

    results =
      Enum.map(suites, fn suite ->
        run_suite(suite, profile, results_dir)
      end)

    # Print summary
    print_summary(results, results_dir)
  end

  defp run_suite(suite, profile, results_dir) do
    Mix.shell().info("Running suite: #{suite}")

    suite_path = Path.join(["benchmarks", "suites", "#{suite}.exs"])
    suite_results_dir = Path.join([results_dir, suite])
    File.mkdir_p!(suite_results_dir)

    start_time = System.monotonic_time(:second)

    # Run the suite
    case System.cmd("mix", ["run", suite_path],
           env: [{"BENCHMARK_PROFILE", profile}],
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        duration = System.monotonic_time(:second) - start_time

        # Save output log
        log_path = Path.join([suite_results_dir, "output.log"])
        File.write!(log_path, output)

        Mix.shell().info("✅ #{suite} completed in #{duration}s\n")

        %{
          suite: suite,
          status: :success,
          duration: duration,
          output: output
        }

      {output, exit_code} ->
        duration = System.monotonic_time(:second) - start_time

        # Save error log
        log_path = Path.join([suite_results_dir, "error.log"])
        File.write!(log_path, output)

        Mix.shell().error("❌ #{suite} failed with exit code #{exit_code}\n")
        Mix.shell().error("Error output saved to: #{log_path}\n")

        %{
          suite: suite,
          status: :failed,
          duration: duration,
          exit_code: exit_code,
          output: output
        }
    end
  end

  defp print_summary(results, results_dir) do
    successful = Enum.count(results, &(&1.status == :success))
    failed = Enum.count(results, &(&1.status == :failed))
    total_duration = Enum.sum(Enum.map(results, & &1.duration))

    Mix.shell().info(String.duplicate("=", 80))
    Mix.shell().info("BENCHMARK SUMMARY")
    Mix.shell().info(String.duplicate("=", 80))
    Mix.shell().info("")
    Mix.shell().info("Total Suites:    #{length(results)}")
    Mix.shell().info("Successful:      #{successful}")
    Mix.shell().info("Failed:          #{failed}")
    Mix.shell().info("Total Duration:  #{total_duration}s")
    Mix.shell().info("")
    Mix.shell().info("Results Directory: #{results_dir}")
    Mix.shell().info("")

    if successful > 0 do
      Mix.shell().info("View HTML Results:")

      Enum.each(results, fn result ->
        if result.status == :success do
          html_path =
            Path.join([results_dir, result.suite, "results.html"])
            |> Path.relative_to_cwd()

          Mix.shell().info("  #{result.suite}: #{html_path}")
        end
      end)

      Mix.shell().info("")
    end

    if failed > 0 do
      Mix.shell().error("Failed Suites:")

      Enum.each(results, fn result ->
        if result.status == :failed do
          Mix.shell().error("  #{result.suite} (exit code: #{result.exit_code})")
        end
      end)

      Mix.shell().info("")
    end

    Mix.shell().info(String.duplicate("=", 80))

    # Exit with failure if any suite failed
    if failed > 0 do
      System.halt(1)
    end
  end

  defp list_suites do
    Mix.shell().info("\nAvailable Benchmark Suites:")
    Mix.shell().info("")

    suite_info = [
      {"storage_adapters", "Storage adapter performance (ETS, Ecto, Redis, Meilisearch)"},
      {"database_cache", "Database query cache hit/miss and invalidation"},
      {"agent_coordination", "Agent communication and orchestration"},
      {"meilisearch_indexing", "Meilisearch indexing and search performance"},
      {"blackboard_ops", "Blackboard frame storage, KS execution, agenda scheduling"}
    ]

    Enum.each(suite_info, fn {suite, description} ->
      Mix.shell().info("  #{String.pad_trailing(suite, 25)} - #{description}")
    end)

    Mix.shell().info("")
  end

  defp print_help do
    Mix.shell().info(@moduledoc)
  end
end

defmodule Mix.Tasks.Benchmark.Run do
  @moduledoc """
  Alias for `mix benchmark`.
  """

  use Mix.Task

  @shortdoc "Run platform benchmarks"

  @impl Mix.Task
  def run(args) do
    Mix.Tasks.Benchmark.run(args)
  end
end

defmodule Mix.Tasks.Benchmark.List do
  @moduledoc """
  List available benchmark suites.
  """

  use Mix.Task

  @shortdoc "List available benchmark suites"

  @impl Mix.Task
  def run(_args) do
    Mix.Tasks.Benchmark.run(["--list"])
  end
end
