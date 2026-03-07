#!/usr/bin/env elixir

# Test script to verify JSON-friendly normalization in PlatformIntelligence.Builder
# Run with: elixir test_json_friendly.exs

Mix.start()
Mix.shell(Mix.Shell.Process)

# Navigate to sparkline directory
File.cd!("sparkline")

# Compile the project
IO.puts("Compiling sparkline...")
Mix.Task.run("compile")

# Load the module
Code.ensure_loaded!(Sparkline.PlatformIntelligence.Builder)

# Test case 1: Basic gate_type normalization
test_case_1 = fn ->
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
        },
        tiktok: %{
          gate_type: :viral_trend,
          passes_gate: true,
          probability: 0.87
        }
      },
      summary: %{
        best_platform: :x,
        best_platform_probability: 0.92,
        recommended_platforms: [:x, :tiktok],
        viral_potential_detected: true
      }
    }
  }

  request_params = %{platform: "x"}
  result = Sparkline.PlatformIntelligence.Builder.build(analysis_result, request_params)

  # Verify gate_type values are strings
  x_gate = result["decision_gates"]["x"]
  linkedin_gate = result["decision_gates"]["linkedin"]
  tiktok_gate = result["decision_gates"]["tiktok"]

  if x_gate["gate_type"] == "retweet_velocity" and
     linkedin_gate["gate_type"] == "professional_engagement" and
     tiktok_gate["gate_type"] == "viral_trend" do
    IO.puts("✅ Test 1 PASSED: gate_type atoms converted to strings")
    true
  else
    IO.puts("❌ Test 1 FAILED: gate_type values not properly stringified")
    IO.inspect(result["decision_gates"], label: "decision_gates")
    false
  end
end

# Test case 2: Recommended platforms normalization
test_case_2 = fn ->
  analysis_result = %{
    platform_decision_gates: %{
      platforms: %{},
      summary: %{
        best_platform: :linkedin,
        recommended_platforms: [:linkedin, :none, :facebook, "", nil]
      }
    }
  }

  request_params = %{platform: "linkedin"}
  result = Sparkline.PlatformIntelligence.Builder.build(analysis_result, request_params)

  recommended = result["decision_gates_summary"]["recommended_platforms"]

  if recommended == ["linkedin", "facebook"] do
    IO.puts("✅ Test 2 PASSED: recommended_platforms filters out 'none', empty strings, and nils")
    true
  else
    IO.puts("❌ Test 2 FAILED: recommended_platforms not properly normalized")
    IO.inspect(recommended, label: "recommended_platforms")
    false
  end
end

# Test case 3: JSON encoding
test_case_3 = fn ->
  analysis_result = %{
    platform_decision_gates: %{
      platforms: %{
        facebook: %{
          gate_type: :engagement_potential,
          passes_gate: true,
          metadata: %{
            audience_type: :broad,
            content_type: :educational,
            nested: %{
              tags: [:trending, :hot],
              score_type: :high
            }
          }
        }
      },
      summary: %{
        best_platform: :facebook,
        recommended_platforms: [:facebook, :none]
      }
    }
  }

  request_params = %{platform: "facebook"}
  result = Sparkline.PlatformIntelligence.Builder.build(analysis_result, request_params)

  case Jason.encode(result) do
    {:ok, json} ->
      # Verify it encodes without error
      case Jason.decode(json) do
        {:ok, decoded} ->
          # Check nested atoms were converted
          metadata = decoded["decision_gates"]["facebook"]["metadata"]
          nested = metadata["nested"]

          if metadata["audience_type"] == "broad" and
             metadata["content_type"] == "educational" and
             nested["tags"] == ["trending", "hot"] and
             nested["score_type"] == "high" and
             decoded["decision_gates_summary"]["recommended_platforms"] == ["facebook"] do
            IO.puts("✅ Test 3 PASSED: Entire result is JSON-encodable with proper normalization")
            true
          else
            IO.puts("❌ Test 3 FAILED: Nested values not properly normalized")
            IO.inspect(decoded["decision_gates"]["facebook"], label: "facebook gate")
            false
          end
        {:error, reason} ->
          IO.puts("❌ Test 3 FAILED: JSON decode error: #{inspect(reason)}")
          false
      end
    {:error, reason} ->
      IO.puts("❌ Test 3 FAILED: JSON encode error: #{inspect(reason)}")
      IO.inspect(result, label: "Result that failed to encode")
      false
  end
end

# Run all tests
IO.puts("\n=== Running JSON Friendliness Tests ===\n")

results = [
  test_case_1.(),
  test_case_2.(),
  test_case_3.()
]

passed = Enum.count(results, & &1)
total = length(results)

IO.puts("\n=== Test Summary ===")
IO.puts("#{passed}/#{total} tests passed")

if passed == total do
  IO.puts("\n✅ ALL TESTS PASSED - JSON friendliness successfully implemented!")
  System.halt(0)
else
  IO.puts("\n❌ Some tests failed. Please review the output above.")
  System.halt(1)
end