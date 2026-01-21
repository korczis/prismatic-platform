defmodule Mix.Tasks.GoogleDorks.Load do
  @moduledoc """
  Mix task for loading Google Dorks from markdown files.

  This task loads the comprehensive 25,000+ Google Dorks database from
  hierarchically organized markdown files with YAML frontmatter.

  ## Usage

      # Load all dorks
      mix google_dorks.load

      # Force reload (clear existing and reload all)
      mix google_dorks.load --force

      # Load specific categories
      mix google_dorks.load --categories security,files,osint

      # Dry run (validate without importing)
      mix google_dorks.load --dry-run

      # Load with custom batch size
      mix google_dorks.load --batch-size 50

      # Disable validation (faster but riskier)
      mix google_dorks.load --no-validate

  ## Options

    * `--force` - Clear existing dorks before loading
    * `--categories` - Comma-separated list of categories to load
    * `--batch-size` - Number of dorks to process in each batch (default: 100)
    * `--dry-run` - Validate files without importing to database
    * `--no-validate` - Skip validation for faster loading
    * `--stats` - Show directory statistics without loading
    * `--verbose` - Show detailed progress information

  ## Examples

      # Production load
      mix google_dorks.load --force --batch-size 200

      # Development testing
      mix google_dorks.load --categories security --dry-run

      # Quick validation
      mix google_dorks.load --stats

  """

  use Mix.Task
  require Logger

  alias Prismatic.OSINT.GoogleDorksLoader

  @shortdoc "Load Google Dorks from markdown files"

  @switches [
    force: :boolean,
    categories: :string,
    batch_size: :integer,
    dry_run: :boolean,
    no_validate: :boolean,
    stats: :boolean,
    verbose: :boolean,
    help: :boolean
  ]

  @aliases [
    f: :force,
    c: :categories,
    b: :batch_size,
    d: :dry_run,
    s: :stats,
    v: :verbose,
    h: :help
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _args, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    if Map.get(opts, :help) do
      show_help()
    else
      # Start the repository
      Mix.Task.run("app.start")

      cond do
        Map.get(opts, :stats) ->
          show_directory_stats()

        true ->
          load_dorks(opts)
      end
    end
  end

  defp load_dorks(opts) do
    # Parse options
    force_reload = Map.get(opts, :force, false)
    categories = parse_categories(Map.get(opts, :categories))
    batch_size = Map.get(opts, :batch_size, 100)
    dry_run = Map.get(opts, :dry_run, false)
    validate = not Map.get(opts, :no_validate, false)
    verbose = Map.get(opts, :verbose, false)

    # Show configuration
    show_configuration(force_reload, categories, batch_size, dry_run, validate, verbose)

    # Confirm if force reload in production
    if force_reload and Mix.env() == :prod and not confirm_force_reload() do
      Mix.shell().info("Operation cancelled.")
    else
      # Validate directory structure first
      case GoogleDorksLoader.validate_dorks_directory() do
        {:ok, stats} ->
          if verbose do
            show_validation_stats(stats)
          end

          # Perform the load
          Mix.shell().info("Starting Google Dorks loading process...")

          load_opts = [
            force_reload: force_reload,
            categories: categories,
            batch_size: batch_size,
            dry_run: dry_run,
            validate: validate
          ]

          start_time = System.monotonic_time(:millisecond)

          case GoogleDorksLoader.load_all_dorks(load_opts) do
            {:ok, result} ->
              end_time = System.monotonic_time(:millisecond)
              duration = end_time - start_time

              show_success_results(result, duration, verbose)

            {:error, reason} ->
              Mix.shell().error("Loading failed: #{reason}")
              System.halt(1)
          end

        {:error, reason} ->
          Mix.shell().error("Directory validation failed: #{reason}")
      end
    end
  end

  defp parse_categories(nil), do: []

  defp parse_categories(categories_string) do
    categories_string
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp show_configuration(force_reload, categories, batch_size, dry_run, validate, verbose) do
    Mix.shell().info("\n=== Configuration ===")
    Mix.shell().info("Force reload: #{format_boolean(force_reload)}")
    Mix.shell().info("Categories: #{format_categories(categories)}")
    Mix.shell().info("Batch size: #{batch_size}")
    Mix.shell().info("Dry run: #{format_boolean(dry_run)}")
    Mix.shell().info("Validation: #{format_boolean(validate)}")
    Mix.shell().info("Verbose output: #{format_boolean(verbose)}")
    Mix.shell().info("")
  end

  defp show_directory_stats do
    Mix.shell().info("=== Google Dorks Directory Statistics ===\n")

    stats = GoogleDorksLoader.get_directory_stats()

    if stats.exists do
      Mix.shell().info("Directory: #{stats.base_path}")
      Mix.shell().info("Total files: #{stats.total_files}")
      Mix.shell().info("Categories: #{Enum.count(stats.categories)}")
      Mix.shell().info("")

      Mix.shell().info("Category breakdown:")

      Enum.each(stats.structure, fn {category, info} ->
        subcategory_count = map_size(info.subcategories)
        Mix.shell().info("  #{category}: #{info.files} files, #{subcategory_count} subcategories")

        if subcategory_count > 0 do
          Enum.each(info.subcategories, fn {subcat, subinfo} ->
            Mix.shell().info("    #{subcat}: #{subinfo.files} files")
          end)
        end
      end)

      Mix.shell().info("")
      Mix.shell().info("Recommended batch sizes:")
      Mix.shell().info("  Development: 50-100")
      Mix.shell().info("  Production: 200-500")
      Mix.shell().info("  Large scale: 1000+")
    else
      Mix.shell().error("Dorks directory not found!")
      Mix.shell().info("Expected location: #{GoogleDorksLoader.get_directory_stats().base_path}")
      Mix.shell().info("Please ensure the directory structure exists.")
    end
  end

  defp show_validation_stats(stats) do
    Mix.shell().info("=== Directory Validation ===")
    Mix.shell().info("Base path: #{stats.base_path}")
    Mix.shell().info("Total files: #{stats.total_files}")
    Mix.shell().info("Categories found: #{Enum.count(stats.categories)}")
    Mix.shell().info("")
  end

  defp show_success_results(result, duration_ms, verbose) do
    Mix.shell().info("\n=== Loading Results ===")
    Mix.shell().info("Duration: #{format_duration(duration_ms)}")
    Mix.shell().info("Files processed: #{result.processed_files}/#{result.total_files}")
    Mix.shell().info("Successful imports: #{result.successful_imports}")
    Mix.shell().info("Failed imports: #{result.failed_imports}")
    Mix.shell().info("Skipped files: #{result.skipped_files}")
    Mix.shell().info("Categories processed: #{Enum.count(result.categories_processed)}")

    if verbose and result.failed_imports > 0 do
      show_error_details(result.errors)
    end

    if result.failed_imports > 0 do
      Mix.shell().info("\nWarning: Some imports failed. Use --verbose for details.")
    end

    # Show performance stats
    if result.processed_files > 0 do
      avg_time_per_file = duration_ms / result.processed_files
      files_per_second = result.processed_files / (duration_ms / 1000)

      Mix.shell().info("\nPerformance:")
      Mix.shell().info("  Average time per file: #{Float.round(avg_time_per_file, 2)}ms")
      Mix.shell().info("  Files per second: #{Float.round(files_per_second, 2)}")
    end

    Mix.shell().info("\nLoad completed successfully! ✅")
  end

  defp show_error_details(errors) do
    Mix.shell().info("\n=== Error Details ===")

    errors
    # Limit to first 10 errors
    |> Enum.take(10)
    |> Enum.with_index(1)
    |> Enum.each(fn {error, index} ->
      Mix.shell().info("#{index}. #{error.file}")
      Mix.shell().info("   Type: #{error.type}")
      Mix.shell().info("   Reason: #{inspect(error.reason)}")
      Mix.shell().info("")
    end)

    error_count = Enum.count(errors)

    if error_count > 10 do
      Mix.shell().info("... and #{error_count - 10} more errors")
    end
  end

  defp confirm_force_reload do
    Mix.shell().yes?("This will DELETE all existing Google Dorks in production. Are you sure?")
  end

  defp format_boolean(true), do: "Yes"
  defp format_boolean(false), do: "No"

  defp format_categories([]), do: "All"
  defp format_categories(categories), do: Enum.join(categories, ", ")

  defp format_duration(milliseconds) do
    cond do
      milliseconds < 1000 ->
        "#{milliseconds}ms"

      milliseconds < 60_000 ->
        seconds = Float.round(milliseconds / 1000, 1)
        "#{seconds}s"

      true ->
        minutes = div(milliseconds, 60_000)
        seconds = div(rem(milliseconds, 60_000), 1000)
        "#{minutes}m #{seconds}s"
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end
end
