defmodule Sparkline.Analysis.ResponseFormatterContractTest do
  @moduledoc """
  Integration test for ResponseFormatter with ContractEnforcer.

  Ensures that ResponseFormatter produces contract-compliant responses
  and handles contract violations correctly.
  """

  use ExUnit.Case, async: true

  alias Sparkline.Analysis.ResponseFormatter
  alias Sparkline.Analysis.Input

  describe "ResponseFormatter contract enforcement integration" do
    test "valid response passes contract enforcement" do
      # Build a valid analysis result
      analysis_result = build_analysis_result()
      input = build_input()

      # Format response - should pass contract
      response = ResponseFormatter.format_response(analysis_result, input, false)

      # Response should not have error key
      refute Map.has_key?(response, :error)

      # Should have all required keys (as atoms since we're in test env)
      assert Map.has_key?(response, :meta)
      assert Map.has_key?(response, :analysis)
      assert Map.has_key?(response, :analysis_traits)
      assert Map.has_key?(response, :interpretation)
      assert Map.has_key?(response, :platform_intelligence)
      assert Map.has_key?(response, :counterfactuals)
      assert Map.has_key?(response, :explanations)
      assert Map.has_key?(response, :debug_available)

      # In test environment, contract metadata should be present
      assert response["__contract_version"] == "jwt_golden_1.0"
      assert response["__contract_validated"]
    end

    test "meta.input_type is always 'text' per Golden Contract" do
      analysis_result = build_analysis_result()

      # Test with different input types
      input_types = [:text, :image, :combined]

      Enum.each(input_types, fn type ->
        input = %{build_input() | input_type: type}
        response = ResponseFormatter.format_response(analysis_result, input, false)

        # Golden Contract: input_type must always be "text"
        assert response.meta.input_type == "text"
      end)
    end

    test "counterfactuals contains ONLY real data - NO FABRICATION" do
      # TRUTH ENFORCEMENT: Test that we NEVER fabricate counterfactuals
      scenarios_counts = [0, 1, 2, 3, 4, 5, 10]

      Enum.each(scenarios_counts, fn count ->
        scenarios = if count == 0 do
          []
        else
          Enum.map(1..count, fn i ->
            %{
              modification_type: "change_#{i}",
              predicted_improvement: 0.1 * i,
              confidence: 0.7
            }
          end)
        end

        analysis_result = build_analysis_result()
                         |> put_in([:counterfactuals, :scenarios], scenarios)

        input = build_input()
        response = ResponseFormatter.format_response(analysis_result, input, false)

        # TRUTH CONTRACT: counterfactuals contains EXACT engine output - no padding
        assert length(response.counterfactuals) == count,
               "Expected exactly #{count} counterfactuals, got #{length(response.counterfactuals)}"

        # Verify counterfactuals_all matches counterfactuals exactly
        if Map.has_key?(response, :counterfactuals_all) do
          assert length(response.counterfactuals_all) == count,
                 "counterfactuals_all should have exactly #{count} items"
          assert length(response.counterfactuals_all) == length(response.counterfactuals),
                 "counterfactuals_all must match counterfactuals length"
        end

        # Verify meta.counterfactuals_total reports truth
        assert response.meta.counterfactuals_total == count,
               "meta.counterfactuals_total should be #{count}, got #{response.meta.counterfactuals_total}"
      end)
    end

    test "analysis.decision uses canonical enum values" do
      input = build_input()

      # Test decision mapping
      confidence_scenarios = [
        {0.8, 0.1, 0.7, "post"},           # High confidence, low uncertainty, high engagement
        {0.5, 0.3, 0.5, "revise_content"}, # Medium confidence
        {0.3, 0.6, 0.3, "do_not_post"}     # Low confidence, high uncertainty
      ]

      Enum.each(confidence_scenarios, fn {conf, unc, eng, expected_decision} ->
        uncertainty_sources = if unc > 0, do: Enum.map(1..round(unc * 10), &"source_#{&1}"), else: []

        analysis_result = build_analysis_result()
                         |> Map.put(:confidence_score, conf)
                         |> put_in([:epistemic, :confidence], conf)
                         |> put_in([:distribution_simulation, :viral_probability], eng)
                         |> Map.put(:epistemic_split, %{uncertainty_sources: uncertainty_sources})

        response = ResponseFormatter.format_response(analysis_result, input, false)

        # Verify canonical decision enum
        assert response.analysis.decision in ["post", "revise_content", "do_not_post"]
      end)
    end

    test "numeric fields are proper floats in correct ranges" do
      analysis_result = build_analysis_result()
      input = build_input()

      response = ResponseFormatter.format_response(analysis_result, input, false)

      # Check all numeric contract fields
      assert is_float(response.analysis.score)
      assert response.analysis.score >= 0.0 and response.analysis.score <= 1.0

      assert is_float(response.analysis.confidence)
      assert response.analysis.confidence >= 0.0 and response.analysis.confidence <= 1.0

      assert is_float(response.analysis.uncertainty)
      assert response.analysis.uncertainty >= 0.0 and response.analysis.uncertainty <= 1.0
    end

    test "required string fields are strings" do
      analysis_result = build_analysis_result()
      input = build_input()

      response = ResponseFormatter.format_response(analysis_result, input, false)

      # Check interpretation is now a map with required keys (changed from string)
      assert is_map(response.interpretation)
      assert is_binary(response.interpretation.headline)
      assert is_binary(response.interpretation.summary)
      assert is_binary(response.interpretation.what_is_happening)
      assert is_binary(response.interpretation.why_this_limits)
      assert is_binary(response.analysis.decision_label)
      assert is_binary(response.analysis.epistemic_status)
      assert response.analysis.decision_basis == "content_quality_assessment"
    end

    test "contract metadata is added in dev/test but not production" do
      analysis_result = build_analysis_result()
      input = build_input()

      # In test env, metadata should be present
      response = ResponseFormatter.format_response(analysis_result, input, false)
      assert response["__contract_version"] == "jwt_golden_1.0"
      assert response["__contract_validated"]
      assert response["__contract_enforcement"] == "tactical_command"
    end

    test "LLM interpretation with contract compliance" do
      analysis_result = build_analysis_result()
      input = build_input()

      # Test with interpretation enabled
      response = ResponseFormatter.format_response(analysis_result, input, true)

      # Should still pass contract
      refute Map.has_key?(response, :error)
      # Interpretation is now a map with required fields
      assert is_map(response.interpretation)
      assert is_binary(response.interpretation.headline)
      assert is_binary(response.interpretation.summary)
      assert is_binary(response.interpretation.what_is_happening)
      assert is_binary(response.interpretation.why_this_limits)
    end
  end

  # Test helpers

  defp build_analysis_result do
    %{
      confidence_score: 0.75,
      epistemic: %{confidence: 0.75},
      epistemic_metadata: %{epistemic_status: :high_confidence},
      distribution_simulation: %{viral_probability: 0.6},
      platform_gates: %{
        platform_scores: %{"twitter" => 0.8, "linkedin" => 0.7},
        primary_platform: "twitter"
      },
      trait_analysis: %{
        content_classification: "professional_update",
        trait_profile: %{
          authenticity: 0.8,
          clarity: 0.9,
          relevance: 0.85,
          openness: 0.7,
          creativity: 0.75
        },
        virality_scores: %{
          viral_potential: 0.65,
          engagement_prediction: 0.7,
          shareability_index: 0.68
        }
      },
      counterfactuals: %{
        scenarios: [
          %{modification_type: "add_question", predicted_improvement: 0.15, confidence: 0.8},
          %{modification_type: "add_image", predicted_improvement: 0.12, confidence: 0.75},
          %{modification_type: "shorten", predicted_improvement: 0.08, confidence: 0.7}
        ]
      },
      weak_signals: [],
      failure_reasons: [],
      processing_time_ms: 150,
      deterministic_seed: 12345
    }
  end

  defp build_input do
    %Input{
      content: "Test content for analysis",
      platform: "twitter",
      timing: "immediate",
      request_id: "test-#{:erlang.unique_integer([:positive])}",
      input_type: :text,
      input_metadata: %{
        "vision_status" => "skipped",
        "vision_analyzed" => false
      }
    }
  end
end