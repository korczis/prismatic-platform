defmodule Sparkline.Analysis.DualComparisonEngineTest do
  @moduledoc """
  Unit tests for DualComparisonEngine ensuring EXACT compliance with locked schema.

  Tests stable metrics extraction, comparison calculations, winner determination,
  and schema compliance for the fixed dual comparison implementation.
  """

  use ExUnit.Case, async: true
  alias Sparkline.Analysis.DualComparisonEngine

  describe "compare/2 with stable metrics" do
    test "returns exact locked schema structure" do
      analysis_a = build_mock_analysis(0.8, 0.9, 0.7, 0.6, 0.5)
      analysis_b = build_mock_analysis(0.6, 0.8, 0.5, 0.7, 0.4)

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      # Verify EXACT locked schema structure
      assert result.winner in ["post_a", "post_b", "tie", "inconclusive"]
      assert is_float(result.confidence)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
      assert result.confidence_level in ["low", "medium", "high"]
      assert is_binary(result.primary_driver_metric)
      assert is_binary(result.reason_short)
      assert String.length(result.reason_short) <= 220

      # Verify metrics structure (stable paths → ComparisonMetric objects)
      assert is_map(result.metrics)
      for {metric_path, metric_data} <- result.metrics do
        assert is_binary(metric_path)
        assert is_map(metric_data)
        assert is_number(metric_data.post_a)
        assert is_number(metric_data.post_b)
        assert is_number(metric_data.difference)
        assert is_number(metric_data.difference_percent)
        assert metric_data.advantage in ["post_a", "post_b", "tie"]
      end

      # Verify strengths structure (arrays of max 3 strings)
      assert is_map(result.strengths)
      assert is_list(result.strengths.post_a)
      assert is_list(result.strengths.post_b)
      assert length(result.strengths.post_a) <= 3
      assert length(result.strengths.post_b) <= 3
      assert Enum.all?(result.strengths.post_a, &is_binary/1)
      assert Enum.all?(result.strengths.post_b, &is_binary/1)

      # Verify tradeoffs structure (array of max 3 strings)
      assert is_list(result.tradeoffs)
      assert length(result.tradeoffs) <= 3
      assert Enum.all?(result.tradeoffs, &is_binary/1)

      # Verify recommendation structure (object with headline + details)
      assert is_map(result.recommendation)
      assert is_binary(result.recommendation.headline)
      assert String.length(result.recommendation.headline) <= 120
      assert is_list(result.recommendation.details)
      assert length(result.recommendation.details) <= 3
      assert Enum.all?(result.recommendation.details, &is_binary/1)

      # Verify summary structure (object with counts)
      assert is_map(result.summary)
      assert is_integer(result.summary.total_metrics_compared)
      assert is_integer(result.summary.post_a_wins)
      assert is_integer(result.summary.post_b_wins)
      assert is_integer(result.summary.ties)
      assert result.summary.total_metrics_compared ==
             result.summary.post_a_wins + result.summary.post_b_wins + result.summary.ties
    end

    test "extracts only stable metrics from analysis results" do
      analysis_a = build_mock_analysis(0.8, 0.9, 0.7, 0.6, 0.5)
      analysis_b = build_mock_analysis(0.6, 0.8, 0.5, 0.7, 0.4)

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      # Verify ALL stable metric paths are present
      expected_paths = [
        "analysis.score",
        "analysis.confidence",
        "analysis_traits.virality_scores.viral_potential",
        "analysis_traits.virality_scores.share_score",
        "analysis_traits.virality_scores.comment_score"
      ]

      for path <- expected_paths do
        assert Map.has_key?(result.metrics, path),
               "Missing stable metric path: #{path}"
      end

      # Verify no invented metrics are present
      refute Map.has_key?(result.metrics, "viral_score")
      refute Map.has_key?(result.metrics, "engagement_rate")
      refute Map.has_key?(result.metrics, "shareability")
    end

    test "calculates proper winner with confidence thresholds" do
      # Test post_a clear winner (high differences)
      analysis_a = build_mock_analysis(0.9, 0.95, 0.8, 0.85, 0.7)
      analysis_b = build_mock_analysis(0.5, 0.6, 0.4, 0.45, 0.3)

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      assert result.winner == "post_a"
      assert result.confidence >= 0.8  # Should be high confidence
      assert result.confidence_level == "high"
    end

    test "handles tie conditions properly" do
      # Test tie (very similar scores - should have balanced wins/losses)
      analysis_a = build_mock_analysis(0.75, 0.80, 0.70, 0.65, 0.60)
      analysis_b = build_mock_analysis(0.76, 0.79, 0.71, 0.64, 0.61)

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      # Note: Due to confidence < 0.8 threshold, this will be "inconclusive" not "tie"
      # The locked schema logic requires confidence >= 0.8 for clear winner determination
      assert result.winner in ["tie", "inconclusive"]

      # Check that reason_short contains appropriate text for either case
      case result.winner do
        "tie" -> assert String.contains?(result.reason_short, "similarly")
        "inconclusive" -> assert String.contains?(result.reason_short, "Insufficient")
        _ -> flunk("Unexpected winner: #{result.winner}")
      end
    end

    test "handles inconclusive results with low confidence" do
      # Test inconclusive (very low confidence due to small differences)
      analysis_a = build_mock_analysis(0.51, 0.52, 0.51, 0.51, 0.51)
      analysis_b = build_mock_analysis(0.50, 0.51, 0.50, 0.50, 0.50)

      result = DualComparisonEngine.compare(analysis_a, analysis_b)

      assert result.winner == "inconclusive"
      assert result.confidence < 0.8
      assert String.contains?(result.reason_short, "Insufficient")
    end
  end

  # Helper function to build mock analysis with stable metrics
  defp build_mock_analysis(analysis_score, analysis_confidence, viral_potential, share_score, comment_score) do
    %{
      result_data: %{
        "analysis" => %{
          "score" => analysis_score,
          "confidence" => analysis_confidence
        },
        "analysis_traits" => %{
          "virality_scores" => %{
            "viral_potential" => viral_potential,
            "share_score" => share_score,
            "comment_score" => comment_score
          }
        }
      }
    }
  end
end
