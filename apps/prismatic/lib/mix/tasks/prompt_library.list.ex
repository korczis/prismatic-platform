defmodule Mix.Tasks.PromptLibrary.List do
  @shortdoc "Lists canonical Prompt Library definitions"

  @moduledoc """
  Lists definitions from the canonical Prompt Library (`Prismatic.PromptLibrary`).

  This is the Phase-7 CLI over the NEW prompt library subsystem and is entirely
  separate from the legacy `mix prompt.run` filesystem engine.

  ## Usage

      mix prompt_library.list
      mix prompt_library.list --status active --category osint
      mix prompt_library.list --tag security --tag due-diligence
      mix prompt_library.list --limit 20 --offset 40
      mix prompt_library.list --json

  ## Flags

    * `--status STATUS`     — filter by lifecycle status (draft/active/deprecated/archived)
    * `--category CATEGORY` — filter by category
    * `--tag TAG`           — filter by tag (repeatable, matches definitions carrying the tag)
    * `--limit N`           — page size
    * `--offset N`          — page offset
    * `--json`              — machine-readable output

  Human output is an aligned `slug | name | status | category` table. On failure
  the task prints the error and exits with a deterministic non-zero code.
  """

  use Mix.Task

  alias Prismatic.PromptLibrary.CLI.Support

  @requirements ["app.start"]

  @switches [
    status: :string,
    category: :string,
    tag: :keep,
    limit: :integer,
    offset: :integer,
    json: :boolean
  ]

  @impl Mix.Task
  @spec run([String.t()]) :: :ok | no_return()
  def run(argv) do
    {opts, _args, _invalid} = OptionParser.parse(argv, switches: @switches)
    json? = Keyword.get(opts, :json, false)

    filters = build_filters(opts)
    pagination = build_pagination(opts)

    case Support.library().list(filters, pagination) do
      {:ok, %{items: items, total: total}} ->
        Support.emit_success(
          json?,
          %{items: Enum.map(items, &Support.definition_to_map/1), total: total},
          fn ->
            print_table(items, total)
          end
        )

      {:error, error} ->
        Support.fail_domain(json?, error)
    end
  end

  defp build_filters(opts) do
    %{}
    |> maybe_put(:status, Keyword.get(opts, :status))
    |> maybe_put(:category, Keyword.get(opts, :category))
    |> maybe_put_tags(Keyword.get_values(opts, :tag))
  end

  defp build_pagination(opts) do
    %{}
    |> maybe_put(:limit, Keyword.get(opts, :limit))
    |> maybe_put(:offset, Keyword.get(opts, :offset))
  end

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)

  defp maybe_put_tags(map, []), do: map
  defp maybe_put_tags(map, tags), do: Map.put(map, :tags, tags)

  defp print_table([], _total) do
    Mix.shell().info("No prompt definitions found.")
  end

  defp print_table(items, total) do
    rows = Enum.map(items, &row/1)
    header = {"SLUG", "NAME", "STATUS", "CATEGORY"}
    all = [header | rows]

    widths =
      Enum.reduce(all, {0, 0, 0, 0}, fn {a, b, c, d}, {wa, wb, wc, wd} ->
        {max(wa, String.length(a)), max(wb, String.length(b)), max(wc, String.length(c)),
         max(wd, String.length(d))}
      end)

    Mix.shell().info(format_row(header, widths))
    Mix.shell().info(separator(widths))
    Enum.each(rows, fn r -> Mix.shell().info(format_row(r, widths)) end)
    Mix.shell().info("\nShowing #{length(items)} of #{total} definition(s).")
  end

  defp row(definition) do
    {
      to_cell(Map.get(definition, :slug)),
      to_cell(Map.get(definition, :name)),
      to_cell(Map.get(definition, :status)),
      to_cell(Map.get(definition, :category))
    }
  end

  defp to_cell(nil), do: "-"
  defp to_cell(value) when is_binary(value), do: value
  defp to_cell(value), do: to_string(value)

  defp format_row({a, b, c, d}, {wa, wb, wc, wd}) do
    [pad(a, wa), pad(b, wb), pad(c, wc), pad(d, wd)]
    |> Enum.join("  |  ")
  end

  defp separator({wa, wb, wc, wd}) do
    [wa, wb, wc, wd]
    |> Enum.map(&String.duplicate("-", &1))
    |> Enum.join("--+--")
  end

  defp pad(value, width), do: String.pad_trailing(value, width)
end
