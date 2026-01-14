defmodule Sparkline.Analysis.ValidityGateIntegration do
  @moduledoc """
  Integration module for ValidityGate with API controllers.

  Provides seamless integration with existing analysis controllers,
  ensuring invalid inputs are rejected BEFORE credit consumption.

  ## Integration Points
  - SparklineAnalyzeController (CORE endpoint)
  - Api.V1.AnalysisController (API v1 endpoints)
  - JWT analysis endpoints

  ## Credit Protection
  - Validation happens AFTER Input.validate() but BEFORE credit charging
  - Invalid inputs never reach the analysis engine
  - No credits consumed for invalid content
  """

  alias Sparkline.Analysis.{ValidityGate, Input}
  alias SparklineWeb.JsonUtils
  require Logger

  @doc """
  Validates input content using ValidityGate.

  This should be called AFTER Input.validate() (structure validation)
  but BEFORE charge_credit_after_preflight() (credit consumption).

  Returns :ok for valid content or {:error, {:invalid_content, details}} for invalid.
  """
  @spec validate_content(Input.t()) :: :ok | {:error, {:invalid_content, map()}}
  def validate_content(%Input{input_type: :image} = _input) do
    # Image-only inputs are always valid (no text to validate)
    :ok
  end

  def validate_content(%Input{} = input) do
    case ValidityGate.validate(input) do
      {:ok, :valid} ->
        :ok

      {:invalid, error_details} ->
        # Log validation failure for monitoring
        Logger.info("Content validation failed",
          failure_code: error_details.failure_code,
          layer: error_details.layer,
          confidence: error_details.confidence
        )

        # Return structured error
        {:error, {:invalid_content, error_details}}
    end
  end

  @doc """
  Builds HTTP response for invalid content.

  Returns a properly formatted JSON response with appropriate HTTP status.
  """
  @spec build_invalid_content_response(Plug.Conn.t(), map(), String.t()) :: Plug.Conn.t()
  def build_invalid_content_response(conn, error_details, request_id \\ nil) do
    response = %{
      error: ValidityGate.format_error(error_details),
      meta: build_meta(request_id)
    }

    conn
    |> Plug.Conn.put_status(:bad_request)
    |> JsonUtils.safe_json(response)
  end

  @doc """
  Builds response for the example nonsense input.

  Example: "lknklndsgklfnsů\\d?"

  This demonstrates how invalid inputs are handled without consuming credits.
  """
  @spec build_example_response(Plug.Conn.t(), String.t()) :: Plug.Conn.t()
  def build_example_response(conn, request_id \\ "example_001") do
    # Validate the example input
    case ValidityGate.validate("lknklndsgklfnsů\\d?") do
      {:invalid, error_details} ->
        response = %{
          error: %{
            code: "invalid_content",
            message: "Content does not contain meaningful information",
            details: %{
              failure_code: error_details.failure_code,
              reason: error_details.reason,
              confidence: Float.round(error_details.confidence, 2),
              validation_layer: error_details.layer,
              suggestion: "Provide meaningful text with actual words and clear intent",
              example_input: "lknklndsgklfnsů\\d?",
              credits_charged: false,
              analysis_executed: false
            }
          },
          meta: %{
            engine_version: "1.3.0",
            request_id: request_id,
            timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
            validation_gate_version: "1.0.0",
            credits_protected: true
          }
        }

        conn
        |> Plug.Conn.put_status(:bad_request)
        |> JsonUtils.safe_json(response)

      _ ->
        # Should not happen for this example
        conn
    end
  end

  # Private helpers

  defp build_meta(request_id) do
    %{
      engine_version: "1.3.0",
      request_id: request_id || generate_request_id(),
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      validation_gate_version: "1.0.0",
      processing_time_ms: 0,
      credits_protected: true
    }
  end

  defp generate_request_id do
    "validity_gate_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  # ============================================================================
  # CONTROLLER INTEGRATION HELPERS
  # ============================================================================

  @doc """
  Integration point for SparklineAnalyzeController.

  Call this AFTER Input.validate() and BEFORE credit charging:

  ```elixir
  with {:ok, validated_input} <- Input.validate(input),
       :ok <- ValidityGateIntegration.check_content_validity(validated_input),
       :ok <- check_for_nonsense_input(validated_input),  # Can be removed
       # ... rest of pipeline
  ```
  """
  @spec check_content_validity(Input.t()) :: :ok | {:error, {:invalid_content, map()}}
  def check_content_validity(%Input{} = input) do
    validate_content(input)
  end

  @doc """
  Drop-in replacement for check_for_nonsense_input in controllers.

  Provides backward compatibility while using new ValidityGate.
  """
  @spec check_for_nonsense_input_v2(Input.t()) :: :ok | {:error, {:nonsense_input, String.t()}}
  def check_for_nonsense_input_v2(%Input{input_type: :image}), do: :ok

  def check_for_nonsense_input_v2(%Input{} = input) do
    case validate_content(input) do
      :ok ->
        :ok

      {:error, {:invalid_content, %{failure_code: code, reason: _reason}}} ->
        # Map to legacy nonsense_input format for backward compatibility
        legacy_reason = map_to_legacy_reason(code)
        {:error, {:nonsense_input, legacy_reason}}
    end
  end

  defp map_to_legacy_reason(code) do
    case code do
      :empty -> "empty_input"
      :too_short -> "input_too_short"
      :repetitive -> "repetitive_characters"
      :keyboard_mash -> "keyboard_mashing"
      :noise -> "low_character_diversity"
      :random_characters -> "random_gibberish"
      _ -> "random_gibberish"
    end
  end

  # ============================================================================
  # FRONTEND INTEGRATION
  # ============================================================================

  @doc """
  Determines if content should be blocked in frontend.

  Returns validation result that frontend can use to:
  - Block form submission
  - Show validation errors
  - Prevent credit consumption
  """
  @spec should_block_frontend(String.t()) :: {:ok, :valid} | {:block, map()}
  def should_block_frontend(content) do
    case ValidityGate.validate(content) do
      {:ok, :valid} ->
        {:ok, :valid}

      {:invalid, error_details} ->
        {:block, %{
          message: ValidityGate.format_error(error_details).message,
          suggestion: ValidityGate.format_error(error_details).details.suggestion,
          code: error_details.failure_code
        }}
    end
  end
end