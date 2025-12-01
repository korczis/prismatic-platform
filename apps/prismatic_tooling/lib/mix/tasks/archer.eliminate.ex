defmodule Mix.Tasks.Archer.Eliminate do
  @moduledoc """
  Automated warning elimination using ARCHER SUPREME patterns.

  Reads categorized warnings from `.archer/categorized.json` and applies
  safe elimination patterns with git checkpointing and validation.

  ## Usage

      # Eliminate all P0 warnings (100% safe)
      mix archer.eliminate --priority P0

      # Eliminate specific number of warnings
      mix archer.eliminate --priority P0 --limit 10

      # Dry run (show what would be done)
      mix archer.eliminate --priority P0 --dry-run

      # Eliminate from specific file
      mix archer.eliminate --input .archer/categorized.json

  ## Options

    * `--input` - Input categorized file (default: .archer/categorized.json)
    * `--priority` - Priority level to eliminate: P0, P1, P2, P3 (default: P0)
    * `--limit` - Maximum number of warnings to eliminate (default: all)
    * `--dry-run` - Show changes without applying them
    * `--output` - Output elimination log (default: .archer/elimination-log.json)
    * `--batch-size` - Number of warnings per checkpoint (default: 10)

  ## Safety Protocol

  1. Creates git checkpoint before batch
  2. Applies each fix incrementally
  3. Validates compilation after each change
  4. Rolls back on any failure
  5. Runs tests after batch completion
  6. Verifies warning count reduction

  ## Output Format

      {
        "timestamp": "2025-11-22T10:30:00Z",
        "priority": "P0",
        "total_attempted": 50,
        "successful": 48,
        "failed": 2,
        "batches": [...]
      }
  """

  use Mix.Task

  @shortdoc "Eliminates warnings using automated patterns"

  @input_file ".archer/categorized.json"
  @output_file ".archer/elimination-log.json"
  @default_batch_size 10

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          input: :string,
          output: :string,
          priority: :string,
          limit: :integer,
          dry_run: :boolean,
          batch_size: :integer
        ],
        aliases: [i: :input, o: :output, p: :priority, l: :limit, d: :dry_run, b: :batch_size]
      )

    input_file = Map.get(opts, :input) || @input_file
    output_file = Map.get(opts, :output) || @output_file
    priority = Map.get(opts, :priority) || "P0"
    limit = Map.get(opts, :limit)
    dry_run = Map.get(opts, :dry_run, false)
    batch_size = Map.get(opts, :batch_size) || @default_batch_size

    Mix.shell().info("🎯 ARCHER SUPREME - Automated Warning Elimination")
    Mix.shell().info("")
    Mix.shell().info("Priority: #{priority}")
    Mix.shell().info("Batch Size: #{batch_size}")
    Mix.shell().info("Dry Run: #{dry_run}")
    Mix.shell().info("")

    # Ensure output directory exists
    output_dir = Path.dirname(output_file)
    File.mkdir_p!(output_dir)

    # Load categorized warnings
    unless File.exists?(input_file) do
      Mix.shell().error("Error: Input file not found: #{input_file}")
      Mix.shell().error("Run 'mix archer.categorize' first")
      exit({:shutdown, 1})
    end

    categorized = File.read!(input_file) |> Jason.decode!()
    warnings = categorized["warnings"][priority] || []

    if Enum.empty?(warnings) do
      Mix.shell().info("No #{priority} warnings to eliminate")
      exit({:shutdown, 0})
    end

    # Apply limit if specified
    warnings_to_process =
      if limit do
        Enum.take(warnings, limit)
      else
        warnings
      end

    Mix.shell().info("Processing #{length(warnings_to_process)} warnings...")
    Mix.shell().info("")

    # Group warnings by file for efficient processing
    warnings_by_file = Enum.group_by(warnings_to_process, & &1["file"])

    # Process in batches
    batches = create_batches(warnings_by_file, batch_size)

    Mix.shell().info("Total batches: #{length(batches)}")
    Mix.shell().info("")

    # Execute batches
    results =
      if dry_run do
        execute_dry_run(batches)
      else
        execute_batches(batches)
      end

    # Generate output
    output = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      priority: priority,
      batch_size: batch_size,
      dry_run: dry_run,
      total_attempted: length(warnings_to_process),
      successful: count_successful(results),
      failed: count_failed(results),
      batches: results,
      metadata: %{
        eliminator_version: "1.0.0",
        platform: "Prismatic Platform"
      }
    }

    # Write log
    json = Jason.encode!(output, pretty: true)
    File.write!(output_file, json)

    # Print summary
    print_summary(results)

    Mix.shell().info("")
    Mix.shell().info("Output: #{output_file}")
    Mix.shell().info("")

    :ok
  end

  defp create_batches(warnings_by_file, batch_size) do
    # Flatten warnings back to list with file context
    all_warnings =
      Enum.flat_map(warnings_by_file, fn {file, warnings} ->
        Enum.map(warnings, &Map.put(&1, "file", file))
      end)

    # Split into batches
    all_warnings
    |> Enum.chunk_every(batch_size)
    |> Enum.with_index(1)
  end

  defp execute_dry_run(batches) do
    Mix.shell().info("🔍 DRY RUN - No changes will be applied")
    Mix.shell().info("")

    Enum.map(batches, fn {warnings, batch_num} ->
      Mix.shell().info("Batch #{batch_num}:")

      warning_reports =
        Enum.map(warnings, fn warning ->
          report = generate_fix_report(warning)
          Mix.shell().info("  - #{report.action} (#{report.file})")
          report
        end)

      %{
        batch_id: batch_num,
        warnings: length(warnings),
        status: "dry_run",
        actions: warning_reports
      }
    end)
  end

  defp execute_batches(batches) do
    Enum.map(batches, fn {warnings, batch_num} ->
      Mix.shell().info("Executing Batch #{batch_num}/#{length(batches)}...")

      execute_batch(batch_num, warnings)
    end)
  end

  defp execute_batch(batch_num, warnings) do
    batch_id = "batch_#{batch_num}_#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}"

    # Create safety checkpoint
    case Archer.Safety.create_checkpoint(batch_id) do
      {:ok, checkpoint} ->
        # Process warnings
        results = process_warnings(checkpoint, warnings)

        # Verify and commit
        case Archer.Safety.commit_checkpoint(checkpoint, "Eliminated #{length(warnings)} warnings") do
          :ok ->
            Mix.shell().info("✅ Batch #{batch_num} complete (#{length(warnings)} warnings)")

            %{
              batch_id: batch_id,
              status: "success",
              warnings: length(warnings),
              results: results
            }

          {:error, reason} ->
            Mix.shell().error("❌ Batch #{batch_num} validation failed: #{reason}")
            Archer.Safety.rollback(checkpoint)

            %{
              batch_id: batch_id,
              status: "rollback",
              warnings: length(warnings),
              error: reason,
              results: results
            }
        end

      {:error, reason} ->
        Mix.shell().error("❌ Failed to create checkpoint: #{reason}")

        %{
          batch_id: batch_id,
          status: "failed",
          warnings: length(warnings),
          error: reason
        }
    end
  end

  defp process_warnings(checkpoint, warnings) do
    Enum.reduce(warnings, {checkpoint, []}, fn warning, {current_checkpoint, results} ->
      result = apply_fix(current_checkpoint, warning)

      case result do
        {:ok, updated_checkpoint, fix_result} ->
          {updated_checkpoint, [fix_result | results]}

        {:error, reason} ->
          {current_checkpoint, [%{status: "failed", warning: warning, error: reason} | results]}
      end
    end)
    |> elem(1)
    |> Enum.reverse()
  end

  defp apply_fix(checkpoint, warning) do
    file = warning["file"]
    type = warning["type"]

    # Read current file content
    source_code = File.read!(file)

    # Apply pattern-specific fix
    case apply_pattern(type, source_code, warning) do
      {:ok, fixed_code} ->
        # Apply change through safety mechanism
        case Archer.Safety.apply_change(checkpoint, file, fixed_code) do
          {:ok, updated_checkpoint} ->
            {:ok, updated_checkpoint, %{status: "success", warning: warning, file: file}}

          {:error, reason} ->
            {:error, "Compilation failed: #{reason}"}
        end

      {:error, reason} ->
        {:error, "Pattern fix failed: #{reason}"}
    end
  end

  defp apply_pattern("unused_alias", source_code, warning) do
    Archer.Patterns.UnusedAlias.fix(source_code, warning)
  end

  defp apply_pattern("unused_variable", source_code, warning) do
    Archer.Patterns.UnusedVariable.fix(source_code, warning)
  end

  defp apply_pattern(type, _source_code, _warning) do
    {:error, "No pattern implemented for type: #{type}"}
  end

  defp generate_fix_report(warning) do
    type = warning["type"]
    file = warning["file"]

    case type do
      "unused_alias" -> Map.put(Archer.Patterns.UnusedAlias.fix_report(warning), :file, file)
      "unused_variable" -> Map.put(Archer.Patterns.UnusedVariable.fix_report(warning), :file, file)
      _ -> %{type: type, file: file, action: "No pattern available"}
    end
  end

  defp count_successful(results) do
    Enum.count(results, &(Map.get(&1, :status) == "success"))
  end

  defp count_failed(results) do
    Enum.count(results, &(Map.get(&1, :status) in ["failed", "rollback"]))
  end

  defp print_summary(results) do
    successful = count_successful(results)
    failed = count_failed(results)
    total = length(results)

    Mix.shell().info("")
    Mix.shell().info("📊 Elimination Summary:")
    Mix.shell().info("")
    Mix.shell().info("  Total Batches: #{total}")
    Mix.shell().info("  Successful: #{successful}")
    Mix.shell().info("  Failed: #{failed}")

    if successful > 0 do
      success_rate = Float.round(successful / total * 100, 1)
      Mix.shell().info("  Success Rate: #{success_rate}%")
    end
  end
end
