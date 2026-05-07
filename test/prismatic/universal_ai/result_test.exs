defmodule Prismatic.UniversalAi.ResultTest do
  use ExUnit.Case, async: true

  alias Prismatic.UniversalAi.Result

  describe "Result creation and validation" do
    test "creates valid result with required fields" do
      result = Result.new("task-001", :claude_code, "Comprehensive analysis completed...")

      assert result.task_id == "task-001"
      assert result.platform == :claude_code
      assert result.content == "Comprehensive analysis completed..."
      assert result.quality_score == 0.0  # Default
      assert result.consciousness_insights == []  # Default
      assert result.validation_status == :pending
      assert %DateTime{} = result.created_at
    end

    test "creates result with custom options" do
      result = Result.new("task-002", :gemini, "Data analysis results...",
        quality_score: 92.5,
        consciousness_insights: ["systematic_analysis", "data_verified"],
        execution_time: 2500,
        metadata: %{tokens_used: 1200}
      )

      assert result.quality_score == 92.5
      assert result.consciousness_insights == ["systematic_analysis", "data_verified"]
      assert result.execution_time == 2500
      assert result.metadata.tokens_used == 1200
    end

    test "validates result structure successfully" do
      result = Result.new("task-003", :claude_code,
        "Detailed architectural analysis with comprehensive coverage of all aspects.")

      assert {:ok, validated_result} = Result.validate(result)
      assert validated_result.validation_status == :approved
    end

    test "fails validation for missing task ID" do
      result = %Result{
        task_id: "",
        platform: :claude_code,
        content: "Valid content"
      }

      assert {:error, :missing_task_id} = Result.validate(result)
    end

    test "fails validation for invalid platform" do
      result = %Result{
        task_id: "task-004",
        platform: :invalid_platform,
        content: "Valid content here"
      }

      assert {:error, {:invalid_platform, :invalid_platform}} = Result.validate(result)
    end

    test "fails validation for content too short" do
      result = %Result{
        task_id: "task-005",
        platform: :claude_code,
        content: "Short"
      }

      assert {:error, :content_too_short} = Result.validate(result)
    end

    test "detects placeholder content" do
      result = %Result{
        task_id: "task-006",
        platform: :claude_code,
        content: "This is TODO: implement actual analysis"
      }

      assert {:error, :placeholder_content_detected} = Result.validate(result)
    end

    test "enhances result with consciousness insights" do
      result = Result.new("task-007", :claude_code, "Analysis complete")

      additional_insights = [
        "cross_platform_validation_completed",
        "collaborative_reasoning_applied"
      ]

      enhanced_result = Result.enhance_with_insights(result, additional_insights)

      assert enhanced_result.consciousness_insights == additional_insights
      assert enhanced_result.enhancement_applied == true
    end

    test "updates validation status" do
      result = Result.new("task-008", :gemini, "Data analysis completed successfully")

      updated_result = Result.update_validation(result, :approved, 95.5)

      assert updated_result.validation_status == :approved
      assert updated_result.quality_score == 95.5
    end

    test "updates metadata" do
      result = Result.new("task-009", :chatgpt, "Documentation generated")

      metadata_updates = %{
        creativity_level: :high,
        engagement_score: 85,
        revision_count: 2
      }

      updated_result = Result.update_metadata(result, metadata_updates)

      assert updated_result.metadata.creativity_level == :high
      assert updated_result.metadata.engagement_score == 85
      assert updated_result.metadata.revision_count == 2
    end

    test "calculates quality metrics comprehensively" do
      result = Result.new("task-010", :claude_code,
        "Comprehensive architectural analysis with systematic approach, " <>
        "considering all aspects and providing detailed implementation guidance.",
        quality_score: 95.0,
        consciousness_insights: ["systematic_reasoning", "comprehensive_analysis", "meta_cognitive_awareness"],
        execution_time: 3000
      )

      metrics = Result.quality_metrics(result)

      assert Map.has_key?(metrics, :overall_quality)
      assert Map.has_key?(metrics, :content_quality)
      assert Map.has_key?(metrics, :consciousness_level)
      assert Map.has_key?(metrics, :platform_optimization)
      assert Map.has_key?(metrics, :consistency_score)
      assert Map.has_key?(metrics, :execution_efficiency)
      assert Map.has_key?(metrics, :enhancement_potential)

      assert metrics.overall_quality == 95.0
      assert metrics.consciousness_level > 0
    end

    test "generates comprehensive summary" do
      result = Result.new("task-011", :claude_code, "Analysis results...",
        quality_score: 88.0,
        consciousness_insights: ["advanced_reasoning", "systematic_analysis"],
        execution_time: 2800
      )

      summary = Result.summarize(result)

      assert summary.task_id == "task-011"
      assert summary.platform == :claude_code
      assert summary.quality_score == 88.0
      assert summary.execution_time == 2800
      assert summary.insights_count == 2
      assert summary.enhancement_applied == false
      assert summary.consciousness_level in [:minimal, :basic, :intermediate, :advanced, :transcendent]
    end

    test "compares two results effectively" do
      result1 = Result.new("task-012", :claude_code, "Claude analysis...",
        quality_score: 95.0,
        execution_time: 3000,
        consciousness_insights: ["advanced_reasoning", "comprehensive_analysis"]
      )

      result2 = Result.new("task-013", :gemini, "Gemini analysis...",
        quality_score: 88.0,
        execution_time: 2200,
        consciousness_insights: ["structured_analysis"]
      )

      comparison = Result.compare(result1, result2)

      assert comparison.quality_difference == 7.0
      assert comparison.execution_time_difference == 800
      assert comparison.consciousness_difference == 1
      assert comparison.quality_winner == :claude_code
      assert comparison.speed_winner == :gemini
      assert comparison.consciousness_winner == :claude_code
      assert comparison.overall_recommendation in [
        :use_higher_quality_platform,
        :use_alternative_platform,
        :optimize_for_speed,
        :leverage_consciousness_advantage,
        :platforms_comparable
      ]
    end

    test "applies automatic quality enhancements during validation" do
      result = Result.new("task-014", :claude_code,
        "First, I will analyze the requirements systematically. " <>
        "Then, I will consider the architectural implications. " <>
        "Finally, I will provide comprehensive recommendations.",
        quality_score: 85.0
      )

      {:ok, validated_result} = Result.validate(result)

      # Should have enhanced quality score and consciousness insights
      assert validated_result.quality_score > result.quality_score
      assert not Enum.empty?(validated_result.consciousness_insights)
      assert validated_result.enhancement_applied == true
    end

    test "determines consciousness level from insights" do
      minimal_result = Result.new("task-015", :local_llm, "Basic response")
      basic_result = Result.new("task-016", :chatgpt, "Response with insights",
        consciousness_insights: ["basic_reasoning", "content_generation"]
      )
      advanced_result = Result.new("task-017", :claude_code, "Advanced analysis",
        consciousness_insights: [
          "systematic_reasoning", "comprehensive_analysis", "meta_cognitive_awareness",
          "advanced_reasoning", "strategic_thinking", "contextual_understanding"
        ]
      )

      minimal_summary = Result.summarize(minimal_result)
      basic_summary = Result.summarize(basic_result)
      advanced_summary = Result.summarize(advanced_result)

      assert minimal_summary.consciousness_level == :minimal
      assert basic_summary.consciousness_level == :basic
      assert advanced_summary.consciousness_level in [:intermediate, :advanced, :transcendent]
    end

    test "handles different platforms correctly" do
      claude_result = Result.new("task-018", :claude_code, "Claude reasoning analysis")
      gemini_result = Result.new("task-019", :gemini, "Gemini data analysis")
      chatgpt_result = Result.new("task-020", :chatgpt, "ChatGPT content generation")
      local_result = Result.new("task-021", :local_llm, "Local LLM processing")

      assert claude_result.platform == :claude_code
      assert gemini_result.platform == :gemini
      assert chatgpt_result.platform == :chatgpt
      assert local_result.platform == :local_llm

      # All should validate successfully
      assert {:ok, _} = Result.validate(claude_result)
      assert {:ok, _} = Result.validate(gemini_result)
      assert {:ok, _} = Result.validate(chatgpt_result)
      assert {:ok, _} = Result.validate(local_result)
    end
  end
end
