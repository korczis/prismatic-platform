defmodule Prismatic.MA.Reports.ReportGenerator do
  @moduledoc """
  Generates Markdown reports from M&A due diligence data.

  Uses EEx templating for flexible report generation.
  """

  require Logger
  require EEx

  # Compile EEx template at compile time
  template_path = Path.join(__DIR__, "markdown_template.eex")
  EEx.function_from_file(:def, :render_template, template_path, [:assigns])

  @doc """
  Generate Markdown report from due diligence data.

  ## Example

      data = %{
        subject: %{name: "ORLEN", ico: "12345678", ...},
        legal: %{insolvencies: [], cases: [], ...},
        risk: %{composite: 35, ...},
        red_flags: [],
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
        sources: %{}
      }

      {:ok, markdown} = ReportGenerator.generate(data)
  """
  @spec generate(term()) :: term()
  def generate(report_data) do
    Logger.info("Generating Markdown report for: #{report_data.subject.name}")

    try do
      # Prepare assigns for template
      assigns =
        Map.merge(report_data, %{
          # Helper functions passed to template
          risk_level: &risk_level_text/1,
          source_status: &source_status/1
        })

      # Render template
      markdown = render_template(assigns)

      {:ok, markdown}
    rescue
      e ->
        Logger.error("Report generation failed: #{inspect(e)}")
        {:error, :generation_failed}
    end
  end

  @doc """
  Save report to file.

  Creates directory structure: reports/YYYY-MM-DD-company-name/
  """
  @spec save(term(), term()) :: term()
  def save(report_data, output_dir \\ "reports") do
    date_str = Calendar.strftime(report_data.generated_at, "%Y-%m-%d-%H-%M-%S")
    company_slug = slugify(report_data.subject.name)
    report_dir = Path.join([output_dir, "#{date_str}-#{company_slug}"])

    # Create directories
    File.mkdir_p!(report_dir)
    File.mkdir_p!(Path.join(report_dir, "sources"))

    # Generate markdown
    {:ok, markdown} = generate(report_data)

    # Save markdown
    md_path = Path.join(report_dir, "report.md")
    File.write!(md_path, markdown)

    # Save JSON data
    json_path = Path.join(report_dir, "report.json")
    File.write!(json_path, Jason.encode!(report_data, pretty: true))

    # Save source data
    for {source, data} <- report_data.sources do
      source_path = Path.join([report_dir, "sources", "#{source}.json"])
      File.write!(source_path, Jason.encode!(data, pretty: true))
    end

    # Save run log
    log_path = Path.join(report_dir, "run.log")

    log_content = """
    Prismatic Due Diligence Report Generation Log
    =============================================

    Subject: #{report_data.subject.name}
    IČO: #{report_data.subject.ico}
    Generated: #{DateTime.to_string(report_data.generated_at)}

    Risk Assessment:
    - Composite Score: #{report_data.risk.composite}/100
    - Risk Level: #{report_data.risk.risk_level}

    Red Flags: #{length(report_data.red_flags)}
    #{Enum.map_join(report_data.red_flags, "\n", fn flag -> "  - #{flag}" end)}

    Data Sources:
    #{Enum.map_join(report_data.sources, "\n", fn {source, result} -> "  - #{source}: #{source_status(result)}" end)}

    Output Files:
    - #{md_path}
    - #{json_path}
    - #{Path.join(report_dir, "sources/*.json")}
    """

    File.write!(log_path, log_content)

    Logger.info("Report saved to: #{report_dir}")

    {:ok, %{markdown_path: md_path, report_dir: report_dir}}
  end

  # Helper functions for template (must be public for EEx)

  @spec risk_level_text(term()) :: term()
  def risk_level_text(score) when score < 20, do: "LOW"
  @spec risk_level_text(term()) :: term()
  def risk_level_text(score) when score < 50, do: "MEDIUM"
  def risk_level_text(_score), do: "HIGH"

  def source_status({:ok, _data}), do: "✅ Success"
  def source_status({:error, reason}), do: "❌ Failed (#{inspect(reason)})"
  def source_status(_), do: "⚠️ Unknown"

  defp slugify(string) do
    string
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\s-]/, "")
    |> String.replace(~r/\s+/, "-")
    |> String.slice(0, 50)
  end
end
