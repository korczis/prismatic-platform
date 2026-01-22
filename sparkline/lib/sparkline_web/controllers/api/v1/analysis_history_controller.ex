defmodule SparklineWeb.Api.V1.AnalysisHistoryController do
  @moduledoc """
  API controller for analysis history management with retention.

  Provides endpoints for viewing and managing analysis history
  with automatic retention (keeps only 15 most recent per workspace).
  """

  use SparklineWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias Sparkline.Analysis
  alias SparklineWeb.JsonUtils

  tags(["Analysis History"])

  operation(:index,
    summary: "Get analysis history",
    description: """
    Retrieves the most recent successful analyses for the authenticated workspace.
    Results are ordered by creation date (newest first).

    Maximum retention is 15 analyses per workspace. Older analyses are
    automatically deleted when new ones are created.
    """,
    parameters: [
      %OpenApiSpex.Parameter{
        name: :limit,
        in: :query,
        description: "Number of analyses to return (1-100, default: 10)",
        required: false,
        schema: %OpenApiSpex.Schema{
          type: :integer,
          minimum: 1,
          maximum: 100,
          default: 10
        }
      }
    ],
    security: [%{"ApiKeyBearerAuth" => []}],
    responses: %{
      200 =>
        {"Analysis history retrieved", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisHistoryResponse"}},
      401 =>
        {"Unauthorized", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisHistoryErrorResponse"}},
      500 =>
        {"Internal server error", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisHistoryErrorResponse"}}
    }
  )

  def index(conn, params) do
    workspace_id = conn.assigns[:current_workspace_id]

    # Guard against nil workspace_id to prevent 500 errors
    if is_nil(workspace_id) do
      conn
      |> put_status(:forbidden)
      |> JsonUtils.safe_json(%{
        error: %{
          code: "workspace_required",
          message: "No workspace context available. Please ensure you have access to a workspace."
        }
      })
    else
      # Parse and validate limit parameter
      limit =
        case params["limit"] do
          nil ->
            10

          limit_str when is_binary(limit_str) ->
            case Integer.parse(limit_str) do
              {num, ""} when num > 0 ->
                # Clamp to maximum of 100
                min(num, 100)

              _ ->
                10
            end

          limit when is_integer(limit) and limit > 0 ->
            # Clamp to maximum of 100
            min(limit, 100)

          _ ->
            10
        end

      try do
        # Fetch analyses with limit
        analyses = Analysis.list_workspace_analyses(workspace_id, limit: limit)

        # Format response
        response = %{
          data: Enum.map(analyses, &format_analysis/1),
          meta: %{
            count: Enum.count(analyses),
            limit: limit
          }
        }

        conn
        |> put_status(:ok)
        |> JsonUtils.safe_json(response)
      rescue
        error ->
          conn
          |> put_status(:internal_server_error)
          |> JsonUtils.safe_json(%{
            error: %{
              code: "database_error",
              message: "Failed to retrieve analysis history",
              details: inspect(error)
            }
          })
      end
    end
  end

  operation(:delete,
    summary: "Delete an analysis",
    description: """
    Deletes a specific analysis from the history.
    Only analyses belonging to the authenticated workspace can be deleted.
    """,
    parameters: [
      %OpenApiSpex.Parameter{
        name: :id,
        in: :path,
        description: "Analysis ID (UUID)",
        required: true,
        schema: %OpenApiSpex.Schema{
          type: :string,
          format: :uuid
        }
      }
    ],
    security: [%{"ApiKeyBearerAuth" => []}],
    responses: %{
      204 => "Analysis deleted successfully",
      401 =>
        {"Unauthorized", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisHistoryErrorResponse"}},
      404 =>
        {"Analysis not found", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisHistoryErrorResponse"}},
      500 =>
        {"Internal server error", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisHistoryErrorResponse"}}
    }
  )

  def delete(conn, %{"id" => id}) do
    workspace_id = conn.assigns[:current_workspace_id]

    # Guard against nil workspace_id to prevent 500 errors
    if is_nil(workspace_id) do
      conn
      |> put_status(:forbidden)
      |> JsonUtils.safe_json(%{
        error: %{
          code: "workspace_required",
          message: "No workspace context available. Please ensure you have access to a workspace."
        }
      })
    else
      case Analysis.delete_workspace_analysis(id, workspace_id) do
        {:ok, _} ->
          conn
          |> send_resp(:no_content, "")

        {:error, :not_found} ->
          conn
          |> put_status(:not_found)
          |> JsonUtils.safe_json(%{
            error: %{
              code: "not_found",
              message: "Analysis not found or does not belong to this workspace"
            }
          })

        {:error, reason} ->
          conn
          |> put_status(:internal_server_error)
          |> JsonUtils.safe_json(%{
            error: %{
              code: "deletion_failed",
              message: "Failed to delete analysis",
              details: inspect(reason)
            }
          })
      end
    end
  end

  # Private helper to format analysis for response
  defp format_analysis(analysis) do
    # Extract vision-related fields from input_metadata
    input_metadata = Map.get(analysis, :input_metadata, %{}) || %{}
    image_url = Map.get(input_metadata, "image_url")
    has_vision = Map.get(input_metadata, "has_vision", false) || not is_nil(image_url)

    %{
      id: analysis.id,
      input_type: analysis.input_type,
      input_content: truncate_content(analysis.input_content),
      platform: analysis.platform || "unknown",
      confidence_score: format_score(analysis.confidence_score),
      result_summary: analysis.result_summary,
      processing_time_ms: analysis.processing_time_ms,
      created_at: format_datetime(analysis.created_at),
      status: analysis.status,
      permalink: "/api/v1/analyses/#{analysis.id}",
      has_vision: has_vision,
      image_url: image_url
    }
  end

  defp truncate_content(nil), do: nil
  defp truncate_content(content) when byte_size(content) <= 200, do: content

  defp truncate_content(content) do
    String.slice(content, 0, 197) <> "..."
  end

  defp format_score(nil), do: nil
  defp format_score(score) when is_float(score), do: Float.round(score, 2)
  defp format_score(score), do: score

  defp format_datetime(nil), do: nil

  defp format_datetime(%DateTime{} = datetime) do
    DateTime.to_iso8601(datetime)
  end

  defp format_datetime(%NaiveDateTime{} = datetime) do
    datetime
    |> DateTime.from_naive!("Etc/UTC")
    |> DateTime.to_iso8601()
  end

  defp format_datetime(datetime), do: to_string(datetime)
end
