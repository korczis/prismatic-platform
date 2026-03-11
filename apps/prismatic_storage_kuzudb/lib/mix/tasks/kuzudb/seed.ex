defmodule Mix.Tasks.Kuzudb.Seed do
  @moduledoc """
  Load seed datasets into KuzuDB.

  ## Usage

      mix kuzudb.seed [options]

  ## Options

    * `--dataset` - Dataset to load (default: czech)
    * `--version` - Dataset version (default: v1)
    * `--batch-size` - Records per batch (default: 100)
    * `--dry-run` - Validate without loading
    * `--force` - Skip confirmation prompt
    * `--verbose` - Show detailed progress
    * `--db-path` - KuzuDB database path (default: priv/kuzudb)

  ## Examples

      # Load Czech v1 dataset with defaults
      mix kuzudb.seed

      # Dry-run validation only
      mix kuzudb.seed --dry-run

      # Load with custom batch size and verbose output
      mix kuzudb.seed --batch-size 50 --verbose

      # Force load without confirmation
      mix kuzudb.seed --force

  ## Datasets

    * `czech` - Czech synthetic entities (v1: 1k entities, 7k relationships)

  The loading process:
  1. Validates manifest and checksums
  2. Applies KuzuDB schema (creates tables)
  3. Loads entities (nodes first)
  4. Loads relationships (edges second)
  5. Updates metadata tracking
  """

  use Mix.Task

  @shortdoc "Load seed datasets into KuzuDB"

  @switches [
    dataset: :string,
    version: :string,
    batch_size: :integer,
    dry_run: :boolean,
    force: :boolean,
    verbose: :boolean,
    db_path: :string
  ]

  @aliases [
    d: :dataset,
    v: :version,
    b: :batch_size,
    n: :dry_run,
    f: :force,
    V: :verbose,
    p: :db_path
  ]

  @impl Mix.Task
  def run(args) do
    # Start required applications
    Mix.Task.run("app.start")

    {opts, [], []} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    dataset = parse_dataset(opts[:dataset] || "czech")
    version = parse_version(opts[:version] || "v1")
    batch_size = Map.get(opts, :batch_size, 100)
    dry_run = Map.get(opts, :dry_run, false)
    force = Map.get(opts, :force, false)
    verbose = Map.get(opts, :verbose, false)
    db_path = opts[:db_path] || "priv/kuzudb"

    # Create KuzuDB adapter
    case PrismaticStorageKuzudb.new(db_path: db_path) do
      {:ok, adapter} ->
        run_seed_operation(adapter, dataset, version, batch_size, dry_run, force, verbose)

      {:error, reason} ->
        Mix.shell().error("Failed to initialize KuzuDB adapter: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp run_seed_operation(adapter, dataset, version, batch_size, dry_run, force, verbose) do
    # Display operation summary
    display_operation_summary(dataset, version, batch_size, dry_run)

    # Get confirmation unless forced or dry-run
    if not dry_run and not force and not confirm_operation() do
      Mix.shell().info("Operation cancelled.")
      System.halt(0)
    end

    # Execute the seed operation
    start_time = System.monotonic_time(:millisecond)

    result =
      PrismaticStorageKuzudb.Seeds.load(adapter,
        dataset: dataset,
        version: version,
        batch_size: batch_size,
        dry_run: dry_run,
        verbose: verbose
      )

    duration_ms = System.monotonic_time(:millisecond) - start_time

    # Display results
    display_results(result, duration_ms, dry_run)
  end

  defp display_operation_summary(dataset, version, batch_size, dry_run) do
    Mix.shell().info("""
    #{IO.ANSI.cyan()}============================================================#{IO.ANSI.reset()}
    #{IO.ANSI.bright()}KUZUDB SEED OPERATION#{IO.ANSI.reset()}
    #{IO.ANSI.cyan()}============================================================#{IO.ANSI.reset()}

    #{IO.ANSI.bright()}Dataset:#{IO.ANSI.reset()}     #{dataset} #{version}
    #{IO.ANSI.bright()}Mode:#{IO.ANSI.reset()}        #{if dry_run, do: "🔍 Validation only", else: "💾 Load to database"}
    #{IO.ANSI.bright()}Batch size:#{IO.ANSI.reset()}  #{batch_size} records per transaction
    """)

    case {dataset, version} do
      {:czech, :v1} ->
        Mix.shell().info("""
        #{IO.ANSI.bright()}Expected:#{IO.ANSI.reset()}    1,000 entities, 7,000 relationships
        #{IO.ANSI.bright()}Types:#{IO.ANSI.reset()}       Jurisdiction, Person, Company, Organization
        #{IO.ANSI.bright()}Relations:#{IO.ANSI.reset()}   ASSOCIATED_WITH, INVOLVED_IN, LOCATED_IN, BOARD_OF
        """)

      _ ->
        Mix.shell().info("#{IO.ANSI.yellow()}Unknown dataset configuration#{IO.ANSI.reset()}")
    end
  end

  defp confirm_operation do
    Mix.shell().yes?("\nProceed with seed operation?")
  end

  defp display_results({:ok, result}, duration_ms, dry_run) do
    mode = if dry_run, do: "VALIDATION", else: "LOAD"

    Mix.shell().info("""

    #{IO.ANSI.green()}✅ #{mode} COMPLETED#{IO.ANSI.reset()}
    #{IO.ANSI.cyan()}============================================================#{IO.ANSI.reset()}

    #{IO.ANSI.bright()}Results:#{IO.ANSI.reset()}
      Entities: #{result.entities_loaded} #{if dry_run, do: "validated", else: "loaded"}
      Edges: #{result.edges_loaded} #{if dry_run, do: "validated", else: "loaded"}
      Errors: #{length(result.errors)}
      Duration: #{format_duration(duration_ms)}
    """)

    if length(result.errors) > 0 do
      Mix.shell().info("\n#{IO.ANSI.yellow()}⚠️  ERRORS ENCOUNTERED:#{IO.ANSI.reset()}")

      result.errors
      |> Enum.take(5)
      |> Enum.each(fn error ->
        Mix.shell().info("  Line #{error[:line] || "?"}: #{error[:message] || inspect(error)}")
      end)

      if length(result.errors) > 5 do
        Mix.shell().info("  ... and #{length(result.errors) - 5} more errors")
      end

      Mix.shell().info("\nFor complete error details, check the logs or run with --verbose")
    end

    unless dry_run do
      Mix.shell().info("""

      #{IO.ANSI.bright()}Next steps:#{IO.ANSI.reset()}
        • Run 'mix kuzudb.seed.status' to verify data
        • Use KuzuDB queries to explore the graph
        • Check OSINT graph analytics with PrismaticStorageKuzudb.OsintGraph
      """)
    end
  end

  defp display_results({:error, reason}, duration_ms, dry_run) do
    mode = if dry_run, do: "VALIDATION", else: "LOAD"

    Mix.shell().error("""

    #{IO.ANSI.red()}❌ #{mode} FAILED#{IO.ANSI.reset()}
    #{IO.ANSI.cyan()}============================================================#{IO.ANSI.reset()}

    #{IO.ANSI.bright()}Error:#{IO.ANSI.reset()} #{format_error(reason)}
    #{IO.ANSI.bright()}Duration:#{IO.ANSI.reset()} #{format_duration(duration_ms)}

    #{IO.ANSI.bright()}Troubleshooting:#{IO.ANSI.reset()}
      • Verify KuzuDB is properly installed
      • Check file permissions in priv/seeds directory
      • Run 'mix kuzudb.seed --dry-run' to validate data
      • Use --verbose flag for detailed error output
    """)

    System.halt(1)
  end

  defp parse_dataset("czech"), do: :czech
  defp parse_dataset(other) do
    Mix.shell().error("Unknown dataset: #{other}. Supported datasets: czech")
    System.halt(1)
  end

  defp parse_version("v1"), do: :v1
  defp parse_version(other) do
    Mix.shell().error("Unknown version: #{other}. Supported versions: v1")
    System.halt(1)
  end

  defp format_duration(ms) when ms < 1000, do: "#{ms}ms"
  defp format_duration(ms) when ms < 60_000, do: "#{Float.round(ms / 1000, 1)}s"
  defp format_duration(ms), do: "#{Float.round(ms / 60_000, 1)}min"

  defp format_error({:manifest_not_found, path}), do: "Manifest file not found: #{path}"
  defp format_error({:checksum_mismatch, file, expected, actual}), do: "Checksum mismatch in #{file}: expected #{expected}, got #{actual}"
  defp format_error({:file_not_found, path}), do: "Data file not found: #{path}"
  defp format_error(reason), do: inspect(reason)
end
