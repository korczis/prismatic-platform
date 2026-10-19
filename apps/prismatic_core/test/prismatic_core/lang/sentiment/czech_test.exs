defmodule PrismaticCore.Lang.Sentiment.CzechTest do
  @moduledoc """
  Tests for Czech lexicon sentiment scoring.

  These exercise the shipped function. The suite this replaces scored against a
  copy of the logic pasted into the test file, so it passed regardless of what the
  connector actually did — the false-green failure mode TACH names.
  """

  use ExUnit.Case, async: true

  alias PrismaticCore.Lang.Sentiment.Czech
  alias PrismaticCore.Lang.TermMatcher

  doctest PrismaticCore.Lang.Sentiment.Czech

  describe "score/1 — polarity" do
    test "reads business good news as positive" do
      reading = Czech.score("Firma hlásí rekordní zisk, růst a expanzi")

      assert reading.label in ["positive", "slightly_positive"]
      assert reading.score > 0
      # "zisk", "růst" and the declined "expanzi" (stem "expanz*") all match.
      assert reading.details.positive_keywords == 3
    end

    test "reads business bad news as negative" do
      reading = Czech.score("Krize, skandál a hrozba bankrotu")

      assert reading.label in ["negative", "slightly_negative"]
      assert reading.score < 0
      assert reading.details.negative_keywords >= 3
    end

    test "reads text with no lexicon terms as neutral" do
      reading = Czech.score("Zítra v deset hodin na stejném místě")

      assert reading.label == "neutral"
      assert reading.score == 0.0
    end

    test "balances opposing terms toward the middle" do
      reading = Czech.score("zisk a ztráta, růst a pokles")

      assert reading.label == "neutral"
      assert reading.details.positive_keywords > 0
      assert reading.details.negative_keywords > 0
    end
  end

  describe "score/1 — diacritics" do
    test "matches the accented lexicon in text typed without diacritics" do
      with_marks = Czech.score("Firma hlásí úspěch a zisk")
      without_marks = Czech.score("Firma hlasi uspech a zisk")

      assert without_marks.details.positive_keywords == with_marks.details.positive_keywords
      assert without_marks.label == with_marks.label
    end

    test "matches regardless of case" do
      assert Czech.score("KRIZE A SKANDÁL").label == Czech.score("krize a skandál").label
    end
  end

  describe "score/1 — declension: stems keep recall on inflected Czech" do
    test "declined forms the nominative lexicon missed are now read" do
      # Neither substring nor whole-word matching of the nominative "krize" and
      # "ztráta" reaches "krizi" or "ztrátě"; the listed form "krizi" and the stem
      # "ztrát*" do.
      reading = Czech.score("Firma čelí krizi a ztrátě")

      assert reading.details.negative_keywords == 2
      assert reading.label == "negative"
    end

    test "a declined positive form is read" do
      assert Czech.score("expanze trhu").details.positive_keywords == 1
      assert Czech.score("expanzi trhu").details.positive_keywords == 1
    end

    test "a reputation-risk headline in the genitive is not read as neutral" do
      # Whole-word matching on a nominative lexicon turned this into support :none.
      reading = Czech.score("Podezření z podvodu")

      assert reading.details.negative_keywords == 1
      assert reading.label == "negative"
      assert reading.support != :none
    end

    test "plural and instrumental forms are read" do
      assert Czech.score("Firma má problémy").details.negative_keywords == 1
      assert Czech.score("s rekordním ziskem").details.positive_keywords == 1
      assert Czech.score("vazne problemy bez diakritiky").details.negative_keywords == 1
    end

    test "a stem does not reach into a negated compound" do
      # "kvalitní" is a substring of "nekvalitní" and "efektivní" of "neefektivní";
      # substring matching counted the positive term inside the negative word.
      nekvalitni = Czech.score("nekvalitní výrobek")
      assert nekvalitni.details.positive_keywords == 0
      assert nekvalitni.details.negative_keywords == 1

      assert Czech.score("neefektivní proces").details.positive_keywords == 0
      assert Czech.score("neúspěch firmy").details.positive_keywords == 0
    end

    test "folded stems do not reach common unrelated words" do
      # Folding turns "výhodn*" into "vyhodn", the start of "vyhodnocení"
      # (evaluation); "kriz*" would reach "křižovatka" and the surname "Křížek";
      # "problém*" would reach the neutral "problematika"; and every form of
      # "závažný" folds to the matching form of "závazný" (binding).
      for text <- [
            "Výsledky vyhodnocení tendru",
            "Otevřeli novou křižovatku",
            "Rozhovor s Janem Křížkem",
            "Konference o problematice dopravy",
            "Firma podepsala závaznou smlouvu"
          ] do
        reading = Czech.score(text)

        assert reading.support == :none,
               "expected no sentiment term in #{inspect(text)}, got #{inspect(reading.details)}"
      end
    end

    test "the whole-word forms that replace those stems still read" do
      assert Czech.score("velmi výhodná nabídka").details.positive_keywords == 1
      assert Czech.score("výhodnější podmínky").details.positive_keywords == 1
      assert Czech.score("krizové řízení").details.negative_keywords == 1
      assert Czech.score("v krizích").details.negative_keywords == 1
      assert Czech.score("problémová zakázka").details.negative_keywords == 1
      assert Czech.score("problematický dodavatel").details.negative_keywords == 1
    end

    test "declined forms of 'žádný' register as negation" do
      assert Czech.score("žádné problémy").details.negations == 1
      assert Czech.score("žádného zisku").details.negations == 1
    end
  end

  describe "score/1 — regression: substring matching inverted the sign" do
    test "the negation 'ne' does not fire inside longer words" do
      # "nemůže" and "nejdříve" contain "ne" outright; "jedné" does so only after
      # diacritics are folded, which is exactly what this module does before
      # matching. Under substring matching each triggered the negation branch and
      # flipped the sign of the reading.
      for text <- [
            "Firma nemůže potvrdit zisk",
            "Nejdříve oznámíme růst",
            "Z jedné strany je to úspěch"
          ] do
        assert Czech.score(text).details.negations == 0,
               "expected no negation in #{inspect(text)}"
      end
    end

    test "a weak negative reading is not flipped positive by spurious negations" do
      # 2 positive and 3 negative terms give -0.2. Under substring matching "ne" and
      # "bez" both fired inside "nebezpečný", and the weak-score branch flipped -0.2
      # to +0.2, "slightly_positive".
      reading = Czech.score("Zisk a růst, ale krize, pokles a nebezpečný dluh")

      assert reading.details.negations == 0
      assert reading.details.positive_keywords == 2
      assert reading.details.negative_keywords == 3
      assert reading.score < 0, "sign was inverted by a spurious negation"
      assert reading.label == "slightly_negative"
    end

    test "text typed without diacritics reads the same as accented text" do
      accented = Czech.score("Zisk a růst, ale krize, pokles a nebezpečný dluh")
      plain = Czech.score("Zisk a rust, ale krize, pokles a nebezpecny dluh")

      assert plain == accented
    end

    test "positive text stays positive when a word merely contains 'ne'" do
      reading = Czech.score("Firma nejdříve oznámila zisk, růst a expanzi")

      assert reading.score > 0, "sign was inverted by a spurious negation"
      assert reading.label in ["positive", "slightly_positive"]
    end

    test "a real standalone negation damps a strong reading" do
      plain = Czech.score("dobrý výsledek")
      negated = Czech.score("ne, dobrý výsledek to není")

      assert negated.details.negations > 0
      assert plain.score > 0
      assert negated.score < plain.score
      assert negated.score > 0, "a strong reading is damped, not flipped"
    end

    test "many negations damp a strong reading to half, never past zero" do
      # 12 distinct negations: an undamped 1 - 12 * 0.1 = -0.2 factor inverted a
      # strongly positive reading.
      text =
        "ne není nejsou nikdy nic ani bez žádný žádná žádné žádného žádnou " <>
          "úspěch, zisk a růst"

      reading = Czech.score(text)

      assert reading.details.negations == 12
      assert reading.details.positive_keywords == 3
      assert reading.score == 0.5
    end

    test "a real negation flips a weak reading" do
      # 3 positive and 2 negative terms give +0.2, below the 0.3 flip threshold.
      plain = Czech.score("Zisk, růst a úspěch, ale krize a pokles")
      negated = Czech.score("Zisk, růst a úspěch, ale krize a pokles to není")

      assert plain.score == 0.2
      assert negated.details.negations == 1
      assert negated.score == -0.2
      assert negated.label == "slightly_negative"
    end

    test "the pronoun 'ně' is not the negation 'ne'" do
      # Folded, "ně" (them) equals "ne". "Pro ně je to dobrý výsledek" has no negation.
      assert Czech.score("Pro ně je to dobrý výsledek").details.negations == 0
      assert Czech.score("Spoléhá na ně a čeká zisk").details.negations == 0
    end

    test "decomposed accents read like composed ones" do
      assert Czech.score("Pro n" <> "e\u030C" <> " je to dobrý výsledek").details.negations == 0
      assert Czech.score("neni" <> "\u0301" <> " to dobrý výsledek").details.negations == 1
    end

    test "negations typed without diacritics still register" do
      assert Czech.score("neni to dobry vysledek").details.negations == 1
      assert Czech.score("zadne problemy").details.negations == 1
      assert Czech.score("ne, dobry vysledek").details.negations == 1
    end

    test "'bez' does not fire inside 'bezpečnost'" do
      assert Czech.score("Bezpečnost je zajištěna").details.negations == 0
      assert Czech.score("bez problémů").details.negations == 1
    end
  end

  describe "score/1 — support" do
    test "reports :none when the lexicon does not reach the text" do
      reading = Czech.score("Ahoj, mrknu na to a dám vědět")

      assert reading.support == :none
      assert reading.score == 0.0
      assert reading.confidence == 0.0
    end

    test "reports :low when the score rests on very few words in a long text" do
      filler = String.duplicate("slovo ", 200)
      reading = Czech.score(filler <> "zisk")

      assert reading.support == :low
      assert reading.details.positive_keywords == 1
    end

    test "the :low threshold is a returned confidence below 0.1" do
      # One term in 106 words is 0.94 %, confidence 0.09; one in 50 words is 2 %.
      below = Czech.score(String.duplicate("slovo ", 105) <> "zisk")
      above = Czech.score(String.duplicate("slovo ", 49) <> "zisk")

      assert below.confidence == 0.09
      assert below.support == :low
      assert above.confidence == 0.2
      assert above.support == :ok
    end

    test "support agrees with the returned confidence at the rounding boundary" do
      # One term in 101 words is 0.99 %: confidence 0.0990 is returned as 0.1, and
      # support was decided on the unrounded value, so the reading said 0.1 and :low.
      for filler <- 95..115 do
        reading = Czech.score(String.duplicate("slovo ", filler) <> "zisk")
        expected = if reading.confidence < 0.1, do: :low, else: :ok

        assert reading.support == expected,
               "#{filler + 1} words: confidence #{reading.confidence}, #{reading.support}"
      end

      assert Czech.score(String.duplicate("slovo ", 100) <> "zisk").confidence == 0.1
    end

    test "reports :ok when enough terms fired" do
      reading = Czech.score("zisk růst úspěch expanze")

      assert reading.support == :ok
    end

    test "an empty string is unsupported rather than neutral-with-confidence" do
      reading = Czech.score("")

      assert reading.support == :none
      assert reading.confidence == 0.0
    end
  end

  describe "score/1 — label agrees with the returned score" do
    test "a score that rounds to a threshold is labelled by the rounded value" do
      # 50 positive and 21 negative entries, 2 intensifiers and 3 negations:
      # 29/71 * 0.7 * 1.4 = 0.40028, returned as 0.4. Labelled from the unrounded
      # value it read "positive", whose rule is score > 0.4.
      %{positive: positive, negative: negative} = Czech.lexicon()
      positives = positive |> Enum.take(50) |> Enum.map(&String.trim_trailing(&1, "*"))

      negatives =
        negative
        |> Enum.reject(&(&1 == "kritick*"))
        |> Enum.take(21)
        |> Enum.map(&String.trim_trailing(&1, "*"))

      text = Enum.join(positives ++ negatives ++ ~w(velmi velice ne nikdy ani), " ")
      reading = Czech.score(text)

      assert reading.details == %{
               positive_keywords: 50,
               negative_keywords: 21,
               intensifiers: 2,
               negations: 3
             }

      assert reading.score == 0.4
      assert reading.label == "slightly_positive"
    end
  end

  describe "score/1 — intensifiers" do
    test "an intensifier amplifies the magnitude of a reading" do
      # The base reading must sit below the 1.0 clamp or amplification cannot
      # show: 2 positive and 1 negative term give 0.333, one intensifier x1.2.
      plain = Czech.score("zisk a růst, ale pokles")
      amplified = Czech.score("zisk a velmi rychlý růst, ale pokles")

      assert plain.score == 0.333
      assert amplified.details.intensifiers == 1
      assert amplified.score == 0.4
    end
  end

  describe "score/1 — input contract" do
    test "only binaries are scored" do
      assert_raise FunctionClauseError, fn -> Czech.score(nil) end
    end
  end

  describe "score/1 — bounds" do
    test "the score stays within [-1.0, 1.0] under heavy stacking" do
      piled = String.duplicate("krize skandál podvod bankrot velmi extrémně ", 20)
      reading = Czech.score(piled)

      assert reading.score >= -1.0
      assert reading.score <= 1.0
    end

    test "confidence stays within [0.0, 1.0]" do
      for text <- ["", "zisk", String.duplicate("zisk ztráta ", 50)] do
        reading = Czech.score(text)
        assert reading.confidence >= 0.0
        assert reading.confidence <= 1.0
      end
    end
  end

  describe "lexicon/0" do
    test "exposes the four term lists" do
      lexicon = Czech.lexicon()

      assert "bankrot*" in lexicon.negative
      assert "zisk*" in lexicon.positive
      assert "velmi" in lexicon.intensifiers
      assert "ne" in lexicon.negations
    end

    test "every lexicon entry survives compilation" do
      # compile/2 drops blank and punctuation-only terms and collapses duplicates; a
      # typo would shrink a list silently.
      lexicon = Czech.lexicon()

      for {name, terms} <- lexicon do
        opts = if name == :negations, do: [fold: false], else: []
        compiled = TermMatcher.compile(terms, opts)

        assert length(compiled.patterns) == length(terms),
               "#{name}: #{length(terms)} entries, #{length(compiled.patterns)} compiled"
      end
    end

    test "negations are whole words, never stems" do
      # A stem "ne*" would match half the Czech vocabulary.
      for term <- Czech.lexicon().negations do
        refute String.ends_with?(term, "*"), "negation #{inspect(term)} must be a whole word"
      end
    end

    test "no stem is a prefix of another entry in the same list" do
      # Otherwise one word would count as two distinct terms.
      lexicon = Czech.lexicon()

      for list <- [lexicon.positive, lexicon.negative, lexicon.intensifiers],
          stem <- list,
          String.ends_with?(stem, "*"),
          other <- list,
          other != stem do
        base = stem |> String.trim_trailing("*") |> TermMatcher.normalize()
        other_base = other |> String.trim_trailing("*") |> TermMatcher.normalize()

        refute String.starts_with?(other_base, base),
               "stem #{inspect(stem)} also covers #{inspect(other)}"
      end
    end

    test "carries no non-Czech terms in the Czech lexicon" do
      # The positive list used to carry the Russian "победа", which cannot match
      # Czech text and only inflated the apparent size of the lexicon.
      all = Czech.lexicon().positive ++ Czech.lexicon().negative

      for term <- all do
        refute term =~ ~r/[\x{0400}-\x{04FF}]/u, "non-Latin term in lexicon: #{term}"
      end
    end

    test "measures its own reach over a foreign-domain corpus" do
      chat = ["cau", "jj dikec", "posli to pls", "mrknu na to", "ok"]
      lexicon = Czech.lexicon()

      support = TermMatcher.coverage(chat, lexicon.positive ++ lexicon.negative)

      assert support.matched_documents == 0,
             "a news lexicon should not claim to read chat"
    end
  end
end
