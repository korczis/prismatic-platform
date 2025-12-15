defmodule Mix.Tasks.Cer.Show do
  @moduledoc """
  Show details of a specific CER audit report.

  ## Usage

      # Show latest report
      mix cer:show

      # Show specific report by case ID
      mix cer:show CASE-ID

      # Show with full JSON data
      mix cer:show CASE-ID --json

  ## Examples

      mix cer:show
      mix cer:show 20251210T043442.239149Z-SUP-00014915
      mix cer:show 20251210T043442.239149Z-SUP-00014915 --json
  """

  use Mix.Task

  @shortdoc "Show CER report details"

  @default_reports_dir "apps/prismatic_cer/cer_reports"

  @impl Mix.Task
  def run(args) do
    {opts, args, _} =
      OptionParser.parse(args,
        switches: [json: :boolean],
        aliases: [j: :json]
      )

    case_id =
      case args do
        [id] -> id
        [] -> find_latest_case_id()
      end

    if case_id do
      show_report(case_id, opts)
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

  defp show_report(case_id, opts) do
    json_path = Path.join(@default_reports_dir, "#{case_id}.json")

    if File.exists?(json_path) do
      {:ok, content} = File.read(json_path)
      {:ok, data} = Jason.decode(content)

      if Map.get(opts, :json) do
        Mix.shell().info(Jason.encode!(data, pretty: true))
      else
        display_report_summary(data)
      end
    else
      Mix.shell().error("❌ Report not found: #{case_id}")
      exit({:shutdown, 1})
    end
  end

  defp display_report_summary(data) do
    result = data["result"] || %{}
    metadata = data["metadata"] || %{}

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("📋 CER AUDIT REPORT")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    # Basic info
    Mix.shell().info("🆔 Case ID: #{data["case_id"]}")
    Mix.shell().info("🏢 ICO: #{result["ico"]}")

    if result["company_name"] do
      Mix.shell().info("📄 Company: #{result["company_name"]}")
    end

    Mix.shell().info("📊 Analysis: #{data["analysis_type"]}")
    Mix.shell().info("🔍 Depth: #{result["depth"]}")
    Mix.shell().info("")

    # Risk assessment
    risk_level = result["risk_level"]
    risk_emoji = get_risk_emoji(risk_level)
    Mix.shell().info("#{risk_emoji} Risk Level: #{String.upcase(to_string(risk_level))}")
    Mix.shell().info("📈 Risk Score: #{result["risk_score"]}")

    compliant = result["compliant"]
    compliant_emoji = if compliant, do: "✅", else: "❌"
    compliant_text = if compliant, do: "Compliant", else: "Non-compliant"
    Mix.shell().info("#{compliant_emoji} Status: #{compliant_text}")
    Mix.shell().info("")

    # Company info
    if company_info = result["company_info"] do
      Mix.shell().info("━━━ Company Information ━━━")

      if status = company_info["status"] do
        Mix.shell().info("Status: #{status}")
      end

      if legal_form = company_info["legal_form"] do
        Mix.shell().info("Legal Form: #{legal_form["name"]}")
      end

      Mix.shell().info("")
    end

    # UBO intelligence
    if ubo_intel = result["ubo_intelligence"] do
      Mix.shell().info("━━━ UBO Intelligence ━━━")

      if ubo_intel["intelligence_available"] do
        Mix.shell().info("Available: ✅ Yes")

        if legal_form = ubo_intel["legal_form"] do
          Mix.shell().info("Legal Form: #{legal_form}")
        end

        if limitation = ubo_intel["limitation"] do
          Mix.shell().info("⚠️  Limitation: #{limitation}")
        end

        # Criminal records
        if hlidac = ubo_intel["hlidac_statu_intelligence"] do
          if criminal_records = hlidac["criminal_records"] do
            if criminal_records["has_records"] do
              Mix.shell().info("🚨 Criminal Records: YES (#{criminal_records["total"]})")
            else
              Mix.shell().info("Criminal Records: No")
            end
          end

          Mix.shell().info("Public Contracts: #{hlidac["contracts_count"]}")
          Mix.shell().info("Subsidies: #{hlidac["subsidies_count"]}")
        end
      else
        Mix.shell().info("Available: ❌ No")
      end

      Mix.shell().info("")
    end

    # Beneficial owners
    if beneficial_owners = result["beneficial_owners"] do
      if beneficial_owners != [] do
        Mix.shell().info("━━━ Beneficial Owners ━━━")

        Enum.each(beneficial_owners, fn owner ->
          name = owner["name"]
          percentage = owner["ownership_percentage"] || 0
          role = owner["role"] || "unknown"
          Mix.shell().info("  • #{name} (#{percentage}% - #{role})")
        end)

        Mix.shell().info("")
      end
    end

    # Risk factors
    if risk_factors = metadata["risk_factors"] do
      Mix.shell().info("━━━ Risk Factors ━━━")

      risk_factors
      |> Enum.sort_by(fn {_k, v} -> v end, :desc)
      |> Enum.each(fn {factor, score} ->
        if score > 0 do
          Mix.shell().info("  #{format_risk_bar(score)} #{factor}: #{Float.round(score, 2)}")
        end
      end)

      Mix.shell().info("")
    end

    # Sources checked
    if sources = result["sources_checked"] do
      Mix.shell().info("━━━ Data Sources Checked (#{length(sources)}) ━━━")
      Mix.shell().info(Enum.join(sources, ", "))
      Mix.shell().info("")
    end

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
  end

  defp get_risk_emoji("critical"), do: "🔴"
  defp get_risk_emoji("high"), do: "🟠"
  defp get_risk_emoji("medium"), do: "🟡"
  defp get_risk_emoji("low"), do: "🟢"
  defp get_risk_emoji("minimal"), do: "⚪"
  defp get_risk_emoji(_), do: "❓"

  defp format_risk_bar(score) when score >= 0.8, do: "████████"
  defp format_risk_bar(score) when score >= 0.6, do: "██████░░"
  defp format_risk_bar(score) when score >= 0.4, do: "████░░░░"
  defp format_risk_bar(score) when score >= 0.2, do: "██░░░░░░"
  defp format_risk_bar(_), do: "░░░░░░░░"
end
