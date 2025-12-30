# Enhanced Counterfactual Analysis Demo
# Shows all 9 counterfactual types with real-world scenarios

Mix.install([
  {:sparkline, path: "./"}
])

alias Sparkline.Core.{CounterfactualEngine, DistributionSimulator, OrchestrationEngine}

defmodule CounterfactualDemo do
  @moduledoc """
  Demo showcasing all 9 counterfactual analysis types:
  1. Headline optimization (questions, numbers, power words)
  2. Timing changes (peak hours, optimal days)
  3. Platform targeting (cross-platform optimization)
  4. Hashtag strategies (trending, niche, optimal count)
  5. Format transformations (video, carousel, infographics)
  6. Tone adjustments (professional, casual, humorous)
  7. CTA improvements (clear actions, urgency, benefits)
  8. Content structure (bullets, lists, paragraphs, visual breaks)
  9. Audience targeting (Gen Z, Millennials, Professionals)
  """

  def run_all_demos do
    IO.puts("\n🎯 SPARKLINE COUNTERFACTUAL ENGINE - PRODUCT-GRADE WHAT-IF ANALYSIS\n")
    IO.puts("=" <> String.duplicate("=", 78))

    # Demo 1: Poor performing post that needs help
    demo_poor_post()

    # Demo 2: Average post with optimization opportunities
    demo_average_post()

    # Demo 3: Good post that can still improve
    demo_good_post()

    # Demo 4: Platform-specific optimizations
    demo_platform_comparison()

    IO.puts("\n✅ All demos complete! Ready for production use.\n")
  end

  defp demo_poor_post do
    IO.puts("\n📉 SCENARIO 1: Poor Performing Post (Needs Major Help)")
    IO.puts("-" <> String.duplicate("-", 78))

    # Simulate a poor post
    base_distribution = %{
      engagement_distribution: %{
        p10: 10,
        p25: 25,
        p50: 50,
        p75: 100,
        p90: 150
      },
      viral_probability: 0.02,
      peak_performance_window: %{
        start_hour: 17,
        end_hour: 19,
        expected_engagement: 75,
        percentage_of_daily: 25.0
      }
    }

    content_features = %{
      content: "New blog post is live",
      word_count: 5,
      sentences: 1,
      hashtags: [],
      mentions: [],
      urls: ["https://example.com"],
      emojis: [],
      has_images: false,
      has_video: false
    }

    result = CounterfactualEngine.analyze(
      base_distribution,
      content_features,
      "instagram",
      14  # Posted at 2pm (non-peak)
    )

    print_analysis(result, "Poor Post Analysis")
  end

  defp demo_average_post do
    IO.puts("\n📊 SCENARIO 2: Average Post (Multiple Optimization Paths)")
    IO.puts("-" <> String.duplicate("-", 78))

    base_distribution = %{
      engagement_distribution: %{
        p10: 100,
        p25: 250,
        p50: 500,
        p75: 750,
        p90: 1000
      },
      viral_probability: 0.15,
      peak_performance_window: %{
        start_hour: 17,
        end_hour: 19,
        expected_engagement: 600,
        percentage_of_daily: 35.0
      }
    }

    content_features = %{
      content: """
      Excited to share our latest product update with you all!

      We've been working hard on this for months and think you'll love the new features.

      Check it out and let us know what you think.
      """,
      word_count: 32,
      sentences: 3,
      hashtags: ["#product", "#update"],
      mentions: [],
      urls: ["https://product.example.com"],
      emojis: [],
      has_images: true,
      image_count: 1,
      has_video: false
    }

    result = CounterfactualEngine.analyze(
      base_distribution,
      content_features,
      "linkedin",
      9  # Posted at 9am
    )

    print_analysis(result, "Average Post Analysis")
  end

  defp demo_good_post do
    IO.puts("\n🚀 SCENARIO 3: Good Post (Fine-Tuning for Excellence)")
    IO.puts("-" <> String.duplicate("-", 78))

    base_distribution = %{
      engagement_distribution: %{
        p10: 500,
        p25: 1000,
        p50: 2000,
        p75: 3000,
        p90: 5000
      },
      viral_probability: 0.35,
      peak_performance_window: %{
        start_hour: 17,
        end_hour: 19,
        expected_engagement: 2500,
        percentage_of_daily: 40.0
      }
    }

    content_features = %{
      content: """
      🚀 5 Game-Changing Marketing Strategies That Doubled Our Revenue in 2024

      After testing dozens of approaches, here are the winners:

      1. Personalized video content increased conversions by 47%
      2. AI-powered customer segmentation improved targeting by 62%
      3. Interactive polls boosted engagement by 89%
      4. User-generated content campaigns cut CAC by 34%
      5. Micro-influencer partnerships delivered 5.2x ROI

      Which strategy are you most excited to try? Comment below! 👇

      #MarketingStrategy #GrowthHacking #DigitalMarketing #MarketingTips #2024Trends
      """,
      word_count: 75,
      sentences: 8,
      hashtags: ["#MarketingStrategy", "#GrowthHacking", "#DigitalMarketing", "#MarketingTips", "#2024Trends"],
      mentions: [],
      urls: [],
      emojis: ["🚀", "👇"],
      has_images: true,
      image_count: 3,
      has_video: false
    }

    result = CounterfactualEngine.analyze(
      base_distribution,
      content_features,
      "linkedin",
      17  # Posted at peak time
    )

    print_analysis(result, "Good Post Analysis")
  end

  defp demo_platform_comparison do
    IO.puts("\n🌐 SCENARIO 4: Cross-Platform Optimization Comparison")
    IO.puts("-" <> String.duplicate("-", 78))

    base_distribution = %{
      engagement_distribution: %{
        p10: 200,
        p25: 400,
        p50: 800,
        p75: 1200,
        p90: 2000
      },
      viral_probability: 0.20,
      peak_performance_window: %{
        start_hour: 17,
        end_hour: 19,
        expected_engagement: 1000,
        percentage_of_daily: 35.0
      }
    }

    content_features = %{
      content: """
      The future of AI is here! 🤖

      Our new AI assistant can help you:
      - Write better content
      - Analyze data faster
      - Automate repetitive tasks

      Ready to transform your workflow?
      """,
      word_count: 28,
      sentences: 4,
      hashtags: ["#AI", "#Innovation"],
      mentions: [],
      urls: ["https://ai.example.com"],
      emojis: ["🤖"],
      has_images: false,
      has_video: false
    }

    platforms = ["instagram", "linkedin", "x", "tiktok", "threads"]

    IO.puts("\nAnalyzing same content across 5 platforms:\n")

    Enum.each(platforms, fn platform ->
      result = CounterfactualEngine.analyze(
        base_distribution,
        content_features,
        platform,
        12  # Noon posting
      )

      IO.puts("#{String.upcase(platform)} Recommendations:")
      IO.puts("  Top opportunity: #{format_top_recommendation(result)}")
      IO.puts("  Potential improvement: +#{result.total_potential_improvement}%")
      IO.puts("  Confidence: #{Float.round(result.confidence_level * 100, 0)}%")
      IO.puts("")
    end)
  end

  defp print_analysis(result, title) do
    IO.puts("\n#{title}")
    IO.puts("Processing time: #{result.processing_time_ms}ms (target: <200ms)")

    IO.puts("\n📊 Base Performance:")
    base = result.base_scenario
    IO.puts("  Current P50 engagement: #{base.distribution.p50}")
    IO.puts("  Viral probability: #{Float.round((base.viral_probability || 0) * 100, 1)}%")

    IO.puts("\n💡 Top #{length(result.counterfactuals)} Optimization Opportunities:")

    Enum.each(result.counterfactuals, fn cf ->
      IO.puts("\n  #{cf.change}:")
      IO.puts("    ✨ #{cf.explanation}")
      IO.puts("    📈 Expected improvement: +#{Float.round(cf.delta * 100, 0)}%")
      IO.puts("    🎯 Confidence: #{Float.round(cf.confidence * 100, 0)}%")

      if cf.implementation[:before] && cf.implementation[:after] do
        IO.puts("    Before: #{cf.implementation[:before]}")
        IO.puts("    After: #{cf.implementation[:after]}")
      end

      if cf.implementation[:example] do
        IO.puts("    Example: #{String.slice(cf.implementation[:example], 0, 100)}...")
      end

      IO.puts("    Effort: #{cf.implementation[:effort]} | Cost: #{cf.implementation[:cost]}")
    end)

    if result.combined_impact do
      IO.puts("\n🎯 Combined Impact (if all implemented):")
      combined = result.combined_impact
      IO.puts("  Total improvement: +#{combined.expected_improvement_pct}%")
      IO.puts("  New P50 engagement: #{combined.new_distribution.p50}")
      IO.puts("  Implementation time: #{combined.implementation_time_hours} hours")
      IO.puts("  Combined confidence: #{Float.round(combined.combined_confidence * 100, 0)}%")
    end

    IO.puts("\n📋 Implementation Roadmap:")
    Enum.each(result.implementation_roadmap, fn step ->
      IO.puts("  Step #{step.step}: #{step.action} (#{step.impact}, #{step.effort} effort)")
    end)

    IO.puts("\n" <> String.duplicate("-", 80))
  end

  defp format_top_recommendation(result) do
    if length(result.counterfactuals) > 0 do
      top = List.first(result.counterfactuals)
      "#{top.explanation} (+#{Float.round(top.delta * 100, 0)}%)"
    else
      "Content already optimized"
    end
  end
end

# Run all demos
CounterfactualDemo.run_all_demos()