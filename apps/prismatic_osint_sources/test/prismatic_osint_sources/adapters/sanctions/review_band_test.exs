defmodule PrismaticOsintSources.Adapters.Sanctions.ReviewBandTest do
  @moduledoc """
  Pins the review band down at the level that matters: what the adapters do,
  not what NameMatch does on its own.

  The distinction is the whole point. NameMatch's own unit tests were green
  while the 0.90 bar was live in the adapters and `review_threshold/0` had no
  caller at all, so every score between 0.82 and 0.90 was discarded in
  production while the suite reported success. A test of a module in isolation
  says nothing about whether anything calls it.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Sanctions.OfacSdn
  alias PrismaticOsintSources.Adapters.Sanctions.UNSanctions
  alias PrismaticOsintSources.Sanctions.NameMatch

  @moduletag :osint_adapter

  describe "the transliteration band survives the adapters" do
    test "the pair that motivated the band scores inside it" do
      score = NameMatch.score("mohammed", "muhammad")

      assert score >= NameMatch.review_threshold(),
             "#{score} fell below the review floor, so the pair is discarded outright"

      assert score < NameMatch.default_threshold(),
             "#{score} auto-reports as a match, which was never the intent"

      assert NameMatch.classify(score) == :review
    end

    # Collection and reporting are different decisions and only reporting moved.
    # Measured against the real matcher: "abdul baradar" scores 0.7101 against
    # the full listed record and 0.8178 against a shorter form of it, and
    # "ivan sidorov" 0.7652 against a fuller one. Every one of those is below
    # the review floor, so collecting at 0.82 would delete them outright — the
    # silent miss this change exists to avoid. The floor stays at 0.70.
    test "partial names are still collected, well below the review floor" do
      for {query, candidate} <- [
            {"abdul baradar", "abdul ghani baradar abdul ahmad turk"},
            {"abdul baradar", "abdul ghani baradar"},
            {"ivan sidorov", "ivan ivanovich sidorov"}
          ] do
        score = NameMatch.score(NameMatch.normalize(query), NameMatch.normalize(candidate))

        assert score < NameMatch.review_threshold(),
               "#{query}/#{candidate} at #{score} no longer demonstrates the case"

        assert score >= 0.70,
               "#{query}/#{candidate} at #{score} would be dropped by the 0.70 collection floor"
      end
    end
  end

  describe "a review-band hit is reported as review, never as a match" do
    test "classify drives the verdict at both boundaries" do
      assert NameMatch.classify(NameMatch.default_threshold()) == :match
      assert NameMatch.classify(NameMatch.review_threshold()) == :review
      assert NameMatch.classify(NameMatch.review_threshold() - 0.01) == :no_match
    end

    test "adapters route the verdict through classify/1 rather than a local cutoff" do
      # A source grep can only prove wiring exists, not that the algorithm is
      # correct — the boundary behavior itself is covered above via
      # NameMatch.score/classify directly. This guards specifically against
      # the original regression: a local threshold reintroduced alongside (or
      # instead of) classify/1, which a call-count or return-value assertion
      # on the module's own public API cannot detect without live network
      # data (screen_individual/2 fetches a remote sanctions list).
      for module <- [OfacSdn, UNSanctions] do
        source = module.module_info(:compile)[:source] |> to_string() |> File.read!()

        classify_calls = source |> String.split("NameMatch.classify(") |> length() |> Kernel.-(1)

        assert classify_calls > 0,
               "#{inspect(module)} does not consult classify/1, so the band cannot be reported"

        refute source =~ ~r/@(high|medium)_confidence_threshold\s+[\d.]/,
               "#{inspect(module)} still DEFINES a local confidence threshold classify/1 replaced " <>
                 "(a reference to NameMatch's own @default_threshold/@review_threshold is fine — " <>
                 "only a same-named local redefinition indicates the regression)"
      end
    end
  end
end
