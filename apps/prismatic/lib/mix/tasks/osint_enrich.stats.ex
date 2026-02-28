defmodule Mix.Tasks.OsintEnrich.Stats do
  use Mix.Task

  @shortdoc "Shows enrichment statistics and progress"

  @moduledoc """
  Displays enrichment statistics and progress from checkpoint.

  ## Usage

      mix osint_enrich.stats
      mix osint_enrich.stats --detailed
      mix osint_enrich.stats --export stats.json
  """

  alias Prismatic.OSINT.Enrichment.Checkpoint

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _, _} =
      OptionParser.parse(args,
        switches: [detailed: :boolean, export: :string],
        aliases: [d: :detailed, e: :export]
      )

    detailed = Keyword.get(opts, :detailed, false)
    export_file = Keyword.get(opts, :export)

    case Checkpoint.load() do
      {:ok, checkpoint} ->
        stats = Checkpoint.get_stats(checkpoint)
        display_stats(checkpoint, stats, detailed)

        if export_file do
          export_stats(checkpoint, stats, export_file)
        end

      {:error, :not_found} ->
        Mix.shell().info("""
        No checkpoint found. Run enrichment first:
          mix osint_enrich.enrich
        """)

      {:error, reason} ->
        Mix.shell().error("Failed to load checkpoint: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp display_stats(checkpoint, stats, detailed) do
    Mix.shell().info("""
    ╔════════════════════════════════════════════════════════════════╗
    ║           OSINT Enrichment Statistics                          ║
    ╚════════════════════════════════════════════════════════════════╝

    Progress:           #{stats.progress_percent}%
    Files:              #{checkpoint.processed}/#{checkpoint.total_files}
    ✓ Enriched:         #{checkpoint.enriched}
    ✗ Failed:           #{checkpoint.failed}
    ⊘ Skipped:          #{checkpoint.skipped}

    Time:
      Started:          #{checkpoint.started_at}
      Elapsed:          #{stats.elapsed_time_human}
      Est. Remaining:   #{format_duration(stats.estimated_remaining_seconds)}
      Processing Rate:  #{stats.files_per_minute} files/min

    Success Rate:       #{stats.success_rate}%

    API Usage:
      Total Tokens:     #{stats.total_tokens}
      Estimated Cost:   $#{Float.round(stats.estimated_cost, 2)}
    """)

    if detailed do
      display_detailed_stats(checkpoint)
    end
  end

  defp display_detailed_stats(checkpoint) do
    Mix.shell().info("""

    ═══ DETAILED STATISTICS ═══

    Recent Processed Files (last 10):
    #{checkpoint.processed_files |> Enum.take(10) |> Enum.map_join("\n", &"  • #{&1}")}

    #{if checkpoint.failed > 0 do
      """
      Failed Files:
      #{checkpoint.failed_files |> Enum.take(10) |> Enum.map_join("\n", fn f -> "  • #{f.file}: #{f.error}" end)}
      """
    else
      ""
    end}
    """)
  end

  defp export_stats(checkpoint, stats, file_path) do
    data = %{
      checkpoint: checkpoint,
      stats: stats,
      exported_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    case Jason.encode(data, pretty: true) do
      {:ok, json} ->
        File.write!(file_path, json)
        Mix.shell().info("\n✓ Statistics exported to: #{file_path}")

      {:error, reason} ->
        Mix.shell().error("Failed to export statistics: #{inspect(reason)}")
    end
  end

  defp format_duration(seconds) when seconds < 60, do: "#{seconds}s"

  defp format_duration(seconds) when seconds < 3600 do
    minutes = div(seconds, 60)
    secs = rem(seconds, 60)
    "#{minutes}m #{secs}s"
  end

  defp format_duration(seconds) do
    hours = div(seconds, 3600)
    minutes = div(rem(seconds, 3600), 60)
    "#{hours}h #{minutes}m"
  end
end
