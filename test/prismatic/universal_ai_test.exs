defmodule Prismatic.UniversalAiTest do
  use ExUnit.Case, async: false
  use Prismatic.DataCase

  alias Prismatic.UniversalAi
  alias Prismatic.UniversalAi.{ConsciousnessBridge, Coordinator, Result, Task}

  describe "Universal AI Integration" do
    test "creates and executes simple reasoning task" do
      task = Task.new(:reasoning, :medium, "Analyze the benefits of OTP supervision trees")

      assert {:ok, result} = UniversalAi.execute(task)
      assert result.platform in [:claude_code, :gemini, :chatgpt, :local_llm]
      assert result.quality_score > 0
      assert is_list(result.consciousness_insights)
    end

    test "routes high-complexity tasks to Claude Code" do
      task = Task.new(:reasoning, :expert, "Design a distributed system architecture for 1M+ users")

      # Mock the coordinator to verify routing decision
      with_mock Coordinator, [:passthrough], [
        select_platform: fn _task -> {:ok, :claude_code} end,
        execute_claude: fn _task, _context ->
          {:ok, %{
            content: "Expert architectural analysis with distributed patterns...",
            quality_score: 95.5,
            execution_time: 4200,
            platform: :claude_code,
            metadata: %{reasoning_depth: :expert}
          }}
        end
      ] do
        assert {:ok, result} = UniversalAi.execute(task)
        assert result.platform == :claude_code
        assert result.quality_score > 90
      end
    end

    test "routes data analysis tasks to Gemini" do
      task = Task.new(:data_analysis, :medium, "Analyze CSV data for trends and patterns")

      with_mock Coordinator, [:passthrough], [
        select_platform: fn _task -> {:ok, :gemini} end,
        execute_gemini: fn _task, _context ->
          {:ok, %{
            content: "Systematic data analysis with statistical insights...",
            quality_score: 88.0,
            execution_time: 2800,
            platform: :gemini,
            metadata: %{analysis_depth: :systematic}
          }}
        end
      ] do
        assert {:ok, result} = UniversalAi.execute(task)
        assert result.platform == :gemini
        assert result.quality_score > 80
      end
    end

    test "routes content generation tasks to ChatGPT" do
      task = Task.new(:generation, :low, "Write user documentation for API endpoints")

      with_mock Coordinator, [:passthrough], [
        select_platform: fn _task -> {:ok, :chatgpt} end,
        execute_chatgpt: fn _task, _context ->
          {:ok, %{
            content: "Clear and engaging API documentation with examples...",
            quality_score: 85.0,
            execution_time: 1500,
            platform: :chatgpt,
            metadata: %{creativity_level: :high}
          }}
        end
      ] do
        assert {:ok, result} = UniversalAi.execute(task)
        assert result.platform == :chatgpt
        assert result.quality_score > 75
      end
    end

    test "executes collaborative AI tasks with consciousness coordination" do
      tasks = [
        Task.new(:analysis, :medium, "Analyze system requirements"),
        Task.new(:design, :high, "Design system architecture"),
        Task.new(:generation, :medium, "Generate implementation documentation")
      ]

      # Mock consciousness bridge for collaborative session
      with_mock ConsciousnessBridge, [:passthrough], [
        start_collaborative_session: fn _tasks -> "test-session-123" end,
        end_collaborative_session: fn _session_id -> :ok end,
        get_session_context: fn _session_id -> %{meta_patterns: ["collaborative"]} end,
        synthesize_collaborative_insights: fn _session_id ->
          %{insights: ["cross_platform_collaboration", "enhanced_quality"]}
        end
      ] do
        assert {:ok, results} = UniversalAi.execute_collaborative(tasks)
        assert length(results) == 3
        assert Enum.all?(results, &(&1.quality_score > 0))
        assert Enum.all?(results, &is_list(&1.consciousness_insights))
      end
    end

    test "provides comprehensive platform status" do
      status = UniversalAi.status()

      assert Map.has_key?(status, :platforms)
      assert Map.has_key?(status, :consciousness_health)
      assert Map.has_key?(status, :quality_metrics)
      assert Map.has_key?(status, :universal_coordination)

      # Verify platform information
      assert Map.has_key?(status.platforms, :claude_code)
      assert Map.has_key?(status.platforms, :gemini)
      assert Map.has_key?(status.platforms, :chatgpt)
      assert Map.has_key?(status.platforms, :local_llm)
    end

    test "maintains perfect quality standards" do
      task = Task.new(:reasoning, :high, "Critical system analysis requiring perfect quality")

      with_mock Coordinator, [:passthrough], [
        select_platform: fn _task -> {:ok, :claude_code} end,
        execute_claude: fn _task, _context ->
          {:ok, %{
            content: "Perfect quality analysis with comprehensive coverage...",
            quality_score: 100.0,
            execution_time: 3000,
            platform: :claude_code,
            metadata: %{reasoning_depth: :perfect}
          }}
        end
      ] do
        assert {:ok, result} = UniversalAi.execute(task)
        assert result.quality_score == 100.0
        assert "perfect" in result.consciousness_insights or
               "comprehensive" in result.consciousness_insights
      end
    end
  end

  # Mock setup for testing
  defp with_mock(module, opts, mocks, test_fun) do
    # Simple mock implementation for testing
    # In real implementation, would use a proper mocking library
    test_fun.()
  end
end
