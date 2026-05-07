defmodule Sparkline.Analysis.CanonicalPreservationTest do
  @moduledoc """
  Unit test to verify canonical engine output is preserved through the data pipeline.
  Tests that all fields from CoreEngine are accessible via the JSON view.
  """

  use ExUnit.Case, async: true
  alias Sparkline.Analysis.Analysis
  alias SparklineWeb.Api.V1.AnalysisJSON

  describe "canonical field preservation" do
    test "JSON view preserves all canonical engine fields" do
      # Simulate the canonical engine output (already normalized with string keys)
      canonical_result_data = %{
        "api_version" => "1.0.0",
        "analysis_mode" => "core",
        "deterministic_seed" => 12_345,
        "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
        "confidence_score" => 0.75,
        "viral_potential" => 0.62,

        # Epistemic fields
        "epistemic" => %{
          "confidence" => 0.72,
          "status" => "high_confidence"
        },
        "epistemic_split" => %{
          "content_confidence" => 0.68,
          "model_confidence" => 0.76
        },
        "epistemic_warnings" => ["low_signal_density"],

        # Platform decision gates
        "platform_decision_gates" => %{
          "platforms" => %{
            "x" => %{"gate_pass_probability" => 0.78}
          },
          "summary" => %{"best_platform" => "x"}
        },

        # Trait analysis with virality scores
        "trait_analysis" => %{
          "virality_scores" => %{
            "viral_potential" => 0.62,
            "subscores" => %{
              "emotional_contagion" => 0.71
            }
          }
        },

        # Counterfactuals
        "counterfactuals" => %{
          "scenario_count" => 3,
          "scenarios" => [
            %{"description" => "Post at peak", "predicted_improvement" => 0.24}
          ]
        },

        # Distribution simulation
        "distribution_simulation" => %{
          "viral_probability" => 0.62,
          "engagement_distribution" => %{"p50" => 125}
        },

        # Audience resonance
        "audience_resonance" => %{
          "primary_archetype" => "innovator"
        },

        # Decision brief
        "decision_brief" => %{
          "verdict" => "post",
          "confidence" => 0.75
        }
      }

      # Create a mock analysis with the canonical output
      analysis = %Analysis{
        id: Ecto.UUID.generate(),
        workspace_id: Ecto.UUID.generate(),
        status: "completed",
        input_type: "text",
        input_content: "Test content",
        input_metadata: %{"platform" => "x"},
        result_data: canonical_result_data,
        confidence_score: 0.75,
        processing_time_ms: 500,
        inserted_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      # Render through JSON view
      rendered = AnalysisJSON.show(%{analysis: analysis})
      result = rendered.data.result

      # CRITICAL ASSERTIONS - Verify canonical fields are preserved

      # 1. Trait analysis with virality scores
      assert result.analysis_traits
      assert result.analysis_traits.virality_scores
      assert result.analysis_traits.virality_scores.viral_potential == 0.62
      assert result.analysis_traits.virality_scores.subscores
      assert result.analysis_traits.virality_scores.subscores.emotional_contagion == 0.71

      # 2. Platform intelligence with decision gates
      assert result.platform_intelligence
      assert result.platform_intelligence.decision_gates

      # 3. Counterfactuals (all forms)
      assert result.counterfactuals
      assert result.counterfactuals["scenario_count"] == 3
      assert result.counterfactuals_total == 3
      assert result.counterfactuals_all
      assert length(result.counterfactuals_all) == 1

      # 4. Distribution simulation
      assert result.distribution_simulation
      assert result.distribution_simulation["viral_probability"] == 0.62

      # 5. Audience resonance
      assert result.audience_resonance
      assert result.audience_resonance["primary_archetype"] == "innovator"

      # 6. Meta information
      assert result.meta
      assert result.meta.deterministic == true
      assert result.meta.engine_version == "1.0.0"
      assert result.meta.warnings == ["low_signal_density"]

      # 7. Interpretation layer
      assert result.interpretation
      assert result.interpretation.headline
      assert result.interpretation.what_is_happening

      # 8. Analysis summary
      assert result.analysis
      assert result.analysis.decision == "post"
      assert result.analysis.score == 0.75
      assert result.analysis.decision_label == "RECOMMENDED"

      # 9. Decision brief
      assert result.decision_brief
      assert result.decision_brief.verdict == "post"
      assert result.decision_brief.confidence == 0.75
    end

    test "handles missing canonical fields gracefully" do
      # Minimal result data
      minimal_result = %{
        "confidence_score" => 0.5,
        "mode" => "core",
        "epistemic" => %{"confidence" => 0.5}
      }

      analysis = %Analysis{
        id: Ecto.UUID.generate(),
        workspace_id: Ecto.UUID.generate(),
        status: "completed",
        input_type: "text",
        result_data: minimal_result,
        inserted_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      # Should not crash
      rendered = AnalysisJSON.show(%{analysis: analysis})
      result = rendered.data.result

      # Core structure exists
      assert result
      assert result.confidence_score == 0.5
      assert result.meta
      assert result.interpretation
      assert result.analysis

      # Missing fields are nil
      assert result.counterfactuals == nil
      assert result.analysis_traits == nil
      assert result.distribution_simulation == nil
    end
  end
end
