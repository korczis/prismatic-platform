#!/usr/bin/env elixir

# Direct test of canonical function with enum transformation
Mix.Task.run("app.start")

defmodule CanonicalEnumTest do
  def test_canonical_format do
    IO.puts("\n==============================================")
    IO.puts("Step 2: Post-Change Runtime Verification")
    IO.puts("Testing canonical format with enum transformation")
    IO.puts("==============================================\n")

    # Test different input_type values
    test_cases = [
      {"text", 0},
      {"image", 1},
      {"combined", 2},
      {nil, 0}
    ]

    results = Enum.map(test_cases, fn {input_type, expected_enum} ->
      # Create a mock analysis
      analysis = %Sparkline.Analysis.Analysis{
        id: Ecto.UUID.generate(),
        status: "processing",
        input_type: input_type,
        inserted_at: DateTime.utc_now(),
        result_data: %{}
      }

      # Call the canonical function
      response = SparklineWeb.Api.V1.AnalysisJSON.canonical(%{analysis: analysis})

      # Extract the meta.input_type value
      actual_enum = response["meta"]["input_type"]

      # Check if it matches expected
      passed = actual_enum == expected_enum
      status = if passed, do: "✅", else: "❌"

      IO.puts("#{status} input_type: #{inspect(input_type)} -> enum: #{actual_enum} (expected: #{expected_enum})")

      %{
        input_type_original: input_type,
        input_type_enum: actual_enum,
        expected: expected_enum,
        passed: passed
      }
    end)

    # Summary
    passed_count = Enum.count(results, & &1.passed)
    total = length(results)

    IO.puts("\nSummary: #{passed_count}/#{total} tests passed")

    if passed_count == total do
      IO.puts("✅ SUCCESS: All enum transformations working correctly in canonical format!")
    else
      IO.puts("⚠️  WARNING: Some transformations failed")
    end

    results
  end
end

# Run the test
results = CanonicalEnumTest.test_canonical_format()

# Save results
output_dir = Path.join([File.cwd!(), "docs", "reports", "jwt_alignment_evidence", "runtime_samples"])
File.mkdir_p!(output_dir)

output_file = Path.join(output_dir, "step2_canonical_after.json")

json_output = %{
  timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
  test_type: "post_change_verification",
  step: 2,
  description: "Canonical format runtime verification after meta.input_type enum transformation",
  change_applied: "input_type_to_enum helper function in render_meta and build_canonical_skeleton",
  results: results
}

File.write!(output_file, Jason.encode!(json_output, pretty: true))

IO.puts("\nResults saved to: #{output_file}")