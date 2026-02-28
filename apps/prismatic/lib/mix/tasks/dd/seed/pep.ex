defmodule Mix.Tasks.Dd.Seed.Pep do
  @moduledoc """
  Seed Politically Exposed Persons into the DD pipeline.

  Loads approximately 2,000 PEP entities and runs them through
  OSINT enrichment and scoring. Includes politicians, senior
  officials, judges, military leaders, and their close associates.

  ## Usage

      mix dd.seed.pep
      mix dd.seed.pep --dry-run
      mix dd.seed.pep --limit 50
      mix dd.seed.pep --skip-osint --skip-sanctions
      mix dd.seed.pep --resume
      mix dd.seed.pep --concurrency 4
  """

  @shortdoc "Seed Politically Exposed Persons (~2,000)"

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
    group = :pep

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
