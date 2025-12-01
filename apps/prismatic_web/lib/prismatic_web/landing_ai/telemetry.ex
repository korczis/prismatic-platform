defmodule PrismaticWeb.LandingAI.Telemetry do
  @moduledoc """
  Telemetry instrumentation for Landing AI assistant.

  Provides centralized telemetry event emission for tracking AI assistant usage,
  costs, performance, and user interactions.
  """

  require Logger

  @doc """
  Emits telemetry when a new session is created.

  ## Parameters

  - `session_id` - Unique session identifier
  - `metadata` - Session metadata (session_type, connected, etc.)

  ## Examples

      Telemetry.session_created("landing_ai_guest_123", %{
        session_type: :guest,
        connected: true
      })
  """
  @spec session_created(String.t(), map()) :: :ok
  def session_created(session_id, metadata \\ %{}) do
    emit(
      [:landing_ai, :session, :created],
      %{count: 1, system_time: System.system_time()},
      Map.merge(metadata, %{
        session_id: session_id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      })
    )
  end

  @doc """
  Emits telemetry for session activity (messages, feature usage).

  ## Parameters

  - `session_id` - Session identifier
  - `activity_data` - Activity metrics (message_count, features_discussed, etc.)

  ## Examples

      Telemetry.session_activity(session_id, %{
        message_count: 5,
        features_discussed: [:trust_analysis, :evidence_collection]
      })
  """
  @spec session_activity(String.t(), map()) :: :ok
  def session_activity(session_id, activity_data \\ %{}) do
    emit(
      [:landing_ai, :session, :activity],
      %{count: 1, system_time: System.system_time()},
      Map.merge(activity_data, %{
        session_id: session_id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      })
    )
  end

  @doc """
  Emits telemetry for AI request start.

  ## Parameters

  - `session_id` - Session identifier
  - `metadata` - Request metadata (model, prompt_tokens, etc.)

  ## Examples

      Telemetry.request_start(session_id, %{model: "gpt-4o-mini"})
  """
  @spec request_start(String.t(), map()) :: :ok
  def request_start(session_id, metadata \\ %{}) do
    emit(
      [:landing_ai, :request, :start],
      %{system_time: System.system_time()},
      Map.merge(metadata, %{
        session_id: session_id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      })
    )
  end

  @doc """
  Emits telemetry for completed AI request with cost tracking.

  ## Parameters

  - `session_id` - Session identifier
  - `duration_ms` - Request duration in milliseconds
  - `token_usage` - Token usage map (prompt_tokens, completion_tokens, total_tokens)
  - `metadata` - Additional metadata (model, success, etc.)

  ## Examples

      Telemetry.request_stop(session_id, 1250, %{
        prompt_tokens: 150,
        completion_tokens: 50,
        total_tokens: 200
      }, %{model: "gpt-4o-mini", success: true})
  """
  @spec request_stop(String.t(), non_neg_integer(), map(), map()) :: :ok
  def request_stop(session_id, duration_ms, token_usage, metadata \\ %{}) do
    model = Map.get(metadata, :model) || "gpt-4o-mini"
    cost_info = calculate_cost(token_usage, model)

    emit(
      [:landing_ai, :request, :stop],
      %{
        duration_ms: duration_ms,
        prompt_tokens: Map.get(token_usage, :prompt_tokens, 0),
        completion_tokens: Map.get(token_usage, :completion_tokens, 0),
        total_tokens: Map.get(token_usage, :total_tokens, 0),
        cost_usd: cost_info.total_cost_usd
      },
      Map.merge(metadata, %{
        session_id: session_id,
        model: model,
        cost_breakdown: cost_info,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      })
    )
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp emit(event_name, measurements, metadata) do
    :telemetry.execute(event_name, measurements, metadata)

    Logger.debug("Telemetry event emitted",
      event: event_name,
      measurements: measurements,
      metadata: metadata
    )

    :ok
  end

  defp calculate_cost(token_usage, model) do
    pricing = get_pricing(model)

    input_tokens = Map.get(token_usage, :prompt_tokens, 0)
    output_tokens = Map.get(token_usage, :completion_tokens, 0)

    input_cost_usd = input_tokens / 1_000_000 * pricing.input_price_per_1m
    output_cost_usd = output_tokens / 1_000_000 * pricing.output_price_per_1m
    total_cost_usd = input_cost_usd + output_cost_usd

    %{
      input_tokens: input_tokens,
      output_tokens: output_tokens,
      total_tokens: input_tokens + output_tokens,
      input_cost_usd: input_cost_usd,
      output_cost_usd: output_cost_usd,
      total_cost_usd: total_cost_usd,
      model: model,
      pricing: pricing
    }
  end

  defp get_pricing("gpt-4o-mini") do
    %{
      model: "gpt-4o-mini",
      input_price_per_1m: 0.150,
      output_price_per_1m: 0.600
    }
  end

  defp get_pricing("gpt-4o") do
    %{
      model: "gpt-4o",
      input_price_per_1m: 5.00,
      output_price_per_1m: 15.00
    }
  end

  defp get_pricing("gpt-4") do
    %{
      model: "gpt-4",
      input_price_per_1m: 30.00,
      output_price_per_1m: 60.00
    }
  end

  defp get_pricing(_unknown_model) do
    # Default to gpt-4o-mini pricing for unknown models
    get_pricing("gpt-4o-mini")
  end
end
