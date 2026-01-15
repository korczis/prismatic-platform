defmodule SparklineWeb.Api.V1.AnalysisJSONPlaceholderTest do
  @moduledoc """
  Tests to ensure NO placeholder contamination in Analysis JSON output.

  This prevents the critical bug where nil values are converted to "nil" strings,
  empty data structures are filled with meaningless defaults, and the API
  violates its JSON contract by returning placeholder data instead of proper nulls.
  """
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.Analysis
  alias SparklineWeb.Api.V1.AnalysisJSON

  describe "nil handling - NO STRING CONVERSION" do
    test "platform fields with nil values return actual nil, not 'nil' string" do
      analysis = %Analysis{
        id: "test-nil-platforms",
        status: "completed",
        confidence_score: 0.75,
        result_data: %{
          "platform" => nil,
          "platform_intelligence" => %{
            "platform" => nil,
            "optimal_platform" => nil
          }
        }
      }

      json = AnalysisJSON.show(%{analysis: analysis})
      pi = json[:data][:result][:platform_intelligence]

      # CRITICAL: Must be actual nil, not the string "nil"
      assert pi[:platform] == nil, "platform must be nil, not 'nil' string"
      assert pi[:optimal_platform] == nil, "optimal_platform must be nil, not 'nil' string"
      refute pi[:platform] == "nil", "platform must NOT be the string 'nil'"
      refute pi[:optimal_platform] == "nil", "optimal_platform must NOT be the string 'nil'"
    end

    test "gate_type with nil value returns actual nil, not 'nil' string" do
      analysis = %Analysis{
        id: "test-nil-gate-type",
        status: "completed",
        result_data: %{
          "platform_decision_gates" => %{
            "x" => %{
              "gate_type" => nil,
              "probability" => 0.7,
              "reasons" => ["Valid reason"]
            },
            "linkedin" => %{
              "gate_type" => "professional_engagement",
              "probability" => 0.9
            }
          }
        }
      }

      json = AnalysisJSON.show(%{analysis: analysis})
      gates = json[:data][:result][:platform_intelligence][:decision_gates]

      # X gate should have nil gate_type filtered out entirely (not present)
      refute Map.has_key?(gates["x"], "gate_type"), "nil gate_type should be omitted from output"
      refute gates["x"]["gate_type"] == "nil", "gate_type must NOT be the string 'nil'"

      # LinkedIn gate should have actual gate_type
      assert gates["linkedin"]["gate_type"] == "professional_engagement"
    end
  end

  describe "empty placeholder rejection" do
    test "completely empty decision gates are filtered out" do
      analysis = %Analysis{
        id: "test-empty-gates",
        status: "completed",
        result_data: %{
          "platform_decision_gates" => %{
            # Completely empty
            "x" => %{},
            # Only nils
            "twitter" => %{"gate_type" => nil, "reasons" => []},
            # Valid
            "linkedin" => %{"gate_type" => "engagement", "probability" => 0.8}
          }
        }
      }

      json = AnalysisJSON.show(%{analysis: analysis})
      gates = json[:data][:result][:platform_intelligence][:decision_gates]

      # Empty gates should be filtered out entirely
      refute Map.has_key?(gates, "x"), "Empty decision gate for 'x' should be filtered out"
      refute Map.has_key?(gates, "twitter"), "Nil-only gate for 'twitter' should be filtered out"

      # Valid gate should remain
      assert Map.has_key?(gates, "linkedin"), "Valid gate for 'linkedin' should be present"
      assert gates["linkedin"]["gate_type"] == "engagement"
    end

    test "decision gates with only empty reasons array are filtered out" do
      analysis = %Analysis{
        id: "test-empty-reasons",
        status: "completed",
        result_data: %{
          "platform_decision_gates" => %{
            # Only empty reasons
            "x" => %{"reasons" => []},
            "linkedin" => %{"reasons" => ["Good content"], "probability" => 0.85}
          }
        }
      }

      json = AnalysisJSON.show(%{analysis: analysis})
      gates = json[:data][:result][:platform_intelligence][:decision_gates]

      # Gate with only empty reasons should be filtered
      refute Map.has_key?(gates, "x"), "Gate with only empty reasons should be filtered out"

      # Valid gate should remain
      assert Map.has_key?(gates, "linkedin")
      assert gates["linkedin"]["reasons"] == ["Good content"]
    end
  end

  describe "canonical pass-through" do
    test "result_data is passed through without reconstruction" do
      canonical_data = %{
        "confidence_score" => 0.92,
        "platform" => "x",
        "viral_potential" => 0.73,
        "epistemic" => %{
          "confidence" => 0.88,
          "uncertainty" => 0.12
        },
        "counterfactuals" => %{
          "scenario_count" => 3,
          "scenarios" => [
            %{"description" => "Better timing", "predicted_improvement" => 0.15}
          ]
        }
      }

      analysis = %Analysis{
        id: "test-canonical",
        status: "completed",
        confidence_score: 0.92,
        result_data: canonical_data
      }

      json = AnalysisJSON.show(%{analysis: analysis})
      result = json[:data][:result]

      # Canonical data should be preserved
      assert result[:confidence_score] == 0.92
      assert result[:viral_potential] == 0.73
      assert result[:epistemic][:confidence] == 0.88
      assert result[:counterfactuals]["scenario_count"] == 3
    end
  end

  describe "metadata consistency" do
    test "meta.warnings is always an array, never mixed types" do
      analysis = %Analysis{
        id: "test-warnings",
        status: "completed",
        result_data: %{
          "epistemic_warnings" => ["Warning 1", "Warning 2"]
        }
      }

      json = AnalysisJSON.show(%{analysis: analysis})
      warnings = json[:data][:result][:meta][:warnings]

      # Warnings must be an array
      assert is_list(warnings)
      assert warnings == ["Warning 1", "Warning 2"]
    end

    test "empty warnings defaults to empty array, not nil" do
      analysis = %Analysis{
        id: "test-no-warnings",
        status: "completed",
        result_data: %{}
      }

      json = AnalysisJSON.show(%{analysis: analysis})
      warnings = json[:data][:result][:meta][:warnings]

      # Empty warnings should be empty array
      assert warnings == []
      refute is_nil(warnings)
    end
  end

  describe "regression prevention" do
    test "no placeholder strings as VALUES in critical fields" do
      analysis = %Analysis{
        id: "test-regression",
        status: "completed",
        result_data: %{
          "platform" => nil,
          "optimal_platform" => nil,
          "platform_intelligence" => %{
            "platform" => nil,
            # This used to become "metadata" before our fix
            "optimal_platform" => nil
          },
          "platform_decision_gates" => %{
            "test" => %{"gate_type" => nil}
          }
        }
      }

      json = AnalysisJSON.show(%{analysis: analysis})
      pi = json[:data][:result][:platform_intelligence]

      # These fields must NEVER have placeholder string values
      refute pi[:platform] == "nil", "platform must not be the string 'nil'"
      refute pi[:optimal_platform] == "nil", "optimal_platform must not be the string 'nil'"
      refute pi[:platform] == "metadata", "platform must not be the placeholder 'metadata'"

      refute pi[:optimal_platform] == "metadata",
             "optimal_platform must not be the placeholder 'metadata'"

      refute pi[:platform] == "unknown", "platform must not be the placeholder 'unknown'"

      # Convert to JSON string and check for literal "nil" strings as VALUES
      json_string = Jason.encode!(json)

      # The string "nil" should NEVER appear as a value
      refute String.contains?(json_string, ~s["nil"]),
             "JSON must not contain the string literal 'nil' as a value"

      # Note: "metadata" and "unknown" may appear as legitimate field names,
      # so we don't do a blanket check for those
    end
  end
end
