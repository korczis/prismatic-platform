defmodule Mix.Tasks.Docs.Stats do
  @moduledoc """
  Shows documentation coverage statistics.

  This task provides comprehensive statistics about documentation coverage
  across all umbrella applications, including coverage percentages, quality
  metrics, and detailed breakdowns by category.

  ## Usage

      # Show summary statistics
      mix docs.stats

      # Show detailed statistics
      mix docs.stats --verbose

      # Output as JSON
      mix docs.stats --format json

      # Show missing files only
      mix docs.stats --missing

  ## Options

    * `--verbose` - Show detailed statistics including per-app quality scores
    * `--format` - Output format: text, json (default: text)
    * `--missing` - Only show apps with missing documentation
    * `--quality-dna` - Output in Quality DNA format for tracking

  ## Statistics Provided

  - Total app count and compliance percentages
  - README.md and CLAUDE.md coverage
  - Category breakdown (storage, osint, web, etc.)
  - Quality metrics (content length, sections)
  - Missing files list

  ## Integration

  Statistics can be exported in Quality DNA format for integration with
  the platform's quality tracking system.
  """

  use Mix.Task

  @shortdoc "Shows documentation coverage statistics"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          verbose: :boolean,
          format: :string,
          missing: :boolean,
          quality_dna: :boolean
        ],
        aliases: [v: :verbose, f: :format, m: :missing, q: :quality_dna]
      )

    verbose = Keyword.get(opts, :verbose, false)
    format = Keyword.get(opts, :format, "text")
    missing_only = Keyword.get(opts, :missing, false)
    quality_dna = Keyword.get(opts, :quality_dna, false)

    # Get statistics
    {:ok, stats} = PrismaticTooling.Docs.coverage_stats()

    cond do
      quality_dna ->
        output_quality_dna()

      format == "json" ->
        output_json(stats)

      missing_only ->
        output_missing(stats)

      true ->
        output_text(stats, verbose)
    end
  end

  defp output_text(stats, verbose) do
    Mix.shell().info("")
    Mix.shell().info("=================================================================")
    Mix.shell().info("PRISMATIC DOCUMENTATION COVERAGE STATISTICS")
    Mix.shell().info("=================================================================")
    Mix.shell().info("")

    # Overall coverage
    Mix.shell().info("Overall Coverage:")
    Mix.shell().info("")

    coverage_bar = generate_bar(stats.coverage_percentage, 50)
    Mix.shell().info("  Total: #{coverage_bar} #{Float.round(stats.coverage_percentage, 1)}%")
    Mix.shell().info("")

    Mix.shell().info("  Total Applications:  #{stats.total_apps}")
    Mix.shell().info("  Fully Compliant:     #{stats.apps_compliant}")
    Mix.shell().info("  Partial Coverage:    #{stats.apps_partial}")
    Mix.shell().info("  Missing All Docs:    #{stats.apps_missing}")
    Mix.shell().info("")

    # File-specific coverage
    Mix.shell().info("File Coverage:")
    Mix.shell().info("")

    readme_bar = generate_bar(stats.readme_coverage, 30)
    claude_bar = generate_bar(stats.claude_coverage, 30)

    Mix.shell().info("  README.md:  #{readme_bar} #{Float.round(stats.readme_coverage, 1)}%")
    Mix.shell().info("  CLAUDE.md:  #{claude_bar} #{Float.round(stats.claude_coverage, 1)}%")
    Mix.shell().info("")

    # Quality metrics
    Mix.shell().info("Quality Metrics:")
    Mix.shell().info("")
    Mix.shell().info("  Average Quality Score:  #{Float.round(stats.quality_metrics.avg_quality_score, 1)}/100")
    Mix.shell().info("  Average Content Length: #{stats.quality_metrics.avg_content_length} bytes")
    Mix.shell().info("  Average Sections:       #{stats.quality_metrics.avg_sections}")
    Mix.shell().info("  Quality Range:          #{stats.quality_metrics.min_quality_score} - #{stats.quality_metrics.max_quality_score}")
    Mix.shell().info("")

    # Category breakdown
    if verbose and map_size(stats.by_category) > 0 do
      Mix.shell().info("Coverage by Category:")
      Mix.shell().info("")

      for {category, cat_stats} <- Enum.sort_by(stats.by_category, fn {_, s} -> -s.coverage_percentage end) do
        bar = generate_bar(cat_stats.coverage_percentage, 20)
        Mix.shell().info("  #{pad_right(to_string(category), 12)} #{bar} #{cat_stats.compliant}/#{cat_stats.total} (#{Float.round(cat_stats.coverage_percentage, 1)}%)")
      end

      Mix.shell().info("")
    end

    # Missing files
    if length(stats.missing_files) > 0 do
      Mix.shell().info("Missing Documentation:")
      Mix.shell().info("")

      for missing <- Enum.take(stats.missing_files, if(verbose, do: 100, else: 10)) do
        files = Enum.join(missing.files, ", ")
        Mix.shell().info("  #{missing.app}: #{files}")
      end

      remaining = length(stats.missing_files) - 10
      if remaining > 0 and not verbose do
        Mix.shell().info("  ... and #{remaining} more (use --verbose to see all)")
      end

      Mix.shell().info("")
    end

    # Recommendations
    if stats.coverage_percentage < 100.0 do
      Mix.shell().info("Recommendations:")
      Mix.shell().info("")
      Mix.shell().info("  Run 'mix docs.generate' to create missing documentation")
      Mix.shell().info("  Run 'mix docs.validate' to check existing documentation")
      Mix.shell().info("")
    end

    Mix.shell().info("=================================================================")
    Mix.shell().info("Last checked: #{stats.timestamp}")
    Mix.shell().info("=================================================================")
    Mix.shell().info("")
  end

  defp output_json(stats) do
    json = Jason.encode!(stats, pretty: true)
    Mix.shell().info(json)
  end

  defp output_missing(stats) do
    Mix.shell().info("")
    Mix.shell().info("Applications with Missing Documentation:")
    Mix.shell().info("")

    if length(stats.missing_files) == 0 do
      Mix.shell().info("  All applications have complete documentation!")
    else
      for missing <- stats.missing_files do
        files = Enum.join(missing.files, ", ")
        Mix.shell().info("  #{missing.app}: #{files}")
      end
    end

    Mix.shell().info("")
    Mix.shell().info("Total: #{length(stats.missing_files)} apps with missing documentation")
    Mix.shell().info("")
  end

  defp output_quality_dna do
    data = PrismaticTooling.Docs.Stats.for_quality_dna()
    json = Jason.encode!(data, pretty: true)
    Mix.shell().info(json)
  end

  defp generate_bar(percentage, width) do
    filled = round(percentage / 100 * width)
    empty = width - filled

    filled_str = String.duplicate("#", filled)
    empty_str = String.duplicate("-", empty)

    "[#{filled_str}#{empty_str}]"
  end

  defp pad_right(str, length) do
    padding = max(0, length - String.length(str))
    str <> String.duplicate(" ", padding)
  end
end
