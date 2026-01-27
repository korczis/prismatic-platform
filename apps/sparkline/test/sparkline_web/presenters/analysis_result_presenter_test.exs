defmodule SparklineWeb.Presenters.AnalysisResultPresenterTest do
  use ExUnit.Case, async: true

  alias SparklineWeb.Presenters.AnalysisResultPresenter

  describe "normalize_analysis_result/1" do
    test "normalizes nested vision_analysis structure correctly" do
      result_data = %{
        "vision_analysis" => %{
          "perception" => %{
            "scene_description" => "A professional image with charts",
            "extracted_text" => "WOMEN WHO SLEEP AROUND"
          },
          "confidence" => %{
            "base" => 0.75,
            "final" => 0.70
          },
          "truth_laundering" => %{
            "risk_level" => :low,
            "warning_message" => "Minor presentation concerns"
          },
          "warnings" => ["Low confidence detected"]
        },
        "analysis" => %{
          "score" => 0.85,
          "confidence" => 0.8,
          "decision" => "strong_post",
          "epistemic_status" => "high_confidence"
        }
      }

      normalized = AnalysisResultPresenter.normalize_analysis_result(result_data)

      assert normalized.scene_description == "A professional image with charts"
      assert normalized.extracted_text == "WOMEN WHO SLEEP AROUND"
      assert normalized.vision_confidence_base == 0.75
      assert normalized.vision_confidence_final == 0.70
      assert normalized.truth_laundering_risk == :low
      assert normalized.truth_laundering_message == "Minor presentation concerns"
      assert normalized.warnings == ["Low confidence detected"]
      assert normalized.overall_confidence == 0.8
      assert normalized.score == 0.85
      assert normalized.decision == "strong_post"
      assert normalized.epistemic_status == "high_confidence"
      assert normalized.has_vision == true
    end

    test "handles missing nested structures gracefully" do
      result_data = %{
        "analysis" => %{
          "score" => 0.65,
          "confidence" => 0.6
        }
      }

      normalized = AnalysisResultPresenter.normalize_analysis_result(result_data)

      assert normalized.scene_description == nil
      assert normalized.vision_confidence_base == nil
      assert normalized.vision_confidence_final == nil
      assert normalized.truth_laundering_risk == nil
      assert normalized.warnings == []
      assert normalized.overall_confidence == 0.6
      assert normalized.score == 0.65
      assert normalized.has_vision == false
    end

    test "handles complex warning structures" do
      result_data = %{
        "vision_analysis" => %{
          "warnings" => [
            "Simple string warning",
            %{message: "Struct with message field"},
            %{"message" => "Map with string key"},
            %{no_message_key: "should be JSON encoded", data: %{nested: true}}
          ]
        }
      }

      normalized = AnalysisResultPresenter.normalize_analysis_result(result_data)

      assert length(normalized.warnings) == 4
      assert "Simple string warning" in normalized.warnings
      assert "Struct with message field" in normalized.warnings
      assert "Map with string key" in normalized.warnings

      # The last warning should be JSON encoded since it has no message field
      json_warning = Enum.at(normalized.warnings, 3)
      assert String.contains?(json_warning, "no_message_key")
      assert String.contains?(json_warning, "nested")
    end

    test "handles empty and nil input" do
      assert AnalysisResultPresenter.normalize_analysis_result(%{}) == %{
               scene_description: nil,
               extracted_text: nil,
               vision_confidence_base: nil,
               vision_confidence_final: nil,
               truth_laundering_risk: nil,
               truth_laundering_message: nil,
               warnings: [],
               overall_confidence: nil,
               summary_confidence: nil,
               summary_confidence_source: nil,
               score: nil,
               decision: nil,
               epistemic_status: nil,
               has_vision: false,
               vision_status: nil
             }

      assert AnalysisResultPresenter.normalize_analysis_result(nil) == %{}
      assert AnalysisResultPresenter.normalize_analysis_result("not a map") == %{}
    end
  end

  describe "format_score_safe/1" do
    test "formats numbers correctly" do
      assert AnalysisResultPresenter.format_score_safe(nil) == "—"
      assert AnalysisResultPresenter.format_score_safe(0.0) == "0.0"
      assert AnalysisResultPresenter.format_score_safe(0.7566) == "0.76"
      assert AnalysisResultPresenter.format_score_safe(1) == "1"
      assert AnalysisResultPresenter.format_score_safe("0.85") == "0.85"
    end

    test "distinguishes between nil and 0" do
      # This is crucial for avoiding misleading UI display
      assert AnalysisResultPresenter.format_score_safe(nil) == "—"
      assert AnalysisResultPresenter.format_score_safe(0.0) == "0.0"
      assert AnalysisResultPresenter.format_score_safe(0) == "0"
    end
  end

  describe "format_credits_used/1" do
    test "handles positive credits" do
      assert AnalysisResultPresenter.format_credits_used(5.0) == "5.0"
      assert AnalysisResultPresenter.format_credits_used(2.5678) == "2.57"
    end

    test "handles zero and negative zero credits" do
      assert AnalysisResultPresenter.format_credits_used(0.0) == "0.00"
      assert AnalysisResultPresenter.format_credits_used(-0.0) == "0.00"
      assert AnalysisResultPresenter.format_credits_used(0) == "0.00"
    end

    test "handles negative credits (should normalize to 0)" do
      assert AnalysisResultPresenter.format_credits_used(-5.0) == "0.00"
      assert AnalysisResultPresenter.format_credits_used(-2.5) == "0.00"
    end

    test "handles invalid input" do
      assert AnalysisResultPresenter.format_credits_used(nil) == "0.00"
      assert AnalysisResultPresenter.format_credits_used("not a number") == "0.00"
      assert AnalysisResultPresenter.format_credits_used(%{}) == "0.00"
    end
  end

  describe "format_truth_laundering_risk/1" do
    test "handles atom risk levels" do
      assert AnalysisResultPresenter.format_truth_laundering_risk(:low) == "low"
      assert AnalysisResultPresenter.format_truth_laundering_risk(:medium) == "medium"
      assert AnalysisResultPresenter.format_truth_laundering_risk(:high) == "high"
      assert AnalysisResultPresenter.format_truth_laundering_risk(:critical) == "critical"
    end

    test "handles string risk levels" do
      assert AnalysisResultPresenter.format_truth_laundering_risk("low") == "low"
      assert AnalysisResultPresenter.format_truth_laundering_risk("medium") == "medium"
    end

    test "handles nil and invalid input" do
      assert AnalysisResultPresenter.format_truth_laundering_risk(nil) == "none"
      assert AnalysisResultPresenter.format_truth_laundering_risk(123) == "unknown"
      assert AnalysisResultPresenter.format_truth_laundering_risk(%{}) == "unknown"
    end
  end

  describe "backward compatibility" do
    test "works with legacy flat schema (if it exists)" do
      # Test that the presenter doesn't break if data is in a different format
      legacy_data = %{
        "scene_description" => "Direct scene description",
        "analysis" => %{
          "score" => 0.7
        }
      }

      normalized = AnalysisResultPresenter.normalize_analysis_result(legacy_data)

      # Should not find the scene description since it's not in vision_analysis.perception.*
      assert normalized.scene_description == nil
      assert normalized.score == 0.7
      assert normalized.has_vision == false
    end
  end

  describe "summary confidence fallback logic" do
    test "prefers analysis confidence over vision confidence" do
      result_data = %{
        "analysis" => %{
          "confidence" => 0.95
        },
        "vision_analysis" => %{
          "confidence" => %{
            "final" => 0.7
          }
        }
      }

      normalized = AnalysisResultPresenter.normalize_analysis_result(result_data)

      assert normalized.summary_confidence == 0.95
      assert normalized.summary_confidence_source == :analysis
      # backward compatibility
      assert normalized.overall_confidence == 0.95
    end

    test "falls back to vision confidence when analysis confidence missing" do
      result_data = %{
        "analysis" => %{},
        "vision_analysis" => %{
          "confidence" => %{
            "base" => 0.75,
            "final" => 0.7
          }
        }
      }

      normalized = AnalysisResultPresenter.normalize_analysis_result(result_data)

      assert normalized.summary_confidence == 0.7
      assert normalized.summary_confidence_source == :vision
      # analysis confidence is nil
      assert normalized.overall_confidence == nil
    end

    test "handles both confidences being nil" do
      result_data = %{
        "analysis" => %{},
        "vision_analysis" => %{
          "confidence" => %{
            "base" => 0.75
            # final is missing
          }
        }
      }

      normalized = AnalysisResultPresenter.normalize_analysis_result(result_data)

      assert normalized.summary_confidence == nil
      assert normalized.summary_confidence_source == nil
    end

    test "handles completely empty structures" do
      result_data = %{
        "analysis" => %{},
        "vision_analysis" => %{}
      }

      normalized = AnalysisResultPresenter.normalize_analysis_result(result_data)

      assert normalized.summary_confidence == nil
      assert normalized.summary_confidence_source == nil
    end

    test "validates confidence values are numbers" do
      result_data = %{
        "analysis" => %{
          "confidence" => "not_a_number"
        },
        "vision_analysis" => %{
          "confidence" => %{
            "final" => 0.8
          }
        }
      }

      normalized = AnalysisResultPresenter.normalize_analysis_result(result_data)

      # Should fall back to vision since analysis confidence is not a number
      assert normalized.summary_confidence == 0.8
      assert normalized.summary_confidence_source == :vision
    end
  end

  describe "normalize_platform_intelligence/1" do
    test "normalizes decision gates with atom to string conversion" do
      platform_intel = %{
        "platform_gates" => %{
          "platforms" => %{
            x: %{
              gate_type: :retweet_velocity,
              gate_pass_probability: 0.85,
              viral_amplification_likely: true
            },
            linkedin: %{
              gate_type: :engagement_ratio,
              gate_pass_probability: 0.72,
              professional_resonance: true
            }
          },
          "summary" => %{
            best_platform: :x,
            recommended_platforms: [:x, :linkedin]
          }
        }
      }

      normalized = AnalysisResultPresenter.normalize_platform_intelligence(platform_intel)

      # Check decision_gates field
      assert decision_gates = normalized["decision_gates"]
      assert Map.has_key?(decision_gates, "x")
      assert Map.has_key?(decision_gates, "linkedin")
      refute Map.has_key?(decision_gates, :x)
      refute Map.has_key?(decision_gates, :linkedin)

      # Check gate data preservation
      assert decision_gates["x"]["gate_type"] == "retweet_velocity"
      assert decision_gates["x"]["gate_pass_probability"] == 0.85
      assert decision_gates["x"]["viral_amplification_likely"] == true

      # Check summary normalization
      assert summary = normalized["decision_gates_summary"]
      assert summary["best_platform"] == "x"
      assert summary["recommended_platforms"] == ["x", "linkedin"]
    end

    test "handles missing platform_gates gracefully" do
      platform_intel = %{
        "platform_scores" => %{"x" => 0.8}
      }

      normalized = AnalysisResultPresenter.normalize_platform_intelligence(platform_intel)

      assert normalized["decision_gates"] == %{}
      assert normalized["decision_gates_summary"]["recommended_platforms"] == []
      assert is_nil(normalized["decision_gates_summary"]["best_platform"])
    end

    test "preserves backward compatibility fields" do
      platform_intel = %{
        "platform_gates" => %{
          "platforms" => %{x: %{gate_pass_probability: 0.9}},
          "summary" => %{best_platform: :x}
        },
        "gates_passed" => ["timing", "length"],
        "platform_scores" => %{"x" => 0.85},
        "optimal_platform" => "x"
      }

      normalized = AnalysisResultPresenter.normalize_platform_intelligence(platform_intel)

      # New fields
      assert normalized["decision_gates"]["x"]
      assert normalized["decision_gates_summary"]["best_platform"] == "x"

      # Legacy fields preserved
      assert normalized["gates_passed"] == ["timing", "length"]
      assert normalized["platform_scores"]["x"] == 0.85
      assert normalized["optimal_platform"] == "x"
    end
  end

  describe "format_percentage/1" do
    test "formats percentages correctly" do
      assert AnalysisResultPresenter.format_percentage(nil) == "—"
      assert AnalysisResultPresenter.format_percentage(0.0) == "0%"
      assert AnalysisResultPresenter.format_percentage(0.5) == "50%"
      assert AnalysisResultPresenter.format_percentage(0.756) == "76%"
      assert AnalysisResultPresenter.format_percentage(1.0) == "100%"
      assert AnalysisResultPresenter.format_percentage(0.999) == "100%"
    end

    test "handles edge cases" do
      assert AnalysisResultPresenter.format_percentage("not_a_number") == "—"
      assert AnalysisResultPresenter.format_percentage(%{}) == "—"
      assert AnalysisResultPresenter.format_percentage([]) == "—"
    end
  end

  describe "humanize_gate_type/1" do
    test "humanizes gate type atoms" do
      assert AnalysisResultPresenter.humanize_gate_type(:retweet_velocity) == "Retweet Velocity"
      assert AnalysisResultPresenter.humanize_gate_type(:engagement_ratio) == "Engagement Ratio"

      assert AnalysisResultPresenter.humanize_gate_type(:early_engagement_window) ==
               "Early Engagement Window"

      assert AnalysisResultPresenter.humanize_gate_type(:performance_score) == "Performance Score"
    end

    test "handles strings and nil" do
      assert AnalysisResultPresenter.humanize_gate_type("already_string") == "Already String"
      assert AnalysisResultPresenter.humanize_gate_type(nil) == ""
      assert AnalysisResultPresenter.humanize_gate_type("") == ""
    end
  end

  describe "integration with real analysis result structure" do
    test "handles typical anthropic vision analysis result" do
      # This mimics the actual structure produced by the vision analysis pipeline
      real_result = %{
        "vision_analysis" => %{
          "status" => "completed",
          "perception" => %{
            "scene_description" => "The image shows a professional looking infographic...",
            "extracted_text" => "WOMEN WHO SLEEP AROUND HAVE HEALTHIER STRESS...",
            "text_regions" => [
              %{"x" => 10, "y" => 20, "text" => "WOMEN WHO SLEEP", "confidence" => 0.95}
            ],
            "ocr_confidence" => 0.92,
            "vision_confidence" => 0.94
          },
          "confidence" => %{
            "base" => 0.75,
            "final" => 0.60,
            "provenance" => "Visual analysis reduced confidence...",
            "transparency_report" => "Confidence Analysis: Visual analysis revealed..."
          },
          "truth_laundering" => %{
            "risk_level" => "low",
            "score" => 0.15,
            "warning_message" => "Minor presentation concerns detected"
          },
          "warnings" => [
            %{
              message: "Visual analysis reduced confidence from base level",
              type: :confidence_reduction,
              source: :confidence_fusion,
              severity: :medium
            }
          ]
        },
        "analysis" => %{
          "score" => 0.85,
          "confidence" => 0.9,
          "decision" => "strong_post",
          "epistemic_status" => "high_confidence"
        },
        "platform_intelligence" => %{
          "platform" => "linkedin",
          "optimal_platform" => "linkedin"
        },
        "metadata" => %{
          "has_vision" => true,
          "processing_time" => 1.5
        }
      }

      normalized = AnalysisResultPresenter.normalize_analysis_result(real_result)

      assert normalized.scene_description ==
               "The image shows a professional looking infographic..."

      assert normalized.extracted_text == "WOMEN WHO SLEEP AROUND HAVE HEALTHIER STRESS..."
      assert normalized.vision_confidence_base == 0.75
      assert normalized.vision_confidence_final == 0.60
      assert normalized.truth_laundering_risk == "low"
      assert normalized.truth_laundering_message == "Minor presentation concerns detected"
      assert length(normalized.warnings) == 1
      assert hd(normalized.warnings) == "Visual analysis reduced confidence from base level"
      assert normalized.overall_confidence == 0.9
      assert normalized.score == 0.85
      assert normalized.decision == "strong_post"
      assert normalized.epistemic_status == "high_confidence"
      assert normalized.has_vision == true
      assert normalized.vision_status == "completed"

      # Test the new summary confidence fallback (should use analysis confidence)
      assert normalized.summary_confidence == 0.9
      assert normalized.summary_confidence_source == :analysis
    end
  end
end
