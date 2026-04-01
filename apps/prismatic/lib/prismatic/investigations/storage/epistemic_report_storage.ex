defmodule Prismatic.Investigations.Storage.EpistemicReportStorage do
  @moduledoc """
  Storage operations for EpistemicReports with export capabilities.

  Provides unified interface for EpistemicReport CRUD operations with
  built-in export format generation and caching.
  """

  alias Prismatic.{Repo, Investigations.EpistemicReport}
  alias PrismaticStorage

  require Logger

  @type report_id :: Ecto.UUID.t()
  @type case_id :: Ecto.UUID.t()
  @type run_id :: Ecto.UUID.t()
  @type export_format :: EpistemicReport.export_format()

  @doc """
  Create new epistemic report.

  ## Examples

      iex> EpistemicReportStorage.create(%{
      ...>   case_id: case_id,
      ...>   run_id: run_id,
      ...>   summary: "Investigation complete",
      ...>   sections: [%{title: "Findings", content: "...", confidence: 0.9}]
      ...> })
      {:ok, %EpistemicReport{}}
  """
  @spec create(map()) :: {:ok, EpistemicReport.t()} | {:error, Ecto.Changeset.t()}
  def create(attrs) do
    result =
      %EpistemicReport{}
      |> EpistemicReport.changeset(attrs)
      |> Repo.insert()

    case result do
      {:ok, report} ->
        # Cache markdown export immediately
        :ok = cache_export(report, :markdown)
        {:ok, report}

      error ->
        error
    end
  end

  @doc """
  Get report by ID.

  ## Examples

      iex> EpistemicReportStorage.get("uuid")
      {:ok, %EpistemicReport{}}

      iex> EpistemicReportStorage.get("nonexistent")
      {:error, :not_found}
  """
  @spec get(report_id()) :: {:ok, EpistemicReport.t()} | {:error, :not_found}
  def get(id) do
    case Repo.get(EpistemicReport, id) do
      nil -> {:error, :not_found}
      report -> {:ok, report}
    end
  end

  @doc """
  Get report by run ID.

  ## Examples

      iex> EpistemicReportStorage.get_by_run(run_id)
      {:ok, %EpistemicReport{}}

      iex> EpistemicReportStorage.get_by_run("nonexistent")
      {:error, :not_found}
  """
  @spec get_by_run(run_id()) :: {:ok, EpistemicReport.t()} | {:error, :not_found}
  def get_by_run(run_id) do
    case Repo.get_by(EpistemicReport, run_id: run_id) do
      nil -> {:error, :not_found}
      report -> {:ok, report}
    end
  end

  @doc """
  Update report.

  ## Examples

      iex> EpistemicReportStorage.update(report, %{summary: "Updated summary"})
      {:ok, %EpistemicReport{}}
  """
  @spec update(EpistemicReport.t(), map()) ::
          {:ok, EpistemicReport.t()} | {:error, Ecto.Changeset.t()}
  @spec update(term(), term()) :: term()
  def update(report, attrs) do
    result =
      report
      |> EpistemicReport.changeset(attrs)
      |> Repo.update()

    case result do
      {:ok, updated_report} ->
        # Invalidate cached exports
        :ok = invalidate_cached_exports(updated_report.id)
        # Cache new markdown export
        :ok = cache_export(updated_report, :markdown)
        {:ok, updated_report}

      error ->
        error
    end
  end

  @doc """
  Export report in specified format.

  ## Examples

      iex> EpistemicReportStorage.export(report_id, :markdown)
      {:ok, "# Epistemic OSINT Report\\n..."}

      iex> EpistemicReportStorage.export(report_id, :json)
      {:ok, %{summary: "...", sections: [...]}}

      iex> EpistemicReportStorage.export(report_id, :pdf)
      {:ok, <<PDF binary data>>}
  """
  @spec export(report_id(), export_format()) ::
          {:ok, String.t() | binary() | map()} | {:error, term()}
  @spec export(term(), term()) :: term()
  def export(report_id, format) do
    # Check cache first
    cache_key = "report_export:#{report_id}:#{format}"

    case PrismaticStorage.get(:cache, cache_key) do
      {:ok, cached_content} ->
        {:ok, cached_content}

      {:error, :not_found} ->
        # Generate fresh export
        with {:ok, report} <- get(report_id) do
          content =
            case format do
              :markdown -> EpistemicReport.to_markdown(report)
              :json -> report_to_json(report)
              :html -> markdown_to_html(EpistemicReport.to_markdown(report))
              :pdf -> generate_pdf(report)
            end

          # Cache for future requests (TTL: 1 hour)
          :ok = PrismaticStorage.put(:cache, cache_key, content, ttl: :timer.hours(1))

          {:ok, content}
        end
    end
  end

  @doc """
  List reports for case.

  ## Examples

      iex> EpistemicReportStorage.list_for_case(case_id)
      [%EpistemicReport{}, ...]

      iex> EpistemicReportStorage.list_for_case(case_id, limit: 5)
      [%EpistemicReport{}, ...]
  """
  @spec list_for_case(case_id(), keyword()) :: [EpistemicReport.t()]
  def list_for_case(case_id, opts \\ []) do
    import Ecto.Query

    query =
      from(r in EpistemicReport,
        where: r.case_id == ^case_id,
        order_by: [desc: r.generated_at]
      )

    query =
      if limit = Keyword.get(opts, :limit) do
        limit(query, ^limit)
      else
        limit(query, 1000)
      end

    Repo.all(query)
  end

  @doc """
  Search reports by content.

  ## Examples

      iex> EpistemicReportStorage.search("email investigation")
      [%EpistemicReport{}, ...]
  """
  @spec search(String.t(), keyword()) :: [EpistemicReport.t()]
  def search(query, opts \\ []) do
    import Ecto.Query

    search_pattern = "%#{query}%"

    base_query =
      from(r in EpistemicReport,
        where:
          ilike(r.summary, ^search_pattern) or
            fragment("?::text ILIKE ?", r.sections, ^search_pattern),
        order_by: [desc: r.generated_at]
      )

    base_query =
      if limit = Keyword.get(opts, :limit) do
        limit(base_query, ^limit)
      else
        limit(base_query, 1000)
      end

    Repo.all(base_query)
  end

  @doc """
  Delete report and cached exports.

  ## Examples

      iex> EpistemicReportStorage.delete(report)
      {:ok, %EpistemicReport{}}
  """
  @spec delete(EpistemicReport.t()) :: {:ok, EpistemicReport.t()} | {:error, Ecto.Changeset.t()}
  def delete(report) do
    result = Repo.delete(report)

    case result do
      {:ok, deleted_report} ->
        # Clean up cached exports
        :ok = invalidate_cached_exports(deleted_report.id)
        {:ok, deleted_report}

      error ->
        error
    end
  end

  # Private Functions

  @spec cache_export(EpistemicReport.t(), export_format()) :: :ok
  defp cache_export(report, format) do
    content =
      case format do
        :markdown -> EpistemicReport.to_markdown(report)
        :json -> report_to_json(report)
        :html -> markdown_to_html(EpistemicReport.to_markdown(report))
      end

    cache_key = "report_export:#{report.id}:#{format}"

    # GOLF PHASE 3 FIX: Safe cache - don't crash if adapter not configured
    # In test environment, :cache adapter may not be available
    case PrismaticStorage.put(:cache, cache_key, content, ttl: :timer.hours(1)) do
      :ok -> :ok
      # Silently skip caching if adapter not available
      {:error, :adapter_not_found} -> :ok
      # Silently skip caching on other errors
      {:error, _reason} -> :ok
    end
  end

  @spec invalidate_cached_exports(report_id()) :: :ok
  defp invalidate_cached_exports(report_id) do
    formats = [:markdown, :json, :html, :pdf]

    Enum.each(formats, fn format ->
      cache_key = "report_export:#{report_id}:#{format}"
      PrismaticStorage.delete(:cache, cache_key)
    end)

    :ok
  end

  @spec report_to_json(EpistemicReport.t()) :: map()
  defp report_to_json(report) do
    %{
      id: report.id,
      case_id: report.case_id,
      run_id: report.run_id,
      summary: report.summary,
      sections: report.sections,
      sources: report.sources,
      risk_assessment: report.risk_assessment,
      evidence: report.evidence,
      generated_at: report.generated_at,
      metadata: report.metadata
    }
  end

  @spec markdown_to_html(String.t()) :: String.t()
  defp markdown_to_html(markdown) do
    # Simple markdown to HTML conversion
    # In production, use proper markdown library like Earmark
    markdown
    |> String.replace(~r/^# (.+)$/m, "<h1>\\1</h1>")
    |> String.replace(~r/^## (.+)$/m, "<h2>\\1</h2>")
    |> String.replace(~r/^### (.+)$/m, "<h3>\\1</h3>")
    |> String.replace(~r/\*\*(.+?)\*\*/m, "<strong>\\1</strong>")
    |> String.replace(~r/\*(.+?)\*/m, "<em>\\1</em>")
    |> String.replace(~r/\n\n/m, "</p><p>")
    |> (&"<p>#{&1}</p>").()
  end

  @spec generate_pdf(EpistemicReport.t()) :: binary()
  defp generate_pdf(report) do
    # Convert report to HTML first
    html_content = markdown_to_html(EpistemicReport.to_markdown(report))

    # Wrap in a complete HTML document with professional styling
    full_html = """
    <!DOCTYPE html>
    <html>
    <head>
        <meta charset="utf-8">
        <title>Epistemic OSINT Report - #{report.id}</title>
        <style>
            body {
                font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
                line-height: 1.6;
                max-width: 800px;
                margin: 0 auto;
                padding: 40px;
                color: #333;
            }
            h1, h2, h3 { color: #2c3e50; margin-top: 30px; }
            h1 { border-bottom: 3px solid #3498db; padding-bottom: 10px; }
            h2 { border-bottom: 1px solid #bdc3c7; padding-bottom: 5px; }
            .header { text-align: center; margin-bottom: 40px; color: #7f8c8d; }
            .confidence { background: #ecf0f1; padding: 10px; border-left: 4px solid #3498db; }
            .risk-assessment { background: #fdf2e9; padding: 15px; border: 1px solid #f39c12; border-radius: 5px; }
            .sources { background: #eafaf1; padding: 10px; border-left: 4px solid #27ae60; }
            @media print {
                body { margin: 0; padding: 20px; }
                .page-break { page-break-before: always; }
            }
        </style>
    </head>
    <body>
        <div class="header">
            <small>Generated: #{DateTime.to_iso8601(report.generated_at)} | Confidence: #{Float.round(report.confidence_score * 100, 1)}%</small>
        </div>
        #{html_content}
    </body>
    </html>
    """

    # Try to generate PDF using available services
    case try_pdf_generation(full_html) do
      {:ok, pdf_data} ->
        pdf_data

      {:error, reason} ->
        Logger.warning("PDF generation failed: #{inspect(reason)}, falling back to placeholder")
        # Return a graceful fallback message as binary
        "PDF generation temporarily unavailable. Please use HTML or Markdown export. Error: #{inspect(reason)}"
    end
  end

  # Try multiple PDF generation methods with fallback
  @spec try_pdf_generation(String.t()) :: {:ok, binary()} | {:error, term()}
  defp try_pdf_generation(html) do
    # Method 1: Try Gotenberg service if available
    case try_gotenberg_service(html) do
      {:ok, pdf} ->
        {:ok, pdf}

      {:error, _} ->
        # Method 2: Try wkhtmltopdf if installed
        case try_wkhtmltopdf(html) do
          {:ok, pdf} -> {:ok, pdf}
          {:error, reason} -> {:error, reason}
        end
    end
  end

  # Try Gotenberg (Docker-based PDF service)
  @spec try_gotenberg_service(String.t()) :: {:ok, binary()} | {:error, term()}
  defp try_gotenberg_service(html) do
    # Gotenberg service URL (commonly used for PDF generation)
    gotenberg_url = System.get_env("GOTENBERG_URL") || "http://localhost:3000"

    try do
      # Create multipart form data for Gotenberg
      form_data = [
        {"files", {"index.html", html, [{"Content-Type", "text/html"}]}}
      ]

      case Finch.build(
             :post,
             "#{gotenberg_url}/forms/chromium/convert/html",
             [{"Content-Type", "multipart/form-data"}],
             {:multipart, form_data}
           )
           |> Finch.request(Prismatic.Finch, receive_timeout: 30_000) do
        {:ok, %{status: 200, body: pdf_data}} -> {:ok, pdf_data}
        {:ok, %{status: code}} -> {:error, "Gotenberg service returned #{code}"}
        {:error, reason} -> {:error, "Gotenberg service error: #{inspect(reason)}"}
      end
    rescue
      e in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("Gotenberg service exception: #{inspect(e)}")
        {:error, "Gotenberg service exception: #{inspect(e)}"}
    end
  end

  # Try wkhtmltopdf command line tool
  @spec try_wkhtmltopdf(String.t()) :: {:ok, binary()} | {:error, term()}
  defp try_wkhtmltopdf(html) do
    try do
      # Create temporary file for HTML
      temp_html = System.tmp_dir!() |> Path.join("report_#{:rand.uniform(999_999)}.html")
      temp_pdf = System.tmp_dir!() |> Path.join("report_#{:rand.uniform(999_999)}.pdf")

      try do
        # Write HTML to temp file
        File.write!(temp_html, html)

        # Execute wkhtmltopdf
        case System.cmd(
               "wkhtmltopdf",
               [
                 "--page-size",
                 "A4",
                 "--margin-top",
                 "20mm",
                 "--margin-bottom",
                 "20mm",
                 "--margin-left",
                 "20mm",
                 "--margin-right",
                 "20mm",
                 "--print-media-type",
                 temp_html,
                 temp_pdf
               ],
               stderr_to_stdout: true
             ) do
          {_output, 0} ->
            # Read generated PDF
            pdf_data = File.read!(temp_pdf)
            {:ok, pdf_data}

          {error_output, _code} ->
            {:error, "wkhtmltopdf failed: #{error_output}"}
        end
      after
        # Cleanup temp files
        File.rm(temp_html)
        File.rm(temp_pdf)
      end
    rescue
      e in [RuntimeError, ArgumentError, ErlangError, File.Error] ->
        Logger.warning("wkhtmltopdf exception: #{inspect(e)}")
        {:error, "wkhtmltopdf exception: #{inspect(e)}"}
    end
  end
end
