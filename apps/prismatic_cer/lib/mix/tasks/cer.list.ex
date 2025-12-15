defmodule Mix.Tasks.Cer.List do
  @moduledoc """
  List CER audit reports.

  ## Usage

      # List all reports
      mix cer:list

      # List reports from today
      mix cer:list --today

      # List reports from specific date
      mix cer:list --date 2025-12-10

      # Show details
      mix cer:list --detailed

  ## Examples

      mix cer:list
      mix cer:list --today
      mix cer:list --date 2025-12-10
      mix cer:list --detailed
  """

  use Mix.Task
  require Logger

  @shortdoc "List CER audit reports"

  @default_reports_dir "apps/prismatic_cer/cer_reports"

  @impl Mix.Task
  def run(args) do
    {opts, _args, _} =
      OptionParser.parse(args,
        switches: [today: :boolean, date: :string, detailed: :boolean],
        aliases: [t: :today, d: :date, v: :detailed]
      )

    reports = find_reports(opts)

    if Enum.empty?(reports) do
      Mix.shell().info("📭 No reports found")
    else
      display_reports(reports, opts)
    end
  end

  # Private functions

  defp find_reports(opts) do
    pattern =
      cond do
        Map.get(opts, :today) ->
          today = Date.utc_today() |> Date.to_string() |> String.replace("-", "")
          "#{today}*.html"

        Map.get(opts, :date) ->
          date = Map.get(opts, :date) |> String.replace("-", "")
          "#{date}*.html"

        true ->
          "*.html"
      end

    Path.join(@default_reports_dir, pattern)
    |> Path.wildcard()
    |> Enum.sort(:desc)
    |> Enum.map(&parse_report_info/1)
  end

  defp parse_report_info(html_path) do
    json_path = String.replace(html_path, ".html", ".json")
    basename = Path.basename(html_path, ".html")

    # Parse filename: 20251210T043442.239149Z-SUP-00014915
    [timestamp_part, type_ico] = String.split(basename, "-", parts: 2)

    {type, ico} =
      case String.split(type_ico, "-", parts: 2) do
        [type, ico] -> {type, ico}
        [ico] -> {"UNK", ico}
      end

    stat = File.stat!(html_path)

    metadata =
      if File.exists?(json_path) do
        case File.read(json_path) do
          {:ok, content} ->
            case Jason.decode(content) do
              {:ok, data} ->
                result = data["result"] || %{}

                %{
                  risk_level: result["risk_level"],
                  compliant: result["compliant"],
                  company_name: result["company_name"]
                }

              _ ->
                %{}
            end

          _ ->
            %{}
        end
      else
        %{}
      end

    %{
      path: html_path,
      basename: basename,
      timestamp: timestamp_part,
      type: type,
      ico: ico,
      size: stat.size,
      modified: stat.mtime,
      metadata: metadata
    }
  end

  defp display_reports(reports, opts) do
    Mix.shell().info("📊 Found #{length(reports)} report(s)\n")

    if Map.get(opts, :detailed) do
      display_detailed(reports)
    else
      display_compact(reports)
    end
  end

  defp display_compact(reports) do
    Enum.each(reports, fn report ->
      risk_emoji =
        case report.metadata[:risk_level] do
          "critical" -> "🔴"
          "high" -> "🟠"
          "medium" -> "🟡"
          "low" -> "🟢"
          "minimal" -> "⚪"
          _ -> "❓"
        end

      compliant_emoji = if report.metadata[:compliant], do: "✅", else: "❌"

      Mix.shell().info(
        "#{risk_emoji} #{compliant_emoji} #{report.basename} (#{format_size(report.size)})"
      )

      if report.metadata[:company_name] do
        Mix.shell().info("   📄 #{report.metadata[:company_name]}")
      end
    end)
  end

  defp display_detailed(reports) do
    Enum.each(reports, fn report ->
      Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
      Mix.shell().info("📁 #{report.basename}")
      Mix.shell().info("   ICO: #{report.ico}")
      Mix.shell().info("   Type: #{report.type}")
      Mix.shell().info("   Size: #{format_size(report.size)}")
      Mix.shell().info("   Modified: #{format_datetime(report.modified)}")

      if report.metadata[:risk_level] do
        Mix.shell().info("   Risk: #{report.metadata[:risk_level]}")
      end

      if report.metadata[:compliant] != nil do
        status = if report.metadata[:compliant], do: "Compliant", else: "Non-compliant"
        Mix.shell().info("   Status: #{status}")
      end

      if report.metadata[:company_name] do
        Mix.shell().info("   Company: #{report.metadata[:company_name]}")
      end

      Mix.shell().info("")
    end)
  end

  defp format_size(bytes) when bytes < 1024, do: "#{bytes}B"
  defp format_size(bytes) when bytes < 1024 * 1024, do: "#{div(bytes, 1024)}KB"

  defp format_size(bytes),
    do: "#{Float.round(bytes / (1024 * 1024), 1)}MB"

  defp format_datetime({{year, month, day}, {hour, minute, _second}}) do
    "#{year}-#{pad(month)}-#{pad(day)} #{pad(hour)}:#{pad(minute)}"
  end

  defp pad(num) when num < 10, do: "0#{num}"
  defp pad(num), do: "#{num}"
end
