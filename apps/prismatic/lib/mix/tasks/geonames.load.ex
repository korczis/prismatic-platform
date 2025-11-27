defmodule Mix.Tasks.GeoNames.Load do
  @moduledoc """
  Load NGA GeoNames data from file.

  ## Usage

      mix geonames.load [FILE] [OPTIONS]

  ## Arguments

  - `FILE` - Path to NGA GeoNames data file (required)

  ## Options

  - `--batch-size` - Records per batch (default: 5000)
  - `--parallel` - Enable parallel processing (default: true)
  - `--stages` - Number of parallel stages (default: CPU cores)
  - `--skip-validation` - Skip validation for speed (default: false)
  - `--data-source` - Data source identifier (default: nga_geonames)

  ## Examples

      # Load cities15000 dataset
      mix geonames.load data/geonames/cities15000.txt

      # Load full dataset with parallel processing
      mix geonames.load data/geonames/allCountries.txt --batch-size 10000 --stages 16

      # Fast load without validation (use with caution)
      mix geonames.load data/geonames/cities15000.txt --skip-validation

  ## Performance Tips

  - Use larger batch sizes (10000+) for maximum throughput
  - Enable parallel processing for multi-core systems
  - Skip validation only for trusted data sources
  - Monitor memory usage with large files

  ## File Formats

  Supports NGA GeoNames TSV format:
  - allCountries.txt (~12M features, 1.5 GB)
  - cities15000.txt (~25K cities, 5 MB) - Recommended for testing
  - cities5000.txt (~50K cities, 10 MB)
  - cities1000.txt (~150K cities, 30 MB)

  Download from: http://download.geonames.org/export/dump/
  """

  use Mix.Task
  require Logger

  @shortdoc "Load NGA GeoNames data from file"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    # Start applications
    Mix.Task.run("app.start")

    {opts, args, _} =
      OptionParser.parse(args,
        strict: [
          batch_size: :integer,
          parallel: :boolean,
          stages: :integer,
          skip_validation: :boolean,
          data_source: :string
        ]
      )

    case args do
      [] ->
        Mix.shell().error("Error: File path required")
        Mix.shell().info("Usage: mix geonames.load FILE [OPTIONS]")
        Mix.shell().info("Run 'mix help geonames.load' for more information")
        exit({:shutdown, 1})

      [file_path | _] ->
        load_file(file_path, opts)
    end
  end

  defp load_file(file_path, opts) do
    unless File.exists?(file_path) do
      Mix.shell().error("Error: File not found: #{file_path}")
      exit({:shutdown, 1})
    end

    # Parse options
    batch_size = Keyword.get(opts, :batch_size, 5_000)
    parallel = Keyword.get(opts, :parallel, true)
    stages = Keyword.get(opts, :stages, System.schedulers_online())
    skip_validation = Keyword.get(opts, :skip_validation, false)

    # Memory Safety: Whitelist of valid data sources to prevent unbounded atom creation
    data_source =
      case Keyword.get(opts, :data_source, "nga_geonames") do
        "nga_geonames" ->
          :nga_geonames

        "geonames_org" ->
          :geonames_org

        "openstreetmap" ->
          :openstreetmap

        other ->
          Mix.shell().error(
            "Invalid data source: #{other}. Valid: nga_geonames, geonames_org, openstreetmap"
          )

          :nga_geonames
      end

    # Display configuration
    Mix.shell().info("=== NGA GeoNames Data Loader ===")
    Mix.shell().info("")
    Mix.shell().info("File: #{file_path}")
    Mix.shell().info("Batch size: #{batch_size}")
    Mix.shell().info("Parallel: #{parallel}")
    Mix.shell().info("Stages: #{stages}")
    Mix.shell().info("Skip validation: #{skip_validation}")
    Mix.shell().info("Data source: #{data_source}")
    Mix.shell().info("")

    # Confirm if file is large
    file_size = File.stat!(file_path).size
    file_size_mb = Float.round(file_size / 1_024 / 1_024, 2)

    if file_size_mb > 100 do
      Mix.shell().info("Warning: Large file detected (#{file_size_mb} MB)")

      unless Mix.shell().yes?("This may take 10+ minutes. Continue?") do
        Mix.shell().info("Load cancelled")
        exit({:shutdown, 0})
      end
    end

    # Start load
    Mix.shell().info("Starting load...")
    Mix.shell().info("")

    progress_callback = fn progress ->
      percentage =
        if progress.total > 0 do
          Float.round(progress.loaded / progress.total * 100, 2)
        else
          0
        end

      Mix.shell().info(
        "\r[Progress] #{progress.loaded}/#{progress.total} (#{percentage}%) - " <>
          "Loaded: #{progress.loaded}, Failed: #{progress.failed}"
      )
    end

    case Prismatic.NGAGeonamesLoader.load_file(file_path,
           batch_size: batch_size,
           parallel: parallel,
           stages: stages,
           skip_validation: skip_validation,
           data_source: data_source,
           progress_callback: progress_callback
         ) do
      {:ok, result} ->
        Mix.shell().info("")
        Mix.shell().info("=== Load Complete ===")
        Mix.shell().info("Loaded: #{result.loaded}")
        Mix.shell().info("Failed: #{result.failed}")
        Mix.shell().info("Duration: #{format_duration(result.duration_ms)}")
        Mix.shell().info("Throughput: #{result.throughput_per_sec} records/second")

        if result.failed > 0 do
          Mix.shell().info("")
          Mix.shell().info("Warning: #{result.failed} records failed to load")
          Mix.shell().info("Check logs for details")
        end

      {:error, reason} ->
        Mix.shell().error("Error: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp format_duration(ms) when ms < 1_000, do: "#{ms} ms"
  defp format_duration(ms) when ms < 60_000, do: "#{Float.round(ms / 1_000, 2)} seconds"
  defp format_duration(ms), do: "#{Float.round(ms / 60_000, 2)} minutes"
end
