#!/usr/bin/env elixir

# Benchmark for Counterfactual Engine
# Run with: mix run benchmark/counterfactual_bench.exs

Mix.install([
  {:benchee, "~> 1.0"},
  {:sparkline, path: "."}
])

alias Sparkline.Core.{CounterfactualEngine, DistributionSimulator}

# Prepare test data
base_distribution = DistributionSimulator.simulate(
  0.75,
  "instagram",
  42,
  iterations: 1000
)

content_features_simple = %{
  content: "Check out our new product!",
  word_count: 5,
  sentences: 1,
  hashtags: [],
  mentions: [],
  urls: [],
  emojis: []
}

content_features_complex = %{
  content: "🚀 5 Amazing Ways to Transform Your Business Today! #success #growth #entrepreneur",
  word_count: 10,
  sentences: 1,
  hashtags: ["#success", "#growth", "#entrepreneur"],
  mentions: ["@business"],
  urls: ["https://example.com"],
  emojis: ["🚀", "💡", "📈"]
}

content_features_optimized = %{
  content: "Want to 10x your engagement? Here's exactly how we did it (with proof)",
  word_count: 13,
  sentences: 2,
  hashtags: ["#marketing", "#growth"],
  mentions: [],
  urls: [],
  emojis: []
}

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("⚡ COUNTERFACTUAL ENGINE PERFORMANCE BENCHMARK")
IO.puts(String.duplicate("=", 80))
IO.puts("\nTarget: < 150ms per analysis")
IO.puts("Testing with different content complexities and platforms\n")

Benchee.run(
  %{
    "Simple content - Instagram" => fn ->
      CounterfactualEngine.analyze(
        base_distribution,
        content_features_simple,
        "instagram",
        9
      )
    end,
    "Complex content - Instagram" => fn ->
      CounterfactualEngine.analyze(
        base_distribution,
        content_features_complex,
        "instagram",
        14
      )
    end,
    "Optimized content - LinkedIn" => fn ->
      CounterfactualEngine.analyze(
        base_distribution,
        content_features_optimized,
        "linkedin",
        7
      )
    end,
    "Simple content - TikTok" => fn ->
      CounterfactualEngine.analyze(
        base_distribution,
        content_features_simple,
        "tiktok",
        10
      )
    end,
    "Peak time posting (fewer scenarios)" => fn ->
      CounterfactualEngine.analyze(
        base_distribution,
        content_features_complex,
        "instagram",
        11  # Peak hour - no timing optimization
      )
    end
  },
  time: 5,
  warmup: 2,
  memory_time: 2,
  formatters: [
    Benchee.Formatters.Console
  ],
  unit_scaling: [
    best: :millisecond,
    worst: :millisecond
  ]
)

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("📊 PERFORMANCE ANALYSIS")
IO.puts(String.duplicate("=", 80))

# Run sample analyses to check performance budget
test_cases = [
  {"Instagram off-peak", "instagram", 3},
  {"LinkedIn peak", "linkedin", 7},
  {"TikTok evening", "tiktok", 19},
  {"X/Twitter morning", "x", 9},
  {"Threads afternoon", "threads", 15}
]

results = Enum.map(test_cases, fn {name, platform, hour} ->
  start = System.monotonic_time(:millisecond)

  CounterfactualEngine.analyze(
    base_distribution,
    content_features_simple,
    platform,
    hour
  )

  elapsed = System.monotonic_time(:millisecond) - start
  {name, elapsed}
end)

IO.puts("\nIndividual test runs:")
Enum.each(results, fn {name, time} ->
  status = if time < 150, do: "✅", else: "❌"
  IO.puts("  #{String.pad_trailing(name, 20)} #{String.pad_leading(to_string(time), 4)}ms #{status}")
end)

# Calculate statistics
times = Enum.map(results, fn {_, time} -> time end)
avg = Enum.sum(times) / length(times)
max_time = Enum.max(times)
min_time = Enum.min(times)
under_budget = Enum.count(times, & &1 < 150)

IO.puts("\n📈 Summary Statistics:")
IO.puts("  Average time: #{Float.round(avg, 1)}ms")
IO.puts("  Min time: #{min_time}ms")
IO.puts("  Max time: #{max_time}ms")
IO.puts("  Under 150ms: #{under_budget}/#{length(times)} (#{Float.round(under_budget / length(times) * 100, 0)}%)")

if avg < 150 do
  IO.puts("\n✅ PERFORMANCE TARGET MET: Average #{Float.round(avg, 1)}ms < 150ms target")
else
  IO.puts("\n❌ PERFORMANCE NEEDS OPTIMIZATION: Average #{Float.round(avg, 1)}ms > 150ms target")
end

IO.puts(String.duplicate("=", 80))
IO.puts("\n💡 Key Insights:")
IO.puts("• Counterfactual analysis focuses on TOP 2 scenarios for speed")
IO.puts("• Deterministic calculations ensure consistent performance")
IO.puts("• Peak time detection reduces scenarios when not needed")
IO.puts("• Research-backed multipliers eliminate complex calculations")
IO.puts("• Pure functions enable caching and optimization")
IO.puts(String.duplicate("=", 80) <> "\n")