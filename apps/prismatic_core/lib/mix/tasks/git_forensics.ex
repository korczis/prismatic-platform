defmodule Mix.Tasks.GitForensics do
  @moduledoc """
  Git Forensics CLI - Cynical Codebase Intelligence.

  Transforms raw git history into brutal, honest reports about what actually
  happened in a repository. No PR marketing. No managerial newspeak.
  Just truth that makes authors either nod or get angry.

  ## Commands

      mix git_forensics                 # Full forensic report (default: 14 days)
      mix git_forensics report          # Same as above
      mix git_forensics commits         # List commits with metadata
      mix git_forensics clusters        # Show thematic clusters
      mix git_forensics quality         # Quality signal analysis
      mix git_forensics verdict         # Final verdict only
      mix git_forensics help            # Show this help

  ## Options

      --days N         Number of days to analyze (default: 14)
      --style STYLE    Report style: cynical (default), brutal, neutral
      --output FORMAT  Output format: text (default), markdown, json
      --save           Save report to .claude/reports/forensics/
      --quiet          Minimal output (no headers/decorations)

  ## Examples

      # Standard cynical review
      mix git_forensics

      # Brutal 30-day analysis saved to file
      mix git_forensics report --days 30 --style brutal --save

      # Just the verdict
      mix git_forensics verdict --days 7

      # Export to JSON
      mix git_forensics report --output json --save

  ## Philosophy

  > "Člověk dlouho věří, že svět funguje na základě dobrých úmyslů.
  > Pak začne stavět systémy. A zjistí, že realita má jednu nepříjemnou
  > vlastnost: nereaguje na omluvy."

  NO MERCY. NO DOUBTS.
  """

  use Mix.Task

  @shortdoc "Git forensics analysis with cynical intelligence"

  @default_days 14
  @default_style :cynical
  # credo:disable-for-next-line Credo.Check.Warning.UnusedModuleAttribute
  @doc false
  def __default_style__, do: @default_style
  @reports_dir ".claude/reports/forensics"

  @impl Mix.Task
  @spec run(list(String.t())) :: :ok
  def run(args) do
    {opts, positional, _invalid} =
      OptionParser.parse(args,
        strict: [
          days: :integer,
          style: :string,
          output: :string,
          save: :boolean,
          quiet: :boolean,
          help: :boolean
        ]
      )

    command = List.first(positional) || "report"

    if Keyword.get(opts, :help) do
      cmd_help()
    else
      case command do
        "report" -> cmd_report(opts)
        "commits" -> cmd_commits(opts)
        "clusters" -> cmd_clusters(opts)
        "quality" -> cmd_quality(opts)
        "verdict" -> cmd_verdict(opts)
        "help" -> cmd_help()
        unknown -> unknown_command(unknown)
      end
    end
  end

  # ===========================================================================
  # Commands
  # ===========================================================================

  defp cmd_report(opts) do
    days = Keyword.get(opts, :days, @default_days)
    style = parse_style(Keyword.get(opts, :style, "cynical"))
    output_format = parse_output(Keyword.get(opts, :output, "text"))
    save? = Keyword.get(opts, :save, false)
    quiet? = Keyword.get(opts, :quiet, false)

    unless quiet? do
      header("Git Forensics Report")
      info("Analyzing #{days} days of history...")
      info("Style: #{style}")
      divider()
    end

    case PrismaticCore.GitForensics.generate_report(days: days, style: style) do
      {:ok, report} ->
        output = format_report(report, output_format)

        IO.puts(output)

        if save? do
          save_report(output, output_format, days, style)
        end

      {:error, reason} ->
        error("Failed to generate report: #{inspect(reason)}")
    end
  end

  defp cmd_commits(opts) do
    days = Keyword.get(opts, :days, @default_days)
    quiet? = Keyword.get(opts, :quiet, false)
    output_format = parse_output(Keyword.get(opts, :output, "text"))

    unless quiet? do
      header("Commits (#{days} days)")
    end

    case PrismaticCore.GitForensics.extract_commits(days: days) do
      {:ok, commits} ->
        case output_format do
          :json ->
            IO.puts(Jason.encode!(commits, pretty: true))

          _ ->
            Enum.each(commits, fn commit ->
              type_color = type_to_color(commit.type)
              scope = if commit.scope, do: "(#{commit.scope})", else: ""

              IO.puts(
                "#{color(:cyan)}#{commit.short_hash}#{reset()} " <>
                  "#{type_color}#{commit.type}#{scope}#{reset()}: " <>
                  "#{commit.subject}"
              )
            end)

            unless quiet? do
              divider()
              info("Total: #{length(commits)} commits")
            end
        end

      {:error, reason} ->
        error("Failed to extract commits: #{inspect(reason)}")
    end
  end

  defp cmd_clusters(opts) do
    days = Keyword.get(opts, :days, @default_days)
    quiet? = Keyword.get(opts, :quiet, false)
    output_format = parse_output(Keyword.get(opts, :output, "text"))

    unless quiet? do
      header("Thematic Clusters (#{days} days)")
    end

    with {:ok, commits} <- PrismaticCore.GitForensics.extract_commits(days: days),
         {:ok, clusters} <- PrismaticCore.GitForensics.cluster_commits(commits) do
      case output_format do
        :json ->
          IO.puts(Jason.encode!(clusters, pretty: true))

        _ ->
          Enum.each(clusters, fn cluster ->
            weight_pct = round(cluster.weight * 100)
            bar = String.duplicate("=", max(weight_pct, 1))

            IO.puts("")
            IO.puts("#{color(:yellow)}#{cluster.label}#{reset()}")
            IO.puts("  #{color(:green)}#{bar}#{reset()} #{weight_pct}%")
            IO.puts("  #{length(cluster.commits)} commits")
            IO.puts("  #{color(:dim)}#{cluster.description}#{reset()}")
          end)
      end
    else
      {:error, reason} ->
        error("Failed to analyze clusters: #{inspect(reason)}")
    end
  end

  defp cmd_quality(opts) do
    days = Keyword.get(opts, :days, @default_days)
    quiet? = Keyword.get(opts, :quiet, false)
    output_format = parse_output(Keyword.get(opts, :output, "text"))

    unless quiet? do
      header("Quality Signals (#{days} days)")
    end

    with {:ok, commits} <- PrismaticCore.GitForensics.extract_commits(days: days),
         {:ok, signals} <- PrismaticCore.GitForensics.detect_quality_signals(commits) do
      case output_format do
        :json ->
          IO.puts(Jason.encode!(signals, pretty: true))

        _ ->
          Enum.each(signals, fn signal ->
            level_display = format_quality_level(signal.level)

            IO.puts("")
            IO.puts("#{level_display} #{signal.description}")

            Enum.each(signal.evidence, fn evidence ->
              IO.puts("  #{color(:dim)}- #{evidence}#{reset()}")
            end)
          end)

          unless quiet? do
            divider()
            summarize_quality(signals)
          end
      end
    else
      {:error, reason} ->
        error("Failed to analyze quality: #{inspect(reason)}")
    end
  end

  defp cmd_verdict(opts) do
    days = Keyword.get(opts, :days, @default_days)
    style = parse_style(Keyword.get(opts, :style, "cynical"))
    quiet? = Keyword.get(opts, :quiet, false)

    unless quiet? do
      header("Final Verdict (#{days} days)")
      divider()
    end

    with {:ok, commits} <- PrismaticCore.GitForensics.extract_commits(days: days),
         {:ok, clusters} <- PrismaticCore.GitForensics.cluster_commits(commits),
         {:ok, signals} <- PrismaticCore.GitForensics.detect_quality_signals(commits) do
      verdict = PrismaticCore.GitForensics.generate_verdict(commits, clusters, signals, style)

      IO.puts("")
      IO.puts("#{color(:bright)}#{verdict}#{reset()}")
      IO.puts("")
    else
      {:error, reason} ->
        error("Failed to generate verdict: #{inspect(reason)}")
    end
  end

  defp cmd_help do
    IO.puts(@moduledoc)
  end

  defp unknown_command(cmd) do
    error("Unknown command: #{cmd}")
    IO.puts("Run 'mix git_forensics help' for usage")
  end

  # ===========================================================================
  # Report Formatting
  # ===========================================================================

  defp format_report(report, :json) do
    # Convert dates to strings for JSON
    json_safe_report = %{
      report
      | date_range: format_date_range(report.date_range),
        thematic_clusters:
          Enum.map(report.thematic_clusters, fn cluster ->
            %{cluster | commits: Enum.map(cluster.commits, &commit_to_json_safe/1)}
          end),
        metadata: %{
          report.metadata
          | generated_at: DateTime.to_iso8601(report.metadata.generated_at)
        }
    }

    Jason.encode!(json_safe_report, pretty: true)
  end

  defp format_report(report, :markdown) do
    PrismaticCore.GitForensics.to_markdown(report)
  end

  defp format_report(report, _text) do
    """
    #{color(:cyan)}#{String.duplicate("=", 70)}#{reset()}
    #{color(:bright)}GIT FORENSICS REPORT#{reset()}
    #{color(:cyan)}#{String.duplicate("=", 70)}#{reset()}

    #{color(:yellow)}Period:#{reset()} #{report.period_days} days
    #{color(:yellow)}Commits:#{reset()} #{report.total_commits}
    #{color(:yellow)}Date Range:#{reset()} #{format_date_range(report.date_range)}

    #{color(:cyan)}#{String.duplicate("-", 70)}#{reset()}
    #{color(:bright)}HIGH-LEVEL OVERVIEW#{reset()}
    #{color(:cyan)}#{String.duplicate("-", 70)}#{reset()}

    #{report.high_level_overview}

    #{color(:cyan)}#{String.duplicate("-", 70)}#{reset()}
    #{color(:bright)}THEMATIC CLUSTERS#{reset()}
    #{color(:cyan)}#{String.duplicate("-", 70)}#{reset()}

    #{format_clusters_text(report.thematic_clusters)}

    #{color(:cyan)}#{String.duplicate("-", 70)}#{reset()}
    #{color(:bright)}IMPLICIT MOTIVATIONS#{reset()}
    #{color(:cyan)}#{String.duplicate("-", 70)}#{reset()}

    #{report.implicit_motivations}

    #{color(:cyan)}#{String.duplicate("-", 70)}#{reset()}
    #{color(:bright)}QUALITY SIGNALS#{reset()}
    #{color(:cyan)}#{String.duplicate("-", 70)}#{reset()}

    #{format_signals_text(report.quality_signals)}

    #{color(:cyan)}#{String.duplicate("=", 70)}#{reset()}
    #{color(:bright)}FINAL VERDICT#{reset()}
    #{color(:cyan)}#{String.duplicate("=", 70)}#{reset()}

    #{color(:bright)}#{report.final_verdict}#{reset()}

    #{color(:dim)}Generated: #{DateTime.to_iso8601(report.metadata.generated_at)}#{reset()}
    #{color(:dim)}NO MERCY. NO DOUBTS.#{reset()}
    """
  end

  defp format_clusters_text(clusters) do
    clusters
    |> Enum.map(fn cluster ->
      """
      #{color(:yellow)}#{cluster.label}#{reset()} (#{round(cluster.weight * 100)}%)
        #{cluster.description}
        Top: #{cluster.commits |> Enum.take(3) |> Enum.map(& &1.short_hash) |> Enum.join(", ")}
      """
    end)
    |> Enum.join("\n")
  end

  defp format_signals_text(signals) do
    signals
    |> Enum.map(fn signal ->
      level_display = format_quality_level(signal.level)
      "#{level_display} #{signal.description}"
    end)
    |> Enum.join("\n")
  end

  defp format_quality_level(:discipline) do
    "#{color(:green)}[+] DISCIPLINE#{reset()}"
  end

  defp format_quality_level(:fatigue) do
    "#{color(:yellow)}[-] FATIGUE#{reset()}"
  end

  defp format_quality_level(:chaos) do
    "#{color(:red)}[!] CHAOS#{reset()}"
  end

  defp format_quality_level(:pressure) do
    "#{color(:magenta)}[*] PRESSURE#{reset()}"
  end

  defp summarize_quality(signals) do
    counts =
      Enum.reduce(signals, %{discipline: 0, fatigue: 0, chaos: 0, pressure: 0}, fn signal, acc ->
        Map.update(acc, signal.level, 1, &(&1 + 1))
      end)

    IO.puts("#{color(:green)}Discipline: #{counts.discipline}#{reset()}")
    IO.puts("#{color(:yellow)}Fatigue: #{counts.fatigue}#{reset()}")
    IO.puts("#{color(:red)}Chaos: #{counts.chaos}#{reset()}")
    IO.puts("#{color(:magenta)}Pressure: #{counts.pressure}#{reset()}")
  end

  # ===========================================================================
  # File Operations
  # ===========================================================================

  defp save_report(content, format, days, style) do
    ensure_reports_dir()

    timestamp = DateTime.utc_now() |> DateTime.to_iso8601(:basic) |> String.slice(0, 15)
    extension = format_extension(format)
    filename = "#{timestamp}-#{days}d-#{style}.#{extension}"
    filepath = Path.join(@reports_dir, filename)

    case File.write(filepath, strip_ansi(content)) do
      :ok ->
        info("Report saved to: #{filepath}")

      {:error, reason} ->
        error("Failed to save report: #{inspect(reason)}")
    end
  end

  defp ensure_reports_dir do
    File.mkdir_p!(@reports_dir)
  end

  defp format_extension(:json), do: "json"
  defp format_extension(:markdown), do: "md"
  defp format_extension(_), do: "txt"

  defp strip_ansi(text) do
    Regex.replace(~r/\e\[[0-9;]*m/, text, "")
  end

  # ===========================================================================
  # Helpers
  # ===========================================================================

  defp parse_style("cynical"), do: :cynical
  defp parse_style("brutal"), do: :brutal
  defp parse_style("neutral"), do: :neutral
  defp parse_style(_), do: :cynical

  defp parse_output("json"), do: :json
  defp parse_output("markdown"), do: :markdown
  defp parse_output("md"), do: :markdown
  defp parse_output("text"), do: :text
  defp parse_output(_), do: :text

  defp format_date_range({min_date, max_date}) do
    "#{Date.to_iso8601(min_date)} to #{Date.to_iso8601(max_date)}"
  end

  defp commit_to_json_safe(commit) do
    %{commit | date: Date.to_iso8601(commit.date)}
  end

  defp type_to_color(:feat), do: color(:green)
  defp type_to_color(:fix), do: color(:yellow)
  defp type_to_color(:docs), do: color(:blue)
  defp type_to_color(:chore), do: color(:dim)
  defp type_to_color(:refactor), do: color(:magenta)
  defp type_to_color(:test), do: color(:cyan)
  defp type_to_color(_), do: ""

  # ===========================================================================
  # Output Helpers
  # ===========================================================================

  defp header(text) do
    IO.puts("")
    IO.puts("#{color(:cyan)}#{String.duplicate("=", 60)}#{reset()}")
    IO.puts("#{color(:bright)}  #{text}#{reset()}")
    IO.puts("#{color(:cyan)}#{String.duplicate("=", 60)}#{reset()}")
  end

  defp divider do
    IO.puts("#{color(:dim)}#{String.duplicate("-", 60)}#{reset()}")
  end

  defp info(text) do
    IO.puts("#{color(:dim)}#{text}#{reset()}")
  end

  defp error(text) do
    IO.puts("#{color(:red)}ERROR: #{text}#{reset()}")
  end

  defp color(:red), do: IO.ANSI.red()
  defp color(:green), do: IO.ANSI.green()
  defp color(:yellow), do: IO.ANSI.yellow()
  defp color(:blue), do: IO.ANSI.blue()
  defp color(:magenta), do: IO.ANSI.magenta()
  defp color(:cyan), do: IO.ANSI.cyan()
  defp color(:bright), do: IO.ANSI.bright()
  defp color(:dim), do: IO.ANSI.faint()

  defp reset, do: IO.ANSI.reset()
end
