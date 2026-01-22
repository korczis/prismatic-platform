#!/usr/bin/env elixir

# Script to test canonical structure comparison
# Simulates the canonical_parity_test to understand the actual JSON structure

defmodule CanonicalStructureTest do
  @moduledoc """
  Direct test of canonical structure to identify JSON differences
  """

  alias SparklineWeb.Api.V1.AnalysisJSON
  alias Sparkline.Analysis.Analysis

  # GOLDEN v1.3.0 canonical structure (simplified for analysis)
  @golden_canonical %{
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
    "analysis" => %{
      "score" => 0.75,
      "confidence" => 0.75,
      "uncertainty" => 0.25,
      "decision" => "post",
      "decision_label" => "RECOMMENDED",
      "epistemic_status" => "high"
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
        "dominant_category" => "emotional"
      }
    },
    "platform_intelligence" => %{
      "decision_gates" => %{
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
      "decision_gates_summary" => %{
        "best_platform" => "x",
        "best_platform_probability" => 0.78,
        "average_gate_probability" => 0.615,
        "viral_potential_detected" => true,
        "recommended_platforms" => ["x"]
      }
    },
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
      }
    ]
  }

  def run do
    IO.puts("=== CANONICAL STRUCTURE DIFF ANALYSIS ===\n")

    # Create a test analysis with golden canonical data
    analysis = %Analysis{
      id: Ecto.UUID.generate(),
      workspace_id: Ecto.UUID.generate(),
      status: "completed",
      input_type: "text",
      input_content: "Test content",
      result_data: @golden_canonical,
      confidence_score: 0.75,
      inserted_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }

    # Render through the JSON view (what GET endpoint returns)
    rendered = AnalysisJSON.show(%{analysis: analysis})
    current = rendered.data.result

    IO.puts("STRUCTURE ANALYSIS:")
    IO.puts("==================\n")

    # Analyze top-level keys
    golden_keys = Map.keys(@golden_canonical) |> MapSet.new()
    current_keys = Map.keys(current) |> MapSet.new()

    IO.puts("1. TOP-LEVEL KEYS DIFF:")

    IO.puts(
      "   Golden has but Current missing: #{inspect(MapSet.difference(golden_keys, current_keys) |> MapSet.to_list())}"
    )

    IO.puts(
      "   Current has but Golden missing: #{inspect(MapSet.difference(current_keys, golden_keys) |> MapSet.to_list())}"
    )

    IO.puts("")

    # Analyze meta subtree
    IO.puts("2. META SUBTREE:")
    analyze_subtree(@golden_canonical["meta"], get_in(current, [:meta]), "meta")
    IO.puts("")

    # Analyze platform_intelligence subtree
    IO.puts("3. PLATFORM_INTELLIGENCE SUBTREE:")

    analyze_subtree(
      @golden_canonical["platform_intelligence"],
      get_in(current, [:platform_intelligence]),
      "platform_intelligence"
    )

    IO.puts("")

    # Analyze analysis_traits subtree
    IO.puts("4. ANALYSIS_TRAITS SUBTREE:")

    analyze_subtree(
      @golden_canonical["analysis_traits"],
      get_in(current, [:analysis_traits]),
      "analysis_traits"
    )

    IO.puts("")

    # Analyze counterfactuals item schema
    IO.puts("5. COUNTERFACTUALS_ALL ITEM SCHEMA:")
    golden_item = List.first(@golden_canonical["counterfactuals_all"] || [])
    current_item = List.first(Map.get(current, :counterfactuals_all, []))

    if golden_item && current_item do
      analyze_subtree(golden_item, current_item, "counterfactuals_all[0]")
    else
      IO.puts("   Missing counterfactuals data")
    end

    IO.puts("")

    # Final verdict
    IO.puts("6. COMPATIBILITY VERDICT:")
    compatible = check_compatibility(golden_keys, current_keys, current)
    IO.puts("   Compatible: #{if compatible, do: "YES", else: "NO"}")
    IO.puts("")

    IO.puts("7. MINIMAL CHANGES FOR 1:1 GOLDEN RESTORATION:")
    suggest_changes(current)
  end

  defp analyze_subtree(nil, nil, _path), do: IO.puts("   Both nil")

  defp analyze_subtree(golden, nil, path),
    do: IO.puts("   MISSING in Current: #{path} (Golden has #{map_size(golden)} keys)")

  defp analyze_subtree(nil, current, path),
    do: IO.puts("   EXTRA in Current: #{path} (Current has #{inspect(Map.keys(current))})")

  defp analyze_subtree(golden, current, path) when is_map(golden) and is_map(current) do
    golden_keys = Map.keys(golden) |> MapSet.new()
    current_keys = Map.keys(current) |> MapSet.new()

    missing = MapSet.difference(golden_keys, current_keys) |> MapSet.to_list()
    extra = MapSet.difference(current_keys, golden_keys) |> MapSet.to_list()

    if length(missing) > 0 do
      IO.puts("   #{path}: Missing keys: #{inspect(missing)}")
    end

    if length(extra) > 0 do
      IO.puts("   #{path}: Extra keys: #{inspect(extra)}")
    end

    # Check type/value differences for common keys
    common_keys = MapSet.intersection(golden_keys, current_keys)

    Enum.each(common_keys, fn key ->
      golden_val = golden[key]
      current_val = current[key]

      cond do
        is_map(golden_val) && is_map(current_val) ->
          # Recurse into nested maps
          analyze_subtree(golden_val, current_val, "#{path}.#{key}")

        is_list(golden_val) && is_list(current_val) ->
          if length(golden_val) != length(current_val) do
            IO.puts(
              "   #{path}.#{key}: List length mismatch (Golden: #{length(golden_val)}, Current: #{length(current_val)})"
            )
          end

        type_of(golden_val) != type_of(current_val) ->
          IO.puts(
            "   #{path}.#{key}: Type mismatch (Golden: #{type_of(golden_val)}, Current: #{type_of(current_val)})"
          )

        true ->
          # Same type, check if values differ significantly
          if golden_val != current_val && !close_enough?(golden_val, current_val) do
            IO.puts(
              "   #{path}.#{key}: Value diff (Golden: #{inspect(golden_val, limit: 20)}, Current: #{inspect(current_val, limit: 20)})"
            )
          end
      end
    end)
  end

  defp type_of(val) when is_binary(val), do: "string"
  defp type_of(val) when is_number(val), do: "number"
  defp type_of(val) when is_boolean(val), do: "boolean"
  defp type_of(val) when is_map(val), do: "map"
  defp type_of(val) when is_list(val), do: "list"
  defp type_of(val) when is_atom(val), do: "atom"
  defp type_of(_), do: "unknown"

  defp close_enough?(a, b) when is_number(a) and is_number(b), do: abs(a - b) < 0.001
  defp close_enough?(_, _), do: false

  defp check_compatibility(golden_keys, current_keys, current) do
    # Check if all critical golden keys are present
    critical_keys = ~w(meta analysis analysis_traits platform_intelligence counterfactuals_all)

    has_critical =
      Enum.all?(critical_keys, fn key ->
        Map.has_key?(current, String.to_existing_atom(key))
      end)

    has_critical
  end

  defp suggest_changes(current) do
    suggestions = []

    # Check for atom vs string key issues
    if is_map(current[:meta]) && !Map.has_key?(current[:meta], "engine_version") do
      IO.puts("   - Convert meta keys from atoms to strings")
    end

    if is_map(current[:platform_intelligence]) do
      pi = current[:platform_intelligence]

      if !Map.has_key?(pi, :decision_gates_summary) && Map.has_key?(pi, :decision_gates_summary) do
        IO.puts("   - Ensure decision_gates_summary is properly structured")
      end
    end

    IO.puts("   - Ensure all numeric values are preserved (not nil)")
    IO.puts("   - Preserve all nested structures without flattening")
  end
end

# Run the test
CanonicalStructureTest.run()
