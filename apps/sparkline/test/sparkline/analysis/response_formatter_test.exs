defmodule Sparkline.Analysis.ResponseFormatterTest do
  use ExUnit.Case
  import Mox

  alias Sparkline.Analysis.{Input, ResponseFormatter}

  setup :verify_on_exit!

  describe "meta.deterministic compliance with tri-state warning system" do
    test "template path (interpret=false) - no LLM warnings, meta.deterministic=true" do
      # Setup basic input and result
      input = %Input{
        request_id: "test-123",
        platform: "twitter",
        timing: "immediate",
        input_type: :text,
        content: "Test content",
        input_metadata: %{}
      }

      result = %{
        confidence_score: 0.75,
        epistemic_metadata: %{epistemic_status: :moderate_confidence},
        distribution_simulation: %{viral_probability: 0.4},
        platform_gates: %{platform_scores: %{"twitter" => 0.6}},
        weak_signals: [],
        counterfactuals: %{scenarios: []},
        trait_analysis: %{
          status: "complete",
          method: "direct_trait_scoring",
          trait_profile: %{},
          virality_scores: %{viral_potential: 0.5}
        },
        processing_time_ms: 100,
        deterministic_seed: 42
      }

      # Call with interpret=false (template path)
      response = ResponseFormatter.format_response(result, input, false)

      # Assert meta.deterministic is always true
      assert response.meta.deterministic == true

      # Assert NO LLM-related warnings
      warnings = response.meta.warnings
      refute Enum.any?(warnings, fn w -> w.code == "interpretation_llm_used" end)
      refute Enum.any?(warnings, fn w -> w.code == "interpretation_fallback" end)

      # Verify response structure has required keys
      assert Map.has_key?(response, :meta)
      assert Map.has_key?(response, :analysis)
      assert Map.has_key?(response, :interpretation)
    end

    test "LLM success (interpret=true) - has interpretation_llm_used warning, meta.deterministic=true" do
      # Setup basic input and result
      input = %Input{
        request_id: "test-456",
        platform: "twitter",
        timing: "immediate",
        input_type: :text,
        content: "Test content",
        input_metadata: %{}
      }

      result = %{
        confidence_score: 0.75,
        epistemic_metadata: %{epistemic_status: :moderate_confidence},
        distribution_simulation: %{viral_probability: 0.4},
        platform_gates: %{platform_scores: %{"twitter" => 0.6}},
        weak_signals: [],
        counterfactuals: %{scenarios: []},
        trait_analysis: %{
          status: "complete",
          method: "direct_trait_scoring",
          trait_profile: %{},
          virality_scores: %{viral_potential: 0.5}
        },
        processing_time_ms: 100,
        deterministic_seed: 42
      }

      # Mock successful LLM interpretation (must match contract requirements)
      expect(Sparkline.Analysis.InterpretationLLM.Mock, :interpret, fn _core_analysis ->
        {:ok,
         %{
           headline: "Content needs improvement",
           summary: "Test LLM interpretation summary",
           what_is_happening: "The content has moderate engagement potential",
           why_this_limits: "Limited viral triggers present in current form"
         }}
      end)

      # Call with interpret=true (LLM path)
      response = ResponseFormatter.format_response(result, input, true)

      # Assert meta.deterministic is always true
      assert response.meta.deterministic == true

      # Assert has interpretation_llm_used warning
      warnings = response.meta.warnings
      assert Enum.any?(warnings, fn w -> w.code == "interpretation_llm_used" end)
      refute Enum.any?(warnings, fn w -> w.code == "interpretation_fallback" end)

      # Find the specific warning and verify its content
      llm_warning = Enum.find(warnings, fn w -> w.code == "interpretation_llm_used" end)
      assert llm_warning.message == "LLM interpretation was used for this response"
      assert llm_warning.details.provider == "anthropic"

      # Verify response structure has required keys
      assert Map.has_key?(response, :meta)
      assert Map.has_key?(response, :analysis)
      assert Map.has_key?(response, :interpretation)
    end

    test "LLM failure (interpret=true) - has interpretation_fallback warning, meta.deterministic=true" do
      # Setup basic input and result
      input = %Input{
        request_id: "test-789",
        platform: "twitter",
        timing: "immediate",
        input_type: :text,
        content: "Test content",
        input_metadata: %{}
      }

      result = %{
        confidence_score: 0.75,
        epistemic_metadata: %{epistemic_status: :moderate_confidence},
        distribution_simulation: %{viral_probability: 0.4},
        platform_gates: %{platform_scores: %{"twitter" => 0.6}},
        weak_signals: [],
        counterfactuals: %{scenarios: []},
        trait_analysis: %{
          status: "complete",
          method: "direct_trait_scoring",
          trait_profile: %{},
          virality_scores: %{viral_potential: 0.5}
        },
        processing_time_ms: 100,
        deterministic_seed: 42
      }

      # Mock failed LLM interpretation
      expect(Sparkline.Analysis.InterpretationLLM.Mock, :interpret, fn _core_analysis ->
        {:error, :timeout}
      end)

      # Call with interpret=true (LLM path but will fallback)
      response = ResponseFormatter.format_response(result, input, true)

      # Assert meta.deterministic is always true
      assert response.meta.deterministic == true

      # Assert has interpretation_fallback warning, NOT interpretation_llm_used
      warnings = response.meta.warnings
      refute Enum.any?(warnings, fn w -> w.code == "interpretation_llm_used" end)
      assert Enum.any?(warnings, fn w -> w.code == "interpretation_fallback" end)

      # Find the specific warning and verify its content
      fallback_warning = Enum.find(warnings, fn w -> w.code == "interpretation_fallback" end)

      assert fallback_warning.message ==
               "LLM interpretation unavailable, using template-based fallback"

      assert fallback_warning.details.reason == "Request timeout"

      # Verify response structure has required keys
      assert Map.has_key?(response, :meta)
      assert Map.has_key?(response, :analysis)
      assert Map.has_key?(response, :interpretation)
    end
  end
end
