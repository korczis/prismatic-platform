defmodule SparklineWeb.Api.V1.AnalysisJSONDecisionGatesTest do
  use ExUnit.Case, async: true
  alias Sparkline.Analysis.Analysis
  alias SparklineWeb.Api.V1.AnalysisJSON

  describe "decision gates canonical parity" do
    test "async pipeline format with nested platforms structure is properly extracted" do
      # This is the format produced by the async pipeline after normalization
      analysis = %Analysis{
        id: Ecto.UUID.generate(),
        workspace_id: Ecto.UUID.generate(),
        status: "completed",
        input_metadata: %{"platform" => "x"},
        result_data: %{
          "platform_decision_gates" => %{
            "platforms" => %{
              "x" => %{
                "gate_pass_probability" => 0.78,
                "gate_type" => "retweet_velocity",
                "threshold" => 0.01,
                "measured_value" => 0.008,
                "passes_gate" => false,
                "expected_reach_multiplier" => 1.0,
                "notes" => "X algorithm heavily weights retweet velocity"
              },
              "facebook" => %{
                "gate_pass_probability" => 0.5,
                "gate_type" => "meaningful_interaction",
                "threshold" => 0.03,
                "measured_value" => 0.07,
                "passes_gate" => true,
                "expected_reach_multiplier" => 3.0
              }
            },
            "summary" => %{
              "best_platform" => "x",
              "best_platform_probability" => 0.78,
              "average_gate_probability" => 0.64,
              "viral_potential_detected" => false,
              "recommended_platforms" => ["x", "facebook"]
            }
          }
        }
      }

      result = AnalysisJSON.show(%{analysis: analysis})
      platform_intel = result.data.result.platform_intelligence

      # Verify canonical structure
      assert platform_intel.decision_gates_available == true
      assert platform_intel.platform_gates_mode == "decision_gates"
      assert map_size(platform_intel.decision_gates) == 2

      # Verify X gate has all canonical fields
      x_gate = platform_intel.decision_gates["x"]
      assert x_gate["gate_pass_probability"] == 0.78
      assert x_gate["gate_type"] == "retweet_velocity"
      assert x_gate["threshold"] == 0.01
      assert x_gate["measured_value"] == 0.008
      assert x_gate["passes_gate"] == false
      assert x_gate["expected_reach_multiplier"] == 1.0
      assert x_gate["notes"] == "X algorithm heavily weights retweet velocity"

      # Verify backward compatibility fields
      # Mapped from gate_pass_probability
      assert x_gate["probability"] == 0.78
      # Mapped from passes_gate
      assert x_gate["passed"] == false

      # Verify summary extraction
      summary = platform_intel.decision_gates_summary
      assert summary.best_platform == "x"
      assert summary.best_platform_probability == 0.78
      assert summary.average_gate_probability == 0.64
      assert summary.viral_potential_detected == false
      assert summary.recommended_platforms == ["x", "facebook"]
    end

    test "handles boolean false values correctly in decision gates" do
      # Regression test for false || fallback issue
      analysis = %Analysis{
        id: Ecto.UUID.generate(),
        workspace_id: Ecto.UUID.generate(),
        status: "completed",
        result_data: %{
          "platform_decision_gates" => %{
            "platforms" => %{
              "x" => %{
                "gate_pass_probability" => 0.2,
                # This must not become nil
                "passes_gate" => false,
                "gate_type" => "engagement",
                "threshold" => 0.5
              }
            }
          }
        }
      }

      result = AnalysisJSON.show(%{analysis: analysis})
      x_gate = result.data.result.platform_intelligence.decision_gates["x"]

      # Ensure false boolean is preserved, not converted to nil
      assert x_gate["passes_gate"] == false
      # Legacy field mapping
      assert x_gate["passed"] == false
    end

    test "handles mixed atom/string keys from database" do
      # Real-world scenario where some atoms slip through normalization
      analysis = %Analysis{
        id: Ecto.UUID.generate(),
        workspace_id: Ecto.UUID.generate(),
        status: "completed",
        result_data: %{
          "platform_decision_gates" => %{
            "platforms" => %{
              "x" => %{
                "gate_pass_probability" => 0.405,
                # Atom key and value
                :gate_type => :retweet_velocity,
                "threshold" => 0.01,
                # Atom key
                :passes_gate => false,
                "measured_value" => 0.008
              }
            }
          }
        }
      }

      result = AnalysisJSON.show(%{analysis: analysis})
      x_gate = result.data.result.platform_intelligence.decision_gates["x"]

      # Verify atoms are properly handled
      # Atom converted to string
      assert x_gate["gate_type"] == "retweet_velocity"
      assert x_gate["passes_gate"] == false
      assert x_gate["gate_pass_probability"] == 0.405
      assert x_gate["threshold"] == 0.01
    end

    test "falls back to legacy format when no decision gates present" do
      analysis = %Analysis{
        id: Ecto.UUID.generate(),
        workspace_id: Ecto.UUID.generate(),
        status: "completed",
        result_data: %{
          "platform_gates" => %{
            "platform_scores" => %{"x" => 0.8, "facebook" => 0.6},
            "cross_posting_strategy" => %{}
          }
        }
      }

      result = AnalysisJSON.show(%{analysis: analysis})
      platform_intel = result.data.result.platform_intelligence

      # Should gracefully handle legacy format
      assert platform_intel.decision_gates_available == false
      assert platform_intel.platform_gates_mode == "legacy"
      assert platform_intel.decision_gates == %{}
      assert platform_intel.platform_scores == %{"x" => 0.8, "facebook" => 0.6}
    end

    test "extracts platform scores correctly from nested gates" do
      analysis = %Analysis{
        id: Ecto.UUID.generate(),
        workspace_id: Ecto.UUID.generate(),
        status: "completed",
        result_data: %{
          "platform_decision_gates" => %{
            "platforms" => %{
              "x" => %{"gate_pass_probability" => 0.8},
              "facebook" => %{"gate_pass_probability" => 0.6},
              "linkedin" => %{"gate_pass_probability" => 0.4}
            }
          }
        }
      }

      result = AnalysisJSON.show(%{analysis: analysis})
      platform_scores = result.data.result.platform_intelligence.platform_scores

      assert platform_scores == %{"x" => 0.8, "facebook" => 0.6, "linkedin" => 0.4}
    end
  end
end
