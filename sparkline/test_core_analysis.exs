#!/usr/bin/env elixir

# Test script for Sparkline CORE analysis
# Run with: elixir test_core_analysis.exs

alias Sparkline.Analysis.{Analysis, Analyzer}

IO.puts("🔱 DELTA SQUAD - Testing Sparkline CORE Analysis\n")
IO.puts("=" |> String.duplicate(60))

# Test scenarios
scenarios = [
  %{
    name: "Short Content",
    content: "Great meeting! 🚀",
    platform: "x"
  },
  %{
    name: "Professional LinkedIn Post",
    content: """
    Excited to announce our latest product launch! After months of hard work and collaboration,
    we're bringing revolutionary AI-powered analytics to the market.

    Key features:
    • Real-time insights
    • Predictive modeling
    • Intuitive dashboard

    Join us on this journey! #Innovation #AI #Analytics #StartupLife
    """,
    platform: "linkedin"
  },
  %{
    name: "Hashtag Heavy Instagram",
    content:
      "Amazing sunset today! #sunset #nature #photography #beautiful #instagood #photooftheday #love #naturephotography",
    platform: "instagram"
  }
]

# Run each scenario
Enum.each(scenarios, fn scenario ->
  IO.puts("\n📊 Testing: #{scenario.name}")
  IO.puts("-" |> String.duplicate(40))

  analysis = %Analysis{
    input_content: scenario.content,
    input_type: "text",
    analysis_type: "core",
    input_metadata: %{
      "platform" => scenario.platform,
      "current_hour" => 14
    }
  }

  start_time = System.monotonic_time(:millisecond)

  case Analyzer.analyze_core(analysis) do
    {:ok, result} ->
      elapsed = System.monotonic_time(:millisecond) - start_time

      IO.puts("✅ Success in #{elapsed}ms")
      IO.puts("📈 Engagement Score: #{inspect(Map.get(result, :engagement_score, "N/A"))}")

      IO.puts(
        "🎯 Confidence: #{inspect(get_in(result, [:epistemic_metadata, :model_confidence]) || "N/A")}"
      )

      IO.puts("⚠️  Uncertainty: #{length(Map.get(result, :weak_signals, []))} weak signals")

      IO.puts(
        "🚀 Viral Probability: #{inspect(get_in(result, [:distribution_simulation, :viral_probability]) || "N/A")}"
      )

      # Check determinism
      if Map.has_key?(result, :deterministic_seed) do
        IO.puts("🔒 Deterministic Seed: #{result.deterministic_seed}")
      end

    {:error, reason} ->
      IO.puts("❌ Failed: #{inspect(reason)}")
  end
end)

IO.puts(("\n" <> "=") |> String.duplicate(60))
IO.puts("✨ CORE Analysis Testing Complete!")
