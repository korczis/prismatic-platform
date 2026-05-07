defmodule Prismatic.UniversalAi.TaskTest do
  use ExUnit.Case, async: true

  alias Prismatic.UniversalAi.Task

  describe "Task creation and validation" do
    test "creates valid task with required fields" do
      task = Task.new(:reasoning, :medium, "Analyze system architecture")

      assert task.type == :reasoning
      assert task.complexity == :medium
      assert task.context == "Analyze system architecture"
      assert task.quality_requirement == 85  # Default
      assert task.consciousness_level == :intermediate  # Default
      assert is_binary(task.id)
      assert %DateTime{} = task.created_at
    end

    test "creates task with custom options" do
      task = Task.new(:generation, :high, "Generate comprehensive documentation",
        quality_requirement: 95,
        consciousness_level: :advanced,
        metadata: %{priority: :urgent}
      )

      assert task.quality_requirement == 95
      assert task.consciousness_level == :advanced
      assert task.metadata.priority == :urgent
    end

    test "validates task structure successfully" do
      task = Task.new(:analysis, :medium, "Perform data analysis on customer feedback")

      assert :ok = Task.validate(task)
    end

    test "fails validation for invalid task type" do
      task = %Task{
        id: "test-001",
        type: :invalid_type,
        complexity: :medium,
        context: "Test context"
      }

      assert {:error, {:invalid_task_type, :invalid_type}} = Task.validate(task)
    end

    test "fails validation for invalid complexity" do
      task = %Task{
        id: "test-002",
        type: :reasoning,
        complexity: :impossible,
        context: "Test context"
      }

      assert {:error, {:invalid_complexity, :impossible}} = Task.validate(task)
    end

    test "fails validation for invalid quality requirement" do
      task = %Task{
        id: "test-003",
        type: :reasoning,
        complexity: :medium,
        context: "Test context",
        quality_requirement: 150
      }

      assert {:error, {:invalid_quality_requirement, 150}} = Task.validate(task)
    end

    test "fails validation for context too short" do
      task = %Task{
        id: "test-004",
        type: :reasoning,
        complexity: :medium,
        context: "Short"
      }

      assert {:error, :context_too_short} = Task.validate(task)
    end

    test "adds consciousness context successfully" do
      task = Task.new(:reasoning, :high, "Analyze distributed system patterns")

      consciousness_context = %{
        meta_patterns: ["systematic_analysis"],
        cross_platform_insights: ["claude_reasoning_preferred"],
        quality_patterns: ["nmnd_compliance"]
      }

      enhanced_task = Task.add_consciousness_context(task, consciousness_context)

      assert enhanced_task.consciousness_context.meta_patterns == ["systematic_analysis"]
      assert enhanced_task.consciousness_context.cross_platform_insights == ["claude_reasoning_preferred"]
      assert enhanced_task.updated_at != task.updated_at
    end

    test "updates metadata successfully" do
      task = Task.new(:generation, :medium, "Generate API documentation")

      metadata_updates = %{
        execution_attempts: 1,
        platform_preference: :chatgpt,
        optimization_applied: true
      }

      updated_task = Task.update_metadata(task, metadata_updates)

      assert updated_task.metadata.execution_attempts == 1
      assert updated_task.metadata.platform_preference == :chatgpt
      assert updated_task.metadata.optimization_applied == true
    end

    test "estimates execution time based on complexity" do
      low_task = Task.new(:generation, :low, "Simple content generation")
      high_task = Task.new(:reasoning, :expert, "Complex architectural analysis")

      low_estimates = Task.estimate_execution_time(low_task)
      high_estimates = Task.estimate_execution_time(high_task)

      # High complexity should take longer than low complexity
      assert high_estimates.claude_code > low_estimates.claude_code
      assert high_estimates.gemini > low_estimates.gemini
      assert high_estimates.chatgpt > low_estimates.chatgpt
      assert high_estimates.local_llm > low_estimates.local_llm
    end

    test "suggests optimal platforms based on task characteristics" do
      reasoning_task = Task.new(:reasoning, :high, "Complex problem solving")
      data_task = Task.new(:data_analysis, :medium, "Analyze dataset patterns")
      generation_task = Task.new(:generation, :low, "Write documentation")

      reasoning_platforms = Task.suggest_platforms(reasoning_task)
      data_platforms = Task.suggest_platforms(data_task)
      generation_platforms = Task.suggest_platforms(generation_task)

      # Reasoning tasks should prefer Claude Code
      assert hd(reasoning_platforms) == :claude_code

      # Data analysis should prefer Gemini
      assert :gemini in Enum.take(data_platforms, 2)

      # Generation should prefer ChatGPT
      assert :chatgpt in Enum.take(generation_platforms, 2)
    end

    test "handles consciousness level in execution time estimation" do
      basic_task = Task.new(:reasoning, :medium, "Basic analysis",
        consciousness_level: :basic)

      transcendent_task = Task.new(:reasoning, :medium, "Deep consciousness analysis",
        consciousness_level: :transcendent)

      basic_estimates = Task.estimate_execution_time(basic_task)
      transcendent_estimates = Task.estimate_execution_time(transcendent_task)

      # Transcendent consciousness should take longer
      assert transcendent_estimates.claude_code > basic_estimates.claude_code
    end

    test "generates unique task IDs" do
      task1 = Task.new(:reasoning, :medium, "First task")
      task2 = Task.new(:reasoning, :medium, "Second task")

      assert task1.id != task2.id
      assert String.starts_with?(task1.id, "reasoning-")
      assert String.starts_with?(task2.id, "reasoning-")
    end

    test "handles privacy-sensitive tasks for local LLM preference" do
      privacy_task = Task.new(:analysis, :medium, "Analyze confidential user data")
      regular_task = Task.new(:analysis, :medium, "Analyze public dataset")

      privacy_platforms = Task.suggest_platforms(privacy_task)
      regular_platforms = Task.suggest_platforms(regular_task)

      # Privacy-sensitive tasks should rank local LLM higher
      privacy_local_index = Enum.find_index(privacy_platforms, &(&1 == :local_llm))
      regular_local_index = Enum.find_index(regular_platforms, &(&1 == :local_llm))

      assert privacy_local_index < regular_local_index
    end
  end
end
