defmodule Mix.Tasks.Dd.Seed.CourtParties do
  @moduledoc """
  Seed court case parties into the DD pipeline.

  Loads approximately 5,000 entities from Czech court case
  records and runs them through OSINT enrichment and scoring.

  ## Usage

      mix dd.seed.court_parties
      mix dd.seed.court_parties --dry-run
      mix dd.seed.court_parties --limit 100
      mix dd.seed.court_parties --skip-osint --skip-sanctions
      mix dd.seed.court_parties --resume
      mix dd.seed.court_parties --concurrency 4
  """

  @shortdoc "Seed court case parties (~5,000)"

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _rest, _invalid} =
      OptionParser.parse(args,
        strict: [
          dry_run: :boolean,
          limit: :integer,
          skip_osint: :boolean,
          skip_sanctions: :boolean,
          resume: :boolean,
          concurrency: :integer
        ]
      )

    shell = Mix.shell()
    group = :court_parties

    shell.info("=== DD Seed: #{format_group(group)} ===")

    case PrismaticDd.Bulk.Orchestrator.run_group(group, opts) do
      {:ok, result} ->
        shell.info(
          "Complete: #{result.entities_processed} loaded, #{result.entities_failed} failed (#{format_time(result.duration_ms)})"
        )

      {:error, reason} ->
        shell.error("Failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp format_group(group) do
    group
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp format_time(ms) when ms < 1000, do: "#{ms}ms"
  defp format_time(ms) when ms < 60_000, do: "#{Float.round(ms / 1000, 1)}s"
  defp format_time(ms), do: "#{div(ms, 60_000)}m #{rem(div(ms, 1000), 60)}s"
end
