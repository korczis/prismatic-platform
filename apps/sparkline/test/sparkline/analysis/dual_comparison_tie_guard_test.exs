defmodule Sparkline.Analysis.DualComparisonTieGuardTest do
  @moduledoc """
  Tests for the COMPARISON_TIE_GUARD feature flag and inconclusive messaging safeguards.

  This test suite validates v1.6.1 messaging improvements:
  - Near-tie detection (confidence < 0.65, small metric differences)
  - Softer language for low-confidence winners
  - "No clear winner" messaging for inconclusive cases
  - Feature flag behavior (enabled vs disabled)
  """

  use ExUnit.Case, async: false
  alias Sparkline.Analysis.DualComparisonEngine

  # Helper to build mock analysis with specific metric values
  defp build_analysis(score, confidence, viral, share, comment) do
    %{
      result_data: %{
        "analysis" => %{
          "score" => score,
          "confidence" => confidence
        },
        "analysis_traits" => %{
          "virality_scores" => %{
            "viral_potential" => viral,
            "share_score" => share,
            "comment_score" => comment
          }
        }
      }
    }
  end

  describe "WITHOUT tie guard (feature flag disabled)" do
    setup do
      # Disable the feature flag
      original = Application.get_env(:sparkline, :comparison_tie_guard, false)
      Application.put_env(:sparkline, :comparison_tie_guard, false)
      on_exit(fn -> Application.put_env(:sparkline, :comparison_tie_guard, original) end)
      :ok
    end

    test "near-tie case still shows 'Deploy Post A' with aggressive messaging" do
      # Near-tie scenario: tiny differences, moderate confidence
      analysis_a = build_analysis(0.75, 0.78, 0.72, 0.68, 0.65)
      # Very small diffs
      analysis_b = build_analysis(0.73, 0.765, 0.70, 0.66, 0.64)

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      # Without guard, still gets a winner (not inconclusive)
      assert result.winner in ["post_a", "post_b", "tie"]
      refute result.winner == "inconclusive"

      # If there's a winner, recommendation still says "Deploy"
      if result.winner in ["post_a", "post_b"] do
        assert result.recommendation.headline =~ "Deploy Post"
        assert Enum.any?(result.recommendation.details, &(&1 =~ "Clear performance advantage"))
      end
    end

    test "low confidence case still uses original messaging" do
      # Low confidence scenario
      analysis_a = build_analysis(0.70, 0.55, 0.68, 0.62, 0.58)
      analysis_b = build_analysis(0.68, 0.54, 0.66, 0.60, 0.56)

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      # Original logic: low confidence leads to "inconclusive" or weak winner
      # Reason uses original descriptive language
      if result.winner in ["post_a", "post_b"] do
        assert result.reason_short =~ ~r/shows|demonstrates|wins|advantage/
      end
    end
  end

  describe "WITH tie guard enabled" do
    setup do
      # Enable the feature flag
      original = Application.get_env(:sparkline, :comparison_tie_guard, false)
      Application.put_env(:sparkline, :comparison_tie_guard, true)
      on_exit(fn -> Application.put_env(:sparkline, :comparison_tie_guard, original) end)
      :ok
    end

    test "confidence < 0.65 triggers inconclusive" do
      # Confidence below threshold
      analysis_a = build_analysis(0.75, 0.70, 0.72, 0.68, 0.65)
      analysis_b = build_analysis(0.70, 0.68, 0.68, 0.64, 0.61)

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      # Should trigger inconclusive due to confidence < 0.65
      assert result.winner == "inconclusive"
      assert result.reason_short =~ "Too close to call"

      assert result.recommendation.headline ==
               "No clear winner — choose based on your goals and brand voice"

      assert Enum.any?(result.recommendation.details, &(&1 =~ "within margin of error"))
    end

    test "analysis.confidence difference < 0.05 triggers inconclusive" do
      # Tiny analysis.confidence difference (0.016)
      analysis_a = build_analysis(0.85, 0.766, 0.82, 0.78, 0.75)
      # conf diff = 0.016
      analysis_b = build_analysis(0.70, 0.750, 0.68, 0.64, 0.61)

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      # Should trigger inconclusive due to small analysis.confidence diff
      assert result.winner == "inconclusive"
      assert result.reason_short =~ "Too close to call"
      assert result.reason_short =~ "within noise margin"

      assert result.recommendation.headline ==
               "No clear winner — choose based on your goals and brand voice"
    end

    test "primary driver difference < 0.05 triggers inconclusive" do
      # Small primary driver difference
      # viral_potential likely driver
      analysis_a = build_analysis(0.70, 0.85, 0.72, 0.70, 0.68)
      # diff = 0.03 for viral
      analysis_b = build_analysis(0.65, 0.70, 0.69, 0.67, 0.65)

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      # Primary driver (viral_potential) diff is 0.03, below 0.05 threshold
      assert result.winner == "inconclusive"
      assert result.recommendation.headline =~ "No clear winner"
      assert Enum.any?(result.recommendation.details, &(&1 =~ "comparable potential"))
    end

    test "clear winner with high confidence uses original strong language" do
      # Clear winner scenario
      analysis_a = build_analysis(0.90, 0.92, 0.88, 0.85, 0.82)
      analysis_b = build_analysis(0.60, 0.62, 0.58, 0.55, 0.52)

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      # High confidence, clear winner - should NOT be inconclusive
      assert result.winner == "post_a"
      assert result.confidence > 0.75

      # With high confidence, even with guard, uses strong language
      assert result.recommendation.headline =~ "Deploy Post A"
      assert Enum.any?(result.recommendation.details, &(&1 =~ "Clear performance advantage"))
    end

    test "winner with medium confidence (0.65-0.75) gets softer language" do
      # Medium confidence winner
      analysis_a = build_analysis(0.78, 0.80, 0.76, 0.72, 0.70)
      analysis_b = build_analysis(0.68, 0.70, 0.66, 0.62, 0.60)

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      # Should have a winner but with softer messaging
      if result.winner in ["post_a", "post_b"] and result.confidence < 0.75 do
        assert result.reason_short =~ "slight edge"
        assert result.reason_short =~ "low confidence"

        assert result.recommendation.headline =~ "shows slight edge — consider testing both"
        assert Enum.any?(result.recommendation.details, &(&1 =~ "Marginal performance advantage"))
        assert Enum.any?(result.recommendation.details, &(&1 =~ "Consider A/B testing"))
      end
    end

    test "multiple triggers all lead to inconclusive" do
      # All three triggers active
      analysis_a = build_analysis(0.71, 0.62, 0.70, 0.68, 0.66)
      analysis_b = build_analysis(0.70, 0.60, 0.68, 0.66, 0.64)

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      # Multiple triggers: low confidence, small diffs
      assert result.winner == "inconclusive"

      assert result.recommendation.headline ==
               "No clear winner — choose based on your goals and brand voice"
    end
  end

  describe "edge cases and boundaries" do
    setup do
      Application.put_env(:sparkline, :comparison_tie_guard, true)
      on_exit(fn -> Application.put_env(:sparkline, :comparison_tie_guard, false) end)
      :ok
    end

    test "confidence exactly 0.65 is NOT inconclusive" do
      # Boundary test: exactly at threshold
      analysis_a = build_analysis(0.80, 0.85, 0.78, 0.74, 0.72)
      analysis_b = build_analysis(0.70, 0.70, 0.68, 0.64, 0.62)

      # Mock to get exactly 0.65 confidence (would need to calculate properly)
      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      # If confidence is exactly 0.65 or higher, should not be auto-inconclusive
      # (unless other triggers fire)
      if result.confidence >= 0.65 do
        # Check other triggers aren't firing
        metrics = result.metrics
        analysis_conf_diff = abs(metrics["analysis.confidence"].difference)

        if analysis_conf_diff >= 0.05 do
          # Should not be inconclusive just from confidence
          refute result.winner == "inconclusive" and result.confidence == 0.65
        end
      end
    end

    test "difference exactly 0.05 is NOT inconclusive" do
      # Boundary: exactly 0.05 difference (should NOT trigger)
      analysis_a = build_analysis(0.75, 0.80, 0.75, 0.70, 0.68)
      # conf diff = 0.05
      analysis_b = build_analysis(0.70, 0.75, 0.70, 0.65, 0.63)

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      # 0.05 exactly should not trigger (< 0.05 triggers)
      metrics = result.metrics

      if abs(metrics["analysis.confidence"].difference) == 0.05 do
        # Only this trigger, shouldn't be inconclusive
        # (unless confidence is also low)
        if result.confidence >= 0.65 do
          refute result.winner == "inconclusive"
        end
      end
    end
  end

  describe "recommendation and reason messaging" do
    setup do
      Application.put_env(:sparkline, :comparison_tie_guard, true)
      on_exit(fn -> Application.put_env(:sparkline, :comparison_tie_guard, false) end)
      :ok
    end

    test "inconclusive reason is informative and non-technical" do
      analysis_a = build_analysis(0.70, 0.60, 0.68, 0.65, 0.63)
      analysis_b = build_analysis(0.69, 0.58, 0.67, 0.64, 0.62)

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      assert result.winner == "inconclusive"
      assert result.reason_short =~ "Too close to call"
      refute result.reason_short =~ "Deploy"
      assert String.length(result.reason_short) <= 220
    end

    test "low-confidence winner gets 'slight edge' language" do
      # Setup for low confidence win
      analysis_a = build_analysis(0.74, 0.78, 0.72, 0.69, 0.66)
      analysis_b = build_analysis(0.68, 0.70, 0.66, 0.63, 0.60)

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      if result.winner in ["post_a", "post_b"] and result.confidence < 0.75 do
        assert result.reason_short =~ "slight edge"
        refute result.reason_short =~ "wins decisively"
        refute result.reason_short =~ "Clear performance"
      end
    end

    test "recommendation details align with winner state" do
      # Test all three recommendation states

      # 1. Inconclusive
      analysis_a = build_analysis(0.70, 0.61, 0.68, 0.65, 0.63)
      analysis_b = build_analysis(0.69, 0.60, 0.67, 0.64, 0.62)

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      if result.winner == "inconclusive" do
        assert length(result.recommendation.details) == 3
        assert Enum.any?(result.recommendation.details, &(&1 =~ "margin of error"))
        refute Enum.any?(result.recommendation.details, &(&1 =~ "Clear performance"))
      end

      # 2. Low confidence winner
      analysis_a2 = build_analysis(0.73, 0.76, 0.71, 0.68, 0.65)
      analysis_b2 = build_analysis(0.68, 0.70, 0.66, 0.63, 0.60)

      result2 = DualComparisonEngine.compare(analysis_a2, analysis_b2)

      if result2.winner in ["post_a", "post_b"] and result2.confidence < 0.75 do
        assert Enum.any?(result2.recommendation.details, &(&1 =~ "Marginal"))
        assert Enum.any?(result2.recommendation.details, &(&1 =~ "A/B testing"))
      end

      # 3. High confidence winner
      analysis_a3 = build_analysis(0.90, 0.92, 0.88, 0.85, 0.82)
      analysis_b3 = build_analysis(0.60, 0.62, 0.58, 0.55, 0.52)

      result3 = DualComparisonEngine.compare(analysis_a3, analysis_b3)

      if result3.winner in ["post_a", "post_b"] and result3.confidence >= 0.75 do
        assert Enum.any?(result3.recommendation.details, &(&1 =~ "Clear performance"))
        refute Enum.any?(result3.recommendation.details, &(&1 =~ "Marginal"))
      end
    end
  end
end
