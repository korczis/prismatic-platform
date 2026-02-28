defmodule Sparkline.Vision.AnalyzerIntegrationTest do
  @moduledoc """
  Integration tests for the complete vision analysis pipeline.
  Tests the full flow from image input through all safety checks to final result.
  """

  use ExUnit.Case, async: false

  alias Sparkline.Vision.Analyzer
  alias Sparkline.Vision.AnalysisResult

  describe "complete pipeline integration" do
    test "high confidence scientific content maintains confidence" do
      # Simulate scientific chart with strong evidence
      image_data = "mock_scientific_chart_data"

      opts = [
        base_epistemic_confidence: 0.85,
        epistemic_context: %{
          sources: ["Nature Journal 2024", "WHO Database"],
          methodology: %{
            sample_size: 10000,
            limitations_noted: true,
            statistical_methods: true
          },
          data_source: "WHO Global Health Observatory",
          collection_date: "2024-01",
          peer_review_indicators: %{
            journal_mentioned: true,
            doi_present: true,
            peer_review_claimed: true
          }
        },
        include_ocr: true,
        provider: :openai
      ]

      assert {:ok, result} = Analyzer.analyze(image_data, opts)

      # Verify result structure
      assert %AnalysisResult{} = result

      # Confidence should not increase above base
      assert result.confidence.final <= result.base_epistemic_confidence

      # With strong evidence, confidence shouldn't drop much
      assert result.confidence.final >= 0.75

      # Truth laundering should be minimal with strong evidence
      assert result.truth_laundering.risk_level in [:none, :low]

      # Cost should be tracked
      assert Decimal.compare(result.cost.total, Decimal.new("0.30")) != :gt
    end

    test "viral content with no sources detects truth laundering" do
      # Simulate flashy infographic without sources
      image_data = "mock_viral_infographic_data"

      opts = [
        base_epistemic_confidence: 0.50,
        epistemic_context: %{
          sources: [],
          methodology: %{},
          data_available: false
        },
        include_ocr: true,
        provider: :anthropic
      ]

      assert {:ok, result} = Analyzer.analyze(image_data, opts)

      # Should detect high visual authority with no evidence
      assert result.truth_laundering.risk_level in [:high, :critical]
      assert result.truth_laundering.authority_gap > 0.30

      # Confidence should be reduced significantly
      assert result.confidence.final < result.base_epistemic_confidence
      assert result.confidence.final <= 0.35

      # Should have warnings
      assert length(result.warnings) > 0
      assert Enum.any?(result.warnings, fn w -> w.type == :truth_laundering end)

      # Should have consumer recommendations
      assert length(result.recommendations.for_consumers) > 0

      assert Enum.any?(result.recommendations.for_consumers, fn rec ->
               String.contains?(rec, "verify") or String.contains?(rec, "Verify")
             end)
    end

    test "hallucination guard marks low-confidence text as unreadable" do
      image_data = "mock_blurry_text_image"

      opts = [
        base_epistemic_confidence: 0.70,
        epistemic_context: %{
          sources: ["Company Report 2024"]
        },
        include_ocr: true
      ]

      assert {:ok, result} = Analyzer.analyze(image_data, opts)

      # Hallucination guard should be applied
      assert result.hallucination_guard.guard_applied == true

      # Low-confidence regions should be marked
      # (In real implementation, this would depend on actual OCR confidence)
      if result.hallucination_guard.unreadable_count > 0 do
        assert length(result.hallucination_guard.warnings) > 0
      end

      # Confidence should be adjusted based on readability
      assert result.confidence.final <= result.base_epistemic_confidence
    end

    test "confidence fusion never increases above base" do
      image_data = "mock_professional_dashboard"

      test_cases = [
        %{base: 0.30, expected_max: 0.30},
        %{base: 0.50, expected_max: 0.50},
        %{base: 0.75, expected_max: 0.75},
        %{base: 0.95, expected_max: 0.95}
      ]

      for test_case <- test_cases do
        opts = [
          base_epistemic_confidence: test_case.base,
          epistemic_context: %{
            sources: ["Internal Analytics"],
            data_source: "Company Database"
          }
        ]

        assert {:ok, result} = Analyzer.analyze(image_data, opts)

        # CRITICAL: Confidence should NEVER increase above base
        assert result.confidence.final <= test_case.expected_max,
               "Confidence #{result.confidence.final} exceeded base #{test_case.base}"

        # Verify adjustments are tracked
        if result.confidence.final < test_case.base do
          assert length(result.confidence.adjustments) > 0
          assert String.length(result.confidence.provenance) > 0
        end
      end
    end

    test "cost tracking stays within budget" do
      image_data = "mock_complex_image"

      opts = [
        base_epistemic_confidence: 0.60,
        include_ocr: true,
        provider: :openai,
        max_cost: Decimal.new("0.30")
      ]

      assert {:ok, result} = Analyzer.analyze(image_data, opts)

      # Verify cost breakdown
      assert result.cost.ocr != nil
      assert result.cost.vision_llm != nil
      assert result.cost.total != nil

      # Total should not exceed maximum
      assert Decimal.compare(result.cost.total, Decimal.new("0.30")) != :gt

      # Individual costs should sum to total
      sum = Decimal.add(result.cost.ocr, result.cost.vision_llm)
      assert Decimal.equal?(sum, result.cost.total)
    end

    test "algorithmic lens provides educational insights when enabled" do
      image_data = "mock_social_media_post"

      opts = [
        base_epistemic_confidence: 0.55,
        epistemic_context: %{sources: ["Social Media Platform"]},
        skip_algorithmic: false,
        platform: :instagram
      ]

      assert {:ok, result} = Analyzer.analyze(image_data, opts)

      # Algorithmic analysis should be present
      assert result.algorithmic_analysis != nil

      # Should have educational components
      assert result.algorithmic_analysis.amplification_potential >= 0.0
      assert result.algorithmic_analysis.amplification_potential <= 1.0
      assert is_list(result.algorithmic_analysis.educational_insights)
      assert String.length(result.algorithmic_analysis.disclaimer) > 0
    end

    test "skipping safety checks when explicitly requested" do
      image_data = "mock_test_image"

      opts = [
        base_epistemic_confidence: 0.50,
        skip_safety_checks: true,
        skip_algorithmic: true
      ]

      assert {:ok, result} = Analyzer.analyze(image_data, opts)

      # Safety checks should be skipped
      assert result.hallucination_guard.guard_applied == false

      # Algorithmic analysis should be nil
      assert result.algorithmic_analysis == nil

      # Should still have basic analysis
      assert result.perception != nil
      assert result.cost != nil
    end

    test "comprehensive result structure validation" do
      image_data = "https://example.com/test-image.png"

      opts = [
        base_epistemic_confidence: 0.65,
        epistemic_context: %{
          sources: ["Test Source"],
          methodology: %{sample_size: 100}
        },
        include_ocr: true,
        platform: :twitter
      ]

      assert {:ok, result} = Analyzer.analyze(image_data, opts)

      # Verify all required fields are present
      assert result.image_url == image_data
      assert result.base_epistemic_confidence == 0.65
      assert result.epistemic_context != nil

      # Perception results
      assert result.perception != nil
      assert is_list(result.perception.text_regions)
      assert is_float(result.perception.ocr_confidence)
      assert is_float(result.perception.vision_confidence)

      # Safety results
      assert result.hallucination_guard != nil
      assert result.truth_laundering != nil
      assert result.truth_laundering.risk_level in [:none, :low, :medium, :high, :critical]

      # Confidence results
      assert result.confidence != nil
      assert result.confidence.base == 0.65
      assert result.confidence.final >= 0.0
      assert result.confidence.final <= 1.0
      assert result.confidence.final <= result.confidence.base

      # Cost tracking
      assert result.cost != nil
      assert result.cost.currency == "USD"

      # Warnings and recommendations
      assert is_list(result.warnings)
      assert result.recommendations != nil
      assert is_list(result.recommendations.for_creators)
      assert is_list(result.recommendations.for_consumers)
      assert is_list(result.recommendations.verification_steps)

      # Metadata
      assert result.timestamp != nil
      assert result.request_id != nil
      assert String.starts_with?(result.request_id, "va_")
      assert result.processing_time_ms >= 0
    end
  end

  describe "error handling" do
    test "rejects invalid image data" do
      assert {:error, :invalid_image} = Analyzer.analyze("", [])
      assert {:error, :invalid_image} = Analyzer.analyze(nil, [])
    end

    test "validates confidence range" do
      opts = [base_epistemic_confidence: 1.5]
      assert {:error, {:invalid_confidence, 1.5}} = Analyzer.analyze("mock_image", opts)

      opts = [base_epistemic_confidence: -0.1]
      assert {:error, {:invalid_confidence, -0.1}} = Analyzer.analyze("mock_image", opts)
    end

    test "respects cost limits" do
      image_data = "mock_expensive_image"

      opts = [
        # Very low limit
        max_cost: Decimal.new("0.01"),
        include_ocr: true,
        provider: :openai
      ]

      # Should fail due to cost estimation exceeding limit
      assert {:error, :cost_exceeded} = Analyzer.analyze(image_data, opts)
    end
  end
end
