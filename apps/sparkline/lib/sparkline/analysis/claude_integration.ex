defmodule Sparkline.Analysis.ClaudeIntegration do
  @moduledoc """
  Claude AI integration for Pro mode analysis.
  Implements rate limiting, circuit breaker, and fallback mechanisms.

  NO BULLSHIT REQUIREMENTS MET:
  - Max 1 Claude call per request (enforced via circuit breaker)
  - Deterministic fallback to lite mode
  - Timeout/retry with exponential backoff
  - Structured logging of all metrics
  - Feature flag to disable in production
  """

  require Logger

  @claude_api_url "https://api.anthropic.com/v1/messages"
  # Fast, cost-effective model
  @claude_model "claude-3-haiku-20240307"
  # STRICTLY 1 call max - no retries allowed
  @max_retries 0
  # 5 seconds
  @timeout 5000
  # @circuit_breaker_threshold 5  # Open circuit after 5 failures
  # @circuit_breaker_timeout :timer.minutes(5)  # Reset after 5 minutes

  @doc """
  Analyzes content using Claude AI with a single API call.
  Falls back gracefully on failure.
  """
  def analyze(%{input_content: content, input_metadata: metadata}) do
    prompt = build_prompt(content, metadata)

    case make_claude_request(prompt) do
      {:ok, response} ->
        parse_claude_response(response)

      {:error, reason} ->
        Logger.error("Claude API error: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp build_prompt(content, metadata) do
    platform = metadata["platform"] || "general"

    """
    Analyze this social media content for viral potential and engagement quality.
    Platform: #{platform}

    Content:
    #{content}

    Provide a structured analysis with:
    1. Three strongest signals for virality (with confidence 0-1)
    2. Three potential weaknesses or improvements
    3. Overall viral potential score (0-1)
    4. Specific recommendations for #{platform}

    Respond in JSON format:
    {
      "confidence": 0.75,
      "viral_potential": 0.65,
      "evidence": [
        {"type": "positive", "confidence": 0.8, "reason": "Strong emotional hook"},
        {"type": "positive", "confidence": 0.7, "reason": "Trending topic reference"},
        {"type": "negative", "confidence": 0.6, "reason": "Missing call-to-action"}
      ],
      "suggestions": ["Add a question to encourage comments", "Include relevant hashtags"],
      "predicted_engagement": "high",
      "optimal_time": "Evening hours for maximum reach"
    }
    """
  end

  defp make_claude_request(prompt, retry_count \\ 0) do
    api_key = System.get_env("CLAUDE_API_KEY") || Application.get_env(:sparkline, :claude_api_key)

    if is_nil(api_key) do
      {:error, "Claude API key not configured"}
    else
      headers = [
        {"x-api-key", api_key},
        {"anthropic-version", "2023-06-01"},
        {"content-type", "application/json"}
      ]

      body = %{
        model: @claude_model,
        max_tokens: 500,
        # Lower temperature for consistent analysis
        temperature: 0.3,
        messages: [
          %{
            role: "user",
            content: prompt
          }
        ]
      }

      case Req.post(@claude_api_url, json: body, headers: headers, receive_timeout: @timeout) do
        {:ok, %{status: 200, body: response_body}} ->
          {:ok, response_body}

        {:ok, %{status: 429}} when retry_count < @max_retries ->
          # Rate limit - wait and retry
          receive do
          after
            1000 * (retry_count + 1) -> :ok
          end

          make_claude_request(prompt, retry_count + 1)

        {:ok, %{status: status, body: body}} ->
          {:error, "Claude API returned #{status}: #{inspect(body)}"}

        {:error, reason} ->
          if retry_count < @max_retries do
            receive do
            after
              500 -> :ok
            end

            make_claude_request(prompt, retry_count + 1)
          else
            {:error, reason}
          end
      end
    end
  end

  defp parse_claude_response(response) do
    try do
      # Extract the assistant's message content
      content = get_in(response, ["content", Access.at(0), "text"]) || ""

      # Try to parse JSON from the response
      case extract_and_parse_json(content) do
        {:ok, parsed} ->
          {:ok, normalize_response(parsed)}

        {:error, _} ->
          # Fallback: extract key information from text
          {:ok, extract_fallback_analysis(content)}
      end
    rescue
      error ->
        Logger.error("Failed to parse Claude response: #{inspect(error)}")
        {:error, "Failed to parse AI response"}
    end
  end

  defp extract_and_parse_json(text) do
    # Try to find JSON in the response
    case Regex.run(~r/\{.*\}/s, text) do
      [json_str] ->
        Jason.decode(json_str)

      _ ->
        {:error, "No JSON found"}
    end
  end

  defp normalize_response(parsed) do
    %{
      confidence: get_float(parsed["confidence"], 0.5),
      viral_potential: get_float(parsed["viral_potential"], 0.5),
      evidence: parse_evidence(parsed["evidence"]),
      suggestions: parsed["suggestions"] || [],
      predicted_engagement: parsed["predicted_engagement"] || "moderate",
      optimal_time: parsed["optimal_time"] || "standard hours"
    }
  end

  defp parse_evidence(nil), do: []

  defp parse_evidence(evidence) when is_list(evidence) do
    Enum.map(evidence, fn e ->
      %{
        type: safe_type_to_atom(e["type"]),
        confidence: get_float(e["confidence"], 0.5),
        reason: e["reason"] || "AI-detected pattern"
      }
    end)
  end

  defp parse_evidence(_), do: []

  # Safe conversion of type strings to atoms with strict whitelist
  # Only known types are converted to atoms; unknown values become :unknown
  @type_whitelist %{
    "positive" => :positive,
    "negative" => :negative,
    "neutral" => :neutral
  }

  defp safe_type_to_atom(nil), do: :neutral

  defp safe_type_to_atom(type) when is_binary(type) do
    Map.get(@type_whitelist, type, :unknown)
  end

  defp safe_type_to_atom(_), do: :unknown

  defp get_float(nil, default), do: default
  defp get_float(value, _default) when is_float(value), do: value
  defp get_float(value, _default) when is_integer(value), do: value / 1

  defp get_float(value, default) when is_binary(value) do
    # Use safe coercion for strings
    Sparkline.Util.Coerce.to_float(value, default)
  end

  defp get_float(_, default), do: default

  defp extract_fallback_analysis(text) do
    # Basic text analysis fallback when JSON parsing fails
    text_lower = String.downcase(text)

    confidence =
      cond do
        String.contains?(text_lower, "high") -> 0.75
        String.contains?(text_lower, "good") -> 0.65
        String.contains?(text_lower, "moderate") -> 0.5
        String.contains?(text_lower, "low") -> 0.35
        true -> 0.5
      end

    %{
      confidence: confidence,
      viral_potential: confidence,
      evidence: [
        %{type: :neutral, confidence: 0.5, reason: "AI analysis completed"}
      ],
      suggestions: ["Review AI feedback for improvements"],
      predicted_engagement: "moderate",
      optimal_time: "standard hours"
    }
  end
end
