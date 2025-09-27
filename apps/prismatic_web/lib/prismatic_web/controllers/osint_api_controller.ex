defmodule PrismaticWeb.OsintApiController do
  use PrismaticWeb, :controller

  action_fallback PrismaticWeb.FallbackController

  @doc """
  GET /api/osint/reports
  List all OSINT reports with optional filtering and pagination
  """
  def list_reports(conn, params) do
    filters = %{
      search: Map.get(params, "search"),
      type: Map.get(params, "type"),
      status: Map.get(params, "status"),
      page: Map.get(params, "page", "1") |> String.to_integer(),
      per_page: Map.get(params, "per_page", "20") |> String.to_integer()
    }

    # TODO: Replace with actual data fetching
    reports = get_mock_reports_list(filters)
    total_count = 50 # Mock total

    json(conn, %{
      reports: reports,
      pagination: %{
        page: filters.page,
        per_page: filters.per_page,
        total_count: total_count,
        total_pages: ceil(total_count / filters.per_page)
      }
    })
  end

  @doc """
  GET /api/osint/reports/:id
  Get a specific OSINT report by ID
  """
  def get_report(conn, %{"id" => id}) do
    case fetch_report(id) do
      {:ok, report} ->
        json(conn, %{report: report})

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Report not found"})
    end
  end

  @doc """
  GET /api/osint/reports/:id/status
  Get the current status of an analysis
  """
  def get_status(conn, %{"id" => id}) do
    case fetch_analysis_status(id) do
      {:ok, status} ->
        json(conn, %{status: status})

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Analysis not found"})
    end
  end

  @doc """
  PUT /api/osint/reports/:id
  Update a report's metadata
  """
  def update_report(conn, %{"id" => id} = params) do
    update_params = %{
      description: Map.get(params, "description"),
      notes: Map.get(params, "notes"),
      tags: Map.get(params, "tags", [])
    }

    case update_report_data(id, update_params) do
      {:ok, report} ->
        json(conn, %{report: report})

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Report not found"})

      {:error, changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{errors: changeset.errors})
    end
  end

  @doc """
  DELETE /api/osint/reports/:id
  Delete a report
  """
  def delete_report(conn, %{"id" => id}) do
    case delete_report_data(id) do
      {:ok, _} ->
        json(conn, %{message: "Report deleted successfully"})

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Report not found"})
    end
  end

  @doc """
  GET /api/osint/reports/:id/export/:format
  Export a report in the specified format
  """
  def export_report(conn, %{"id" => id, "format" => format}) do
    case fetch_report(id) do
      {:ok, report} ->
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

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Report not found"})
    end
  end

  @doc """
  POST /api/osint/analyze/:type
  Start a new OSINT analysis
  """
  def start_analysis(conn, %{"type" => type} = params) do
    analysis_params = %{
      type: type,
      target: Map.get(params, "target"),
      description: Map.get(params, "description"),
      options: Map.get(params, "options", %{})
    }

    case validate_analysis_params(analysis_params) do
      {:ok, validated_params} ->
        case start_osint_analysis(validated_params) do
          {:ok, analysis} ->
            conn
            |> put_status(:created)
            |> json(%{
              analysis: analysis,
              message: "Analysis started successfully"
            })

          {:error, reason} ->
            conn
            |> put_status(:unprocessable_entity)
            |> json(%{error: reason})
        end

      {:error, errors} ->
        conn
        |> put_status(:bad_request)
        |> json(%{errors: errors})
    end
  end

  # Private helper functions

  defp get_mock_reports_list(_filters) do
    [
      %{
        id: "1",
        target: "example@company.com",
        type: "email",
        status: "completed",
        created_at: "2025-01-15T10:30:00Z",
        updated_at: "2025-01-15T10:35:00Z",
        duration: "00:05:00",
        findings_count: 8,
        severity: "medium"
      },
      %{
        id: "2",
        target: "suspicious-domain.com",
        type: "domain",
        status: "running",
        created_at: "2025-01-15T09:15:00Z",
        updated_at: "2025-01-15T10:00:00Z",
        duration: "00:45:00",
        progress: 75,
        findings_count: 3,
        severity: "high"
      },
      %{
        id: "3",
        target: "192.168.1.100",
        type: "ip",
        status: "failed",
        created_at: "2025-01-14T14:20:00Z",
        updated_at: "2025-01-14T14:25:00Z",
        duration: "00:05:00",
        error: "Connection timeout",
        findings_count: 0
      }
    ]
  end

  defp fetch_report(id) do
    # TODO: Replace with actual database lookup
    report = %{
      id: id,
      target: "example@company.com",
      type: "email",
      status: "completed",
      created_at: "2025-01-15T10:30:00Z",
      updated_at: "2025-01-15T10:35:00Z",
      duration: "00:05:00",
      description: "Corporate email analysis",
      summary: "Comprehensive analysis reveals corporate association, social media presence, and data breach exposure.",
      findings: [
        %{
          id: "1",
          title: "Corporate Association",
          description: "Email confirmed as belonging to Acme Corp employee",
          severity: "low",
          confidence: 95,
          sources: ["LinkedIn", "Company Directory"]
        },
        %{
          id: "2",
          title: "Social Media Exposure",
          description: "Active profiles found on LinkedIn and Twitter",
          severity: "medium",
          confidence: 90,
          sources: ["LinkedIn API", "Twitter Search"]
        },
        %{
          id: "3",
          title: "Data Breach Exposure",
          description: "Email found in Collection #1 and Adobe breach",
          severity: "high",
          confidence: 100,
          sources: ["HaveIBeenPwned", "Breach Database"]
        }
      ],
      sources: [
        %{name: "Google Search", status: "completed", findings: 3},
        %{name: "Shodan", status: "completed", findings: 1},
        %{name: "Social Media APIs", status: "completed", findings: 2},
        %{name: "Breach Databases", status: "completed", findings: 2}
      ],
      raw_data: %{
        domain_info: %{
          mx_records: ["mail.company.com"],
          domain_age: "15 years",
          registrar: "GoDaddy"
        },
        social_profiles: [
          %{platform: "LinkedIn", url: "https://linkedin.com/in/johndoe", verified: true},
          %{platform: "Twitter", url: "https://twitter.com/johndoe", verified: false}
        ],
        breaches: [
          %{name: "Collection #1", date: "2019-01-01", records: 1},
          %{name: "Adobe", date: "2013-10-01", records: 1}
        ]
      },
      notes: "",
      tags: ["corporate", "high-profile"]
    }

    {:ok, report}
  end

  defp fetch_analysis_status(id) do
    # TODO: Replace with actual status lookup
    status = %{
      id: id,
      status: "running",
      progress: 75,
      current_step: "Analyzing social media presence",
      steps_completed: 6,
      total_steps: 8,
      estimated_completion: "2025-01-15T11:00:00Z",
      sources_status: [
        %{name: "Google Search", status: "completed", progress: 100},
        %{name: "Shodan", status: "completed", progress: 100},
        %{name: "Social Media APIs", status: "running", progress: 80},
        %{name: "Breach Databases", status: "queued", progress: 0}
      ]
    }

    {:ok, status}
  end

  defp update_report_data(id, params) do
    # TODO: Replace with actual database update
    updated_report = %{
      id: id,
      description: params.description,
      notes: params.notes,
      tags: params.tags,
      updated_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    {:ok, updated_report}
  end

  defp delete_report_data(id) do
    # TODO: Replace with actual database deletion
    {:ok, %{id: id, deleted: true}}
  end

  defp export_report_format(report, format) do
    case format do
      "json" ->
        content = Jason.encode!(report, pretty: true)
        filename = "osint_report_#{report.id}_#{Date.utc_today()}.json"
        {:ok, content, "application/json", filename}

      "pdf" ->
        # TODO: Implement PDF generation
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

  defp generate_pdf_report(_report) do
    # TODO: Implement actual PDF generation
    "PDF content placeholder"
  end

  defp generate_csv_report(report) do
    # Generate CSV with findings
    headers = "ID,Title,Description,Severity,Confidence,Sources\n"

    rows =
      report.findings
      |> Enum.map(fn finding ->
        sources = Enum.join(finding.sources, "; ")
        "#{finding.id},\"#{finding.title}\",\"#{finding.description}\",#{finding.severity},#{finding.confidence},\"#{sources}\""
      end)
      |> Enum.join("\n")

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
    if String.length(target) >= 10 do
      :ok
    else
      {:error, "Phone number too short"}
    end
  end

  defp validate_target_for_type(_target, _type) do
    :ok
  end

  defp start_osint_analysis(params) do
    # TODO: Replace with actual analysis initiation
    analysis = %{
      id: "analysis_#{:rand.uniform(10000)}",
      type: params.type,
      target: params.target,
      status: "queued",
      progress: 0,
      created_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      estimated_completion: DateTime.utc_now() |> DateTime.add(300, :second) |> DateTime.to_iso8601()
    }

    # Simulate starting background process
    spawn(fn ->
      Process.sleep(1000)
      # Here we would normally start the actual OSINT analysis workflow
      IO.puts("Starting OSINT analysis for #{params.target} (#{params.type})")
    end)

    {:ok, analysis}
  end
end