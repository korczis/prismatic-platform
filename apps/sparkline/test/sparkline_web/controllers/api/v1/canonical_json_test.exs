defmodule SparklineWeb.Api.V1.CanonicalJSONTest do
  @moduledoc """
  Unit test for the AnalysisJSON view to ensure canonical structure is preserved.
  """

  use ExUnit.Case, async: true
  alias Sparkline.Analysis.Analysis
  alias SparklineWeb.Api.V1.AnalysisJSON

  describe "canonical structure preservation" do
    test "preserves complete ResponseFormatter canonical structure" do
      # This is the EXACT structure that ResponseFormatter.format_response() creates
      canonical_structure = %{
        "meta" => %{
          "engine_version" => "1.3.0",
          "deterministic" => true,
          "timestamp" => "2024-01-15T10:00:00Z",
          "processing_time_ms" => 1250,
          "deterministic_seed" => 42,
          "input_type" => "text",
          "vision_analyzed" => false,
          "vision" => %{
            "status" => "skipped",
            "provider" => nil,
            "duration_ms" => nil,
            "confidence" => nil
          },
          "warnings" => ["low_signal_count"],
          "counterfactuals_total" => 3
        },
        "analysis" => %{
          "score" => 0.75,
          "confidence" => 0.75,
          "uncertainty" => 0.25,
          "decision" => "post",
          "decision_label" => "RECOMMENDED",
          "epistemic_status" => "high_confidence"
        },
        "analysis_traits" => %{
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
            "dominant_category" => "emotional",
            "modality_scores" => %{
              "humor" => 0.45,
              "controversy" => 0.22,
              "emotion" => 0.71,
              "information" => 0.55
            },
            "active_modalities" => ["emotion", "information"]
          }
        },
        "interpretation" => %{
          "summary" => "Content shows strong viral potential",
          "headline" => "Recommended: Post with High Engagement Potential",
          "what_is_happening" => "Content aligns with trending topics",
          "why_this_limits" => "Missing visual elements may reduce reach"
        },
        "platform_intelligence" => %{
          "platform" => "x",
          "optimal_platform" => "x",
          "decision_gates_available" => true,
          "platform_gates_mode" => "decision_gates",
          "decision_gates_summary" => %{
            "best_platform" => "x",
            "best_platform_probability" => 0.78,
            "average_gate_probability" => 0.615,
            "viral_potential_detected" => true,
            "recommended_platforms" => ["x"]
          },
          "decision_gates" => %{
            "x" => %{
              "gate_pass_probability" => 0.78,
              "gate_type" => "viral_threshold",
              "threshold" => 0.6,
              "measured_value" => 0.78,
              "passes_gate" => true,
              "expected_reach_multiplier" => 2.5,
              "notes" => "High viral potential",
              "reasons" => ["trending_topic", "strong_hook"]
            },
            "linkedin" => %{
              "gate_pass_probability" => 0.45,
              "gate_type" => "professional_content",
              "threshold" => 0.7,
              "measured_value" => 0.45,
              "passes_gate" => false,
              "reasons" => ["not_professional"]
            }
          },
          "platform_scores" => %{
            "x" => 0.78,
            "linkedin" => 0.45
          },
          "cross_posting_strategy" => %{
            "primary_platform" => "x",
            "secondary_platforms" => ["linkedin"],
            "recommended_order" => ["x", "linkedin"]
          }
        },
        "counterfactuals" => [
          %{
            "change" => "Post at peak hours",
            "delta" => 0.25,
            "explanation" => "Post at peak hours could improve engagement by 25.0%",
            "confidence" => 0.7
          },
          %{
            "change" => "Add relevant hashtags",
            "delta" => 0.15,
            "explanation" => "Add relevant hashtags could improve engagement by 15.0%",
            "confidence" => 0.65
          },
          %{
            "change" => "Include visual content",
            "delta" => 0.3,
            "explanation" => "Include visual content could improve engagement by 30.0%",
            "confidence" => 0.8
          }
        ],
        "counterfactuals_all" => [
          %{
            "change" => "Post at peak hours",
            "delta" => 0.25,
            "explanation" => "Post at peak hours could improve engagement by 25.0%",
            "confidence" => 0.7
          },
          %{
            "change" => "Add relevant hashtags",
            "delta" => 0.15,
            "explanation" => "Add relevant hashtags could improve engagement by 15.0%",
            "confidence" => 0.65
          },
          %{
            "change" => "Include visual content",
            "delta" => 0.3,
            "explanation" => "Include visual content could improve engagement by 30.0%",
            "confidence" => 0.8
          }
        ],
        "explanations" => %{
          "why" => [
            "Content has 62% viral probability",
            "Content optimized for x"
          ],
          "assumptions" => [
            "Target audience is general",
            "Content goal is engagement"
          ],
          "limits" => [
            "Cannot predict external events impact",
            "Limited to textual analysis"
          ]
        },
        "debug_available" => true
      }

      # Create an analysis with the canonical structure as result_data
      analysis = %Analysis{
        id: Ecto.UUID.generate(),
        workspace_id: Ecto.UUID.generate(),
        status: "completed",
        input_type: "text",
        input_content: "Test content",
        result_data: canonical_structure,
        confidence_score: 0.75,
        inserted_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      # Render through the JSON view
      rendered = AnalysisJSON.show(%{analysis: analysis})
      result = rendered.data.result

      # CRITICAL ASSERTIONS: Verify canonical structure is passed through 1:1

      # 1. META block preserved exactly
      assert result["meta"]["engine_version"] == "1.3.0"
      assert result["meta"]["deterministic"] == true
      assert result["meta"]["warnings"] == ["low_signal_count"]
      assert result["meta"]["counterfactuals_total"] == 3

      # 2. ANALYSIS block preserved exactly
      assert result["analysis"]["decision"] == "post"
      assert result["analysis"]["decision_label"] == "RECOMMENDED"
      assert result["analysis"]["score"] == 0.75
      assert result["analysis"]["epistemic_status"] == "high_confidence"

      # 3. ANALYSIS_TRAITS with full virality_scores preserved
      assert result["analysis_traits"]["virality_scores"]["viral_potential"] == 0.62

      assert result["analysis_traits"]["virality_scores"]["subscores"]["emotional_contagion"] ==
               0.71

      assert result["analysis_traits"]["virality_scores"]["dominant_category"] == "emotional"
      assert result["analysis_traits"]["virality_scores"]["modality_scores"]["humor"] == 0.45

      # 4. INTERPRETATION block preserved
      assert result["interpretation"]["summary"] == "Content shows strong viral potential"

      assert result["interpretation"]["headline"] ==
               "Recommended: Post with High Engagement Potential"

      # 5. PLATFORM_INTELLIGENCE with decision_gates preserved
      assert result["platform_intelligence"]["optimal_platform"] == "x"
      assert result["platform_intelligence"]["decision_gates_available"] == true

      assert result["platform_intelligence"]["decision_gates"]["x"]["gate_pass_probability"] ==
               0.78

      assert result["platform_intelligence"]["decision_gates"]["x"]["passes_gate"] == true
      assert result["platform_intelligence"]["decision_gates_summary"]["best_platform"] == "x"

      # 6. COUNTERFACTUALS preserved
      assert length(result["counterfactuals"]) >= 3
      assert List.first(result["counterfactuals"])["change"] == "Post at peak hours"
      assert length(result["counterfactuals_all"]) >= 3

      # 7. EXPLANATIONS preserved
      assert result["explanations"]["why"] == [
               "Content has 62% viral probability",
               "Content optimized for x"
             ]

      # 8. DEBUG flag preserved
      assert result["debug_available"] == true
    end

    test "handles legacy (non-canonical) data gracefully" do
      # Legacy raw engine output (before canonical fix)
      legacy_output = %{
        "confidence_score" => 0.5,
        "mode" => "core",
        "epistemic" => %{"confidence" => 0.5}
      }

      analysis = %Analysis{
        id: Ecto.UUID.generate(),
        workspace_id: Ecto.UUID.generate(),
        status: "completed",
        input_type: "text",
        input_content: "Test",
        result_data: legacy_output,
        confidence_score: 0.5,
        inserted_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      rendered = AnalysisJSON.show(%{analysis: analysis})
      result = rendered.data.result

      # Should not crash - that's the main concern for legacy data
      assert is_map(result)
      # Check that some basic fields are present (may be nil for minimal data)
      # Legacy path uses atom keys
      assert Map.has_key?(result, :confidence_score) || Map.has_key?(result, "confidence_score")
      assert Map.has_key?(result, :mode) || Map.has_key?(result, "mode")
    end
  end
end
