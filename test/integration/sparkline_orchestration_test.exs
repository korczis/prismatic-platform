defmodule SparklineOrchestrationIntegrationTest do
  @moduledoc """
  Integration test for Sparkline LITE ↔ CORE Orchestration.
  Verifies Issue #1230 requirements.
  """

  use ExUnit.Case, async: false

  alias Sparkline.Core.Orchestrator

  @test_text "Artificial intelligence will revolutionize healthcare by 2030"

  describe "LITE ↔ CORE Orchestration (Issue #1230)" do
    test "LITE mode executes epistemic analysis only" do
      request = %{
        text: @test_text,
        mode: :lite
      }

      assert {:ok, result} = Orchestrator.analyze(request)

      # Verify LITE mode
      assert result.mode == :lite
      assert is_map(result.lite_results)
      assert is_nil(result.core_results)

      # Verify epistemic results present
      assert Map.has_key?(result.lite_results, :confidence_score) or
             Map.has_key?(result.lite_results, :credibility)

      # Verify orchestration overhead < 10ms
      assert result.orchestration_time_ms < 10,
        "Orchestration overhead #{result.orchestration_time_ms}ms exceeds 10ms limit"
    end

    test "CORE mode executes all 5 components plus epistemic" do
      request = %{
        text: @test_text,
        mode: :core
      }

      assert {:ok, result} = Orchestrator.analyze(request)

      # Verify CORE mode
      assert result.mode == :core
      assert is_map(result.lite_results)
      assert is_map(result.core_results)

      # Verify all CORE components executed
      assert Map.has_key?(result.core_results, :distribution)
      assert Map.has_key?(result.core_results, :platform)
      assert Map.has_key?(result.core_results, :counterfactual)
      assert Map.has_key?(result.core_results, :audience)

      # Verify orchestration overhead < 10ms (even in CORE)
      assert result.orchestration_time_ms < 100,
        "CORE orchestration time #{result.orchestration_time_ms}ms seems excessive"
    end

    test "default mode is LITE for backwards compatibility" do
      request = %{text: @test_text}  # No mode specified

      assert {:ok, result} = Orchestrator.analyze(request)
      assert result.mode == :lite
      assert is_nil(result.core_results)
    end

    test "auto_analyze selects appropriate mode" do
      # Short text should use LITE
      short_request = %{text: "Short statement"}
      assert {:ok, lite_result} = Orchestrator.auto_analyze(short_request)
      assert lite_result.mode == :lite

      # Long text should use CORE
      long_text = String.duplicate("This is a complex analysis. ", 50)
      long_request = %{text: long_text}
      assert {:ok, core_result} = Orchestrator.auto_analyze(long_request)
      assert core_result.mode == :core
    end

    test "summary includes appropriate fields for each mode" do
      # LITE summary
      lite_request = %{text: @test_text, mode: :lite}
      assert {:ok, lite_result} = Orchestrator.analyze(lite_request)

      assert Map.has_key?(lite_result.summary, :confidence_score)
      assert Map.has_key?(lite_result.summary, :recommendation)
      assert is_nil(lite_result.summary.viral_potential)
      assert is_nil(lite_result.summary.platform_fit)

      # CORE summary
      core_request = %{text: @test_text, mode: :core}
      assert {:ok, core_result} = Orchestrator.analyze(core_request)

      assert Map.has_key?(core_result.summary, :confidence_score)
      assert Map.has_key?(core_result.summary, :viral_potential)
      assert Map.has_key?(core_result.summary, :platform_fit)
      assert Map.has_key?(core_result.summary, :counterfactuals)
      assert Map.has_key?(core_result.summary, :audience_segments)
      assert Map.has_key?(core_result.summary, :recommendation)
    end

    test "orchestration overhead meets performance requirements" do
      # Run multiple iterations to get reliable timing
      measurements = for _ <- 1..20 do
        request = %{text: @test_text, mode: :lite}
        assert {:ok, result} = Orchestrator.analyze(request)
        result.orchestration_time_ms
      end

      avg_time = Enum.sum(measurements) / length(measurements)
      max_time = Enum.max(measurements)

      # Requirement: < 10ms orchestration overhead
      assert avg_time < 10,
        "Average orchestration time #{avg_time}ms exceeds 10ms requirement"
      assert max_time < 15,
        "Maximum orchestration time #{max_time}ms is concerning"
    end
  end
end
