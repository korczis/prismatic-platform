defmodule PrismaticWeb.API.ValidationController do
  @moduledoc """
  REST API controller for tri-modal validation orchestration.

  Provides HTTP endpoints for:
  - Submitting validation requests
  - Querying validation results
  - Listing active sessions
  - Health monitoring

  ## Endpoints

  - `POST /api/validation` - Submit validation request
  - `GET /api/validation/:session_id` - Get validation result
  - `GET /api/validation/sessions` - List active sessions
  - `GET /api/validation/health` - Health check

  ## OpenAPI Documentation

  All endpoints are documented with OpenApiSpex schemas for automatic
  OpenAPI/Swagger documentation generation.
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias OpenApiSpex.Schema
  alias Prismatic.Validation.Orchestrator
  alias PrismaticWeb.API.Schemas.HealthResponse
  alias PrismaticWeb.API.Schemas.SessionsResponse
  alias PrismaticWeb.API.Schemas.ValidationRequest
  alias PrismaticWeb.API.Schemas.ValidationResponse
  alias PrismaticWeb.API.Schemas.ValidationResult

  require Logger

  # OpenAPI operation specifications

  operation(:create,
    summary: "Submit validation request",
    description: """
    Submit a tri-modal validation request to the orchestrator.

    Returns a session_id that can be used to query the validation status and results.

    The request will be processed asynchronously using parallel execution
    across all configured validation adapters (Prolog, Lean4, Nabla).
    """,
    parameters: [],
    request_body: {"ValidationRequest", "application/json", ValidationRequest},
    responses: [
      ok: {"Validation request accepted", "application/json", ValidationResponse},
      bad_request:
        {"Invalid request parameters", "application/json",
         %Schema{
           type: :object,
           properties: %{
             error: %Schema{type: :string, example: "Invalid validation_type"}
           }
         }},
      internal_server_error:
        {"Server error", "application/json",
         %Schema{
           type: :object,
           properties: %{
             error: %Schema{type: :string, example: "Orchestrator unavailable"}
           }
         }}
    ]
  )

  @doc """
  POST /api/validation

  Submit a validation request and receive a session ID.

  ## Example Request

      POST /api/validation
      Content-Type: application/json

      {
        "investigation_id": "inv-123",
        "validation_type": "tri_modal",
        "inputs": {
          "prolog": {"facts": ["test(1)"], "rules": [], "query": "test(1)"},
          "lean": {"theorem": "theorem t (x : Nat) : x = x", "proof": "by refl"},
          "nabla": {"claim": "Alice knows that P", "evidence": ["e1", "e2"], "belief_strength": 0.9}
        },
        "options": []
      }

  ## Example Response

      {
        "session_id": "val-1728000000000-1",
        "status": "queued",
        "message": "Validation request accepted and queued for processing"
      }
  """
  @spec create(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def create(conn, params) do
    Logger.info("Received validation request", investigation_id: params["investigation_id"])

    # Convert string keys to atoms for validation_type
    validation_type = atomize_validation_type(params["validation_type"])

    # Build request structure
    request = %{
      investigation_id: params["investigation_id"],
      validation_type: validation_type,
      inputs: params["inputs"] || %{},
      options: params["options"] || []
    }

    # Validate required fields
    case validate_request(request) do
      :ok ->
        # Submit to orchestrator
        case Orchestrator.validate(request) do
          {:ok, session_id} ->
            Logger.info("Validation queued", session_id: session_id)

            conn
            |> put_status(:ok)
            |> json(%{
              session_id: session_id,
              status: "queued",
              message: "Validation request accepted and queued for processing"
            })

          {:error, reason} ->
            Logger.error("Failed to queue validation", reason: inspect(reason))

            conn
            |> put_status(:internal_server_error)
            |> json(%{error: "Failed to queue validation: #{inspect(reason)}"})
        end

      {:error, errors} ->
        Logger.warning("Invalid validation request", errors: errors)

        conn
        |> put_status(:bad_request)
        |> json(%{error: Enum.join(errors, ", ")})
    end
  end

  operation(:show,
    summary: "Get validation result",
    description: """
    Retrieve the validation result for a specific session.

    Returns the complete validation result including status, confidence scores,
    individual adapter results, and metadata.

    The result is cached for 5 minutes after completion before being cleaned up.
    """,
    parameters: [
      session_id: [
        in: :path,
        description: "Session identifier",
        type: :string,
        example: "val-1728000000000-1",
        required: true
      ]
    ],
    responses: [
      ok: {"Validation result", "application/json", ValidationResult},
      not_found:
        {"Session not found", "application/json",
         %Schema{
           type: :object,
           properties: %{
             error: %Schema{type: :string, example: "Session not found"}
           }
         }}
    ]
  )

  @doc """
  GET /api/validation/:session_id

  Get the validation result for a specific session.

  ## Example Request

      GET /api/validation/val-1728000000000-1

  ## Example Response

      {
        "session_id": "val-1728000000000-1",
        "status": "completed",
        "overall_confidence": 0.92,
        "individual_results": {
          "prolog": {"status": "validated", "confidence": 1.0, ...},
          "lean": {"status": "validated", "confidence": 1.0, ...},
          "nabla": {"status": "validated", "confidence": 0.95, ...}
        },
        "metadata": {...}
      }
  """
  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, %{"session_id" => session_id}) do
    Logger.info("Fetching validation result", session_id: session_id)

    case Orchestrator.get_result(session_id) do
      {:ok, result} ->
        Logger.debug("Retrieved validation result", session_id: session_id, status: result.status)

        conn
        |> put_status(:ok)
        |> json(result)

      {:error, :not_found} ->
        Logger.warning("Session not found", session_id: session_id)

        conn
        |> put_status(:not_found)
        |> json(%{error: "Session not found"})
    end
  end

  operation(:sessions,
    summary: "List active sessions",
    description: """
    Retrieve a list of all currently active validation sessions.

    Returns session IDs for all sessions that have not yet expired (5-minute TTL).
    """,
    parameters: [],
    responses: [
      ok: {"Active sessions list", "application/json", SessionsResponse}
    ]
  )

  @doc """
  GET /api/validation/sessions

  List all active validation sessions.

  ## Example Request

      GET /api/validation/sessions

  ## Example Response

      {
        "sessions": ["val-1728000000000-1", "val-1728000001000-2"],
        "count": 2
      }
  """
  @spec sessions(term(), term()) :: term()
  def sessions(conn, _params) do
    Logger.info("Listing active sessions")

    {:ok, sessions} = Orchestrator.list_sessions()
    Logger.debug("Retrieved sessions", count: length(sessions))

    conn
    |> put_status(:ok)
    |> json(%{
      sessions: sessions,
      count: length(sessions)
    })
  end

  operation(:health,
    summary: "Health check",
    description: """
    Check the health status of the validation orchestrator.

    Returns the overall system health, active session count, and individual adapter states.
    """,
    parameters: [],
    responses: [
      ok: {"Health status", "application/json", HealthResponse}
    ]
  )

  @doc """
  GET /api/validation/health

  Get health status of the validation orchestrator.

  ## Example Request

      GET /api/validation/health

  ## Example Response

      {
        "status": "healthy",
        "active_sessions": 5,
        "total_sessions": 142,
        "adapter_states": {
          "prolog": "initialized",
          "lean": "initialized",
          "nabla": "initialized"
        }
      }
  """
  @spec health(term(), term()) :: term()
  def health(conn, _params) do
    Logger.debug("Health check requested")

    {:ok, health_info} = Orchestrator.health()
    Logger.debug("Health check succeeded", status: health_info.status)

    conn
    |> put_status(:ok)
    |> json(health_info)
  end

  # Private helper functions

  defp atomize_validation_type(type) when is_binary(type) do
    case type do
      "tri_modal" -> :tri_modal
      "prolog_only" -> :prolog_only
      "lean_only" -> :lean_only
      "nabla_only" -> :nabla_only
      _ -> :invalid
    end
  end

  defp atomize_validation_type(type) when is_atom(type), do: type

  defp validate_request(request) do
    errors = []

    # Validate investigation_id
    errors =
      if is_nil(request.investigation_id) or request.investigation_id == "" do
        ["investigation_id is required" | errors]
      else
        errors
      end

    # Validate validation_type
    errors =
      if request.validation_type in [:tri_modal, :prolog_only, :lean_only, :nabla_only] do
        errors
      else
        ["validation_type must be one of: tri_modal, prolog_only, lean_only, nabla_only" | errors]
      end

    # Validate inputs
    errors =
      if not is_map(request.inputs) or map_size(request.inputs) == 0 do
        ["inputs must be a non-empty map" | errors]
      else
        errors
      end

    # Validate adapter-specific inputs
    errors = validate_adapter_inputs(request, errors)

    case errors do
      [] ->
        :ok

      [_ | _] ->
        {:error, Enum.reverse(errors)}
    end
  end

  defp validate_adapter_inputs(request, errors) do
    case request.validation_type do
      :tri_modal ->
        # All three adapters required
        required = [:prolog, :lean, :nabla]
        validate_required_adapters(request.inputs, required, errors)

      :prolog_only ->
        validate_required_adapters(request.inputs, [:prolog], errors)

      :lean_only ->
        validate_required_adapters(request.inputs, [:lean], errors)

      :nabla_only ->
        validate_required_adapters(request.inputs, [:nabla], errors)

      _ ->
        errors
    end
  end

  defp validate_required_adapters(inputs, required, errors) do
    # Convert string keys to atoms for checking
    input_keys = inputs |> Map.keys() |> Enum.map(&to_string/1)

    Enum.reduce(required, errors, fn adapter, acc ->
      adapter_str = to_string(adapter)

      if adapter_str in input_keys or Atom.to_string(adapter) in input_keys do
        acc
      else
        ["#{adapter} inputs are required for this validation_type" | acc]
      end
    end)
  end
end
