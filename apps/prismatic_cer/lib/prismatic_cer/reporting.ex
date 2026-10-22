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

  alias PrismaticCer.{Cache, Risk, Screening, Telemetry, Vetting}

  require Logger

  @type entity_id :: String.t()
  @type report_type ::
          :cer_annual
          | :nis2_incident
          | :due_diligence
          | :employee_screening
          | :risk_assessment
          | :monitoring_summary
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
      # For PDF format, don't store binary content in struct (use file path instead)
      # For JSON, store the data; for HTML, store the HTML string
      stored_content =
        case format do
          :json -> data
          # PDF binary stored in file only
          :pdf -> nil
          :html -> content
        end

      report = %{
        id: report_id,
        entity_id: entity_id,
        type: report_type,
        format: format,
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
        period: period,
        content: stored_content,
        path: path,
        metadata: %{
          language: language,
          include_evidence: include_evidence,
          generator_version: "2.0.0",
          pdf_size_bytes: if(format == :pdf and is_binary(content), do: byte_size(content))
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
      {:ok, screening} ->
        {:ok,
         %{screening: screening, generated_at: DateTime.utc_now() |> DateTime.truncate(:second)}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp gather_report_data(entity_id, :risk_assessment, _period) do
    with {:ok, assessment} <- Risk.assess(entity_id, :supplier) do
      {:ok,
       %{assessment: assessment, generated_at: DateTime.utc_now() |> DateTime.truncate(:second)}}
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
    # Convert period tuple to serializable format for JSON
    json_safe_data = convert_to_json_safe(data)
    {:ok, Jason.encode!(json_safe_data, pretty: true)}
  end

  defp render_report(data, _report_type, :html, language, include_evidence) do
    html = render_html_report(data, :cer_annual, language, include_evidence)
    {:ok, html}
  end

  defp render_report(data, report_type, :pdf, language, include_evidence) do
    html = render_html_report(data, report_type, language, include_evidence)

    # Generate PDF using ChromicPDF (Chrome-based, full UTF-8/Czech support)
    case generate_pdf_from_html(html) do
      {:ok, pdf_binary} ->
        {:ok, pdf_binary}

      {:error, reason} ->
        Logger.error("PDF generation failed: #{inspect(reason)}, falling back to HTML")
        # Fallback to HTML if PDF generation fails
        {:error, {:pdf_generation_failed, reason}}
    end
  end

  # Convert data structures to JSON-safe format
  # Handles tuples, DateTime, Date, and nested structures
  defp convert_to_json_safe(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp convert_to_json_safe(%Date{} = d), do: Date.to_iso8601(d)
  defp convert_to_json_safe(%NaiveDateTime{} = ndt), do: NaiveDateTime.to_iso8601(ndt)

  defp convert_to_json_safe(data) when is_struct(data) do
    # Convert structs to maps first, then process recursively
    data
    |> Map.from_struct()
    |> convert_to_json_safe()
  end

  defp convert_to_json_safe(data) when is_map(data) do
    data
    |> Map.new(fn {k, v} -> {k, convert_to_json_safe(v)} end)
  end

  defp convert_to_json_safe({start_date, end_date})
       when is_struct(start_date, Date) and is_struct(end_date, Date) do
    %{start_date: Date.to_iso8601(start_date), end_date: Date.to_iso8601(end_date)}
  end

  defp convert_to_json_safe(tuple) when is_tuple(tuple) do
    # Convert tuples to lists for JSON serialization
    tuple
    |> Tuple.to_list()
    |> Enum.map(&convert_to_json_safe/1)
  end

  defp convert_to_json_safe(list) when is_list(list) do
    Enum.map(list, &convert_to_json_safe/1)
  end

  defp convert_to_json_safe(other), do: other

  # Generate PDF from HTML using ChromicPDF
  # Supports Czech characters (UTF-8) with proper font embedding
  @spec generate_pdf_from_html(String.t()) :: {:ok, binary()} | {:error, term()}
  defp generate_pdf_from_html(html) do
    pdf_options = [
      # Print options for professional document output
      print_to_pdf: %{
        # A4 paper size (standard for Czech documents)
        paperWidth: 8.27,
        paperHeight: 11.69,
        # Margins in inches (professional document margins)
        marginTop: 0.5,
        marginBottom: 0.5,
        marginLeft: 0.5,
        marginRight: 0.5,
        # Enable header/footer rendering from HTML @page CSS
        displayHeaderFooter: false,
        # Print background colors and images
        printBackground: true,
        # Prefer CSS page-break settings
        preferCSSPageSize: false,
        # Scale (1.0 = 100%)
        scale: 1.0
      }
    ]

    try do
      case ChromicPDF.print_to_pdf({:html, html}, pdf_options) do
        # ChromicPDF returns Base64-encoded string when no output: option is given
        {:ok, base64_blob} when is_binary(base64_blob) ->
          # Decode Base64 to raw PDF binary
          case Base.decode64(base64_blob) do
            {:ok, pdf_binary} ->
              Logger.debug("PDF generated successfully, size: #{byte_size(pdf_binary)} bytes")
              {:ok, pdf_binary}

            :error ->
              # If it's not Base64, assume it's already raw binary (shouldn't happen but defensive)
              Logger.debug("PDF returned as raw binary, size: #{byte_size(base64_blob)} bytes")
              {:ok, base64_blob}
          end

        {:ok, %{blob: base64_blob}} when is_binary(base64_blob) ->
          # Handle blob wrapper format
          case Base.decode64(base64_blob) do
            {:ok, pdf_binary} ->
              Logger.debug(
                "PDF generated successfully (blob), size: #{byte_size(pdf_binary)} bytes"
              )

              {:ok, pdf_binary}

            :error ->
              {:ok, base64_blob}
          end

        {:error, reason} ->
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
        <p><strong>Skore rizika:</strong> #{Float.round(data.compliance_summary.risk_score * 100 / 1, 1)}%</p>
      </div>

      <div class="section">
        <h2>Vysledky provereni</h2>
        <table>
          <tr><th>Oblast</th><th>Stav</th><th>Poznamky</th></tr>
          <tr>
            <td>Insolvenční rejstrik (ISIR)</td>
            <td>#{if data.vetting_results.legal_issues == [], do: "Zadne nalezy", else: "Nalezeny zaznamy"}</td>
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
      |> Enum.map_join(fn owner ->
        """
        <tr>
          <td>#{owner.name}</td>
          <td>#{Map.get(owner, :share) || "-"}%</td>
          <td>#{if owner.verified, do: "Ano", else: "Ne"}</td>
          <td>#{Map.get(owner, :nationality) || "-"}</td>
        </tr>
        """
      end)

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
      |> Enum.map_join(fn issue ->
        """
        <tr>
          <td>#{issue.type}</td>
          <td>#{Map.get(issue, :case_number) || "-"}</td>
          <td>#{issue.status}</td>
          <td>#{issue.description}</td>
        </tr>
        """
      end)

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

  # ============================================================================
  # Public Functions - REST API Support
  # ============================================================================

  @doc """
  List reports with filtering and pagination.

  ## Examples

      iex> list_reports(%{ico: "12345678", type: :cer_annual, limit: 20, page: 1})
      {:ok, %{results: [...], total: 42}}
  """
  def list_reports(params) do
    # For now, simulate with ETS cache lookup
    # In production, this would query a PostgreSQL reports table
    cache_key = "reports:#{Map.get(params, :ico, "all")}"

    case Cache.get(:cer_cache, cache_key) do
      {:ok, cached_reports} when is_list(cached_reports) ->
        filtered_reports = filter_reports(cached_reports, params)
        paginated = paginate_reports(filtered_reports, params)
        {:ok, paginated}

      _ ->
        # Return empty result set if no cached reports
        {:ok, %{results: [], total: 0}}
    end
  end

  @doc """
  Get specific report by ID.

  ## Examples

      iex> get_report("RPT-20251207-123456")
      {:ok, %{id: "RPT-20251207-123456", ...}}
  """
  def get_report(report_id) do
    # Look for report in cache first, then filesystem
    case Cache.get(:cer_cache, "report:#{report_id}") do
      {:ok, report} ->
        {:ok, report}

      _ ->
        # Try to reconstruct from filesystem
        case find_report_file(report_id) do
          {:ok, report} ->
            # Cache for future requests
            Cache.put(:cer_cache, "report:#{report_id}", report, ttl: 6 * 60 * 60)
            {:ok, report}

          :not_found ->
            {:error, :not_found}
        end
    end
  end

  @doc """
  Delete report by ID.

  ## Examples

      iex> delete_report("RPT-20251207-123456")
      {:ok, %{id: "RPT-20251207-123456"}}
  """
  def delete_report(report_id) do
    with {:ok, report} <- get_report(report_id) do
      # Remove from cache
      Cache.delete(:cer_cache, "report:#{report_id}")
      Cache.delete(:cer_cache, "report_status:#{report_id}")

      # Remove files
      case report.path do
        nil ->
          :ok

        path when is_binary(path) ->
          File.rm(path)
          :ok
      end

      # Update reports list cache
      update_reports_cache_after_delete(report)

      {:ok, report}
    end
  end

  @doc """
  Get report generation status.

  ## Examples

      iex> get_report_status("RPT-20251207-123456")
      {:ok, %{id: "RPT-20251207-123456", status: "generating", progress: 75}}
  """
  def get_report_status(report_id) do
    case Cache.get(:cer_cache, "report_status:#{report_id}") do
      {:ok, status} ->
        {:ok, status}

      _ ->
        # Check if report exists and is completed
        case get_report(report_id) do
          {:ok, _report} ->
            status = %{
              id: report_id,
              status: "completed",
              progress: 100,
              estimated_completion: nil,
              error: nil
            }

            {:ok, status}

          {:error, :not_found} ->
            {:error, :not_found}
        end
    end
  end

  @doc """
  Get report file in specific format.

  ## Examples

      iex> get_report_file("RPT-20251207-123456", :pdf)
      {:ok, "/path/to/report.pdf", "application/pdf"}
  """
  def get_report_file(report_id, format) do
    with {:ok, report} <- get_report(report_id) do
      case {report.format, format} do
        {same, same} ->
          # Requested format matches generated format
          content_type = get_content_type(format)
          {:ok, report.path, content_type}

        {_, requested_format} ->
          # Try to find alternative format file
          case find_report_file_by_format(report_id, requested_format) do
            {:ok, file_path} ->
              content_type = get_content_type(requested_format)
              {:ok, file_path, content_type}

            :not_found ->
              {:error, :format_not_available}
          end
      end
    end
  end

  # ============================================================================
  # Private Functions - REST API Support
  # ============================================================================

  defp filter_reports(reports, params) do
    reports
    |> filter_by_ico(Map.get(params, :ico))
    |> filter_by_type(Map.get(params, :type))
  end

  defp filter_by_ico(reports, nil), do: reports

  defp filter_by_ico(reports, ico) do
    Enum.filter(reports, &(&1.entity_id == ico))
  end

  defp filter_by_type(reports, nil), do: reports

  defp filter_by_type(reports, type) do
    Enum.filter(reports, &(&1.type == type))
  end

  defp paginate_reports(reports, params) do
    limit = Map.get(params, :limit, 20)
    page = Map.get(params, :page, 1)
    offset = (page - 1) * limit

    paginated_results =
      reports
      |> Enum.sort_by(& &1.generated_at, {:desc, DateTime})
      |> Enum.drop(offset)
      |> Enum.take(limit)

    %{
      results: paginated_results,
      total: length(reports)
    }
  end

  defp find_report_file(report_id) do
    # Look for report files in filesystem using GitTrees O(1) lookup
    reports_base = Path.join([File.cwd!(), "priv", "reports"])

    {:ok, files} = PrismaticCore.GitTrees.list_files(reports_base)

    # Filter for files matching report_id
    matching_file =
      Enum.find(files, fn file ->
        String.contains?(file, report_id)
      end)

    case matching_file do
      nil ->
        :not_found

      file ->
        file_path = Path.join(reports_base, file)
        # Found file, reconstruct report metadata
        report = %{
          id: report_id,
          entity_id: extract_entity_id_from_path(file_path),
          type: extract_report_type_from_path(file_path),
          format: extract_format_from_path(file_path),
          generated_at: get_file_timestamp(file_path),
          period: nil,
          path: file_path,
          content: nil,
          metadata: %{}
        }

        {:ok, report}
    end
  end

  defp find_report_file_by_format(report_id, format) do
    extension =
      case format do
        :html -> ".html"
        :pdf -> ".pdf"
        :json -> ".json"
        _ -> ".#{format}"
      end

    reports_base = Path.join([File.cwd!(), "priv", "reports"])

    {:ok, files} = PrismaticCore.GitTrees.list_files(reports_base, extension: extension)

    # Filter for files matching report_id
    matching_file =
      Enum.find(files, fn file ->
        String.contains?(file, report_id)
      end)

    case matching_file do
      nil -> :not_found
      file -> {:ok, Path.join(reports_base, file)}
    end
  end

  defp extract_entity_id_from_path(file_path) do
    file_path
    |> Path.dirname()
    |> Path.basename()
  end

  defp extract_report_type_from_path(file_path) do
    filename = Path.basename(file_path, Path.extname(file_path))

    cond do
      String.contains?(filename, "cer_annual") -> :cer_annual
      String.contains?(filename, "nis2_incident") -> :nis2_incident
      String.contains?(filename, "due_diligence") -> :due_diligence
      String.contains?(filename, "employee_screening") -> :employee_screening
      String.contains?(filename, "risk_assessment") -> :risk_assessment
      String.contains?(filename, "monitoring_summary") -> :monitoring_summary
      true -> :unknown
    end
  end

  defp extract_format_from_path(file_path) do
    case Path.extname(file_path) do
      ".html" -> :html
      ".pdf" -> :pdf
      ".json" -> :json
      _ -> :unknown
    end
  end

  defp get_file_timestamp(file_path) do
    case File.stat(file_path) do
      {:ok, %{mtime: mtime}} ->
        mtime |> NaiveDateTime.from_erl!() |> DateTime.from_naive!("Etc/UTC")

      _ ->
        DateTime.utc_now()
    end
  end

  defp get_content_type(format) do
    case format do
      :html -> "text/html"
      :pdf -> "application/pdf"
      :json -> "application/json"
      _ -> "application/octet-stream"
    end
  end

  defp update_reports_cache_after_delete(deleted_report) do
    # Update cached reports list to remove deleted report
    cache_key = "reports:#{deleted_report.entity_id}"

    case Cache.get(:cer_cache, cache_key) do
      {:ok, reports} when is_list(reports) ->
        updated_reports = Enum.reject(reports, &(&1.id == deleted_report.id))
        Cache.put(:cer_cache, cache_key, updated_reports, ttl: 6 * 60 * 60)

      _ ->
        :ok
    end
  end
end
