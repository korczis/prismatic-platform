defmodule Mix.Tasks.Adr.List do
  @moduledoc """
  List and search ADRs with filtering and formatting.

  ## Usage

      mix adr.list
      mix adr.list --status accepted
      mix adr.list --category security --impact critical
      mix adr.list --tags osint,investigation
      mix adr.list --format table
      mix adr.list --format json
      mix adr.list --search "authentication"

  ## Options

    * `--status` - Filter by status (proposed, accepted, deprecated, superseded, rejected, draft)
    * `--category` - Filter by category
    * `--impact` - Filter by impact level (critical, high, medium, low)
    * `--tags` - Filter by tags (comma-separated, matches any)
    * `--search` - Search in title, summary, and content
    * `--format` - Output format (table, json, markdown) [default: table]
    * `--limit` - Limit number of results

  """

  use Mix.Task
  alias Prismatic.ADR

  @shortdoc "List and search ADRs"

  @impl Mix.Task
  @spec run(OptionParser.argv()) :: :ok | no_return()
  def run(args) do
    Mix.Task.run("app.start")

    {opts, [], []} =
      OptionParser.parse(args,
        strict: [
          status: :string,
          category: :string,
          impact: :string,
          tags: :string,
          search: :string,
          format: :string,
          limit: :integer
        ]
      )

    adrs =
      if Map.get(opts, :search) do
        ADR.search_adrs(Map.get(opts, :search), build_filter_opts(opts))
      else
        ADR.list_adrs(build_filter_opts(opts))
      end

    format = Map.get(opts, :format) || "table"

    case format do
      "table" -> print_table(adrs)
      "json" -> print_json(adrs)
      "markdown" -> print_markdown(adrs)
      _ -> Mix.raise("Unknown format: #{format}. Use: table, json, or markdown")
    end
  end

  @spec build_filter_opts(keyword()) :: keyword()
  defp build_filter_opts(opts) do
    filter_opts = []

    filter_opts =
      if Map.get(opts, :status) do
        status = String.to_existing_atom(Map.get(opts, :status))
        Keyword.put(filter_opts, :status, status)
      else
        filter_opts
      end

    filter_opts =
      if Map.get(opts, :category) do
        category = String.to_existing_atom(Map.get(opts, :category))
        Keyword.put(filter_opts, :category, category)
      else
        filter_opts
      end

    filter_opts =
      if Map.get(opts, :impact) do
        impact = String.to_existing_atom(Map.get(opts, :impact))
        Keyword.put(filter_opts, :impact, impact)
      else
        filter_opts
      end

    filter_opts =
      if Map.get(opts, :tags) do
        tags = String.split(Map.get(opts, :tags), ",") |> Enum.map(&String.trim/1)
        Keyword.put(filter_opts, :tags, tags)
      else
        filter_opts
      end

    filter_opts =
      if Map.get(opts, :limit) do
        Keyword.put(filter_opts, :limit, Map.get(opts, :limit))
      else
        filter_opts
      end

    filter_opts
  end

  @spec print_table(list()) :: :ok
  defp print_table(adrs) do
    if Enum.empty?(adrs) do
      Mix.shell().info(
        "\n" <> IO.ANSI.yellow() <> "No ADRs found matching criteria" <> IO.ANSI.reset() <> "\n"
      )

      :ok
    else
      print_table_rows(adrs)
    end
  end

  @spec print_table_rows(list()) :: :ok
  defp print_table_rows(adrs) do
    Mix.shell().info("\n" <> IO.ANSI.cyan() <> "Architecture Decision Records" <> IO.ANSI.reset())

    Mix.shell().info(
      "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    )

    Mix.shell().info(
      String.pad_trailing("ADR", 8) <>
        String.pad_trailing("Status", 12) <>
        String.pad_trailing("Impact", 10) <>
        String.pad_trailing("Category", 16) <>
        "Title"
    )

    Mix.shell().info(
      "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    )

    Enum.each(adrs, fn adr ->
      number = "ADR-#{String.pad_leading("#{adr.number}", 3, "0")}"
      status = "#{Prismatic.ADR.ADR.status_emoji(adr.status)} #{adr.status}"
      impact = "#{Prismatic.ADR.ADR.impact_emoji(adr.impact)} #{adr.impact}"
      category = to_string(adr.category)
      title = String.slice(adr.title, 0, 40)

      Mix.shell().info(
        String.pad_trailing(number, 8) <>
          String.pad_trailing(status, 12) <>
          String.pad_trailing(impact, 10) <>
          String.pad_trailing(category, 16) <>
          title
      )
    end)

    Mix.shell().info(
      "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    )

    Mix.shell().info("Total: #{length(adrs)} ADR(s)\n")
    :ok
  end

  @spec print_json(list()) :: :ok
  defp print_json(adrs) do
    data =
      Enum.map(adrs, fn adr ->
        %{
          number: adr.number,
          title: adr.title,
          status: adr.status,
          category: adr.category,
          impact: adr.impact,
          file_path: adr.file_path,
          authors: adr.authors,
          tags: adr.tags,
          summary: adr.summary,
          decision_date: adr.decision_date
        }
      end)

    Mix.shell().info(Jason.encode!(data, pretty: true))
  end

  @spec print_markdown(list()) :: :ok
  defp print_markdown(adrs) do
    Mix.shell().info("# Architecture Decision Records\n")
    Mix.shell().info("**Total**: #{length(adrs)} ADR(s)\n")
    Mix.shell().info("| ADR | Title | Status | Category | Impact |")
    Mix.shell().info("|-----|-------|--------|----------|--------|")

    Enum.each(adrs, fn adr ->
      number = "ADR-#{String.pad_leading("#{adr.number}", 3, "0")}"
      status = "#{Prismatic.ADR.ADR.status_emoji(adr.status)} #{adr.status}"
      impact = "#{Prismatic.ADR.ADR.impact_emoji(adr.impact)} #{adr.impact}"

      Mix.shell().info(
        "| [#{number}](#{adr.file_path}) | #{adr.title} | #{status} | #{adr.category} | #{impact} |"
      )
    end)

    Mix.shell().info("")
  end
end
