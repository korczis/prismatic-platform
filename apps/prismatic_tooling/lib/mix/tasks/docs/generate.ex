defmodule Mix.Tasks.Docs.Generate do
  @moduledoc """
  Generates missing documentation from templates.

  This task creates README.md and CLAUDE.md files for applications that are
  missing them, using intelligent templates based on app analysis.

  ## Usage

      # Preview what would be generated (dry run)
      mix docs.generate --dry-run

      # Generate missing documentation
      mix docs.generate

      # Generate for specific apps
      mix docs.generate --apps prismatic_core,prismatic_web

      # Regenerate all (overwrite existing)
      mix docs.generate --overwrite

  ## Options

    * `--apps` - Comma-separated list of apps to generate for (default: all missing)
    * `--dry-run` - Preview what would be generated without creating files
    * `--overwrite` - Replace existing files (use with caution)
    * `--verbose` - Show detailed output

  ## Templates

  The generator analyzes each application to create context-aware templates:

  - Extracts module names and public functions
  - Determines app category (storage, osint, web, etc.)
  - Identifies umbrella dependencies
  - Generates appropriate usage examples

  ## Integration

  This task works with 'mix docs.validate' to ensure complete documentation
  coverage across all umbrella applications.
  """

  use Mix.Task

  @shortdoc "Generates missing documentation from templates"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          apps: :string,
          dry_run: :boolean,
          overwrite: :boolean,
          verbose: :boolean
        ],
        aliases: [a: :apps, d: :dry_run, o: :overwrite, v: :verbose]
      )

    # Parse options
    apps =
      case Keyword.get(opts, :apps) do
        nil -> nil
        apps_str -> String.split(apps_str, ",") |> Enum.map(&String.trim/1)
      end

    dry_run = Keyword.get(opts, :dry_run, false)
    overwrite = Keyword.get(opts, :overwrite, false)
    verbose = Keyword.get(opts, :verbose, false)

    # Print header
    Mix.shell().info("")
    Mix.shell().info("=================================================================")
    Mix.shell().info("PRISMATIC DOCUMENTATION GENERATOR")
    Mix.shell().info("=================================================================")
    Mix.shell().info("")

    if dry_run do
      Mix.shell().info("Mode: DRY RUN (no files will be created)")
      Mix.shell().info("")
    end

    if overwrite do
      Mix.shell().info("WARNING: Overwrite mode enabled - existing files will be replaced")
      Mix.shell().info("")
    end

    # Run generation
    generation_opts = [
      apps: apps,
      dry_run: dry_run,
      overwrite: overwrite
    ]

    {:ok, generated} = PrismaticTooling.Docs.generate_missing(generation_opts)

    # Output results
    if length(generated) > 0 do
      if dry_run do
        Mix.shell().info("Would generate #{length(generated)} files:")
      else
        Mix.shell().info("Generated #{length(generated)} files:")
      end

      Mix.shell().info("")

      for file <- generated do
        icon = if dry_run, do: "[PREVIEW]", else: "[CREATED]"
        Mix.shell().info("  #{icon} #{file}")
      end

      Mix.shell().info("")

      if not dry_run do
        Mix.shell().info("Run 'mix docs.validate' to verify generated documentation")
      end
    else
      Mix.shell().info("No files to generate - all documentation is present")
    end

    Mix.shell().info("")

    # Show coverage stats if verbose
    if verbose do
      {:ok, stats} = PrismaticTooling.Docs.coverage_stats()
      print_coverage_stats(stats)
    end
  end

  defp print_coverage_stats(stats) do
    Mix.shell().info("Coverage Statistics:")
    Mix.shell().info("  Total apps:     #{stats.total_apps}")
    Mix.shell().info("  Compliant:      #{stats.apps_compliant} (#{Float.round(stats.coverage_percentage, 1)}%)")
    Mix.shell().info("  Partial:        #{stats.apps_partial}")
    Mix.shell().info("  Missing:        #{stats.apps_missing}")
    Mix.shell().info("")
    Mix.shell().info("  README.md:      #{Float.round(stats.readme_coverage, 1)}%")
    Mix.shell().info("  CLAUDE.md:      #{Float.round(stats.claude_coverage, 1)}%")
    Mix.shell().info("")
  end
end
