defmodule SparklineWeb.Contracts.CanonicalOutputContractTest do
  @moduledoc """
  Contract test to ensure canonical engine output is never lost.
  This test acts as a regression prevention mechanism.
  """

  use ExUnit.Case, async: true
  alias Sparkline.Analysis.Analysis
  alias SparklineWeb.Api.V1.AnalysisJSON

  @canonical_fields [
    # Core analysis fields
    "api_version",
    "analysis_mode",
    "deterministic_seed",
    "timestamp",
    "confidence_score",
    "viral_potential",
    "mode",

    # Epistemic fields
    "epistemic",
    "epistemic_split",
    "epistemic_warnings",

    # Platform intelligence
    "platform_decision_gates",
    "platform_gates",
    "decision_gates",

    # Trait analysis
    "trait_analysis",

    # Counterfactuals
    "counterfactuals",

    # Distribution simulation
    "distribution_simulation",

    # Audience resonance
    "audience_resonance",

    # Decision brief
    "decision_brief",

    # Recommendations
    "recommendations",

    # Vision analysis
    "vision_analysis",
    "has_vision",

    # Features
    "features",

    # Weak signals
    "weak_signals",
    "top_reasons"
  ]

  describe "canonical field contract" do
    test "ALL engine output fields must be accessible in API response" do
      # Create engine output with ALL canonical fields
      engine_output = create_full_canonical_output()

      # Create analysis with this output
      analysis = %Analysis{
        id: Ecto.UUID.generate(),
        workspace_id: Ecto.UUID.generate(),
        status: "completed",
        input_type: "text",
        input_content: "Test",
        result_data: engine_output,
        confidence_score: 0.75,
        inserted_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      # Render through JSON view
      rendered = AnalysisJSON.show(%{analysis: analysis})
      result = rendered.data.result

      # CONTRACT: These fields MUST be present or derivable
      assert_canonical_field_present(result, "viral_potential", engine_output)
      assert_canonical_field_present(result, "counterfactuals", engine_output)

      assert_canonical_field_present(result, "counterfactuals_total", engine_output, fn r ->
        r.counterfactuals_total || get_in(r, [:counterfactuals, "scenario_count"])
      end)

      assert_canonical_field_present(result, "counterfactuals_all", engine_output, fn r ->
        r.counterfactuals_all || get_in(r, [:counterfactuals, "scenarios"])
      end)

      assert_canonical_field_present(result, "distribution_simulation", engine_output)
      assert_canonical_field_present(result, "audience_resonance", engine_output)

      # Nested fields must be accessible
      assert get_in(result, [:analysis_traits, :virality_scores, :viral_potential]) != nil,
             "analysis_traits.virality_scores.viral_potential MUST be accessible"

      assert get_in(result, [:platform_intelligence, :decision_gates]) != nil,
             "platform_intelligence.decision_gates MUST be accessible"

      # Meta and interpretation must be generated
      assert result.meta != nil, "meta MUST be present"
      assert result.interpretation != nil, "interpretation MUST be present"
      assert result.analysis != nil, "analysis summary MUST be present"
    end

    test "virality_scores MUST be fully preserved" do
      engine_output = %{
        "trait_analysis" => %{
          "virality_scores" => %{
            "viral_potential" => 0.62,
            "subscores" => %{
              "emotional_contagion" => 0.71,
              "social_amplification" => 0.58,
              "content_shareability" => 0.65,
              "engagement_triggers" => 0.54
            },
            "reach_score" => 0.68,
            "share_score" => 0.59,
            "comment_score" => 0.52,
            "risk_score" => 0.15,
            "confidence" => 0.72,
            "dominant_category" => "emotional"
          }
        }
      }

      analysis = create_test_analysis(engine_output)
      rendered = AnalysisJSON.show(%{analysis: analysis})
      virality = rendered.data.result.analysis_traits.virality_scores

      # CONTRACT: ALL virality subfields must be preserved
      assert virality.viral_potential == 0.62
      assert virality.subscores.emotional_contagion == 0.71
      assert virality.subscores.social_amplification == 0.58
      assert virality.subscores.content_shareability == 0.65
      assert virality.subscores.engagement_triggers == 0.54
      assert virality.reach_score == 0.68
      assert virality.share_score == 0.59
      assert virality.comment_score == 0.52
      assert virality.risk_score == 0.15
      assert virality.confidence == 0.72
      assert virality.dominant_category == "emotional"
    end

    test "platform_decision_gates MUST be fully accessible" do
      engine_output = %{
        "platform_decision_gates" => %{
          "platforms" => %{
            "x" => %{
              "gate_pass_probability" => 0.78,
              "reasons" => ["high_engagement", "viral_potential"]
            },
            "linkedin" => %{
              "gate_pass_probability" => 0.45,
              "reasons" => ["professional_content"]
            }
          },
          "summary" => %{
            "best_platform" => "x",
            "best_platform_probability" => 0.78,
            "viral_potential_detected" => true
          }
        }
      }

      analysis = create_test_analysis(engine_output)
      rendered = AnalysisJSON.show(%{analysis: analysis})
      platform_intel = rendered.data.result.platform_intelligence

      # CONTRACT: Decision gates must be accessible
      assert platform_intel.decision_gates != nil
      assert map_size(platform_intel.decision_gates) > 0

      # Platform scores must be extracted
      assert platform_intel.platform_scores != nil

      assert Map.get(platform_intel.platform_scores, "x") ||
               Map.get(platform_intel.platform_scores, :x) == 0.78

      # Cross-posting strategy must be generated
      assert platform_intel.cross_posting_strategy != nil
      assert platform_intel.cross_posting_strategy.primary_platform == "x"
    end
  end

  # Helper functions

  defp create_full_canonical_output do
    Enum.reduce(@canonical_fields, %{}, fn field, acc ->
      Map.put(acc, field, create_mock_value(field))
    end)
  end

  defp create_mock_value("counterfactuals") do
    %{
      "scenario_count" => 2,
      "scenarios" => [
        %{"description" => "Test scenario", "predicted_improvement" => 0.2}
      ]
    }
  end

  defp create_mock_value("trait_analysis") do
    %{
      "virality_scores" => %{
        "viral_potential" => 0.6,
        "subscores" => %{"emotional_contagion" => 0.7}
      }
    }
  end

  defp create_mock_value("platform_decision_gates") do
    %{
      "platforms" => %{"x" => %{"gate_pass_probability" => 0.7}},
      "summary" => %{"best_platform" => "x"}
    }
  end

  defp create_mock_value("epistemic") do
    %{"confidence" => 0.7, "status" => "high"}
  end

  defp create_mock_value("epistemic_split") do
    %{"content_confidence" => 0.65, "model_confidence" => 0.75}
  end

  defp create_mock_value(field)
       when field in ["epistemic_warnings", "weak_signals", "top_reasons"] do
    []
  end

  defp create_mock_value(_field) do
    %{}
  end

  defp create_test_analysis(result_data) do
    %Analysis{
      id: Ecto.UUID.generate(),
      workspace_id: Ecto.UUID.generate(),
      status: "completed",
      input_type: "text",
      result_data: result_data,
      confidence_score: 0.7,
      inserted_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }
  end

  defp assert_canonical_field_present(result, field_name, _engine_output, accessor \\ nil) do
    value =
      if accessor do
        accessor.(result)
      else
        Map.get(result, String.to_atom(field_name))
      end

    assert value != nil,
           "CANONICAL FIELD '#{field_name}' MUST be present in API response but was nil"
  end
end
