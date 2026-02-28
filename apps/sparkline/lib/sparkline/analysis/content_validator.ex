defmodule Sparkline.Analysis.ContentValidator do
  @moduledoc """
  Comprehensive content validation module for strict input filtering.

  This module provides a strict validation gate to prevent nonsensical or
  meaningless input from being processed by the analysis system. It combines
  multiple validation strategies including:

  - Pattern-based gibberish detection
  - Language coherence checking
  - Semantic meaning validation
  - Confidence scoring

  The validator is conservative by design - when in doubt, it marks content as invalid
  to prevent false positives (accepting garbage as valid content).
  """

  alias Sparkline.Analysis.NonsenseDetector

  @min_words 3
  @min_content_length 15
  @max_repetition_ratio 0.5
  @min_avg_word_length 2.5
  @max_avg_word_length 12

  # Common gibberish patterns
  @gibberish_patterns [
    # Only vowels
    ~r/^[aeiou]{10,}$/i,
    # Only consonants
    ~r/^[bcdfghjklmnpqrstvwxyz]{10,}$/i,
    # Same character repeated 6+ times
    ~r/^(\w)\1{5,}$/,
    # Short pattern repeated 5+ times (e.g., "abcabcabcabc")
    ~r/^([a-z]{1,3})\1{4,}$/i,
    # Only symbols
    ~r/^[^a-zA-Z0-9\s]{10,}$/,
    # Only 1-2 char "words"
    ~r/^(\w{1,2}\s*){15,}$/,
    # "test" repeated many times
    ~r/^(test\s*){5,}$/i,
    # "blah" repeated many times
    ~r/^(blah\s*){5,}$/i,
    # Lorem ipsum placeholder text (anywhere in text)
    ~r/(lorem\s+ipsum)/i,
    # Programming placeholders
    ~r/^(foo|bar|baz|qux|quux)/i
  ]

  # Patterns that indicate random keyboarding
  @keyboard_mash_patterns [
    ~r/asdf|qwer|zxcv|uiop|hjkl|bnm/i,
    ~r/1234|2345|3456|4567|5678|6789|7890/,
    ~r/abcd|bcde|cdef|defg|efgh|fghi/i,
    # Same letter 5+ times
    ~r/([a-z])\1{4,}/i,
    # Home row mashing
    ~r/^[jkl;asdf]+$/i,
    # Top row mashing
    ~r/^[qwerty]+$/i
  ]

  @doc """
  Validates content for semantic meaning and coherence.

  Returns {:ok, content} if valid, {:error, reason} if invalid.

  ## Examples

      iex> validate_content("This is meaningful content about AI")
      {:ok, %{
        content: "This is meaningful content about AI",
        confidence: 0.85,
        validation_details: %{...}
      }}

      iex> validate_content("asdfasdf")
      {:error, %{
        reason: :gibberish,
        confidence: 0.1,
        details: "Content appears to be keyboard mashing"
      }}
  """
  @spec validate_content(String.t()) :: {:ok, map()} | {:error, map()}
  def validate_content(nil), do: build_error_response(:empty_input, 0.0, "No content provided")
  def validate_content(""), do: build_error_response(:empty_input, 0.0, "No content provided")

  def validate_content(text) when is_binary(text) do
    trimmed = String.trim(text)

    # Quick rejection for obviously invalid input
    cond do
      String.length(trimmed) == 0 ->
        build_error_response(:empty_input, 0.0, "Content is empty or whitespace only")

      String.length(trimmed) < @min_content_length ->
        build_error_response(
          :too_short,
          0.1,
          "Content is too short to analyze (minimum #{@min_content_length} characters)"
        )

      true ->
        # Perform comprehensive validation
        perform_validation(trimmed)
    end
  end

  defp perform_validation(text) do
    validation_results = %{
      nonsense_check: check_nonsense_detector(text),
      gibberish_check: check_gibberish_patterns(text),
      keyboard_check: check_keyboard_mashing(text),
      word_analysis: analyze_word_structure(text),
      repetition_check: check_repetition(text),
      semantic_check: check_semantic_coherence(text),
      language_check: check_language_patterns(text)
    }

    confidence = calculate_confidence(validation_results)

    if confidence >= 0.6 do
      {:ok,
       %{
         content: text,
         confidence: confidence,
         validation_details: validation_results
       }}
    else
      reason = determine_failure_reason(validation_results)
      details = format_failure_details(validation_results, reason)
      build_error_response(reason, confidence, details)
    end
  end

  defp check_nonsense_detector(text) do
    case NonsenseDetector.detect(text) do
      {:ok, :valid} -> %{passed: true, score: 1.0}
      {:nonsense, reason} -> %{passed: false, score: 0.0, reason: reason}
    end
  end

  defp check_gibberish_patterns(text) do
    normalized = String.downcase(text)

    gibberish_detected =
      Enum.any?(@gibberish_patterns, fn pattern ->
        Regex.match?(pattern, normalized)
      end)

    %{
      passed: not gibberish_detected,
      score: if(gibberish_detected, do: 0.0, else: 1.0),
      patterns_matched: gibberish_detected
    }
  end

  defp check_keyboard_mashing(text) do
    normalized = String.downcase(text) |> String.replace(~r/\s+/, "")

    keyboard_detected =
      Enum.any?(@keyboard_mash_patterns, fn pattern ->
        Regex.match?(pattern, normalized)
      end)

    %{
      passed: not keyboard_detected,
      score: if(keyboard_detected, do: 0.0, else: 1.0),
      keyboard_pattern: keyboard_detected
    }
  end

  defp analyze_word_structure(text) do
    # Extract words (letters only)
    words =
      text
      |> String.downcase()
      |> String.replace(~r/[^a-z\s]/i, " ")
      |> String.split(~r/\s+/, trim: true)
      |> Enum.filter(&(String.length(&1) > 0))

    word_count = Enum.count(words)

    if word_count < @min_words do
      %{
        passed: false,
        score: 0.2,
        word_count: word_count,
        reason: "Too few words"
      }
    else
      unique_words = words |> Enum.uniq() |> Enum.count()
      unique_ratio = unique_words / word_count

      avg_word_length =
        if word_count > 0 do
          total_length = Enum.reduce(words, 0, &(String.length(&1) + &2))
          total_length / word_count
        else
          0
        end

      # Check for valid word patterns
      valid_words = Enum.count(words, &looks_like_real_word?/1)
      valid_ratio = valid_words / word_count

      score = calculate_word_score(unique_ratio, avg_word_length, valid_ratio)

      %{
        passed: score > 0.5,
        score: score,
        word_count: word_count,
        unique_words: unique_words,
        unique_ratio: unique_ratio,
        avg_word_length: avg_word_length,
        valid_word_ratio: valid_ratio
      }
    end
  end

  defp check_repetition(text) do
    # Split into tokens (words/chunks)
    tokens = String.split(text, ~r/\s+/, trim: true)

    token_count = Enum.count(tokens)

    if token_count < 2 do
      %{passed: true, score: 1.0, reason: "Too few tokens to check"}
    else
      # Check for repeated tokens
      token_frequencies = Enum.frequencies(tokens)
      max_frequency = token_frequencies |> Map.values() |> Enum.max()
      repetition_ratio = max_frequency / token_count

      # Check for repeated sequences
      sequence_repetition = check_sequence_repetition(text)

      passed = repetition_ratio < @max_repetition_ratio and not sequence_repetition

      %{
        passed: passed,
        score: if(passed, do: 1.0, else: 0.2),
        repetition_ratio: repetition_ratio,
        max_frequency: max_frequency,
        sequence_repetition: sequence_repetition
      }
    end
  end

  defp check_sequence_repetition(text) do
    # Check for patterns like "abc abc abc" or "test test test"
    normalized = String.downcase(text)

    # Check 2-4 word sequences
    words = String.split(normalized, ~r/\s+/, trim: true)

    word_count = Enum.count(words)

    case word_count do
      n when n < 4 ->
        false

      _n ->
        # Check if the text is just a repeated sequence
        check_repeated_sequence(words, 2) or
          check_repeated_sequence(words, 3) or
          check_repeated_sequence(words, 4)
    end
  end

  defp check_repeated_sequence(words, sequence_length) do
    word_count = Enum.count(words)

    if word_count >= sequence_length * 2 do
      chunks = Enum.chunk_every(words, sequence_length)
      first_chunk = List.first(chunks)
      chunk_count = Enum.count(chunks)

      # Check if all chunks are the same
      similar_chunks =
        Enum.count(chunks, fn chunk ->
          Enum.count(chunk) == sequence_length and chunk == first_chunk
        end)

      # If more than 60% of chunks are identical, it's repetitive
      similar_chunks / chunk_count > 0.6
    else
      false
    end
  end

  defp check_semantic_coherence(text) do
    # Basic semantic checks
    # Look for sentence-like structures, punctuation, capitalization patterns

    has_sentence_structure = String.match?(text, ~r/[.!?]/) or String.length(text) < 50
    has_capital_letters = String.match?(text, ~r/[A-Z]/)
    has_normal_spacing = not String.match?(text, ~r/\s{3,}/)

    # Check for common English words (basic vocabulary)
    common_words = ~w(the be to of and a in that have i it for not on with he as you do at
                      this but his by from they we say her she or an will my one all would there
                      their what so up out if about who get which go me when make can like time no
                      just him know take people into year your good some could them see other than
                      then now look only come its over think also back after use two how our work)

    words = text |> String.downcase() |> String.split(~r/\s+/, trim: true)
    common_word_count = Enum.count(words, &(&1 in common_words))

    word_count = Enum.count(words)
    has_common_words = common_word_count > 0
    common_word_ratio = if word_count > 0, do: common_word_count / word_count, else: 0

    score =
      calculate_semantic_score(
        has_sentence_structure,
        has_capital_letters,
        has_normal_spacing,
        has_common_words,
        common_word_ratio
      )

    %{
      passed: score > 0.4,
      score: score,
      sentence_structure: has_sentence_structure,
      capitalization: has_capital_letters,
      spacing: has_normal_spacing,
      common_words: has_common_words,
      common_word_ratio: common_word_ratio
    }
  end

  defp check_language_patterns(text) do
    # Check for natural language patterns
    # This is a simplified check - could be enhanced with NLP libraries

    # Check vowel/consonant distribution
    letters_only = String.replace(text, ~r/[^a-zA-Z]/, "") |> String.downcase()

    if String.length(letters_only) < 10 do
      %{passed: true, score: 0.5, reason: "Too short for language analysis"}
    else
      vowels = String.replace(letters_only, ~r/[^aeiou]/, "")

      vowel_ratio = String.length(vowels) / String.length(letters_only)

      # Natural English has roughly 38-40% vowels
      natural_vowel_ratio = vowel_ratio > 0.25 and vowel_ratio < 0.55

      # Check for bigram patterns (common letter pairs in English)
      has_common_bigrams = check_common_bigrams(letters_only)

      score = if natural_vowel_ratio and has_common_bigrams, do: 1.0, else: 0.3

      %{
        passed: natural_vowel_ratio and has_common_bigrams,
        score: score,
        vowel_ratio: vowel_ratio,
        natural_ratio: natural_vowel_ratio,
        common_bigrams: has_common_bigrams
      }
    end
  end

  defp check_common_bigrams(text) do
    common_bigrams = ~w(th he in er an re nd at on nt ha es st en ed to it ou ea hi is or)

    found_bigrams =
      Enum.count(common_bigrams, fn bigram ->
        String.contains?(text, bigram)
      end)

    found_bigrams >= 2
  end

  defp looks_like_real_word?(word) do
    len = String.length(word)

    cond do
      len < 2 or len > 15 ->
        false

      # Check for vowels and consonants
      true ->
        vowels = String.replace(word, ~r/[^aeiouy]/, "")
        vowel_count = String.length(vowels)
        consonant_count = len - vowel_count

        # Most real words have both vowels and consonants
        # with reasonable ratios
        vowel_count > 0 and
          consonant_count > 0 and
          vowel_count / len > 0.15 and
          vowel_count / len < 0.75
    end
  end

  defp calculate_word_score(unique_ratio, avg_length, valid_ratio) do
    unique_score =
      cond do
        unique_ratio < 0.2 -> 0.0
        unique_ratio < 0.4 -> 0.3
        unique_ratio < 0.6 -> 0.7
        true -> 1.0
      end

    length_score =
      cond do
        avg_length < @min_avg_word_length -> 0.2
        avg_length > @max_avg_word_length -> 0.3
        true -> 1.0
      end

    valid_score =
      cond do
        valid_ratio < 0.3 -> 0.0
        valid_ratio < 0.5 -> 0.4
        valid_ratio < 0.7 -> 0.7
        true -> 1.0
      end

    unique_score * 0.3 + length_score * 0.2 + valid_score * 0.5
  end

  defp calculate_semantic_score(sentence, caps, spacing, common, ratio) do
    base_score = 0.0

    base_score = if sentence, do: base_score + 0.2, else: base_score
    base_score = if caps, do: base_score + 0.1, else: base_score
    base_score = if spacing, do: base_score + 0.1, else: base_score
    base_score = if common, do: base_score + 0.3, else: base_score

    # Add bonus for common word ratio
    base_score + ratio * 0.3
  end

  defp calculate_confidence(results) do
    # Weight each check differently based on importance
    weights = %{
      nonsense_check: 0.25,
      gibberish_check: 0.20,
      keyboard_check: 0.15,
      word_analysis: 0.15,
      repetition_check: 0.10,
      semantic_check: 0.10,
      language_check: 0.05
    }

    total_score =
      Enum.reduce(results, 0.0, fn {key, result}, acc ->
        weight = Map.get(weights, key, 0.0)
        score = Map.get(result, :score, 0.0)
        acc + weight * score
      end)

    # Ensure confidence is between 0 and 1
    Float.round(min(max(total_score, 0.0), 1.0), 3)
  end

  defp determine_failure_reason(results) do
    # Priority order for failure reasons
    cond do
      not get_in(results, [:nonsense_check, :passed]) ->
        # Convert string reason to atom if needed - use existing atom or fallback to :nonsense
        reason = get_in(results, [:nonsense_check, :reason])

        if is_binary(reason) do
          try do
            String.to_existing_atom(reason)
          rescue
            ArgumentError -> :nonsense
          end
        else
          reason || :nonsense
        end

      not get_in(results, [:gibberish_check, :passed]) ->
        :gibberish

      not get_in(results, [:keyboard_check, :passed]) ->
        :keyboard_mashing

      not get_in(results, [:word_analysis, :passed]) ->
        :invalid_word_structure

      not get_in(results, [:repetition_check, :passed]) ->
        :excessive_repetition

      not get_in(results, [:semantic_check, :passed]) ->
        :no_semantic_meaning

      not get_in(results, [:language_check, :passed]) ->
        :unnatural_language

      true ->
        :low_confidence
    end
  end

  defp format_failure_details(results, reason) do
    case reason do
      :nonsense ->
        "Content detected as nonsense by initial screening"

      :gibberish ->
        "Content matches gibberish patterns (random characters, placeholder text)"

      :keyboard_mashing ->
        "Content appears to be keyboard mashing (qwerty, asdf patterns)"

      :invalid_word_structure ->
        word_data = Map.get(results, :word_analysis, %{})

        "Invalid word structure: #{Map.get(word_data, :word_count, 0)} words, " <>
          "#{Float.round(Map.get(word_data, :valid_word_ratio, 0) * 100, 1)}% valid words"

      :excessive_repetition ->
        rep_data = Map.get(results, :repetition_check, %{})

        "Excessive repetition detected: #{Float.round(Map.get(rep_data, :repetition_ratio, 0) * 100, 1)}% repetition"

      :no_semantic_meaning ->
        "Content lacks semantic meaning (no sentence structure or common words)"

      :unnatural_language ->
        "Content does not follow natural language patterns"

      :low_confidence ->
        "Overall confidence too low to process content"

      _ ->
        "Content failed validation: #{reason}"
    end
  end

  defp build_error_response(reason, confidence, details) do
    {:error,
     %{
       reason: reason,
       confidence: confidence,
       details: details,
       suggestion: get_suggestion(reason)
     }}
  end

  defp get_suggestion(reason) do
    case reason do
      :empty_input ->
        "Please provide some content to analyze"

      :too_short ->
        "Please provide more substantial content (at least 15 characters)"

      :gibberish ->
        "Please provide meaningful text in a natural language"

      :keyboard_mashing ->
        "Please provide real words instead of keyboard patterns"

      :invalid_word_structure ->
        "Please use complete words and sentences"

      :excessive_repetition ->
        "Please provide varied content without excessive repetition"

      :no_semantic_meaning ->
        "Please provide content with clear meaning and intent"

      :unnatural_language ->
        "Please use natural language with proper word formation"

      _ ->
        "Please provide clear, meaningful content for analysis"
    end
  end
end
