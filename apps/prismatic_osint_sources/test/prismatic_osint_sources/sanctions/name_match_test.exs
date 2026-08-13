defmodule PrismaticOsintSources.Sanctions.NameMatchTest do
  @moduledoc """
  Regression tests for the sanctions name matcher.

  These are written from an actual measured failure, not from imagination.
  On 2026-08-01, screening the Czech gas-regulator manufacturer "GMR GAS"
  returned sanctioned Somali individuals from the UN list and nine OFAC
  matches. A false positive against a sanctions list is the most damaging
  output this system can produce, so the specific inputs that caused it are
  pinned here.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Sanctions.NameMatch

  describe "subject_kind/1" do
    test "recognizes Czech legal forms" do
      assert NameMatch.subject_kind("GMR GAS s.r.o.") == :legal_person
      assert NameMatch.subject_kind("Agrofert a.s.") == :legal_person
      assert NameMatch.subject_kind("Klub motoristů, z.s.") == :legal_person
    end

    test "recognizes international legal forms" do
      assert NameMatch.subject_kind("BOYNE HOLDING LLC") == :legal_person
      assert NameMatch.subject_kind("Blakey Finance Limited") == :legal_person
      assert NameMatch.subject_kind("Hartenberg Holding") == :legal_person
    end

    test "does not guess when there is no legal-form marker" do
      assert NameMatch.subject_kind("Bashir Mohamed Mahamoud") == :unknown
      assert NameMatch.subject_kind("Andrej Babiš") == :unknown
    end
  end

  describe "compatible?/2" do
    test "a named legal person never matches a sanctioned natural person" do
      refute NameMatch.compatible?("GMR GAS s.r.o.", :individual)
    end

    test "a named legal person may still match a sanctioned entity" do
      assert NameMatch.compatible?("GMR GAS s.r.o.", :entity)
    end

    test "an unmarked name stays eligible for both" do
      assert NameMatch.compatible?("Bashir Mohamed Mahamoud", :individual)
      assert NameMatch.compatible?("Bashir Mohamed Mahamoud", :entity)
    end
  end

  describe "score/2 - the measured false positive" do
    test "'gmr gas' vs the UN alias 'gure gap' stays below the threshold" do
      score = NameMatch.score("gmr gas", "gure gap")

      # It scored 0.78 and the old default cutoff was 0.70, which is exactly
      # how a Czech company ended up matching a Somali individual.
      assert score < NameMatch.default_threshold(),
             "expected #{score} to fall below #{NameMatch.default_threshold()}"
    end

    test "the old 0.70 cutoff would still have accepted it" do
      assert NameMatch.score("gmr gas", "gure gap") >= 0.70
    end
  end

  describe "score/2 - genuine variants still match" do
    test "transliteration variants of the same name score high" do
      assert NameMatch.score("mohammed", "muhammad") >= 0.80
    end

    test "identical names score 1.0" do
      assert NameMatch.score("bashir mohamed mahamoud", "bashir mohamed mahamoud") == 1.0
    end
  end

  describe "score/2 - guards" do
    test "queries shorter than the minimum never fuzzy match" do
      assert NameMatch.score("abc", "abcdefgh") == 0.0
    end

    test "a short incidental substring gets no containment bonus" do
      # "gap" inside "gure gap" is short and disproportionate; without the
      # bound, containment alone handed out a tenth of a point.
      plain = String.jaro_distance("gmr gas", "gure gap")
      assert_in_delta NameMatch.score("gmr gas", "gure gap"), plain, 0.001
    end

    test "non-binary input is scored as no match rather than raising" do
      assert NameMatch.score(nil, "anything") == 0.0
      assert NameMatch.score("anything", nil) == 0.0
    end
  end

  describe "normalize/1" do
    test "folds case, punctuation and diacritics" do
      assert NameMatch.normalize("Bašír  Mohamed-Mahamoud!") == "basir mohamedmahamoud"
    end

    test "handles non-binary input" do
      assert NameMatch.normalize(nil) == ""
    end
  end

  describe "classify/1 — the review band is real" do
    test "the module's own transliteration example lands in review, not in the bin" do
      # The threshold comment used to claim 0.90 tolerates this pair. It does
      # not: jaro("mohammed", "muhammad") is 0.8333, which sat below both bars,
      # so the variant was silently discarded. In screening, that is the miss
      # that matters.
      score = NameMatch.score("mohammed", "muhammad")

      assert score < NameMatch.default_threshold(),
             "0.90 does not actually tolerate this pair; the old comment was wrong"

      assert NameMatch.classify(score) == :review
    end

    test "a strong match is auto-reportable" do
      assert NameMatch.classify(0.95) == :match
      assert NameMatch.classify(NameMatch.default_threshold()) == :match
    end

    test "an unrelated name is neither a match nor a review" do
      assert NameMatch.classify(NameMatch.score("microsoft", "gazprombank")) == :no_match
      assert NameMatch.classify(0.10) == :no_match
    end

    test "the review band sits strictly below the auto-report bar" do
      assert NameMatch.review_threshold() < NameMatch.default_threshold()
      assert NameMatch.classify(NameMatch.review_threshold()) == :review
    end
  end
end
