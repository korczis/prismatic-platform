defmodule Mix.Tasks.Adr.Report do
  @moduledoc """
  Generate ADR dashboards and reports.

  ## Usage

      mix adr.report
      mix adr.report --format html
      mix adr.report --output report.html

  """

  use Mix.Task
  alias Prismatic.ADR

  @shortdoc "Generate ADR reports and dashboards"

  @impl Mix.Task
  @spec run(OptionParser.argv()) :: :ok | no_return()
  def run(args) do
    Mix.Task.run("app.start")

    {opts, [], []} =
      OptionParser.parse(args,
        strict: [format: :string, output: :string]
      )

    format = Map.get(opts, :format) || "terminal"
    output_path = Map.get(opts, :output)

    stats = ADR.get_adr_statistics()
    adrs = ADR.list_adrs()
    needs_review = ADR.get_adrs_needing_review()

    report =
      case format do
        "terminal" -> generate_terminal_report(stats, adrs, needs_review)
        "markdown" -> generate_markdown_report(stats, adrs, needs_review)
        "html" -> generate_html_report(stats, adrs, needs_review)
        _ -> Mix.raise("Unknown format: #{format}")
      end

    if output_path do
      File.write!(output_path, report)
      Mix.shell().info("\n✅ Report written to: #{output_path}\n")
    else
      Mix.shell().info(report)
    end
  end

  @spec generate_terminal_report(map(), list(), list()) :: String.t()
  defp generate_terminal_report(stats, _adrs, needs_review) do
    """

    #{IO.ANSI.cyan()}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    ADR DASHBOARD
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━#{IO.ANSI.reset()}

    #{IO.ANSI.yellow()}📊 Overall Statistics#{IO.ANSI.reset()}
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    Total ADRs:            #{stats.total}
    Average Completeness:  #{stats.completeness_avg}/100

    #{IO.ANSI.yellow()}📝 By Status#{IO.ANSI.reset()}
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    #{format_counts(stats.by_status)}

    #{IO.ANSI.yellow()}🏷️  By Category#{IO.ANSI.reset()}
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    #{format_counts(stats.by_category)}

    #{IO.ANSI.yellow()}⚡ By Impact#{IO.ANSI.reset()}
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    #{format_impact_counts(stats.by_impact)}

    #{if length(needs_review) > 0 do
      """
      #{IO.ANSI.red()}⚠️  Needs Review (#{length(needs_review)})#{IO.ANSI.reset()}
      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      #{Enum.map(needs_review, fn adr -> "  • ADR-#{String.pad_leading("#{adr.number}", 3, "0")}: #{adr.title}" end) |> Enum.join("\n")}

      """
    else
      ""
    end}
    #{IO.ANSI.green()}✅ All ADRs are up to date!#{IO.ANSI.reset()}

    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    """
  end

  @spec generate_markdown_report(map(), list(), list()) :: String.t()
  defp generate_markdown_report(stats, _adrs, needs_review) do
    """
    # ADR Dashboard

    **Generated**: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()}

    ## Overall Statistics

    - **Total ADRs**: #{stats.total}
    - **Average Completeness**: #{stats.completeness_avg}/100

    ## By Status

    #{format_markdown_table(stats.by_status)}

    ## By Category

    #{format_markdown_table(stats.by_category)}

    ## By Impact

    #{format_markdown_table(stats.by_impact)}

    #{if length(needs_review) > 0 do
      """
      ## Needs Review (#{length(needs_review)})

      #{Enum.map(needs_review, fn adr -> "- **ADR-#{String.pad_leading("#{adr.number}", 3, "0")}**: #{adr.title}" end) |> Enum.join("\n")}
      """
    else
      "## All ADRs are up to date ✅"
    end}
    """
  end

  defp generate_html_report(stats, adrs, needs_review) do
    markdown = generate_markdown_report(stats, adrs, needs_review)
    # In production, use proper markdown-to-HTML converter
    "<html><body><pre>#{markdown}</pre></body></html>"
  end

  defp format_counts(counts_map) do
    counts_map
    |> Enum.sort_by(fn {_k, v} -> v end, :desc)
    |> Enum.map(fn {key, count} ->
      "  #{String.pad_trailing(to_string(key), 20)} #{count}"
    end)
    |> Enum.join("\n")
  end

  defp format_impact_counts(counts_map) do
    counts_map
    |> Enum.map(fn {key, count} ->
      emoji = Prismatic.ADR.ADR.impact_emoji(key)
      "  #{emoji} #{String.pad_trailing(to_string(key), 18)} #{count}"
    end)
    |> Enum.join("\n")
  end

  defp format_markdown_table(counts_map) do
    rows =
      Enum.map(counts_map, fn {key, count} ->
        "| #{key} | #{count} |"
      end)

    "| Item | Count |\n|------|-------|\n" <> Enum.join(rows, "\n")
  end
end
