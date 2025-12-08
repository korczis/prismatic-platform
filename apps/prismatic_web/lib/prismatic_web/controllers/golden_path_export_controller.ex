defmodule PrismaticWeb.GoldenPathExportController do
  @moduledoc """
  Controller for exporting Golden Path Investigation reports.

  Handles PDF download requests from the Golden Path Investigation LiveView,
  generating professional A4 Intelligence Reports on demand.

  ## Endpoints

    - `POST /investigate/export/pdf` - Generate and download PDF report

  ## Usage

  The export button in GoldenPathInvestigationLive triggers a form submission
  with the investigation result data encoded in the request body.
  """

  use PrismaticWeb, :controller

  require Logger

  alias PrismaticWeb.PDF.GoldenPathPDF
  alias PrismaticWeb.Analytics.GoldenPathAnalytics

  @doc """
  Generate and download PDF report for investigation results.

  ## Parameters

    - `result` - JSON-encoded investigation result map

  ## Response

    - 200 OK with PDF binary (application/pdf)
    - 400 Bad Request if result is missing or invalid
    - 500 Internal Server Error if PDF generation fails
  """
  def export_pdf(conn, params) do
    with {:ok, result} <- extract_result(params),
         {:ok, pdf_binary} <- GoldenPathPDF.generate(result) do
      filename = generate_filename(result)

      # Track PDF export for analytics
      session_id = get_session(conn, :golden_path_session_id) || "unknown"
      investigation_type = determine_investigation_type(result)
      investigation_id = Map.get(result, :target, "unknown")

      GoldenPathAnalytics.track_pdf_export(session_id, investigation_id, investigation_type)

      conn
      |> put_resp_content_type("application/pdf")
      |> put_resp_header("content-disposition", "attachment; filename=\"#{filename}\"")
      |> send_resp(200, pdf_binary)
    else
      {:error, :missing_result} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: "Missing investigation result data"})

      {:error, :invalid_result} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: "Invalid investigation result format"})

      {:error, reason} ->
        Logger.error("PDF generation failed: #{inspect(reason)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Failed to generate PDF report"})
    end
  end

  # Extract and decode result from params
  defp extract_result(%{"result" => result_json}) when is_binary(result_json) do
    case Jason.decode(result_json) do
      {:ok, result} when is_map(result) ->
        # Convert string keys to atoms for internal processing
        {:ok, atomize_keys(result)}

      {:ok, _} ->
        {:error, :invalid_result}

      {:error, _} ->
        {:error, :invalid_result}
    end
  end

  defp extract_result(%{"result" => result}) when is_map(result) do
    {:ok, atomize_keys(result)}
  end

  defp extract_result(_), do: {:error, :missing_result}

  # Convert string keys to atoms (safe for known structure)
  defp atomize_keys(map) when is_map(map) do
    Map.new(map, fn
      {key, value} when is_binary(key) ->
        atom_key =
          case key do
            "target" -> :target
            "type" -> :type
            "status" -> :status
            "risk_level" -> :risk_level
            "risk_score" -> :risk_score
            "risk_factors" -> :risk_factors
            "key_findings" -> :key_findings
            "data_sources" -> :data_sources
            "evidence" -> :evidence
            "recommendations" -> :recommendations
            "generated_at" -> :generated_at
            "full_report" -> :full_report
            _ -> String.to_existing_atom(key)
          end

        {atom_key, atomize_value(value)}

      {key, value} when is_atom(key) ->
        {key, atomize_value(value)}
    end)
  rescue
    ArgumentError ->
      # If atom doesn't exist, keep original map with string keys
      map
  end

  defp atomize_keys(other), do: other

  defp atomize_value(list) when is_list(list) do
    Enum.map(list, &atomize_keys/1)
  end

  defp atomize_value(map) when is_map(map), do: atomize_keys(map)
  defp atomize_value(value), do: value

  # Determine investigation type from result data
  defp determine_investigation_type(result) do
    target = Map.get(result, :target, "")

    cond do
      String.contains?(target, "@") -> :email
      String.match?(target, ~r/^\d{8}$/) -> :ico
      String.contains?(target, ".") -> :domain
      true -> :unknown
    end
  end

  # Generate filename for PDF download
  defp generate_filename(result) do
    target = Map.get(result, :target, "investigation")
    # Sanitize target for filename
    safe_target =
      target
      |> String.replace(~r/[^a-zA-Z0-9._-]/, "_")
      |> String.slice(0, 30)

    timestamp =
      DateTime.utc_now()
      |> Calendar.strftime("%Y%m%d_%H%M%S")

    "intelligence_report_#{safe_target}_#{timestamp}.pdf"
  end
end
