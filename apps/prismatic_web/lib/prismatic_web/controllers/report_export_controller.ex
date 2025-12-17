defmodule PrismaticWeb.ReportExportController do
  @moduledoc """
  Export Controller for EpistemicReport downloads in multiple formats.

  Handles HTTP endpoints for exporting OSINT investigation reports:
  - Markdown (.md) - Human-readable format
  - JSON (.json) - Machine-readable structured data
  - HTML (.html) - Web-ready format with styling
  - PDF (.pdf) - Placeholder (returns 501 Not Implemented)

  ## Routes

  - `GET /api/reports/:report_id/export?format=:format` - Export report

  ## Query Parameters

  - `format` - Export format: markdown, json, html, pdf (required)
  - `redact_pii` - Redact personally identifiable information: true/false (default: false)
  - `include_metadata` - Include report metadata: true/false (default: true)

  ## Examples

      GET /api/reports/abc123/export?format=markdown
      GET /api/reports/abc123/export?format=json&redact_pii=true
      GET /api/reports/abc123/export?format=html&include_metadata=false

  ## Status

  PRODUCTION READY - ECHO SQUAD
  """

  use PrismaticWeb, :controller

  alias Prismatic.Investigations
  alias Prismatic.Investigations.EpistemicReport
  alias Prismatic.Investigations.ReportExporter

  require Logger

  @valid_formats ~w(markdown json html pdf)

  @doc """
  Export an EpistemicReport in the requested format.

  ## Parameters

  - `report_id` - UUID of the report to export
  - `format` - Export format (markdown, json, html, pdf)

  ## Query Parameters

  - `redact_pii` - "true" to redact PII (default: false)
  - `include_metadata` - "false" to exclude metadata (default: true)

  ## Responses

  - 200 OK - Export content with appropriate content-type
  - 400 Bad Request - Invalid format parameter
  - 404 Not Found - Report not found
  - 501 Not Implemented - PDF format not yet available
  - 500 Internal Server Error - Export failed
  """
  @spec export(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def export(conn, %{"report_id" => report_id} = params) do
    format = params["format"]

    with :ok <- validate_format(format),
         {:ok, report} <- get_report(report_id),
         {:ok, format_atom} <- parse_format(format),
         opts = parse_export_options(params),
         {:ok, content} <- ReportExporter.export(report, format_atom, opts) do
      send_download(conn, content, report, format_atom)
    else
      {:error, :invalid_format} ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          error: "Invalid format",
          message: "Format must be one of: #{Enum.join(@valid_formats, ", ")}",
          provided: format
        })

      {:error, :missing_format} ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          error: "Missing format",
          message: "Format parameter is required. Valid formats: #{Enum.join(@valid_formats, ", ")}"
        })

      {:error, :report_not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{
          error: "Report not found",
          message: "No report found with ID: #{report_id}"
        })

      # GITLAB-239: [NI-001][P0] Implement PDF export in ReportExportController
      # See: https://gitlab.com/korczis/prismatic-platform/-/issues/239
      {:error, :not_implemented} ->
        conn
        |> put_status(:not_implemented)
        |> json(%{
          error: "Not implemented",
          message: "PDF export is not yet available. Use markdown, json, or html format."
        })

      {:error, reason} ->
        Logger.error("Report export failed: #{report_id}, format: #{format}, reason: #{inspect(reason)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{
          error: "Export failed",
          message: "An error occurred while exporting the report",
          reason: inspect(reason)
        })
    end
  end

  def export(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{
      error: "Missing parameters",
      message: "report_id is required"
    })
  end

  # ============================================================================
  # PRIVATE FUNCTIONS
  # ============================================================================

  @spec validate_format(String.t() | nil) :: :ok | {:error, :invalid_format | :missing_format}
  defp validate_format(nil), do: {:error, :missing_format}
  defp validate_format(""), do: {:error, :missing_format}

  defp validate_format(format) when is_binary(format) do
    if format in @valid_formats do
      :ok
    else
      {:error, :invalid_format}
    end
  end

  defp validate_format(_), do: {:error, :invalid_format}

  @spec get_report(String.t()) :: {:ok, EpistemicReport.t()} | {:error, :report_not_found}
  defp get_report(report_id) do
    report = Investigations.get_report!(report_id)
    {:ok, report}
  rescue
    Ecto.NoResultsError ->
      {:error, :report_not_found}

    error ->
      Logger.error("Failed to fetch report #{report_id}: #{inspect(error)}")
      {:error, :report_not_found}
  end

  @spec parse_format(String.t()) :: {:ok, atom()} | {:error, :invalid_format}
  defp parse_format("markdown"), do: {:ok, :markdown}
  defp parse_format("json"), do: {:ok, :json}
  defp parse_format("html"), do: {:ok, :html}
  defp parse_format("pdf"), do: {:ok, :pdf}
  defp parse_format(_), do: {:error, :invalid_format}

  @spec parse_export_options(map()) :: keyword()
  defp parse_export_options(params) do
    opts = []

    # Parse redact_pii option
    opts =
      case params["redact_pii"] do
        "true" -> [{:redact_pii, true} | opts]
        "1" -> [{:redact_pii, true} | opts]
        _ -> opts
      end

    # Parse include_metadata option
    opts =
      case params["include_metadata"] do
        "false" -> [{:include_metadata, false} | opts]
        "0" -> [{:include_metadata, false} | opts]
        _ -> [{:include_metadata, true} | opts]
      end

    # Parse include_raw_data option
    opts =
      case params["include_raw_data"] do
        "true" -> [{:include_raw_data, true} | opts]
        "1" -> [{:include_raw_data, true} | opts]
        _ -> opts
      end

    opts
  end

  @spec send_download(Plug.Conn.t(), binary(), EpistemicReport.t(), atom()) :: Plug.Conn.t()
  defp send_download(conn, content, report, format) do
    content_type = ReportExporter.content_type_for(format)
    filename = ReportExporter.generate_filename(report, format)

    conn
    |> put_resp_content_type(content_type)
    |> put_resp_header("content-disposition", "attachment; filename=\"#{filename}\"")
    |> put_resp_header("cache-control", "private, no-cache")
    |> put_resp_header("x-content-type-options", "nosniff")
    |> send_resp(200, content)
  end
end
