defmodule Mix.Tasks.Observability.Retention do
  @shortdoc "Run observability retention cleanup (default: dry-run)."

  @moduledoc """
  Delete `observability_events` rows past their per-level retention.

  Defaults to **dry-run** — pass `--apply` to actually delete.

  ## Switches

      --apply               Actually delete (default: dry-run).
      --dry-run             Force dry-run (default: true).
      --level LEVEL         Only run for one level.
      --chunk-size N        Rows per batch (default: 5000).
      --json                Emit a JSON summary instead of text.

  ## Examples

      mix observability.retention                  # dry-run
      mix observability.retention --apply
      mix observability.retention --level info --apply
  """

  use Mix.Task

  alias Prismatic.Observability.Retention

  @switches [
    apply: :boolean,
    dry_run: :boolean,
    level: :string,
    chunk_size: :integer,
    json: :boolean
  ]

  @impl Mix.Task
  def run(argv) do
    {opts, _, _} = OptionParser.parse(argv, switches: @switches)
    Mix.Task.run("app.start")

    apply? = Keyword.get(opts, :apply, false) and not Keyword.get(opts, :dry_run, false)

    levels =
      case Keyword.get(opts, :level) do
        nil -> []
        level -> [{:levels, [parse_level(level)]}]
      end

    extra =
      case Keyword.get(opts, :chunk_size) do
        nil -> levels
        n -> [{:chunk_size, n} | levels]
      end

    {:ok, summary} =
      if apply? do
        Retention.run_now(extra)
      else
        Retention.dry_run(extra)
      end

    render(summary, apply?, opts)
  end

  defp render(summary, apply?, opts) do
    if Keyword.get(opts, :json, false) do
      IO.puts(Jason.encode!(summary))
    else
      verb = if apply?, do: "deleted", else: "would delete"

      Mix.shell().info(
        "\n[observability.retention] #{verb} #{summary.deleted} events in #{summary.duration_ms}ms\n"
      )

      Enum.each(summary.per_level, &print_level_row(&1, verb))
    end
  end

  defp print_level_row({level, %{deleted: n} = d}, verb) do
    skipped = Map.get(d, :skipped)
    suffix = if skipped, do: " (#{skipped})", else: ""
    IO.puts("  #{level |> Atom.to_string() |> String.pad_trailing(10)} #{verb} #{n}#{suffix}")
  end

  defp parse_level("debug"), do: :debug
  defp parse_level("info"), do: :info
  defp parse_level("notice"), do: :notice
  defp parse_level("warning"), do: :warning
  defp parse_level("error"), do: :error
  defp parse_level("critical"), do: :critical
  defp parse_level("alert"), do: :alert
  defp parse_level("emergency"), do: :emergency
  defp parse_level(other), do: Mix.raise("Unknown --level: #{inspect(other)}")
end
