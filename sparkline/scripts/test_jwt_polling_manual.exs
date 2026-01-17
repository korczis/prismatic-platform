#!/usr/bin/env elixir

# Manual test script to capture JWT polling endpoint response
# Run with: MIX_ENV=test mix run scripts/test_jwt_polling_manual.exs

Mix.Task.run("app.start")

require Logger

alias Sparkline.Repo
import Ecto.Query

# For test environment, we'll query existing data instead of creating new
# Get a recent analysis from the database
recent_analyses = from(a in "analyses",
  where: not is_nil(a.input_type),
  order_by: [desc: a.inserted_at],
  limit: 10,
  select: %{
    id: a.id,
    workspace_id: a.workspace_id,
    text: a.text,
    status: a.status,
    input_type: a.input_type,
    result: a.result,
    processing_time_ms: a.processing_time_ms,
    api_version: a.api_version,
    inserted_at: a.inserted_at,
    updated_at: a.updated_at,
    completed_at: a.completed_at,
    request_id: a.request_id
  })
|> Repo.all()

# If no analyses exist, create some mock data
analyses = if recent_analyses == [] do
  IO.puts("No existing analyses found, creating mock data...")
  [
    %{id: Ecto.UUID.generate(), input_type: "text", status: "completed"},
    %{id: Ecto.UUID.generate(), input_type: "image", status: "completed"},
    %{id: Ecto.UUID.generate(), input_type: "combined", status: "completed"}
  ]
else
  IO.puts("Found #{length(recent_analyses)} existing analyses")
  recent_analyses
end

# Ensure we have analyses with all input types
test_input_types = ["text", "image", "combined"]
analyses = test_input_types
|> Enum.map(fn input_type ->
  # Find an analysis with this input type or create mock
  existing = Enum.find(analyses, fn a -> a.input_type == input_type end)
  if existing do
    existing
  else
    %{
      id: Ecto.UUID.generate(),
      input_type: input_type,
      status: "completed",
      result: %{"canonical" => %{"viral_score" => 50, "safety_score" => 85}},
      processing_time_ms: 100,
      api_version: "v1",
      inserted_at: DateTime.utc_now(),
      completed_at: DateTime.utc_now()
    }
  end
end)

# Mock controller to render JSON response
defmodule TestJSONRenderer do
  def render(analysis) do
    # Convert to struct-like map for AnalysisJson
    analysis_struct = Map.merge(%{
      __struct__: Sparkline.Analysis,
      workspace: nil,
      __meta__: nil
    }, analysis)

    # Call the actual AnalysisJson.show function
    SparklineWeb.Api.V1.AnalysisJson.show(%{analysis: analysis_struct})
  end
end

# Test each analysis
IO.puts("\nStep 2 - Post-Change Runtime Verification")
IO.puts("==========================================")
IO.puts("Testing meta.input_type enum transformation\n")

results = analyses
|> Enum.map(fn analysis ->
  json_response = TestJSONRenderer.render(analysis)

  IO.puts("Analysis ID: #{analysis.id}")
  IO.puts("  Original input_type: #{inspect(analysis.input_type)}")
  IO.puts("  JSON meta.input_type: #{inspect(json_response.meta.input_type)}")
  IO.puts("  Expected enum value: #{case analysis.input_type do
    "text" -> 0
    "image" -> 1
    "combined" -> 2
    _ -> 0
  end}")

  # Verify the transformation
  expected_enum = case analysis.input_type do
    "text" -> 0
    "image" -> 1
    "combined" -> 2
    _ -> 0
  end

  is_correct = json_response.meta.input_type == expected_enum
  status = if is_correct, do: "✅ PASS", else: "❌ FAIL"

  IO.puts("  Result: #{status}\n")

  # Return full JSON for saving
  %{
    analysis_id: analysis.id,
    input_type_original: analysis.input_type,
    input_type_enum: json_response.meta.input_type,
    expected_enum: expected_enum,
    passed: is_correct,
    full_response: json_response
  }
end)

# Save results to file
output_dir = Path.join([File.cwd!(), "docs", "reports", "jwt_alignment_evidence", "runtime_samples"])
File.mkdir_p!(output_dir)

output_file = Path.join(output_dir, "step2_after.json")

json_output = %{
  timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
  test_type: "post_change_verification",
  description: "Runtime samples after meta.input_type enum transformation",
  results: results
}

File.write!(output_file, Jason.encode!(json_output, pretty: true))

IO.puts("\nResults saved to: #{output_file}")
IO.puts("\nSummary:")
IO.puts("--------")

pass_count = Enum.count(results, & &1.passed)
total_count = length(results)

IO.puts("  Passed: #{pass_count}/#{total_count}")

if pass_count == total_count do
  IO.puts("\n✅ All tests passed! The enum transformation is working correctly.")
else
  IO.puts("\n⚠️  Some tests failed. Check the output file for details.")
end