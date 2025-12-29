#!/usr/bin/env elixir

# Run with: elixir examples/audience_resonance_demo.exs

defmodule AudienceResonanceDemo do
  @moduledoc """
  Demonstration of Audience Resonance modeling with abstract behavioral archetypes.

  Shows how different content types resonate with different audience segments
  based on cognitive and behavioral patterns.
  """

  alias Sparkline.Core.AudienceResonance

  def run do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts(" AUDIENCE RESONANCE MODELING DEMONSTRATION")
    IO.puts(" Abstract Behavioral Archetypes")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Demo different content types
    demo_technical_content()
    demo_actionable_content()
    demo_roi_content()
    demo_evidence_content()
    demo_casual_content()

    # Demo platform differences
    demo_platform_comparison()

    # Demo time of day effects
    demo_time_effects()

    # Demo archetype targeting
    demo_archetype_targeting()

    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts(" DEMONSTRATION COMPLETE")
    IO.puts(String.duplicate("=", 80) <> "\n")
  end

  defp demo_technical_content do
    IO.puts("\n>>> TECHNICAL CONTENT ANALYSIS")
    IO.puts(String.duplicate("-", 40))

    content = """
    Implementing a distributed cache using consistent hashing provides O(1) lookup
    with minimal redistribution on node changes. Our benchmarks show 99.99% uptime
    with sub-millisecond latency at scale. The algorithm handles 1M requests/second.
    """

    result = AudienceResonance.analyze(content, "linkedin")

    display_results(result, content)
  end

  defp demo_actionable_content do
    IO.puts("\n>>> ACTIONABLE HOW-TO CONTENT ANALYSIS")
    IO.puts(String.duplicate("-", 40))

    content = """
    5 Steps to Optimize Your Database Performance:
    Step 1: Analyze slow queries with EXPLAIN
    Step 2: Add appropriate indexes
    Step 3: Implement connection pooling
    Step 4: Use caching for frequent reads
    Step 5: Consider read replicas for scale

    Follow these steps to achieve 10x performance gains.
    """

    result = AudienceResonance.analyze(content, "linkedin")

    display_results(result, content)
  end

  defp demo_roi_content do
    IO.puts("\n>>> ROI/BUSINESS CONTENT ANALYSIS")
    IO.puts(String.duplicate("-", 40))

    content = """
    Our automation initiative delivered 320% ROI in Q1. By reducing manual processes
    by 75%, we saved $2.3M annually while improving accuracy to 99.8%.
    Key efficiency gains came from intelligent workflow optimization.
    """

    result = AudienceResonance.analyze(content, "linkedin")

    display_results(result, content)
  end

  defp demo_evidence_content do
    IO.puts("\n>>> EVIDENCE-BASED CONTENT ANALYSIS")
    IO.puts(String.duplicate("-", 40))

    content = """
    According to MIT research, companies using AI see 37% productivity gains.
    A Stanford study of 5,000 enterprises found that 82% plan AI adoption by 2025.
    Meta-analysis of 50 studies shows early adopters gain 3x competitive advantage.
    The data clearly demonstrates measurable business impact.
    """

    result = AudienceResonance.analyze(content, "twitter")

    display_results(result, content)
  end

  defp demo_casual_content do
    IO.puts("\n>>> CASUAL/SOCIAL CONTENT ANALYSIS")
    IO.puts(String.duplicate("-", 40))

    content = """
    Just discovered this amazing productivity hack! 🚀
    You won't believe how simple it is. Changed my entire workflow in minutes.
    """

    result = AudienceResonance.analyze(content, "instagram")

    display_results(result, content)
  end

  defp demo_platform_comparison do
    IO.puts("\n>>> PLATFORM COMPARISON")
    IO.puts(String.duplicate("-", 40))

    content = """
    Breaking: Our new AI feature reduces customer support time by 60%.
    Early results show improved satisfaction scores and cost savings.
    """

    platforms = ["linkedin", "twitter", "instagram", "tiktok"]

    IO.puts("Content preview: #{String.slice(content, 0..60)}...")
    IO.puts("")

    for platform <- platforms do
      result = AudienceResonance.analyze(content, platform)

      IO.puts("#{String.pad_trailing(String.upcase(platform), 10)} - " <>
              "Resonance: #{format_score(result.overall_resonance_score)} | " <>
              "Primary: #{result.primary_archetype} (#{format_score(result.archetype_scores[result.primary_archetype])})")
    end
  end

  defp demo_time_effects do
    IO.puts("\n>>> TIME OF DAY EFFECTS")
    IO.puts(String.duplicate("-", 40))

    content = "Quick tip: Use keyboard shortcuts to save 30 minutes daily."

    times = [:morning, :afternoon, :evening, :night]

    IO.puts("Testing manager engagement on LinkedIn across day:")
    IO.puts("")

    for time <- times do
      result = AudienceResonance.analyze(content, "linkedin", time_of_day: time)

      manager_engagement = result.engagement_predictions["managers"].overall

      IO.puts("#{String.pad_trailing(to_string(time), 10)} - " <>
              "Manager engagement: #{format_score(manager_engagement)}")
    end
  end

  defp demo_archetype_targeting do
    IO.puts("\n>>> TARGETED ARCHETYPE ANALYSIS")
    IO.puts(String.duplicate("-", 40))

    content = """
    Build your first mobile app this weekend! Complete tutorial with code examples.
    """

    IO.puts("Content: #{content}")
    IO.puts("\nAnalyzing specific archetype combinations:")

    combos = [
      {["builders"], "Builders only"},
      {["managers", "skeptics"], "Decision makers"},
      {["lurkers"], "Passive audience"},
      {["builders", "managers", "skeptics", "lurkers"], "Full spectrum"}
    ]

    for {archetypes, label} <- combos do
      result = AudienceResonance.analyze(content, "linkedin",
        target_archetypes: archetypes
      )

      IO.puts("\n#{label}:")
      IO.puts("  Overall resonance: #{format_score(result.overall_resonance_score)}")

      for archetype <- archetypes do
        score = Map.get(result.archetype_scores, archetype, 0.0)
        IO.puts("  - #{String.pad_trailing(archetype, 10)}: #{format_score(score)}")
      end
    end
  end

  defp display_results(result, content) do
    IO.puts("\nContent preview: #{String.slice(content, 0..100)}...")

    IO.puts("\nPRIMARY ARCHETYPE: #{String.upcase(result.primary_archetype)}")
    IO.puts("OVERALL RESONANCE: #{format_score(result.overall_resonance_score)}")

    IO.puts("\nArchetype Scores:")
    result.archetype_scores
    |> Enum.sort_by(fn {_, score} -> -score end)
    |> Enum.each(fn {archetype, score} ->
      bar = generate_bar(score, 20)
      IO.puts("  #{String.pad_trailing(archetype, 10)} #{bar} #{format_score(score)}")
    end)

    IO.puts("\nEngagement Predictions (#{result.primary_archetype}):")
    predictions = result.engagement_predictions[result.primary_archetype]
    IO.puts("  Overall:  #{format_score(predictions.overall)}")
    IO.puts("  Comments: #{format_score(predictions.comments)}")
    IO.puts("  Shares:   #{format_score(predictions.shares)}")
    IO.puts("  Saves:    #{format_score(predictions.saves)}")

    IO.puts("\nResonance Factors:")
    result.resonance_factors
    |> Enum.with_index(1)
    |> Enum.each(fn {factor, i} ->
      IO.puts("  #{i}. #{factor}")
    end)

    if length(result.cultural_signals) > 0 do
      IO.puts("\nCultural Signals:")
      result.cultural_signals
      |> Enum.each(fn signal ->
        IO.puts("  • #{signal}")
      end)
    end

    IO.puts("\nGenerational Alignment:")
    result.generational_alignment
    |> Enum.sort_by(fn {_, score} -> -score end)
    |> Enum.each(fn {generation, score} ->
      bar = generate_bar(score, 15)
      IO.puts("  #{String.pad_trailing(generation, 12)} #{bar} #{format_score(score)}")
    end)

    IO.puts("\nContent Classification:")
    IO.puts("  Type: #{result.content_classification.type}")
    IO.puts("  Platform Fit: #{format_score(result.content_classification.platform_fit)}")

    features = result.content_classification.features
    IO.puts("\nKey Features:")
    IO.puts("  Technical Depth: #{format_score(features.technical_depth)}")
    IO.puts("  Actionability:   #{format_score(features.actionability)}")
    IO.puts("  Evidence:        #{format_score(features.evidence_presence)}")
    IO.puts("  Readability:     #{format_score(features.readability)}")

    if length(result.recommendations) > 0 do
      IO.puts("\nRecommendations:")
      result.recommendations
      |> Enum.with_index(1)
      |> Enum.each(fn {rec, i} ->
        IO.puts("  #{i}. #{rec}")
      end)
    end

    IO.puts("\nProcessing Time: #{result.metadata.processing_time_ms}ms")
  end

  defp generate_bar(value, max_width) do
    filled = round(value * max_width)
    empty = max_width - filled

    "[" <> String.duplicate("█", filled) <> String.duplicate("░", empty) <> "]"
  end

  defp format_score(score) when is_float(score) do
    formatted = Float.round(score, 3) |> Float.to_string()

    # Color coding for terminal
    cond do
      score >= 0.7 -> "\e[32m#{formatted}\e[0m"  # Green for high
      score >= 0.4 -> "\e[33m#{formatted}\e[0m"  # Yellow for medium
      true -> "\e[31m#{formatted}\e[0m"          # Red for low
    end
  end

  defp format_score(score), do: to_string(score)
end

# Ensure the module is compiled and run
Code.compile_file("lib/sparkline/core/audience_resonance.ex")
AudienceResonanceDemo.run()