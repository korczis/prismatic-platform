defmodule Sparkline.Vision.Integration.ConfidenceFusionTest do
  use ExUnit.Case, async: true

  alias Sparkline.Vision.Integration.ConfidenceFusion

  describe "fuse_confidence/3" do
    test "never increases confidence above base level" do
      # This is the MOST CRITICAL test
      base_confidence = 0.75

      # Perfect vision result (should not increase confidence)
      vision_result = %{
        ocr_result: %{confidence: 1.0},
        visual_elements: %{charts: []},
        hallucination_check: %{detected: false}
      }

      # No truth laundering
      truth_laundering_result = %{
        risk_level: :none,
        score: 0.0
      }

      {:ok, result} =
        ConfidenceFusion.fuse_confidence(
          base_confidence,
          vision_result,
          truth_laundering_result
        )

      assert result.final_confidence == base_confidence
      assert result.final_confidence <= result.base_confidence
      assert result.transparency_report =~ "unchanged"
    end

    test "decreases confidence for high truth laundering risk" do
      base_confidence = 0.80

      vision_result = %{
        ocr_result: %{confidence: 0.95},
        visual_elements: %{charts: []}
      }

      truth_laundering_result = %{
        risk_level: :high,
        score: 0.75
      }

      {:ok, result} =
        ConfidenceFusion.fuse_confidence(
          base_confidence,
          vision_result,
          truth_laundering_result
        )

      # Should decrease by 0.15 for high risk
      expected = base_confidence - 0.15
      assert_in_delta result.final_confidence, expected, 0.001
      assert result.final_confidence < result.base_confidence

      # Check adjustment was recorded
      assert length(result.adjustments) == 1
      [adjustment] = result.adjustments
      assert adjustment.source == :truth_laundering
      assert adjustment.impact == -0.15
      assert adjustment.reason =~ "High truth laundering risk"
    end

    test "decreases confidence for critical truth laundering risk" do
      base_confidence = 0.90

      vision_result = %{
        ocr_result: %{confidence: 0.95}
      }

      truth_laundering_result = %{
        risk_level: :critical,
        score: 0.85
      }

      {:ok, result} =
        ConfidenceFusion.fuse_confidence(
          base_confidence,
          vision_result,
          truth_laundering_result
        )

      # Should decrease by 0.20 for critical risk
      expected = base_confidence - 0.20
      assert_in_delta result.final_confidence, expected, 0.001
      assert result.transparency_report =~ "Critical truth laundering risk"
    end

    test "decreases confidence for low OCR confidence" do
      base_confidence = 0.75

      vision_result = %{
        # Low OCR confidence
        ocr_result: %{confidence: 0.50},
        visual_elements: %{charts: []}
      }

      truth_laundering_result = %{
        risk_level: :none,
        score: 0.0
      }

      {:ok, result} =
        ConfidenceFusion.fuse_confidence(
          base_confidence,
          vision_result,
          truth_laundering_result
        )

      # Should decrease by (0.70 - 0.50) * 0.5 = 0.10
      expected = base_confidence - 0.10
      assert_in_delta result.final_confidence, expected, 0.001
      assert result.final_confidence < result.base_confidence

      # Check OCR adjustment
      ocr_adjustment = Enum.find(result.adjustments, &(&1.source == :ocr))
      assert ocr_adjustment
      assert ocr_adjustment.reason =~ "Low OCR confidence"
      assert_in_delta ocr_adjustment.impact, -0.10, 0.001
    end

    test "applies multiple decreases cumulatively" do
      base_confidence = 0.85

      vision_result = %{
        # Low OCR (-0.075)
        ocr_result: %{confidence: 0.55},
        # Hallucination (-0.15)
        hallucination_check: %{detected: true},
        visual_elements: %{charts: []}
      }

      truth_laundering_result = %{
        # Medium risk (-0.10)
        risk_level: :medium,
        score: 0.60
      }

      {:ok, result} =
        ConfidenceFusion.fuse_confidence(
          base_confidence,
          vision_result,
          truth_laundering_result
        )

      # Total decreases: 0.10 (truth) + 0.075 (OCR) + 0.15 (hallucination) = 0.325
      expected = base_confidence - 0.325
      assert_in_delta result.final_confidence, expected, 0.01
      assert result.final_confidence < result.base_confidence

      # Should have 3 adjustments
      assert length(result.adjustments) >= 3
    end

    test "handles hallucination detection as major inconsistency" do
      base_confidence = 0.70

      vision_result = %{
        ocr_result: %{confidence: 0.90},
        hallucination_check: %{detected: true},
        visual_elements: %{charts: []}
      }

      truth_laundering_result = %{
        risk_level: :none,
        score: 0.0
      }

      {:ok, result} =
        ConfidenceFusion.fuse_confidence(
          base_confidence,
          vision_result,
          truth_laundering_result
        )

      # Hallucination should decrease by 0.15
      expected = base_confidence - 0.15
      assert_in_delta result.final_confidence, expected, 0.001

      # Check for inconsistency adjustment
      inconsistency_adj = Enum.find(result.adjustments, &(&1.source == :inconsistency))
      assert inconsistency_adj
      assert inconsistency_adj.reason =~ "hallucination"
    end

    test "detects missing chart information as inconsistency" do
      base_confidence = 0.65

      vision_result = %{
        ocr_result: %{confidence: 0.85},
        visual_elements: %{
          charts: [
            %{has_source: false, has_axes_labels: true},
            %{has_source: true, has_axes_labels: false}
          ]
        }
      }

      truth_laundering_result = %{
        risk_level: :none,
        score: 0.0
      }

      {:ok, result} =
        ConfidenceFusion.fuse_confidence(
          base_confidence,
          vision_result,
          truth_laundering_result
        )

      # Missing info should decrease by 0.05 (minor inconsistency)
      expected = base_confidence - 0.05
      assert_in_delta result.final_confidence, expected, 0.001

      assert result.provenance =~ "Critical contextual information missing"
    end

    test "generates comprehensive transparency report" do
      base_confidence = 0.75

      vision_result = %{
        ocr_result: %{confidence: 0.60},
        visual_elements: %{charts: []}
      }

      truth_laundering_result = %{
        risk_level: :medium,
        score: 0.55
      }

      {:ok, result} =
        ConfidenceFusion.fuse_confidence(
          base_confidence,
          vision_result,
          truth_laundering_result
        )

      report = result.transparency_report

      # Report should include all key elements
      assert report =~ "Base epistemic confidence: 75.0%"
      assert report =~ "Final confidence:"
      assert report =~ "decreased from"
      assert report =~ "Truth laundering risk"
      assert report =~ "OCR quality"
      assert report =~ "Recommendation:"
    end

    test "provides appropriate recommendations based on decrease" do
      # Major decrease (>= 0.20)
      {:ok, result1} =
        ConfidenceFusion.fuse_confidence(
          0.80,
          # -0.15
          %{ocr_result: %{confidence: 0.40}},
          # -0.15
          %{risk_level: :high, score: 0.75}
        )

      assert result1.transparency_report =~ "Exercise significant caution"

      # Moderate decrease (>= 0.10)
      {:ok, result2} =
        ConfidenceFusion.fuse_confidence(
          0.70,
          %{ocr_result: %{confidence: 0.85}},
          # -0.10
          %{risk_level: :medium, score: 0.55}
        )

      assert result2.transparency_report =~ "Be skeptical"

      # Minor decrease (>= 0.05)
      {:ok, result3} =
        ConfidenceFusion.fuse_confidence(
          0.60,
          %{ocr_result: %{confidence: 0.85}},
          # -0.05
          %{risk_level: :low, score: 0.30}
        )

      assert result3.transparency_report =~ "Minor visual concerns"
    end

    test "handles edge cases gracefully" do
      # Very low base confidence
      {:ok, result1} =
        ConfidenceFusion.fuse_confidence(
          0.10,
          %{ocr_result: %{confidence: 0.50}},
          %{risk_level: :high, score: 0.80}
        )

      assert result1.final_confidence >= 0.0
      assert result1.final_confidence <= 0.10

      # Base confidence of 0
      {:ok, result2} =
        ConfidenceFusion.fuse_confidence(
          0.0,
          %{ocr_result: %{confidence: 0.90}},
          %{risk_level: :none, score: 0.0}
        )

      assert result2.final_confidence == 0.0

      # Base confidence of 1
      {:ok, result3} =
        ConfidenceFusion.fuse_confidence(
          1.0,
          %{ocr_result: %{confidence: 0.50}},
          %{risk_level: :critical, score: 0.90}
        )

      assert result3.final_confidence < 1.0
    end

    test "returns error for invalid base confidence" do
      assert {:error, :invalid_base_confidence} =
               ConfidenceFusion.fuse_confidence(
                 # Invalid: > 1.0
                 1.5,
                 %{},
                 %{}
               )

      assert {:error, :invalid_base_confidence} =
               ConfidenceFusion.fuse_confidence(
                 # Invalid: < 0.0
                 -0.1,
                 %{},
                 %{}
               )

      assert {:error, :invalid_base_confidence} =
               ConfidenceFusion.fuse_confidence(
                 "not a number",
                 %{},
                 %{}
               )
    end

    test "tracks all adjustments with proper provenance" do
      base_confidence = 0.80

      vision_result = %{
        ocr_result: %{confidence: 0.55},
        hallucination_check: %{detected: true},
        visual_elements: %{
          charts: [
            %{has_source: false, has_axes_labels: false}
          ]
        }
      }

      truth_laundering_result = %{
        risk_level: :high,
        score: 0.75
      }

      {:ok, result} =
        ConfidenceFusion.fuse_confidence(
          base_confidence,
          vision_result,
          truth_laundering_result
        )

      # Should have multiple adjustments
      assert length(result.adjustments) >= 3

      # All adjustments should have required fields
      Enum.each(result.adjustments, fn adj ->
        assert Map.has_key?(adj, :reason)
        assert Map.has_key?(adj, :impact)
        assert Map.has_key?(adj, :source)
        # All impacts should be negative or zero
        assert adj.impact <= 0
      end)

      # Provenance should describe all adjustments
      assert result.provenance =~ "Visual analysis adjustments"
      assert result.provenance =~ "truth_laundering"
      assert result.provenance =~ "ocr"
    end
  end

  describe "would_decrease_confidence?/2" do
    test "returns true when confidence would decrease" do
      # Truth laundering present
      assert ConfidenceFusion.would_decrease_confidence?(
               %{ocr_result: %{confidence: 0.90}},
               %{risk_level: :medium}
             )

      # Low OCR confidence
      assert ConfidenceFusion.would_decrease_confidence?(
               %{ocr_result: %{confidence: 0.65}},
               %{risk_level: :none}
             )

      # Hallucination detected
      assert ConfidenceFusion.would_decrease_confidence?(
               %{hallucination_check: %{detected: true}},
               %{risk_level: :none}
             )
    end

    test "returns false when confidence would not decrease" do
      refute ConfidenceFusion.would_decrease_confidence?(
               %{
                 ocr_result: %{confidence: 0.90},
                 hallucination_check: %{detected: false}
               },
               %{risk_level: :none}
             )
    end
  end

  describe "enforcement behavior" do
    test "logs warning if adjustment would increase confidence" do
      # This test verifies the enforcement mechanism works
      # by checking that final never exceeds base

      base_confidence = 0.50

      # Even with perfect visual analysis
      vision_result = %{
        ocr_result: %{confidence: 1.0},
        visual_elements: %{charts: []},
        hallucination_check: %{detected: false}
      }

      truth_laundering_result = %{
        risk_level: :none,
        score: 0.0
      }

      {:ok, result} =
        ConfidenceFusion.fuse_confidence(
          base_confidence,
          vision_result,
          truth_laundering_result
        )

      # Final must equal base (never higher)
      assert result.final_confidence == base_confidence
      assert result.base_confidence == base_confidence
      assert result.visual_adjusted_confidence == base_confidence
    end

    test "maximum possible decrease is capped" do
      base_confidence = 0.90

      # Worst case scenario
      vision_result = %{
        # Very bad OCR
        ocr_result: %{confidence: 0.0},
        hallucination_check: %{detected: true},
        visual_elements: %{
          charts: [
            %{has_source: false, has_axes_labels: false, data_mismatch: true},
            %{has_source: false, has_axes_labels: false, data_mismatch: true}
          ]
        }
      }

      truth_laundering_result = %{
        risk_level: :critical,
        score: 0.95
      }

      {:ok, result} =
        ConfidenceFusion.fuse_confidence(
          base_confidence,
          vision_result,
          truth_laundering_result
        )

      # Should still have some minimal confidence
      assert result.final_confidence >= 0.0
      assert result.final_confidence < base_confidence
    end
  end
end
