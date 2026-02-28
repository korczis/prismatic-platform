defmodule Mix.Tasks.Dd.Seed.TopFirms do
  @moduledoc """
  Seed top government contractors into the DD pipeline.

  Loads approximately 10,000 companies that are top government
  contractors and runs them through OSINT enrichment and scoring.

  ## Usage

      mix dd.seed.top_firms
      mix dd.seed.top_firms --dry-run
      mix dd.seed.top_firms --limit 100
      mix dd.seed.top_firms --skip-osint --skip-sanctions
      mix dd.seed.top_firms --resume
      mix dd.seed.top_firms --concurrency 8
  """

  @shortdoc "Seed top government contractors (~10,000 companies)"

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
    group = :top_firms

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
