defmodule Mix.Tasks.Dd.Seed.Status do
  @moduledoc """
  Show DD seed processing status across all groups.

  Displays a table of all seed groups with their processing
  progress including pending, loaded, investigated, scored,
  and failed counts.

  ## Usage

      mix dd.seed.status                  # Summary for all groups
      mix dd.seed.status --group forbes   # Specific group
      mix dd.seed.status --json           # JSON output for CI
  """

  @shortdoc "Show DD seed processing status"

  use Mix.Task

  @groups ~w(sanctions forbes parliament senate local_gov pep top_firms ares_sweep isir court_parties)a

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _rest, _invalid} =
      OptionParser.parse(args,
        strict: [
          group: :string,
          json: :boolean
        ]
      )

    shell = Mix.shell()

    groups =
      case Keyword.get(opts, :group) do
        nil -> @groups
        name -> [String.to_existing_atom(name)]
      end

    statuses = Enum.map(groups, &fetch_group_status/1)

    if Keyword.get(opts, :json, false) do
      shell.info(Jason.encode!(%{groups: statuses, generated_at: DateTime.utc_now()}))
    else
      render_table(shell, statuses)
    end
  end

  defp fetch_group_status(group) do
    case PrismaticDd.Bulk.Orchestrator.group_status(group) do
      {:ok, status} ->
        status

      {:error, _reason} ->
        %{
          group: group,
          total: 0,
          pending: 0,
          loaded: 0,
          investigated: 0,
          scored: 0,
          failed: 0
        }
    end
  end

  defp render_table(shell, statuses) do
    shell.info("=== DD Seed Status ===\n")

    header =
      format_row("Group", "Total", "Pending", "Loaded", "Investigated", "Scored", "Failed", "%")

    separator = String.duplicate("-", String.length(header))

    shell.info(header)
    shell.info(separator)

    Enum.each(statuses, fn s ->
      pct = if s.total > 0, do: div(s.scored * 100, s.total), else: 0

      shell.info(
        format_row(
          format_group(s.group),
          Integer.to_string(s.total),
          Integer.to_string(s.pending),
          Integer.to_string(s.loaded),
          Integer.to_string(s.investigated),
          Integer.to_string(s.scored),
          Integer.to_string(s.failed),
          "#{pct}%"
        )
      )
    end)

    shell.info(separator)

    totals = sum_statuses(statuses)
    total_pct = if totals.total > 0, do: div(totals.scored * 100, totals.total), else: 0

    shell.info(
      format_row(
        "TOTAL",
        Integer.to_string(totals.total),
        Integer.to_string(totals.pending),
        Integer.to_string(totals.loaded),
        Integer.to_string(totals.investigated),
        Integer.to_string(totals.scored),
        Integer.to_string(totals.failed),
        "#{total_pct}%"
      )
    )
  end

  defp format_row(group, total, pending, loaded, investigated, scored, failed, pct) do
    String.pad_trailing(group, 15) <>
      "| " <>
      String.pad_leading(total, 6) <>
      " | " <>
      String.pad_leading(pending, 7) <>
      " | " <>
      String.pad_leading(loaded, 6) <>
      " | " <>
      String.pad_leading(investigated, 12) <>
      " | " <>
      String.pad_leading(scored, 6) <>
      " | " <>
      String.pad_leading(failed, 6) <>
      " | " <> String.pad_leading(pct, 4)
  end

  defp sum_statuses(statuses) do
    Enum.reduce(
      statuses,
      %{total: 0, pending: 0, loaded: 0, investigated: 0, scored: 0, failed: 0},
      fn s, acc ->
        %{
          total: acc.total + s.total,
          pending: acc.pending + s.pending,
          loaded: acc.loaded + s.loaded,
          investigated: acc.investigated + s.investigated,
          scored: acc.scored + s.scored,
          failed: acc.failed + s.failed
        }
      end
    )
  end

  defp format_group(group) do
    group
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end
end
