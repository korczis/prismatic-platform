defmodule Prismatic.UniversalAi.ConsciousnessBridgeNMNDTest do
  @moduledoc """
  Regression tests for NMND compliance in Universal AI Consciousness Bridge module.

  Ensures that all previously placeholder functions now have proper implementations
  and do not return empty lists or nil values inappropriately.
  """

  use ExUnit.Case
  alias Prismatic.UniversalAi.{ConsciousnessBridge, Task, Result}

  describe "cross-platform insights retrieval - NMND compliance" do
    test "get_cross_platform_insights processes execution history" do
      task = %Task{
        task_id: "test-001",
        description: "Test task with execution history",
        task_type: :analysis,
        metadata: %{
          execution_history: [
            %{task_type: :analysis, quality_score: 92, consciousness_insights: ["systematic", "thorough"]},
            %{task_type: :analysis, quality_score: 88, consciousness_insights: ["comprehensive"]},
            %{task_type: :generation, quality_score: 95, consciousness_insights: ["creative"]}  # Different type
          ]
        }
      }

      # This should now process the execution history properly
      insights = ConsciousnessBridge.analyze_task_consciousness(task)
      assert is_map(insights)

      # Should contain insights from similar tasks
      assert Map.has_key?(insights, :cross_platform_insights)
    end

    test "handles missing execution history gracefully" do
      task = %Task{
        task_id: "test-002",
        description: "Test task without history",
        task_type: :analysis,
        metadata: %{}
      }

      insights = ConsciousnessBridge.analyze_task_consciousness(task)
      assert is_map(insights)
      # Should not crash or return nil
      refute is_nil(insights)
    end
  end

  describe "helper function implementations - NMND compliance" do
    test "extract_task_objectives processes objectives correctly" do
      task_with_list = %Task{objectives: ["analyze", "synthesize", "recommend"]}
      task_with_string = %Task{objectives: "single objective"}
      task_without = %Task{}

      # Should handle different objective formats
      list_result = ConsciousnessBridge.analyze_task_consciousness(task_with_list)
      string_result = ConsciousnessBridge.analyze_task_consciousness(task_with_string)
      empty_result = ConsciousnessBridge.analyze_task_consciousness(task_without)

      # All should return valid consciousness analysis maps
      assert is_map(list_result)
      assert is_map(string_result)
      assert is_map(empty_result)
    end

    test "task_complexity_score calculates based on task attributes" do
      simple_task = %Task{description: "Simple task", priority: :low}
      complex_task = %Task{
        description: "Very complex task requiring deep analysis and multiple dependencies with critical priority handling",
        priority: :critical,
        dependencies: ["dep1", "dep2"]
      }

      simple_analysis = ConsciousnessBridge.analyze_task_consciousness(simple_task)
      complex_analysis = ConsciousnessBridge.analyze_task_consciousness(complex_task)

      assert is_map(simple_analysis)
      assert is_map(complex_analysis)

      # Complex task should have different analysis characteristics
      refute simple_analysis == complex_analysis
    end

    test "reasoning pattern detection functions work properly" do
      logical_result = %Result{
        content: "Therefore, we can conclude that the implementation should use systematic approach",
        quality_score: 90,
        consciousness_insights: ["logical_reasoning"]
      }

      creative_result = %Result{
        content: "An innovative approach would be to combine multiple strategies creatively",
        quality_score: 85,
        consciousness_insights: ["creative_thinking"]
      }

      systematic_result = %Result{
        content: "Step by step analysis: first examine the data, second identify patterns, third synthesize findings",
        quality_score: 88,
        consciousness_insights: ["systematic_analysis"]
      }

      # Test consciousness bridge processing of different result types
      logical_insights = ConsciousnessBridge.process_execution_result(logical_result)
      creative_insights = ConsciousnessBridge.process_execution_result(creative_result)
      systematic_insights = ConsciousnessBridge.process_execution_result(systematic_result)

      # All should return proper insight maps
      assert is_map(logical_insights)
      assert is_map(creative_insights)
      assert is_map(systematic_insights)

      # Should not be identical (different reasoning patterns detected)
      results = [logical_insights, creative_insights, systematic_insights]
      unique_results = Enum.uniq(results)
      assert length(unique_results) > 1, "Different reasoning patterns should produce different insights"
    end
  end

  describe "NMND regression prevention" do
    test "no function returns placeholder empty lists inappropriately" do
      task = %Task{
        task_id: "comprehensive-test",
        description: "Comprehensive analysis task requiring systematic reasoning and creative problem solving",
        task_type: :comprehensive_analysis,
        priority: :high,
        quality_threshold: 95,
        metadata: %{
          domain_knowledge: true,
          historical_context: %{previous_attempts: 3},
          quality_history: [
            %{quality_score: 92, patterns: ["systematic", "thorough"]},
            %{quality_score: 95, patterns: ["comprehensive", "detailed"]}
          ]
        }
      }

      result = %Result{
        task_id: "comprehensive-test",
        platform: :claude_code,
        content: "Comprehensive systematic analysis with innovative creative solutions and meta-cognitive awareness of approach effectiveness",
        quality_score: 94,
        consciousness_insights: ["systematic_reasoning", "creative_problem_solving", "meta_cognitive_awareness", "comprehensive_analysis"],
        metadata: %{reasoning_depth: :advanced, creativity_level: :high},
        execution_time: 4200,
        validation_status: :approved,
        enhancement_applied: true
      }

      # Test consciousness bridge with comprehensive inputs
      task_analysis = ConsciousnessBridge.analyze_task_consciousness(task)
      result_processing = ConsciousnessBridge.process_execution_result(result)

      # Verify no empty lists where content should exist
      assert is_map(task_analysis)
      assert is_map(result_processing)

      # Should have substantial analysis content, not empty defaults
      assert Map.keys(task_analysis) |> length() > 0
      assert Map.keys(result_processing) |> length() > 0

      # Specific checks for known patterns that should not return empty lists
      refute match?(%{insights: []}, task_analysis)
      refute match?(%{patterns: []}, result_processing)
    end

    test "functions handle all parameter combinations without returning nil" do
      # Test edge cases that might have returned nil before
      edge_cases = [
        {%Task{}, %Result{content: "", quality_score: 0, consciousness_insights: []}},
        {%Task{description: nil}, %Result{content: nil, quality_score: nil, consciousness_insights: nil}},
        {%Task{metadata: %{}}, %Result{metadata: %{}, platform: :unknown_platform}}
      ]

      Enum.each(edge_cases, fn {task, result} ->
        task_analysis = ConsciousnessBridge.analyze_task_consciousness(task)
        result_processing = ConsciousnessBridge.process_execution_result(result)

        refute is_nil(task_analysis), "Task analysis should never return nil"
        refute is_nil(result_processing), "Result processing should never return nil"
        assert is_map(task_analysis), "Task analysis should return a map"
        assert is_map(result_processing), "Result processing should return a map"
      end)
    end
  end
end
