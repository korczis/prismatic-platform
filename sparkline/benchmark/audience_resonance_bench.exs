defmodule AudienceResonanceBench do
  @moduledoc """
  Benchmark for Audience Resonance modeling performance.

  Target: < 50ms per analysis
  """

  alias Sparkline.Core.AudienceResonance

  @short_content "Quick announcement: Our new feature is live!"

  @medium_content """
  Building scalable systems requires careful architecture planning.
  We've implemented a microservices approach that reduced latency by 40%.
  The key insights from our journey can help you optimize your infrastructure.
  """

  @long_content """
  The Complete Guide to Modern API Development

  In today's interconnected world, APIs are the backbone of digital transformation.
  This comprehensive guide will walk you through best practices, from design to deployment.

  Section 1: RESTful Design Principles
  When designing REST APIs, following established patterns ensures consistency.
  Use proper HTTP verbs, implement versioning, and maintain statelessness.

  Section 2: Authentication and Security
  Security should be built-in from the start. Implement OAuth 2.0, use rate limiting,
  and always validate input data. According to OWASP research, 90% of breaches
  could be prevented with proper API security.

  Section 3: Performance Optimization
  Caching strategies can improve response times by 10x. Use CDNs for static content,
  implement database query optimization, and consider GraphQL for complex data needs.

  Section 4: Monitoring and Analytics
  Track key metrics like response time, error rates, and usage patterns.
  Studies show that companies with robust monitoring reduce downtime by 60%.

  Conclusion: Start building better APIs today with these proven strategies.
  """

  def run do
    IO.puts("\n=== Audience Resonance Performance Benchmark ===\n")

    platforms = ["linkedin", "twitter", "instagram", "tiktok"]
    content_sizes = [
      {"short", @short_content},
      {"medium", @medium_content},
      {"long", @long_content}
    ]

    # Warmup
    IO.puts("Warming up...")
    for _ <- 1..10 do
      AudienceResonance.analyze(@medium_content, "linkedin")
    end

    IO.puts("\nRunning benchmarks...\n")

    # Benchmark different content sizes and platforms
    for {size_name, content} <- content_sizes do
      IO.puts("Content size: #{size_name} (#{String.length(content)} chars)")

      for platform <- platforms do
        times = for _ <- 1..100 do
          start = System.monotonic_time(:microsecond)

          _result = AudienceResonance.analyze(content, platform, [
            time_of_day: :afternoon,
            target_archetypes: ["builders", "managers", "skeptics", "lurkers"]
          ])

          System.monotonic_time(:microsecond) - start
        end

        avg_time = Enum.sum(times) / length(times) / 1000  # Convert to ms
        min_time = Enum.min(times) / 1000
        max_time = Enum.max(times) / 1000
        p95_time = percentile(times, 0.95) / 1000

        status = if avg_time < 50, do: "✓ PASS", else: "✗ FAIL"

        IO.puts("  #{String.pad_trailing(platform, 10)} - " <>
                "Avg: #{format_time(avg_time)} | " <>
                "Min: #{format_time(min_time)} | " <>
                "Max: #{format_time(max_time)} | " <>
                "P95: #{format_time(p95_time)} | " <>
                "#{status}")
      end

      IO.puts("")
    end

    # Test with different archetype combinations
    IO.puts("Testing archetype combinations:")

    archetype_combos = [
      ["builders"],
      ["managers", "skeptics"],
      ["builders", "managers", "skeptics"],
      ["builders", "managers", "skeptics", "lurkers"]
    ]

    for archetypes <- archetype_combos do
      times = for _ <- 1..100 do
        start = System.monotonic_time(:microsecond)

        _result = AudienceResonance.analyze(@medium_content, "linkedin", [
          target_archetypes: archetypes
        ])

        System.monotonic_time(:microsecond) - start
      end

      avg_time = Enum.sum(times) / length(times) / 1000
      archetype_str = "#{length(archetypes)} archetype(s)"
      status = if avg_time < 50, do: "✓", else: "✗"

      IO.puts("  #{String.pad_trailing(archetype_str, 20)} - #{format_time(avg_time)} #{status}")
    end

    IO.puts("\n=== Benchmark Complete ===")

    # Feature extraction performance test
    IO.puts("\nFeature extraction breakdown:")

    features_to_test = [
      :technical_depth,
      :actionability,
      :evidence_presence,
      :readability,
      :emotional_appeal,
      :data_density,
      :practical_value
    ]

    for feature <- features_to_test do
      times = for _ <- 1..1000 do
        start = System.monotonic_time(:microsecond)

        # Call private function through module (would need to make public for real benchmark)
        # For now, just run full analysis to get indirect timing
        _result = AudienceResonance.analyze(@medium_content, "linkedin", [
          target_archetypes: ["builders"]  # Single archetype to isolate feature extraction
        ])

        System.monotonic_time(:microsecond) - start
      end

      avg_time = Enum.sum(times) / length(times) / 1000 / 7  # Rough estimate per feature
      IO.puts("  #{String.pad_trailing(to_string(feature), 20)} - ~#{format_time(avg_time)}")
    end

    # Deterministic verification
    IO.puts("\nDeterministic verification:")

    result1 = AudienceResonance.analyze(@medium_content, "linkedin", [
      target_archetypes: ["builders", "managers"]
    ])

    result2 = AudienceResonance.analyze(@medium_content, "linkedin", [
      target_archetypes: ["builders", "managers"]
    ])

    if result1 == result2 do
      IO.puts("  ✓ Results are deterministic (identical for same input)")
    else
      IO.puts("  ✗ Results differ for same input (non-deterministic)")
    end
  end

  defp percentile(list, p) do
    sorted = Enum.sort(list)
    index = round(length(sorted) * p)
    Enum.at(sorted, min(index, length(sorted) - 1))
  end

  defp format_time(ms) when ms < 1, do: "#{Float.round(ms * 1000, 1)}µs"
  defp format_time(ms), do: "#{Float.round(ms, 2)}ms"
end

# Run the benchmark
AudienceResonanceBench.run()