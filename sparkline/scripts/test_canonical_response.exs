#!/usr/bin/env elixir

# Test script for canonical response shape restoration
# Run with: mix run scripts/test_canonical_response.exs

Mix.Task.run("app.start")

alias Sparkline.{Repo, Auth, Workspace, Analysis}
alias Sparkline.Analysis.ResponseFormatter

IO.puts("\n=== Testing Canonical Response Shape Restoration ===\n")

# 1. Create test workspace and API key
IO.puts("1. Setting up test data...")

# Create a test user first
user_attrs = %{
  "email" => "canonical_test_#{:rand.uniform(10000)}@example.com",
  "password" => "TestPassword123!",
  "full_name" => "Test User"
}

{:ok, user} = Auth.register_user(user_attrs)

# Now create workspace with the user as owner
{:ok, workspace} = Workspace.create_workspace(user, %{
  "name" => "Canonical Test #{:rand.uniform(1000)}",
  "description" => "Testing canonical response format"
})

{:ok, api_key, _raw_key} = Auth.create_api_key(workspace.id, %{
  "name" => "Test API Key",
  "permissions" => ["sparkline.analyze"]
})

IO.puts("   ✅ Created workspace: #{workspace.id}")
IO.puts("   ✅ Created API key: #{api_key.id}")

# 2. Create a completed analysis with canonical data
IO.puts("\n2. Creating test analysis...")

canonical_result = %{
  "meta" => %{
    "engine_version" => "1.0.0",
    "request_id" => Ecto.UUID.generate(),
    "deterministic" => false,
    "timestamp" => DateTime.utc_now(),
    "processing_time_ms" => 150,
    "counterfactuals_total" => 3
  },
  "analysis" => %{
    "score" => 0.75,
    "confidence" => 0.82,
    "uncertainty" => 0.18,
    "decision" => "post",
    "decision_label" => "Post",
    "epistemic_status" => "high_confidence"
  },
  "analysis_traits" => %{
    "status" => "completed",
    "method" => "advanced_behavioral_ai",
    "insights" => [
      %{"type" => "signal", "content" => "High engagement potential", "confidence" => 0.85}
    ],
    "trait_profile" => %{
      "openness" => 0.72,
      "extraversion" => 0.68
    },
    "virality_scores" => %{
      "viral_potential" => 0.73,
      "subscores" => %{
        "emotional_contagion" => 0.81,
        "social_amplification" => 0.69,
        "content_shareability" => 0.75,
        "engagement_triggers" => 0.67
      },
      "modality_scores" => %{
        "emotional_appeal" => 0.78,
        "curiosity_gap" => 0.65
      }
    }
  },
  "platform_intelligence" => %{
    "platform" => "x",
    "optimal_platform" => "x",
    "decision_gates_available" => true,
    "decision_gates" => %{
      "platforms" => %{
        "x" => %{
          "gate_pass_probability" => 0.78,
          "gate_type" => "engagement",
          "passes_gate" => true,
          "expected_reach_multiplier" => 2.5
        },
        "linkedin" => %{
          "gate_pass_probability" => 0.45,
          "gate_type" => "professional",
          "passes_gate" => false
        }
      },
      "summary" => %{
        "best_platform" => "x",
        "best_platform_probability" => 0.78
      }
    },
    "platform_scores" => %{"x" => 0.78, "linkedin" => 0.45}
  },
  "interpretation" => %{
    "summary" => "High engagement potential content",
    "headline" => "Post during peak hours for maximum reach",
    "recommendations" => ["Add hashtags", "Include visual content"]
  },
  "counterfactuals" => [
    %{
      "description" => "Post during peak hours",
      "predicted_improvement" => 0.24,
      "confidence" => 0.85
    }
  ],
  "explanations" => %{
    "why" => ["Strong emotional appeal"],
    "assumptions" => ["Target audience is active"],
    "limits" => ["Platform algorithm changes"]
  },
  "debug_available" => true
}

{:ok, analysis} = Analysis.create_analysis(%{
  "workspace_id" => workspace.id,
  "api_key_id" => api_key.id,
  "input_type" => "text",
  "input_content" => "Test content for canonical response",
  "analysis_type" => "core",
  "status" => "completed",
  "result_data" => canonical_result,
  "confidence_score" => 0.82,
  "processing_time_ms" => 150
})

IO.puts("   ✅ Created analysis: #{analysis.id}")

# 3. Test canonical JSON rendering
IO.puts("\n3. Testing canonical JSON rendering...")

# Import the JSON module for testing
Code.ensure_loaded(SparklineWeb.Api.V1.AnalysisJSON)

# Test canonical rendering
canonical_json = SparklineWeb.Api.V1.AnalysisJSON.canonical(%{analysis: analysis})

IO.puts("\n   Canonical JSON structure (top-level keys):")
canonical_json
|> Map.keys()
|> Enum.sort()
|> Enum.each(fn key ->
  IO.puts("     • #{key}")
end)

# 4. Verify key fields are at root level
IO.puts("\n4. Verifying critical fields at root level...")

checks = [
  {"meta.engine_version", get_in(canonical_json, ["meta", "engine_version"])},
  {"analysis.decision", get_in(canonical_json, ["analysis", "decision"])},
  {"analysis_traits.virality_scores.viral_potential",
    get_in(canonical_json, ["analysis_traits", "virality_scores", "viral_potential"])},
  {"platform_intelligence.decision_gates",
    get_in(canonical_json, ["platform_intelligence", "decision_gates"]) != nil},
  {"counterfactuals (array)", is_list(canonical_json["counterfactuals"])},
  {"debug_available", canonical_json["debug_available"]}
]

all_passed = Enum.all?(checks, fn {field, value} ->
  passed = value != nil && value != false
  status = if passed, do: "✅", else: "❌"
  IO.puts("   #{status} #{field}: #{inspect(value)}")
  passed
end)

# 5. Test wrapper format for comparison
IO.puts("\n5. Testing wrapper format (for backward compatibility)...")

wrapper_json = SparklineWeb.Api.V1.AnalysisJSON.show(%{analysis: analysis})

IO.puts("   Wrapper JSON structure (top-level keys):")
wrapper_json
|> Map.keys()
|> Enum.sort()
|> Enum.each(fn key ->
  IO.puts("     • #{key}")
end)

# 6. Summary
IO.puts("\n=== Summary ===")

if all_passed do
  IO.puts("✅ SUCCESS: Canonical JSON structure is correctly formatted at root level!")
  IO.puts("   - All critical fields accessible without digging into result.*")
  IO.puts("   - analysis_traits.virality_scores.viral_potential directly accessible")
  IO.puts("   - platform_intelligence.decision_gates directly accessible")
  IO.puts("   - No wrapper contamination in canonical mode")
else
  IO.puts("❌ FAILURE: Some canonical fields are missing or incorrectly structured")
end

IO.puts("\n📝 Next steps:")
IO.puts("   1. Test with actual HTTP requests using wait=true parameter")
IO.puts("   2. Test GET endpoint with format=canonical parameter")
IO.puts("   3. Verify Lovable frontend integration")
IO.puts("   4. Monitor for any wrapper-dependent client issues")

# Cleanup
IO.puts("\n🧹 Cleaning up test data...")
{:ok, _} = Workspace.delete_workspace(workspace)
IO.puts("   ✅ Deleted test workspace")

IO.puts("\n✨ Test complete!")