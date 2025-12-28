defmodule Mix.Tasks.Benchmark.Baseline do
  @moduledoc """
  Manages performance benchmark baselines.

  Baselines are saved benchmark results used for regression detection.
  This task allows saving, loading, listing, and cleaning baselines.

  ## Usage

      mix benchmark.baseline --save              # Save new baseline
      mix benchmark.baseline --save --tag prod   # Save with custom tag
      mix benchmark.baseline --list              # List available baselines
      mix benchmark.baseline --clean 30          # Clean baselines older than 30 days
      mix benchmark.baseline --update-latest     # Update latest symlink

  ## Options

    * `--save` - Save current benchmark results as baseline
    * `--tag` - Tag for the baseline (default: Mix.env)
    * `--list` - List all available baselines
    * `--clean` - Remove baselines older than N days
    * `--update-latest` - Update the latest symlink
    * `--verbose` - Verbose output

  ## Baseline Storage

  Baselines are stored in `benchmarks/baselines/` with the format:
  `YYYY-MM-DD-{tag}.benchee`

  A `latest.benchee` symlink points to the most recent baseline.

  ## Doctrine

  **NO MERCY, NO DOUBTS** - Maintain accurate baselines for regression detection.
  """

  use Mix.Task

  require Logger

  @shortdoc "Manage benchmark baselines"

  @switches [
    save: :boolean,
    tag: :string,
    list: :boolean,
    clean: :integer,
    update_latest: :boolean,
    verbose: :boolean
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    Mix.Task.run("app.start", ["--no-start"])

    cond do
      opts[:save] ->
        save_baseline(opts)

      opts[:list] ->
        list_baselines(opts)

      opts[:clean] ->
        clean_baselines(opts[:clean], opts)

      opts[:update_latest] ->
        update_latest(opts)

      true ->
        print_usage()
    end
  end

  defp save_baseline(opts) do
    tag = Keyword.get(opts, :tag, to_string(Mix.env()))

    IO.puts("\n\e[1;35mSaving Benchmark Baseline\e[0m")
    IO.puts("\e[90m" <> String.duplicate("=", 50) <> "\e[0m\n")

    IO.puts("Running benchmarks to establish baseline...")

    # Run benchmarks
    scenarios = get_benchmark_scenarios()
    suite = Prismatic.AIAD.BencheeIntegration.run(scenarios, time: 10, warmup: 2)

    # Save baseline
    case Prismatic.AIAD.BencheeIntegration.save_baseline(suite, tag: tag, update_latest: true) do
      {:ok, path} ->
        IO.puts("\n\e[32m[OK] Baseline saved to: #{path}\e[0m")
        print_baseline_summary(suite)

      {:error, reason} ->
        IO.puts("\n\e[31m[ERROR] Failed to save baseline: #{inspect(reason)}\e[0m")
        System.halt(1)
    end
  end

  defp list_baselines(opts) do
    IO.puts("\n\e[1;35mAvailable Baselines\e[0m")
    IO.puts("\e[90m" <> String.duplicate("=", 50) <> "\e[0m\n")

    baselines_dir = Path.join([File.cwd!(), "benchmarks", "baselines"])

    case File.ls(baselines_dir) do
      {:ok, files} ->
        baselines =
          files
          |> Enum.filter(&String.ends_with?(&1, ".benchee"))
          |> Enum.reject(&(&1 == "latest.benchee"))
          |> Enum.sort(:desc)

        if Enum.empty?(baselines) do
          IO.puts("No baselines found.")
          IO.puts("\nTo create a baseline, run:")
          IO.puts("  mix benchmark.baseline --save")
        else
          IO.puts("Found #{length(baselines)} baseline(s):\n")

          Enum.each(baselines, fn file ->
            path = Path.join(baselines_dir, file)
            stat = File.stat!(path)
            size_kb = Float.round(stat.size / 1024, 1)
            mtime = stat.mtime |> NaiveDateTime.from_erl!() |> NaiveDateTime.to_string()

            is_latest =
              case File.read_link(Path.join(baselines_dir, "latest.benchee")) do
                {:ok, target} -> Path.basename(target) == file
                _ -> false
              end

            latest_marker = if is_latest, do: " \e[33m<-- latest\e[0m", else: ""

            IO.puts("  #{file} (#{size_kb} KB, #{mtime})#{latest_marker}")

            if opts[:verbose] do
              print_baseline_details(path)
            end
          end)
        end

      {:error, :enoent} ->
        IO.puts("Baselines directory not found: #{baselines_dir}")
        IO.puts("\nTo create a baseline, run:")
        IO.puts("  mix benchmark.baseline --save")
    end
  end

  defp clean_baselines(days, opts) do
    IO.puts("\n\e[1;35mCleaning Old Baselines\e[0m")
    IO.puts("\e[90m" <> String.duplicate("=", 50) <> "\e[0m\n")

    baselines_dir = Path.join([File.cwd!(), "benchmarks", "baselines"])
    cutoff = DateTime.utc_now() |> DateTime.add(-days * 24 * 3600, :second)

    case File.ls(baselines_dir) do
      {:ok, files} ->
        baselines =
          files
          |> Enum.filter(&String.ends_with?(&1, ".benchee"))
          |> Enum.reject(&(&1 == "latest.benchee"))

        old_baselines =
          Enum.filter(baselines, fn file ->
            path = Path.join(baselines_dir, file)
            stat = File.stat!(path)
            mtime = stat.mtime |> NaiveDateTime.from_erl!() |> DateTime.from_naive!("Etc/UTC")
            DateTime.compare(mtime, cutoff) == :lt
          end)

        if Enum.empty?(old_baselines) do
          IO.puts("No baselines older than #{days} days found.")
        else
          IO.puts("Found #{length(old_baselines)} baseline(s) to remove:\n")

          Enum.each(old_baselines, fn file ->
            path = Path.join(baselines_dir, file)

            if opts[:verbose] do
              IO.puts("  Removing: #{file}")
            end

            File.rm!(path)
          end)

          IO.puts("\n\e[32m[OK] Removed #{length(old_baselines)} old baseline(s).\e[0m")
        end

      {:error, :enoent} ->
        IO.puts("Baselines directory not found.")
    end
  end

  defp update_latest(_opts) do
    IO.puts("\n\e[1;35mUpdating Latest Symlink\e[0m")
    IO.puts("\e[90m" <> String.duplicate("=", 50) <> "\e[0m\n")

    baselines_dir = Path.join([File.cwd!(), "benchmarks", "baselines"])

    case File.ls(baselines_dir) do
      {:ok, files} ->
        baselines =
          files
          |> Enum.filter(&String.ends_with?(&1, ".benchee"))
          |> Enum.reject(&(&1 == "latest.benchee"))
          |> Enum.sort(:desc)

        case baselines do
          [latest | _] ->
            latest_path = Path.join(baselines_dir, "latest.benchee")
            File.rm(latest_path)
            File.ln_s(latest, latest_path)

            IO.puts("\e[32m[OK] Updated latest symlink to: #{latest}\e[0m")

          [] ->
            IO.puts("No baselines found to link.")
        end

      {:error, :enoent} ->
        IO.puts("Baselines directory not found.")
    end
  end

  defp get_benchmark_scenarios do
    %{
      "ETS read" => fn -> :ets.lookup(:benchmark_test, :key) end,
      "Map access" => fn -> Map.get(%{a: 1, b: 2, c: 3}, :b) end,
      "List operation" => fn -> Enum.sum(1..100) end,
      "String concat" => fn -> "hello" <> " " <> "world" end,
      "JSON encode" => fn -> Jason.encode!(%{a: 1, b: "test", c: [1, 2, 3]}) end,
      "JSON decode" => fn -> Jason.decode!(~s({"a":1,"b":"test","c":[1,2,3]})) end
    }
  end

  defp print_baseline_summary(suite) do
    IO.puts("\n\e[1mBaseline Summary:\e[0m")
    IO.puts("  Scenarios: #{length(suite.scenarios)}")

    Enum.each(suite.scenarios, fn scenario ->
      stats = scenario.run_time_data.statistics
      median_ms = Float.round(stats.median / 1_000_000, 3)
      IO.puts("  - #{scenario.name}: #{median_ms}ms")
    end)
  end

  defp print_baseline_details(path) do
    case File.read(path) do
      {:ok, data} ->
        suite = :erlang.binary_to_term(data)

        Enum.each(suite.scenarios, fn scenario ->
          stats = scenario.run_time_data.statistics
          median_ms = Float.round(stats.median / 1_000_000, 3)
          IO.puts("      - #{scenario.name}: #{median_ms}ms")
        end)

        IO.puts("")

      _ ->
        IO.puts("      (unable to read)")
    end
  end

  defp print_usage do
    IO.puts("""

    \e[1mBenchmark Baseline Management\e[0m

    Usage:
      mix benchmark.baseline --save              # Save new baseline
      mix benchmark.baseline --save --tag prod   # Save with custom tag
      mix benchmark.baseline --list              # List available baselines
      mix benchmark.baseline --clean 30          # Clean baselines older than 30 days
      mix benchmark.baseline --update-latest     # Update latest symlink

    Options:
      --save            Save current benchmark results as baseline
      --tag TAG         Tag for the baseline (default: Mix.env)
      --list            List all available baselines
      --clean DAYS      Remove baselines older than DAYS days
      --update-latest   Update the latest symlink
      --verbose         Verbose output
    """)
  end
end
