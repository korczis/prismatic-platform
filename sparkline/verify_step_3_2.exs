#!/usr/bin/env elixir

# Step 3.2 Verification Script
# Run with: mix run verify_step_3_2.exs

defmodule Step32Verifier do
  alias SparklineWeb.Api.V1.AnalysisJSON

  def verify do
    IO.puts("\n=== Step 3.2 Polish + Reputation Hardening Verification ===\n")

    # Enable the feature flag
    System.put_env("STRATIFIED_COUNTERFACTUALS", "true")

    # Create test analysis with Big Five traits
    analysis = %{
      result_data: %{
        "analysis" => %{
          "decision" => "post",
          "confidence" => 0.8
        },
        "counterfactuals" => [
          %{"type" => "headline", "content" => "Add numbers", "delta" => 0.2}
        ],
        "analysis_traits" => %{
          "openness" => 0.5,
          "neuroticism" => 0.6,
          "emotional_hooks" => 0.4
        },
        "platform_intelligence" => %{
          "platform" => "x",
          "decision_gates" => %{
            "x" => %{"probability" => 0.45}
          }
        },
        "interpretation" => %{"confidence" => 0.8}
      },
      request_id: "test-step-3-2",
      id: "test-analysis-id",
      status: :success,
      inserted_at: DateTime.utc_now()
    }

    assigns = %{analysis: analysis}
    result = AnalysisJSON.canonical(assigns)

    extension = get_in(result, ["extensions", "counterfactuals"])
    tier_2 = get_in(extension, ["stratified", "tier_2"]) || []

    # Test 1: Version check
    version = extension["version"]

    if version == "v1.3" do
      IO.puts("✅ Version: #{version} (Step 3.2 Polish phase)")
    else
      IO.puts("❌ Version: #{version} (expected v1.3)")
    end

    # Test 2: Neutral proxy mapping
    signals =
      Enum.flat_map(tier_2, fn item ->
        [item["signal_source"] || "", item["signal_key"] || ""]
      end)

    big_five_found =
      Enum.any?(signals, fn s ->
        String.contains?(s, [
          "neuroticism",
          "openness",
          "conscientiousness",
          "extraversion",
          "agreeableness"
        ])
      end)

    if big_five_found do
      IO.puts("❌ Big Five trait names found in signals (should be neutral proxies)")
      IO.puts("   Found signals: #{inspect(signals |> Enum.take(3))}")
    else
      IO.puts("✅ No Big Five trait names - using neutral proxies")
      IO.puts("   Sample signals: #{inspect(signals |> Enum.take(2))}")
    end

    # Test 3: Semantic field naming
    gate_items = Enum.filter(tier_2, &(&1["type"] == "platform_gate_optimization"))

    if length(gate_items) > 0 do
      first_gate = hd(gate_items)

      if Map.has_key?(first_gate, "near_miss_probability_threshold") do
        IO.puts("✅ Using semantic field name: near_miss_probability_threshold")
      else
        IO.puts("❌ Missing semantic field name (should be 'near_miss_probability_threshold')")
        IO.puts("   Gate fields: #{inspect(Map.keys(first_gate))}")
      end
    else
      IO.puts("⚠️  No gate items to test semantic field naming")
    end

    # Test 4: Actionable language
    trait_items = Enum.filter(tier_2, &(&1["type"] == "trait_optimization"))

    if length(trait_items) > 0 do
      contents = Enum.map(trait_items, & &1["content"])

      actionable =
        Enum.any?(contents, fn c ->
          String.contains?(c, [
            "Add",
            "Include",
            "Use",
            "Create",
            "Replace",
            "Start with",
            "Example:"
          ])
        end)

      if actionable do
        IO.puts("✅ Tier 2 has concrete actionable language")
        IO.puts("   Sample: #{hd(contents) |> String.slice(0, 100)}...")
      else
        IO.puts("❌ Tier 2 lacks concrete actionable language")
      end
    else
      IO.puts("⚠️  No trait items to test actionable language")
    end

    # Test 5: UI Priority
    all_items = get_in(extension, ["stratified", "all"]) || []
    has_priority = Enum.all?(all_items, &Map.has_key?(&1, "ui_priority"))

    if has_priority do
      priorities = Enum.map(all_items, & &1["ui_priority"]) |> Enum.uniq() |> Enum.sort()
      IO.puts("✅ All items have ui_priority: #{inspect(priorities)}")
    else
      IO.puts("❌ Some items missing ui_priority field")
    end

    IO.puts("\n=== Verification Complete ===\n")
  end
end

Step32Verifier.verify()
