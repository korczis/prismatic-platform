defmodule Prismatic.UniversalAi.ResultNMNDTest do
  @moduledoc """
  Regression tests for NMND compliance in Universal AI Result module.

  Ensures that the assess_consistency function has no placeholder implementations
  and provides comprehensive platform-specific consistency scoring.
  """

  use ExUnit.Case
  alias Prismatic.UniversalAi.Result

  describe "assess_consistency/1 - NMND compliance" do
    test "returns platform-specific consistency scores for claude_code" do
      result = %Result{
        task_id: "test-001",
        platform: :claude_code,
        content: "Test analysis content",
        quality_score: 95.0,
        consciousness_insights: ["systematic_reasoning", "comprehensive_analysis"],
        metadata: %{reasoning_depth: :advanced},
        execution_time: 2500,
        validation_status: :approved,
        created_at: DateTime.utc_now(),
        enhancement_applied: true
      }

      # Use the private function via public quality_metrics
      metrics = Result.quality_metrics(result)
      consistency_score = metrics.consistency_score

      assert consistency_score > 95.0
      assert consistency_score <= 100.0
      refute consistency_score == 95.0  # Should not be hardcoded placeholder value
    end

    test "calculates different scores for different platforms" do
      base_result = %Result{
        task_id: "test-001",
        content: "Test content",
        quality_score: 90.0,
        consciousness_insights: ["test"],
        metadata: %{},
        execution_time: 3000,
        validation_status: :pending,
        created_at: DateTime.utc_now(),
        enhancement_applied: false
      }

      platforms = [:claude_code, :gemini, :chatgpt, :local_llm]

      scores = platforms
      |> Enum.map(fn platform ->
        result = %{base_result | platform: platform}
        metrics = Result.quality_metrics(result)
        {platform, metrics.consistency_score}
      end)
      |> Map.new()

      # All platforms should have different consistency calculations
      unique_scores = scores |> Map.values() |> Enum.uniq()
      assert length(unique_scores) > 1, "Platform-specific calculations should differ"

      # All scores should be reasonable (not hardcoded 95.0)
      Enum.each(scores, fn {platform, score} ->
        assert score >= 85.0 and score <= 105.0,
               "Platform #{platform} consistency score #{score} out of reasonable range"
      end)
    end

    test "accounts for enhancement and validation status" do
      base_result = %Result{
        task_id: "test-001",
        platform: :claude_code,
        content: "Test content",
        quality_score: 90.0,
        consciousness_insights: ["test"],
        metadata: %{},
        execution_time: 3000,
        created_at: DateTime.utc_now()
      }

      # Test different enhancement/validation combinations
      combinations = [
        {false, :pending},
        {false, :approved},
        {true, :pending},
        {true, :approved}
      ]

      scores = combinations
      |> Enum.map(fn {enhanced, status} ->
        result = %{base_result | enhancement_applied: enhanced, validation_status: status}
        metrics = Result.quality_metrics(result)
        {{enhanced, status}, metrics.consistency_score}
      end)
      |> Map.new()

      # Enhanced + approved should have highest score
      max_score = scores[{true, :approved}]
      min_score = scores[{false, :pending}]

      assert max_score > min_score,
             "Enhancement and validation status should affect consistency scores"

      # All scores should be calculated (not hardcoded)
      scores
      |> Map.values()
      |> Enum.each(fn score ->
        refute score == 95.0, "Consistency score should not be hardcoded placeholder"
      end)
    end

    test "handles edge cases without returning nil" do
      edge_cases = [
        %Result{
          task_id: "edge-001",
          platform: :claude_code,
          content: "",
          quality_score: 0.0,
          consciousness_insights: [],
          metadata: %{},
          execution_time: 0,
          validation_status: :rejected,
          created_at: DateTime.utc_now(),
          enhancement_applied: false
        },
        %Result{
          task_id: "edge-002",
          platform: :local_llm,
          content: "x",
          quality_score: 100.0,
          consciousness_insights: ["a", "b", "c", "d", "e"],
          metadata: %{experimental_features: true},
          execution_time: 100_000,
          validation_status: :approved,
          created_at: DateTime.utc_now(),
          enhancement_applied: true
        }
      ]

      Enum.each(edge_cases, fn result ->
        metrics = Result.quality_metrics(result)
        consistency_score = metrics.consistency_score

        assert is_number(consistency_score), "Consistency score should be numeric"
        assert consistency_score >= 0, "Consistency score should not be negative"
        refute is_nil(consistency_score), "Consistency score should never be nil"
      end)
    end
  end

  describe "NMND regression prevention" do
    test "no function returns placeholder values" do
      result = %Result{
        task_id: "nmnd-test",
        platform: :claude_code,
        content: "Comprehensive test content with systematic analysis patterns",
        quality_score: 88.5,
        consciousness_insights: ["systematic_reasoning", "comprehensive_analysis"],
        metadata: %{reasoning_depth: :advanced},
        execution_time: 2200,
        validation_status: :approved,
        created_at: DateTime.utc_now(),
        enhancement_applied: true
      }

      metrics = Result.quality_metrics(result)

      # Ensure all metrics are calculated (not placeholder values)
      assert metrics.overall_quality == 88.5
      assert is_number(metrics.content_quality) and metrics.content_quality > 0
      assert is_number(metrics.consciousness_level) and metrics.consciousness_level > 0
      assert is_number(metrics.platform_optimization) and metrics.platform_optimization > 0
      assert is_number(metrics.consistency_score) and metrics.consistency_score > 0
      assert is_number(metrics.execution_efficiency) and metrics.execution_efficiency > 0
      assert is_number(metrics.enhancement_potential) and metrics.enhancement_potential >= 0

      # No metric should be a hardcoded placeholder
      refute Enum.any?(Map.values(metrics), &(&1 == 95.0))
      refute Enum.any?(Map.values(metrics), &(&1 == 0))
    end
  end
end
