defmodule PrismaticWeb.PDF.GoldenPathPDF do
  @moduledoc """
  PDF generator for Golden Path Investigation reports.

  Generates professional A4 Intelligence Reports from investigation results,
  leveraging ChromicPDF for Chrome-based PDF rendering with full UTF-8 support.

  ## Usage

      result = %{
        target: "john@example.com",
        type: "email",
        status: "completed",
        risk_level: "medium",
        key_findings: ["Finding 1", "Finding 2"],
        data_sources: [%{name: "Source 1", records: 5}]
      }

      {:ok, pdf_binary} = GoldenPathPDF.generate(result)
  """

  require Logger

  @doc """
  Generate PDF from investigation result.

  ## Parameters

    - `result` - Map containing investigation results with keys:
      - `:target` - Investigation target identifier
      - `:type` - Investigation type (email, domain, ico)
      - `:status` - Investigation status
      - `:risk_level` - Risk level (low, medium, high, critical)
      - `:key_findings` - List of key findings
      - `:data_sources` - List of data source maps

  ## Returns

    - `{:ok, pdf_binary}` - Success with raw PDF binary
    - `{:error, reason}` - Failure with error reason
  """
  @spec generate(map()) :: {:ok, binary()} | {:error, term()}
  def generate(result) when is_map(result) do
    html = render_html_report(result)
    generate_pdf_from_html(html)
  end

  def generate(_), do: {:error, :invalid_result}

  @doc """
  Generate PDF from investigation result with custom options.

  ## Options

    - `:include_evidence` - Include detailed evidence section (default: true)
    - `:include_recommendations` - Include recommendations section (default: true)
    - `:language` - Report language, :en or :cs (default: :en)
  """
  @spec generate(map(), keyword()) :: {:ok, binary()} | {:error, term()}
  def generate(result, opts) when is_map(result) do
    html = render_html_report(result, opts)
    generate_pdf_from_html(html)
  end

  # Generate PDF from HTML using ChromicPDF
  @spec generate_pdf_from_html(String.t()) :: {:ok, binary()} | {:error, term()}
  defp generate_pdf_from_html(html) do
    pdf_options = [
      print_to_pdf: %{
        # A4 paper size (210mm x 297mm = 8.27in x 11.69in)
        paperWidth: 8.27,
        paperHeight: 11.69,
        # Professional document margins
        marginTop: 0.6,
        marginBottom: 0.6,
        marginLeft: 0.5,
        marginRight: 0.5,
        # No browser header/footer
        displayHeaderFooter: false,
        # Print background colors and images
        printBackground: true,
        # Use PDF standard page size
        preferCSSPageSize: false,
        # 100% scale
        scale: 1.0
      }
    ]

    try do
      case ChromicPDF.print_to_pdf({:html, html}, pdf_options) do
        {:ok, base64_blob} when is_binary(base64_blob) ->
          case Base.decode64(base64_blob) do
            {:ok, pdf_binary} ->
              Logger.debug("Golden Path PDF generated successfully, size: #{byte_size(pdf_binary)} bytes")
              {:ok, pdf_binary}

            :error ->
              # Already raw binary
              Logger.debug("Golden Path PDF returned as raw binary, size: #{byte_size(base64_blob)} bytes")
              {:ok, base64_blob}
          end

        {:ok, %{blob: base64_blob}} when is_binary(base64_blob) ->
          case Base.decode64(base64_blob) do
            {:ok, pdf_binary} ->
              {:ok, pdf_binary}

            :error ->
              {:ok, base64_blob}
          end

        {:error, reason} ->
          Logger.error("ChromicPDF error: #{inspect(reason)}")
          {:error, reason}

        unexpected ->
          Logger.warning("Unexpected ChromicPDF response: #{inspect(unexpected)}")
          {:error, {:unexpected_response, unexpected}}
      end
    rescue
      error ->
        Logger.error("ChromicPDF exception: #{inspect(error)}")
        {:error, {:exception, error}}
    catch
      :exit, reason ->
        Logger.error("ChromicPDF exit: #{inspect(reason)}")
        {:error, {:exit, reason}}
    end
  end

  # Render HTML report with default options
  defp render_html_report(result) do
    render_html_report(result, [])
  end

  # Render HTML report with options
  defp render_html_report(result, opts) do
    include_evidence = Keyword.get(opts, :include_evidence, true)
    include_recommendations = Keyword.get(opts, :include_recommendations, true)

    report_id = generate_report_id()
    timestamp = format_timestamp(DateTime.utc_now())

    """
    <!DOCTYPE html>
    <html lang="en">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>Intelligence Report - #{safe_html(result[:target] || "Unknown")}</title>
      <style>
        #{report_css()}
      </style>
    </head>
    <body>
      <div class="report-container">
        #{render_header(result, report_id, timestamp)}
        #{render_summary(result)}
        #{render_risk_assessment(result)}
        #{render_key_findings(result)}
        #{render_data_sources(result)}
        #{if include_evidence, do: render_evidence(result), else: ""}
        #{if include_recommendations, do: render_recommendations(result), else: ""}
        #{render_footer(report_id, timestamp)}
      </div>
    </body>
    </html>
    """
  end

  # CSS styles for the report
  defp report_css do
    """
    * {
      box-sizing: border-box;
      margin: 0;
      padding: 0;
    }

    body {
      font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
      font-size: 11pt;
      line-height: 1.5;
      color: #1f2937;
      background: #ffffff;
    }

    .report-container {
      max-width: 100%;
      padding: 20px;
    }

    /* Header */
    .header {
      border-bottom: 3px solid #1e40af;
      padding-bottom: 20px;
      margin-bottom: 25px;
    }

    .header-top {
      display: flex;
      justify-content: space-between;
      align-items: flex-start;
      margin-bottom: 15px;
    }

    .classification-banner {
      background: #dc2626;
      color: white;
      padding: 8px 20px;
      font-weight: bold;
      font-size: 12pt;
      text-align: center;
      margin-bottom: 20px;
      letter-spacing: 2px;
    }

    .report-title {
      font-size: 24pt;
      font-weight: bold;
      color: #1e3a8a;
      margin-bottom: 5px;
    }

    .report-subtitle {
      font-size: 14pt;
      color: #6b7280;
    }

    .report-meta {
      background: #f3f4f6;
      padding: 15px;
      border-radius: 6px;
      margin-top: 15px;
    }

    .meta-grid {
      display: grid;
      grid-template-columns: repeat(2, 1fr);
      gap: 10px;
    }

    .meta-item {
      display: flex;
      gap: 8px;
    }

    .meta-label {
      font-weight: 600;
      color: #4b5563;
    }

    .meta-value {
      color: #1f2937;
    }

    /* Sections */
    .section {
      margin-bottom: 25px;
      page-break-inside: avoid;
    }

    .section-title {
      font-size: 14pt;
      font-weight: bold;
      color: #1e3a8a;
      border-bottom: 2px solid #e5e7eb;
      padding-bottom: 8px;
      margin-bottom: 15px;
    }

    /* Summary Box */
    .summary-box {
      background: #f8fafc;
      border: 1px solid #e2e8f0;
      border-left: 4px solid #1e40af;
      padding: 15px;
      border-radius: 4px;
    }

    .summary-text {
      font-size: 11pt;
      color: #374151;
    }

    /* Risk Assessment */
    .risk-container {
      display: flex;
      gap: 20px;
      align-items: stretch;
    }

    .risk-level-box {
      flex: 0 0 180px;
      padding: 20px;
      text-align: center;
      border-radius: 8px;
    }

    .risk-low { background: #dcfce7; border: 2px solid #16a34a; }
    .risk-medium { background: #fef3c7; border: 2px solid #d97706; }
    .risk-high { background: #fee2e2; border: 2px solid #dc2626; }
    .risk-critical { background: #dc2626; border: 2px solid #7f1d1d; color: white; }

    .risk-label {
      font-size: 10pt;
      text-transform: uppercase;
      letter-spacing: 1px;
      margin-bottom: 5px;
    }

    .risk-value {
      font-size: 20pt;
      font-weight: bold;
      text-transform: uppercase;
    }

    .risk-details {
      flex: 1;
      background: #f9fafb;
      padding: 15px;
      border-radius: 6px;
    }

    .risk-factors {
      list-style: none;
      padding: 0;
    }

    .risk-factors li {
      padding: 6px 0;
      padding-left: 20px;
      position: relative;
    }

    .risk-factors li::before {
      content: ">";
      position: absolute;
      left: 0;
      color: #6b7280;
    }

    /* Findings */
    .findings-list {
      list-style: none;
      padding: 0;
    }

    .finding-item {
      display: flex;
      align-items: flex-start;
      gap: 12px;
      padding: 12px;
      background: #f9fafb;
      border-radius: 6px;
      margin-bottom: 10px;
    }

    .finding-icon {
      flex: 0 0 24px;
      height: 24px;
      background: #1e40af;
      color: white;
      border-radius: 50%;
      display: flex;
      align-items: center;
      justify-content: center;
      font-size: 12px;
      font-weight: bold;
    }

    .finding-text {
      flex: 1;
      color: #374151;
    }

    /* Data Sources Table */
    .sources-table {
      width: 100%;
      border-collapse: collapse;
      margin-top: 10px;
    }

    .sources-table th,
    .sources-table td {
      padding: 10px 12px;
      text-align: left;
      border-bottom: 1px solid #e5e7eb;
    }

    .sources-table th {
      background: #f3f4f6;
      font-weight: 600;
      color: #374151;
      font-size: 10pt;
      text-transform: uppercase;
      letter-spacing: 0.5px;
    }

    .sources-table tr:last-child td {
      border-bottom: none;
    }

    .sources-table tr:hover td {
      background: #f9fafb;
    }

    /* Evidence Section */
    .evidence-item {
      background: #f9fafb;
      border: 1px solid #e5e7eb;
      border-radius: 6px;
      padding: 12px;
      margin-bottom: 10px;
    }

    .evidence-type {
      font-weight: 600;
      color: #1e40af;
      margin-bottom: 5px;
    }

    .evidence-content {
      color: #4b5563;
      font-size: 10pt;
    }

    /* Recommendations */
    .recommendation-item {
      display: flex;
      gap: 12px;
      padding: 12px;
      background: #eff6ff;
      border-left: 3px solid #1e40af;
      margin-bottom: 10px;
    }

    .rec-priority {
      flex: 0 0 70px;
      font-size: 9pt;
      font-weight: bold;
      text-transform: uppercase;
      padding: 4px 8px;
      border-radius: 4px;
      text-align: center;
    }

    .rec-priority-high { background: #fecaca; color: #991b1b; }
    .rec-priority-medium { background: #fde68a; color: #92400e; }
    .rec-priority-low { background: #d1fae5; color: #065f46; }

    .rec-text {
      flex: 1;
      color: #1f2937;
    }

    /* Footer */
    .footer {
      margin-top: 40px;
      padding-top: 20px;
      border-top: 2px solid #e5e7eb;
      font-size: 9pt;
      color: #6b7280;
    }

    .footer-grid {
      display: flex;
      justify-content: space-between;
    }

    .footer-disclaimer {
      margin-top: 15px;
      padding: 10px;
      background: #f9fafb;
      border-radius: 4px;
      font-style: italic;
    }

    /* Print styles */
    @media print {
      body { -webkit-print-color-adjust: exact; print-color-adjust: exact; }
      .section { page-break-inside: avoid; }
    }
    """
  end

  # Render header section
  defp render_header(result, report_id, timestamp) do
    target = safe_html(Map.get(result, :target, "Unknown Target"))
    type = safe_html(String.capitalize(to_string(Map.get(result, :type, "unknown"))))
    status = safe_html(String.capitalize(to_string(Map.get(result, :status, "unknown"))))

    """
    <div class="classification-banner">INTELLIGENCE REPORT - CONFIDENTIAL</div>

    <div class="header">
      <div class="header-top">
        <div>
          <div class="report-title">Intelligence Investigation Report</div>
          <div class="report-subtitle">Prismatic OSINT Platform</div>
        </div>
      </div>

      <div class="report-meta">
        <div class="meta-grid">
          <div class="meta-item">
            <span class="meta-label">Target:</span>
            <span class="meta-value">#{target}</span>
          </div>
          <div class="meta-item">
            <span class="meta-label">Type:</span>
            <span class="meta-value">#{type}</span>
          </div>
          <div class="meta-item">
            <span class="meta-label">Status:</span>
            <span class="meta-value">#{status}</span>
          </div>
          <div class="meta-item">
            <span class="meta-label">Report ID:</span>
            <span class="meta-value">#{report_id}</span>
          </div>
          <div class="meta-item">
            <span class="meta-label">Generated:</span>
            <span class="meta-value">#{timestamp}</span>
          </div>
          <div class="meta-item">
            <span class="meta-label">Classification:</span>
            <span class="meta-value">Confidential</span>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Render summary section
  defp render_summary(result) do
    target = safe_html(Map.get(result, :target, "Unknown"))
    type = safe_html(to_string(Map.get(result, :type, "unknown")))
    risk = safe_html(to_string(Map.get(result, :risk_level, "unknown")))

    summary_text =
      "This intelligence report presents the findings from a comprehensive OSINT investigation " <>
        "targeting #{target} (#{type}). The investigation utilized multiple data sources and " <>
        "analysis techniques to assess potential risks and gather relevant intelligence. " <>
        "Current risk assessment: #{String.upcase(risk)}."

    """
    <div class="section">
      <div class="section-title">Executive Summary</div>
      <div class="summary-box">
        <p class="summary-text">#{summary_text}</p>
      </div>
    </div>
    """
  end

  # Render risk assessment section
  defp render_risk_assessment(result) do
    risk_level = to_string(Map.get(result, :risk_level, "unknown"))
    risk_class = get_risk_class(risk_level)
    risk_score = Map.get(result, :risk_score) || calculate_risk_score(risk_level)
    risk_factors = Map.get(result, :risk_factors) || default_risk_factors(risk_level)

    factors_html =
      risk_factors
      |> Enum.map(fn factor -> "<li>#{safe_html(factor)}</li>" end)
      |> Enum.join("\n")

    """
    <div class="section">
      <div class="section-title">Risk Assessment</div>
      <div class="risk-container">
        <div class="risk-level-box #{risk_class}">
          <div class="risk-label">Risk Level</div>
          <div class="risk-value">#{String.upcase(risk_level)}</div>
          <div style="margin-top: 10px; font-size: 10pt;">Score: #{Float.round(risk_score * 100, 1)}%</div>
        </div>
        <div class="risk-details">
          <strong style="display: block; margin-bottom: 10px;">Risk Factors:</strong>
          <ul class="risk-factors">
            #{factors_html}
          </ul>
        </div>
      </div>
    </div>
    """
  end

  # Render key findings section
  defp render_key_findings(result) do
    findings = Map.get(result, :key_findings, [])

    if Enum.empty?(findings) do
      """
      <div class="section">
        <div class="section-title">Key Findings</div>
        <p style="color: #6b7280; font-style: italic;">No significant findings recorded.</p>
      </div>
      """
    else
      findings_html =
        findings
        |> Enum.with_index(1)
        |> Enum.map(fn {finding, idx} ->
          """
          <li class="finding-item">
            <div class="finding-icon">#{idx}</div>
            <div class="finding-text">#{safe_html(finding)}</div>
          </li>
          """
        end)
        |> Enum.join("\n")

      """
      <div class="section">
        <div class="section-title">Key Findings</div>
        <ul class="findings-list">
          #{findings_html}
        </ul>
      </div>
      """
    end
  end

  # Render data sources section
  defp render_data_sources(result) do
    sources = Map.get(result, :data_sources, [])

    if Enum.empty?(sources) do
      """
      <div class="section">
        <div class="section-title">Data Sources</div>
        <p style="color: #6b7280; font-style: italic;">No data sources recorded.</p>
      </div>
      """
    else
      rows_html =
        sources
        |> Enum.map(fn source ->
          name = safe_html(Map.get(source, :name, Map.get(source, "name", "Unknown")))
          records = Map.get(source, :records, Map.get(source, "records", 0))
          status = if records > 0, do: "Active", else: "No Data"

          """
          <tr>
            <td>#{name}</td>
            <td>#{records}</td>
            <td>#{status}</td>
          </tr>
          """
        end)
        |> Enum.join("\n")

      """
      <div class="section">
        <div class="section-title">Data Sources</div>
        <table class="sources-table">
          <thead>
            <tr>
              <th>Source Name</th>
              <th>Records</th>
              <th>Status</th>
            </tr>
          </thead>
          <tbody>
            #{rows_html}
          </tbody>
        </table>
      </div>
      """
    end
  end

  # Render evidence section
  defp render_evidence(result) do
    evidence = Map.get(result, :evidence) || get_default_evidence(result)

    if Enum.empty?(evidence) do
      ""
    else
      evidence_html =
        evidence
        |> Enum.map(fn item ->
          type = safe_html(Map.get(item, :type, Map.get(item, "type", "General")))
          content = safe_html(Map.get(item, :content, Map.get(item, "content", Map.get(item, :description, "No details available"))))

          """
          <div class="evidence-item">
            <div class="evidence-type">#{type}</div>
            <div class="evidence-content">#{content}</div>
          </div>
          """
        end)
        |> Enum.join("\n")

      """
      <div class="section">
        <div class="section-title">Evidence</div>
        #{evidence_html}
      </div>
      """
    end
  end

  # Render recommendations section
  defp render_recommendations(result) do
    recommendations = Map.get(result, :recommendations) || get_default_recommendations(result)

    if Enum.empty?(recommendations) do
      ""
    else
      rec_html =
        recommendations
        |> Enum.map(fn rec ->
          priority = to_string(Map.get(rec, :priority) || Map.get(rec, "priority", "medium"))
          priority_class = "rec-priority-#{priority}"
          action = safe_html(Map.get(rec, :action) || Map.get(rec, "action") || Map.get(rec, :text, "Review findings"))

          """
          <div class="recommendation-item">
            <span class="rec-priority #{priority_class}">#{String.upcase(priority)}</span>
            <span class="rec-text">#{action}</span>
          </div>
          """
        end)
        |> Enum.join("\n")

      """
      <div class="section">
        <div class="section-title">Recommendations</div>
        #{rec_html}
      </div>
      """
    end
  end

  # Render footer
  defp render_footer(report_id, timestamp) do
    """
    <div class="footer">
      <div class="footer-grid">
        <div>
          <strong>Report ID:</strong> #{report_id}<br>
          <strong>Generated:</strong> #{timestamp}
        </div>
        <div style="text-align: right;">
          <strong>Prismatic Intelligence Platform</strong><br>
          OSINT Investigation System
        </div>
      </div>
      <div class="footer-disclaimer">
        This report is generated automatically based on available open-source intelligence.
        All findings should be verified through appropriate channels before taking action.
        This document is confidential and intended for authorized recipients only.
      </div>
    </div>
    """
  end

  # Helper functions

  defp generate_report_id do
    "RPT-" <> (:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower))
  end

  defp format_timestamp(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp safe_html(nil), do: ""

  defp safe_html(text) when is_binary(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
    |> String.replace("'", "&#39;")
  end

  defp safe_html(other), do: safe_html(to_string(other))

  defp get_risk_class(risk_level) do
    case String.downcase(to_string(risk_level)) do
      "low" -> "risk-low"
      "medium" -> "risk-medium"
      "high" -> "risk-high"
      "critical" -> "risk-critical"
      _ -> "risk-medium"
    end
  end

  defp calculate_risk_score(risk_level) do
    case String.downcase(to_string(risk_level)) do
      "low" -> 0.25
      "medium" -> 0.50
      "high" -> 0.75
      "critical" -> 0.95
      _ -> 0.50
    end
  end

  defp default_risk_factors(risk_level) do
    case String.downcase(to_string(risk_level)) do
      "low" ->
        ["No significant issues identified", "Standard monitoring recommended"]

      "medium" ->
        ["Some data exposure detected", "Further investigation may be warranted", "Monitor for changes"]

      "high" ->
        ["Multiple risk indicators found", "Immediate review recommended", "Enhanced monitoring required"]

      "critical" ->
        ["Severe risk indicators present", "Immediate action required", "Executive escalation recommended"]

      _ ->
        ["Risk level not determined", "Manual review recommended"]
    end
  end

  defp get_default_evidence(result) do
    findings = Map.get(result, :key_findings, [])

    if Enum.empty?(findings) do
      []
    else
      [
        %{
          type: "Investigation Summary",
          content: "Investigation completed with #{length(findings)} key finding(s) identified."
        }
      ]
    end
  end

  defp get_default_recommendations(result) do
    risk_level = to_string(Map.get(result, :risk_level, "medium"))

    case String.downcase(risk_level) do
      "low" ->
        [
          %{priority: "low", action: "Continue standard monitoring procedures"},
          %{priority: "low", action: "Schedule periodic review in 30 days"}
        ]

      "medium" ->
        [
          %{priority: "medium", action: "Review all findings in detail"},
          %{priority: "medium", action: "Implement additional monitoring"},
          %{priority: "low", action: "Document findings for compliance records"}
        ]

      "high" ->
        [
          %{priority: "high", action: "Escalate findings to security team"},
          %{priority: "high", action: "Implement enhanced monitoring immediately"},
          %{priority: "medium", action: "Conduct follow-up investigation"}
        ]

      "critical" ->
        [
          %{priority: "high", action: "IMMEDIATE: Escalate to executive team"},
          %{priority: "high", action: "Implement emergency response procedures"},
          %{priority: "high", action: "Engage incident response team"},
          %{priority: "medium", action: "Preserve all evidence for legal review"}
        ]

      _ ->
        [%{priority: "medium", action: "Review findings and determine next steps"}]
    end
  end
end
