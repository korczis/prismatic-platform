defmodule PrismaticNexus.Resolution.ConfidenceTest do
  use ExUnit.Case, async: true

  alias PrismaticNexus.Entity.Evidence
  alias PrismaticNexus.Resolution.Confidence

  describe "compute/1" do
    test "returns confidence result with all required fields" do
      input = %{
        source_confidences: [0.95],
        source_categories: [:czech],
        evidence_count: 1,
        match_score: 0.9,
        matched_fields: [:ico],
        entity_type: :company,
        evidence_ages_seconds: [100]
      }

      result = Confidence.compute(input)
      assert Map.has_key?(result, :score)
      assert Map.has_key?(result, :tier)
      assert Map.has_key?(result, :components)
      assert Map.has_key?(result, :explanation)
      assert is_float(result.score)
      assert result.score >= 0.0 and result.score <= 1.0
    end

    test "higher evidence count increases confidence" do
      base_input = %{
        source_confidences: [0.90],
        source_categories: [:czech],
        match_score: 0.8,
        matched_fields: [:ico],
        entity_type: :company,
        evidence_ages_seconds: [100]
      }

      result_1 = Confidence.compute(Map.put(base_input, :evidence_count, 1))
      result_3 = Confidence.compute(Map.put(base_input, :evidence_count, 3))
      result_5 = Confidence.compute(Map.put(base_input, :evidence_count, 5))

      assert result_3.score > result_1.score
      assert result_5.score > result_3.score
    end

    test "official sources have higher reliability" do
      base_input = %{
        source_confidences: [0.90],
        evidence_count: 1,
        match_score: 0.8,
        matched_fields: [:ico],
        entity_type: :company,
        evidence_ages_seconds: [100]
      }

      czech_result = Confidence.compute(Map.put(base_input, :source_categories, [:czech]))
      global_result = Confidence.compute(Map.put(base_input, :source_categories, [:global]))

      assert czech_result.score > global_result.score
    end

    test "unique identifiers have higher specificity" do
      base_input = %{
        source_confidences: [0.90],
        source_categories: [:czech],
        evidence_count: 2,
        match_score: 0.8,
        entity_type: :company,
        evidence_ages_seconds: [100]
      }

      ico_result = Confidence.compute(Map.put(base_input, :matched_fields, [:ico]))
      name_result = Confidence.compute(Map.put(base_input, :matched_fields, [:normalized_name]))

      assert ico_result.score > name_result.score
    end

    test "fresh evidence scores higher than stale" do
      base_input = %{
        source_confidences: [0.90],
        source_categories: [:czech],
        evidence_count: 2,
        match_score: 0.8,
        matched_fields: [:ico],
        entity_type: :company
      }

      fresh_result = Confidence.compute(Map.put(base_input, :evidence_ages_seconds, [60]))
      stale_result = Confidence.compute(Map.put(base_input, :evidence_ages_seconds, [2_592_000]))

      assert fresh_result.score > stale_result.score
    end

    test "empty input returns low confidence" do
      result = Confidence.compute(%{})
      assert result.score < 0.5
      assert result.tier == "uncertain"
    end

    test "returns correct tier labels" do
      assert Confidence.confidence_tier(0.96) == "definitive"
      assert Confidence.confidence_tier(0.90) == "high"
      assert Confidence.confidence_tier(0.75) == "moderate"
      assert Confidence.confidence_tier(0.55) == "low"
      assert Confidence.confidence_tier(0.30) == "uncertain"
    end
  end

  describe "aggregate_evidence_confidence/1" do
    test "returns 0.0 for empty list" do
      assert Confidence.aggregate_evidence_confidence([]) == 0.0
    end

    test "returns single confidence for single evidence" do
      evidence = Evidence.new(
        source_adapter: "ares",
        source_category: :czech,
        confidence: 0.95
      )

      assert Confidence.aggregate_evidence_confidence([evidence]) == 0.95
    end

    test "combines multiple evidence using Bayesian formula" do
      evidence_a = Evidence.new(source_adapter: "ares", source_category: :czech, confidence: 0.9)
      evidence_b = Evidence.new(source_adapter: "justice", source_category: :czech, confidence: 0.8)

      combined = Confidence.aggregate_evidence_confidence([evidence_a, evidence_b])
      # P(A or B) = 1 - (1-0.9)(1-0.8) = 1 - 0.1*0.2 = 0.98
      assert_in_delta combined, 0.98, 0.01
    end

    test "combined confidence is always >= max individual confidence" do
      evidence_a = Evidence.new(source_adapter: "a", source_category: :czech, confidence: 0.7)
      evidence_b = Evidence.new(source_adapter: "b", source_category: :global, confidence: 0.6)

      combined = Confidence.aggregate_evidence_confidence([evidence_a, evidence_b])
      assert combined >= 0.7
    end

    test "handles evidence with zero confidence" do
      evidence_a = Evidence.new(source_adapter: "a", source_category: :czech, confidence: 0.8)
      evidence_b = Evidence.new(source_adapter: "b", source_category: :global, confidence: 0.0)

      # Zero confidence should be filtered out
      combined = Confidence.aggregate_evidence_confidence([evidence_a, evidence_b])
      assert combined == 0.8
    end
  end

  describe "category_reliability/1" do
    test "returns correct reliability scores" do
      assert Confidence.category_reliability(:czech) == 0.95
      assert Confidence.category_reliability(:sanctions) == 0.98
      assert Confidence.category_reliability(:global) == 0.75
      assert Confidence.category_reliability(:universal) == 0.70
    end

    test "returns default for unknown category" do
      assert Confidence.category_reliability(:unknown) == 0.50
    end
  end

  describe "field_specificity/1" do
    test "ICO has highest specificity" do
      assert Confidence.field_specificity(:ico) == 1.0
    end

    test "normalized_name has moderate specificity" do
      assert Confidence.field_specificity(:normalized_name) == 0.60
    end

    test "returns default for unknown field" do
      assert Confidence.field_specificity(:unknown_field) == 0.30
    end
  end
end
