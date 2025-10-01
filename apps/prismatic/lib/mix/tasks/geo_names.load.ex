defmodule Mix.Tasks.GeoNames.Load do
  @moduledoc """
  Load NGA GeoNames data from file into the database.

  ## Usage

      # Load with defaults
      mix geo_names.load /path/to/allCountries.txt

      # With options
      mix geo_names.load /path/to/allCountries.txt --batch-size 5000 --stages 8

      # Resume from specific record
      mix geo_names.load /path/to/allCountries.txt --resume-from 1000000

      # Skip existing records
      mix geo_names.load /path/to/allCountries.txt --skip-existing

  ## Options

    * `--batch-size` - Number of records per batch (default: 1000)
    * `--stages` - Parallel processing stages (default: CPU cores)
    * `--skip-existing` - Skip records that already exist (default: true)
    * `--validate` - Validate data before insertion (default: true)
    * `--resume-from` - Resume from record number (default: 0)
    * `--verbose` - Show detailed progress (default: false)

  ## Examples

      # Load full GeoNames dataset
      mix geo_names.load ~/Downloads/allCountries.txt

      # Load country-specific data
      mix geo_names.load ~/Downloads/CZ.txt --batch-size 2000

      # Resume interrupted load
      mix geo_names.load ~/Downloads/allCountries.txt --resume-from 2500000
  """

  use Mix.Task
  require Logger

  @shortdoc "Load NGA GeoNames data from file"

  @impl Mix.Task
  def run(args) do
    # Parse arguments
    {opts, [file_path | _], _} =
      OptionParser.parse(args,
        strict: [
          batch_size: :integer,
          stages: :integer,
          skip_existing: :boolean,
          validate: :boolean,
          resume_from: :integer,
          verbose: :boolean
        ]
      )

    # Ensure application is started
    Mix.Task.run("app.start")

    # Validate file exists
    unless File.exists?(file_path) do
      Mix.raise("File not found: #{file_path}")
    end

    Mix.shell().info("Loading GeoNames data from: #{file_path}")

    # Prepare options
    load_opts = [
      batch_size: opts[:batch_size] || 1000,
      parallel_stages: opts[:stages] || System.schedulers_online(),
      skip_existing: Keyword.get(opts, :skip_existing, true),
      validate: Keyword.get(opts, :validate, true),
      resume_from: opts[:resume_from] || 0,
      on_progress:
        if opts[:verbose] do
          &progress_callback/1
        else
          &summary_callback/1
        end
    ]

    Mix.shell().info("Options: #{inspect(load_opts)}")

    # Start load
    start_time = System.monotonic_time()

    case Prismatic.GeoNames.Loader.load_file(file_path, load_opts) do
      {:ok, stats} ->
        duration_sec = System.convert_time_unit(
          System.monotonic_time() - start_time,
          :native,
          :second
        )

        Mix.shell().info("\nLoad completed successfully!")
        display_stats(stats, duration_sec)

      {:error, reason} ->
        Mix.raise("Load failed: #{inspect(reason)}")
    end
  end

  defp progress_callback(stats) do
    progress_pct =
      if stats[:total] && stats[:total] > 0 do
        Float.round(stats.inserted / stats.total * 100, 2)
      else
        0.0
      end

    Mix.shell().info(
      "\rProcessed: #{stats.inserted} | Skipped: #{stats.skipped} | " <>
        "Errors: #{stats.errors} | Progress: #{progress_pct}%"
    )
  end

  defp summary_callback(stats) do
    # Only print every 10th batch or on errors
    if rem(stats.inserted, 10000) == 0 or stats.errors > 0 do
      Mix.shell().info("Progress: #{stats.inserted} records inserted")
    end
  end

  defp display_stats(stats, duration_sec) do
    Mix.shell().info("""

    Statistics:
    -----------
    Total Records:    #{format_number(stats.total)}
    Inserted:         #{format_number(stats.inserted)}
    Updated:          #{format_number(stats.updated)}
    Skipped:          #{format_number(stats.skipped)}
    Errors:           #{format_number(stats.errors)}

    Performance:
    -----------
    Duration:         #{duration_sec} seconds
    Records/sec:      #{format_number(div(stats.total, max(duration_sec, 1)))}

    """)

    if stats.errors > 0 and length(stats.error_details) > 0 do
      Mix.shell().info("Error samples:")

      Enum.take(stats.error_details, 5)
      |> Enum.each(fn error ->
        Mix.shell().info("  - #{inspect(error)}")
      end)
    end
  end

  defp format_number(num) when is_integer(num) do
    num
    |> Integer.to_string()
    |> String.replace(~r/(\d)(?=(\d{3})+(?!\d))/, "\\1,")
  end

  defp format_number(_), do: "N/A"
end
