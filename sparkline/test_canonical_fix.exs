#!/usr/bin/env elixir

# Test script to verify canonical structure fix
# Run with: mix run test_canonical_fix.exs

Mix.install([
  {:sparkline, path: "."}
])

Application.ensure_all_started(:sparkline)

alias Sparkline.Analysis.Analyzer

IO.puts("🔍 Testing canonical structure fix...")

# Create a test analysis struct
test_analysis =
  struct(Sparkline.Analysis.Analysis, %{
    id: Ecto.UUID.generate(),
    workspace_id: "test-workspace",
    input_content: "This is a test post about AI and machine learning! 🚀 #tech #innovation",
    input_type: "text",
    input_metadata: %{
      "platform" => "x",
      "timing" => "now"
    },
    analysis_type: "core",
    status: "pending"
  })

IO.puts("\n📋 Input Analysis:")
IO.inspect(test_analysis.input_content, label: "Content")
IO.inspect(test_analysis.analysis_type, label: "Type")

# Run the analyzer (which now uses ResponseFormatter)
IO.puts("\n⚙️ Running Analyzer.analyze_core/1...")

case Analyzer.analyze_core(test_analysis) do
  {:ok, result} ->
    IO.puts("✅ Analysis successful!")

    # Check for canonical fields
    IO.puts("\n🔎 Checking canonical fields in result:")

    canonical_fields = [
      "explanations",
      "counterfactuals",
      "counterfactuals_all",
      "debug_available",
      "meta",
      "analysis",
      "interpretation"
    ]

    for field <- canonical_fields do
      if Map.has_key?(result, field) do
        IO.puts("  ✅ #{field}: present")

        # Show structure for key fields
        case field do
          "explanations" ->
            if is_map(result["explanations"]) do
              IO.puts("     → has keys: #{inspect(Map.keys(result["explanations"]))}")
            end

          "meta" ->
            if is_map(result["meta"]) do
              IO.puts(
                "     → has counterfactuals_total: #{result["meta"]["counterfactuals_total"] || "missing"}"
              )
            end

          _ ->
            nil
        end
      else
        IO.puts("  ❌ #{field}: MISSING!")
      end
    end

    # Check that we're not fabricating in the view
    IO.puts("\n📊 Sample of actual result structure:")

    IO.inspect(Map.take(result, ["explanations", "debug_available"]),
      label: "Critical canonical fields",
      limit: 5
    )

  {:error, reason} ->
    IO.puts("❌ Analysis failed: #{inspect(reason)}")
end

IO.puts("\n✨ Test complete!")
