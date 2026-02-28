defmodule PrismaticWeb.API.AuditController do
  @moduledoc """
  REST API controller for audit log export.

  Provides HTTP endpoints for:
  - Exporting audit logs in multiple formats (JSON, CSV, XML)
  - Date range filtering
  - Content-type headers for downloads

  ## Endpoints

  - `GET /api/audit/export` - Export audit logs

  ## Authentication

  All endpoints require authentication and admin role.
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias OpenApiSpex.Schema
  alias PrismaticWeb.Ops.AuditStore

  require Logger

  # OpenAPI operation specifications

  operation(:export,
    summary: "Export audit logs",
    description: """
    Export audit logs within a specified date range in the requested format.

    Supported formats:
    - json: Machine-readable, includes full metadata
    - csv: Spreadsheet-compatible, for analysis
    - xml: Standards-compliant, for integration

    Returns file with appropriate content-type headers for download.

    Requires admin role.
    """,
    parameters: [
      start_date: [
        in: :query,
        description: "Start date (ISO 8601 format YYYY-MM-DD)",
        type: :string,
        example: "2024-01-01",
        required: true
      ],
      end_date: [
        in: :query,
        description: "End date (ISO 8601 format YYYY-MM-DD)",
        type: :string,
        example: "2024-12-31",
        required: true
      ],
      format: [
        in: :query,
        description: "Export format",
        schema: %Schema{
          type: :string,
          enum: ["json", "csv", "xml"]
        },
        example: "csv",
        required: true
      ]
    ],
    responses: [
      ok:
        {"Export file", "application/octet-stream",
         %Schema{
           type: :string,
           format: :binary
         }},
      bad_request:
        {"Invalid parameters", "application/json",
         %Schema{
           type: :object,
           properties: %{
             error: %Schema{type: :string, example: "Invalid format. Use json, csv, or xml"}
           }
         }},
      unauthorized:
        {"Authentication required", "application/json",
         %Schema{
           type: :object,
           properties: %{
             error: %Schema{type: :string, example: "Authentication required"}
           }
         }},
      forbidden:
        {"Admin role required", "application/json",
         %Schema{
           type: :object,
           properties: %{
             error: %Schema{type: :string, example: "Admin role required"}
           }
         }},
      internal_server_error:
        {"Export failed", "application/json",
         %Schema{
           type: :object,
           properties: %{
             error: %Schema{type: :string, example: "Export failed: reason"}
           }
         }}
    ]
  )

  @doc """
  GET /api/audit/export

  Export audit logs in the specified format.

  ## Example Request

      GET /api/audit/export?start_date=2024-01-01&end_date=2024-12-31&format=csv

  ## Example Response Headers

      Content-Type: text/csv
      Content-Disposition: attachment; filename="audit_export_2024-12-31.csv"

  ## Parameters

  - `start_date` (required) - ISO 8601 date (YYYY-MM-DD)
  - `end_date` (required) - ISO 8601 date (YYYY-MM-DD)
  - `format` (required) - One of: json, csv, xml
  """
  @spec export(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def export(conn, %{"start_date" => start_date, "end_date" => end_date, "format" => format}) do
    Logger.info("Audit export requested", %{
      start_date: start_date,
      end_date: end_date,
      format: format,
      user: get_user_info(conn)
    })

    with {:ok, start_dt} <- parse_date(start_date),
         {:ok, end_dt} <- parse_date(end_date),
         :ok <- validate_format(format),
         format_atom = String.to_existing_atom(format),
         {:ok, data, content_type} <- export_data(start_dt, end_dt, format_atom) do
      filename = "audit_export_#{Date.to_string(Date.utc_today())}.#{format}"

      Logger.info("Audit export completed", %{
        filename: filename,
        size_bytes: byte_size(data),
        user: get_user_info(conn)
      })

      conn
      |> put_resp_content_type(content_type)
      |> put_resp_header("content-disposition", "attachment; filename=\"#{filename}\"")
      |> send_resp(200, data)
    else
      {:error, :invalid_date} ->
        Logger.warning("Invalid date format in audit export request", %{
          start_date: start_date,
          end_date: end_date
        })

        conn
        |> put_status(:bad_request)
        |> json(%{error: "Invalid date format. Use YYYY-MM-DD"})

      {:error, :invalid_format} ->
        Logger.warning("Invalid format in audit export request", format: format)

        conn
        |> put_status(:bad_request)
        |> json(%{error: "Invalid format. Use json, csv, or xml"})

      {:error, reason} ->
        Logger.error("Audit export failed", %{
          reason: inspect(reason),
          start_date: start_date,
          end_date: end_date,
          format: format
        })

        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Export failed: #{inspect(reason)}"})
    end
  end

  @spec export(term(), term()) :: term()
  def export(conn, _params) do
    Logger.warning("Audit export request missing required parameters")

    conn
    |> put_status(:bad_request)
    |> json(%{error: "Missing required parameters: start_date, end_date, format"})
  end

  # Private helper functions

  defp parse_date(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} ->
        {:ok, DateTime.new!(date, ~T[00:00:00])}

      {:error, _} ->
        {:error, :invalid_date}
    end
  end

  defp validate_format(format) when format in ["json", "csv", "xml"], do: :ok
  defp validate_format(_), do: {:error, :invalid_format}

  defp export_data(start_dt, end_dt, format_atom) do
    filters = [
      start_date: start_dt,
      end_date: end_dt
    ]

    case AuditStore.export_audit_events(filters, format_atom) do
      {:ok, data, content_type} ->
        {:ok, data, content_type}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp get_user_info(conn) do
    case Map.get(conn.assigns, :current_user) do
      nil -> "unknown"
      user -> user.email || user.id
    end
  end
end
