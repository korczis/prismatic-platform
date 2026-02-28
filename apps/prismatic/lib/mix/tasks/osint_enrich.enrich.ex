defmodule Mix.Tasks.OsintEnrich.Enrich do
  use Mix.Task

  @shortdoc "Enriches OSINT sources using Claude API"

  @moduledoc """
  Enriches OSINT source files using Claude API with multi-agent system.

  ## Usage

      mix osint_enrich.enrich                      # Enrich all incomplete sources
      mix osint_enrich.enrich --resume             # Resume from checkpoint
      mix osint_enrich.enrich --country CZ         # Enrich specific country
      mix osint_enrich.enrich --quality stub       # Enrich only stub files
      mix osint_enrich.enrich --dry-run            # Preview without enriching
      mix osint_enrich.enrich --batch-size 10      # Custom batch size

  ## Options

      --resume              Resume from last checkpoint
      --country CODE        Filter by country code (CZ, US, etc.)
      --quality LEVEL       Filter by quality (stub, incomplete, complete)
      --batch-size N        Process N files per batch (default: 5)
      --dry-run             Show what would be enriched without doing it
      --no-checkpoint       Don't save checkpoints
  """

  alias Prismatic.OSINT.Enrichment.Orchestrator

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          resume: :boolean,
          country: :string,
          quality: :string,
          batch_size: :integer,
          dry_run: :boolean,
          no_checkpoint: :boolean
        ],
        aliases: [
          r: :resume,
          c: :country,
          q: :quality,
          b: :batch_size,
          d: :dry_run
        ]
      )

    resume = Keyword.get(opts, :resume, false)
    country = Keyword.get(opts, :country)
    quality = Keyword.get(opts, :quality)
    batch_size = Keyword.get(opts, :batch_size, 5)
    dry_run = Keyword.get(opts, :dry_run, false)

    Mix.shell().info("""
    ╔════════════════════════════════════════════════════════════════╗
    ║           OSINT Source Enrichment Operation                    ║
    ╚════════════════════════════════════════════════════════════════╝

    Configuration:
      Batch Size:       #{batch_size}
      Resume:           #{resume}
      Country Filter:   #{country || "None"}
      Quality Filter:   #{quality || "None"}
      Dry Run:          #{dry_run}
    """)

    # Check API key
    unless System.get_env("ANTHROPIC_API_KEY") do
      Mix.shell().error("""
      ❌ ERROR: ANTHROPIC_API_KEY environment variable not set

      Please set your API key:
        export ANTHROPIC_API_KEY=your_api_key_here
      """)

      System.halt(1)
    end

    enrichment_opts = [
      batch_size: batch_size,
      resume: resume,
      dry_run: dry_run
    ]

    enrichment_opts =
      if quality do
        Keyword.put(enrichment_opts, :filter_quality, String.to_existing_atom(quality))
      else
        enrichment_opts
      end

    # Execute enrichment
    result =
      cond do
        country -> Orchestrator.enrich_country(country, enrichment_opts)
        resume -> Orchestrator.resume()
        true -> Orchestrator.enrich_all(enrichment_opts)
      end

    case result do
      {:ok, stats} ->
        display_results(stats, dry_run)

      {:error, reason} ->
        Mix.shell().error("❌ Enrichment failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp display_results(%{dry_run: true, files: files, count: count}, true) do
    Mix.shell().info("""

    ═══ DRY RUN RESULTS ═══

    Files to enrich: #{count}

    First 10 files:
    #{files |> Enum.take(10) |> Enum.map_join("\n", &"  • #{&1.relative_path}")}

    Run without --dry-run to execute enrichment.
    """)
  end

  defp display_results(stats, false) do
    success_rate =
      if stats.processed > 0 do
        Float.round(stats.enriched / stats.processed * 100, 1)
      else
        0.0
      end

    Mix.shell().info("""

    ╔════════════════════════════════════════════════════════════════╗
    ║                  Enrichment Complete!                          ║
    ╚════════════════════════════════════════════════════════════════╝

    Summary:
      Total Files:      #{stats.total_files}
      Processed:        #{stats.processed}
      ✓ Enriched:       #{stats.enriched}
      ✗ Failed:         #{stats.failed}
      ⊘ Skipped:        #{stats.skipped || 0}

    Success Rate:       #{success_rate}%

    #{if stats.failed > 0 do
      """
      Failed Files: #{length(stats.failed_files)}
      #{stats.failed_files |> Enum.take(5) |> Enum.map_join("\n", fn f -> "  • #{f.file}: #{f.error}" end)}
      #{if length(stats.failed_files) > 5, do: "  ... and #{length(stats.failed_files) - 5} more", else: ""}
      """
    else
      ""
    end}

    Run 'mix osint_enrich.validate' to check enrichment quality.
    """)
  end
end
