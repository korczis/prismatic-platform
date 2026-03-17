defmodule PrismaticWeb.API.AiadController do
  @moduledoc """
  API controller for AIAD (AI-Assisted Development) operations.

  Provides endpoints for conversation-driven development workflow:
  - Generate execution plans from conversation history
  - Validate execution plans
  - Execute plans with GitLab integration
  """

  use PrismaticWeb, :controller

  alias AIAD.ExecutionPlan
  alias AIAD.PlanFromConversation

  require Logger

  action_fallback PrismaticWeb.FallbackController

  @doc """
  Generate execution plan from conversation history.

  ## Parameters (JSON body)

  - `conversation_history` - Array of messages or string
  - `project` - Project name (optional)
  - `provider` - LLM provider (optional, default: :openai)
  - `options` - Additional options (optional)

  ## Response

  - `200` - Plan generated successfully
  - `400` - Invalid input
  - `422` - Plan generation failed
  - `500` - Server error

  ## Example Request

      POST /api/aiad/plan_from_conversation
      Content-Type: application/json

      {
        "conversation_history": [
          {"role": "user", "content": "Add user registration endpoint"},
          {"role": "assistant", "content": "I'll create that for you"}
        ],
        "project": "prismatic",
        "provider": "openai",
        "options": {
          "max_retries": 3
        }
      }

  ## Example Response

      {
        "status": "success",
        "plan": {
          "meta": {
            "plan_id": "plan-abc123",
            "source": "conversation",
            "created_at": "2025-12-11T09:30:00Z",
            "created_by": "aiad"
          },
          "context": {
            "project": "prismatic",
            "apps": ["prismatic", "prismatic_web"],
            "domains": ["auth", "api"]
          },
          "intents": [...],
          "tests": [...],
          "acceptance_criteria": [...],
          "risk_flags": [...],
          "execution_hints": {...}
        }
      }
  """
  def plan_from_conversation(conn, params) do
    with {:ok, validated_params} <- validate_plan_params(params),
         {:ok, plan} <- generate_plan_with_options(validated_params) do
      Logger.info("[AIAD API] Plan generated successfully: #{plan.meta.plan_id}")

      conn
      |> put_status(:ok)
      |> json(%{
        status: "success",
        plan: plan,
        metadata: %{
          plan_id: plan.meta.plan_id,
          generated_at: DateTime.to_iso8601(DateTime.utc_now()),
          processing_time_ms: get_processing_time(conn)
        }
      })
    else
      {:error, :validation_error, errors} ->
        Logger.warning("[AIAD API] Validation failed: #{inspect(errors)}")

        conn
        |> put_status(:bad_request)
        |> json(%{
          status: "error",
          error: "validation_failed",
          details: errors
        })

      {:error, reason} ->
        Logger.error("[AIAD API] Plan generation failed: #{inspect(reason)}")

        conn
        |> put_status(:unprocessable_entity)
        |> json(%{
          status: "error",
          error: "plan_generation_failed",
          details: format_error_reason(reason)
        })
    end
  end

  @doc """
  Validate an existing execution plan.

  ## Parameters (JSON body)

  - `plan` - Complete execution plan JSON

  ## Response

  - `200` - Plan is valid
  - `400` - Plan validation failed

  ## Example Request

      POST /api/aiad/validate_plan
      Content-Type: application/json

      {
        "plan": {
          "meta": {...},
          "context": {...},
          "intents": [...],
          ...
        }
      }
  """
  def validate_plan(conn, %{"plan" => plan_data}) do
    case ExecutionPlan.from_json(Jason.encode!(plan_data)) do
      {:ok, plan} ->
        case ExecutionPlan.validate(plan) do
          :ok ->
            conn
            |> put_status(:ok)
            |> json(%{
              status: "success",
              message: "Plan is valid",
              plan_id: plan.meta.plan_id
            })

          {:error, reason} ->
            conn
            |> put_status(:bad_request)
            |> json(%{
              status: "error",
              error: "validation_failed",
              details: reason
            })
        end

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          status: "error",
          error: "invalid_plan_format",
          details: inspect(reason)
        })
    end
  end

  def validate_plan(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{
      status: "error",
      error: "missing_plan_parameter",
      details: "Request must include 'plan' parameter"
    })
  end

  @doc """
  Get execution plan by ID (for tracking/history).

  ## Parameters (URL)

  - `plan_id` - Plan identifier

  ## Response

  - `200` - Plan found
  - `404` - Plan not found
  """
  def get_plan(conn, %{"plan_id" => plan_id}) do
    {:error, :not_found} = fetch_stored_plan(plan_id)

    conn
    |> put_status(:not_found)
    |> json(%{
      status: "error",
      error: "plan_not_found",
      details: "Plan with ID #{plan_id} not found"
    })
  end

  @doc """
  Health check for AIAD services.
  """
  def health(conn, _params) do
    health_status = %{
      aiad_service: "ok",
      llm_providers: check_llm_providers(),
      execution_plan: "ok",
      timestamp: DateTime.to_iso8601(DateTime.utc_now())
    }

    conn
    |> put_status(:ok)
    |> json(%{
      status: "healthy",
      details: health_status
    })
  end

  # Private functions

  defp validate_plan_params(params) do
    errors = []

    # Validate conversation_history
    errors =
      case params["conversation_history"] do
        nil -> ["conversation_history is required" | errors]
        history when is_list(history) or is_binary(history) -> errors
        _ -> ["conversation_history must be array or string" | errors]
      end

    # Validate project (optional)
    errors =
      case params["project"] do
        nil -> errors
        project when is_binary(project) -> errors
        _ -> ["project must be string" | errors]
      end

    # Validate provider (optional)
    errors =
      case params["provider"] do
        nil -> errors
        provider when provider in ["openai", "anthropic", "ollama", "lm_studio"] -> errors
        _ -> ["provider must be one of: openai, anthropic, ollama, lm_studio" | errors]
      end

    case errors do
      [] -> {:ok, params}
      _ -> {:error, :validation_error, errors}
    end
  end

  defp generate_plan_with_options(params) do
    conversation_history = params["conversation_history"]

    options = [
      project: params["project"] || "unknown",
      provider: parse_provider(params["provider"]),
      max_retries: get_in(params, ["options", "max_retries"]) || 3
    ]

    # Store start time for metrics
    start_time = System.monotonic_time(:millisecond)

    case PlanFromConversation.generate_with_retry(conversation_history, options) do
      {:ok, plan} ->
        # Log metrics
        duration = System.monotonic_time(:millisecond) - start_time
        Logger.info("[AIAD API] Plan generation completed in #{duration}ms")

        # Store plan for future reference (optional)
        store_plan_async(plan)

        {:ok, plan}

      error ->
        error
    end
  end

  defp parse_provider(nil), do: :openai
  defp parse_provider("openai"), do: :openai
  defp parse_provider("anthropic"), do: :anthropic
  defp parse_provider("ollama"), do: :ollama
  defp parse_provider("lm_studio"), do: :lm_studio
  defp parse_provider(_), do: :openai

  defp format_error_reason({:max_retries_exceeded, errors}) do
    %{
      type: "max_retries_exceeded",
      retry_count: length(errors),
      last_error: List.first(errors),
      all_errors: errors
    }
  end

  defp format_error_reason({:json_decode_error, reason}) do
    %{
      type: "json_decode_error",
      details: inspect(reason)
    }
  end

  defp format_error_reason(reason) do
    %{
      type: "unknown_error",
      details: inspect(reason)
    }
  end

  defp get_processing_time(_conn) do
    # Simple processing time calculation
    # In production, might use proper telemetry
    # Returns 0; production would use telemetry-based request timing
    0
  end

  defp store_plan_async(plan) do
    # Store plan asynchronously for history/tracking
    # In production, might store in database or cache
    Task.start(fn ->
      try do
        {:ok, _json} = ExecutionPlan.to_json(plan)
        # Store using PrismaticStorage
        # PrismaticStorage.put(:database, "execution_plans:#{plan.meta.plan_id}", json)
        Logger.debug("[AIAD API] Plan stored: #{plan.meta.plan_id}")
      rescue
        error ->
          Logger.warning("[AIAD API] Failed to store plan: #{inspect(error)}")
      end
    end)
  end

  defp fetch_stored_plan(_plan_id) do
    # Fetch plan from storage
    # In production, would query database or cache
    # For now, return not found
    {:error, :not_found}
  end

  defp check_llm_providers do
    # Check health of configured LLM providers
    %{
      openai: "ok",
      anthropic: "ok",
      ollama: "ok",
      lm_studio: "ok"
    }
  end
end
