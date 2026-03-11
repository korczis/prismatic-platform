defmodule Mix.Tasks.Kuzudb.Seed.Validate do
  @moduledoc """
  Validate seed datasets without loading into KuzuDB.

  ## Usage

      mix kuzudb.seed.validate [options]

  ## Options

    * `--dataset` - Dataset to validate (default: czech)
    * `--version` - Dataset version (default: v1)
    * `--verbose` - Show detailed validation output

  ## Examples

      # Validate Czech v1 dataset
      mix kuzudb.seed.validate

      # Validate with verbose output
      mix kuzudb.seed.validate --verbose

  This task performs comprehensive validation:
  - Manifest integrity (checksums, counts)
  - JSONL parsing and field validation
  - Cross-reference validation (edges → entities)
  - Schema compatibility check

  No database connection or writes are performed.
  """

  use Mix.Task

  @shortdoc "Validate seed datasets without loading"

  @switches [
    dataset: :string,
    version: :string,
    verbose: :boolean
  ]

  @aliases [
    d: :dataset,
    v: :version,
    V: :verbose
  ]

  @impl Mix.Task
  def run(args) do
    {opts, [], []} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    dataset = parse_dataset(opts[:dataset] || "czech")
    version = parse_version(opts[:version] || "v1")
    verbose = Map.get(opts, :verbose, false)

    display_validation_header(dataset, version)

    start_time = System.monotonic_time(:millisecond)

    result = PrismaticStorageKuzudb.Seeds.validate(
      dataset: dataset,
      version: version
    )

    duration_ms = System.monotonic_time(:millisecond) - start_time

    display_validation_results(result, duration_ms, verbose)
  end

  defp display_validation_header(dataset, version) do
    Mix.shell().info("""
    #{IO.ANSI.cyan()}============================================================#{IO.ANSI.reset()}
    #{IO.ANSI.bright()}SEED DATASET VALIDATION#{IO.ANSI.reset()}
    #{IO.ANSI.cyan()}============================================================#{IO.ANSI.reset()}

    #{IO.ANSI.bright()}Dataset:#{IO.ANSI.reset()} #{dataset} #{version}
    #{IO.ANSI.bright()}Mode:#{IO.ANSI.reset()}    🔍 Pre-flight validation (no database access)
    """)
  end

  defp display_validation_results({:ok, result}, duration_ms, verbose) do
    total_records = result.valid + result.invalid
    success_rate = if total_records > 0, do: Float.round(result.valid / total_records * 100, 1), else: 0.0

    status_color = if result.invalid == 0, do: IO.ANSI.green(), else: IO.ANSI.yellow()
    status_icon = if result.invalid == 0, do: "✅", else: "⚠️"

    Mix.shell().info("""

    #{status_color}#{status_icon} VALIDATION COMPLETED#{IO.ANSI.reset()}
    #{IO.ANSI.cyan()}============================================================#{IO.ANSI.reset()}

    #{IO.ANSI.bright()}Results:#{IO.ANSI.reset()}
      Total records: #{total_records}
      Valid: #{result.valid} (#{success_rate}%)
      Invalid: #{result.invalid}
      Duration: #{format_duration(duration_ms)}
    """)

    if result.invalid > 0 do
      Mix.shell().info("\n#{IO.ANSI.yellow()}⚠️  VALIDATION ISSUES:#{IO.ANSI.reset()}")

      if verbose do
        # Show all errors in verbose mode
        result.errors
        |> Enum.each(fn error ->
          Mix.shell().info("  #{format_validation_error(error)}")
        end)
      else
        # Show summary and first few errors
        error_types = result.errors
          |> Enum.group_by(& &1.error_type)
          |> Enum.map(fn {type, errors} -> "#{type}: #{length(errors)}" end)
          |> Enum.join(", ")

        Mix.shell().info("  Error breakdown: #{error_types}")

        result.errors
        |> Enum.take(3)
        |> Enum.each(fn error ->
          Mix.shell().info("  #{format_validation_error(error)}")
        end)

        if length(result.errors) > 3 do
          Mix.shell().info("  ... and #{length(result.errors) - 3} more errors")
          Mix.shell().info("  Run with --verbose to see all validation errors")
        end
      end

      Mix.shell().info("""

      #{IO.ANSI.bright()}Recommendation:#{IO.ANSI.reset()}
        Fix validation errors before loading with 'mix kuzudb.seed'
      """)
    else
      Mix.shell().info("""

      #{IO.ANSI.green()}🎉 All validations passed!#{IO.ANSI.reset()}
      Dataset is ready for loading with 'mix kuzudb.seed'
      """)
    end
  end

  defp display_validation_results({:error, reason}, duration_ms, _verbose) do
    Mix.shell().error("""

    #{IO.ANSI.red()}❌ VALIDATION FAILED#{IO.ANSI.reset()}
    #{IO.ANSI.cyan()}============================================================#{IO.ANSI.reset()}

    #{IO.ANSI.bright()}Error:#{IO.ANSI.reset()} #{format_error(reason)}
    #{IO.ANSI.bright()}Duration:#{IO.ANSI.reset()} #{format_duration(duration_ms)}

    #{IO.ANSI.bright()}Common issues:#{IO.ANSI.reset()}
      • Missing manifest.json file
      • Corrupted JSONL files
      • Checksum mismatches
      • Missing required data files
    """)

    System.halt(1)
  end

  defp format_validation_error(error) do
    case error do
      %{line: line, file: file, error_type: type, message: message} ->
        "#{file}:#{line} [#{type}] #{message}"

      %{error_type: type, message: message} ->
        "[#{type}] #{message}"

      other ->
        inspect(other)
    end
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
