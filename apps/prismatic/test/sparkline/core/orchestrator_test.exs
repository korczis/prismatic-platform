defmodule Sparkline.Core.OrchestratorTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureLog

  alias Sparkline.Core.Orchestrator

  @sample_text "Artificial intelligence will revolutionize healthcare in the next decade"
  @long_text String.duplicate("This is a long statement about AI. ", 100)

  describe "analyze/1" do
    test "executes LITE mode analysis by default" do
      request = %{text: @sample_text}

      assert {:ok, result} = Orchestrator.analyze(request)
      assert result.mode == :lite
      assert is_map(result.lite_results)
      assert is_nil(result.core_results)
      assert result.orchestration_time_ms < 10
      assert is_binary(result.request_id)
      assert String.starts_with?(result.request_id, "sparkline_")
    end

    test "executes LITE mode when explicitly requested" do
      request = %{text: @sample_text, mode: :lite}

      assert {:ok, result} = Orchestrator.analyze(request)
      assert result.mode == :lite
      assert is_map(result.lite_results)
      assert is_nil(result.core_results)
      assert result.orchestration_time_ms < 10
    end

    test "executes CORE mode when requested" do
      request = %{text: @sample_text, mode: :core}

      assert {:ok, result} = Orchestrator.analyze(request)
      assert result.mode == :core
      assert is_map(result.lite_results)
      assert is_map(result.core_results)
      assert Map.has_key?(result.core_results, :distribution)
      assert Map.has_key?(result.core_results, :platform)
      assert Map.has_key?(result.core_results, :counterfactual)
      assert Map.has_key?(result.core_results, :audience)
      # Should be fast even in CORE
      assert result.orchestration_time_ms < 100
    end

    test "validates request format" do
      assert {:error, :invalid_request_format} = Orchestrator.analyze("not a map")
      assert {:error, :invalid_request_format} = Orchestrator.analyze(nil)
      assert {:error, :missing_text} = Orchestrator.analyze(%{})
      assert {:error, :invalid_text_type} = Orchestrator.analyze(%{text: 123})
    end

    test "rejects text that is too long" do
      huge_text = String.duplicate("a", 10_001)
      request = %{text: huge_text}

      assert {:error, {:text_too_long, 10_000}} = Orchestrator.analyze(request)
    end

    test "rejects invalid modes" do
      request = %{text: @sample_text, mode: :invalid}

      assert {:error, {:invalid_mode, :invalid}} = Orchestrator.analyze(request)
    end

    test "includes author when provided" do
      request = %{
        text: @sample_text,
        author: "test_author",
        mode: :lite
      }

      assert {:ok, result} = Orchestrator.analyze(request)
      assert result.metadata.author == "test_author"
    end

    test "includes context when provided" do
      request = %{
        text: @sample_text,
        context: %{
          epistemic: %{source: "academic"},
          platforms: [:twitter, :linkedin]
        },
        mode: :core
      }

      assert {:ok, result} = Orchestrator.analyze(request)
      assert is_map(result.core_results)
    end

    test "handles component failures gracefully in CORE mode" do
      # This test assumes some components might fail with certain inputs
      request = %{
        # Empty text might cause some components to fail
        text: "",
        mode: :core
      }

      capture_log(fn ->
        assert {:ok, result} = Orchestrator.analyze(request)
        assert result.mode == :core
        # Should still return a result even if some components fail
        assert is_map(result.lite_results) or is_map(result.core_results)
      end)
    end

    test "summary includes appropriate fields for LITE mode" do
      request = %{text: @sample_text, mode: :lite}

      assert {:ok, result} = Orchestrator.analyze(request)
      assert is_map(result.summary)
      assert Map.has_key?(result.summary, :confidence_score)
      assert Map.has_key?(result.summary, :credibility)
      assert is_nil(result.summary.viral_potential)
      assert is_nil(result.summary.platform_fit)
      assert is_nil(result.summary.counterfactuals)
      assert is_binary(result.summary.recommendation)
    end

    test "summary includes all fields for CORE mode" do
      request = %{text: @sample_text, mode: :core}

      assert {:ok, result} = Orchestrator.analyze(request)
      assert is_map(result.summary)
      assert Map.has_key?(result.summary, :confidence_score)
      assert Map.has_key?(result.summary, :credibility)
      assert Map.has_key?(result.summary, :viral_potential)
      assert Map.has_key?(result.summary, :platform_fit)
      assert Map.has_key?(result.summary, :counterfactuals)
      assert Map.has_key?(result.summary, :audience_segments)
      assert is_binary(result.summary.recommendation)
    end
  end

  describe "auto_analyze/1" do
    test "selects LITE mode for short text" do
      request = %{text: "Short statement"}

      assert {:ok, result} = Orchestrator.auto_analyze(request)
      assert result.mode == :lite
    end

    test "selects CORE mode for long text" do
      request = %{text: @long_text}

      assert {:ok, result} = Orchestrator.auto_analyze(request)
      assert result.mode == :core
    end

    test "selects CORE mode when platforms specified" do
      request = %{
        text: "Short text",
        context: %{platforms: [:twitter]}
      }

      assert {:ok, result} = Orchestrator.auto_analyze(request)
      assert result.mode == :core
    end

    test "selects CORE mode when segments specified" do
      request = %{
        text: "Short text",
        context: %{segments: [:technical]}
      }

      assert {:ok, result} = Orchestrator.auto_analyze(request)
      assert result.mode == :core
    end
  end

  describe "performance characteristics" do
    test "orchestration overhead is under 10ms" do
      request = %{text: @sample_text, mode: :lite}

      measurements =
        for _ <- 1..10 do
          assert {:ok, result} = Orchestrator.analyze(request)
          result.orchestration_time_ms
        end

      avg_time = Enum.sum(measurements) / length(measurements)
      max_time = Enum.max(measurements)

      assert avg_time < 10, "Average orchestration time #{avg_time}ms exceeds 10ms limit"
      assert max_time < 15, "Max orchestration time #{max_time}ms exceeds reasonable limit"
    end

    test "CORE mode executes components in parallel" do
      request = %{text: @sample_text, mode: :core}

      start = System.monotonic_time(:millisecond)
      assert {:ok, result} = Orchestrator.analyze(request)
      total_time = System.monotonic_time(:millisecond) - start

      # Sum of component execution times
      component_times =
        if result.core_results do
          Enum.reduce(result.core_results, 0, fn {_component, data}, acc ->
            acc + Map.get(data, :execution_time_ms, 0)
          end)
        else
          0
        end

      epistemic_time = Map.get(result.lite_results, :execution_time_ms, 0)
      total_component_time = component_times + epistemic_time

      # Total time should be less than sum of components (parallel execution)
      # Allow some overhead for task spawning and coordination
      assert total_time < total_component_time * 0.6,
             "Parallel execution not efficient: total=#{total_time}ms, components=#{total_component_time}ms"
    end
  end

  describe "error handling" do
    test "collects errors from failed components" do
      # Assuming empty text causes failures in some components
      request = %{text: "", mode: :core}

      capture_log(fn ->
        assert {:ok, result} = Orchestrator.analyze(request)
        # Errors should be collected but not fail the entire operation
        assert is_list(result.errors)
      end)
    end

    test "handles timeouts gracefully" do
      request = %{
        text: @sample_text,
        mode: :core,
        # Very short timeout
        options: [timeout: 1]
      }

      capture_log(fn ->
        assert {:ok, result} = Orchestrator.analyze(request)
        assert is_map(result)
        # Should complete even with timeout
      end)
    end
  end
end
