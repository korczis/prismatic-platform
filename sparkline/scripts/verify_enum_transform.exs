#!/usr/bin/env elixir

# Simple verification script for enum transformation
# Tests the AnalysisJson module directly

defmodule EnumVerifier do
  def test_transformation do
    # Simulate analysis data
    analyses = [
      %{id: "test-1", input_type: "text", status: "completed"},
      %{id: "test-2", input_type: "image", status: "completed"},
      %{id: "test-3", input_type: "combined", status: "completed"},
      %{id: "test-4", input_type: nil, status: "completed"},
      %{id: "test-5", input_type: "unknown", status: "completed"}
    ]

    IO.puts("\n==============================================")
    IO.puts("Step 2: Post-Change Runtime Verification")
    IO.puts("==============================================\n")

    results = analyses |> Enum.map(fn analysis ->
      # Load the module if not loaded
      Code.ensure_loaded(SparklineWeb.Api.V1.AnalysisJSON)
      Code.ensure_loaded(Sparkline.Analysis.Analysis)

      # Create a fake analysis struct with full module path
      analysis_struct = struct(Sparkline.Analysis.Analysis, analysis)

      # Call the JSON renderer
      try do
        json = SparklineWeb.Api.V1.AnalysisJSON.show(%{analysis: analysis_struct})

        input_type_value = json.meta.input_type
        expected = case analysis.input_type do
          "text" -> 0
          "image" -> 1
          "combined" -> 2
          nil -> 0
          _ -> 0
        end

        passed = input_type_value == expected
        status = if passed, do: "✅", else: "❌"

        IO.puts("#{status} input_type: #{inspect(analysis.input_type)} -> enum: #{input_type_value} (expected: #{expected})")

        %{
          id: analysis.id,
          input_type_original: analysis.input_type,
          input_type_enum: input_type_value,
          expected: expected,
          passed: passed
        }
      rescue
        e ->
          IO.puts("❌ Error processing #{analysis.id}: #{inspect(e)}")
          %{
            id: analysis.id,
            input_type_original: analysis.input_type,
            error: inspect(e)
          }
      end
    end)

    # Count successes
    passed = Enum.count(results, & Map.get(&1, :passed, false))
    total = length(results)

    IO.puts("\nSummary: #{passed}/#{total} tests passed")

    if passed == total do
      IO.puts("✅ SUCCESS: All enum transformations working correctly!")
    else
      IO.puts("⚠️  WARNING: Some transformations failed")
    end

    results
  end
end

# Run in application context
Mix.Task.run("app.start")

# Execute the test
results = EnumVerifier.test_transformation()

# Save results to file
output_dir = Path.join([File.cwd!(), "docs", "reports", "jwt_alignment_evidence", "runtime_samples"])
File.mkdir_p!(output_dir)

output_file = Path.join(output_dir, "step2_after.json")

json_output = %{
  timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
  test_type: "post_change_verification",
  step: 2,
  description: "Runtime verification after meta.input_type enum transformation",
  change_applied: "input_type_to_enum helper function",
  results: results
}

File.write!(output_file, Jason.encode!(json_output, pretty: true))

IO.puts("\nResults saved to: #{output_file}")