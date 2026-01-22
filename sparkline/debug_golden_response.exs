#!/usr/bin/env elixir

# Debug script to test Golden CORE + Extensions structure

Mix.install([])

# Simulate the enforce_golden_field_compliance function
defmodule Debug do
  def enforce_golden_field_compliance(result) when is_map(result) do
    golden_keys = [
      "meta",
      "analysis",
      "analysis_traits",
      "platform_intelligence",
      "interpretation",
      "counterfactuals",
      "counterfactuals_all",
      "explanations",
      "debug_available"
    ]

    # Separate Golden keys from excess fields
    golden_fields = Map.take(result, golden_keys)
    excess_fields = Map.drop(result, golden_keys)

    IO.puts("Golden fields count: #{map_size(golden_fields)}")
    IO.puts("Excess fields count: #{map_size(excess_fields)}")
    IO.puts("Excess field keys: #{inspect(Map.keys(excess_fields))}")

    # If there are excess fields, preserve them under "extensions"
    if map_size(excess_fields) > 0 do
      result = Map.put(golden_fields, "extensions", excess_fields)
      IO.puts("Final result keys: #{inspect(Map.keys(result))}")
      result
    else
      IO.puts("No excess fields, returning golden fields only")
      golden_fields
    end
  end
end

# Test with sample data that mimics the failing test
test_data = %{
  "meta" => %{"engine_version" => "1.3.0"},
  "analysis" => %{"score" => 0.5},
  "analysis_traits" => %{},
  "platform_intelligence" => %{},
  "interpretation" => %{},
  "counterfactuals" => [],
  "counterfactuals_all" => [],
  "explanations" => %{},
  "debug_available" => true,
  "virality_scores" => %{"version" => "1.0.0"},
  "personality_traits" => %{"openness" => 0.5},
  "social_traits" => %{"empathy" => 0.5},
  "trait_confidence" => 0.981,
  "dominant_traits" => []
}

IO.puts("=== Testing Golden CORE + Extensions Logic ===")
result = Debug.enforce_golden_field_compliance(test_data)
IO.puts("=== Final Result Structure ===")
IO.inspect(result, limit: :infinity, pretty: true)
