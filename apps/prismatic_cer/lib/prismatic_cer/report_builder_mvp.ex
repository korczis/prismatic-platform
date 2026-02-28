defmodule PrismaticCer.ReportBuilderMVP do
  @moduledoc """
  MVP Report Builder for HP4 Revenue Generation

  Rapid implementation for immediate sales capability.
  Supports all 3 products: OSINT Dossier, Corporate DD, CER-lite HR.
  """

  @doc """
  Generate report for any product type

  ## Examples

      iex> data = %{name: "Jan Novak", risk_score: 0.25}
      iex> PrismaticCer.ReportBuilderMVP.generate(:hr_screening, data)
      {:ok, %{pdf_path: "/tmp/report_123.pdf", html: "..."}}
  """
  def generate(product_type, data, opts \\ []) do
    case product_type do
      :osint_dossier -> generate_osint_dossier(data, opts)
      :corporate_dd -> generate_corporate_dd(data, opts)
      :hr_screening -> generate_hr_screening(data, opts)
    end
  end

  # OSINT Deep Dossier (9 sections, PI format)
  defp generate_osint_dossier(data, opts) do
    html = build_osint_html(data, opts)
    generate_pdf(html, "osint_dossier", opts)
  end

  # Corporate DD Engine (10 sections, investment format)
  defp generate_corporate_dd(data, opts) do
    html = build_dd_html(data, opts)
    generate_pdf(html, "corporate_dd", opts)
  end

  # CER-lite HR Screening (8 sections, HR format)
  defp generate_hr_screening(data, opts) do
    html = build_hr_html(data, opts)
    generate_pdf(html, "hr_screening", opts)
  end

  # Generate PDF using ChromicPDF
  defp generate_pdf(html, type, _opts) do
    filename = "#{type}_#{System.system_time(:millisecond)}.pdf"
    output_path = Path.join([System.tmp_dir(), filename])

    case ChromicPDF.print_to_pdf({:html, html}, output: output_path) do
      {:ok, _} -> {:ok, %{pdf_path: output_path, html: html}}
      {:error, reason} -> {:error, reason}
    end
  end

  # OSINT Dossier HTML Template
  defp build_osint_html(data, _opts) do
    """
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="UTF-8">
      <title>OSINT Deep Dossier</title>
      <style>
        body { font-family: Arial, sans-serif; margin: 20px; }
        .header { text-align: center; border-bottom: 2px solid #333; padding-bottom: 10px; }
        .section { margin: 20px 0; }
        .risk-score { background: #f0f0f0; padding: 10px; text-align: center; }
      </style>
    </head>
    <body>
      <div class="header">
        <h1>OSINT Deep Dossier Report</h1>
        <p>Generated: #{DateTime.now!("Europe/Prague")}</p>
      </div>

      <div class="section">
        <h2>1. Executive Summary</h2>
        <p><strong>Subject:</strong> #{Map.get(data, :name, "N/A")}</p>
        <div class="risk-score">
          <strong>Risk Score: #{Map.get(data, :risk_score, 0) * 100}/100</strong>
        </div>
      </div>

      <div class="section">
        <h2>2. Identity Verification</h2>
        <p>Registry matches and confidence scoring...</p>
      </div>

      <div class="section">
        <h2>3. Legal Status</h2>
        <p>Insolvency, court cases, executions...</p>
      </div>

      <div class="section">
        <h2>4. Corporate Connections</h2>
        <p>Company ownership and statutory positions...</p>
      </div>

      <div class="section">
        <h2>5. Financial Intelligence</h2>
        <p>Known assets and property records...</p>
      </div>

      <div class="section">
        <h2>6. Digital Footprint</h2>
        <p>Email analysis and social profiles...</p>
      </div>

      <div class="section">
        <h2>7. Media Monitoring</h2>
        <p>News mentions and press coverage...</p>
      </div>

      <div class="section">
        <h2>8. Risk Assessment</h2>
        <p>Detailed risk breakdown and evidence...</p>
      </div>

      <div class="section">
        <h2>9. Appendices</h2>
        <p>Source documents and evidence chain...</p>
      </div>
    </body>
    </html>
    """
  end

  # Corporate DD HTML Template
  defp build_dd_html(data, _opts) do
    """
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="UTF-8">
      <title>Corporate Due Diligence Report</title>
      <style>
        body { font-family: Arial, sans-serif; margin: 20px; }
        .header { text-align: center; border-bottom: 2px solid #333; padding-bottom: 10px; }
        .section { margin: 20px 0; }
        .dd-score { background: #e8f4fd; padding: 10px; text-align: center; border: 1px solid #0066cc; }
      </style>
    </head>
    <body>
      <div class="header">
        <h1>Corporate Due Diligence Report</h1>
        <p>Generated: #{DateTime.now!("Europe/Prague")}</p>
      </div>

      <div class="section">
        <h2>1. Executive Summary</h2>
        <p><strong>Company:</strong> #{Map.get(data, :company_name, "N/A")}</p>
        <p><strong>ICO:</strong> #{Map.get(data, :ico, "N/A")}</p>
        <div class="dd-score">
          <strong>Investment Readiness Score: #{Map.get(data, :dd_score, 0) * 100}/100</strong>
        </div>
      </div>

      <div class="section">
        <h2>2. Corporate Structure</h2>
        <p>Legal entity information and management...</p>
      </div>

      <div class="section">
        <h2>3. Regulatory Compliance</h2>
        <p>Sanctions screening and tax compliance...</p>
      </div>

      <div class="section">
        <h2>4. Legal Risk Assessment</h2>
        <p>Insolvency analysis and litigation profile...</p>
      </div>

      <div class="section">
        <h2>5. Financial Analysis</h2>
        <p>Capital structure and health indicators...</p>
      </div>

      <div class="section">
        <h2>6. Counterparty Analysis</h2>
        <p>Key relationships and business connections...</p>
      </div>

      <div class="section">
        <h2>7. Subsidiaries & Affiliates</h2>
        <p>Corporate tree and consolidated risks...</p>
      </div>

      <div class="section">
        <h2>8. ESG Assessment</h2>
        <p>Environmental, social, governance factors...</p>
      </div>

      <div class="section">
        <h2>9. Risk Matrix</h2>
        <p>Category breakdown and priorities...</p>
      </div>

      <div class="section">
        <h2>10. Appendices</h2>
        <p>Data sources and methodology...</p>
      </div>
    </body>
    </html>
    """
  end

  # HR Screening HTML Template
  defp build_hr_html(data, _opts) do
    """
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="UTF-8">
      <title>Employee Screening Report</title>
      <style>
        body { font-family: Arial, sans-serif; margin: 20px; }
        .header { text-align: center; border-bottom: 2px solid #333; padding-bottom: 10px; }
        .section { margin: 20px 0; }
        .assessment { background: #f9f9f9; padding: 15px; border-left: 4px solid #28a745; }
        .assessment.concern { border-left-color: #dc3545; }
      </style>
    </head>
    <body>
      <div class="header">
        <h1>Employee Screening Report</h1>
        <p>Generated: #{DateTime.now!("Europe/Prague")}</p>
      </div>

      <div class="section">
        <h2>1. Summary</h2>
        <p><strong>Candidate:</strong> #{Map.get(data, :name, "N/A")}</p>
        <p><strong>Position:</strong> #{Map.get(data, :position, "N/A")}</p>
        <div class="assessment">
          <strong>Overall Assessment: #{Map.get(data, :assessment, "CLEAR")}</strong><br>
          <strong>Risk Score: #{Map.get(data, :risk_score, 0) * 100}/100</strong>
        </div>
      </div>

      <div class="section">
        <h2>2. Identity Verification</h2>
        <p>Name match confidence and registry cross-reference...</p>
      </div>

      <div class="section">
        <h2>3. Legal History</h2>
        <p>Insolvency, court cases, execution proceedings...</p>
      </div>

      <div class="section">
        <h2>4. Findings Detail</h2>
        <p>Detailed findings with source attribution...</p>
      </div>

      <div class="section">
        <h2>5. Digital Profile</h2>
        <p>Email verification and social presence...</p>
      </div>

      <div class="section">
        <h2>6. Risk Assessment</h2>
        <p>Score breakdown and position suitability...</p>
      </div>

      <div class="section">
        <h2>7. Recommendation</h2>
        <p>Hiring recommendation and conditions...</p>
      </div>

      <div class="section">
        <h2>8. Compliance Attestation</h2>
        <p>CER compliance status and regulatory requirements...</p>
      </div>
    </body>
    </html>
    """
  end
end
