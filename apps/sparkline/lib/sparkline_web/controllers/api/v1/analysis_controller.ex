defmodule SparklineWeb.Api.V1.AnalysisController do
  @moduledoc """
  API controller for content analysis endpoints.
  """

  use SparklineWeb, :controller
  use OpenApiSpex.ControllerSpecs
  alias SparklineWeb.JsonUtils

  alias Sparkline.Analysis

  alias Sparkline.Analysis.{
    Input,
    ValidityGateIntegration,
    DualComparisonEngine,
    CounterfactualContractFixer
  }

  alias Sparkline.Billing.LedgerIntegration

  require Logger

  # Configuration constants for timeout handling
  # 60 seconds - match dual endpoint OpenAPI expectation
  @default_wait_timeout_ms 60_000
  # 5 minutes - match dual endpoint OpenAPI maximum (async analysis)
  @max_wait_timeout_ms 300_000
  # 30 seconds - max HTTP wait per PRODUCT CONTRACT
  @max_http_wait_timeout_ms 30_000
  # 30 seconds - threshold for long timeout warning
  @long_timeout_threshold_ms 30_000

  # Schema aliases removed - using OpenApiSpex.Reference for proper component references

  # These aliases are used in OpenApiSpex operation specs as string references
  # They appear as references like {"$ref": "#/components/schemas/DualAnalysisRequest"}
  # Dialyzer sees them as unused but they're actually referenced via OpenApiSpex macros
  # credo:disable-for-lines:10 Credo.Check.Warning.UnusedAliases
  alias SparklineWeb.Schemas.DualAnalysisApi.DualAnalysisErrorResponse
  alias SparklineWeb.Schemas.DualAnalysisApi.DualAnalysisRequest
  alias SparklineWeb.Schemas.DualAnalysisApi.DualAnalysisResponse
  alias SparklineWeb.Schemas.DualAnalysisApi.DualHistoryResponse

  @compile {:no_warn_unused,
            [
              DualAnalysisRequest,
              DualAnalysisResponse,
              DualHistoryResponse,
              DualAnalysisErrorResponse
            ]}

  action_fallback SparklineWeb.FallbackController

  # NOTE: Credit charging moved to after-preflight validation for consistency
  # with SparklineAnalyzeController credit charging policy

  operation(:create,
    summary: "Create content analysis",
    description:
      "Analyze text, image, or combined content with AI-powered insights. Returns a minimal response with ID and permalink for async retrieval.",
    request_body:
      {"Analysis request", "application/json",
       %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisCreateRequest"}},
    responses: %{
      202 =>
        {"Analysis accepted", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisCreateResponse"}},
      400 =>
        {"Invalid request", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}},
      too_many_requests:
        {"Quota exceeded", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}}
    },
    security: [%{"ApiKeyBearerAuth" => []}],
    tags: ["Analyze"]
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

    # Extract interpret flag (for parity with sync endpoint)
    interpret = params["interpret"] == "true" || params["interpret"] == true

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
      |> store_interpret_flag(interpret)

    with {:ok, analysis} <- Analysis.create_analysis(analysis_params) do
      # OPTION B: Return canonical skeleton immediately with status in meta
      # This ensures identical response shape for async and sync endpoints
      conn
      |> put_status(:accepted)
      |> render(:canonical, analysis: analysis, conn: conn)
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
      200 =>
        {"Analysis retrieved", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisResponse"}},
      404 =>
        {"Analysis not found", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}}
    },
    security: [%{"ApiKeyBearerAuth" => []}],
    tags: ["Analyze"]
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
      # CRITICAL: Return canonical structure for ALL states
      # Status differentiation happens via values, not structure
      status_code = if analysis.status == "completed", do: :ok, else: :accepted

      conn
      |> put_status(status_code)
      |> render(:canonical, analysis: analysis, conn: conn)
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
      200 =>
        {"Analyses list", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisListResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}}
    },
    security: [%{"ApiKeyBearerAuth" => []}],
    tags: ["Analyze"]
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
      404 =>
        {"Analysis not found", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}}
    },
    security: [%{"ApiKeyBearerAuth" => []}],
    tags: ["Analyze"]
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
      202 =>
        {"Retry started", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisResponse"}},
      404 =>
        {"Analysis not found", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}},
      400 =>
        {"Cannot retry", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}},
      too_many_requests:
        {"Quota exceeded", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}}
    },
    security: [%{"ApiKeyBearerAuth" => []}],
    tags: ["Analyze"]
  )

  @doc """
  POST /api/v1/analyses/:id/retry
  Retry a failed analysis.
  """
  def retry(conn, %{"analysis_id" => id}) do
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
      200 =>
        {"Statistics retrieved", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisStatsResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}}
    },
    security: [%{"ApiKeyBearerAuth" => []}],
    tags: ["Analyze"]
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

  operation(:create_jwt,
    summary: "Create content analysis (JWT-based)",
    description:
      "Analyze text, image, or combined content with AI-powered insights using JWT authentication. Returns a minimal response with ID and permalink for async retrieval. Frontend-friendly alternative that doesn't require API key handling.",
    request_body:
      {"Analysis request", "application/json",
       %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisCreateRequest"}},
    parameters: [
      workspace_id: [
        in: :header,
        name: "X-Workspace-ID",
        type: :string,
        description: "Optional. If omitted, the API uses the user's default/first workspace.",
        required: false
      ]
    ],
    responses: %{
      202 =>
        {"Analysis accepted", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisCreateResponse"}},
      402 =>
        {"Insufficient credits", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}},
      400 =>
        {"Missing workspace header", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}},
      403 =>
        {"User not member of workspace", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}},
      too_many_requests:
        {"Quota exceeded", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Analyze"]
  )

  @doc """
  POST /api/v1/analyze_jwt
  JWT-based analysis endpoint for frontend integration.

  Query Parameters:
  - wait: true (default) | false - Block for completion or return async
  - timeout_ms: milliseconds (default 5000, max 30000) - Max wait time

  Returns:
  - 200 OK with canonical JSON (wait=true and completes)
  - 202 Accepted with wrapper (wait=false or timeout)

  Authentication: Authorization: Bearer <JWT>
  Required Header: X-Workspace-ID: <uuid>

  Behavior:
  1. Authenticate user via JWT
  2. Resolve workspace using X-Workspace-ID header
  3. Enforce membership: user must be a member of the workspace
  4. Get or create workspace API key for tracking
  5. CHECK CREDITS before processing (consume after validation)
  6. If wait=true: Block for completion and return canonical JSON
  7. If wait=false: Return minimal wrapper with ID and permalink
  """
  def create_jwt(conn, params) do
    user = Sparkline.Auth.Guardian.Plug.current_resource(conn)

    # Debug logging for image awareness
    if params["image_url"] do
      Logger.info("VISION DEBUG: Received image_url in params",
        image_url: params["image_url"],
        has_content: params["content"] != nil
      )
    end

    # Ensure user is authenticated
    if user == nil do
      conn
      |> put_status(:unauthorized)
      |> JsonUtils.safe_json(%{
        error: %{code: "unauthorized", message: "Authentication required"}
      })
    else
      # Extract wait and timeout parameters from query string
      wait = get_wait_param(conn.params)
      timeout_ms = get_timeout_param(conn.params)

      with {:ok, workspace_id} <- get_workspace_id_from_header(conn, user),
           {:ok, workspace} <- get_workspace_with_access(user, workspace_id),
           {:ok, api_key} <- get_or_create_workspace_api_key(workspace_id) do
        # Normalize conn.assigns for shared logic
        conn =
          conn
          |> assign(:current_workspace_id, workspace_id)
          |> assign(:current_workspace, workspace)
          |> assign(:current_api_key, api_key)

        # CRITICAL FIX: Check credits BEFORE processing (but don't charge yet)
        # This prevents the bypass where users with 0 credits could still analyze
        request_id = Ecto.UUID.generate()

        case LedgerIntegration.check_quota(workspace_id, "analysis", 1) do
          {:ok, :within_quota, _} ->
            # Credits available, continue with validity checking
            perform_jwt_analysis_with_credits(
              conn,
              params,
              request_id,
              workspace_id,
              wait,
              timeout_ms
            )

          {:error, :quota_exceeded, _} ->
            # No credits available - return 402 Payment Required
            conn
            |> put_status(:payment_required)
            |> JsonUtils.safe_json(%{
              error: %{
                code: "insufficient_credits",
                message: "No credits available. Please purchase credits.",
                upgrade_url: "/billing"
              }
            })
        end
      else
        {:error, :bad_request, message} ->
          conn
          |> put_status(:bad_request)
          |> JsonUtils.safe_json(%{error: %{code: "bad_request", message: message}})

        {:error, :not_found, message} ->
          conn
          |> put_status(:not_found)
          |> JsonUtils.safe_json(%{error: %{code: "not_found", message: message}})

        {:error, :forbidden, message} ->
          conn
          |> put_status(:forbidden)
          |> JsonUtils.safe_json(%{error: %{code: "forbidden", message: message}})

        {:error, :internal_server_error, message} ->
          conn
          |> put_status(:internal_server_error)
          |> JsonUtils.safe_json(%{error: %{code: "internal_server_error", message: message}})
      end
    end
  end

  operation(:create_jwt_dual,
    summary: "Dual post comparison analysis with JWT authentication",
    description: """
    Analyze and compare two posts to determine which performs better.

    **Authentication**: Requires JWT Bearer token
    **Cost**: Exactly 2 credits (2 analyses × 1 credit each)
    **Processing**: Sequential analysis of both posts followed by comparison
    **Returns**: Complete analysis results for both posts plus comparison insights

    The comparison uses the LOCKED schema specification with exact field requirements.
    Winner determination is based on weighted scoring across multiple viral metrics.
    """,
    request_body:
      {"Dual analysis request", "application/json",
       %OpenApiSpex.Reference{"$ref": "#/components/schemas/DualAnalysisRequest"}},
    responses: %{
      200 =>
        {"Dual analysis successful", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/DualAnalysisResponse"}},
      400 =>
        {"Invalid request", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/DualAnalysisErrorResponse"}},
      401 =>
        {"Authentication required", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/DualAnalysisErrorResponse"}},
      402 =>
        {"Insufficient credits", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/DualAnalysisErrorResponse"}},
      422 =>
        {"Validation failed", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/DualAnalysisErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Dual Analysis"],
    parameters: [
      %OpenApiSpex.Parameter{
        name: "X-Workspace-ID",
        in: :header,
        description: "Optional. If omitted, the API uses the user's default/first workspace.",
        required: false,
        schema: %OpenApiSpex.Schema{type: :string, format: :uuid}
      },
      %OpenApiSpex.Parameter{
        name: "wait",
        in: :query,
        description: "Wait for analysis completion (default: true)",
        required: false,
        schema: %OpenApiSpex.Schema{type: :boolean, default: true}
      },
      %OpenApiSpex.Parameter{
        name: "timeout",
        in: :query,
        description: "Analysis timeout in seconds (default: 60)",
        required: false,
        schema: %OpenApiSpex.Schema{type: :integer, minimum: 1, maximum: 300, default: 60}
      }
    ]
  )

  @doc """
  Analyze two posts with JWT auth and generate comparison.

  Costs exactly 2 credits (2 analyses).
  Returns post_a analysis + post_b analysis + comparison + meta.
  """
  def create_jwt_dual(conn, params) do
    user = Sparkline.Auth.Guardian.Plug.current_resource(conn)

    # Ensure user is authenticated
    if user == nil do
      conn
      |> put_status(:unauthorized)
      |> JsonUtils.safe_json(%{
        error: %{code: "unauthorized", message: "Authentication required"}
      })
    else
      # Extract wait and timeout parameters from query string
      wait = get_wait_param(conn.params)
      timeout_ms = get_timeout_param(conn.params)

      with {:ok, workspace_id} <- get_workspace_id_from_header(conn, user),
           {:ok, workspace} <- get_workspace_with_access(user, workspace_id),
           {:ok, api_key} <- get_or_create_workspace_api_key(workspace_id) do
        # Normalize conn.assigns for shared logic
        conn =
          conn
          |> assign(:current_workspace_id, workspace_id)
          |> assign(:current_workspace, workspace)
          |> assign(:current_api_key, api_key)

        # Check credits for 2 analyses BEFORE processing
        request_id = Ecto.UUID.generate()

        case LedgerIntegration.check_quota(workspace_id, "analysis", 2) do
          {:ok, :within_quota, _} ->
            # Credits available, continue with dual analysis
            perform_dual_jwt_analysis_with_credits(
              conn,
              params,
              request_id,
              workspace_id,
              wait,
              timeout_ms
            )

          {:error, :quota_exceeded, _} ->
            # No credits available - return 402 Payment Required
            conn
            |> put_status(:payment_required)
            |> JsonUtils.safe_json(%{
              error: %{
                code: "insufficient_credits",
                message:
                  "Insufficient credits for dual analysis. Need 2 credits, please purchase more.",
                upgrade_url: "/billing"
              }
            })
        end
      else
        {:error, :bad_request, message} ->
          conn
          |> put_status(:bad_request)
          |> JsonUtils.safe_json(%{error: %{code: "bad_request", message: message}})

        {:error, :not_found, message} ->
          conn
          |> put_status(:not_found)
          |> JsonUtils.safe_json(%{error: %{code: "not_found", message: message}})

        {:error, :forbidden, message} ->
          conn
          |> put_status(:forbidden)
          |> JsonUtils.safe_json(%{error: %{code: "forbidden", message: message}})

        {:error, :internal_server_error, message} ->
          conn
          |> put_status(:internal_server_error)
          |> JsonUtils.safe_json(%{error: %{code: "internal_server_error", message: message}})
      end
    end
  end

  operation(:show_jwt,
    summary: "Get analysis result (JWT-based)",
    description:
      "Retrieve a specific analysis by ID using JWT authentication. Frontend-friendly alternative that doesn't require API key handling.",
    parameters: [
      id: [
        in: :path,
        type: :string,
        description: "Analysis UUID",
        required: true
      ],
      workspace_id: [
        in: :header,
        name: "X-Workspace-ID",
        type: :string,
        description: "Optional. If omitted, the API uses the user's default/first workspace.",
        required: false
      ]
    ],
    responses: %{
      200 =>
        {"Analysis retrieved", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisResponse"}},
      400 =>
        {"Missing workspace header", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}},
      403 =>
        {"User not member of workspace", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}},
      404 =>
        {"Analysis not found", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Analyze"]
  )

  @doc """
  GET /api/v1/analyses/:id
  JWT-based polling endpoint for retrieving analysis results.

  Query Parameters:
  - format: "canonical" | "wrapper" (default) - Response format

  Authentication: Authorization: Bearer <JWT>
  Required Header: X-Workspace-ID: <uuid>

  Behavior:
  1. Authenticate user via JWT
  2. Resolve workspace using X-Workspace-ID header
  3. Enforce membership: user must be a member of the workspace
  4. Get or create workspace API key (for consistency with create_jwt)
  5. Return canonical JSON if format=canonical, else wrapper
  6. Canonical format returns root-level structure without wrapper

  This endpoint mirrors create_jwt authentication exactly to ensure consistent behavior.
  """
  def show_jwt(conn, %{"id" => id}) do
    user = Sparkline.Auth.Guardian.Plug.current_resource(conn)

    # Ensure user is authenticated
    if user == nil do
      conn
      |> put_status(:unauthorized)
      |> JsonUtils.safe_json(%{
        error: %{code: "unauthorized", message: "Authentication required"}
      })
    else
      with {:ok, workspace_id} <- get_workspace_id_from_header(conn, user),
           {:ok, workspace} <- get_workspace_with_access(user, workspace_id),
           {:ok, api_key} <- get_or_create_workspace_api_key(workspace_id),
           {:ok, uuid} <- Ecto.UUID.cast(id),
           analysis when not is_nil(analysis) <-
             Analysis.get_analysis_for_workspace(uuid, workspace_id) do
        # Normalize conn.assigns
        conn =
          conn
          |> assign(:current_workspace_id, workspace_id)
          |> assign(:current_workspace, workspace)
          |> assign(:current_api_key, api_key)

        # Always return canonical, adjust status code based on completion
        # Format parameter is now ignored - always canonical
        status_code = if analysis.status == "completed", do: :ok, else: :accepted

        conn
        |> put_status(status_code)
        |> render(:canonical, analysis: analysis, conn: conn)
      else
        nil ->
          {:error, :not_found}

        :error ->
          {:error, :bad_request, "Invalid analysis ID format"}

        {:error, :bad_request, message} ->
          conn
          |> put_status(:bad_request)
          |> JsonUtils.safe_json(%{error: %{code: "bad_request", message: message}})

        {:error, :not_found, message} ->
          conn
          |> put_status(:not_found)
          |> JsonUtils.safe_json(%{error: %{code: "not_found", message: message}})

        {:error, :forbidden, message} ->
          conn
          |> put_status(:forbidden)
          |> JsonUtils.safe_json(%{error: %{code: "forbidden", message: message}})

        {:error, :internal_server_error, message} ->
          conn
          |> put_status(:internal_server_error)
          |> JsonUtils.safe_json(%{error: %{code: "internal_server_error", message: message}})
      end
    end
  end

  # Private functions

  defp get_workspace_id_from_header(conn, user) do
    case get_req_header(conn, "x-workspace-id") do
      [workspace_id | _] when workspace_id != "" ->
        case Ecto.UUID.cast(workspace_id) do
          {:ok, uuid} -> {:ok, uuid}
          :error -> {:error, :bad_request, "Invalid workspace ID format"}
        end

      _ ->
        # No header provided - try to get user's default workspace
        get_default_workspace_id(user)
    end
  end

  defp get_default_workspace_id(user) do
    case Sparkline.Workspace.list_user_workspaces(user) do
      [{workspace, _role} | _] ->
        {:ok, workspace.id}

      [] ->
        {:error, :bad_request, "User has no workspaces. Please create or join a workspace first."}
    end
  end

  defp get_workspace_with_access(user, workspace_id) do
    case Sparkline.Workspace.get_workspace(workspace_id) do
      nil ->
        {:error, :not_found, "Workspace not found"}

      workspace ->
        if Sparkline.Workspace.user_has_access?(user, workspace) do
          {:ok, workspace}
        else
          {:error, :forbidden, "User is not a member of this workspace"}
        end
    end
  end

  # Gets an existing workspace API key or creates one if none exists.
  # This function has a side effect: it will create a new API key if needed.
  # The name explicitly indicates this behavior to prevent confusion.
  @doc false
  defp get_or_create_workspace_api_key(workspace_id) do
    # Find the workspace's active API key (prioritize "Lovable Integration" key)
    # This mirrors the logic from SparklineApiKeyController
    import Ecto.Query

    api_key =
      Sparkline.Auth.ApiKey
      |> where([k], k.workspace_id == ^workspace_id)
      |> where([k], is_nil(k.revoked_at))
      |> where(
        [k],
        k.name == "Lovable Integration" or is_nil(k.expires_at) or
          k.expires_at > ^DateTime.utc_now()
      )
      |> order_by([k], [
        fragment("CASE WHEN ? = 'Lovable Integration' THEN 0 ELSE 1 END", k.name),
        desc: k.inserted_at
      ])
      |> limit(1)
      |> Sparkline.Repo.one()

    case api_key do
      nil ->
        # Self-healing: Automatically create an integration key if none exists
        create_workspace_integration_key(workspace_id)

      key ->
        {:ok, key}
    end
  end

  # Self-healing function that automatically creates a workspace integration API key.
  # This ensures the JWT endpoint never returns 409 due to missing API keys.
  # Returns {:ok, key} on success or {:error, reason} on failure.
  # The function is idempotent and concurrency-safe using database unique constraints.
  @doc false
  defp create_workspace_integration_key(workspace_id) do
    import Ecto.Query

    # First, try to find any existing active API key
    existing_key =
      Sparkline.Auth.ApiKey
      |> where([k], k.workspace_id == ^workspace_id)
      |> where([k], is_nil(k.revoked_at))
      |> where(
        [k],
        k.name in ["JWT Auto-Provisioned", "Lovable Integration"] or
          is_nil(k.expires_at) or k.expires_at > ^DateTime.utc_now()
      )
      |> order_by([k], [
        # Prioritize Lovable Integration, then JWT Auto-Provisioned, then others
        fragment(
          "CASE WHEN ? = 'Lovable Integration' THEN 0
                WHEN ? = 'JWT Auto-Provisioned' THEN 1
                ELSE 2 END",
          k.name,
          k.name
        ),
        desc: k.inserted_at
      ])
      |> limit(1)
      |> Sparkline.Repo.one()

    case existing_key do
      nil ->
        # No existing key, create one
        create_auto_provisioned_key(workspace_id)

      key ->
        # Key exists, return it
        {:ok, key}
    end
  end

  defp create_auto_provisioned_key(workspace_id) do
    attrs = %{
      "name" => "JWT Auto-Provisioned",
      "description" => "Automatically provisioned API key for JWT analyze endpoint",
      # System-created, no specific user
      "created_by_id" => nil,
      "permissions" => ["sparkline.analyze"],
      "metadata" => %{
        "source" => "jwt_endpoint_self_healing",
        "auto_provisioned" => true,
        "created_at" => DateTime.utc_now() |> DateTime.to_iso8601()
      }
    }

    case Sparkline.Auth.create_api_key(workspace_id, attrs) do
      {:ok, api_key, _raw_key} ->
        Logger.info("Auto-provisioned API key for workspace",
          workspace_id: workspace_id,
          api_key_id: api_key.id,
          source: "jwt_endpoint_self_healing"
        )

        {:ok, api_key}

      {:error, %Ecto.Changeset{} = changeset} ->
        # Log the detailed error for debugging
        Logger.debug("API key creation failed, checking for race condition",
          workspace_id: workspace_id,
          errors: inspect(changeset.errors),
          changeset: inspect(changeset)
        )

        # Check if it's any constraint violation (most likely our unique constraint)
        # In concurrent scenarios, another process might have created the key
        if has_constraint_error?(changeset) do
          Logger.info("Race condition detected, fetching existing key",
            workspace_id: workspace_id
          )

          # Another process created the key, fetch it
          fetch_existing_auto_key(workspace_id)
        else
          Logger.error("Failed to auto-provision API key",
            workspace_id: workspace_id,
            errors: changeset.errors
          )

          {:error, :internal_server_error, "Failed to provision API key"}
        end

      {:error, reason} ->
        Logger.error("Failed to auto-provision API key",
          workspace_id: workspace_id,
          reason: inspect(reason)
        )

        {:error, :internal_server_error, "Failed to provision API key"}
    end
  end

  defp fetch_existing_auto_key(workspace_id) do
    import Ecto.Query

    key =
      Sparkline.Auth.ApiKey
      |> where([k], k.workspace_id == ^workspace_id)
      |> where([k], is_nil(k.revoked_at))
      |> where([k], k.name == "JWT Auto-Provisioned")
      |> limit(1)
      |> Sparkline.Repo.one()

    case key do
      nil ->
        # This shouldn't happen, but handle it gracefully
        {:error, :internal_server_error, "Failed to fetch auto-provisioned key"}

      key ->
        Logger.info("Found existing auto-provisioned key after race condition",
          workspace_id: workspace_id,
          api_key_id: key.id
        )

        {:ok, key}
    end
  end

  defp has_constraint_error?(changeset) do
    # Check if any errors have the constraint key set (indicates database constraint violation)
    # This will catch unique constraints, check constraints, etc.
    Enum.any?(changeset.errors, fn
      {_field, {_message, opts}} -> Keyword.has_key?(opts, :constraint)
      _ -> false
    end)
  end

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
        |> Map.put("image_url", params["image_url"])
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
      # canonicalize threads to facebook
      "threads" -> "facebook"
      other -> other
    end
  end

  # Store interpret flag in metadata for async worker to use
  defp store_interpret_flag(params, interpret) do
    metadata = Map.get(params, "metadata", %{})
    updated_metadata = Map.put(metadata, "interpret", interpret)
    Map.put(params, "metadata", updated_metadata)
  end

  # New helper functions for synchronous mode

  defp get_wait_param(params) do
    case Map.get(params, "wait") do
      "false" -> false
      "true" -> true
      false -> false
      # Default to wait=true for Lovable compatibility
      nil -> true
      _ -> true
    end
  end

  defp get_timeout_param(params) do
    # Support both timeout (seconds) and timeout_ms (milliseconds) parameters
    # Priority: timeout_ms > timeout > default
    requested_timeout_ms =
      cond do
        # Check for timeout_ms parameter (milliseconds)
        Map.has_key?(params, "timeout_ms") ->
          case Map.get(params, "timeout_ms") do
            value when is_binary(value) -> String.to_integer(value)
            value when is_integer(value) -> value
            _ -> @default_wait_timeout_ms
          end

        # Check for timeout parameter (seconds - dual endpoint compatibility)
        Map.has_key?(params, "timeout") ->
          case Map.get(params, "timeout") do
            value when is_binary(value) -> String.to_integer(value) * 1000
            value when is_integer(value) -> value * 1000
            _ -> @default_wait_timeout_ms
          end

        # Default to 60 seconds (matching OpenAPI spec)
        true ->
          @default_wait_timeout_ms
      end

    # Cap requested timeout at API maximum (for async processing)
    capped_timeout = min(requested_timeout_ms, @max_wait_timeout_ms)

    # PRODUCT CONTRACT: HTTP wait must not exceed 30 seconds
    # For wait=true requests, clamp to 30s regardless of requested timeout
    http_wait_timeout = min(capped_timeout, @max_http_wait_timeout_ms)

    # Emit telemetry for long timeout detection (>30s requested)
    if requested_timeout_ms > @long_timeout_threshold_ms do
      :telemetry.execute(
        [:billing, :timeout, :long_timeout_detected],
        %{
          requested_timeout_ms: requested_timeout_ms,
          capped_timeout_ms: capped_timeout,
          http_wait_timeout_ms: http_wait_timeout
        },
        %{threshold_ms: @long_timeout_threshold_ms}
      )

      Logger.info("Long timeout request clamped",
        requested_timeout_ms: requested_timeout_ms,
        capped_timeout_ms: capped_timeout,
        http_wait_timeout_ms: http_wait_timeout,
        threshold_ms: @long_timeout_threshold_ms
      )
    end

    # Return the HTTP wait timeout (always <= 30s)
    http_wait_timeout
  end

  # Synchronous analysis with wait

  # Helper to add deployment fingerprint fields to existing result_data meta
  defp add_deployment_fingerprint_to_meta(result_data) when is_map(result_data) do
    existing_meta = Map.get(result_data, "meta", %{})

    # Build fingerprint fields (same logic as ResponseFormatter)
    fingerprint_fields = %{
      "build_sha" =>
        System.get_env("BUILD_SHA") || System.get_env("FLY_IMAGE_REF") ||
          Application.get_env(:sparkline, :build_sha),
      "build_time_utc" =>
        System.get_env("BUILD_TIME") || System.get_env("FLY_DEPLOY_TIME") || build_time_fallback(),
      "release_id" => System.get_env("FLY_ALLOC_ID") || System.get_env("FLY_RELEASE_VERSION"),
      "app_name" => System.get_env("FLY_APP_NAME") || "sparkline-staging",
      "env" => determine_environment()
    }

    # Remove nil values
    fingerprint_fields = Enum.reject(fingerprint_fields, fn {_, v} -> is_nil(v) end) |> Map.new()

    # Merge fingerprint into existing meta
    updated_meta = Map.merge(existing_meta, fingerprint_fields)

    # Update the result_data with enhanced meta
    Map.put(result_data, "meta", updated_meta)
  end

  defp add_deployment_fingerprint_to_meta(result_data), do: result_data

  # Helper functions for fingerprinting (copied from ResponseFormatter)
  defp determine_environment do
    cond do
      System.get_env("FLY_APP_NAME") == "sparkline-staging" -> "staging"
      System.get_env("FLY_APP_NAME") == "sparkline" -> "production"
      System.get_env("MIX_ENV") == "prod" -> "production"
      System.get_env("MIX_ENV") == "dev" -> "development"
      System.get_env("MIX_ENV") == "test" -> "test"
      true -> "unknown"
    end
  end

  defp build_time_fallback do
    case :application.get_key(:sparkline, :vsn) do
      {:ok, _vsn} ->
        case Process.get(:build_time_cached) do
          nil ->
            timestamp = DateTime.utc_now() |> DateTime.to_iso8601()
            Process.put(:build_time_cached, timestamp)
            timestamp

          cached ->
            cached
        end

      _ ->
        nil
    end
  end

  # Helper function to perform a single analysis (no credit deduction)
  # Used by both create_jwt and create_jwt_dual
  defp perform_single_analysis(conn, params, wait, timeout_ms) do
    workspace_id = conn.assigns.current_workspace_id
    api_key = conn.assigns.current_api_key

    # Track start time for processing duration
    start_time = System.monotonic_time(:millisecond)

    # Extract interpret flag
    interpret = params["interpret"] == "true" || params["interpret"] == true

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
      |> Map.put("api_key_id", api_key.id)
      |> store_interpret_flag(interpret)

    # Debug logging for vision awareness
    if analysis_params["input_metadata"]["image_url"] do
      Logger.info("VISION DEBUG: After normalization",
        input_type: analysis_params["input_type"],
        has_image_url_in_metadata: analysis_params["input_metadata"]["image_url"] != nil,
        image_url: analysis_params["input_metadata"]["image_url"]
      )
    end

    if wait do
      # Synchronous mode - wait for completion and return canonical
      with {:ok, analysis} <- Analysis.create_analysis(analysis_params),
           {:ok, completed} <- wait_for_completion(analysis, timeout_ms) do
        # Calculate processing time
        end_time = System.monotonic_time(:millisecond)
        processing_time_ms = end_time - start_time

        # FINGERPRINT FIX: Ensure synchronous path also includes deployment fingerprint
        # Add deployment fingerprint fields to the existing meta if completed
        if completed.status == "completed" && completed.result_data do
          # Add deployment fingerprint to existing result_data meta
          updated_result_data = add_deployment_fingerprint_to_meta(completed.result_data)
          # Also add processing_time_ms to the analysis metadata
          updated_analysis = %{
            completed
            | result_data: updated_result_data,
              processing_time_ms: processing_time_ms
          }

          {:ok, updated_analysis}
        else
          # For non-completed or analyses without result_data, use as-is
          {:ok, %{completed | processing_time_ms: processing_time_ms}}
        end
      end
    else
      # Async mode - return canonical skeleton immediately
      with {:ok, analysis} <- Analysis.create_analysis(analysis_params) do
        {:ok, analysis}
      end
    end
  end

  # Universal wrapper function for operations with refund guarantee
  # This function ensures that ANY post-charge failure results in automatic refund
  defp execute_with_refund_guarantee(workspace_id, request_id, credit_amount, operation_fn) do
    # Emit telemetry for charge attempt
    :telemetry.execute(
      [:billing, :credits, :charged],
      %{amount: credit_amount},
      %{workspace_id: workspace_id, request_id: request_id}
    )

    try do
      # Execute the operation (which already charged credits)
      case operation_fn.() do
        {:ok, result} ->
          # Success - no refund needed
          {:ok, result}

        {:error, reason} = error ->
          # Operation failed after charging - MUST refund
          Logger.warning("Post-charge operation failed, initiating refund",
            workspace_id: workspace_id,
            request_id: request_id,
            amount: credit_amount,
            failure_reason: inspect(reason)
          )

          # Emit telemetry for refund attempt
          :telemetry.execute(
            [:billing, :credits, :refund_attempt],
            %{amount: credit_amount},
            %{workspace_id: workspace_id, request_id: request_id, reason: "post_charge_failure"}
          )

          # Attempt refund with unique idempotency key
          refund_key = "refund_#{request_id}"

          case LedgerIntegration.refund_credits(workspace_id, refund_key, credit_amount,
                 reason: "Post-charge operation failure",
                 original_request_id: request_id
               ) do
            {:ok, _refund} ->
              # Refund successful
              :telemetry.execute(
                [:billing, :credits, :refund_success],
                %{amount: credit_amount},
                %{workspace_id: workspace_id, request_id: request_id}
              )

              Logger.info("Credits refunded after post-charge failure",
                workspace_id: workspace_id,
                request_id: request_id,
                amount: credit_amount
              )

            {:error, refund_error} ->
              # Refund failed - critical billing error
              :telemetry.execute(
                [:billing, :credits, :refund_failure],
                %{amount: credit_amount},
                %{
                  workspace_id: workspace_id,
                  request_id: request_id,
                  error: inspect(refund_error)
                }
              )

              Logger.error("CRITICAL: Failed to refund credits after post-charge failure",
                workspace_id: workspace_id,
                request_id: request_id,
                amount: credit_amount,
                refund_error: inspect(refund_error)
              )
          end

          # Return original error
          error
      end
    rescue
      exception ->
        # Unexpected error after charging - MUST refund
        Logger.error("Exception after credit charge, initiating refund",
          workspace_id: workspace_id,
          request_id: request_id,
          amount: credit_amount,
          exception: inspect(exception),
          stacktrace: __STACKTRACE__
        )

        # Emit telemetry for refund attempt
        :telemetry.execute(
          [:billing, :credits, :refund_attempt],
          %{amount: credit_amount},
          %{workspace_id: workspace_id, request_id: request_id, reason: "post_charge_exception"}
        )

        # Attempt refund with unique idempotency key
        refund_key = "refund_#{request_id}"

        case LedgerIntegration.refund_credits(workspace_id, refund_key, credit_amount,
               reason: "Post-charge exception: #{inspect(exception)}",
               original_request_id: request_id
             ) do
          {:ok, _refund} ->
            # Refund successful
            :telemetry.execute(
              [:billing, :credits, :refund_success],
              %{amount: credit_amount},
              %{workspace_id: workspace_id, request_id: request_id}
            )

            Logger.info("Credits refunded after post-charge exception",
              workspace_id: workspace_id,
              request_id: request_id,
              amount: credit_amount
            )

          {:error, refund_error} ->
            # Refund failed - critical billing error
            :telemetry.execute(
              [:billing, :credits, :refund_failure],
              %{amount: credit_amount},
              %{workspace_id: workspace_id, request_id: request_id, error: inspect(refund_error)}
            )

            Logger.error("CRITICAL: Failed to refund credits after post-charge exception",
              workspace_id: workspace_id,
              request_id: request_id,
              amount: credit_amount,
              refund_error: inspect(refund_error)
            )
        end

        # Re-raise the exception
        reraise exception, __STACKTRACE__
    end
  end

  # Helper function to perform JWT analysis after credit check
  defp perform_jwt_analysis_with_credits(conn, params, request_id, workspace_id, wait, timeout_ms) do
    # ValidityGate: Check content validity BEFORE credit consumption
    case validate_content_before_analysis(params) do
      :ok ->
        # Content is valid, now charge the credit
        try do
          # Use request_id directly - consume_credits! expects it as second parameter
          LedgerIntegration.consume_credits!(workspace_id, request_id)

          # Credit charged successfully, execute with refund guarantee
          execute_with_refund_guarantee(workspace_id, request_id, 1, fn ->
            # Proceed with analysis using shared function
            case perform_single_analysis(conn, params, wait, timeout_ms) do
              {:ok, analysis} ->
                {:ok, {conn, analysis}}

              {:error, reason} ->
                {:error, reason}
            end
          end)
          |> case do
            {:ok, {conn, analysis}} ->
              status_code = if analysis.status == "completed", do: :ok, else: :accepted

              conn
              |> put_status(status_code)
              |> render(:canonical, analysis: analysis, conn: conn)

            {:error, reason} ->
              # Error already logged and refunded by wrapper
              {:error, reason}
          end
        rescue
          Sparkline.Billing.InsufficientCreditsError ->
            # Credit charging failed - return 402
            conn
            |> put_status(:payment_required)
            |> JsonUtils.safe_json(%{
              error: %{
                code: "insufficient_credits",
                message: "No credits available. Please purchase credits.",
                upgrade_url: "/billing"
              }
            })
        end

      {:error, :needs_context, result} ->
        # Content needs more context - return 200 with guidance, no credits consumed
        Logger.info("ValidityGate: Content needs more context",
          confidence: result.confidence,
          reason: result.reason
        )

        conn
        |> put_status(:ok)
        |> JsonUtils.safe_json(%{
          status: "needs_clarification",
          message: result.reason || "Content needs more detail for comprehensive analysis",
          suggestion: "Please provide more context, details, or a longer description",
          confidence: result.confidence
        })

      {:error, :invalid_nonsense, error_details} ->
        # Invalid/nonsense content - return 422, no credits consumed
        Logger.info("ValidityGate: Invalid content rejected",
          failure_code: error_details.failure_code,
          confidence: error_details.confidence,
          reason: error_details.reason
        )

        conn
        |> put_status(:unprocessable_entity)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "invalid_input",
            message: error_details.reason || "Input appears to be nonsensical or gibberish",
            suggestion: "Please provide meaningful content for analysis",
            failure_code: error_details.failure_code
          }
        })

      {:error, :invalid_input, reason} ->
        # Structural validation failed - return 400
        Logger.info("ValidityGate: Input validation failed", reason: reason)

        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "invalid_input",
            message: "Input validation failed",
            details: inspect(reason)
          }
        })
    end
  end

  # Helper function to perform dual JWT analysis with 2 credit deduction
  defp perform_dual_jwt_analysis_with_credits(
         conn,
         params,
         request_id,
         workspace_id,
         wait,
         timeout_ms
       ) do
    # Validate both post_a and post_b content BEFORE credit consumption
    case validate_dual_content_before_analysis(params) do
      :ok ->
        # Both posts are valid, now charge 2 credits
        try do
          # Use request_id directly - consume_credits! expects it as second parameter
          LedgerIntegration.consume_credits!(workspace_id, request_id, amount: 2)

          # Credits charged successfully, execute with refund guarantee
          execute_with_refund_guarantee(workspace_id, request_id, 2, fn ->
            # Proceed with dual analysis
            case perform_dual_analysis(conn, params, wait, timeout_ms, workspace_id, request_id) do
              {:ok, dual_result} ->
                {:ok, {conn, dual_result}}

              {:error, reason} ->
                {:error, reason}
            end
          end)
          |> case do
            {:ok, {conn, dual_result}} ->
              status_code =
                if dual_result.post_a.data.status == "completed" and
                     dual_result.post_b.data.status == "completed" do
                  :ok
                else
                  :accepted
                end

              conn
              |> put_status(status_code)
              |> JsonUtils.safe_json(dual_result)

            {:error, reason} ->
              # Error already logged and refunded by wrapper
              {:error, reason}
          end
        rescue
          Sparkline.Billing.InsufficientCreditsError ->
            # Credit charging failed - return 402
            conn
            |> put_status(:payment_required)
            |> JsonUtils.safe_json(%{
              error: %{
                code: "insufficient_credits",
                message:
                  "Insufficient credits for dual analysis. Need 2 credits, please purchase more.",
                upgrade_url: "/billing"
              }
            })
        end

      {:error, :needs_context_a, result} ->
        # Post A needs more context - return 200 with guidance, no credits consumed
        Logger.info("ValidityGate: Post A needs more context", reason: result.reason)

        conn
        |> put_status(:ok)
        |> JsonUtils.safe_json(%{
          status: "needs_clarification",
          post: "post_a",
          message: result.reason || "Post A needs more detail for comprehensive analysis",
          suggestion: "Please provide more context, details, or a longer description for post_a"
        })

      {:error, :needs_context_b, result} ->
        # Post B needs more context - return 200 with guidance, no credits consumed
        Logger.info("ValidityGate: Post B needs more context", reason: result.reason)

        conn
        |> put_status(:ok)
        |> JsonUtils.safe_json(%{
          status: "needs_clarification",
          post: "post_b",
          message: result.reason || "Post B needs more detail for comprehensive analysis",
          suggestion: "Please provide more context, details, or a longer description for post_b"
        })

      {:error, :invalid_nonsense_a, error_details} ->
        # Post A invalid/nonsense content - return 422, no credits consumed
        Logger.info("ValidityGate: Post A invalid content rejected", reason: error_details.reason)

        conn
        |> put_status(:unprocessable_entity)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "invalid_input",
            post: "post_a",
            message: error_details.reason || "Post A appears to be nonsensical or gibberish",
            suggestion: "Please provide meaningful content for post_a analysis"
          }
        })

      {:error, :invalid_nonsense_b, error_details} ->
        # Post B invalid/nonsense content - return 422, no credits consumed
        Logger.info("ValidityGate: Post B invalid content rejected", reason: error_details.reason)

        conn
        |> put_status(:unprocessable_entity)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "invalid_input",
            post: "post_b",
            message: error_details.reason || "Post B appears to be nonsensical or gibberish",
            suggestion: "Please provide meaningful content for post_b analysis"
          }
        })

      {:error, :invalid_input, reason} ->
        # Structural validation failed - return 400
        Logger.info("ValidityGate: Dual input validation failed", reason: reason)

        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "invalid_input",
            message: "Dual input validation failed",
            details: inspect(reason)
          }
        })
    end
  end

  # ValidityGate integration - validates content before credit consumption
  defp validate_content_before_analysis(params) do
    # Create Input struct from params for validation
    input = Input.from_params(params)

    # Perform structural validation first
    with {:ok, validated_input} <- Input.validate(input),
         # Then check content validity using three-tier gate
         validity_result <- ValidityGateIntegration.check_content_validity(validated_input) do
      case validity_result do
        :ok ->
          # Content ready for full analysis
          :ok

        {:needs_context, result} ->
          # Content needs more context - return structured error
          {:error, :needs_context, result}

        {:error, {:invalid_content, error_details}} ->
          # Invalid/nonsense content - return structured error
          {:error, :invalid_nonsense, error_details}
      end
    else
      {:error, reason} ->
        # Input validation failed (structural issues)
        {:error, :invalid_input, reason}
    end
  end

  defp wait_for_completion(analysis, timeout_ms) do
    deadline = System.monotonic_time(:millisecond) + timeout_ms
    wait_loop(analysis.id, deadline)
  end

  defp wait_loop(analysis_id, deadline) do
    now = System.monotonic_time(:millisecond)

    if now >= deadline do
      # Timeout - return current state
      {:ok, Analysis.get_analysis(analysis_id)}
    else
      case Analysis.get_analysis(analysis_id) do
        %{status: "completed"} = analysis ->
          {:ok, analysis}

        %{status: "failed"} = analysis ->
          {:ok, analysis}

        _analysis ->
          # Still processing - wait a bit and retry using non-blocking receive
          receive do
          after
            100 -> wait_loop(analysis_id, deadline)
          end
      end
    end
  end

  # Validate dual content (post_a and post_b) before credit consumption
  defp validate_dual_content_before_analysis(params) do
    # Validate post_a
    post_a_params = Map.get(params, "post_a", %{})
    input_a = Input.from_params(post_a_params)

    # Validate post_b
    post_b_params = Map.get(params, "post_b", %{})
    input_b = Input.from_params(post_b_params)

    # Structural validation first
    with {:ok, _validated_input_a} <- Input.validate(input_a),
         {:ok, _validated_input_b} <- Input.validate(input_b) do
      # Then check content validity for both posts
      validity_a = ValidityGateIntegration.check_content_validity(input_a)
      validity_b = ValidityGateIntegration.check_content_validity(input_b)

      case {validity_a, validity_b} do
        {:ok, :ok} ->
          :ok

        {{:needs_context, result}, _} ->
          {:error, :needs_context_a, result}

        {_, {:needs_context, result}} ->
          {:error, :needs_context_b, result}

        {{:error, {:invalid_content, error_details}}, _} ->
          {:error, :invalid_nonsense_a, error_details}

        {_, {:error, {:invalid_content, error_details}}} ->
          {:error, :invalid_nonsense_b, error_details}

        _ ->
          {:error, :invalid_input, "Both posts failed validation"}
      end
    else
      {:error, reason} ->
        {:error, :invalid_input, reason}
    end
  end

  # Perform dual analysis using shared analysis function
  defp perform_dual_analysis(conn, params, wait, timeout_ms, workspace_id, request_id) do
    # Extract post_a and post_b params
    post_a_params = Map.get(params, "post_a", %{})
    post_b_params = Map.get(params, "post_b", %{})

    # FIX: Ensure params are properly flattened for single analysis compatibility
    # The single analysis expects flat params with direct access to image_url
    flattened_post_a = ensure_flat_params_for_analysis(post_a_params)
    flattened_post_b = ensure_flat_params_for_analysis(post_b_params)

    # Perform both analyses with flattened params
    with {:ok, analysis_a} <- perform_single_analysis(conn, flattened_post_a, wait, timeout_ms),
         {:ok, analysis_b} <- perform_single_analysis(conn, flattened_post_b, wait, timeout_ms) do
      # Generate comparison using the dual comparison engine
      comparison = DualComparisonEngine.compare(analysis_a, analysis_b)

      # Calculate total processing time deterministically
      # Ensure we get integer values, not nil
      processing_time_a =
        case Map.get(analysis_a, :processing_time_ms) do
          nil -> 0
          t when is_integer(t) -> t
          _ -> 0
        end

      processing_time_b =
        case Map.get(analysis_b, :processing_time_ms) do
          nil -> 0
          t when is_integer(t) -> t
          _ -> 0
        end

      total_processing_time_ms = processing_time_a + processing_time_b

      # Build final dual result with exact required schema
      dual_result = %{
        post_a: format_analysis_for_dual_response(analysis_a),
        post_b: format_analysis_for_dual_response(analysis_b),
        comparison: serialize_comparison(comparison),
        meta: %{
          credits_consumed: 2,
          input_type: "dual_comparison",
          analysis_type: "core",
          # Guaranteed integer
          processing_time_ms: total_processing_time_ms,
          timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
          version: "vNext",
          engine_version: "1.6.1",
          request_id: request_id,
          dual_features: [
            "stratified_counterfactuals",
            "extensions_parity",
            "canonical_pipeline",
            "contract_compliant"
          ]
        }
      }

      # Persist the comparison for history tracking
      case Analysis.create_dual_comparison(
             dual_result,
             workspace_id,
             analysis_a,
             analysis_b,
             request_id
           ) do
        {:ok, _dual_comparison} ->
          # Comparison saved successfully
          {:ok, dual_result}

        {:error, changeset} ->
          # Log the persistence error but don't fail the request
          # The user still gets their comparison result
          Logger.warning("Failed to persist dual comparison",
            changeset_errors: changeset.errors,
            request_id: request_id,
            workspace_id: workspace_id
          )

          {:ok, dual_result}
      end
    else
      error -> error
    end
  end

  # Format single analysis for dual response (keep full structure)
  # FIXED: Use canonical JSON pipeline to ensure parity with single analysis
  defp format_analysis_for_dual_response(analysis) do
    # Use the canonical JSON pipeline from AnalysisJSON to ensure
    # stratified counterfactuals and all extensions are included
    canonical_result = SparklineWeb.Api.V1.AnalysisJSON.canonical(%{analysis: analysis})

    # Apply contract fixer to ensure proper counterfactuals placement
    fixed_result = CounterfactualContractFixer.fix_counterfactuals_contract(canonical_result)

    # Extract key fields from analysis for dual response wrapper
    status =
      if is_atom(analysis.status), do: Atom.to_string(analysis.status), else: analysis.status

    %{
      data: %{
        id: analysis.id,
        status: status,
        result: fixed_result,
        confidence_score: analysis.confidence_score,
        created_at: serialize_value(analysis.inserted_at),
        updated_at: serialize_value(analysis.updated_at)
      }
    }
  end

  # Convert comparison map from atom keys to string keys for JSON encoding
  defp serialize_comparison(comparison) when is_map(comparison) do
    comparison
    |> Enum.map(fn {key, value} ->
      {Atom.to_string(key), serialize_value(value)}
    end)
    |> Map.new()
  end

  defp serialize_value(value) when is_map(value) and not is_struct(value) do
    value
    |> Enum.map(fn {k, v} ->
      key = if is_atom(k), do: Atom.to_string(k), else: k
      {key, serialize_value(v)}
    end)
    |> Map.new()
  end

  defp serialize_value(value) when is_list(value) do
    Enum.map(value, &serialize_value/1)
  end

  # Handle DateTime structs
  defp serialize_value(%DateTime{} = value) do
    DateTime.to_iso8601(value)
  end

  # Handle NaiveDateTime structs
  defp serialize_value(%NaiveDateTime{} = value) do
    NaiveDateTime.to_iso8601(value)
  end

  # Handle Date structs
  defp serialize_value(%Date{} = value) do
    Date.to_iso8601(value)
  end

  # Handle Time structs
  defp serialize_value(%Time{} = value) do
    Time.to_iso8601(value)
  end

  # Handle tuples (like microsecond tuples from DateTime/Time)
  defp serialize_value({microseconds, precision})
       when is_integer(microseconds) and is_integer(precision) do
    # This is a microsecond tuple from DateTime/Time - just return 0
    # These shouldn't be in our JSON responses anyway
    0
  end

  defp serialize_value(value) when is_tuple(value) do
    # Other tuples - try to convert to list
    try do
      Tuple.to_list(value) |> Enum.map(&serialize_value/1)
    rescue
      _ -> nil
    end
  end

  # Catch-all for primitive values
  defp serialize_value(value), do: value

  operation(:dual_history,
    summary: "Dual comparison history with JWT authentication",
    description: """
    Get paginated history of dual post comparisons for the authenticated workspace.

    **Authentication**: Requires JWT Bearer token
    **Pagination**: Returns last 15 comparisons (configurable via limit parameter)
    **Ordering**: Most recent comparisons first (DESC by created_at)
    **Scope**: Workspace-scoped - only returns comparisons for the authenticated workspace

    Each comparison record includes summary data optimized for history display:
    - Winner determination and confidence level
    - Brief content previews (truncated to 120 chars)
    - Key metrics comparison (viral scores, engagement rates)
    - Timestamp and metadata for tracking
    """,
    parameters: [
      %OpenApiSpex.Parameter{
        name: "X-Workspace-ID",
        in: :header,
        description: "Optional. If omitted, the API uses the user's default/first workspace.",
        required: false,
        schema: %OpenApiSpex.Schema{type: :string, format: :uuid}
      },
      %OpenApiSpex.Parameter{
        name: "limit",
        in: :query,
        description: "Maximum number of comparisons to return (1-50, default: 15)",
        required: false,
        schema: %OpenApiSpex.Schema{type: :integer, minimum: 1, maximum: 50, default: 15}
      }
    ],
    responses: %{
      200 =>
        {"Comparison history retrieved", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/DualHistoryResponse"}},
      401 =>
        {"Authentication required", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/DualAnalysisErrorResponse"}},
      403 =>
        {"Workspace access denied", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/DualAnalysisErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Dual Analysis"]
  )

  @doc """
  GET /api/v1/analyze_jwt_dual/history
  Get history of dual comparisons for the workspace.

  Authentication: Authorization: Bearer <JWT>
  Optional Header: X-Workspace-ID: <uuid>

  Returns the last 15 dual comparisons (or specified limit) performed by the workspace,
  ordered by most recent first. Each comparison includes:
  - comparison_id: Unique ID for the comparison
  - post_a_id: Analysis ID for post A
  - post_b_id: Analysis ID for post B
  - winner: "post_a" | "post_b" | "tie" | "inconclusive"
  - confidence: Confidence level of the comparison
  - primary_driver_metric: Main differentiating metric
  - created_at: When the comparison was performed
  - comparison_result: Full comparison details
  """
  def dual_history(conn, params) do
    user = Sparkline.Auth.Guardian.Plug.current_resource(conn)

    # Ensure user is authenticated
    if user == nil do
      conn
      |> put_status(:unauthorized)
      |> JsonUtils.safe_json(%{
        error: %{code: "unauthorized", message: "Authentication required"}
      })
    else
      with {:ok, workspace_id} <- get_workspace_id_from_header(conn, user),
           {:ok, _workspace} <- get_workspace_with_access(user, workspace_id) do
        # Get pagination params (match documentation format)
        page =
          params
          |> Map.get("page", "1")
          |> String.to_integer()
          |> max(1)

        limit =
          params
          |> Map.get("limit", "20")
          |> String.to_integer()
          |> min(100)
          |> max(1)

        # Fetch dual comparison history
        comparisons = Analysis.get_dual_comparison_history(workspace_id, limit)

        # Format response to match LOVABLE_DUAL_ANALYSIS_INTEGRATION.md
        response = %{
          analyses: format_dual_history(comparisons),
          pagination: %{
            page: page,
            limit: limit,
            total: length(comparisons),
            total_pages: max(1, div(length(comparisons) + limit - 1, limit))
          }
        }

        conn
        |> put_status(:ok)
        |> JsonUtils.safe_json(response)
      else
        {:error, :bad_request, message} ->
          conn
          |> put_status(:bad_request)
          |> JsonUtils.safe_json(%{error: %{code: "bad_request", message: message}})

        {:error, :not_found, message} ->
          conn
          |> put_status(:not_found)
          |> JsonUtils.safe_json(%{error: %{code: "not_found", message: message}})

        {:error, :forbidden, message} ->
          conn
          |> put_status(:forbidden)
          |> JsonUtils.safe_json(%{error: %{code: "forbidden", message: message}})
      end
    end
  end

  # Helper function to ensure params are flat for single analysis compatibility
  # The perform_single_analysis expects flat params with direct field access
  # But dual endpoint may receive nested structures from clients
  defp ensure_flat_params_for_analysis(params) do
    # Debug logging for parameter structure investigation
    if params["image_url"] || get_in(params, ["data", "image_url"]) do
      Logger.info("DUAL VISION DEBUG: Parameter flattening",
        has_top_level_image: Map.has_key?(params, "image_url"),
        has_nested_image: get_in(params, ["data", "image_url"]) != nil,
        param_keys: Map.keys(params) |> Enum.take(10)
      )
    end

    # VISION PARITY FIX: Properly flatten params from dual endpoint structure
    # The dual endpoint passes post_a/post_b params directly from the nested structure
    # We need to ensure ALL fields are available at the top level for normalize_params
    cond do
      # Already flat (has key vision-related fields at top level)
      Map.has_key?(params, "content") || Map.has_key?(params, "image_url") ||
          Map.has_key?(params, "caption") ->
        Logger.debug("DUAL VISION DEBUG: Params already flat")
        params

      # Nested under "data" key (some client formats)
      Map.has_key?(params, "data") and is_map(params["data"]) ->
        Logger.debug("DUAL VISION DEBUG: Found nested data, extracting",
          nested_keys: Map.keys(params["data"]) |> Enum.take(10)
        )

        params["data"]

      # Default case: params are the actual post data already
      # This happens when perform_dual_analysis passes post_a/post_b directly
      true ->
        Logger.debug("DUAL VISION DEBUG: Using params as-is (likely already post data)",
          param_keys: Map.keys(params) |> Enum.take(10),
          has_image_url: Map.has_key?(params, "image_url"),
          has_content: Map.has_key?(params, "content")
        )

        params
    end
  end

  # Format dual comparison history for response
  defp format_dual_history(comparisons) do
    Enum.map(comparisons, fn comparison ->
      %{
        id: comparison.id,
        status: "completed",
        created_at: comparison.inserted_at |> DateTime.to_iso8601(),
        comparison: comparison.comparison_data,
        post_a: extract_post_data(comparison.analysis_a),
        post_b: extract_post_data(comparison.analysis_b)
      }
    end)
  end

  # Extract post content, platform, and image_url from analysis
  defp extract_post_data(analysis) do
    if analysis do
      %{
        content: analysis.input_content || "",
        platform: get_in(analysis.input_metadata, ["platform"]) || "unknown",
        image_url: get_in(analysis.input_metadata, ["image_url"])
      }
    else
      # Fallback if analysis is not loaded
      %{
        content: "",
        platform: "unknown",
        image_url: nil
      }
    end
  end
end
