defmodule Mix.Tasks.Cer.Open do
  @moduledoc """
  Open CER audit report in browser.

  ## Usage

      # Open latest report
      mix cer:open

      # Open specific report by case ID
      mix cer:open CASE-ID

  ## Examples

      mix cer:open
      mix cer:open 20251210T043442.239149Z-SUP-00014915
  """

  use Mix.Task

  @shortdoc "Open CER report in browser"

  @default_reports_dir "apps/prismatic_cer/cer_reports"

  @impl Mix.Task
  def run(args) do
    case_id =
      case args do
        [id] -> id
        [] -> find_latest_case_id()
      end

    if case_id do
      open_report(case_id)
    else
      Mix.shell().error("❌ No reports found")
      exit({:shutdown, 1})
    end
  end

  # Private functions

  defp find_latest_case_id do
    case Path.wildcard(Path.join(@default_reports_dir, "*.html")) |> Enum.sort(:desc) do
      [latest | _] -> Path.basename(latest, ".html")
      [] -> nil
    end
  end

  defp open_report(case_id) do
    html_path = Path.join(@default_reports_dir, "#{case_id}.html")

    if File.exists?(html_path) do
      Mix.shell().info("🌐 Opening report in browser...")
      abs_path = Path.expand(html_path)

      case System.cmd("open", [abs_path]) do
        {_, 0} ->
          Mix.shell().info("✅ Opened: #{case_id}")

        {output, code} ->
          Mix.shell().error("❌ Failed to open: #{output}")
          exit({:shutdown, code})
      end
    else
      Mix.shell().error("❌ Report not found: #{case_id}")
      exit({:shutdown, 1})
    end
  end
end
