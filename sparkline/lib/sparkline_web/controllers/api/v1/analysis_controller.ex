defmodule SparklineWeb.Api.V1.AnalysisController do
  @moduledoc """
  API controller for content analysis endpoints.
  """

  use SparklineWeb, :controller
  use OpenApiSpex.ControllerSpecs
  alias SparklineWeb.JsonUtils

  alias Sparkline.Analysis
  alias Sparkline.Analysis.Input
  alias Sparkline.Analysis.ValidityGateIntegration
  alias Sparkline.Billing.LedgerIntegration

  require Logger

  # Schema aliases removed - using OpenApiSpex.Reference for proper component references

  action_fallback SparklineWeb.FallbackController

  # NOTE: Credit charging moved to after-preflight validation for consistency
  # with SparklineAnalyzeController credit charging policy

  operation(:create,
    summary: "Create content analysis",
    description: "Analyze text, image, or combined content with AI-powered insights",
    request_body:
      {"Analysis request", "application/json",
       %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisCreateRequest"}},
    responses: %{
      202 =>
        {"Analysis started", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisResponse"}},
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
    summary: "Create content analysis (JWT-based - Synchronous)",
    description:
      "Synchronously analyze text, image, or combined content with AI-powered insights using JWT authentication. Returns immediate results with full CORE analysis (~8 seconds). Frontend-friendly alternative that doesn't require API key handling.",
    request_body:
      {"Analysis request", "application/json",
       %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisCreateRequest"}},
    parameters: [
      workspace_id: [
        in: :header,
        name: "X-Workspace-ID",
        type: :string,
        description: "Workspace UUID where analysis will be performed",
        required: true
      ],
      interpret: [
        in: :query,
        name: "interpret",
        type: :boolean,
        description: """
        Enable LLM-based interpretation of analysis results.

        When true, the response will include natural language explanations
        generated by Anthropic Claude. This adds 2-5 seconds to processing time
        but provides more human-readable insights.

        Default: false (uses template-based interpretation for speed)
        """,
        required: false
      ]
    ],
    responses: %{
      200 =>
        {"Analysis completed with full results", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AnalysisResponse"}},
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
      409 =>
        {"No API key found for workspace", "application/json",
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
  JWT-based SYNCHRONOUS analysis endpoint for frontend integration with CORE engine.

  Returns 200 OK with immediate full analysis results (~8 seconds processing time).

  Authentication: Authorization: Bearer <JWT>
  Required Header: X-Workspace-ID: <uuid>

  Query Parameters:
  - interpret (boolean): Enable LLM-based interpretation (default: false)

  Behavior:
  1. Authenticate user via JWT
  2. Resolve workspace using X-Workspace-ID header
  3. Enforce membership: user must be a member of the workspace
  4. Execute CORE analysis synchronously (same as /api/sparkline/v1/analyze)
  5. Apply same billing/quota logic
  6. Return same response as CORE endpoint with full feature parity
  """
  def create_jwt(conn, params) do
    user = Sparkline.Auth.Guardian.Plug.current_resource(conn)

    with {:ok, workspace_id} <- get_workspace_id_from_header(conn),
         {:ok, _workspace} <- get_workspace_with_access(user, workspace_id),
         {:ok, _api_key} <- get_or_create_workspace_api_key(workspace_id) do
      # Set workspace_id in conn.assigns for compatibility with CORE logic
      conn = assign(conn, :current_workspace_id, workspace_id)

      # Generate request ID for tracking
      request_id = Ecto.UUID.generate()

      # Extract interpret parameter (same as CORE endpoint)
      interpret = params["interpret"] == "true" || params["interpret"] == true

      # Check credits before processing (same as CORE)
      case LedgerIntegration.check_quota(workspace_id, "analysis", 1) do
        {:ok, :within_quota, _} ->
          # Delegate to CORE analysis logic
          perform_jwt_core_analysis(conn, params, request_id, workspace_id, interpret)

        {:error, :quota_exceeded, _} ->
          conn
          |> put_status(:payment_required)
          |> JsonUtils.safe_json(%{
            error: %{
              code: "insufficient_credits",
              message: "No credits available. Please purchase credits.",
              upgrade_url: "/billing"
            }
          })
          |> halt()
      end
    end
  end

  # New private function that delegates to CORE analysis logic
  defp perform_jwt_core_analysis(conn, params, request_id, workspace_id, interpret) do
    alias Sparkline.Auth.TechnicalRejectRateLimiter

    # Create input from params (same as CORE endpoint)
    input =
      Input.from_params(params)
      |> Map.put(:request_id, request_id)
      # Normalize platform (threads → facebook) for consistent analysis
      |> normalize_input_platform()

    # Run the same analysis pipeline as CORE endpoint with three-tier validation
    with {:ok, validated_input} <- Input.validate(input),
         validity_result <- ValidityGateIntegration.check_content_validity(validated_input),
         :ok <- handle_validity_result(validity_result, conn, request_id),
         {:ok, enriched_input} <- process_image_if_present(validated_input, workspace_id),
         :ok <- charge_credit_after_preflight(workspace_id, request_id),
         analysis <- build_analysis_from_input(enriched_input),
         {:ok, result} <- execute_analysis(analysis, enriched_input) do
      # Format response with interpret flag (same as CORE)
      response = format_response(result, enriched_input, interpret)

      # Save to history if workspace context exists
      save_analysis_to_history(conn, enriched_input, result, response)

      conn
      |> put_status(:ok)
      |> JsonUtils.safe_json(response)
    else
      {:error, {:needs_context_response, response_conn}} ->
        # Return the pre-built needs context response
        response_conn

      {:error, {:invalid_content, error_details}} ->
        ValidityGateIntegration.build_invalid_content_response(conn, error_details, request_id)

      {:error, {:technical_rejection, reason}} ->
        handle_technical_rejection(conn, workspace_id, reason, input)

      {:error, :insufficient_credits} ->
        conn
        |> put_status(:payment_required)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "insufficient_credits",
            message: "No credits available. Please purchase credits.",
            upgrade_url: "/billing"
          }
        })
        |> halt()

      {:error, error_code} ->
        # Handle other errors with appropriate response
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: to_string(error_code),
            message: "Analysis failed",
            details: "Please check your input and try again"
          }
        })
    end
  end

  # Helper functions needed for CORE analysis (copied from SparklineAnalyzeController)
  # These ensure feature parity between JWT and API key endpoints

  # Handles the three-tier validity gate result
  defp handle_validity_result(:ok, _conn, _request_id) do
    # Content ready for full analysis - continue pipeline
    :ok
  end

  defp handle_validity_result({:needs_context, result}, conn, request_id) do
    # Content needs more context - return guidance without analysis
    response_conn = ValidityGateIntegration.build_needs_context_response(conn, result, request_id)
    {:error, {:needs_context_response, response_conn}}
  end

  defp handle_validity_result({:error, {:invalid_content, error_details}}, _conn, _request_id) do
    # Invalid content - will be handled in the with statement's else clause
    {:error, {:invalid_content, error_details}}
  end

  defp process_image_if_present(%Input{} = input, _workspace_id) do
    if Input.requires_vision?(input) do
      case process_image_input(input) do
        {:error, reason} = error ->
          if is_technical_rejection_error(reason) do
            {:error, {:technical_rejection, reason}}
          else
            error
          end

        other ->
          other
      end
    else
      {:ok, input}
    end
  end

  defp process_image_input(%Input{} = input) do
    case Input.get_image_source(input) do
      {:url, url} ->
        ingest_and_analyze_image(input, url)

      {:base64, base64} ->
        data_uri = "data:image/png;base64,#{base64}"
        process_base64_image(input, data_uri)

      nil ->
        {:error, :no_image_provided}
    end
  end

  defp ingest_and_analyze_image(input, url) do
    Logger.info("Processing image for request #{input.request_id}")

    case Sparkline.Image.CloudinaryGateway.transform_url(url, request_id: input.request_id) do
      {:ok, cloudinary_url} ->
        case Sparkline.Image.Ingestor.ingest(cloudinary_url, request_id: input.request_id) do
          {:ok, image_bytes} -> analyze_vision(input, image_bytes)
          {:error, reason} -> {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp process_base64_image(input, data_uri) do
    Logger.info("Processing base64 image for request #{input.request_id}")

    case Sparkline.Image.Ingestor.ingest(data_uri, request_id: input.request_id) do
      {:ok, image_bytes} -> analyze_vision(input, image_bytes)
      {:error, reason} -> {:error, reason}
    end
  end

  defp analyze_vision(input, image_bytes) do
    vision_opts = [
      base_epistemic_confidence: 0.75,
      platform: input.platform,
      include_ocr: true
    ]

    # Track vision analysis duration
    vision_start_time = System.monotonic_time()

    case Sparkline.Vision.Analyzer.analyze(image_bytes, vision_opts) do
      {:ok, vision_result} ->
        # Calculate duration in milliseconds
        vision_duration_ms =
          System.convert_time_unit(
            System.monotonic_time() - vision_start_time,
            :native,
            :millisecond
          )

        enriched_input = %{
          input
          | input_metadata:
              Map.merge(input.input_metadata, %{
                "vision_results" => vision_result,
                "vision_status" => "success",
                "vision_analyzed" => true,
                "vision_duration_ms" => vision_duration_ms
              })
        }

        {:ok, enriched_input}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp charge_credit_after_preflight(workspace_id, request_id) do
    try do
      Sparkline.Billing.LedgerIntegration.consume_credits!(workspace_id, request_id)
      :ok
    rescue
      Sparkline.Billing.InsufficientCreditsException -> {:error, :insufficient_credits}
    end
  end

  defp build_analysis_from_input(%Input{} = input) do
    content =
      case {input.content, input.input_type} do
        {nil, :image} -> "[Image-only content]"
        {"", :image} -> "[Image-only content]"
        {c, _} -> c || ""
      end

    %Sparkline.Analysis.Analysis{
      input_content: content,
      input_type: to_string(input.input_type),
      analysis_type: "core",
      input_metadata: Map.put(input.input_metadata, "has_image", input.has_image),
      workspace_id: nil
    }
  end

  defp execute_analysis(analysis, input) do
    start_time = System.monotonic_time(:millisecond)

    analysis_with_vision = maybe_inject_vision_results(analysis, input)
    result = Sparkline.Analysis.Analyzer.analyze_core(analysis_with_vision)

    case result do
      {:ok, analysis_result} ->
        processing_time = System.monotonic_time(:millisecond) - start_time

        enriched_result =
          analysis_result
          |> Map.put(:processing_time_ms, processing_time)
          |> Map.put(:input_type, input.input_type)
          |> Map.put(:had_vision, input.input_metadata["vision_status"] == "success")

        {:ok, enriched_result}

      error ->
        error
    end
  end

  defp maybe_inject_vision_results(analysis, input) do
    case input.input_metadata["vision_results"] do
      %{} = vision_results ->
        vision_traits = extract_vision_traits(vision_results)

        updated_metadata =
          analysis.input_metadata
          |> Map.put("vision_traits", vision_traits)
          |> Map.put("has_vision", true)

        %{analysis | input_metadata: updated_metadata}

      _ ->
        analysis
    end
  end

  defp extract_vision_traits(vision_results) do
    # Extract final confidence from confidence object or use raw value
    confidence_value =
      case Map.get(vision_results, :confidence, 0.5) do
        %{final: final} when is_number(final) -> final
        conf when is_number(conf) -> conf
        _ -> 0.5
      end

    %{
      "visual_elements" => Map.get(vision_results, :visual_elements, []),
      "detected_text" => Map.get(vision_results, :detected_text, ""),
      "confidence" => confidence_value,
      "algorithmic_signals" => Map.get(vision_results, :algorithmic_analysis, %{})
    }
  end

  # Format response - delegates to shared response formatter
  defp format_response(analysis_result, input, interpret) do
    # Use the shared response formatter for feature parity
    alias Sparkline.Analysis.ResponseFormatter
    ResponseFormatter.format_response(analysis_result, input, interpret)
  end


  defp handle_technical_rejection(conn, workspace_id, reason, input) do
    alias Sparkline.Auth.TechnicalRejectRateLimiter

    TechnicalRejectRateLimiter.record_rejection(workspace_id)

    case TechnicalRejectRateLimiter.check(workspace_id) do
      {:error, :rate_limited} ->
        conn
        |> put_status(429)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "too_many_technical_rejects",
            message: "Too many failed attempts"
          }
        })
        |> halt()

      :ok ->
        conn
        |> put_status(:ok)
        |> JsonUtils.safe_json(%{
          meta: %{
            engine_version: "1.3.0",
            request_id: input.request_id
          },
          analysis: %{
            decision: "cannot_analyze",
            reason: to_string(reason)
          }
        })
    end
  end

  defp save_analysis_to_history(_conn, _input, _result, _response) do
    # Optional: save to history
    :ok
  end

  defp is_technical_rejection_error(reason) do
    reason in [
      :image_resize_timeout,
      :image_resize_failed,
      :image_processing_failed,
      :vision_provider_unavailable
    ]
  end

  # Private functions

  defp get_workspace_id_from_header(conn) do
    case get_req_header(conn, "x-workspace-id") do
      [workspace_id | _] when workspace_id != "" ->
        case Ecto.UUID.cast(workspace_id) do
          {:ok, uuid} -> {:ok, uuid}
          :error -> {:error, :bad_request, "Invalid workspace ID format"}
        end

      _ ->
        {:error, :bad_request, "Missing X-Workspace-ID header"}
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
      "created_by_id" => nil,  # System-created, no specific user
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

  # Normalize platform in Input struct using PlatformLimits
  defp normalize_input_platform(%Input{platform: platform} = input) when not is_nil(platform) do
    normalized = Sparkline.Core.PlatformLimits.normalize_platform(platform)
    %{input | platform: normalized}
  end

  defp normalize_input_platform(input), do: input
end
