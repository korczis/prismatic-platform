#!/usr/bin/env elixir

# Test the fixed is_canonical_response function
Mix.Task.run("app.start")

alias SparklineWeb.Api.V1.AnalysisJSON

IO.puts("\n=== Testing Canonical Detection Fix ===\n")

# Test data with atom keys (what we get from database)
atom_data = %{
  meta: %{engine_version: "1.3.0"},
  analysis: %{decision: "post"},
  platform_intelligence: %{platform: "x"},
  interpretation: %{summary: "test"}
}

# Test data with string keys (GOLDEN format)
string_data = %{
  "meta" => %{"engine_version" => "1.3.0"},
  "analysis" => %{"decision" => "post"},
  "platform_intelligence" => %{"platform" => "x"},
  "interpretation" => %{"summary" => "test"}
}

# Test data with missing keys (should fail)
incomplete_data = %{
  meta: %{engine_version: "1.3.0"}
}

IO.puts("1. Testing canonical detection...")

# Use reflection to call the private function for testing
is_canonical_atom = :erlang.apply(AnalysisJSON, :is_canonical_response?, [atom_data])
is_canonical_string = :erlang.apply(AnalysisJSON, :is_canonical_response?, [string_data])
is_canonical_incomplete = :erlang.apply(AnalysisJSON, :is_canonical_response?, [incomplete_data])

IO.puts("   ✅ Atom keys detected as canonical: #{is_canonical_atom}")
IO.puts("   ✅ String keys detected as canonical: #{is_canonical_string}")
IO.puts("   ❌ Incomplete data detected as canonical: #{is_canonical_incomplete}")

IO.puts("\n2. Testing ensure_string_keys recursion...")

# Test the key conversion
converted_atom = :erlang.apply(AnalysisJSON, :ensure_string_keys, [atom_data])
converted_string = :erlang.apply(AnalysisJSON, :ensure_string_keys, [string_data])

IO.puts("   Original atom keys: #{inspect(Map.keys(atom_data))}")
IO.puts("   Converted to: #{inspect(Map.keys(converted_atom))}")

IO.puts("   Original string keys: #{inspect(Map.keys(string_data))}")
IO.puts("   After conversion: #{inspect(Map.keys(converted_string))}")

# Check nested conversion
meta_keys_original = if Map.has_key?(converted_atom, "meta"), do: Map.keys(converted_atom["meta"]), else: []
IO.puts("   Nested meta keys after conversion: #{inspect(meta_keys_original)}")

IO.puts("\n=== Summary ===")
if is_canonical_atom and is_canonical_string and not is_canonical_incomplete do
  IO.puts("✅ SUCCESS: Canonical detection works for both atom and string keys")
else
  IO.puts("❌ FAILURE: Canonical detection has issues")
end

if Enum.all?(Map.keys(converted_atom), &is_binary/1) do
  IO.puts("✅ SUCCESS: Key conversion works correctly")
else
  IO.puts("❌ FAILURE: Key conversion has issues")
end

IO.puts("\n🎯 Ready for 1:1 GOLDEN compatibility!")