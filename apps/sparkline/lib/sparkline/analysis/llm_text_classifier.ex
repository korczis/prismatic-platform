defmodule Sparkline.Analysis.LLMTextClassifier do
  @moduledoc """
  LLM-based text classifier for ValidityGate system.

  Uses Claude AI to determine if input text is meaningful human language
  suitable for content analysis, with a conservative approach that marks
  uncertain cases as invalid.

  ## Classification Categories

  - **valid**: Meaningful human language with clear semantic content
  - **invalid**: Gibberish, random characters, keyboard mashing, or unclear intent

  ## Confidence Thresholds

  - invalid: confidence <= 0.3
  - uncertain: 0.3 < confidence < 0.6 (marked as invalid)
  - valid: confidence >= 0.6
  """

  require Logger

  @claude_api_url "https://api.anthropic.com/v1/messages"
  # Fast, cost-effective model for text classification
  @claude_model "claude-3-haiku-20240307"
  @timeout 5000
  @max_retries 1

  @doc """
  Classifies input text as valid or invalid human language.

  Returns a map with classification results:
  - `valid`: boolean indicating if text is meaningful
  - `confidence`: float 0.0-1.0 indicating certainty
  - `failure_code`: string code for invalid text (nil if valid)
  - `reason`: brief explanation of the classification

  ## Examples

      iex> LLMTextClassifier.classify("This is a meaningful sentence")
      {:ok, %{
        "valid" => true,
        "confidence" => 0.95,
        "failure_code" => nil,
        "reason" => "Clear semantic content with proper grammar"
      }}

      iex> LLMTextClassifier.classify("qwfqwfqw afgegweg")
      {:ok, %{
        "valid" => false,
        "confidence" => 0.15,
        "failure_code" => "nonsensical",
        "reason" => "Random character sequences without meaning"
      }}
  """
  @spec classify(String.t()) :: {:ok, map()} | {:error, term()}
  def classify(content) when is_binary(content) do
    # Quick validation for obviously invalid cases
    cond do
      String.trim(content) == "" ->
        {:ok, invalid_response("too_short", "Empty or whitespace-only content", 0.0)}

      byte_size(content) < 3 ->
        {:ok, invalid_response("too_short", "Content too short to analyze", 0.1)}

      byte_size(content) > 100_000 ->
        {:ok, invalid_response("too_long", "Content exceeds reasonable length", 0.1)}

      true ->
        classify_with_llm(content)
    end
  end

  def classify(_), do: {:error, :invalid_input}

  # Private function to perform LLM classification
  defp classify_with_llm(content) do
    api_key = get_api_key()

    if is_nil(api_key) do
      # Fallback to heuristic classification if no API key
      Logger.warning("Claude API key not configured, using fallback classification")
      fallback_classification(content)
    else
      prompt = build_classification_prompt(content)

      case make_claude_request(prompt, api_key) do
        {:ok, response} ->
          parse_classification_response(response)

        {:error, reason} ->
          Logger.error("Claude API error during classification: #{inspect(reason)}")
          # Fallback to heuristic classification on API failure
          fallback_classification(content)
      end
    end
  end

  defp build_classification_prompt(content) do
    # Truncate very long content for efficient processing
    truncated =
      if String.length(content) > 500 do
        String.slice(content, 0, 500) <> "..."
      else
        content
      end

    """
    Analyze if this text is meaningful human language suitable for content analysis.

    Text to analyze:
    ---
    #{truncated}
    ---

    Classification rules:
    1. VALID text must have:
       - Clear semantic meaning a human can understand
       - Recognizable words or coherent message
       - Some grammatical structure (doesn't need to be perfect)
       - Clear topic, intent, or purpose

    2. INVALID text includes:
       - Random characters or keyboard mashing (qwfqwfqw, asdfasdf)
       - Nonsensical character sequences
       - Pure noise without meaning
       - Text where intent cannot be determined

    3. BE CONSERVATIVE: When uncertain, classify as INVALID

    Respond with JSON only:
    {
      "valid": true/false,
      "confidence": 0.0-1.0,
      "failure_code": "nonsensical|too_short|noise|unclear_intent|null",
      "reason": "One sentence explanation"
    }

    Examples:
    - "I love this product" → valid=true, confidence=0.95
    - "qwfqwfqw afgegweg" → valid=false, confidence=0.1, failure_code="nonsensical"
    - "asfdasfasfasf" → valid=false, confidence=0.05, failure_code="noise"
    """
  end

  defp make_claude_request(prompt, api_key, retry_count \\ 0) do
    headers = [
      {"x-api-key", api_key},
      {"anthropic-version", "2023-06-01"},
      {"content-type", "application/json"}
    ]

    body = %{
      model: @claude_model,
      # Small response needed
      max_tokens: 200,
      # Low temperature for consistent classification
      temperature: 0.1,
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
        # Rate limit - wait and retry once with non-blocking delay
        receive do
        after
          1000 * (retry_count + 1) -> :ok
        end

        make_claude_request(prompt, api_key, retry_count + 1)

      {:ok, %{status: status, body: body}} ->
        {:error, "Claude API returned #{status}: #{inspect(body)}"}

      {:error, reason} ->
        if retry_count < @max_retries do
          # Non-blocking retry delay
          receive do
          after
            500 -> :ok
          end

          make_claude_request(prompt, api_key, retry_count + 1)
        else
          {:error, reason}
        end
    end
  end

  defp parse_classification_response(response) do
    try do
      # Extract the assistant's message content
      content = get_in(response, ["content", Access.at(0), "text"]) || ""

      # Try to parse JSON from the response
      case extract_json(content) do
        {:ok, parsed} ->
          {:ok, normalize_classification(parsed)}

        {:error, _} ->
          # If JSON parsing fails, use conservative default
          Logger.warning("Failed to parse Claude classification response as JSON")
          {:ok, invalid_response("unclear_intent", "Unable to classify with confidence", 0.3)}
      end
    rescue
      error ->
        Logger.error("Failed to parse Claude classification response: #{inspect(error)}")
        {:ok, invalid_response("unclear_intent", "Classification error occurred", 0.2)}
    end
  end

  defp extract_json(text) do
    # Find and extract JSON from the response
    case Regex.run(~r/\{[^{}]*(?:\{[^{}]*\}[^{}]*)*\}/s, text) do
      [json_str] ->
        Jason.decode(json_str)

      _ ->
        {:error, "No JSON found in response"}
    end
  end

  defp normalize_classification(parsed) do
    valid = parsed["valid"] == true
    confidence = get_float(parsed["confidence"], 0.5)

    # Apply conservative thresholds
    final_valid = valid && confidence >= 0.6

    # Determine failure code
    failure_code =
      if final_valid do
        nil
      else
        parsed["failure_code"] || determine_failure_code(confidence)
      end

    %{
      "valid" => final_valid,
      "confidence" => confidence,
      "failure_code" => failure_code,
      "reason" => parsed["reason"] || build_reason(final_valid, confidence)
    }
  end

  defp determine_failure_code(confidence) when confidence <= 0.2, do: "nonsensical"
  defp determine_failure_code(confidence) when confidence <= 0.4, do: "noise"
  defp determine_failure_code(_), do: "unclear_intent"

  defp build_reason(true, confidence) when confidence >= 0.8 do
    "Clear semantic content with high confidence"
  end

  defp build_reason(true, _confidence) do
    "Meaningful text detected"
  end

  defp build_reason(false, confidence) when confidence <= 0.2 do
    "Content appears to be random characters without meaning"
  end

  defp build_reason(false, _confidence) do
    "Unable to determine clear meaning or intent"
  end

  # Fallback heuristic classification when LLM is unavailable
  defp fallback_classification(content) do
    # Simple heuristic checks
    normalized = content |> String.downcase() |> String.replace(~r/[^a-z0-9\s]/, "")
    words = String.split(normalized, ~r/\s+/, trim: true)

    # Check for keyboard mashing patterns
    has_keyboard_mash = Enum.any?(words, &is_keyboard_mash?/1)

    # Check for repetitive patterns
    has_repetition = check_repetitive_pattern(normalized)

    # Check if words look like gibberish (no vowels, random consonants)
    word_count = Enum.count(words)
    gibberish_count = Enum.count(words, &looks_like_gibberish?/1)
    gibberish_ratio = if word_count > 0, do: gibberish_count / word_count, else: 0

    # Count recognizable words (very basic check)
    word_like_count = Enum.count(words, &(String.length(&1) >= 2 && String.length(&1) <= 20))
    word_ratio = if word_count > 0, do: word_like_count / word_count, else: 0

    # Check for common English words to boost confidence
    has_common_words = has_common_english_words?(words)

    cond do
      has_keyboard_mash ->
        {:ok, invalid_response("nonsensical", "Detected keyboard mashing patterns", 0.1)}

      has_repetition ->
        {:ok, invalid_response("noise", "Highly repetitive character patterns", 0.15)}

      gibberish_ratio > 0.5 ->
        {:ok,
         invalid_response("nonsensical", "Text appears to be random character combinations", 0.15)}

      word_ratio < 0.3 ->
        {:ok, invalid_response("nonsensical", "Too few recognizable word patterns", 0.2)}

      # Valid if has common words OR good word ratio with low gibberish
      (has_common_words || (word_ratio >= 0.7 && gibberish_ratio < 0.3)) && word_count >= 3 ->
        {:ok,
         %{
           "valid" => true,
           "confidence" => min(0.6 + word_ratio * 0.2, 0.8),
           "failure_code" => nil,
           "reason" => "Text contains recognizable word patterns"
         }}

      # Also valid if mostly good words and minimal gibberish
      word_ratio >= 0.8 && gibberish_ratio < 0.2 && word_count >= 2 ->
        {:ok,
         %{
           "valid" => true,
           "confidence" => 0.65,
           "failure_code" => nil,
           "reason" => "Text appears meaningful with good word structure"
         }}

      true ->
        # Conservative: mark uncertain cases as invalid with lower confidence
        {:ok, invalid_response("unclear_intent", "Unable to determine clear meaning", 0.25)}
    end
  end

  defp is_keyboard_mash?(word) do
    # Check for common keyboard mashing patterns
    patterns = [
      # qwerty row
      ~r/^[qwerty]{4,}$/,
      # home row
      ~r/^[asdfgh]{4,}$/,
      # bottom row
      ~r/^[zxcvbn]{4,}$/,
      # same character repeated
      ~r/^(.)\1{4,}$/,
      # left hand mashing
      ~r/^[qweasdzxc]{5,}$/,
      # right hand mashing
      ~r/^[yuiophjklnm]{5,}$/
    ]

    Enum.any?(patterns, &Regex.match?(&1, word))
  end

  defp check_repetitive_pattern(text) do
    # Check if text is highly repetitive (like "aaabbbccc" or "abcabcabc")
    if String.length(text) >= 6 do
      # Check for repeated substrings
      substring_length = div(String.length(text), 3)
      substring = String.slice(text, 0, substring_length)
      repeated = String.duplicate(substring, 3)
      # Check for single character repetition
      String.starts_with?(repeated, text) ||
        Regex.match?(~r/^(.)\1{5,}/, text)
    else
      false
    end
  end

  defp looks_like_gibberish?(word) do
    # Check if word looks like gibberish (lacks vowels or has unusual patterns)
    if String.length(word) < 3 do
      false
    else
      vowel_count =
        String.graphemes(word)
        |> Enum.count(&(&1 in ["a", "e", "i", "o", "u", "y"]))

      vowel_ratio = vowel_count / String.length(word)

      # Words with very few vowels are likely gibberish
      # Most English words have 30-40% vowels
      # Check for excessive consonant clusters (4+ consonants in a row)
      # Check for random-looking patterns
      vowel_ratio < 0.15 ||
        Regex.match?(~r/[^aeiou]{5,}/, word) ||
        (String.length(word) >= 5 && vowel_ratio < 0.2)
    end
  end

  defp has_common_english_words?(words) do
    # Check for common English words to boost confidence
    common_words =
      MapSet.new([
        "the",
        "be",
        "to",
        "of",
        "and",
        "a",
        "in",
        "that",
        "have",
        "i",
        "it",
        "for",
        "not",
        "on",
        "with",
        "he",
        "as",
        "you",
        "do",
        "at",
        "this",
        "but",
        "his",
        "by",
        "from",
        "they",
        "we",
        "say",
        "her",
        "she",
        "or",
        "an",
        "will",
        "my",
        "one",
        "all",
        "would",
        "there",
        "their",
        "what",
        "so",
        "up",
        "out",
        "if",
        "about",
        "who",
        "get",
        "which",
        "go",
        "me",
        "when",
        "make",
        "can",
        "like",
        "time",
        "no",
        "just",
        "him",
        "know",
        "take",
        "people",
        "into",
        "year",
        "your",
        "good",
        "some",
        "could",
        "them",
        "see",
        "other",
        "than",
        "then",
        "now",
        "look",
        "only",
        "come",
        "its",
        "over",
        "think",
        "also",
        "back",
        "after",
        "use",
        "two",
        "how",
        "our",
        "work",
        "first",
        "well",
        "way",
        "even",
        "new",
        "want",
        "because",
        "any",
        "these",
        "give",
        "day",
        "most",
        "us",
        "is",
        "was",
        "are",
        "been",
        "has",
        "had",
        "were",
        "said",
        "did",
        "getting",
        "made",
        "find",
        "where",
        "much",
        "too",
        "very",
        "still",
        "being",
        "going",
        "great",
        "love",
        "help",
        "best",
        "life",
        "world",
        "should",
        "really",
        "something",
        "right",
        "things",
        "need",
        "why"
      ])

    # Check if at least one common word exists
    Enum.any?(words, &MapSet.member?(common_words, &1))
  end

  defp invalid_response(failure_code, reason, confidence) do
    %{
      "valid" => false,
      "confidence" => confidence,
      "failure_code" => failure_code,
      "reason" => reason
    }
  end

  defp get_float(nil, default), do: default
  defp get_float(value, _default) when is_float(value), do: min(max(value, 0.0), 1.0)
  defp get_float(value, _default) when is_integer(value), do: min(max(value / 1, 0.0), 1.0)

  defp get_float(value, default) when is_binary(value) do
    case Float.parse(value) do
      {float_val, _} -> min(max(float_val, 0.0), 1.0)
      :error -> default
    end
  end

  defp get_float(_, default), do: default

  defp get_api_key do
    # Check multiple possible configuration sources
    System.get_env("CLAUDE_API_KEY") ||
      System.get_env("ANTHROPIC_API_KEY") ||
      Application.get_env(:sparkline, :claude_api_key) ||
      Application.get_env(:sparkline, :anthropic_api_key)
  end
end
