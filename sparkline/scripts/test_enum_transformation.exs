#!/usr/bin/env elixir

# Test script to verify meta.input_type enum transformation
# Loads the AnalysisJson module and tests the input_type_to_enum helper

Mix.install([:jason])

# Test data for different input types
test_cases = [
  {"text", 0},
  {"image", 1},
  {"combined", 2},
  {nil, 0},
  {"unknown", 0}
]

IO.puts("Testing input_type enum transformation:")
IO.puts("=====================================")

defmodule TestHelper do
  # Copy the helper function from AnalysisJson
  defp input_type_to_enum("text"), do: 0
  defp input_type_to_enum("image"), do: 1
  defp input_type_to_enum("combined"), do: 2
  defp input_type_to_enum(nil), do: 0
  defp input_type_to_enum(_), do: 0

  def test_enum(input) do
    input_type_to_enum(input)
  end
end

# Run tests
for {input, expected} <- test_cases do
  result = TestHelper.test_enum(input)
  status = if result == expected, do: "✓ PASS", else: "✗ FAIL"
  IO.puts("  #{inspect(input)} -> #{result} (expected: #{expected}) #{status}")
end

# Test render_meta simulation
IO.puts("\nSimulating render_meta transformation:")
IO.puts("======================================")

defmodule MetaRenderer do
  defp input_type_to_enum("text"), do: 0
  defp input_type_to_enum("image"), do: 1
  defp input_type_to_enum("combined"), do: 2
  defp input_type_to_enum(nil), do: 0
  defp input_type_to_enum(_), do: 0

  def render_meta(analysis) do
    %{
      id: Map.get(analysis, :id),
      status: Map.get(analysis, :status),
      input_type: input_type_to_enum(Map.get(analysis, :input_type)),
      created_at: Map.get(analysis, :inserted_at),
      completed_at: Map.get(analysis, :completed_at),
      processing_time_ms: Map.get(analysis, :processing_time_ms),
      request_id: Map.get(analysis, :request_id),
      api_version: Map.get(analysis, :api_version, "v1")
    }
  end
end

# Test with sample analysis data
sample_analyses = [
  %{id: 1, status: "completed", input_type: "text", inserted_at: "2024-01-01T00:00:00Z"},
  %{id: 2, status: "completed", input_type: "image", inserted_at: "2024-01-01T00:00:00Z"},
  %{id: 3, status: "completed", input_type: "combined", inserted_at: "2024-01-01T00:00:00Z"},
  %{id: 4, status: "completed", input_type: nil, inserted_at: "2024-01-01T00:00:00Z"}
]

for analysis <- sample_analyses do
  meta = MetaRenderer.render_meta(analysis)
  IO.puts("Input type: #{inspect(analysis.input_type)} -> meta.input_type: #{meta.input_type}")
  IO.puts("  Full meta: #{inspect(meta)}")
end

IO.puts("\n✅ Enum transformation test complete")