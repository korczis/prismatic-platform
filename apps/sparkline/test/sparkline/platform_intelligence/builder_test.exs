defmodule Sparkline.PlatformIntelligence.BuilderTest do
  use ExUnit.Case, async: true

  alias Sparkline.PlatformIntelligence.Builder

  describe "build/2 - Shape Detection" do
    test "prioritizes platform_decision_gates over platform_gates" do
      # New location: platform_decision_gates (Priority 1)
      analysis_result = %{
        platform_decision_gates: %{
          platforms: %{
            x: %{gate_type: "velocity_gate", passes_gate: true, probability: 0.92},
            linkedin: %{gate_type: "professional_gate", passes_gate: true, probability: 0.88}
          },
          summary: %{
            best_platform: :x,
            best_platform_probability: 0.92,
            average_gate_probability: 0.90,
            viral_potential_detected: true,
            recommended_platforms: [:x, :linkedin]
          }
        },
        # Also has platform_gates with different data (should be ignored)
        platform_gates: %{
          platforms: %{
            facebook: %{gate_type: "engagement", passes_gate: false, probability: 0.3}
          },
          summary: %{
            best_platform: :facebook,
            best_platform_probability: 0.3
          }
        }
      }

      request_params = %{platform: "x"}
      result = Builder.build(analysis_result, request_params)

      # Should use platform_decision_gates data, NOT platform_gates
      assert result["decision_gates"]["x"][:probability] == 0.92
      assert result["decision_gates"]["linkedin"][:probability] == 0.88
      assert not Map.has_key?(result["decision_gates"], "facebook")

      assert result["decision_gates_summary"]["best_platform"] == "x"
      assert result["decision_gates_summary"]["best_platform_probability"] == 0.92
      assert result["decision_gates_summary"]["recommended_platforms"] == ["x", "linkedin"]

      # Should mark as decision_gates mode
      assert result["decision_gates_available"] == true
      assert result["platform_gates_mode"] == "decision_gates"
    end

    test "falls back to platform_gates when platform_decision_gates missing" do
      # No platform_decision_gates, only platform_gates with real structure (Priority 2)
      analysis_result = %{
        platform_gates: %{
          platforms: %{
            x: %{gate_type: "retweet_velocity", passes_gate: true, probability: 0.85},
            linkedin: %{gate_type: "engagement_depth", passes_gate: false, probability: 0.42}
          },
          summary: %{
            best_platform: :x,
            best_platform_probability: 0.85,
            average_gate_probability: 0.635,
            viral_potential_detected: true,
            recommended_platforms: [:x]
          }
        }
      }

      request_params = %{platform: "x"}
      result = Builder.build(analysis_result, request_params)

      # Should use platform_gates data as fallback
      assert result["decision_gates"]["x"][:probability] == 0.85
      assert result["decision_gates"]["linkedin"][:probability] == 0.42

      assert result["decision_gates_summary"]["best_platform"] == "x"
      assert result["decision_gates_summary"]["best_platform_probability"] == 0.85

      # Should still mark as decision_gates mode
      assert result["decision_gates_available"] == true
      assert result["platform_gates_mode"] == "decision_gates"
    end

    test "detects and processes REAL gates shape (:platforms and :summary keys)" do
      # REAL gates shape from PlatformGates.evaluate_gates/2
      analysis_result = %{
        platform_gates: %{
          platforms: %{
            x: %{gate_type: "retweet_velocity", passes_gate: true, probability: 0.85},
            linkedin: %{gate_type: "engagement_depth", passes_gate: false, probability: 0.42}
          },
          summary: %{
            best_platform: :x,
            best_platform_probability: 0.85,
            average_gate_probability: 0.635,
            viral_potential_detected: true,
            recommended_platforms: [:x]
          },
          metadata: %{
            evaluation_timestamp: DateTime.utc_now(),
            algorithm_version: "v2.0"
          },
          # These might also be present in mixed scenarios
          primary_platform: :x,
          platform_scores: %{
            x: 0.85,
            linkedin: 0.42
          }
        }
      }

      request_params = %{platform: "x"}

      result = Builder.build(analysis_result, request_params)

      # Should return map with string keys (JSON-safe)
      assert is_map(result)
      assert result["platform"] == "x"
      assert result["optimal_platform"] == "x"

      # REAL gates should populate decision_gates
      assert Map.has_key?(result, "decision_gates")
      assert is_map(result["decision_gates"])

      assert Map.has_key?(result["decision_gates"], "x"),
             "Platform ID should be normalized to string"

      # Inner data still has atom keys (as returned by PlatformGates.evaluate_gates)
      assert result["decision_gates"]["x"][:probability] == 0.85
      assert result["decision_gates"]["linkedin"][:probability] == 0.42

      # Should have decision_gates_summary with real data
      assert Map.has_key?(result, "decision_gates_summary")
      assert result["decision_gates_summary"]["best_platform"] == "x"
      assert result["decision_gates_summary"]["best_platform_probability"] == 0.85
      assert result["decision_gates_summary"]["viral_potential_detected"] == true
      assert result["decision_gates_summary"]["recommended_platforms"] == ["x"]

      # Should also have legacy fields for backward compatibility
      assert Map.has_key?(result, "platform_scores")
      assert result["platform_scores"]["x"] == 0.85
    end

    test "handles platform_decision_gates with legacy structure" do
      # platform_decision_gates has legacy structure (should be ignored)
      # platform_gates has real structure (should be used as Priority 2)
      analysis_result = %{
        platform_decision_gates: %{
          # Legacy structure - missing required keys
          platform_scores: %{instagram: 0.5},
          cross_posting_strategy: %{recommended_order: [:instagram]}
        },
        platform_gates: %{
          # Real structure - should be used instead
          platforms: %{
            tiktok: %{gate_type: "viral_trend", passes_gate: true, probability: 0.95}
          },
          summary: %{
            best_platform: :tiktok,
            best_platform_probability: 0.95
          }
        }
      }

      request_params = %{platform: "tiktok"}
      result = Builder.build(analysis_result, request_params)

      # Should use platform_gates since platform_decision_gates has wrong structure
      assert result["decision_gates"]["tiktok"][:probability] == 0.95
      assert result["decision_gates_summary"]["best_platform"] == "tiktok"
      assert result["decision_gates_available"] == true
    end

    test "detects and handles LEGACY gates shape (:platform_scores and :cross_posting_strategy keys)" do
      # LEGACY gates shape from CoreEngine.evaluate_platform_gates/3
      analysis_result = %{
        platform_gates: %{
          platform_scores: %{
            x: 0.72,
            linkedin: 0.68,
            facebook: 0.55
          },
          cross_posting_strategy: %{
            recommended_order: [:x, :linkedin],
            timing_delays: %{linkedin: 30, facebook: 60}
          },
          primary_platform: :x,
          platform_specific_edits: %{
            x: ["Add trending hashtags"],
            linkedin: ["Expand professional context"]
          }
        }
      }

      request_params = %{platform: "linkedin"}

      result = Builder.build(analysis_result, request_params)

      # Should return map with string keys
      assert is_map(result)
      assert result["platform"] == "linkedin"
      assert result["optimal_platform"] == "x"

      # LEGACY gates should NOT populate decision_gates (empty)
      assert result["decision_gates"] == %{}, "Legacy shape should return empty decision_gates"

      # Should have empty decision_gates_summary for legacy gates
      assert result["decision_gates_summary"]["best_platform"] == nil
      assert result["decision_gates_summary"]["best_platform_probability"] == nil
      assert result["decision_gates_summary"]["average_gate_probability"] == nil
      assert result["decision_gates_summary"]["viral_potential_detected"] == nil
      assert result["decision_gates_summary"]["recommended_platforms"] == []

      # Should have legacy fields populated
      assert result["platform_scores"]["x"] == 0.72
      assert result["platform_scores"]["linkedin"] == 0.68
      # Note: timing_delays has string keys for JSON safety (security hardening)
      assert result["cross_posting_strategy"] == %{
               recommended_order: [:x, :linkedin],
               timing_delays: %{"linkedin" => 30, "facebook" => 60}
             }

      assert result["platform_specific_edits"] == ["Expand professional context"]
      assert result["gates_passed"] == ["x"], "Gates passed based on >0.7 threshold"
    end

    test "handles missing :platform_gates gracefully" do
      analysis_result = %{
        # No :platform_gates key
        analysis: %{content: "test"}
      }

      request_params = %{platform: "linkedin"}

      result = Builder.build(analysis_result, request_params)

      # Should return map with string keys and defaults
      assert is_map(result)
      assert result["platform"] == "linkedin"
      assert result["decision_gates"] == %{}
      assert result["decision_gates_summary"]["best_platform"] == nil
    end

    test "normalizes platform IDs from atoms to strings" do
      analysis_result = %{
        platform_gates: %{
          platforms: %{
            :x => %{probability: 0.9},
            :linkedin => %{probability: 0.7},
            :facebook => %{probability: 0.6}
          },
          summary: %{
            best_platform: :x,
            recommended_platforms: [:x, :linkedin]
          }
        }
      }

      request_params = %{platform: "x"}

      result = Builder.build(analysis_result, request_params)

      # All platform IDs should be strings
      assert Map.keys(result["decision_gates"]) |> Enum.all?(&is_binary/1)
      assert result["decision_gates_summary"]["best_platform"] == "x"
      assert result["decision_gates_summary"]["recommended_platforms"] == ["x", "linkedin"]
    end

    test "uses default platform 'x' when not provided" do
      analysis_result = %{
        platform_gates: %{
          platforms: %{},
          summary: %{}
        }
      }

      request_params = %{}

      result = Builder.build(analysis_result, request_params)

      assert result["platform"] == "x"
    end

    test "handles empty maps without crashing" do
      analysis_result = %{}
      request_params = %{}

      result = Builder.build(analysis_result, request_params)

      assert is_map(result)
      assert result["platform"] == "x"
      assert result["decision_gates"] == %{}
    end

    test "handles non-map inputs gracefully" do
      # Fallback clause should return empty map
      assert Builder.build(nil, %{}) == %{}
      assert Builder.build(%{}, nil) == %{}
      assert Builder.build("not a map", %{}) == %{}
    end
  end

  describe "build/2 - Edge Cases" do
    test "handles mixed/malformed platform_gates structures" do
      # Malformed structure with partial REAL and partial LEGACY keys
      analysis_result = %{
        platform_gates: %{
          # Has platforms but no summary (incomplete REAL gates)
          platforms: %{
            x: %{probability: 0.9}
          },
          # Has legacy fields
          platform_scores: %{linkedin: 0.8},
          cross_posting_strategy: %{recommended_order: [:linkedin]}
        }
      }

      request_params = %{platform: "x"}

      result = Builder.build(analysis_result, request_params)

      # Should fall back to LEGACY behavior since REAL gates are incomplete
      assert result["decision_gates"] == %{}
      assert result["decision_gates_summary"]["best_platform"] == nil
      assert result["platform_scores"]["linkedin"] == 0.8
    end

    test "handles string keys in platform_gates" do
      # Sometimes the data might come with string keys instead of atoms
      analysis_result = %{
        "platform_gates" => %{
          "platforms" => %{
            "x" => %{gate_type: "viral", probability: 0.95}
          },
          "summary" => %{
            best_platform: "x",
            best_platform_probability: 0.95
          }
        }
      }

      request_params = %{platform: "x"}

      result = Builder.build(analysis_result, request_params)

      # Should still work with string keys in the input
      assert result["platform"] == "x"
      # String keys in input won't match the atom key check, so it falls to empty
      assert result["decision_gates"] == %{}
    end

    test "handles atom vs string platform names in request_params" do
      analysis_result = %{
        platform_gates: %{
          platforms: %{x: %{probability: 0.8}},
          summary: %{best_platform: :x}
        }
      }

      # Test with atom platform
      result_atom = Builder.build(analysis_result, %{platform: :linkedin})
      assert result_atom["platform"] == "linkedin"

      # Test with string platform
      result_string = Builder.build(analysis_result, %{platform: "twitter"})
      assert result_string["platform"] == "twitter"
    end

    test "handles completely empty platform_gates" do
      analysis_result = %{
        platform_gates: %{}
      }

      request_params = %{platform: "facebook"}

      result = Builder.build(analysis_result, request_params)

      assert result["platform"] == "facebook"
      assert result["decision_gates"] == %{}
      assert result["decision_gates_summary"]["best_platform"] == nil
      assert result["platform_scores"] == %{}
      assert result["cross_posting_strategy"] == %{}
    end

    test "handles nested nil values in platform_gates" do
      analysis_result = %{
        platform_gates: %{
          platforms: nil,
          summary: nil,
          platform_scores: nil,
          cross_posting_strategy: nil
        }
      }

      request_params = %{platform: "instagram"}

      result = Builder.build(analysis_result, request_params)

      # Should handle nil values gracefully
      assert result["platform"] == "instagram"
      assert result["decision_gates"] == %{}
      assert result["platform_scores"] == %{}
      assert result["cross_posting_strategy"] == %{}
    end

    test "preserves all fields even when shape detection changes" do
      # Test that backward compatibility is maintained
      analysis_result = %{
        platform_gates: %{
          # REAL gates
          platforms: %{
            linkedin: %{gate_type: "professional_network", passes_gate: true, probability: 0.91}
          },
          summary: %{
            best_platform: :linkedin,
            best_platform_probability: 0.91
          },
          # Legacy fields that should still be preserved
          primary_platform: :linkedin,
          platform_scores: %{linkedin: 0.91, x: 0.45},
          cross_posting_strategy: %{
            recommended_order: [:linkedin, :x]
          },
          platform_specific_edits: %{
            linkedin: ["Add professional context"],
            x: ["Shorten for Twitter"]
          }
        }
      }

      request_params = %{platform: "linkedin"}

      result = Builder.build(analysis_result, request_params)

      # All fields should be present
      assert result["platform"] == "linkedin"
      assert result["optimal_platform"] == "linkedin"

      # REAL gates data
      assert result["decision_gates"]["linkedin"][:probability] == 0.91
      assert result["decision_gates_summary"]["best_platform"] == "linkedin"

      # Legacy fields should still be there
      assert result["platform_scores"]["linkedin"] == 0.91

      assert result["cross_posting_strategy"] == %{
               recommended_order: [:linkedin, :x]
             }

      assert result["platform_specific_edits"] == ["Add professional context"]
      assert result["gates_passed"] == ["linkedin"], "Gates passed for scores > 0.7"
    end
  end
end
