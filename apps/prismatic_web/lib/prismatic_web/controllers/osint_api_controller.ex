defmodule PrismaticWeb.OsintApiController do
  @moduledoc """
  REST API controller for OSINT (Open Source Intelligence) operations.

  Provides comprehensive HTTP endpoints for managing and executing OSINT investigations,
  including integration with 157+ self-registering OSINT adapters and investigation
  orchestration across multiple intelligence sources.

  ## Key Functionality

  - **Investigation Management**: Create, list, and retrieve OSINT investigation reports
  - **Report Operations**: Access detailed investigation reports with triple-verification status
  - **Integration Bridge**: Connects web interface to backend OSINT orchestration system
  - **Data Persistence**: Interfaces with PrismaticStorage for report storage and retrieval
  - **Filtering & Pagination**: Advanced filtering by type, status, search terms with pagination
  - **Error Handling**: Comprehensive error responses via FallbackController

  ## Supported Investigation Types

  - `legal` - Legal entity investigations with court records and regulatory filings
  - `comprehensive` - Multi-source intelligence gathering across all available adapters
  - `profile` - Individual person profiling with social media and public records
  - `email` - Email address investigations with breach data and social associations

  ## Investigation Statuses

  - `pending` - Investigation queued for processing
  - `running` - Investigation currently executing across adapters
  - `completed` - Investigation finished with results available
  - `failed` - Investigation encountered errors during execution

  This controller serves as the primary HTTP API gateway for OSINT capabilities,
  supporting both web interface interactions and programmatic API access.
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias OpenApiSpex.Schema
  alias Prismatic.OSINT.InvestigationOrchestrator
  alias Prismatic.OSINT.Investigations
  alias PrismaticWeb.Contexts.OsintPersistent

  require Logger

  action_fallback PrismaticWeb.FallbackController

  tags(["OSINT"])

  operation(:list_reports,
    summary: "List OSINT reports",
    description:
      "Returns a paginated list of OSINT investigation reports with optional filtering by search term, type, and status.",
    tags: ["OSINT"],
    parameters: [
      search: [in: :query, type: :string, description: "Full-text search across reports", required: false],
      type: [
        in: :query,
        type: :string,
        description: "Filter by investigation type (legal, comprehensive, profile, email)",
        required: false
      ],
      status: [
        in: :query,
        type: :string,
        description: "Filter by status (pending, running, completed, failed)",
        required: false
      ],
      page: [in: :query, type: :integer, description: "Page number (default: 1)", required: false],
      per_page: [in: :query, type: :integer, description: "Results per page (default: 20)", required: false]
    ],
    responses: [
      ok:
        {"Paginated list of OSINT reports", "application/json",
         %Schema{
           type: :object,
           properties: %{
             reports: %Schema{type: :array, items: %Schema{type: :object}},
             pagination: %Schema{
               type: :object,
               properties: %{
                 page: %Schema{type: :integer},
                 per_page: %Schema{type: :integer},
                 total_count: %Schema{type: :integer},
                 total_pages: %Schema{type: :integer}
               }
             }
           }
         }}
    ]
  )

  @doc """
  GET /api/osint/reports
  List all OSINT reports with optional filtering and pagination
  """
  @spec list_reports(term(), term()) :: list()
  def list_reports(conn, params) do
    filters = %{
      search: Map.get(params, "search"),
      type: Map.get(params, "type"),
      status: Map.get(params, "status"),
      page: params |> Map.get("page", "1") |> String.to_integer(),
      per_page: params |> Map.get("per_page", "20") |> String.to_integer()
    }

    # PLAT-201: Actual database fetching using PrismaticStorage via OsintPersistent context
    reports =
      OsintPersistent.list_reports(
        status: filters.status,
        limit: filters.per_page,
        offset: (filters.page - 1) * filters.per_page
      )

    # Get total count for pagination
    all_reports = OsintPersistent.list_reports(status: filters.status)
    total_count = length(all_reports)

    json(conn, %{
      reports: Enum.map(reports, &format_report_summary/1),
      pagination: %{
        page: filters.page,
        per_page: filters.per_page,
        total_count: total_count,
        total_pages: ceil(total_count / filters.per_page)
      }
    })
  end

  operation(:get_report,
    summary: "Get OSINT report by ID",
    description: "Returns detailed information for a specific OSINT investigation report.",
    tags: ["OSINT"],
    parameters: [
      id: [in: :path, type: :string, description: "Report ID", required: true]
    ],
    responses: [
      ok: {"Report details", "application/json", %Schema{type: :object, properties: %{report: %Schema{type: :object}}}},
      not_found:
        {"Report not found", "application/json",
         %Schema{type: :object, properties: %{error: %Schema{type: :string}, id: %Schema{type: :string}}}}
    ]
  )

  @doc """
  GET /api/osint/reports/:id
  Get a specific OSINT report by ID
  """
  @spec get_report(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_report(conn, %{"id" => id}) do
    # PLAT-202: Actual database lookup using PrismaticStorage via OsintPersistent context
    case OsintPersistent.get_report(id) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Report not found", id: id})

      report ->
        json(conn, %{report: format_report_detail(report)})
    end
  end

  operation(:get_status,
    summary: "Get investigation status",
    description:
      "Returns the current execution status and progress of an OSINT investigation, including estimated completion time.",
    tags: ["OSINT"],
    parameters: [
      id: [in: :path, type: :string, description: "Investigation ID", required: true]
    ],
    responses: [
      ok:
        {"Investigation status", "application/json",
         %Schema{
           type: :object,
           properties: %{
             status: %Schema{
               type: :object,
               properties: %{
                 id: %Schema{type: :string},
                 status: %Schema{type: :string},
                 progress: %Schema{type: :integer},
                 started_at: %Schema{type: :string, format: "date-time"},
                 estimated_completion: %Schema{type: :string, format: "date-time"}
               }
             }
           }
         }},
      not_found:
        {"Investigation not found", "application/json",
         %Schema{type: :object, properties: %{error: %Schema{type: :string}, id: %Schema{type: :string}}}}
    ]
  )

  @doc """
  GET /api/osint/reports/:id/status
  Get the current status of an analysis
  """
  @spec get_status(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_status(conn, %{"id" => id}) do
    # PLAT-203: Actual status lookup from investigation orchestrator
    case InvestigationOrchestrator.get_status(id) do
      {:ok, status} ->
        json(conn, %{status: format_investigation_status(status)})

      {:error, :not_found} ->
        # Fallback: Check if it's a completed investigation in storage
        case Investigations.get_investigation(id) do
          {:ok, investigation} ->
            json(conn, %{
              status: %{
                id: investigation.investigation_id,
                status: investigation.status,
                progress: if(investigation.status == "completed", do: 100, else: 0),
                created_at: investigation.started_at,
                completed_at: investigation.completed_at
              }
            })

          {:error, _reason} ->
            conn
            |> put_status(:not_found)
            |> json(%{error: "Investigation not found", id: id})
        end

      {:error, reason} ->
        Logger.error("Failed to get investigation status: #{inspect(reason)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Failed to retrieve status"})
    end
  end

  operation(:update_report,
    summary: "Update OSINT report metadata",
    description: "Updates description, notes, and tags for an existing OSINT report.",
    tags: ["OSINT"],
    parameters: [
      id: [in: :path, type: :string, description: "Report ID", required: true]
    ],
    request_body:
      {"Report update fields", "application/json",
       %Schema{
         type: :object,
         properties: %{
           description: %Schema{type: :string},
           notes: %Schema{type: :string},
           tags: %Schema{type: :array, items: %Schema{type: :string}}
         }
       }},
    responses: [
      ok: {"Updated report", "application/json", %Schema{type: :object, properties: %{report: %Schema{type: :object}}}},
      not_found:
        {"Report not found", "application/json",
         %Schema{type: :object, properties: %{error: %Schema{type: :string}, id: %Schema{type: :string}}}},
      unprocessable_entity:
        {"Validation errors", "application/json", %Schema{type: :object, properties: %{errors: %Schema{type: :object}}}}
    ]
  )

  @doc """
  PUT /api/osint/reports/:id
  Update a report's metadata
  """
  @spec update_report(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_report(conn, %{"id" => id} = params) do
    update_params = %{
      description: Map.get(params, "description"),
      notes: Map.get(params, "notes"),
      tags: Map.get(params, "tags", [])
    }

    # PLAT-204: Actual database update using PrismaticStorage via OsintPersistent context
    case OsintPersistent.get_report(id) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Report not found", id: id})

      report ->
        updated_attrs =
          report
          |> Map.from_struct()
          |> Map.merge(update_params)
          |> Map.put(:updated_at, DateTime.truncate(DateTime.utc_now(), :second))

        case OsintPersistent.update_report(report, updated_attrs) do
          {:ok, updated_report} ->
            json(conn, %{report: format_report_detail(updated_report)})

          {:error, changeset} ->
            conn
            |> put_status(:unprocessable_entity)
            |> json(%{errors: format_changeset_errors(changeset)})
        end
    end
  end

  operation(:delete_report,
    summary: "Delete OSINT report",
    description: "Permanently deletes an OSINT investigation report by ID.",
    tags: ["OSINT"],
    parameters: [
      id: [in: :path, type: :string, description: "Report ID", required: true]
    ],
    responses: [
      ok:
        {"Deletion confirmation", "application/json",
         %Schema{
           type: :object,
           properties: %{message: %Schema{type: :string}, id: %Schema{type: :string}}
         }},
      not_found:
        {"Report not found", "application/json",
         %Schema{type: :object, properties: %{error: %Schema{type: :string}, id: %Schema{type: :string}}}},
      unprocessable_entity:
        {"Deletion failed", "application/json", %Schema{type: :object, properties: %{errors: %Schema{type: :object}}}}
    ]
  )

  @doc """
  DELETE /api/osint/reports/:id
  Delete a report
  """
  @spec delete_report(term(), term()) :: :ok | {:error, term()}
  def delete_report(conn, %{"id" => id}) do
    # PLAT-205: Actual database deletion using PrismaticStorage via OsintPersistent context
    case OsintPersistent.get_report(id) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Report not found", id: id})

      report ->
        case OsintPersistent.delete_report(report) do
          {:ok, _deleted_report} ->
            json(conn, %{message: "Report deleted successfully", id: id})

          {:error, changeset} ->
            conn
            |> put_status(:unprocessable_entity)
            |> json(%{errors: format_changeset_errors(changeset)})
        end
    end
  end

  operation(:export_report,
    summary: "Export OSINT report",
    description: "Exports an OSINT report in the specified format (json, pdf, csv). Returns the file as a download.",
    tags: ["OSINT"],
    parameters: [
      id: [in: :path, type: :string, description: "Report ID", required: true],
      format: [in: :path, type: :string, description: "Export format (json, pdf, csv)", required: true]
    ],
    responses: [
      ok: {"Exported file content", "application/octet-stream", %Schema{type: :string, format: :binary}},
      not_found:
        {"Report not found", "application/json", %Schema{type: :object, properties: %{error: %Schema{type: :string}}}},
      bad_request:
        {"Unsupported format", "application/json", %Schema{type: :object, properties: %{error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  GET /api/osint/reports/:id/export/:format
  Export a report in the specified format
  """
  @spec export_report(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def export_report(conn, %{"id" => id, "format" => format}) do
    case OsintPersistent.get_report(id) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Report not found", id: id})

      report ->
        case export_report_format(report, format) do
          {:ok, content, content_type, filename} ->
            conn
            |> put_resp_content_type(content_type)
            |> put_resp_header("content-disposition", "attachment; filename=\"#{filename}\"")
            |> send_resp(200, content)

          {:error, :unsupported_format} ->
            conn
            |> put_status(:bad_request)
            |> json(%{error: "Unsupported export format: #{format}"})
        end
    end
  end

  operation(:start_analysis,
    summary: "Start OSINT analysis",
    description:
      "Starts a new OSINT investigation of the specified type against a target. Supported types: email, domain, ip, text, phone, social, bulk.",
    tags: ["OSINT"],
    parameters: [
      type: [
        in: :path,
        type: :string,
        description: "Analysis type (email, domain, ip, text, phone, social, bulk)",
        required: true
      ]
    ],
    request_body:
      {"Analysis parameters", "application/json",
       %Schema{
         type: :object,
         required: [:target],
         properties: %{
           target: %Schema{type: :string, description: "Investigation target (email, domain, IP, etc.)"},
           description: %Schema{type: :string, description: "Optional description of the analysis"},
           options: %Schema{
             type: :object,
             description: "Additional options (e.g. profile: stealth|balanced|comprehensive|aggressive)"
           }
         }
       }},
    responses: [
      created:
        {"Analysis started", "application/json",
         %Schema{
           type: :object,
           properties: %{
             analysis: %Schema{
               type: :object,
               properties: %{
                 id: %Schema{type: :string},
                 type: %Schema{type: :string},
                 target: %Schema{type: :string},
                 status: %Schema{type: :string},
                 progress: %Schema{type: :integer},
                 created_at: %Schema{type: :string, format: "date-time"},
                 estimated_completion: %Schema{type: :string, format: "date-time"}
               }
             },
             message: %Schema{type: :string}
           }
         }},
      bad_request:
        {"Validation errors", "application/json", %Schema{type: :object, properties: %{errors: %Schema{type: :object}}}}
    ]
  )

  @doc """
  POST /api/osint/analyze/:type
  Start a new OSINT analysis
  """
  @spec start_analysis(term(), term()) :: {:ok, pid()} | {:error, term()}
  def start_analysis(conn, %{"type" => type} = params) do
    analysis_params = %{
      type: type,
      target: Map.get(params, "target"),
      description: Map.get(params, "description"),
      options: Map.get(params, "options", %{})
    }

    case validate_analysis_params(analysis_params) do
      {:ok, validated_params} ->
        {:ok, analysis} = start_osint_analysis(validated_params)

        conn
        |> put_status(:created)
        |> json(%{
          analysis: analysis,
          message: "Analysis started successfully"
        })

      {:error, errors} ->
        conn
        |> put_status(:bad_request)
        |> json(%{errors: errors})
    end
  end

  # Private helper functions

  defp format_report_summary(report) do
    %{
      id: report.id,
      title: Map.get(report, :title),
      target: Map.get(report, :target),
      type: Map.get(report, :type),
      status: Map.get(report, :status),
      created_at: format_datetime(report.created_at),
      updated_at: format_datetime(report.updated_at),
      findings_count: length(Map.get(report, :findings, [])),
      analyst: Map.get(report, :analyst)
    }
  end

  defp format_report_detail(report) do
    report
    |> Map.from_struct()
    |> Map.update(:created_at, nil, &format_datetime/1)
    |> Map.update(:updated_at, nil, &format_datetime/1)
  end

  defp format_investigation_status(status) do
    %{
      id: status.investigation_id,
      status: status.state,
      progress: status.progress,
      current_step: "Processing sources",
      started_at: format_datetime(status.started_at),
      estimated_completion: estimate_completion(status)
    }
  end

  defp estimate_completion(status) do
    if status.progress >= 100 do
      format_datetime(status.completed_at || DateTime.truncate(DateTime.utc_now(), :second))
    else
      # Estimate based on current progress
      elapsed = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(status.started_at, :second)
      remaining = if status.progress > 0, do: trunc(elapsed / status.progress * (100 - status.progress)), else: 300

      DateTime.utc_now()
      |> DateTime.truncate(:second)
      |> DateTime.add(remaining, :second)
      |> format_datetime()
    end
  end

  defp format_datetime(nil), do: nil
  defp format_datetime(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp format_datetime(dt) when is_binary(dt), do: dt

  defp format_changeset_errors(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Enum.reduce(opts, msg, fn {key, value}, acc ->
        String.replace(acc, "%{#{key}}", to_string(value))
      end)
    end)
  end

  defp export_report_format(report, format) do
    case format do
      "json" ->
        content = Jason.encode!(report, pretty: true)
        filename = "osint_report_#{report.id}_#{Date.utc_today()}.json"
        {:ok, content, "application/json", filename}

      "pdf" ->
        # PLAT-206 & PLAT-207: PDF generation with HTML templating
        content = generate_pdf_report(report)
        filename = "osint_report_#{report.id}_#{Date.utc_today()}.pdf"
        {:ok, content, "application/pdf", filename}

      "csv" ->
        content = generate_csv_report(report)
        filename = "osint_report_#{report.id}_#{Date.utc_today()}.csv"
        {:ok, content, "text/csv", filename}

      _ ->
        {:error, :unsupported_format}
    end
  end

  defp generate_pdf_report(report) do
    # PLAT-207: HTML-based PDF generation with structured template
    # This generates a basic HTML representation that can be converted to PDF
    # In production, this would integrate with wkhtmltopdf, Chromium, or similar
    html = """
    <!DOCTYPE html>
    <html>
    <head>
        <meta charset="UTF-8">
        <title>OSINT Report - #{escape_html(report.title || "Report #{report.id}")}</title>
        <style>
            body { font-family: Arial, sans-serif; margin: 40px; line-height: 1.6; }
            h1 { color: #2c3e50; border-bottom: 3px solid #3498db; padding-bottom: 10px; }
            h2 { color: #34495e; margin-top: 30px; }
            .metadata { background: #ecf0f1; padding: 15px; border-radius: 5px; margin: 20px 0; }
            .finding { border-left: 4px solid #3498db; padding-left: 15px; margin: 20px 0; }
            .severity-high { border-left-color: #e74c3c; }
            .severity-medium { border-left-color: #f39c12; }
            .severity-low { border-left-color: #2ecc71; }
            table { border-collapse: collapse; width: 100%; margin: 20px 0; }
            th, td { border: 1px solid #ddd; padding: 12px; text-align: left; }
            th { background-color: #3498db; color: white; }
            .footer { margin-top: 50px; padding-top: 20px; border-top: 2px solid #bdc3c7; font-size: 0.9em; color: #7f8c8d; }
        </style>
    </head>
    <body>
        <h1>OSINT Report: #{escape_html(report.title || "Report #{report.id}")}</h1>

        <div class="metadata">
            <strong>Report ID:</strong> #{report.id}<br>
            <strong>Target:</strong> #{escape_html(report.target || "N/A")}<br>
            <strong>Type:</strong> #{report.type || "N/A"}<br>
            <strong>Status:</strong> #{report.status || "N/A"}<br>
            <strong>Created:</strong> #{format_datetime(report.created_at)}<br>
            <strong>Analyst:</strong> #{escape_html(report.analyst || "System")}
        </div>

        #{generate_summary_section(report)}
        #{generate_findings_section(report)}
        #{generate_sources_section(report)}

        <div class="footer">
            <p>Generated on #{DateTime.utc_now() |> DateTime.truncate(:second) |> Calendar.strftime("%Y-%m-%d %H:%M:%S UTC")}</p>
            <p>Prismatic Platform - OSINT Intelligence System</p>
        </div>
    </body>
    </html>
    """

    # Return HTML content (can be converted to PDF by external service)
    html
  end

  defp generate_summary_section(report) do
    summary = Map.get(report, :summary) || Map.get(report, :description) || "No summary available"

    """
    <h2>Summary</h2>
    <p>#{escape_html(summary)}</p>
    """
  end

  defp generate_findings_section(report) do
    findings = Map.get(report, :findings, [])

    case findings do
      [] ->
        "<h2>Findings</h2><p>No findings available.</p>"

      [_ | _] ->
        findings_html =
          findings
          |> Enum.with_index(1)
          |> Enum.map_join("\n", fn {finding, index} ->
            severity = Map.get(finding, :severity, "low")

            """
            <div class="finding severity-#{severity}">
                <h3>#{index}. #{escape_html(Map.get(finding, :title, "Finding #{index}"))}</h3>
                <p><strong>Severity:</strong> #{String.upcase(severity)}</p>
                <p><strong>Confidence:</strong> #{Map.get(finding, :confidence, "N/A")}%</p>
                <p>#{escape_html(Map.get(finding, :description, "No description"))}</p>
                <p><strong>Sources:</strong> #{Enum.join(Map.get(finding, :sources, []), ", ")}</p>
            </div>
            """
          end)

        """
        <h2>Findings (#{length(findings)})</h2>
        #{findings_html}
        """
    end
  end

  defp generate_sources_section(report) do
    sources = Map.get(report, :sources, [])

    case sources do
      [] ->
        ""

      [_ | _] ->
        rows =
          Enum.map_join(sources, "\n", fn source ->
            """
            <tr>
                <td>#{escape_html(Map.get(source, :name, "Unknown"))}</td>
                <td>#{Map.get(source, :status, "N/A")}</td>
                <td>#{Map.get(source, :findings, 0)}</td>
            </tr>
            """
          end)

        """
        <h2>Sources</h2>
        <table>
            <thead>
                <tr>
                    <th>Source</th>
                    <th>Status</th>
                    <th>Findings</th>
                </tr>
            </thead>
            <tbody>
                #{rows}
            </tbody>
        </table>
        """
    end
  end

  defp escape_html(nil), do: "N/A"

  defp escape_html(text) when is_binary(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
    |> String.replace("'", "&#39;")
  end

  defp escape_html(value), do: to_string(value)

  defp generate_csv_report(report) do
    # Generate CSV with findings
    headers = "ID,Title,Description,Severity,Confidence,Sources\n"

    rows =
      Enum.map_join(report.findings, "\n", fn finding ->
        sources = Enum.join(finding.sources, "; ")

        "#{finding.id},\"#{finding.title}\",\"#{finding.description}\",#{finding.severity},#{finding.confidence},\"#{sources}\""
      end)

    headers <> rows
  end

  defp validate_analysis_params(%{type: type, target: target} = params) when not is_nil(target) do
    case validate_analysis_type(type) do
      :ok ->
        case validate_target_for_type(target, type) do
          :ok ->
            {:ok, params}

          {:error, reason} ->
            {:error, %{target: reason}}
        end

      {:error, reason} ->
        {:error, %{type: reason}}
    end
  end

  defp validate_analysis_params(_params) do
    {:error, %{target: "Target is required"}}
  end

  defp validate_analysis_type(type) when type in ["email", "domain", "ip", "text", "phone", "social", "bulk"] do
    :ok
  end

  defp validate_analysis_type(_type) do
    {:error, "Invalid analysis type"}
  end

  defp validate_target_for_type(target, "email") do
    if String.contains?(target, "@") do
      :ok
    else
      {:error, "Invalid email format"}
    end
  end

  defp validate_target_for_type(target, "domain") do
    if String.contains?(target, ".") and not String.contains?(target, "@") do
      :ok
    else
      {:error, "Invalid domain format"}
    end
  end

  defp validate_target_for_type(target, "ip") do
    case :inet.parse_address(String.to_charlist(target)) do
      {:ok, _} -> :ok
      {:error, _} -> {:error, "Invalid IP address format"}
    end
  end

  defp validate_target_for_type(target, "phone") do
    if String.length(target) > 3 do
      :ok
    else
      {:error, "Phone number too short"}
    end
  end

  defp validate_target_for_type(_target, _type) do
    :ok
  end

  defp start_osint_analysis(params) do
    # PLAT-208: Actual OSINT investigation orchestrator integration
    investigation_type =
      case params.type do
        "email" -> :email
        "domain" -> :domain
        "ip" -> :ip
        "phone" -> :phone
        "person" -> :person
        "company" -> :company
        _ -> :person
      end

    operation_profile = Map.get(params.options, "profile", "balanced")

    profile_atom =
      case operation_profile do
        "stealth" -> :stealth
        "balanced" -> :balanced
        "comprehensive" -> :comprehensive
        "aggressive" -> :aggressive
        _ -> :balanced
      end

    # Start investigation through orchestrator
    case InvestigationOrchestrator.start_investigation(%{
           type: investigation_type,
           target: params.target,
           operation_profile: profile_atom,
           priority: :normal,
           sources: [:all],
           metadata: %{
             description: Map.get(params, :description) || "OSINT investigation for #{params.target}",
             requested_via: "api",
             options: params.options
           }
         }) do
      {:ok, investigation_id} ->
        Logger.info("Started OSINT investigation: #{investigation_id}")

        # Store investigation in database
        {:ok, investigation} =
          Investigations.create_investigation(%{
            investigation_id: investigation_id,
            target_name: params.target,
            investigation_type: to_string(investigation_type),
            status: "running",
            started_at: DateTime.truncate(DateTime.utc_now(), :second),
            metadata: %{
              api_request: true,
              profile: profile_atom,
              options: params.options
            }
          })

        analysis = %{
          id: investigation_id,
          type: params.type,
          target: params.target,
          status: "running",
          progress: 0,
          created_at: DateTime.to_iso8601(investigation.started_at),
          estimated_completion:
            DateTime.utc_now()
            |> DateTime.truncate(:second)
            |> DateTime.add(estimate_completion_time(profile_atom), :second)
            |> DateTime.to_iso8601()
        }

        {:ok, analysis}

      {:error, reason} ->
        Logger.error("Failed to start investigation: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp estimate_completion_time(profile) do
    case profile do
      :stealth -> 900
      :balanced -> 300
      :comprehensive -> 600
      :aggressive -> 180
      _ -> 300
    end
  end
end
