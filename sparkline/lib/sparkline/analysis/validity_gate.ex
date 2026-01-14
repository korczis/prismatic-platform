defmodule Sparkline.Analysis.ValidityGate do
  @moduledoc """
  INPUT VALIDITY GATE - Bulletproof input validation system.

  Prevents nonsensical inputs from reaching analysis engine and consuming credits.
  Uses deterministic heuristics first, falls back to LLM classifier only when suspicious.

  ## Architecture
  - Layer 1: Deterministic validation (fast, cheap)
  - Layer 2: Advanced heuristics (pattern detection)
  - Layer 3: LLM classifier (only for suspicious content)

  ## Credit Protection
  - Invalid inputs rejected BEFORE credit consumption
  - No analysis engine invocation for invalid content
  """

  require Logger
  alias Sparkline.Analysis.Input

  # Validation result types
  @type validation_result ::
    {:ok, :valid} |
    {:invalid, validation_error}

  @type validation_error :: %{
    failure_code: failure_code,
    reason: String.t(),
    confidence: float(),
    layer: :deterministic | :heuristic | :llm
  }

  @type failure_code ::
    :nonsensical |
    :too_short |
    :noise |
    :unclear_intent |
    :empty |
    :keyboard_mash |
    :repetitive |
    :random_characters |
    :escape_sequences |
    :malformed_encoding

  # Minimum content requirements
  @min_meaningful_length 3  # Reduced from 10 to allow short but valid queries like "help", "viral"
  @min_word_count 1  # Reduced from 2 to allow single meaningful words
  @min_unique_chars_ratio 0.15
  @max_repetition_ratio 0.7

  # Keyboard patterns
  @keyboard_patterns [
    "qwerty", "asdf", "zxcv", "qwertyuiop", "asdfghjkl", "zxcvbnm",
    "1234567890", "abcdefgh", "12345", "qwer", "asdfg"
  ]

  # Common short but valid queries/commands - always allow these
  @valid_short_queries [
    "help", "test", "viral", "stats", "post", "time", "best",
    "analyze", "check", "score", "trend", "tips", "seo",
    "ai", "go", "new", "idea", "edit", "fix", "run",
    # Common abbreviations and codes
    "lol", "wtf", "omg", "404", "api", "url", "seo", "roi",
    # Numbers that might be meaningful
    "200", "301", "403", "500",
    # Additional common short terms
    "it", "uk", "us", "eu", "faq", "pdf", "csv", "xml", "json"
  ]

  # Escape sequence patterns
  @escape_patterns ~r/\\[nrtbfv\\'"0-7xu]|\\x[0-9a-fA-F]{2}|\\u[0-9a-fA-F]{4}|\\U[0-9a-fA-F]{8}/

  @doc """
  Validates input content through multi-layer validation gate.

  Returns {:ok, :valid} for valid content or {:invalid, error} for invalid.

  ## Process
  1. Deterministic checks (empty, too short, patterns)
  2. Advanced heuristics (semantic analysis)
  3. LLM classifier (only if suspicious)
  """
  @spec validate(Input.t() | String.t()) :: validation_result()
  def validate(%Input{input_type: :image}), do: {:ok, :valid}

  def validate(%Input{content: content}) when is_binary(content) do
    validate(content)
  end

  def validate(content) when is_binary(content) do
    # Check whitelist first - if it's a known valid short query, skip all other checks
    normalized = content |> String.trim() |> String.downcase()
    if normalized in @valid_short_queries do
      {:ok, :valid}
    else
      # Layer 1: Deterministic validation
      with {:ok, :valid} <- validate_deterministic(content),
           # Layer 2: Advanced heuristics
           {:ok, :valid} <- validate_heuristic(content),
           # Layer 3: LLM only if still suspicious
           {:ok, :valid} <- validate_llm_if_suspicious(content) do
        {:ok, :valid}
      else
        {:invalid, _} = error -> error
      end
    end
  end

  def validate(_), do: {:invalid, %{
    failure_code: :empty,
    reason: "No content provided",
    confidence: 1.0,
    layer: :deterministic
  }}

  # ============================================================================
  # LAYER 1: DETERMINISTIC VALIDATION (Fast, Cheap)
  # ============================================================================

  defp validate_deterministic(content) do
    trimmed = String.trim(content)

    cond do
      # Empty or whitespace
      trimmed == "" ->
        {:invalid, %{
          failure_code: :empty,
          reason: "Empty or whitespace-only content",
          confidence: 1.0,
          layer: :deterministic
        }}

      # Too short (whitelist already checked in main validate function)
      String.length(trimmed) < @min_meaningful_length ->
        {:invalid, %{
          failure_code: :too_short,
          reason: "Content too short (< #{@min_meaningful_length} chars)",
          confidence: 1.0,
          layer: :deterministic
        }}

      # Contains only escape sequences
      contains_only_escape_sequences?(trimmed) ->
        {:invalid, %{
          failure_code: :escape_sequences,
          reason: "Content consists primarily of escape sequences",
          confidence: 0.95,
          layer: :deterministic
        }}

      # Keyboard mashing patterns
      contains_keyboard_mash?(trimmed) ->
        {:invalid, %{
          failure_code: :keyboard_mash,
          reason: "Keyboard mashing pattern detected",
          confidence: 0.9,
          layer: :deterministic
        }}

      # Highly repetitive
      is_highly_repetitive?(trimmed) ->
        {:invalid, %{
          failure_code: :repetitive,
          reason: "Highly repetitive character pattern",
          confidence: 0.95,
          layer: :deterministic
        }}

      # Low character diversity
      has_low_diversity?(trimmed) ->
        {:invalid, %{
          failure_code: :noise,
          reason: "Insufficient character diversity",
          confidence: 0.85,
          layer: :deterministic
        }}

      true ->
        {:ok, :valid}
    end
  end

  # ============================================================================
  # LAYER 2: ADVANCED HEURISTICS (Pattern Analysis)
  # ============================================================================

  defp validate_heuristic(content) do
    normalized = content |> String.downcase() |> String.trim()

    cond do
      # No recognizable words
      !has_recognizable_words?(normalized) ->
        {:invalid, %{
          failure_code: :unclear_intent,
          reason: "No recognizable words found",
          confidence: 0.75,
          layer: :heuristic
        }}

      # Random character sequences
      is_random_gibberish?(normalized) ->
        {:invalid, %{
          failure_code: :random_characters,
          reason: "Random character sequence without semantic meaning",
          confidence: 0.8,
          layer: :heuristic
        }}

      # Malformed encoding patterns
      has_malformed_encoding?(normalized) ->
        {:invalid, %{
          failure_code: :malformed_encoding,
          reason: "Malformed or corrupted encoding detected",
          confidence: 0.85,
          layer: :heuristic
        }}

      true ->
        {:ok, :valid}
    end
  end

  # ============================================================================
  # LAYER 3: LLM CLASSIFIER (Only for Suspicious Content)
  # ============================================================================

  defp validate_llm_if_suspicious(content) do
    # Calculate suspicion score based on soft signals
    suspicion_score = calculate_suspicion_score(content)

    if suspicion_score > 0.5 do
      # Trigger LLM classification
      case classify_with_llm(content) do
        {:ok, %{"valid" => true, "confidence" => conf}} when conf >= 0.6 ->
          {:ok, :valid}

        {:ok, %{"valid" => false, "confidence" => conf, "failure_code" => code_str, "reason" => reason}} ->
          # Convert string failure_code to atom
          code = case code_str do
            "nonsensical" -> :nonsensical
            "too_short" -> :too_short
            "noise" -> :noise
            "unclear_intent" -> :unclear_intent
            _ -> :unclear_intent
          end

          {:invalid, %{
            failure_code: code,
            reason: reason,
            confidence: conf,
            layer: :llm
          }}

        {:error, _} ->
          # LLM failure - be conservative, mark as invalid
          {:invalid, %{
            failure_code: :unclear_intent,
            reason: "Content validation uncertain",
            confidence: 0.5,
            layer: :llm
          }}
      end
    else
      {:ok, :valid}
    end
  end

  @doc """
  LLM Classifier for content validation.

  Returns JSON: {
    "valid": boolean,
    "confidence": 0.0-1.0,
    "failure_code": "nonsensical|too_short|noise|unclear_intent|null",
    "reason": "short explanation"
  }

  Conservative approach: when unsure, marks as INVALID.
  """
  @spec classify_with_llm(String.t()) :: {:ok, map()} | {:error, term()}
  def classify_with_llm(content) do
    _prompt = """
    Classify if this content has meaningful semantic content that can be analyzed.

    INVALID if: no semantic meaning, random letters, keyboard patterns, escape sequences, single tokens without spaces
    VALID if: a human can understand the topic/intent

    Be CONSERVATIVE: when unsure, return INVALID.

    Content: "#{String.slice(content, 0, 500)}"

    Return ONLY JSON:
    {
      "valid": boolean,
      "confidence": 0.0-1.0,
      "failure_code": "nonsensical|too_short|noise|unclear_intent|null",
      "reason": "short sentence"
    }

    Confidence: invalid <= 0.3, valid >= 0.6
    """

    # Use the dedicated LLM classifier module
    alias Sparkline.Analysis.LLMTextClassifier
    LLMTextClassifier.classify(content)
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp contains_only_escape_sequences?(content) do
    cleaned = Regex.replace(@escape_patterns, content, "")
    String.trim(cleaned) == "" or String.length(cleaned) < 3
  end

  defp contains_keyboard_mash?(content) do
    normalized = String.replace(content, ~r/\s+/, "")

    Enum.any?(@keyboard_patterns, fn pattern ->
      String.contains?(normalized, pattern) or
      String.contains?(normalized, String.reverse(pattern))
    end) or has_repeated_short_sequence?(normalized)
  end

  defp has_repeated_short_sequence?(content) do
    len = String.length(content)

    if len >= 6 do
      Enum.any?(2..4, fn seq_len ->
        Enum.any?(0..(len - seq_len), fn start ->
          sequence = String.slice(content, start, seq_len)
          occurrences = count_pattern_occurrences(content, sequence)
          occurrences >= 3 and occurrences * seq_len >= len * 0.6
        end)
      end)
    else
      false
    end
  end

  defp count_pattern_occurrences(string, pattern) do
    string
    |> String.graphemes()
    |> Enum.chunk_every(String.length(pattern), 1, :discard)
    |> Enum.map(&Enum.join/1)
    |> Enum.count(&(&1 == pattern))
  end

  defp is_highly_repetitive?(content) do
    chars = String.graphemes(content)
    total = length(chars)

    if total > 0 do
      frequencies = Enum.frequencies(chars)
      max_freq = frequencies |> Map.values() |> Enum.max(fn -> 0 end)
      max_freq / total > @max_repetition_ratio
    else
      false
    end
  end

  defp has_low_diversity?(content) do
    no_spaces = String.replace(content, ~r/\s+/, "")
    chars = String.graphemes(no_spaces)
    total = length(chars)
    unique = chars |> Enum.uniq() |> length()

    total > 0 and unique / total < @min_unique_chars_ratio
  end

  defp has_recognizable_words?(content) do
    # Extract potential words (letters only)
    words =
      content
      |> String.replace(~r/[^a-z\s]/i, " ")
      |> String.split(~r/\s+/, trim: true)
      |> Enum.filter(&(String.length(&1) >= 2))

    # For very short content, be more lenient
    if String.length(content) <= 10 do
      # Short inputs just need at least one word-like token
      length(words) >= 1
    else
      # Longer content needs at least minimum word count with valid structure
      if length(words) >= @min_word_count do
        # Check if any words look valid
        valid_words = Enum.filter(words, &looks_like_word?/1)
        length(valid_words) >= 1
      else
        false
      end
    end
  end

  defp looks_like_word?(word) do
    len = String.length(word)

    if len >= 2 and len <= 20 do
      chars = String.graphemes(String.downcase(word))
      vowels = ["a", "e", "i", "o", "u", "y"]
      vowel_count = Enum.count(chars, &(&1 in vowels))

      # Has both vowels and consonants with reasonable ratio
      vowel_count > 0 and vowel_count < len and
        vowel_count / len > 0.15 and vowel_count / len < 0.75
    else
      false
    end
  end

  defp is_random_gibberish?(content) do
    words =
      content
      |> String.replace(~r/[^a-z\s]/i, " ")
      |> String.split(~r/\s+/, trim: true)

    total_words = length(words)
    valid_words = Enum.count(words, &looks_like_word?/1)

    total_words > 3 and valid_words / total_words < 0.25
  end

  defp has_malformed_encoding?(content) do
    # Check for common encoding artifacts
    # Control characters (except common whitespace)
    has_control_chars = String.contains?(content, [<<0>>, <<1>>, <<2>>, <<3>>, <<4>>, <<5>>, <<6>>, <<7>>, <<8>>])

    # Replacement character
    has_replacement = String.contains?(content, "�")

    # Check for unusually high concentration of non-ASCII
    graphemes = String.graphemes(content)
    non_ascii_count = Enum.count(graphemes, fn char ->
      case String.to_charlist(char) do
        [codepoint] -> codepoint > 127
        _ -> true  # Multi-byte sequences
      end
    end)

    total_length = length(graphemes)
    high_non_ascii = total_length > 5 and non_ascii_count / total_length > 0.8

    has_control_chars or has_replacement or high_non_ascii
  end

  defp calculate_suspicion_score(content) do
    signals = [
      {String.length(content) < 20, 0.3},
      {String.length(content) < 50, 0.2},
      {Regex.match?(~r/^[^aeiou]+$/i, String.slice(content, 0, 20)), 0.3},
      {Regex.match?(~r/[^a-zA-Z0-9\s]{5,}/, content), 0.2},
      {!Regex.match?(~r/\s/, content) and String.length(content) > 20, 0.2}
    ]

    signals
    |> Enum.filter(fn {condition, _} -> condition end)
    |> Enum.map(fn {_, score} -> score end)
    |> Enum.sum()
    |> min(1.0)
  end

  # ============================================================================
  # PUBLIC API HELPERS
  # ============================================================================

  @doc """
  Formats validation error for API response.
  """
  @spec format_error(validation_error()) :: map()
  def format_error(%{failure_code: code, reason: reason, confidence: conf, layer: layer}) do
    %{
      code: "invalid_content",
      message: get_user_message(code),
      details: %{
        failure_code: code,
        reason: reason,
        confidence: Float.round(conf, 2),
        validation_layer: layer,
        suggestion: get_suggestion(code)
      }
    }
  end

  defp get_user_message(code) do
    case code do
      :empty -> "No content provided for analysis"
      :too_short -> "Content is too short for meaningful analysis"
      :nonsensical -> "Content does not contain meaningful information"
      :keyboard_mash -> "Input appears to be random keyboard input"
      :repetitive -> "Content consists of repetitive characters"
      :noise -> "Input lacks sufficient variety for analysis"
      :unclear_intent -> "Cannot determine the intent of the content"
      :random_characters -> "Content appears to be random characters"
      :escape_sequences -> "Content consists primarily of escape sequences"
      :malformed_encoding -> "Content contains malformed or corrupted text"
      _ -> "Content is not suitable for analysis"
    end
  end

  defp get_suggestion(code) do
    case code do
      :empty -> "Please provide actual content to analyze"
      :too_short -> "Add more descriptive content (minimum 10 characters)"
      :nonsensical -> "Provide meaningful text with actual words and clear intent"
      :keyboard_mash -> "Enter real content instead of random keystrokes"
      :repetitive -> "Use varied, meaningful text instead of repeated characters"
      :noise -> "Include actual words and sentences"
      :unclear_intent -> "Clarify your message with complete words and thoughts"
      :random_characters -> "Use real words instead of random characters"
      :escape_sequences -> "Provide actual text content, not code or escape sequences"
      :malformed_encoding -> "Check your text encoding and try again"
      _ -> "Please provide meaningful content with actual words and clear intent"
    end
  end

  @doc """
  Test function for the example input.
  """
  def test_example do
    validate("lknklndsgklfnsů\\d?")
  end
end