#!/usr/bin/env elixir

# BRAVO SQUAD: Runtime Decision Gates Test
# This script tests the actual runtime behavior to identify why gates show as unavailable

# Start the application
{:ok, _} = Application.ensure_all_started(:sparkline)

IO.puts("\n🔍 BRAVO SQUAD RUNTIME TEST - Decision Gates Investigation\n")
IO.puts("=" <> String.duplicate("=", 60))

# Test input
input = %{
  content: "Testing decision gates runtime behavior",
  platform: "twitter",
  input_metadata: %{
    "follower_count" => 5000
  }
}

IO.puts("\n📝 Test Input:")
IO.inspect(input, limit: :infinity)

IO.puts("\n🚀 Executing CoreEngine.analyze/3...")
IO.puts("=" <> String.duplicate("=", 60))

# Run the analysis
result =
  Sparkline.Analysis.CoreEngine.analyze(
    input[:content],
    input[:platform],
    input[:input_metadata]
  )

IO.puts("\n" <> String.duplicate("=", 60))
IO.puts("📊 Analysis Complete - Checking Results:")
IO.puts("=" <> String.duplicate("=", 60))

# Check what we got
IO.puts("\n🔑 Top-level keys in result:")
IO.inspect(Map.keys(result), limit: :infinity)

IO.puts("\n🎯 platform_decision_gates:")
IO.inspect(result[:platform_decision_gates], limit: :infinity)

IO.puts("\n🏛️ platform_gates (legacy):")
IO.inspect(result[:platform_gates], limit: :infinity)

# Now build the response
IO.puts("\n" <> String.duplicate("=", 60))
IO.puts("🏗️ Building Platform Intelligence Response...")
IO.puts("=" <> String.duplicate("=", 60))

platform_intelligence =
  Sparkline.PlatformIntelligence.Builder.build(
    result,
    %{"platform" => "twitter"}
  )

IO.puts("\n" <> String.duplicate("=", 60))
IO.puts("✅ Final Platform Intelligence Response:")
IO.puts("=" <> String.duplicate("=", 60))

IO.puts("\n🚦 decision_gates_available:")
IO.inspect(platform_intelligence["decision_gates_available"])

IO.puts("\n🎮 platform_gates_mode:")
IO.inspect(platform_intelligence["platform_gates_mode"])

IO.puts("\n📋 decision_gates_summary:")
IO.inspect(platform_intelligence["decision_gates_summary"], limit: :infinity)

IO.puts("\n🎯 decision_gates:")
IO.inspect(platform_intelligence["decision_gates"], limit: :infinity)

IO.puts("\n" <> String.duplicate("=", 60))
IO.puts("🏁 TEST COMPLETE")
IO.puts("=" <> String.duplicate("=", 60))
