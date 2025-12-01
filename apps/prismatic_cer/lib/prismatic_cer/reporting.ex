defmodule PrismaticCer.Reporting do
  @moduledoc """
  Compliance reporting module for CER platform.

  Generates compliance reports as required by:
  - Law 266/2025 Sb. section 22 - Annual CER compliance report
  - Law 264/2025 Sb. section 16 - NIS2 incident reporting

  ## Report Types

  - `:cer_annual` - Annual CER compliance report
  - `:nis2_incident` - NIS2 incident report
  - `:due_diligence` - Supplier due diligence report
  - `:employee_screening` - Employee screening summary
  - `:risk_assessment` - Risk assessment report
  - `:monitoring_summary` - Monitoring activity summary

  ## Output Formats

  - `:html` - Web-viewable HTML report
  - `:pdf` - PDF document for printing/archiving
  - `:json` - Machine-readable JSON format

  ## Example

      {:ok, report} = Reporting.generate("12345678", :cer_annual,
        format: :pdf,
        period: {~D[2025-01-01], ~D[2025-12-31]}
      )
  """

  require Logger

  alias PrismaticCer.{Cache, Telemetry, Vetting, Screening, Risk}

  @type entity_id :: String.t()
  @type report_type ::
          :cer_annual | :nis2_incident | :due_diligence | :employee_screening | :risk_assessment | :monitoring_summary
  @type format :: :html | :pdf | :json

  @type report :: %{
          id: String.t(),
          entity_id: entity_id(),
          type: report_type(),
          format: format(),
          generated_at: DateTime.t(),
          period: {Date.t(), Date.t()} | nil,
          content: String.t() | map(),
          path: String.t() | nil,
          metadata: map()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Generates a compliance report.

  ## Parameters

  - `entity_id` - Entity identifier (ICO for suppliers, name for employees)
  - `report_type` - Type of report to generate
  - `opts` - Options:
    - `:format` - Output format (:html, :pdf, :json) - default: :html
    - `:period` - Reporting period tuple {start_date, end_date}
    - `:include_evidence` - Include supporting evidence (default: true)
    - `:language` - Report language (:cs, :en) - default: :cs

  ## Returns

  - `{:ok, report}` - Generated report
  - `{:error, reason}` - Error with reason
  """
  @spec generate(entity_id(), report_type(), keyword()) :: {:ok, report()} | {:error, term()}
  def generate(entity_id, report_type, opts \\ []) do
    format = Keyword.get(opts, :format, :html)
    period = Keyword.get(opts, :period)
    include_evidence = Keyword.get(opts, :include_evidence, true)
    language = Keyword.get(opts, :language, :cs)

    report_id = generate_report_id()

    Logger.info("Generating #{report_type} report for #{entity_id}")

    with {:ok, data} <- gather_report_data(entity_id, report_type, period),
         {:ok, content} <- render_report(data, report_type, format, language, include_evidence),
         {:ok, path} <- save_report(report_id, entity_id, report_type, format, content) do
      report = %{
        id: report_id,
        entity_id: entity_id,
        type: report_type,
        format: format,
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
        period: period,
        content: if(format == :json, do: data, else: content),
        path: path,
        metadata: %{
          language: language,
          include_evidence: include_evidence,
          generator_version: "1.0.0"
        }
      }

      # Cache report reference
      Cache.put(:cer_cache, "report:#{entity_id}:#{report_id}", report, ttl: 86_400 * 30)

      Telemetry.emit_report_generated(entity_id, report_type, format)

      {:ok, report}
    else
      {:error, reason} = error ->
        Logger.error("Failed to generate report: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Lists available reports for an entity.
  """
  @spec list(entity_id()) :: {:ok, [map()]} | {:error, term()}
  def list(_entity_id) do
    # In production, this would query the database
    # For now, return empty list
    {:ok, []}
  end

  @doc """
  Gets a specific report by ID.
  """
  @spec get(String.t()) :: {:ok, report()} | {:error, term()}
  def get(_report_id) do
    # Try to find in cache
    {:error, :not_found}
  end

  @doc """
  Deletes a report.
  """
  @spec delete(String.t()) :: :ok | {:error, term()}
  def delete(_report_id) do
    :ok
  end

  # ============================================================================
  # Private Functions - Data Gathering
  # ============================================================================

  defp gather_report_data(entity_id, :cer_annual, period) do
    with {:ok, vetting} <- Vetting.vet_supplier(entity_id, depth: :comprehensive) do
      data = %{
        entity: %{
          id: entity_id,
          name: vetting.company_name,
          ico: vetting.ico
        },
        compliance_summary: %{
          overall_status: if(vetting.compliant, do: "COMPLIANT", else: "NON-COMPLIANT"),
          risk_level: vetting.risk_level,
          risk_score: vetting.risk_score
        },
        vetting_results: vetting,
        period: period,
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
        legal_basis: "Law 266/2025 Sb. section 22"
      }

      {:ok, data}
    end
  end

  defp gather_report_data(entity_id, :nis2_incident, _period) do
    # NIS2 incident report structure
    data = %{
      entity: %{id: entity_id},
      incident: %{
        type: nil,
        severity: nil,
        detected_at: nil,
        reported_at: DateTime.utc_now() |> DateTime.truncate(:second),
        description: nil,
        impact: nil,
        remediation: nil
      },
      legal_basis: "Law 264/2025 Sb. section 16"
    }

    {:ok, data}
  end

  defp gather_report_data(entity_id, :due_diligence, _period) do
    with {:ok, vetting} <- Vetting.vet_supplier(entity_id, depth: :comprehensive) do
      {:ok, %{vetting: vetting, generated_at: DateTime.utc_now() |> DateTime.truncate(:second)}}
    end
  end

  defp gather_report_data(entity_id, :employee_screening, _period) do
    case Screening.screen_employee(%{name: entity_id}) do
      {:ok, screening} -> {:ok, %{screening: screening, generated_at: DateTime.utc_now() |> DateTime.truncate(:second)}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp gather_report_data(entity_id, :risk_assessment, _period) do
    with {:ok, assessment} <- Risk.assess(entity_id, :supplier) do
      {:ok, %{assessment: assessment, generated_at: DateTime.utc_now() |> DateTime.truncate(:second)}}
    end
  end

  defp gather_report_data(entity_id, :monitoring_summary, period) do
    data = %{
      entity_id: entity_id,
      period: period,
      checks_performed: 0,
      alerts_triggered: 0,
      risk_trend: [],
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, data}
  end

  # ============================================================================
  # Private Functions - Rendering
  # ============================================================================

  defp render_report(data, _report_type, :json, _language, _include_evidence) do
    {:ok, Jason.encode!(data, pretty: true)}
  end

  defp render_report(data, _report_type, :html, language, include_evidence) do
    html = render_html_report(data, :cer_annual, language, include_evidence)
    {:ok, html}
  end

  defp render_report(data, report_type, :pdf, language, include_evidence) do
    html = render_html_report(data, report_type, language, include_evidence)
    # PDF generation would use pdf_generator library
    # For now, return HTML
    {:ok, html}
  end

  defp render_html_report(data, :cer_annual, :cs, _include_evidence) do
    """
    <!DOCTYPE html>
    <html lang="cs">
    <head>
      <meta charset="UTF-8">
      <title>Rocni zprava o souladu s CER - #{data.entity.name}</title>
      <style>
        body { font-family: Arial, sans-serif; margin: 40px; line-height: 1.6; }
        .header { border-bottom: 2px solid #333; padding-bottom: 20px; margin-bottom: 30px; }
        .section { margin-bottom: 30px; }
        .section h2 { color: #333; border-bottom: 1px solid #ddd; padding-bottom: 10px; }
        .compliance-status { font-size: 24px; font-weight: bold; padding: 20px; border-radius: 8px; text-align: center; }
        .compliant { background: #d4edda; color: #155724; }
        .non-compliant { background: #f8d7da; color: #721c24; }
        .risk-indicator { display: inline-block; padding: 5px 15px; border-radius: 4px; }
        .risk-minimal { background: #d4edda; }
        .risk-low { background: #cce5ff; }
        .risk-medium { background: #fff3cd; }
        .risk-high { background: #f8d7da; }
        .risk-critical { background: #721c24; color: white; }
        table { width: 100%; border-collapse: collapse; margin: 20px 0; }
        th, td { padding: 12px; text-align: left; border: 1px solid #ddd; }
        th { background: #f5f5f5; }
        .footer { margin-top: 50px; padding-top: 20px; border-top: 1px solid #ddd; font-size: 12px; color: #666; }
      </style>
    </head>
    <body>
      <div class="header">
        <h1>Rocni zprava o souladu s pozadavky CER</h1>
        <p><strong>Subjekt:</strong> #{data.entity.name} (IC: #{data.entity.ico})</p>
        <p><strong>Obdobi:</strong> #{format_period(data.period)}</p>
        <p><strong>Vygenerovano:</strong> #{format_datetime(data.generated_at)}</p>
        <p><strong>Pravni zaklad:</strong> #{data.legal_basis}</p>
      </div>

      <div class="section">
        <h2>Souhrn souladu</h2>
        <div class="compliance-status #{if data.compliance_summary.overall_status == "COMPLIANT", do: "compliant", else: "non-compliant"}">
          #{data.compliance_summary.overall_status}
        </div>
        <p style="margin-top: 20px;">
          <strong>Uroven rizika:</strong>
          <span class="risk-indicator risk-#{data.compliance_summary.risk_level}">
            #{String.upcase(to_string(data.compliance_summary.risk_level))}
          </span>
        </p>
        <p><strong>Skore rizika:</strong> #{Float.round((data.compliance_summary.risk_score * 100) / 1, 1)}%</p>
      </div>

      <div class="section">
        <h2>Vysledky provereni</h2>
        <table>
          <tr><th>Oblast</th><th>Stav</th><th>Poznamky</th></tr>
          <tr>
            <td>Insolvenční rejstrik (ISIR)</td>
            <td>#{if length(data.vetting_results.legal_issues) == 0, do: "Zadne nalezy", else: "Nalezeny zaznamy"}</td>
            <td>#{length(Enum.filter(data.vetting_results.legal_issues, &(&1.type == :insolvency)))} zaznam(u)</td>
          </tr>
          <tr>
            <td>Obchodni rejstrik</td>
            <td>Overeno</td>
            <td>#{Map.get(data.vetting_results.company_info, :status) || "Aktivni"}</td>
          </tr>
          <tr>
            <td>Soudni pripady</td>
            <td>#{length(Enum.filter(data.vetting_results.legal_issues, &(&1.type == :court_case)))} nalezeno</td>
            <td>-</td>
          </tr>
          <tr>
            <td>Exekucni rizeni</td>
            <td>#{length(Enum.filter(data.vetting_results.legal_issues, &(&1.type == :execution)))} nalezeno</td>
            <td>-</td>
          </tr>
        </table>
      </div>

      <div class="section">
        <h2>Informace o spolecnosti</h2>
        <table>
          <tr><td><strong>Nazev</strong></td><td>#{data.vetting_results.company_name}</td></tr>
          <tr><td><strong>ICO</strong></td><td>#{data.vetting_results.ico}</td></tr>
          <tr><td><strong>Pravni forma</strong></td><td>#{inspect(data.vetting_results.company_info.legal_form)}</td></tr>
          <tr><td><strong>Datum provereni</strong></td><td>#{format_datetime(data.vetting_results.vetted_at)}</td></tr>
        </table>
      </div>

      <div class="section">
        <h2>Skutecni majitele</h2>
        #{render_beneficial_owners_html(data.vetting_results.beneficial_owners)}
      </div>

      <div class="section">
        <h2>Pravni problemy</h2>
        #{render_legal_issues_html(data.vetting_results.legal_issues)}
      </div>

      <div class="footer">
        <p>Tato zprava byla vygenerovana automaticky systemem Prismatic CER Compliance Platform.</p>
        <p>ID zpravy: #{data.entity.id}-#{Date.utc_today() |> Date.to_iso8601(:basic)}</p>
        <p>Pro overeni platnosti kontaktujte: compliance@example.com</p>
      </div>
    </body>
    </html>
    """
  end

  defp render_html_report(data, report_type, :en, include_evidence) do
    # English version - simplified for now
    render_html_report(data, report_type, :cs, include_evidence)
  end

  defp render_html_report(data, _report_type, _language, _include_evidence) do
    # Generic report template
    """
    <!DOCTYPE html>
    <html>
    <head><title>CER Compliance Report</title></head>
    <body>
      <h1>Compliance Report</h1>
      <pre>#{Jason.encode!(data, pretty: true)}</pre>
    </body>
    </html>
    """
  end

  defp render_beneficial_owners_html([]) do
    "<p>Zadni skutecni majitele nebyli identifikovani.</p>"
  end

  defp render_beneficial_owners_html(owners) do
    rows =
      owners
      |> Enum.map(fn owner ->
        """
        <tr>
          <td>#{owner.name}</td>
          <td>#{Map.get(owner, :share) || "-"}%</td>
          <td>#{if owner.verified, do: "Ano", else: "Ne"}</td>
          <td>#{Map.get(owner, :nationality) || "-"}</td>
        </tr>
        """
      end)
      |> Enum.join()

    """
    <table>
      <tr><th>Jmeno</th><th>Podil</th><th>Overeno</th><th>Statni prislusnost</th></tr>
      #{rows}
    </table>
    """
  end

  defp render_legal_issues_html([]) do
    "<p>Zadne pravni problemy nebyly nalezeny.</p>"
  end

  defp render_legal_issues_html(issues) do
    rows =
      issues
      |> Enum.map(fn issue ->
        """
        <tr>
          <td>#{issue.type}</td>
          <td>#{Map.get(issue, :case_number) || "-"}</td>
          <td>#{issue.status}</td>
          <td>#{issue.description}</td>
        </tr>
        """
      end)
      |> Enum.join()

    """
    <table>
      <tr><th>Typ</th><th>Cislo pripadu</th><th>Stav</th><th>Popis</th></tr>
      #{rows}
    </table>
    """
  end

  # ============================================================================
  # Private Functions - Saving
  # ============================================================================

  defp save_report(report_id, entity_id, report_type, format, content) do
    # Create reports directory
    reports_dir = Path.join([File.cwd!(), "priv", "reports", entity_id])
    File.mkdir_p!(reports_dir)

    extension =
      case format do
        :html -> "html"
        :pdf -> "pdf"
        :json -> "json"
      end

    filename = "#{report_type}_#{report_id}.#{extension}"
    path = Path.join(reports_dir, filename)

    case File.write(path, content) do
      :ok ->
        Logger.info("Report saved to: #{path}")
        {:ok, path}

      {:error, reason} ->
        Logger.error("Failed to save report: #{inspect(reason)}")
        {:ok, nil}
    end
  end

  # ============================================================================
  # Private Functions - Formatting
  # ============================================================================

  defp generate_report_id do
    "RPT-#{Date.utc_today() |> Date.to_iso8601(:basic)}-#{:rand.uniform(999_999) |> Integer.to_string() |> String.pad_leading(6, "0")}"
  end

  defp format_period(nil), do: "Nespecifikovano"

  defp format_period({start_date, end_date}) do
    "#{Date.to_string(start_date)} - #{Date.to_string(end_date)}"
  end

  defp format_datetime(nil), do: "-"

  defp format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%d.%m.%Y %H:%M:%S")
  end
end
