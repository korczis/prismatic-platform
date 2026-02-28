defmodule Sparkline.Analysis.InterpretationLLM do
  @moduledoc """
  LLM-based interpretation layer using Anthropic Claude for natural language explanations.

  This module provides optional post-processing of Sparkline analysis results to generate
  human-readable interpretations. It's designed to be non-blocking and gracefully
  degrade on failure.

  ## Key Requirements
  - Anthropic-only (no OpenAI, no fallbacks)
  - Read-only post-processing of engine results
  - Never blocks main request on failure
  - 4-6 second timeout enforcement
  - Returns structured interpretation for API response
  """

  require Logger

  @claude_api_url "https://api.anthropic.com/v1/messages"
  # Fast, cost-effective model
  @claude_model "claude-3-haiku-20240307"
  # 5 second timeout (middle of 4-6 second range)
  @timeout_ms 5000

  @type engine_response :: map()
  @type interpretation_result :: %{
          headline: String.t(),
          what_is_happening: String.t(),
          why_this_limits: String.t(),
          summary: String.t()
        }

  @doc """
  Interpret analysis results using Claude LLM.

  Takes the complete engine response and generates a human-readable interpretation.
  Returns {:ok, interpretation} on success or {:error, reason} on failure.

  ## Parameters
  - engine_response: Complete analysis result map from Sparkline engine

  ## Returns
  - {:ok, interpretation_map} with headline, what_is_happening, why_this_limits, summary
  - {:error, reason} if interpretation fails (gracefully handled by caller)
  """
  @spec interpret(engine_response()) :: {:ok, interpretation_result()} | {:error, term()}
  def interpret(engine_response) when is_map(engine_response) do
    # Delegate to mock in test environment for better testability
    if impl = impl() do
      impl.interpret(engine_response)
    else
      do_interpret(engine_response)
    end
  end

  def interpret(_), do: {:error, :invalid_input}

  # Returns the implementation module (mock in test, nil in prod/dev)
  defp impl do
    Application.get_env(:sparkline, :interpretation_llm_impl)
  end

  # Actual implementation logic
  defp do_interpret(engine_response) do
    # Check for API key first
    api_key = get_api_key()

    if is_nil(api_key) do
      Logger.warning("Anthropic API key not configured for interpretation")
      {:error, :api_key_missing}
    else
      # Build the interpretation request
      prompt = build_interpretation_prompt(engine_response)

      # Make the Claude API call with strict timeout
      case make_claude_request(prompt, api_key) do
        {:ok, response} ->
          parse_interpretation_response(response)

        {:error, reason} = error ->
          Logger.warning("LLM interpretation failed: #{inspect(reason)}")
          error
      end
    end
  end

  # Private functions

  defp get_api_key do
    System.get_env("ANTHROPIC_API_KEY") || Application.get_env(:sparkline, :anthropic_api_key)
  end

  defp build_interpretation_prompt(engine_response) do
    # Extract key fields from engine response
    decision = Map.get(engine_response, :decision, "unknown")
    confidence = Map.get(engine_response, :confidence, 0.5)
    score = Map.get(engine_response, :score, 50)

    # Get platform decision gates if available
    platform_gates = get_in(engine_response, [:platform_intelligence, :decision_gates]) || %{}

    # Get counterfactuals if available
    counterfactuals = Map.get(engine_response, :counterfactuals, [])

    # Get diagnostic signals if available
    diagnostics = Map.get(engine_response, :diagnostics, %{})
    weak_signals = Map.get(diagnostics, :weak_signals, [])
    failure_reasons = Map.get(diagnostics, :failure_reasons, [])

    """
    You are a content analysis interpreter. Your task is to explain Sparkline engine analysis results in clear, factual language.

    STRICT REQUIREMENTS:
    - Output ONLY valid JSON with the exact fields specified
    - Use English only
    - Be concise and factual
    - Do NOT provide advice or recommendations
    - Do NOT introduce new information not present in the analysis
    - Ground all statements in the provided data

    ANALYSIS RESULTS:
    Decision: #{decision}
    Confidence: #{format_number(confidence)}
    Score: #{format_number(score)}

    Platform Gates: #{Jason.encode!(platform_gates)}

    Counterfactuals: #{Jason.encode!(counterfactuals |> Enum.take(3))}

    Weak Signals: #{Jason.encode!(weak_signals |> Enum.take(5))}
    Failure Reasons: #{Jason.encode!(failure_reasons |> Enum.take(5))}

    Generate a JSON response with EXACTLY these fields:
    {
      "headline": "Brief factual summary of the analysis outcome",
      "what_is_happening": "Description of key patterns identified in the content",
      "why_this_limits": "Explanation of how these patterns affect engagement potential",
      "summary": "One-sentence overall summary of the analysis"
    }

    Remember: Be factual, concise, and ground everything in the provided analysis data.
    """
  end

  defp format_number(num) when is_float(num), do: Float.round(num, 2)
  defp format_number(num) when is_integer(num), do: num
  defp format_number(_), do: "N/A"

  defp make_claude_request(prompt, api_key) do
    headers = [
      {"x-api-key", api_key},
      {"anthropic-version", "2023-06-01"},
      {"content-type", "application/json"}
    ]

    body = %{
      model: @claude_model,
      # Small response for interpretation
      max_tokens: 300,
      # Low temperature for consistency
      temperature: 0.3,
      messages: [
        %{
          role: "user",
          content: prompt
        }
      ]
    }

    # Use the configured HTTP client (allows for mocking in tests)
    http_client = Application.get_env(:sparkline, :http_client, Req)

    # Single attempt with strict timeout
    case http_client.post(@claude_api_url,
           json: body,
           headers: headers,
           receive_timeout: @timeout_ms
         ) do
      {:ok, %{status: 200, body: response_body}} ->
        {:ok, response_body}

      {:ok, %{status: status, body: error_body}} ->
        Logger.debug("Claude API error #{status}: #{inspect(error_body)}")
        {:error, {:api_error, status}}

      {:error, %Mint.TransportError{reason: :timeout}} ->
        {:error, :timeout}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp parse_interpretation_response(response) do
    try do
      # Extract the assistant's message content
      content = get_in(response, ["content", Access.at(0), "text"]) || ""

      # Parse JSON from the response
      case extract_json(content) do
        {:ok, parsed} ->
          validate_and_normalize_interpretation(parsed)

        {:error, _} ->
          # If JSON parsing fails, return a minimal valid response
          {:ok, fallback_interpretation()}
      end
    rescue
      error ->
        Logger.debug("Failed to parse interpretation response: #{inspect(error)}")
        {:ok, fallback_interpretation()}
    end
  end

  defp extract_json(text) do
    # Find JSON object in the response
    case Regex.run(~r/\{[^{}]*\}/s, text) do
      [json_str] ->
        Jason.decode(json_str)

      _ ->
        # Try parsing the whole text as JSON
        Jason.decode(text)
    end
  end

  defp validate_and_normalize_interpretation(parsed) when is_map(parsed) do
    # Ensure all required fields are present
    interpretation = %{
      headline: Map.get(parsed, "headline", "Analysis complete"),
      what_is_happening: Map.get(parsed, "what_is_happening", "Content patterns analyzed"),
      why_this_limits: Map.get(parsed, "why_this_limits", "Engagement factors identified"),
      summary: Map.get(parsed, "summary", "Analysis completed successfully")
    }

    # Validate each field is a string and not too long
    validated =
      interpretation
      |> Enum.map(fn {k, v} ->
        {k, v |> to_string() |> String.slice(0, 500)}
      end)
      |> Map.new()

    {:ok, validated}
  end

  defp validate_and_normalize_interpretation(_), do: {:ok, fallback_interpretation()}

  defp fallback_interpretation do
    %{
      headline: "Analysis complete",
      what_is_happening: "Content analysis completed",
      why_this_limits: "Engagement analysis available in counterfactuals",
      summary: "Analysis completed successfully"
    }
  end
end
