defmodule Prismatic.Investigations.ReportExporter do
  @moduledoc """
  Export EpistemicReports to various formats.

  Supports multiple export formats for OSINT investigation reports:
  - **Markdown**: Human-readable format with rich formatting
  - **JSON**: Machine-readable structured data
  - **PDF**: Placeholder for future PDF generation (requires external service)
  - **HTML**: Web-ready format with styling

  ## Features

  - PII redaction option for sensitive data protection
  - Metadata inclusion toggle for export customization
  - Stream-based exports for large reports
  - Proper content-type headers for downloads
  - Timestamp-based filename generation

  ## Examples

      # Export to Markdown
      {:ok, markdown} = ReportExporter.export(report, :markdown)

      # Export to JSON with PII redaction
      {:ok, json} = ReportExporter.export(report, :json, redact_pii: true)

      # Export to file
      :ok = ReportExporter.export_to_file(report, :markdown, "/tmp/report.md")
  """

  alias Prismatic.Investigations.EpistemicReport

  require Logger

  @type export_format :: :markdown | :json | :pdf | :html
  @type export_opts :: [
          include_metadata: boolean(),
          include_raw_data: boolean(),
          redact_pii: boolean()
        ]

  # PII patterns for redaction
  @email_pattern ~r/[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}/
  @phone_pattern ~r/\+?[\d\s\-\(\)]{10,}/
  @ip_pattern ~r/\b(?:\d{1,3}\.){3}\d{1,3}\b/
  @ssn_pattern ~r/\b\d{3}-\d{2}-\d{4}\b/

  # ============================================================================
  # PUBLIC API
  # ============================================================================

  @doc """
  Export an EpistemicReport to the specified format.

  ## Parameters

  - `report` - The EpistemicReport struct to export
  - `format` - Export format (:markdown, :json, :pdf, :html)
  - `opts` - Export options:
    - `:include_metadata` - Include report metadata (default: true)
    - `:include_raw_data` - Include raw OSINT data (default: false)
    - `:redact_pii` - Redact personally identifiable information (default: false)

  ## Returns

  - `{:ok, binary()}` - The exported content as a string/binary
  - `{:error, term()}` - Error with reason

  ## Examples

      {:ok, content} = ReportExporter.export(report, :markdown)
      {:ok, json} = ReportExporter.export(report, :json, redact_pii: true)
  """
  @spec export(EpistemicReport.t(), export_format(), export_opts()) ::
          {:ok, binary()} | {:error, term()}
  def export(report, format, opts \\ [])

  def export(%EpistemicReport{} = report, :markdown, opts) do
    {:ok, to_markdown(report, opts)}
  end

  def export(%EpistemicReport{} = report, :json, opts) do
    {:ok, to_json(report, opts)}
  end

  def export(%EpistemicReport{} = report, :html, opts) do
    {:ok, to_html(report, opts)}
  end

  def export(%EpistemicReport{} = report, :pdf, opts) do
    alias Prismatic.Investigations.PDFExporter

    # Try PDF generation if available, otherwise return feature disabled error
    if PDFExporter.pdf_available?() do
      PDFExporter.generate_pdf(report, opts)
    else
      {:error,
       {:feature_disabled, :pdf_export,
        "PDF export requires ChromicPDF or wkhtmltopdf installation. See docs/reports/pdf-setup.md"}}
    end
  end

  def export(nil, _format, _opts) do
    {:error, :report_not_found}
  end

  def export(_report, format, _opts) do
    {:error, {:unsupported_format, format}}
  end

  @doc """
  Export an EpistemicReport to a file.

  ## Parameters

  - `report` - The EpistemicReport struct to export
  - `format` - Export format
  - `path` - Destination file path
  - `opts` - Export options (same as `export/3`)

  ## Returns

  - `:ok` - File written successfully
  - `{:error, term()}` - Error with reason

  ## Examples

      :ok = ReportExporter.export_to_file(report, :markdown, "/tmp/report.md")
  """
  @spec export_to_file(EpistemicReport.t(), export_format(), Path.t(), export_opts()) ::
          :ok | {:error, term()}
  def export_to_file(report, format, path, opts \\ []) do
    case export(report, format, opts) do
      {:ok, content} ->
        File.write(path, content)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Stream export for large reports.

  Returns an enumerable stream of content chunks for memory-efficient
  processing of large reports.

  ## Parameters

  - `report` - The EpistemicReport struct to export
  - `format` - Export format
  - `opts` - Export options

  ## Returns

  - `{:ok, Enumerable.t()}` - Stream of content chunks
  - `{:error, term()}` - Error with reason

  ## Examples

      {:ok, stream} = ReportExporter.stream_export(report, :markdown)
      Enum.each(stream, &IO.write/1)
  """
  @spec stream_export(EpistemicReport.t(), export_format(), export_opts()) ::
          {:ok, Enumerable.t()} | {:error, term()}
  def stream_export(%EpistemicReport{} = report, format, opts \\ []) do
    case export(report, format, opts) do
      {:ok, content} ->
        # Split into ~4KB chunks for streaming
        chunks =
          content
          |> String.graphemes()
          |> Enum.chunk_every(4096)
          |> Enum.map(&Enum.join/1)
          |> Stream.map(& &1)

        {:ok, chunks}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Convert an EpistemicReport to Markdown format.

  ## Parameters

  - `report` - The EpistemicReport struct
  - `opts` - Export options

  ## Returns

  A Markdown-formatted string.

  ## Examples

      markdown = ReportExporter.to_markdown(report)
  """
  @spec to_markdown(EpistemicReport.t(), export_opts()) :: String.t()
  def to_markdown(%EpistemicReport{} = report, opts \\ []) do
    redact_pii = Keyword.get(opts, :redact_pii, false)
    include_metadata = Keyword.get(opts, :include_metadata, true)

    sections = [
      render_markdown_header(report, include_metadata),
      render_markdown_summary(report, redact_pii),
      render_markdown_risk_assessment(report),
      render_markdown_evidence(report, redact_pii),
      render_markdown_sources(report),
      render_markdown_sections(report, redact_pii),
      render_markdown_footer(report)
    ]

    sections
    |> Enum.reject(&is_nil/1)
    |> Enum.join("\n\n")
    |> maybe_redact_pii(redact_pii)
  end

  @doc """
  Convert an EpistemicReport to JSON format.

  ## Parameters

  - `report` - The EpistemicReport struct
  - `opts` - Export options

  ## Returns

  A JSON-formatted string.

  ## Examples

      json = ReportExporter.to_json(report)
  """
  @spec to_json(EpistemicReport.t(), export_opts()) :: String.t()
  def to_json(%EpistemicReport{} = report, opts \\ []) do
    redact_pii = Keyword.get(opts, :redact_pii, false)
    include_metadata = Keyword.get(opts, :include_metadata, true)
    include_raw_data = Keyword.get(opts, :include_raw_data, false)

    data = build_json_structure(report, include_metadata, include_raw_data)

    json_string = Jason.encode!(data, pretty: true)

    maybe_redact_pii(json_string, redact_pii)
  end

  @doc """
  Convert an EpistemicReport to HTML format.

  ## Parameters

  - `report` - The EpistemicReport struct
  - `opts` - Export options

  ## Returns

  An HTML-formatted string.

  ## Examples

      html = ReportExporter.to_html(report)
  """
  @spec to_html(EpistemicReport.t(), export_opts()) :: String.t()
  def to_html(%EpistemicReport{} = report, opts \\ []) do
    redact_pii = Keyword.get(opts, :redact_pii, false)
    include_metadata = Keyword.get(opts, :include_metadata, true)

    html_content = """
    <!DOCTYPE html>
    <html lang="en">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>Epistemic OSINT Report - #{report.id}</title>
      <style>
        #{render_html_styles()}
      </style>
    </head>
    <body>
      <div class="container">
        #{render_html_header(report, include_metadata)}
        #{render_html_summary(report, redact_pii)}
        #{render_html_risk_assessment(report)}
        #{render_html_evidence(report, redact_pii)}
        #{render_html_sources(report)}
        #{render_html_sections(report, redact_pii)}
        #{render_html_footer()}
      </div>
    </body>
    </html>
    """

    maybe_redact_pii(html_content, redact_pii)
  end

  @doc """
  PDF export placeholder for future implementation.

  Returns `{:error, {:feature_disabled, :pdf_export, message}}` as PDF
  generation requires an external service (e.g., Chromium/Puppeteer,
  wkhtmltopdf, or a cloud PDF service).

  ## Future Implementation Notes

  Consider using:
  - ChromicPDF (Elixir wrapper for Chromium)
  - pdf_generator (wkhtmltopdf wrapper)
  - Cloud service (e.g., DocRaptor, PDF.co)

  ## Examples

      {:error, {:feature_disabled, :pdf_export, _msg}} = ReportExporter.to_pdf(report)
  """
  @spec to_pdf(EpistemicReport.t(), export_opts()) ::
          {:ok, binary()} | {:error, {:feature_disabled, atom(), String.t()}}
  def to_pdf(report, opts \\ []) do
    alias Prismatic.Investigations.PDFExporter

    if PDFExporter.pdf_available?() do
      PDFExporter.generate_pdf(report, opts)
    else
      {:error,
       {:feature_disabled, :pdf_export,
        "PDF export requires ChromicPDF or wkhtmltopdf installation. See docs/reports/pdf-setup.md"}}
    end
  end

  @doc """
  Generate a filename for the export.

  ## Parameters

  - `report` - The EpistemicReport struct
  - `format` - Export format

  ## Returns

  A filename string with timestamp.

  ## Examples

      filename = ReportExporter.generate_filename(report, :markdown)
      # => "epistemic-report-abc123-2025-11-28.md"
  """
  @spec generate_filename(EpistemicReport.t(), export_format()) :: String.t()
  def generate_filename(%EpistemicReport{} = report, format) do
    date = Date.to_iso8601(Date.utc_today())
    short_id = String.slice(report.id || "unknown", 0, 8)
    extension = format_to_extension(format)

    "epistemic-report-#{short_id}-#{date}.#{extension}"
  end

  @doc """
  Get the content type for a format.

  ## Examples

      "text/markdown" = ReportExporter.content_type_for(:markdown)
      "application/json" = ReportExporter.content_type_for(:json)
  """
  @spec content_type_for(export_format()) :: String.t()
  def content_type_for(:markdown), do: "text/markdown"
  def content_type_for(:json), do: "application/json"
  def content_type_for(:html), do: "text/html"
  def content_type_for(:pdf), do: "application/pdf"
  def content_type_for(_), do: "application/octet-stream"

  # ============================================================================
  # PRIVATE - MARKDOWN RENDERING
  # ============================================================================

  defp render_markdown_header(report, include_metadata) do
    case_info = get_case_info(report)

    header = """
    # Epistemic OSINT Report

    **Generated**: #{format_datetime(report.generated_at)}
    **Report ID**: #{report.id}
    """

    header =
      if case_info do
        header <>
          """
          **Case ID**: #{case_info.case_id}
          **Identifier**: #{case_info.identifier} (#{case_info.identifier_type})
          """
      else
        header
      end

    if include_metadata do
      confidence = format_confidence(get_in(report.metadata, ["confidence_score"]))

      header <>
        """
        **Confidence Score**: #{confidence}
        """
    else
      header
    end
  end

  defp render_markdown_summary(report, _redact_pii) do
    """
    ## Executive Summary

    #{report.summary || "No summary available."}
    """
  end

  defp render_markdown_risk_assessment(report) do
    risk = report.risk_assessment || %{}

    if risk == %{} do
      """
      ## Risk Assessment

      No risk assessment available.
      """
    else
      level = risk["level"] || Map.get(risk, :overall_risk) || "Unknown"
      score = format_risk_score(risk["score"] || Map.get(risk, :score))
      factors = risk["factors"] || Map.get(risk, :factors) || []
      mitigation = risk["mitigation"] || []

      factors_text =
        if factors == [] do
          "No specific risk factors identified."
        else
          factors
          |> Enum.with_index(1)
          |> Enum.map_join("\n", fn {factor, idx} -> "#{idx}. #{format_factor(factor)}" end)
        end

      mitigation_text =
        if mitigation == [] do
          "No mitigation recommendations."
        else
          mitigation
          |> Enum.with_index(1)
          |> Enum.map_join("\n", fn {rec, idx} -> "#{idx}. #{rec}" end)
        end

      """
      ## Risk Assessment

      **Risk Level**: #{String.upcase(to_string(level))}
      **Risk Score**: #{score}

      ### Risk Factors

      #{factors_text}

      ### Mitigation Recommendations

      #{mitigation_text}
      """
    end
  end

  defp render_markdown_evidence(report, _redact_pii) do
    evidence = report.evidence || []

    if evidence == [] do
      """
      ## Evidence

      No evidence collected.
      """
    else
      table_header =
        "| Type | Source | Severity | Details |\n|------|--------|----------|---------|"

      rows =
        evidence
        |> Enum.map(fn item ->
          type = item["type"] || Map.get(item, :type) || "Unknown"
          source = item["source"] || Map.get(item, :source) || "N/A"
          severity = item["severity"] || Map.get(item, :severity) || "N/A"
          details = truncate_string(item["description"] || Map.get(item, :details) || "...", 50)

          "| #{type} | #{source} | #{severity} | #{details} |"
        end)
        |> Enum.join("\n")

      """
      ## Evidence

      #{table_header}
      #{rows}
      """
    end
  end

  defp render_markdown_sources(report) do
    sources = report.sources || []

    if sources == [] do
      """
      ## Sources

      No sources recorded.
      """
    else
      source_list =
        sources
        |> Enum.map(fn source ->
          name = source["name"] || Map.get(source, :name) || "Unknown"
          reliability = source["reliability"] || Map.get(source, :reliability) || "Unknown"
          url = source["url"] || Map.get(source, :url)

          if url do
            "- [#{name}](#{url}) (#{reliability} reliability)"
          else
            "- #{name} (#{reliability} reliability)"
          end
        end)
        |> Enum.join("\n")

      """
      ## Sources

      #{source_list}
      """
    end
  end

  defp render_markdown_sections(report, _redact_pii) do
    sections = report.sections || []

    if sections == [] do
      nil
    else
      section_content =
        sections
        |> Enum.with_index(1)
        |> Enum.map(fn {section, idx} ->
          title = Map.get(section, "title") || Map.get(section, :title, "Section #{idx}")
          content = Map.get(section, "content") || Map.get(section, :content, "")

          confidence =
            format_confidence(Map.get(section, "confidence") || Map.get(section, :confidence))

          sources = Map.get(section, "sources") || Map.get(section, :sources, [])

          sources_text =
            if sources == [] do
              ""
            else
              "*Sources: #{Enum.join(sources, ", ")}*"
            end

          """
          ### #{idx}. #{title}

          **Confidence**: #{confidence}

          #{content}

          #{sources_text}
          """
        end)
        |> Enum.join("\n")

      """
      ## Detailed Sections

      #{section_content}
      """
    end
  end

  defp render_markdown_footer(_report) do
    """
    ---

    *Generated by Prismatic OSINT Platform*
    *Report generated at #{format_datetime(DateTime.utc_now() |> DateTime.truncate(:second))} UTC*
    """
  end

  # ============================================================================
  # PRIVATE - JSON RENDERING
  # ============================================================================

  defp build_json_structure(report, include_metadata, include_raw_data) do
    case_info = get_case_info(report)

    base = %{
      report_id: report.id,
      generated_at: format_datetime_iso(report.generated_at),
      case:
        if case_info do
          %{
            id: case_info.case_id,
            identifier: case_info.identifier,
            identifier_type: case_info.identifier_type
          }
        else
          nil
        end,
      summary: report.summary,
      risk_assessment: report.risk_assessment || %{},
      evidence: report.evidence || [],
      sources: report.sources || [],
      sections: report.sections || []
    }

    base =
      if include_metadata do
        Map.put(base, :metadata, %{
          export_timestamp: format_datetime_iso(DateTime.utc_now() |> DateTime.truncate(:second)),
          report_metadata: report.metadata || %{},
          export_formats: report.export_formats || [:markdown]
        })
      else
        base
      end

    if include_raw_data do
      Map.put(base, :raw_data, %{
        inserted_at: format_datetime_iso(report.inserted_at),
        updated_at: format_datetime_iso(report.updated_at)
      })
    else
      base
    end
  end

  # ============================================================================
  # PRIVATE - HTML RENDERING
  # ============================================================================

  defp render_html_styles do
    """
    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; line-height: 1.6; color: #333; max-width: 800px; margin: 0 auto; padding: 20px; }
    h1 { color: #1a365d; border-bottom: 2px solid #3182ce; padding-bottom: 10px; }
    h2 { color: #2c5282; margin-top: 30px; }
    h3 { color: #2d3748; }
    .header-info { background: #f7fafc; padding: 15px; border-radius: 8px; margin: 20px 0; }
    .header-info p { margin: 5px 0; }
    .risk-badge { display: inline-block; padding: 4px 12px; border-radius: 4px; font-weight: bold; }
    .risk-high { background: #fed7d7; color: #c53030; }
    .risk-medium { background: #feebc8; color: #c05621; }
    .risk-low { background: #c6f6d5; color: #276749; }
    table { width: 100%; border-collapse: collapse; margin: 20px 0; }
    th, td { border: 1px solid #e2e8f0; padding: 12px; text-align: left; }
    th { background: #edf2f7; font-weight: 600; }
    tr:nth-child(even) { background: #f7fafc; }
    .source-list { list-style: none; padding: 0; }
    .source-list li { padding: 8px 0; border-bottom: 1px solid #e2e8f0; }
    .footer { margin-top: 40px; padding-top: 20px; border-top: 1px solid #e2e8f0; color: #718096; font-size: 14px; }
    """
  end

  defp render_html_header(report, include_metadata) do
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
      <p><strong>Generated:</strong> #{escape_html(format_datetime(report.generated_at))}</p>
      <p><strong>Report ID:</strong> #{escape_html(report.id)}</p>
      #{case_html}
      #{metadata_html}
    </div>
    """
  end

  defp render_html_summary(report, _redact_pii) do
    """
    <h2>Executive Summary</h2>
    <p>#{escape_html(report.summary || "No summary available.")}</p>
    """
  end

  defp render_html_risk_assessment(report) do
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

  defp render_html_evidence(report, _redact_pii) do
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

  defp render_html_sources(report) do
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

  defp render_html_sections(report, _redact_pii) do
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
          <h3>#{idx}. #{escape_html(title)}</h3>
          <p><strong>Confidence:</strong> #{escape_html(confidence)}</p>
          <p>#{escape_html(content)}</p>
          #{sources_html}
          """
        end)
        |> Enum.join()

      """
      <h2>Detailed Sections</h2>
      #{section_html}
      """
    end
  end

  defp render_html_footer do
    """
    <div class="footer">
      <p>Generated by Prismatic OSINT Platform</p>
      <p>Report generated at #{escape_html(format_datetime(DateTime.utc_now() |> DateTime.truncate(:second)))} UTC</p>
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

  defp format_datetime_iso(nil), do: nil

  defp format_datetime_iso(%DateTime{} = dt) do
    DateTime.to_iso8601(dt)
  end

  defp format_datetime_iso(_), do: nil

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

  defp format_to_extension(:markdown), do: "md"
  defp format_to_extension(:json), do: "json"
  defp format_to_extension(:html), do: "html"
  defp format_to_extension(:pdf), do: "pdf"
  defp format_to_extension(_), do: "txt"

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

  defp maybe_redact_pii(content, false), do: content

  defp maybe_redact_pii(content, true) do
    content
    |> String.replace(@email_pattern, "[REDACTED EMAIL]")
    |> String.replace(@phone_pattern, "[REDACTED PHONE]")
    |> String.replace(@ip_pattern, "[REDACTED IP]")
    |> String.replace(@ssn_pattern, "[REDACTED SSN]")
  end
end
