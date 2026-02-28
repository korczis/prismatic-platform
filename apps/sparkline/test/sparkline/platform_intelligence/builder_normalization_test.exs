defmodule Sparkline.PlatformIntelligence.BuilderNormalizationTest do
  use ExUnit.Case, async: true
  alias Sparkline.PlatformIntelligence.Builder

  describe "decision_gates normalization" do
    test "converts gate_type atoms to strings" do
      analysis_result = %{
        platform_decision_gates: %{
          platforms: %{
            x: %{
              gate_type: :retweet_velocity,
              passes_gate: true,
              probability: 0.92
            },
            linkedin: %{
              gate_type: :professional_engagement,
              passes_gate: false,
              probability: 0.45
            }
          },
          summary: %{
            best_platform: :x,
            best_platform_probability: 0.92,
            recommended_platforms: [:x]
          }
        }
      }

      request_params = %{platform: "x"}
      result = Builder.build(analysis_result, request_params)

      # Check that platform IDs are strings
      assert Map.has_key?(result["decision_gates"], "x")
      assert Map.has_key?(result["decision_gates"], "linkedin")

      # Check that gate_type values are strings, not atoms
      assert result["decision_gates"]["x"]["gate_type"] == "retweet_velocity"
      assert result["decision_gates"]["linkedin"]["gate_type"] == "professional_engagement"

      # Check that boolean values remain boolean
      assert result["decision_gates"]["x"]["passes_gate"] == true
      assert result["decision_gates"]["linkedin"]["passes_gate"] == false

      # Check that numeric values remain numeric
      assert result["decision_gates"]["x"]["probability"] == 0.92
      assert result["decision_gates"]["linkedin"]["probability"] == 0.45
    end

    test "converts viral_trend gate_type to string" do
      analysis_result = %{
        platform_gates: %{
          platforms: %{
            tiktok: %{
              gate_type: :viral_trend,
              passes_gate: true,
              virality_score: 0.87
            }
          },
          summary: %{
            best_platform: :tiktok,
            viral_potential_detected: true
          }
        }
      }

      request_params = %{platform: "tiktok"}
      result = Builder.build(analysis_result, request_params)

      assert result["decision_gates"]["tiktok"]["gate_type"] == "viral_trend"
      assert result["decision_gates"]["tiktok"]["passes_gate"] == true
      assert result["decision_gates"]["tiktok"]["virality_score"] == 0.87
    end

    test "handles nested atom keys in gate data" do
      analysis_result = %{
        platform_decision_gates: %{
          platforms: %{
            facebook: %{
              gate_type: :engagement_potential,
              passes_gate: true,
              metadata: %{
                audience_type: :broad,
                content_type: :educational
              }
            }
          },
          summary: %{best_platform: :facebook}
        }
      }

      request_params = %{platform: "facebook"}
      result = Builder.build(analysis_result, request_params)

      # Check nested atoms are converted
      metadata = result["decision_gates"]["facebook"]["metadata"]
      assert metadata["audience_type"] == "broad"
      assert metadata["content_type"] == "educational"
    end
  end

  describe "recommended_platforms normalization" do
    test "returns empty array when no platforms recommended" do
      analysis_result = %{
        platform_decision_gates: %{
          platforms: %{},
          summary: %{
            best_platform: nil,
            recommended_platforms: nil
          }
        }
      }

      request_params = %{platform: "x"}
      result = Builder.build(analysis_result, request_params)

      assert result["decision_gates_summary"]["recommended_platforms"] == []
    end

    test "filters out 'none' from recommended platforms" do
      analysis_result = %{
        platform_decision_gates: %{
          platforms: %{},
          summary: %{
            best_platform: :x,
            recommended_platforms: [:x, :none, :linkedin]
          }
        }
      }

      request_params = %{platform: "x"}
      result = Builder.build(analysis_result, request_params)

      # Should only have "x" and "linkedin", not "none"
      assert result["decision_gates_summary"]["recommended_platforms"] == ["x", "linkedin"]
    end

    test "converts atom platform names to strings" do
      analysis_result = %{
        platform_decision_gates: %{
          platforms: %{},
          summary: %{
            best_platform: :linkedin,
            recommended_platforms: [:linkedin, :facebook, :instagram]
          }
        }
      }

      request_params = %{platform: "linkedin"}
      result = Builder.build(analysis_result, request_params)

      assert result["decision_gates_summary"]["recommended_platforms"] == [
               "linkedin",
               "facebook",
               "instagram"
             ]

      assert result["decision_gates_summary"]["best_platform"] == "linkedin"
    end

    test "handles empty string in recommended platforms" do
      analysis_result = %{
        platform_decision_gates: %{
          platforms: %{},
          summary: %{
            best_platform: :x,
            recommended_platforms: [:x, "", nil, :linkedin]
          }
        }
      }

      request_params = %{platform: "x"}
      result = Builder.build(analysis_result, request_params)

      # Should filter out empty string and nil
      assert result["decision_gates_summary"]["recommended_platforms"] == ["x", "linkedin"]
    end
  end

  describe "JSON-friendliness" do
    test "entire result is JSON-encodable" do
      analysis_result = %{
        platform_decision_gates: %{
          platforms: %{
            x: %{
              gate_type: :retweet_velocity,
              passes_gate: true,
              sub_data: %{
                category: :viral,
                tags: [:trending, :hot]
              }
            }
          },
          summary: %{
            best_platform: :x,
            recommended_platforms: [:x, :none, :linkedin],
            viral_potential_detected: true
          }
        }
      }

      request_params = %{platform: "x"}
      result = Builder.build(analysis_result, request_params)

      # Should successfully encode to JSON without errors
      assert {:ok, json} = Jason.encode(result)
      assert is_binary(json)

      # Decode and verify structure preserved
      assert {:ok, decoded} = Jason.decode(json)
      assert decoded["decision_gates"]["x"]["gate_type"] == "retweet_velocity"
      assert decoded["decision_gates"]["x"]["sub_data"]["category"] == "viral"
      assert decoded["decision_gates"]["x"]["sub_data"]["tags"] == ["trending", "hot"]
      assert decoded["decision_gates_summary"]["recommended_platforms"] == ["x", "linkedin"]
    end
  end
end
