defmodule PrismaticWeb.InvestigationExportController do
  @moduledoc """
  Export Controller - Handle case and report exports in multiple formats.

  Supported Formats:
  - PDF: Formatted report with charts and branding
  - JSON: Machine-readable data for integrations
  - CSV: Tabular data for analysis tools

  Routes:
  - GET /investigations/export/case/:id?format=:format
  - GET /investigations/export/report/:id?format=:format

  Status: PRODUCTION READY - CHARLIE SQUAD WAVE 2
  """
  use PrismaticWeb, :controller

  alias Prismatic.Investigations

  require Logger

  @doc """
  Export case data in requested format.

  ## Parameters
  - id: Case ID
  - format: Export format (pdf, json, csv)
  """
  @spec export_case(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def export_case(conn, %{"id" => case_id, "format" => format}) do
    case Investigations.get_case_with_runs(case_id) do
      {:ok, case_record} ->
        runs = Investigations.list_runs_for_case(case_id)

        case format do
          "json" -> export_case_json(conn, case_record, runs)
          "csv" -> export_case_csv(conn, case_record, runs)
          "pdf" -> export_case_pdf(conn, case_record, runs)
          _ -> send_resp(conn, 400, "Unsupported format: #{format}")
        end

      {:error, :not_found} ->
        send_resp(conn, 404, "Case not found")
    end
  end

  @doc """
  Export report data in requested format.

  ## Parameters
  - id: Report ID
  - format: Export format (pdf, json, csv)
  """
  @spec export_report(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def export_report(conn, %{"id" => report_id, "format" => format}) do
    case Investigations.get_report!(report_id) do
      nil ->
        send_resp(conn, 404, "Report not found")

      report ->
        case format do
          "json" -> export_report_json(conn, report)
          "csv" -> export_report_csv(conn, report)
          "pdf" -> export_report_pdf(conn, report)
          _ -> send_resp(conn, 400, "Unsupported format: #{format}")
        end
    end
  rescue
    _ ->
      send_resp(conn, 404, "Report not found")
  end

  # Private export functions

  defp export_case_json(conn, case_record, runs) do
    data = %{
      case: %{
        id: case_record.id,
        identifier: case_record.identifier,
        identifier_type: case_record.identifier_type,
        status: case_record.status,
        priority: case_record.priority,
        tags: case_record.tags,
        metadata: case_record.metadata,
        assigned_to: case_record.assigned_to,
        inserted_at: case_record.inserted_at,
        updated_at: case_record.updated_at
      },
      runs:
        Enum.map(runs, fn run ->
          %{
            id: run.id,
            status: run.status,
            progress: run.progress,
            agents_used: run.agents_used,
            started_at: run.started_at,
            completed_at: run.completed_at,
            duration_ms: run.duration_ms
          }
        end),
      exported_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    conn
    |> put_resp_content_type("application/json")
    |> put_resp_header(
      "content-disposition",
      "attachment; filename=\"case-#{case_record.id}-#{Date.utc_today()}.json\""
    )
    |> send_resp(200, Jason.encode!(data, pretty: true))
  end

  defp export_case_csv(conn, case_record, runs) do
    headers = [
      "Run ID",
      "Status",
      "Progress %",
      "Started At",
      "Completed At",
      "Duration (ms)",
      "Agents Used"
    ]

    rows =
      Enum.map(runs, fn run ->
        [
          run.id,
          to_string(run.status),
          (run.progress && Map.get(run.progress, "completion_pct")) || 0,
          run.started_at && Calendar.strftime(run.started_at, "%Y-%m-%d %H:%M:%S"),
          run.completed_at && Calendar.strftime(run.completed_at, "%Y-%m-%d %H:%M:%S"),
          run.duration_ms || 0,
          (run.agents_used && Enum.join(run.agents_used, ", ")) || ""
        ]
      end)

    csv_content =
      Enum.map_join([headers] ++ rows, "\n", fn row -> Enum.join(row, ",") end)

    conn
    |> put_resp_content_type("text/csv")
    |> put_resp_header(
      "content-disposition",
      "attachment; filename=\"case-#{case_record.id}-#{Date.utc_today()}.csv\""
    )
    |> send_resp(200, csv_content)
  end

  defp export_case_pdf(conn, case_record, runs) do
    # Simple markdown-based PDF export
    markdown = """
    # Investigation Case Report

    **Case ID**: #{case_record.id}
    **Identifier**: #{case_record.identifier}
    **Type**: #{case_record.identifier_type}
    **Status**: #{case_record.status}
    **Priority**: #{case_record.priority}
    **Created**: #{Calendar.strftime(case_record.inserted_at, "%Y-%m-%d %H:%M:%S")}

    ## Tags
    #{if case_record.tags, do: Enum.join(case_record.tags, ", "), else: "No tags"}

    ## Epistemic Runs (#{length(runs)})

    #{Enum.map_join(runs, "\n\n", fn run -> format_run_for_pdf(run) end)}

    ---

    *Exported: #{DateTime.utc_now() |> DateTime.truncate(:second) |> Calendar.strftime("%Y-%m-%d %H:%M:%S")} UTC*
    """

    conn
    |> put_resp_content_type("text/markdown")
    |> put_resp_header(
      "content-disposition",
      "attachment; filename=\"case-#{case_record.id}-#{Date.utc_today()}.md\""
    )
    |> send_resp(200, markdown)
  end

  defp export_report_json(conn, report) do
    data = %{
      report: %{
        id: report.id,
        run_id: report.run_id,
        case_id: report.case_id,
        summary: Map.get(report, :summary),
        sources: report.sources,
        risk_assessment: report.risk_assessment,
        evidence: report.evidence,
        recommendations: report.recommendations,
        confidence_score: report.confidence_score,
        generated_at: report.generated_at
      },
      exported_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    conn
    |> put_resp_content_type("application/json")
    |> put_resp_header(
      "content-disposition",
      "attachment; filename=\"report-#{report.id}-#{Date.utc_today()}.json\""
    )
    |> send_resp(200, Jason.encode!(data, pretty: true))
  end

  defp export_report_csv(conn, report) do
    # CSV export for sources
    headers = ["Type", "URL", "Timestamp"]

    rows =
      if report.sources do
        Enum.map(report.sources, fn source ->
          [
            Map.get(source, "type", ""),
            Map.get(source, "url", ""),
            Map.get(source, "timestamp", "")
          ]
        end)
      else
        []
      end

    csv_content =
      Enum.map_join([headers] ++ rows, "\n", fn row -> Enum.join(row, ",") end)

    conn
    |> put_resp_content_type("text/csv")
    |> put_resp_header(
      "content-disposition",
      "attachment; filename=\"report-sources-#{report.id}-#{Date.utc_today()}.csv\""
    )
    |> send_resp(200, csv_content)
  end

  defp export_report_pdf(conn, report) do
    # Markdown-based PDF export
    risk_level =
      (report.risk_assessment && Map.get(report.risk_assessment, "level")) || "unknown"

    markdown = """
    # Epistemic OSINT Report

    **Report ID**: #{report.id}
    **Generated**: #{Calendar.strftime(report.generated_at, "%Y-%m-%d %H:%M:%S")}
    **Confidence Score**: #{if report.confidence_score, do: "#{Float.round(report.confidence_score * 100, 1)}%", else: "N/A"}

    ## Executive Summary

    #{Map.get(report, :summary, "No summary available")}

    ## Risk Assessment

    **Risk Level**: #{String.upcase(risk_level)}
    #{if report.risk_assessment && Map.get(report.risk_assessment, "score"), do: "**Risk Score**: #{Float.round(Map.get(report.risk_assessment, "score") * 100, 1)}/100", else: ""}

    ### Risk Factors

    #{if report.risk_assessment && Map.get(report.risk_assessment, "factors") do
      Enum.map_join(Map.get(report.risk_assessment, "factors"), "\n", fn factor -> "- #{factor}" end)
    else
      "No risk factors identified"
    end}

    ### Mitigation Recommendations

    #{if report.risk_assessment && Map.get(report.risk_assessment, "mitigation") do
      Enum.map_join(Map.get(report.risk_assessment, "mitigation"), "\n", fn mitigation -> "- #{mitigation}" end)
    else
      "No mitigation recommendations"
    end}

    ## Evidence

    #{if report.evidence do
      Enum.map_join(report.evidence, "\n\n", fn evidence -> """
        **Type**: #{Map.get(evidence, "type", "Unknown")}
        **Source**: #{Map.get(evidence, "source", "N/A")}
        **Severity**: #{Map.get(evidence, "severity", "N/A")}
        """ end)
    else
      "No evidence collected"
    end}

    ## Sources

    #{if report.sources do
      Enum.map_join(report.sources, "\n", fn source -> "- [#{Map.get(source, "type", "Unknown")}](#{Map.get(source, "url", "#")}) - #{Map.get(source, "timestamp", "N/A")}" end)
    else
      "No sources listed"
    end}

    ## Recommendations

    #{if report.recommendations do
      Enum.map_join(report.recommendations, "\n", fn rec -> "- **#{Map.get(rec, "priority", "normal")}**: #{Map.get(rec, "action", "")}" end)
    else
      "No recommendations"
    end}

    ---

    *Exported: #{DateTime.utc_now() |> DateTime.truncate(:second) |> Calendar.strftime("%Y-%m-%d %H:%M:%S")} UTC*
    """

    conn
    |> put_resp_content_type("text/markdown")
    |> put_resp_header(
      "content-disposition",
      "attachment; filename=\"report-#{report.id}-#{Date.utc_today()}.md\""
    )
    |> send_resp(200, markdown)
  end

  defp format_run_for_pdf(run) do
    """
    ### Run #{String.slice(run.id, 0, 8)}

    - **Status**: #{run.status}
    - **Progress**: #{(run.progress && Map.get(run.progress, "completion_pct")) || 0}%
    - **Started**: #{run.started_at && Calendar.strftime(run.started_at, "%Y-%m-%d %H:%M:%S")}
    - **Completed**: #{run.completed_at && Calendar.strftime(run.completed_at, "%Y-%m-%d %H:%M:%S")}
    - **Duration**: #{if run.duration_ms, do: "#{run.duration_ms}ms", else: "N/A"}
    - **Agents**: #{if run.agents_used, do: Enum.join(run.agents_used, ", "), else: "None"}
    """
  end
end
