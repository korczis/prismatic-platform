defmodule SparklineWeb.Api.V1.CanonicalParityTest do
  @moduledoc """
  SUPREME AUTHORITY TEST: Verifies 1:1 canonical parity between async and sync endpoints.
  The GET /api/v1/analyses/:id MUST return EXACT same structure as old POST /api/v1/analyze_jwt.
  """

  use SparklineWeb.ConnCase
  alias Sparkline.Analysis.Analysis
  alias SparklineWeb.Api.V1.AnalysisJSON

  @canonical_engine_output %{
    # META block - structured as ResponseFormatter creates it
    "meta" => %{
      "engine_version" => "1.3.0",
      "deterministic" => true,
      "deterministic_seed" => 42,
      "timestamp" => "2024-01-15T10:00:00Z",
      "processing_time_ms" => 1250,
      "input_type" => "text",
      "vision_analyzed" => false,
      "warnings" => ["low_signal_count"],
      "counterfactuals_total" => 3
    },

    # Top-level fields
    "api_version" => "1.0.0",
    "mode" => "comprehensive",
    "confidence_score" => 0.75,
    "viral_potential" => 0.62,
    "has_vision" => false,

    # INTERPRETATION block - structured as ResponseFormatter creates it
    "interpretation" => %{
      "summary" => "Content shows strong viral potential on X platform",
      "headline" => "Recommended: Post with High Engagement Potential",
      "what_is_happening" => "Content aligns with trending topics and audience interests",
      "why_this_limits" => "Missing visual elements may reduce reach potential"
    },

    # Decision brief (separate from interpretation)
    "decision_brief" => %{
      "verdict" => "post",
      "platform" => "x",
      "confidence" => 0.75,
      "strengths" => ["engaging", "timely"],
      "limitations" => ["needs_visuals"],
      "improvements" => ["add_images"],
      "viral_odds" => "moderate",
      "emoji_note" => "Consider adding emojis"
    },

    # ANALYSIS block - structured as ResponseFormatter creates it
    "analysis" => %{
      "score" => 0.75,
      "confidence" => 0.75,
      "uncertainty" => 0.25,
      "decision" => "post",
      "decision_label" => "RECOMMENDED",
      "epistemic_status" => "high"
    },

    # PLATFORM INTELLIGENCE block
    "platform_decision_gates" => %{
      "platforms" => %{
        "x" => %{
          "gate_pass_probability" => 0.78,
          "gate_type" => "viral_threshold",
          "threshold" => 0.6,
          "measured_value" => 0.78,
          "passes_gate" => true,
          "expected_reach_multiplier" => 2.5,
          "reasons" => ["high_engagement", "viral_potential"]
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
      "summary" => %{
        "best_platform" => "x",
        "best_platform_probability" => 0.78,
        "average_gate_probability" => 0.615,
        "viral_potential_detected" => true,
        "recommended_platforms" => ["x"]
      }
    },

    # ANALYSIS TRAITS block - with full virality_scores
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
      },
      "openness" => 0.7,
      "conscientiousness" => 0.65,
      "extraversion" => 0.8
    },

    # COUNTERFACTUALS block - structured as ResponseFormatter formats them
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

    # Full counterfactuals list (ResponseFormatter creates this)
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

    # EXPLANATIONS block - structured as ResponseFormatter creates it
    "explanations" => %{
      "why" => [
        "Content has 62% viral probability",
        "Content optimized for x"
      ],
      "assumptions" => [
        "Target audience is general",
        "Content goal is engagement",
        "Platform algorithms favor engagement",
        "Historical patterns predict future performance"
      ],
      "limits" => [
        "Cannot predict external events impact",
        "Limited to textual analysis"
      ]
    },

    # DEBUG flag
    "debug_available" => true,

    # ANALYSIS block fields
    "verdict" => "post",
    "confidence_metrics" => %{
      "content_quality" => 0.7,
      "timing_relevance" => 0.8,
      "audience_fit" => 0.75
    },

    # Additional canonical fields
    "epistemic" => %{
      "confidence" => 0.72,
      "uncertainty" => 0.28,
      "signals_strength" => "moderate",
      "evidence" => ["trend_alignment", "engagement_history"],
      "status" => "high",
      "recommendation" => "proceed_with_monitoring"
    },
    "epistemic_split" => %{
      "content_confidence" => 0.65,
      "model_confidence" => 0.75,
      "total_confidence" => 0.7,
      "epistemic_warnings" => [],
      "confidence_factors" => %{
        "content" => %{"clarity" => 0.7, "relevance" => 0.6},
        "model" => %{"training_alignment" => 0.8, "data_quality" => 0.7}
      }
    },
    "distribution_simulation" => %{
      "viral_probability" => 0.62,
      "expected_reach" => 5000,
      "confidence_interval" => [2000, 10_000]
    },
    "audience_resonance" => %{
      "score" => 0.68,
      "segments" => ["tech_enthusiasts", "early_adopters"]
    },
    "weak_signals" => [
      %{"type" => "trend", "confidence" => 0.6, "description" => "Emerging topic"},
      %{"type" => "timing", "confidence" => 0.7, "description" => "Good timing"}
    ],
    "recommendations" => [
      "Add visual content",
      "Post during peak hours",
      "Engage with early comments"
    ]
  }

  describe "CANONICAL PARITY ENFORCEMENT" do
    test "GET /api/v1/analyses/:id MUST return ALL canonical engine fields" do
      # Create analysis with full canonical engine output
      analysis = %Analysis{
        id: Ecto.UUID.generate(),
        workspace_id: Ecto.UUID.generate(),
        status: "completed",
        input_type: "text",
        input_content: "Test content",
        result_data: @canonical_engine_output,
        result_summary: "Test summary",
        confidence_score: 0.75,
        result_categories: ["tech", "social"],
        result_entities: ["AI", "social media"],
        result_keywords: ["viral", "engagement"],
        language: "en",
        processing_time_ms: 1250,
        inserted_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      # Render through the JSON view (what GET endpoint returns)
      rendered = AnalysisJSON.show(%{analysis: analysis})
      result = rendered.data.result

      # CRITICAL ASSERTIONS - ALL BLOCKS MUST BE PRESENT

      # 1. META block
      assert result.meta != nil, "META block MISSING"
      assert result.meta.deterministic == true
      assert result.meta.timestamp != nil
      assert result.meta.warnings == ["low_signal_count"]
      assert result.meta.processing_time_ms == 1250
      assert result.meta.counterfactuals_total == 3

      # 2. INTERPRETATION block
      assert result.interpretation != nil, "INTERPRETATION block MISSING"
      assert result.interpretation.summary != nil
      assert result.interpretation.headline != nil
      assert result.interpretation.what_is_happening != nil
      assert result.interpretation.why_this_limits != nil

      # 3. PLATFORM_INTELLIGENCE block with decision gates
      assert result.platform_intelligence != nil, "PLATFORM_INTELLIGENCE block MISSING"
      assert result.platform_intelligence.decision_gates != nil
      assert map_size(result.platform_intelligence.decision_gates) == 2
      assert result.platform_intelligence.decision_gates["x"] != nil
      assert result.platform_intelligence.decision_gates["x"]["gate_pass_probability"] == 0.78
      assert result.platform_intelligence.decision_gates_summary != nil
      assert result.platform_intelligence.decision_gates_summary.best_platform == "x"

      # 4. ANALYSIS_TRAITS block with FULL virality_scores
      assert result.analysis_traits != nil, "ANALYSIS_TRAITS block MISSING"
      assert result.analysis_traits.virality_scores != nil, "virality_scores MISSING"
      assert result.analysis_traits.virality_scores.viral_potential == 0.62
      assert result.analysis_traits.virality_scores.subscores != nil, "subscores MISSING"
      assert result.analysis_traits.virality_scores.subscores.emotional_contagion == 0.71
      assert result.analysis_traits.virality_scores.reach_score == 0.68
      assert result.analysis_traits.virality_scores.dominant_category == "emotional"

      # 5. COUNTERFACTUALS block - CRITICAL
      assert result.counterfactuals != nil, "COUNTERFACTUALS block MISSING - CRITICAL FAILURE"
      assert is_list(result.counterfactuals), "COUNTERFACTUALS must be a list"
      assert length(result.counterfactuals) >= 3
      assert result.counterfactuals_total >= 3
      assert length(result.counterfactuals_all) >= 3

      # Verify counterfactual structure
      first_counterfactual = List.first(result.counterfactuals)
      assert first_counterfactual["change"] != nil
      assert first_counterfactual["delta"] != nil
      assert first_counterfactual["explanation"] != nil
      assert first_counterfactual["confidence"] != nil

      # 6. ANALYSIS summary block
      assert result.analysis != nil, "ANALYSIS block MISSING"
      assert result.analysis.decision == "post"
      assert result.analysis.score == 0.75
      assert result.analysis.confidence != nil
      assert result.analysis.epistemic_status == "high"
      assert result.analysis.decision_label == "RECOMMENDED"

      # Additional canonical fields
      assert result.distribution_simulation != nil
      assert result.distribution_simulation["viral_probability"] == 0.62

      assert result.audience_resonance != nil
      assert result.audience_resonance["score"] == 0.68

      assert result.epistemic != nil
      assert result.epistemic.confidence == 0.72

      assert result.epistemic_split != nil
      assert result.epistemic_split.content_confidence == 0.65

      assert result.recommendations == [
               "Add visual content",
               "Post during peak hours",
               "Engage with early comments"
             ]

      assert length(result.top_signals) == 2
    end

    test "ALL virality_scores subfields MUST be preserved without loss" do
      engine_output = %{
        "meta" => %{"engine_version" => "1.3.0", "deterministic" => true},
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

      # EVERY field must be preserved
      assert virality.viral_potential == 0.62, "viral_potential lost"
      assert virality.subscores.emotional_contagion == 0.71, "emotional_contagion lost"
      assert virality.subscores.social_amplification == 0.58, "social_amplification lost"
      assert virality.subscores.content_shareability == 0.65, "content_shareability lost"
      assert virality.subscores.engagement_triggers == 0.54, "engagement_triggers lost"
      assert virality.reach_score == 0.68, "reach_score lost"
      assert virality.share_score == 0.59, "share_score lost"
      assert virality.comment_score == 0.52, "comment_score lost"
      assert virality.risk_score == 0.15, "risk_score lost"
      assert virality.confidence == 0.72, "confidence lost"
      assert virality.dominant_category == "emotional", "dominant_category lost"
    end

    test "Decision gates MUST preserve ALL canonical fields" do
      engine_output = %{
        "meta" => %{"engine_version" => "1.3.0", "deterministic" => true},
        "platform_decision_gates" => %{
          "platforms" => %{
            "x" => %{
              "gate_pass_probability" => 0.78,
              "gate_type" => "viral_threshold",
              "threshold" => 0.6,
              "measured_value" => 0.78,
              "passes_gate" => true,
              "expected_reach_multiplier" => 2.5,
              "notes" => "High viral potential",
              "reasons" => ["trending_topic", "strong_hook"]
            }
          }
        }
      }

      analysis = create_test_analysis(engine_output)
      rendered = AnalysisJSON.show(%{analysis: analysis})
      x_gate = rendered.data.result.platform_intelligence.decision_gates["x"]

      # ALL gate fields must be preserved
      assert x_gate["gate_pass_probability"] == 0.78
      assert x_gate["gate_type"] == "viral_threshold"
      assert x_gate["threshold"] == 0.6
      assert x_gate["measured_value"] == 0.78
      assert x_gate["passes_gate"] == true
      assert x_gate["expected_reach_multiplier"] == 2.5
      assert x_gate["notes"] == "High viral potential"
      assert x_gate["reasons"] == ["trending_topic", "strong_hook"]
    end
  end

  defp create_test_analysis(result_data) do
    %Analysis{
      id: Ecto.UUID.generate(),
      workspace_id: Ecto.UUID.generate(),
      status: "completed",
      input_type: "text",
      input_content: "Test",
      result_data: result_data,
      confidence_score: 0.7,
      inserted_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }
  end
end
