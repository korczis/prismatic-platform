defmodule PrismaticCore.Lang.TermMatcher.PropertyTest do
  @moduledoc """
  Property-based tests for whole-word lexicon matching using StreamData.

  Verifies the invariants the analysers rely on:
  - Determinism: the same text and lexicon always give the same answer
  - Folding: normalisation is idempotent and matching is diacritics-insensitive
  - Word boundaries: a term never matches inside a longer word
  - Stems: a `*` term matches word starts only, and never loses a whole-word match
  - Round-trip: every token of a text is found in that text
  - Support bounds: coverage stays a ratio and counts stay bounded by the lexicon
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.Lang.TermMatcher

  # ============================================================================
  # Generators
  # ============================================================================

  @accents ~w(á č ď é ě í ň ó ř š ť ú ů ý ž)
  @separators [" ", ", ", ". ", "\n", " - ", "! ", "? "]

  defp word do
    string([?a..?z], min_length: 1, max_length: 8)
  end

  defp accented_word do
    gen all(
          base <- string([?a..?z], min_length: 1, max_length: 5),
          accent <- member_of(@accents),
          tail <- string([?a..?z], max_length: 4)
        ) do
      base <> accent <> tail
    end
  end

  defp any_word do
    one_of([word(), accented_word()])
  end

  defp text do
    gen all(
          words <- list_of(any_word(), min_length: 1, max_length: 12),
          separators <- list_of(member_of(@separators), length: length(words))
        ) do
      words
      |> Enum.zip(separators)
      |> Enum.map_join(fn {w, s} -> w <> s end)
      |> String.trim()
    end
  end

  defp lexicon do
    list_of(any_word(), min_length: 1, max_length: 8)
  end

  # ============================================================================
  # Determinism
  # ============================================================================

  property "matched_terms/3 is deterministic" do
    check all(text <- text(), terms <- lexicon()) do
      assert TermMatcher.matched_terms(text, terms) == TermMatcher.matched_terms(text, terms)
    end
  end

  property "a compiled lexicon answers exactly like the raw list" do
    check all(text <- text(), terms <- lexicon()) do
      compiled = TermMatcher.compile(terms)

      assert TermMatcher.matched_terms(text, compiled) ==
               TermMatcher.matched_terms(text, terms)
    end
  end

  # ============================================================================
  # Normalisation
  # ============================================================================

  property "fold/1 is idempotent" do
    check all(raw <- any_word()) do
      once = TermMatcher.fold(raw)
      assert TermMatcher.fold(once) == once
    end
  end

  property "normalize/2 is idempotent" do
    check all(raw <- text()) do
      once = TermMatcher.normalize(raw)
      assert TermMatcher.normalize(once) == once
    end
  end

  property "folding leaves no combining marks behind" do
    check all(raw <- accented_word()) do
      refute TermMatcher.fold(raw) =~ ~r/[\x{0300}-\x{036F}]/u
    end
  end

  property "matching ignores diacritics in either direction" do
    check all(raw <- accented_word()) do
      folded = TermMatcher.fold(raw)

      assert TermMatcher.contains_term?(raw, folded)
      assert TermMatcher.contains_term?(folded, raw)
    end
  end

  # ============================================================================
  # Word boundaries
  # ============================================================================

  property "a term never matches inside a longer word" do
    check all(base <- any_word(), suffix <- word()) do
      refute TermMatcher.contains_term?(base <> suffix <> "x", base)
    end
  end

  property "a term never matches when a word character precedes it" do
    check all(prefix <- word(), base <- any_word()) do
      refute TermMatcher.contains_term?("x" <> prefix <> base, base)
    end
  end

  # ============================================================================
  # Stems
  # ============================================================================

  property "a stem matches every word that starts with it" do
    check all(base <- any_word(), suffix <- word()) do
      assert TermMatcher.contains_term?(base <> suffix, base <> "*")
    end
  end

  property "a stem never matches when a word character precedes it" do
    check all(prefix <- word(), base <- any_word()) do
      # "0" rather than "x": a stem may legitimately start with "x" and would then
      # match the leading word boundary, which is correct behaviour, not a violation
      refute TermMatcher.contains_term?("0" <> prefix <> base, base <> "*")
    end
  end

  property "every whole-word match is also a stem match" do
    check all(raw <- text(), terms <- lexicon()) do
      whole = raw |> TermMatcher.matched_terms(terms) |> MapSet.new()

      stems =
        raw
        |> TermMatcher.matched_terms(Enum.map(terms, &(&1 <> "*")))
        |> MapSet.new(&String.trim_trailing(&1, "*"))

      assert MapSet.subset?(whole, stems)
    end
  end

  # ============================================================================
  # Round-trip
  # ============================================================================

  property "every token of a text is found in that text" do
    check all(raw <- text()) do
      for token <- TermMatcher.tokenize(raw) do
        assert TermMatcher.contains_term?(raw, token),
               "token #{inspect(token)} not found in #{inspect(raw)}"
      end
    end
  end

  property "tokenize/2 yields only word characters" do
    check all(raw <- text()) do
      for token <- TermMatcher.tokenize(raw) do
        assert token =~ ~r/\A[\p{L}\p{N}_]+\z/u
      end
    end
  end

  # ============================================================================
  # Bounds
  # ============================================================================

  property "count_terms/3 never exceeds the number of distinct terms" do
    check all(raw <- text(), terms <- lexicon()) do
      distinct = terms |> Enum.map(&TermMatcher.normalize/1) |> Enum.uniq() |> length()
      count = TermMatcher.count_terms(raw, terms)

      assert count >= 0
      assert count <= distinct
    end
  end

  property "matched_terms/3 returns a subset of the lexicon without duplicates" do
    check all(raw <- text(), terms <- lexicon()) do
      normalized = terms |> MapSet.new(&TermMatcher.normalize/1)
      matched = TermMatcher.matched_terms(raw, terms)

      assert Enum.uniq(matched) == matched
      assert Enum.all?(matched, &MapSet.member?(normalized, &1))
    end
  end

  property "coverage/3 stays a ratio bounded by the corpus size" do
    check all(documents <- list_of(text(), max_length: 10), terms <- lexicon()) do
      support = TermMatcher.coverage(documents, terms)

      assert support.documents == length(documents)
      assert support.matched_documents <= support.documents
      assert support.ratio >= 0.0
      assert support.ratio <= 1.0
    end
  end

  property "coverage/3 agrees with matched_terms/3 document by document" do
    check all(documents <- list_of(text(), min_length: 1, max_length: 8), terms <- lexicon()) do
      expected = Enum.count(documents, &(TermMatcher.matched_terms(&1, terms) != []))

      assert TermMatcher.coverage(documents, terms).matched_documents == expected
    end
  end
end
