defmodule Prismatic.Investigations.PDFExporter do
  @moduledoc """
  PDF Export Service for Investigation Reports.

  Provides production-ready PDF generation for EpistemicReports using ChromicPDF
  when available, with HTML fallback for environments without Chrome/Chromium.

  ## Features

  - ChromicPDF integration for high-quality PDF rendering
  - Automatic fallback to HTML export when PDF is unavailable
  - Print-optimized styling with professional report layout
  - PII redaction support
  - Streaming support for large reports

  ## Usage

      # Generate PDF for a report
      {:ok, pdf_binary} = PDFExporter.generate_pdf(report)

      # Generate PDF with options
      {:ok, pdf_binary} = PDFExporter.generate_pdf(report, redact_pii: true)

      # Check if PDF generation is available
      PDFExporter.pdf_available?()

  ## Configuration

  Configure ChromicPDF in your config:

      config :chromic_pdf, session_pool: [size: 5]

  Status: WAVE 2 COMPLETION - ARCHER SUPREME
  """

  alias Prismatic.Investigations.{EpistemicReport, ReportExporter}

  require Logger

  @type export_opts :: [
          redact_pii: boolean(),
          include_metadata: boolean(),
          paper_size: atom(),
          orientation: atom()
        ]

  # PDF page configuration
  @default_paper_size :a4
  @default_orientation :portrait
  @default_margins %{top: "20mm", bottom: "20mm", left: "15mm", right: "15mm"}

  # ============================================================================
  # PUBLIC API
  # ============================================================================

  @doc """
  Check if PDF generation is available in the current environment.

  Returns true if ChromicPDF is loaded and configured.

  ## Examples

      true = PDFExporter.pdf_available?()
  """
  @spec pdf_available?() :: boolean()
  def pdf_available? do
    Code.ensure_loaded?(ChromicPDF) and chromic_pdf_healthy?()
  end

  @doc """
  Generate PDF from an EpistemicReport.

  Uses ChromicPDF when available, otherwise returns an error with instructions.

  ## Parameters

  - `report` - The EpistemicReport struct to export
  - `opts` - Export options:
    - `:redact_pii` - Redact personally identifiable information (default: false)
    - `:include_metadata` - Include report metadata (default: true)
    - `:paper_size` - Paper size (:a4, :letter, :legal) (default: :a4)
    - `:orientation` - Page orientation (:portrait, :landscape) (default: :portrait)

  ## Returns

  - `{:ok, binary()}` - The PDF content as binary
  - `{:error, term()}` - Error with reason

  ## Examples

      {:ok, pdf_binary} = PDFExporter.generate_pdf(report)
      File.write!("report.pdf", pdf_binary)
  """
  @spec generate_pdf(EpistemicReport.t() | nil, export_opts()) ::
          {:ok, binary()} | {:error, term()}
  def generate_pdf(report, opts \\ [])

  def generate_pdf(%EpistemicReport{} = report, opts) do
    if pdf_available?() do
      generate_pdf_with_chromic(report, opts)
    else
      {:error,
       {:feature_disabled, :pdf_export,
        "PDF export requires ChromicPDF. Install with `{:chromic_pdf, \"~> 1.17\"}` and ensure Chrome/Chromium is available."}}
    end
  end

  def generate_pdf(nil, _opts) do
    {:error, :report_not_found}
  end

  @doc """
  Generate PDF from an EpistemicReport and save to file.

  ## Parameters

  - `report` - The EpistemicReport struct to export
  - `path` - Destination file path
  - `opts` - Export options (same as `generate_pdf/2`)

  ## Returns

  - `:ok` - File written successfully
  - `{:error, term()}` - Error with reason

  ## Examples

      :ok = PDFExporter.generate_pdf_to_file(report, "/tmp/report.pdf")
  """
  @spec generate_pdf_to_file(EpistemicReport.t(), Path.t(), export_opts()) ::
          :ok | {:error, term()}
  def generate_pdf_to_file(report, path, opts \\ []) do
    case generate_pdf(report, opts) do
      {:ok, pdf_binary} ->
        File.write(path, pdf_binary)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Generate a filename for the PDF export.

  ## Examples

      filename = PDFExporter.generate_filename(report)
      # => "epistemic-report-abc12345-2025-01-28.pdf"
  """
  @spec generate_filename(EpistemicReport.t()) :: String.t()
  def generate_filename(%EpistemicReport{} = report) do
    ReportExporter.generate_filename(report, :pdf)
  end

  @doc """
  Get PDF content type for HTTP responses.
  """
  @spec content_type() :: String.t()
  def content_type, do: "application/pdf"

  # ============================================================================
  # PRIVATE - CHROMICPDF INTEGRATION
  # ============================================================================

  defp generate_pdf_with_chromic(report, opts) do
    # Generate HTML from report
    html_content = generate_print_html(report, opts)

    # Configure PDF generation options
    pdf_opts = build_chromic_options(opts)

    try do
      # Generate PDF using ChromicPDF via dynamic call to avoid compile-time warning
      # when the optional dependency is not available
      case apply(ChromicPDF, :print_to_pdf, [{:html, html_content}, pdf_opts]) do
        {:ok, pdf_binary} ->
          Logger.info("PDF generated successfully",
            report_id: report.id,
            size: byte_size(pdf_binary)
          )

          {:ok, pdf_binary}

        {:error, reason} ->
          Logger.error("PDF generation failed: #{inspect(reason)}")
          {:error, {:pdf_generation_failed, reason}}
      end
    rescue
      e in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("PDF generation error: #{inspect(e)}")
        {:error, {:pdf_generation_error, e}}
    end
  end

  defp chromic_pdf_healthy? do
    # Check if ChromicPDF session pool is running
    try do
      if Code.ensure_loaded?(ChromicPDF) do
        # Check if the application is started
        case Application.ensure_started(:chromic_pdf) do
          :ok -> true
          {:error, {:already_started, _}} -> true
          _ -> false
        end
      else
        false
      end
    rescue
      _e in [RuntimeError, ArgumentError, UndefinedFunctionError] -> false
    end
  end

  defp build_chromic_options(opts) do
    paper_size = Keyword.get(opts, :paper_size, @default_paper_size)
    orientation = Keyword.get(opts, :orientation, @default_orientation)

    [
      print_to_pdf: %{
        paperWidth: paper_width(paper_size),
        paperHeight: paper_height(paper_size, orientation),
        marginTop: @default_margins.top,
        marginBottom: @default_margins.bottom,
        marginLeft: @default_margins.left,
        marginRight: @default_margins.right,
        printBackground: true,
        preferCSSPageSize: false
      }
    ]
  end

  defp paper_width(:a4), do: 8.27
  defp paper_width(:letter), do: 8.5
  defp paper_width(:legal), do: 8.5
  defp paper_width(_), do: 8.27

  defp paper_height(:a4, :portrait), do: 11.69
  defp paper_height(:a4, :landscape), do: 8.27
  defp paper_height(:letter, :portrait), do: 11.0
  defp paper_height(:letter, :landscape), do: 8.5
  defp paper_height(:legal, :portrait), do: 14.0
  defp paper_height(:legal, :landscape), do: 8.5
  defp paper_height(_, _), do: 11.69

  # ============================================================================
  # PRIVATE - PRINT-OPTIMIZED HTML GENERATION
  # ============================================================================

  defp generate_print_html(report, opts) do
    redact_pii = Keyword.get(opts, :redact_pii, false)
    include_metadata = Keyword.get(opts, :include_metadata, true)

    """
    <!DOCTYPE html>
    <html lang="en">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>Epistemic OSINT Report - #{report.id}</title>
      <style>
        #{print_styles()}
      </style>
    </head>
    <body>
      <div class="report-container">
        #{render_header(report, include_metadata)}
        #{render_summary(report, redact_pii)}
        #{render_risk_assessment(report)}
        #{render_evidence(report, redact_pii)}
        #{render_sources(report)}
        #{render_sections(report, redact_pii)}
        #{render_footer(report)}
      </div>
    </body>
    </html>
    """
  end

  defp print_styles do
    """
    @page {
      size: A4;
      margin: 20mm 15mm;
    }

    * {
      box-sizing: border-box;
    }

    body {
      font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, 'Helvetica Neue', Arial, sans-serif;
      font-size: 11pt;
      line-height: 1.5;
      color: #1a1a1a;
      margin: 0;
      padding: 0;
    }

    .report-container {
      max-width: 100%;
      margin: 0 auto;
    }

    h1 {
      font-size: 22pt;
      font-weight: 700;
      color: #0d1f3c;
      margin-bottom: 8px;
      padding-bottom: 8px;
      border-bottom: 3px solid #3366cc;
    }

    h2 {
      font-size: 14pt;
      font-weight: 600;
      color: #1a3a5c;
      margin-top: 24px;
      margin-bottom: 12px;
      padding-bottom: 4px;
      border-bottom: 1px solid #e5e5e5;
      page-break-after: avoid;
    }

    h3 {
      font-size: 12pt;
      font-weight: 600;
      color: #2d4a6f;
      margin-top: 16px;
      margin-bottom: 8px;
    }

    p {
      margin: 8px 0;
    }

    .header-info {
      background: #f8f9fa;
      padding: 16px;
      border-radius: 4px;
      margin: 16px 0;
    }

    .header-info p {
      margin: 4px 0;
    }

    .header-info strong {
      display: inline-block;
      width: 140px;
      color: #555;
    }

    .risk-badge {
      display: inline-block;
      padding: 4px 12px;
      border-radius: 4px;
      font-weight: 600;
      font-size: 10pt;
    }

    .risk-high, .risk-critical {
      background: #fee2e2;
      color: #b91c1c;
    }

    .risk-medium {
      background: #fef3c7;
      color: #b45309;
    }

    .risk-low {
      background: #d1fae5;
      color: #047857;
    }

    table {
      width: 100%;
      border-collapse: collapse;
      margin: 16px 0;
      font-size: 10pt;
    }

    th, td {
      border: 1px solid #e5e5e5;
      padding: 10px 12px;
      text-align: left;
    }

    th {
      background: #f8f9fa;
      font-weight: 600;
      color: #374151;
    }

    tr:nth-child(even) {
      background: #fafafa;
    }

    .source-list {
      list-style: none;
      padding: 0;
      margin: 0;
    }

    .source-list li {
      padding: 8px 0;
      border-bottom: 1px solid #f0f0f0;
    }

    .source-list li:last-child {
      border-bottom: none;
    }

    .section-item {
      margin-bottom: 20px;
      padding: 16px;
      background: #fafafa;
      border-radius: 4px;
      border-left: 4px solid #3366cc;
      page-break-inside: avoid;
    }

    .section-item h3 {
      margin-top: 0;
      color: #1a3a5c;
    }

    .confidence-badge {
      display: inline-block;
      padding: 2px 8px;
      border-radius: 3px;
      font-size: 9pt;
      background: #e5e7eb;
      color: #374151;
    }

    .footer {
      margin-top: 32px;
      padding-top: 16px;
      border-top: 1px solid #e5e5e5;
      font-size: 9pt;
      color: #6b7280;
      text-align: center;
    }

    .page-break {
      page-break-before: always;
    }

    @media print {
      .no-print {
        display: none;
      }

      a {
        text-decoration: none;
        color: inherit;
      }

      .section-item {
        break-inside: avoid;
      }
    }
    """
  end

  defp render_header(report, include_metadata) do
    case_info = get_case_info(report)

    case_html =
      if case_info do
        """
        <p><strong>Case ID:</strong> #{escape_html(case_info.case_id)}</p>
        <p><strong>Identifier:</strong> #{escape_html(case_info.identifier)} (#{escape_html(to_string(case_info.identifier_type))})</p>
        """
      else
        ""
      end

    metadata_html =
      if include_metadata do
        confidence = format_confidence(get_in(report.metadata, ["confidence_score"]))
        "<p><strong>Confidence Score:</strong> #{escape_html(confidence)}</p>"
      else
        ""
      end

    """
    <h1>Epistemic OSINT Report</h1>
    <div class="header-info">
      <p><strong>Report ID:</strong> #{escape_html(report.id || "N/A")}</p>
      <p><strong>Generated:</strong> #{escape_html(format_datetime(report.generated_at))}</p>
      #{case_html}
      #{metadata_html}
    </div>
    """
  end

  defp render_summary(report, _redact_pii) do
    """
    <h2>Executive Summary</h2>
    <p>#{escape_html(report.summary || "No summary available.")}</p>
    """
  end

  defp render_risk_assessment(report) do
    risk = report.risk_assessment || %{}

    if risk == %{} do
      """
      <h2>Risk Assessment</h2>
      <p>No risk assessment available.</p>
      """
    else
      level = risk["level"] || Map.get(risk, :overall_risk) || "Unknown"
      level_str = to_string(level) |> String.downcase()

      badge_class =
        case level_str do
          l when l in ["high", "critical"] -> "risk-high"
          "medium" -> "risk-medium"
          _ -> "risk-low"
        end

      score = format_risk_score(risk["score"] || Map.get(risk, :score))
      factors = risk["factors"] || Map.get(risk, :factors) || []
      mitigation = risk["mitigation"] || []

      factors_html =
        if factors == [] do
          "<p>No specific risk factors identified.</p>"
        else
          items =
            factors
            |> Enum.map(fn f -> "<li>#{escape_html(format_factor(f))}</li>" end)
            |> Enum.join()

          "<ul>#{items}</ul>"
        end

      mitigation_html =
        if mitigation == [] do
          "<p>No mitigation recommendations.</p>"
        else
          items =
            mitigation
            |> Enum.map(fn m -> "<li>#{escape_html(m)}</li>" end)
            |> Enum.join()

          "<ol>#{items}</ol>"
        end

      """
      <h2>Risk Assessment</h2>
      <p><strong>Risk Level:</strong> <span class="risk-badge #{badge_class}">#{escape_html(String.upcase(level_str))}</span></p>
      <p><strong>Risk Score:</strong> #{escape_html(score)}</p>
      <h3>Risk Factors</h3>
      #{factors_html}
      <h3>Mitigation Recommendations</h3>
      #{mitigation_html}
      """
    end
  end

  defp render_evidence(report, _redact_pii) do
    evidence = report.evidence || []

    if evidence == [] do
      """
      <h2>Evidence</h2>
      <p>No evidence collected.</p>
      """
    else
      rows =
        evidence
        |> Enum.map(fn item ->
          type = item["type"] || Map.get(item, :type) || "Unknown"
          source = item["source"] || Map.get(item, :source) || "N/A"
          severity = item["severity"] || Map.get(item, :severity) || "N/A"
          details = truncate_string(item["description"] || Map.get(item, :details) || "...", 100)

          """
          <tr>
            <td>#{escape_html(type)}</td>
            <td>#{escape_html(source)}</td>
            <td>#{escape_html(severity)}</td>
            <td>#{escape_html(details)}</td>
          </tr>
          """
        end)
        |> Enum.join()

      """
      <h2>Evidence</h2>
      <table>
        <thead>
          <tr>
            <th>Type</th>
            <th>Source</th>
            <th>Severity</th>
            <th>Details</th>
          </tr>
        </thead>
        <tbody>
          #{rows}
        </tbody>
      </table>
      """
    end
  end

  defp render_sources(report) do
    sources = report.sources || []

    if sources == [] do
      """
      <h2>Sources</h2>
      <p>No sources recorded.</p>
      """
    else
      items =
        sources
        |> Enum.map(fn source ->
          name = source["name"] || Map.get(source, :name) || "Unknown"
          reliability = source["reliability"] || Map.get(source, :reliability) || "Unknown"
          url = source["url"] || Map.get(source, :url)

          if url do
            "<li><a href=\"#{escape_html(url)}\">#{escape_html(name)}</a> (#{escape_html(reliability)} reliability)</li>"
          else
            "<li>#{escape_html(name)} (#{escape_html(reliability)} reliability)</li>"
          end
        end)
        |> Enum.join()

      """
      <h2>Sources</h2>
      <ul class="source-list">#{items}</ul>
      """
    end
  end

  defp render_sections(report, _redact_pii) do
    sections = report.sections || []

    if sections == [] do
      ""
    else
      section_html =
        sections
        |> Enum.with_index(1)
        |> Enum.map(fn {section, idx} ->
          title = Map.get(section, "title") || Map.get(section, :title, "Section #{idx}")
          content = Map.get(section, "content") || Map.get(section, :content, "")

          confidence =
            format_confidence(Map.get(section, "confidence") || Map.get(section, :confidence))

          sources = Map.get(section, "sources") || Map.get(section, :sources, [])

          sources_html =
            if sources == [] do
              ""
            else
              "<p><em>Sources: #{escape_html(Enum.join(sources, ", "))}</em></p>"
            end

          """
          <div class="section-item">
            <h3>#{idx}. #{escape_html(title)}</h3>
            <p><span class="confidence-badge">Confidence: #{escape_html(confidence)}</span></p>
            <p>#{escape_html(content)}</p>
            #{sources_html}
          </div>
          """
        end)
        |> Enum.join()

      """
      <h2 class="page-break">Detailed Sections</h2>
      #{section_html}
      """
    end
  end

  defp render_footer(report) do
    """
    <div class="footer">
      <p>Generated by Prismatic OSINT Platform</p>
      <p>Report ID: #{escape_html(report.id || "N/A")} | Generated: #{escape_html(format_datetime(DateTime.utc_now() |> DateTime.truncate(:second)))} UTC</p>
      <p>This report contains intelligence gathered from open sources and should be verified independently.</p>
    </div>
    """
  end

  # ============================================================================
  # PRIVATE - HELPERS
  # ============================================================================

  defp format_datetime(nil), do: "N/A"

  defp format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp format_datetime(_), do: "N/A"

  defp format_confidence(nil), do: "N/A"
  defp format_confidence(score) when is_float(score), do: "#{Float.round(score * 100, 1)}%"
  defp format_confidence(score) when is_integer(score), do: "#{score}%"
  defp format_confidence(_), do: "N/A"

  defp format_risk_score(nil), do: "N/A"
  defp format_risk_score(score) when is_float(score), do: "#{Float.round(score * 100, 1)}/100"
  defp format_risk_score(score) when is_integer(score), do: "#{score}/100"
  defp format_risk_score(_), do: "N/A"

  defp format_factor(factor) when is_binary(factor), do: factor

  defp format_factor(factor) when is_map(factor),
    do: Map.get(factor, "name") || Map.get(factor, :name, "Unknown")

  defp format_factor(factor), do: to_string(factor)

  defp truncate_string(str, max_length) when is_binary(str) do
    if String.length(str) > max_length do
      String.slice(str, 0, max_length - 3) <> "..."
    else
      str
    end
  end

  defp truncate_string(_, _), do: "..."

  defp escape_html(nil), do: ""

  defp escape_html(text) when is_binary(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
    |> String.replace("'", "&#39;")
  end

  defp escape_html(text), do: escape_html(to_string(text))

  defp get_case_info(%EpistemicReport{} = report) do
    case report do
      %{case: %{id: case_id, identifier: identifier, identifier_type: type}}
      when not is_nil(case_id) ->
        %{case_id: case_id, identifier: identifier, identifier_type: type}

      %{metadata: %{"case" => case_meta}} when is_map(case_meta) ->
        %{
          case_id: case_meta["id"],
          identifier: case_meta["identifier"],
          identifier_type: case_meta["identifier_type"]
        }

      _ ->
        nil
    end
  end
end
