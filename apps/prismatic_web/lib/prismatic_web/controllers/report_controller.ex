defmodule PrismaticWeb.ReportController do
  @moduledoc """
  Report download controller for investigation reports

  Handles PDF generation and download of due diligence reports
  """
  use PrismaticWeb, :controller

  alias Prismatic.Intelligence.ReportGenerator

  @doc """
  Download investigation report as PDF

  GET /api/reports/:investigation_id/download.pdf
  """
  def download_pdf(conn, %{"investigation_id" => investigation_id}) do
    case ReportGenerator.get_report_data(investigation_id) do
      {:ok, report_data} ->
        # Generate PDF content
        pdf_content = generate_pdf_content(report_data)
        filename = "due_diligence_#{investigation_id}.pdf"

        conn
        |> put_resp_content_type("application/pdf")
        |> put_resp_header("content-disposition", "attachment; filename=\"#{filename}\"")
        |> put_resp_header("content-length", "#{byte_size(pdf_content)}")
        |> send_resp(200, pdf_content)

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Investigation report not found"})
    end
  end

  @doc """
  Preview investigation report as HTML

  GET /api/reports/:investigation_id/preview
  """
  def preview_html(conn, %{"investigation_id" => investigation_id}) do
    case ReportGenerator.get_report_data(investigation_id) do
      {:ok, report_data} ->
        html_content = render_report_html(report_data)

        conn
        |> put_resp_content_type("text/html")
        |> send_resp(200, html_content)

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Investigation report not found"})
    end
  end

  # Private functions

  defp generate_pdf_content(report_data) do
    # For demo purposes, create a simple text-based PDF placeholder
    # In production, this would use a proper PDF generation library like PuppeteerPdf
    generate_demo_pdf(report_data)
  end

  defp generate_demo_pdf(report_data) do
    """
    %PDF-1.4
    1 0 obj
    <<
    /Type /Catalog
    /Pages 2 0 R
    >>
    endobj

    2 0 obj
    <<
    /Type /Pages
    /Kids [3 0 R]
    /Count 1
    >>
    endobj

    3 0 obj
    <<
    /Type /Page
    /Parent 2 0 R
    /MediaBox [0 0 612 792]
    /Contents 4 0 R
    /Resources <<
    /Font <<
    /F1 5 0 R
    >>
    >>
    >>
    endobj

    4 0 obj
    <<
    /Length 400
    >>
    stream
    BT
    /F1 24 Tf
    50 750 Td
    (DUE DILIGENCE REPORT) Tj
    0 -50 Td
    /F1 12 Tf
    (Investigation ID: #{report_data.investigation_id}) Tj
    0 -20 Td
    (Target: #{report_data.investigation.target}) Tj
    0 -20 Td
    (Type: #{report_data.investigation.investigation_type}) Tj
    0 -20 Td
    (Generated: #{DateTime.to_string(report_data.generated_at)}) Tj
    0 -30 Td
    (RISK SCORE: #{report_data.risk_evaluation.overall_risk_score}/5.0) Tj
    0 -30 Td
    (RECOMMENDATION: #{report_data.recommendations.partnership_recommendation}) Tj
    ET
    endstream
    endobj

    5 0 obj
    <<
    /Type /Font
    /Subtype /Type1
    /BaseFont /Helvetica
    >>
    endobj

    xref
    0 6
    0000000000 65535 f
    0000000010 00000 n
    0000000053 00000 n
    0000000100 00000 n
    0000000256 00000 n
    0000000710 00000 n
    trailer
    <<
    /Size 6
    /Root 1 0 R
    >>
    startxref
    786
    %%EOF
    """
  end

  defp render_report_html(report_data) do
    """
    <!DOCTYPE html>
    <html lang="en">
    <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>Due Diligence Report - #{report_data.investigation_id}</title>
        <style>
            body { font-family: Arial, sans-serif; max-width: 800px; margin: 0 auto; padding: 20px; }
            .header { border-bottom: 2px solid #0066cc; padding-bottom: 20px; margin-bottom: 30px; }
            .section { margin-bottom: 25px; padding: 15px; border-left: 3px solid #0066cc; }
            .risk-score { font-size: 1.5em; color: #{risk_color(report_data.risk_evaluation.overall_risk_score)}; font-weight: bold; }
            .recommendation { background: #f8f9fa; padding: 15px; border-radius: 5px; font-weight: bold; }
            .metadata { color: #666; font-size: 0.9em; }
        </style>
    </head>
    <body>
        <div class="header">
            <h1>Due Diligence Investigation Report</h1>
            <div class="metadata">
                <p><strong>Investigation ID:</strong> #{report_data.investigation_id}</p>
                <p><strong>Target:</strong> #{report_data.investigation.target}</p>
                <p><strong>Type:</strong> #{String.upcase(report_data.investigation.investigation_type)}</p>
                <p><strong>Generated:</strong> #{DateTime.to_string(report_data.generated_at)}</p>
            </div>
        </div>

        <div class="section">
            <h2>Executive Summary</h2>
            <div class="risk-score">Risk Score: #{report_data.risk_evaluation.overall_risk_score}/5.0</div>
            <div class="recommendation">#{report_data.recommendations.partnership_recommendation}</div>
        </div>

        <div class="section">
            <h2>Target Profile</h2>
            <p><strong>Verification Status:</strong> #{report_data.target_profile.verification_status}</p>
            <p><strong>Entity Name:</strong> #{report_data.target_profile.basic_info.name}</p>
            <p><strong>Registration Country:</strong> #{report_data.target_profile.basic_info.registration_country}</p>
            <p><strong>Business Type:</strong> #{report_data.target_profile.basic_info.business_type}</p>
            <p><strong>Primary Industry:</strong> #{report_data.target_profile.basic_info.primary_industry}</p>
        </div>

        <div class="section">
            <h2>Business Analysis</h2>
            <p><strong>Company Structure:</strong> #{report_data.business_analysis.company_structure.structure}</p>
            <p><strong>Business Model:</strong> #{report_data.business_analysis.business_model.model}</p>
            <p><strong>Market Position:</strong> #{report_data.business_analysis.market_position.position}</p>
        </div>

        <div class="section">
            <h2>Financial Assessment</h2>
            <p><strong>Financial Standing:</strong> #{report_data.financial_assessment.financial_standing.status}</p>
            <p><strong>Credit Rating:</strong> #{report_data.financial_assessment.credit_rating}</p>
            <p><strong>Asset Evaluation:</strong> #{report_data.financial_assessment.asset_evaluation.assets}</p>
        </div>

        <div class="section">
            <h2>Risk Evaluation</h2>
            <p><strong>Overall Risk Score:</strong> <span class="risk-score">#{report_data.risk_evaluation.overall_risk_score}/5.0</span></p>
            <p><strong>Key Risk Factors:</strong></p>
            <ul>
                #{Enum.map(report_data.risk_evaluation.risk_factors, fn factor -> "<li>#{factor}</li>" end) |> Enum.join("")}
            </ul>
            <p><strong>Regulatory Risks:</strong> #{report_data.risk_evaluation.regulatory_risks.level}</p>
            <p><strong>Reputational Risks:</strong> #{report_data.risk_evaluation.reputational_risks.level}</p>
        </div>

        <div class="section">
            <h2>Compliance Status</h2>
            <p><strong>Regulatory Compliance:</strong> #{report_data.compliance_check.regulatory_compliance.status}</p>
            <p><strong>Sanctions Screening:</strong> #{report_data.compliance_check.sanctions_screening.result}</p>
            <p><strong>AML Compliance:</strong> #{report_data.compliance_check.aml_compliance.status}</p>
            <p><strong>Licensing Status:</strong> #{report_data.compliance_check.licensing_status.status}</p>
        </div>

        <div class="section">
            <h2>Recommendations</h2>
            <div class="recommendation">#{report_data.recommendations.partnership_recommendation}</div>
            <p><strong>Additional Actions Required:</strong></p>
            <ul>
                #{Enum.map(report_data.recommendations.due_diligence_actions, fn action -> "<li>#{action}</li>" end) |> Enum.join("")}
            </ul>
            <p><strong>Timeline:</strong> #{report_data.recommendations.timeline_recommendations}</p>
        </div>

        <div class="section">
            <h2>Data Sources</h2>
            <p><strong>Primary Sources:</strong> #{Enum.join(report_data.data_sources.primary_sources, ", ")}</p>
            <p><strong>Commercial Databases:</strong> #{Enum.join(report_data.data_sources.commercial_databases, ", ")}</p>
            <p><strong>OSINT Sources:</strong> #{Enum.join(report_data.data_sources.osint_sources, ", ")}</p>
        </div>

        <div style="margin-top: 50px; text-align: center; color: #666; font-size: 0.9em;">
            <p>Generated by Prismatic Intelligence Platform</p>
            <p>Report ID: #{report_data.investigation_id} | #{DateTime.to_string(report_data.generated_at)}</p>
        </div>
    </body>
    </html>
    """
  end

  defp risk_color(score) when score <= 2.0, do: "#28a745"  # green
  defp risk_color(score) when score <= 3.5, do: "#ffc107"  # yellow
  defp risk_color(_score), do: "#dc3545"                   # red
end