defmodule SparklineWeb.Api.V1.AnalysisController do
  @moduledoc """
  API controller for content analysis endpoints.
  """

  use SparklineWeb, :controller
  use OpenApiSpex.ControllerSpecs
  alias SparklineWeb.JsonUtils

  alias Sparkline.Analysis

  alias SparklineWeb.Schemas.AnalysisApi.{
    AnalysisCreateRequest,
    AnalysisResponse,
    AnalysisListResponse,
    AnalysisStatsResponse
  }

  alias SparklineWeb.Schemas.AuthApi.ErrorResponse

  action_fallback SparklineWeb.FallbackController

  # Enforce quota before analysis actions
  plug SparklineWeb.Plugs.QuotaEnforcer, [event_type: "analysis"] when action in [:create, :retry]

  operation(:create,
    summary: "Create content analysis",
    description: "Analyze text, image, or combined content with AI-powered insights",
    request_body: {"Analysis request", "application/json", AnalysisCreateRequest},
    responses: %{
      202 => {"Analysis started", "application/json", AnalysisResponse},
      400 => {"Invalid request", "application/json", ErrorResponse},
      401 => {"Not authenticated", "application/json", ErrorResponse},
      too_many_requests: {"Quota exceeded", "application/json", ErrorResponse}
    },
    security: [%{"ApiKeyBearerAuth" => []}],
    tags: ["Analysis"]
  )

  @doc """
  POST /api/v1/analyze
  Main analysis endpoint with vision support.

  Accepts:
  - Standard text analysis: {"content": "text to analyze"}
  - Vision analysis: {"image_url": "https://...", "caption": "optional context"}
  - Combined analysis: {"content": "text", "image_url": "https://..."}
  """
  def create(conn, params) do
    workspace_id = conn.assigns.current_workspace_id

    analysis_params =
      params
      |> Map.take([
        "content",
        "image_url",
        "caption",
        "platform",
        "mode",
        "metadata",
        "external_id",
        "title"
      ])
      |> normalize_params()
      |> Map.put("workspace_id", workspace_id)
      |> Map.put("api_key_id", conn.assigns.current_api_key.id)

    with {:ok, analysis} <- Analysis.create_analysis(analysis_params) do
      conn
      |> put_status(:accepted)
      |> render(:show, analysis: analysis)
    end
  end

  operation(:show,
    summary: "Get analysis result",
    description: "Retrieve a specific analysis by ID",
    parameters: [
      id: [
        in: :path,
        type: :string,
        description: "Analysis UUID",
        required: true
      ]
    ],
    responses: %{
      200 => {"Analysis retrieved", "application/json", AnalysisResponse},
      404 => {"Analysis not found", "application/json", ErrorResponse},
      401 => {"Not authenticated", "application/json", ErrorResponse}
    },
    security: [%{"ApiKeyBearerAuth" => []}],
    tags: ["Analysis"]
  )

  @doc """
  GET /api/v1/analyses/:id
  Get analysis result.
  """
  def show(conn, %{"id" => id}) do
    workspace_id = conn.assigns.current_workspace_id

    with {:ok, uuid} <- Ecto.UUID.cast(id),
         analysis when not is_nil(analysis) <-
           Analysis.get_analysis_for_workspace(uuid, workspace_id) do
      render(conn, :show, analysis: analysis)
    else
      nil -> {:error, :not_found}
      :error -> {:error, :bad_request, "Invalid analysis ID format"}
    end
  end

  operation(:index,
    summary: "List analyses",
    description: "List all analyses for the workspace with pagination",
    parameters: [
      page: [
        in: :query,
        type: :integer,
        description: "Page number (default: 1)",
        required: false
      ],
      per_page: [
        in: :query,
        type: :integer,
        description: "Items per page (default: 20, max: 100)",
        required: false
      ]
    ],
    responses: %{
      200 => {"Analyses list", "application/json", AnalysisListResponse},
      401 => {"Not authenticated", "application/json", ErrorResponse}
    },
    security: [%{"ApiKeyBearerAuth" => []}],
    tags: ["Analysis"]
  )

  @doc """
  GET /api/v1/analyses
  List analyses for workspace.
  """
  def index(conn, params) do
    workspace_id = conn.assigns.current_workspace_id

    page = params |> Map.get("page", "1") |> String.to_integer()
    per_page = params |> Map.get("per_page", "20") |> String.to_integer() |> min(100)

    %{entries: analyses, metadata: pagination} =
      Analysis.list_analyses(workspace_id, %{
        "page" => page,
        "per_page" => per_page
      })

    conn
    |> put_resp_header("x-total-count", to_string(pagination.total_entries))
    |> put_resp_header("x-page", to_string(pagination.page_number))
    |> put_resp_header("x-per-page", to_string(pagination.page_size))
    |> render(:index, analyses: analyses, metadata: pagination)
  end

  operation(:delete,
    summary: "Delete analysis",
    description: "Archive an analysis (soft delete)",
    parameters: [
      id: [
        in: :path,
        type: :string,
        description: "Analysis UUID",
        required: true
      ]
    ],
    responses: %{
      204 => "Analysis deleted",
      404 => {"Analysis not found", "application/json", ErrorResponse},
      401 => {"Not authenticated", "application/json", ErrorResponse}
    },
    security: [%{"ApiKeyBearerAuth" => []}],
    tags: ["Analysis"]
  )

  @doc """
  DELETE /api/v1/analyses/:id
  Delete (archive) an analysis.
  """
  def delete(conn, %{"id" => id}) do
    workspace_id = conn.assigns.current_workspace_id

    with {:ok, uuid} <- Ecto.UUID.cast(id),
         analysis when not is_nil(analysis) <-
           Analysis.get_analysis_for_workspace(uuid, workspace_id),
         {:ok, _} <- Analysis.archive_analysis(analysis) do
      send_resp(conn, :no_content, "")
    else
      nil -> {:error, :not_found}
      :error -> {:error, :bad_request, "Invalid analysis ID format"}
    end
  end

  operation(:retry,
    summary: "Retry failed analysis",
    description: "Retry a failed or cancelled analysis",
    parameters: [
      id: [
        in: :path,
        type: :string,
        description: "Analysis UUID",
        required: true
      ]
    ],
    responses: %{
      202 => {"Retry started", "application/json", AnalysisResponse},
      404 => {"Analysis not found", "application/json", ErrorResponse},
      400 => {"Cannot retry", "application/json", ErrorResponse},
      401 => {"Not authenticated", "application/json", ErrorResponse},
      too_many_requests: {"Quota exceeded", "application/json", ErrorResponse}
    },
    security: [%{"ApiKeyBearerAuth" => []}],
    tags: ["Analysis"]
  )

  @doc """
  POST /api/v1/analyses/:id/retry
  Retry a failed analysis.
  """
  def retry(conn, %{"id" => id}) do
    workspace_id = conn.assigns.current_workspace_id

    with {:ok, uuid} <- Ecto.UUID.cast(id),
         analysis when not is_nil(analysis) <-
           Analysis.get_analysis_for_workspace(uuid, workspace_id),
         true <- analysis.status in ["failed", "cancelled"],
         {:ok, updated} <-
           Analysis.update_analysis(analysis, %{
             status: "pending",
             retry_count: analysis.retry_count + 1
           }) do
      # Restart analysis
      Task.start(fn -> Analysis.execute_analysis(updated) end)

      conn
      |> put_status(:accepted)
      |> render(:show, analysis: updated)
    else
      nil -> {:error, :not_found}
      false -> {:error, :bad_request, "Analysis cannot be retried"}
      :error -> {:error, :bad_request, "Invalid analysis ID format"}
    end
  end

  operation(:stats,
    summary: "Get analysis statistics",
    description: "Retrieve workspace analysis statistics",
    responses: %{
      200 => {"Statistics retrieved", "application/json", AnalysisStatsResponse},
      401 => {"Not authenticated", "application/json", ErrorResponse}
    },
    security: [%{"ApiKeyBearerAuth" => []}],
    tags: ["Analysis"]
  )

  @doc """
  GET /api/v1/analyses/stats
  Get analysis statistics for workspace.
  """
  def stats(conn, _params) do
    workspace_id = conn.assigns.current_workspace_id
    stats = Analysis.get_statistics(workspace_id)

    JsonUtils.safe_json(conn, %{
      data: %{
        total_analyses: stats.total || 0,
        completed: stats.completed || 0,
        failed: stats.failed || 0,
        processing: stats.processing || 0,
        average_processing_time_ms: stats.avg_processing_time || 0
      }
    })
  end

  # Private functions

  defp normalize_params(params) do
    %{
      "input_type" => get_input_type(params),
      "input_content" => params["content"],
      "input_metadata" => build_metadata(params),
      # ALWAYS use CORE (LITE is internal only)
      "analysis_type" => "core",
      "external_id" => params["external_id"],
      "title" => params["title"],
      "image_url" => params["image_url"],
      "caption" => params["caption"]
    }
  end

  defp get_input_type(params) do
    cond do
      params["image_url"] && params["content"] -> "combined"
      params["image_url"] -> "image"
      params["image"] -> "image"
      params["url"] -> "url"
      true -> "text"
    end
  end

  defp build_metadata(params) do
    base_metadata = params["metadata"] || %{}

    metadata =
      base_metadata
      |> Map.put("platform", normalize_platform(params["platform"]))
      |> Map.put("request_time", DateTime.utc_now() |> DateTime.to_iso8601())

    # Add vision-specific metadata
    metadata =
      if params["image_url"] do
        metadata
        |> Map.put("has_vision", true)
        |> Map.put("vision_caption", params["caption"])
      else
        metadata
      end

    metadata
  end

  # REMOVED: Mode switching eliminated - CORE is the only public mode
  # LITE exists only internally as baseline validator

  defp normalize_platform(nil), do: nil

  defp normalize_platform(platform) when is_binary(platform) do
    platform
    |> String.downcase()
    |> case do
      "x" -> "x"
      "twitter" -> "x"
      "instagram" -> "instagram"
      "ig" -> "instagram"
      "tiktok" -> "tiktok"
      "linkedin" -> "linkedin"
      "facebook" -> "facebook"
      "fb" -> "facebook"
      "threads" -> "facebook"  # canonicalize threads to facebook
      other -> other
    end
  end
end
