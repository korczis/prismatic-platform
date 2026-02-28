defmodule Mix.Tasks.Dd.Seed.Sanctions do
  @moduledoc """
  Seed EU/OFAC/UN sanctioned entities into the DD pipeline.

  Loads approximately 100 sanctioned entities from EU, OFAC SDN,
  and UN sanctions lists and runs them through enrichment and scoring.

  ## Usage

      mix dd.seed.sanctions
      mix dd.seed.sanctions --dry-run
      mix dd.seed.sanctions --limit 10
      mix dd.seed.sanctions --skip-osint
      mix dd.seed.sanctions --resume
      mix dd.seed.sanctions --concurrency 4
  """

  @shortdoc "Seed EU/OFAC/UN sanctioned entities (~100)"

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
    group = :sanctions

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
