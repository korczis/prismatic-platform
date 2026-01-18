defmodule Sparkline.Analysis.NonsenseDetector do
  @moduledoc """
  Detects nonsense or low-information input content.

  This module identifies:
  - Keyboard mashing (e.g., "asdfasdf", "qwerty")
  - Repetitive characters (e.g., "bbbbbbb", "aaaaaaaa")
  - Too-short content (< 10 meaningful characters)
  - Random character sequences
  - Low entropy content
  """

  @min_meaningful_length 10
  # If 70%+ of chars are the same, it's nonsense
  @max_char_repeat_ratio 0.7
  # Need at least 15% unique characters
  @min_unique_char_ratio 0.15
  @keyboard_patterns ~w(qwerty asdf zxcv qwertyuiop asdfghjkl zxcvbnm 1234567890)

  @doc """
  Detects if input content appears to be nonsense or low-information.

  Returns {:ok, :valid} for valid content or {:nonsense, reason} for nonsense.
  """
  @spec detect(String.t()) :: {:ok, :valid} | {:nonsense, String.t()}
  def detect(nil), do: {:nonsense, "empty_input"}
  def detect(""), do: {:nonsense, "empty_input"}

  def detect(content) when is_binary(content) do
    # Normalize content for analysis
    normalized = content |> String.downcase() |> String.trim()
    content_length = String.length(normalized)

    cond do
      # Check for empty or whitespace-only
      normalized == "" ->
        {:nonsense, "empty_input"}

      # Check for too-short content (but check this AFTER repetitive check)
      content_length < @min_meaningful_length and not is_repetitive?(normalized) ->
        {:nonsense, "input_too_short"}

      # Check for repetitive characters (e.g., "bbbbbb") - even if short
      is_repetitive?(normalized) ->
        {:nonsense, "repetitive_characters"}

      # Check for keyboard mashing patterns
      contains_keyboard_mash?(normalized) ->
        {:nonsense, "keyboard_mashing"}

      # Check for low character diversity
      has_low_diversity?(normalized) ->
        {:nonsense, "low_character_diversity"}

      # Check for random character sequences (high entropy but no words)
      is_random_gibberish?(normalized) ->
        {:nonsense, "random_gibberish"}

      # Check length again if nothing else caught it
      content_length < @min_meaningful_length ->
        {:nonsense, "input_too_short"}

      true ->
        {:ok, :valid}
    end
  end

  # Private helper functions

  defp is_repetitive?(content) do
    chars = String.graphemes(content)
    total_chars = Enum.count(chars)

    # Count frequency of each character
    char_frequencies =
      chars
      |> Enum.frequencies()
      |> Map.values()

    # Find the most common character frequency
    max_frequency = Enum.max(char_frequencies, fn -> 0 end)

    # Check if any single character dominates
    max_frequency / total_chars > @max_char_repeat_ratio
  end

  defp contains_keyboard_mash?(content) do
    # Remove spaces for pattern matching
    no_spaces = String.replace(content, ~r/\s+/, "")

    # Check for keyboard patterns and their reverses
    Enum.any?(@keyboard_patterns, fn pattern ->
      String.contains?(no_spaces, pattern) or
        String.contains?(no_spaces, String.reverse(pattern))
    end) or has_repeated_short_sequence?(no_spaces)
  end

  # Detect repeated short sequences like "asfdasfasf" or "fdafdafda"
  defp has_repeated_short_sequence?(content) do
    # Check for 3-5 character sequences repeated 2+ times
    content_length = String.length(content)

    # Only check if content is long enough
    if content_length >= 6 do
      Enum.any?(3..5, fn seq_length ->
        # Try all possible starting positions
        Enum.any?(0..(content_length - seq_length), fn start_pos ->
          sequence = String.slice(content, start_pos, seq_length)
          # Count how many times this sequence appears
          count = count_occurrences(content, sequence)
          # If it appears 2+ times and covers significant portion, it's keyboard mashing
          count >= 2 and count * seq_length >= content_length * 0.6
        end)
      end)
    else
      false
    end
  end

  defp count_occurrences(string, pattern) do
    string
    |> String.graphemes()
    |> Enum.chunk_every(String.length(pattern), 1, :discard)
    |> Enum.map(&Enum.join/1)
    |> Enum.count(&(&1 == pattern))
  end

  defp has_low_diversity?(content) do
    # Remove spaces for analysis
    no_spaces = String.replace(content, ~r/\s+/, "")
    chars = String.graphemes(no_spaces)
    total_chars = Enum.count(chars)
    unique_chars = chars |> Enum.uniq() |> Enum.count()

    # Skip diversity check for longer texts (> 200 chars) that likely contain real words
    # Longer texts naturally have lower character diversity due to letter frequency
    if total_chars > 200 do
      # For long text, check if it has reasonable word structure instead
      # If it has words that look legitimate, don't flag as low diversity
      letters_only = String.replace(content, ~r/[^a-z\s]/, "")
      words = String.split(letters_only, ~r/\s+/, trim: true)

      # If we have multiple words and some look valid, it's probably legitimate
      valid_words = Enum.filter(words, &looks_like_word?/1)
      word_count = Enum.count(words)
      valid_word_count = Enum.count(valid_words)

      # Only flag as low diversity if we have very few valid-looking words
      # (less than 30% valid words indicates possible nonsense)
      word_count > 0 and valid_word_count / word_count < 0.3
    else
      # For shorter texts, use the original character diversity check
      # but with a slightly more lenient threshold for medium-length texts
      threshold =
        cond do
          # More lenient for 100-200 chars
          total_chars > 100 -> 0.10
          # Slightly lenient for 50-100 chars
          total_chars > 50 -> 0.12
          # Original 0.15 for short text
          true -> @min_unique_char_ratio
        end

      total_chars > 0 and unique_chars / total_chars < threshold
    end
  end

  defp is_random_gibberish?(content) do
    # Check if it's random characters without recognizable words
    # Simple heuristic: check for common English words or letter patterns

    # Remove all non-letter characters for word analysis
    letters_only = String.replace(content, ~r/[^a-z\s]/, "")
    words = String.split(letters_only, ~r/\s+/, trim: true)

    # Check if we have any words that look like real words
    # (at least 2 vowels and consonants in reasonable patterns)
    valid_words = Enum.filter(words, &looks_like_word?/1)

    # If less than 10% of "words" look valid AND we have multiple words, it's likely gibberish
    # (more lenient threshold to avoid false positives)
    total_words = Enum.count(words)
    valid_word_count = Enum.count(valid_words)

    total_words > 3 and valid_word_count / total_words < 0.1
  end

  defp looks_like_word?(word) do
    # Simple heuristic: word should have vowels and consonants
    vowels = ~w(a e i o u y)

    # Too short or too long to be a word
    word_length = String.length(word)

    if word_length < 2 or word_length > 20 do
      false
    else
      chars = String.graphemes(word)
      vowel_count = Enum.count(chars, &(&1 in vowels))
      consonant_count = word_length - vowel_count

      # Should have both vowels and consonants
      # Reasonable vowel ratio (between 20% and 70%)
      vowel_count > 0 and consonant_count > 0 and
        vowel_count / word_length > 0.2 and vowel_count / word_length < 0.7
    end
  end

  @doc """
  Generates an interpretation message for nonsense input.
  """
  @spec get_nonsense_interpretation(String.t()) :: map()
  def get_nonsense_interpretation(reason) do
    %{
      headline: get_nonsense_headline(reason),
      what_is_happening: get_nonsense_description(reason),
      why_this_limits: "Content lacks substantive information for meaningful analysis",
      summary: "Please provide actual content with real words and meaning for analysis"
    }
  end

  defp get_nonsense_headline(reason) do
    case reason do
      "empty_input" -> "No content provided"
      "input_too_short" -> "Content too brief for analysis"
      "repetitive_characters" -> "Repetitive character pattern detected"
      "keyboard_mashing" -> "Keyboard mashing detected"
      "low_character_diversity" -> "Insufficient character variety"
      "random_gibberish" -> "Random character sequence detected"
      _ -> "Invalid input detected"
    end
  end

  defp get_nonsense_description(reason) do
    case reason do
      "empty_input" ->
        "The input appears to be empty or contains only whitespace"

      "input_too_short" ->
        "The input contains fewer than 10 meaningful characters"

      "repetitive_characters" ->
        "The input consists primarily of repeated characters (e.g., 'bbbbb')"

      "keyboard_mashing" ->
        "The input appears to be random keyboard strikes (e.g., 'asdfqwer')"

      "low_character_diversity" ->
        "The input uses too few unique characters to convey meaning"

      "random_gibberish" ->
        "The input appears to be random characters without recognizable words"

      _ ->
        "The input does not contain meaningful content for analysis"
    end
  end
end
