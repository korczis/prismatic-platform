defmodule PrismaticCore.Lang.TermMatcherTest do
  @moduledoc """
  Unit tests for whole-word lexicon matching.

  Includes the regression test for the substring-matching defect: lexicon counters built
  on `String.contains?/2` match a term inside longer words, which for the Czech negation
  `"ne"` fires in almost every sentence and inverts sentiment scores.
  """

  use ExUnit.Case, async: true

  alias PrismaticCore.Lang.TermMatcher

  doctest PrismaticCore.Lang.TermMatcher

  describe "fold/1" do
    test "strips Czech diacritics and leaves the base letters" do
      assert TermMatcher.fold("příliš žluťoučký kůň") == "prilis zlutoucky kun"
    end

    test "leaves text without diacritics untouched" do
      assert TermMatcher.fold("k8s auth lab") == "k8s auth lab"
    end

    test "is idempotent" do
      once = TermMatcher.fold("nezaplacené")
      assert TermMatcher.fold(once) == once
    end
  end

  describe "normalize/2" do
    test "downcases and folds by default" do
      assert TermMatcher.normalize("Nezaplacené FAKTURY") == "nezaplacene faktury"
    end

    test "keeps diacritics when folding is disabled" do
      assert TermMatcher.normalize("Nezaplacené", fold: false) == "nezaplacené"
    end
  end

  describe "tokenize/2" do
    test "splits on punctuation and whitespace" do
      assert TermMatcher.tokenize("Ahoj, jak se máš?") == ["ahoj", "jak", "se", "mas"]
    end

    test "keeps digits and underscores inside tokens" do
      assert TermMatcher.tokenize("deploy k8s_prod v2") == ["deploy", "k8s_prod", "v2"]
    end

    test "returns an empty list for text without word characters" do
      assert TermMatcher.tokenize(" -- ?! ") == []
    end
  end

  describe "contains_term?/3" do
    test "matches a standalone word" do
      assert TermMatcher.contains_term?("ne, to nejde", "ne")
    end

    test "matches across diacritics in either direction" do
      assert TermMatcher.contains_term?("faktura je nezaplacena", "nezaplacená")
      assert TermMatcher.contains_term?("faktura je nezaplacená", "nezaplacena")
    end

    test "matches a multi-word term across a line break" do
      assert TermMatcher.contains_term?("udelame to za kazdou\ncenu", "za kazdou cenu")
    end

    test "does not match a prefix of a longer word" do
      refute TermMatcher.contains_term?("nezaplacenami", "nezaplacena")
    end

    test "does not match across a word boundary in a multi-word term" do
      refute TermMatcher.contains_term?("za kazdoucenu", "za kazdou cenu")
    end
  end

  describe "matched_terms/3" do
    test "returns distinct terms in lexicon order" do
      assert TermMatcher.matched_terms("krize a podvod", ~w(krize podvod zisk)) ==
               ["krize", "podvod"]
    end

    test "returns a term once even when it occurs repeatedly" do
      assert TermMatcher.matched_terms("krize, krize, krize", ~w(krize)) == ["krize"]
    end

    test "returns an empty list when nothing fires" do
      assert TermMatcher.matched_terms("ahoj", ~w(krize podvod)) == []
    end
  end

  describe "count_terms/3 — regression: substring matching inverted sentiment" do
    test "the negation 'ne' does not fire inside longer Czech words" do
      # Every one of these contains "ne" as a substring. String.contains?/2 counted all
      # four, the negation branch triggered, and a neutral sentence scored as negative.
      for text <- ["nemuze to byt", "ozvu se nejdriv zitra", "z jedne strany", "nejsem tam"] do
        assert TermMatcher.count_terms(text, ["ne"]) == 0,
               "expected no negation match in #{inspect(text)}"
      end
    end

    test "the negation 'ne' still fires when it stands alone" do
      assert TermMatcher.count_terms("ne, dnes ne", ["ne"]) == 1
    end

    test "counts distinct terms rather than occurrences" do
      assert TermMatcher.count_terms("krize a zase krize", ~w(krize zase)) == 2
    end
  end

  describe "coverage/3" do
    test "reports the share of documents the lexicon reaches" do
      documents = ["krize v firme", "ahoj", "cau", "jj"]

      assert %{documents: 4, matched_documents: 1, ratio: ratio} =
               TermMatcher.coverage(documents, ~w(krize))

      assert_in_delta ratio, 0.25, 1.0e-9
    end

    test "reports zero support when the lexicon belongs to another domain" do
      chat = ["cau", "jj dikec", "posli to pls", "mrknu na to"]
      news_lexicon = ~w(bankrot skandál korupce insolvence)

      assert %{matched_documents: 0, ratio: +0.0} = TermMatcher.coverage(chat, news_lexicon)
    end

    test "handles an empty corpus without dividing by zero" do
      assert %{documents: 0, matched_documents: 0, ratio: +0.0} =
               TermMatcher.coverage([], ~w(krize))
    end
  end

  describe "compile/2" do
    test "drops blanks and collapses duplicates" do
      matcher = TermMatcher.compile(["krize", "krize", "", "  "])
      assert length(matcher.patterns) == 1
    end

    test "a decomposed accent does not end the word" do
      # "ně" as n + e + U+030C: without NFC the combining mark is a non-word
      # character, so the whole word "ne" matched it.
      decomposed = "pro n" <> "e\u030C"

      refute TermMatcher.contains_term?(decomposed, "ne", fold: false)
      assert TermMatcher.contains_term?(decomposed, "ně", fold: false)
    end

    test "invalid UTF-8 does not raise" do
      assert TermMatcher.contains_term?("krize " <> <<0xFF>>, "krize")
      assert TermMatcher.contains_term?("krize " <> <<0xFF>>, "krize", fold: false)
    end

    test "drops punctuation-only terms" do
      # "-" would otherwise match every free-standing dash.
      matcher = TermMatcher.compile(["-", "!", "--", "krize"])

      assert Enum.map(matcher.patterns, &elem(&1, 0)) == ["krize"]
      assert TermMatcher.count_terms("a - b !", ["-", "!"]) == 0
    end

    test "refuses a folding option that contradicts a compiled matcher" do
      matcher = TermMatcher.compile(~w(krize))

      assert TermMatcher.compile(matcher, fold: true) == matcher

      assert_raise ArgumentError, ~r/compiled with fold: true/, fn ->
        TermMatcher.count_terms("krize", matcher, fold: false)
      end
    end

    test "is idempotent for an already compiled lexicon" do
      matcher = TermMatcher.compile(~w(krize podvod))
      assert TermMatcher.compile(matcher) == matcher
    end

    test "a compiled matcher gives the same answer as a raw list" do
      terms = ~w(krize podvod zisk)
      matcher = TermMatcher.compile(terms)

      assert TermMatcher.matched_terms("krize a zisk", matcher) ==
               TermMatcher.matched_terms("krize a zisk", terms)
    end

    test "records the folding mode it was compiled with" do
      assert TermMatcher.compile(~w(krize), fold: false).fold == false
      assert TermMatcher.compile(~w(krize)).fold == true
    end
  end

  describe "stems — declined Czech forms" do
    # Substring matching found declined forms by accident; whole-word matching on a
    # nominative lexicon loses them silently. A trailing "*" restores the recall without
    # giving back the boundary on the left.
    test "a stem matches declined forms of the term" do
      for {text, stem} <- [
            {"podezření z podvodu", "podvod*"},
            {"vážné problémy", "problém*"},
            {"vazne problemy", "problém*"},
            {"bez ztráty", "ztrát*"},
            {"firma v krizi", "kriz*"}
          ] do
        assert TermMatcher.contains_term?(text, stem), "#{stem} should match #{inspect(text)}"
      end
    end

    test "the same term without a star does not match the declined form" do
      refute TermMatcher.contains_term?("podezření z podvodu", "podvod")
      refute TermMatcher.contains_term?("vážné problémy", "problém")
    end

    test "a stem still needs a word boundary before it" do
      refute TermMatcher.contains_term?("nekvalitní výrobek", "kvalitn*")
      refute TermMatcher.contains_term?("neúspěch firmy", "úspěch*")
      assert TermMatcher.contains_term?("kvalitní výrobek", "kvalitn*")
    end

    test "matched_terms/3 reports the stem with its star" do
      assert TermMatcher.matched_terms("krizi a podvodu", ~w(kriz* podvod* zisk)) ==
               ["kriz*", "podvod*"]
    end

    test "a stem and the same whole word are distinct lexicon entries" do
      matcher = TermMatcher.compile(~w(podvod podvod*))
      assert length(matcher.patterns) == 2
    end

    test "in a multi-word term only the last word is a stem" do
      assert TermMatcher.contains_term?("podezreni z podvodu", "podezreni z podvod*")
      refute TermMatcher.contains_term?("podezrenim z podvodu", "podezreni z podvod*")
    end

    test "a bare star is dropped rather than matching everything" do
      assert TermMatcher.compile(["*", "**"]).patterns == []
      assert TermMatcher.count_terms("cokoliv", ["*"]) == 0
    end
  end

  describe "regex metacharacters in terms" do
    test "a term containing regex syntax is matched literally" do
      assert TermMatcher.contains_term?("cena je 100 (bez dph)", "bez dph")
      refute TermMatcher.contains_term?("cena je 100", "a.b")
      assert TermMatcher.contains_term?("verze a.b je tam", "a.b")
    end
  end
end
