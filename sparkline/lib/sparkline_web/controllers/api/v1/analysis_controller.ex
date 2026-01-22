defmodule SparklineWeb.Api.V1.AnalysisController do
  @moduledoc """
  API controller for content analysis endpoints.
  """

  use SparklineWeb, :controller
  use OpenApiSpex.ControllerSpecs
  alias SparklineWeb.JsonUtils

  alias Sparkline.Analysis
  alias Sparkline.Analysis.{Input, ValidityGateIntegration}
  alias Sparkline.Billing.LedgerIntegration

  require Logger

  # Schema aliases removed - using OpenApiSpex.Reference for proper component references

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
    case Map.get(params, "timeout_ms") do
      # Default 5 seconds
      nil ->
        5000

      value when is_binary(value) ->
        # Max 30 seconds
        String.to_integer(value) |> min(30000)

      value when is_integer(value) ->
        min(value, 30000)
    end
  end

  # Synchronous analysis with wait
  defp create_and_wait(conn, params, timeout_ms) do
    workspace_id = conn.assigns.current_workspace_id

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
      |> Map.put("api_key_id", conn.assigns.current_api_key.id)
      |> store_interpret_flag(interpret)

    with {:ok, analysis} <- Analysis.create_analysis(analysis_params),
         {:ok, completed} <- wait_for_completion(analysis, timeout_ms) do
      # FINGERPRINT FIX: Ensure synchronous path also includes deployment fingerprint
      # Add deployment fingerprint fields to the existing meta if completed
      if completed.status == "completed" && completed.result_data do
        # Add deployment fingerprint to existing result_data meta
        updated_result_data = add_deployment_fingerprint_to_meta(completed.result_data)
        updated_analysis = %{completed | result_data: updated_result_data}

        conn
        |> put_status(:ok)
        |> render(:canonical, analysis: updated_analysis, conn: conn)
      else
        # For non-completed or analyses without result_data, use as-is
        status_code = if completed.status == "completed", do: :ok, else: :accepted

        conn
        |> put_status(status_code)
        |> render(:canonical, analysis: completed, conn: conn)
      end
    end
  end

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

  # Helper function to perform JWT analysis after credit check
  defp perform_jwt_analysis_with_credits(conn, params, request_id, workspace_id, wait, timeout_ms) do
    # ValidityGate: Check content validity BEFORE credit consumption
    case validate_content_before_analysis(params) do
      :ok ->
        # Content is valid, now charge the credit
        try do
          LedgerIntegration.consume_credits!(workspace_id, request_id)

          # Credit charged successfully, proceed with analysis
          if wait do
            # Synchronous mode - wait for completion and return canonical
            create_and_wait(conn, params, timeout_ms)
          else
            # Async mode - return canonical skeleton immediately
            workspace_id = conn.assigns.current_workspace_id
            api_key = conn.assigns.current_api_key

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

            with {:ok, analysis} <- Analysis.create_analysis(analysis_params) do
              conn
              |> put_status(:accepted)
              |> render(:canonical, analysis: analysis)
            end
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
end
