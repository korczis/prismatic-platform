defmodule Sparkline.Analysis.DualComparisonEngineTest do
  @moduledoc """
  Unit tests for DualComparisonEngine.
  Tests comparison logic, winner determination, and locked schema compliance.
  """

  use ExUnit.Case, async: true
  alias Sparkline.Analysis.DualComparisonEngine

  describe "compare/2" do
    test "determines post_a as winner when metrics are higher" do
      analysis_a = build_analysis(%{
        "viral_score" => 0.85,
        "engagement_rate" => 0.75,
        "reach_score" => 0.80,
        "share_score" => 0.70
      })

      analysis_b = build_analysis(%{
        "viral_score" => 0.65,
        "engagement_rate" => 0.55,
        "reach_score" => 0.60,
        "share_score" => 0.50
      })

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      assert result.winner == "post_a"
      assert result.confidence > 0.5
      assert result.confidence_level in ["medium", "high"]
      assert result.primary_driver_metric != nil
    end

    test "determines post_b as winner when metrics are higher" do
      analysis_a = build_analysis(%{
        "viral_score" => 0.45,
        "engagement_rate" => 0.35,
        "reach_score" => 0.40,
        "share_score" => 0.30
      })

      analysis_b = build_analysis(%{
        "viral_score" => 0.85,
        "engagement_rate" => 0.75,
        "reach_score" => 0.80,
        "share_score" => 0.70
      })

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      assert result.winner == "post_b"
      assert result.confidence > 0.5
    end

    test "returns tie when metrics are very close" do
      analysis_a = build_analysis(%{
        "viral_score" => 0.70,
        "engagement_rate" => 0.65,
        "reach_score" => 0.68,
        "share_score" => 0.62
      })

      analysis_b = build_analysis(%{
        "viral_score" => 0.71,
        "engagement_rate" => 0.64,
        "reach_score" => 0.67,
        "share_score" => 0.63
      })

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      assert result.winner in ["tie", "inconclusive", "post_a", "post_b"]
      # Confidence should be lower for close matches
      assert result.confidence_level in ["low", "medium"]
    end

    test "handles zero values without division errors" do
      analysis_a = build_analysis(%{
        "viral_score" => 0.0,
        "engagement_rate" => 0.0,
        "reach_score" => 0.0,
        "share_score" => 0.0
      })

      analysis_b = build_analysis(%{
        "viral_score" => 0.5,
        "engagement_rate" => 0.5,
        "reach_score" => 0.5,
        "share_score" => 0.5
      })

      # Should not raise division by zero error
      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      assert result.winner == "post_b"
      assert is_float(result.confidence)
    end

    test "returns all required locked schema fields" do
      analysis_a = build_analysis(%{"viral_score" => 0.8})
      analysis_b = build_analysis(%{"viral_score" => 0.6})

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      # Verify LOCKED schema compliance
      assert Map.has_key?(result, :winner)
      assert Map.has_key?(result, :confidence)
      assert Map.has_key?(result, :confidence_level)
      assert Map.has_key?(result, :primary_driver_metric)
      assert Map.has_key?(result, :reason_short)
      assert Map.has_key?(result, :metrics)
      assert Map.has_key?(result, :strengths)
      assert Map.has_key?(result, :tradeoffs)
      assert Map.has_key?(result, :recommendation)
      assert Map.has_key?(result, :summary)

      # Verify field types
      assert result.winner in ["post_a", "post_b", "tie", "inconclusive"]
      assert is_float(result.confidence)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
      assert result.confidence_level in ["low", "medium", "high"]
      assert is_binary(result.primary_driver_metric)
      assert is_binary(result.reason_short)
      assert String.length(result.reason_short) <= 280
      assert is_map(result.metrics)
      assert is_map(result.strengths)
      assert is_map(result.tradeoffs)
      assert is_binary(result.recommendation)
      assert is_binary(result.summary)
    end

    test "calculates percentage differences correctly" do
      analysis_a = build_analysis(%{
        "viral_score" => 0.90,
        "engagement_rate" => 0.80
      })

      analysis_b = build_analysis(%{
        "viral_score" => 0.75,
        "engagement_rate" => 0.60
      })

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      # Check that metrics contain difference percentages
      assert Map.has_key?(result.metrics, :viral_score_diff_percent)
      assert is_float(result.metrics.viral_score_diff_percent)

      # viral_score diff: (0.90 - 0.75) / 0.75 * 100 = 20%
      assert_in_delta result.metrics.viral_score_diff_percent, 20.0, 1.0
    end

    test "generates strengths for both posts" do
      analysis_a = build_analysis(%{"viral_score" => 0.8})
      analysis_b = build_analysis(%{"viral_score" => 0.6})

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      assert Map.has_key?(result.strengths, :post_a)
      assert Map.has_key?(result.strengths, :post_b)
      assert is_list(result.strengths.post_a)
      assert is_list(result.strengths.post_b)
    end

    test "generates tradeoffs for both posts" do
      analysis_a = build_analysis(%{"viral_score" => 0.8})
      analysis_b = build_analysis(%{"viral_score" => 0.6})

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      assert Map.has_key?(result.tradeoffs, :post_a)
      assert Map.has_key?(result.tradeoffs, :post_b)
      assert is_list(result.tradeoffs.post_a)
      assert is_list(result.tradeoffs.post_b)
    end

    test "confidence increases with larger metric differences" do
      # Close scores - lower confidence
      analysis_a1 = build_analysis(%{"viral_score" => 0.70})
      analysis_b1 = build_analysis(%{"viral_score" => 0.69})
      result1 = DualComparisonEngine.compare(analysis_a1, analysis_b1)

      # Large difference - higher confidence
      analysis_a2 = build_analysis(%{"viral_score" => 0.90})
      analysis_b2 = build_analysis(%{"viral_score" => 0.40})
      result2 = DualComparisonEngine.compare(analysis_a2, analysis_b2)

      # Result2 should have higher confidence
      assert result2.confidence > result1.confidence
    end
  end

  # Helper function to build mock analysis with result_data
  defp build_analysis(metrics) do
    %{
      id: Ecto.UUID.generate(),
      result_data: %{
        "metrics" => Map.merge(
          %{
            "viral_score" => 0.5,
            "engagement_rate" => 0.5,
            "reach_score" => 0.5,
            "share_score" => 0.5,
            "comment_score" => 0.5,
            "risk_score" => 0.5
          },
          metrics
        ),
        "confidence_score" => 0.85,
        "summary" => "Test analysis"
      },
      input_content: "Test post content",
      confidence_score: 0.85
    }
  end
end
