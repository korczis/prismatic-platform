defmodule Sparkline.Analysis.TraitAnalysisPerformanceTest do
  use ExUnit.Case, async: false

  alias Sparkline.Analysis.{TraitProfileBuilder, ViralityScorer}

  @tag :performance
  describe "performance benchmarks" do
    setup do
      # Create realistic features and weak signals
      features = %{
        word_count: 150,
        sentences: 5,
        hashtags: ["#viral", "#trending", "#tech"],
        mentions: ["@user1", "@user2"],
        urls: ["https://example.com"],
        emojis: ["😊", "🎉", "🔥"],
        sentiment_indicators: %{positive_count: 3, negative_count: 1},
        engagement_triggers: [:question, :call_to_action, :urgency]
      }

      weak_signals = [
        %{
          type: :emotional,
          impact: :positive,
          confidence: 0.8,
          description: "High emotional intensity"
        },
        %{type: :trend, impact: :positive, confidence: 0.7, description: "Trending topic"},
        %{type: :format, impact: :positive, confidence: 0.9, description: "List format"},
        %{type: :network, impact: :positive, confidence: 0.6, description: "Network effects"},
        %{type: :platform, impact: :positive, confidence: 0.75, description: "Platform optimized"}
      ]

      {:ok, features: features, weak_signals: weak_signals}
    end

    test "trait profile building completes under 5ms", %{
      features: features,
      weak_signals: weak_signals
    } do
      times =
        for _ <- 1..100 do
          start = System.monotonic_time(:microsecond)
          _result = TraitProfileBuilder.build(features, weak_signals)
          stop = System.monotonic_time(:microsecond)
          # Convert to milliseconds
          (stop - start) / 1000
        end

      avg_time = Enum.sum(times) / length(times)
      max_time = Enum.max(times)

      IO.puts("\nTrait Profile Builder Performance:")
      IO.puts("  Average: #{Float.round(avg_time, 2)}ms")
      IO.puts("  Max: #{Float.round(max_time, 2)}ms")

      assert avg_time < 5.0, "Average time #{avg_time}ms exceeds 5ms target"
      assert max_time < 10.0, "Max time #{max_time}ms exceeds 10ms limit"
    end

    test "virality scoring completes under 5ms" do
      # Simulate modality expressions
      modality_expressions = %{
        PrismaticModalities.EmotionalExpression.EmotionalContagionSusceptibility => %{
          expression_level: 0.8
        },
        PrismaticModalities.EmotionalExpression.JoyExpressionIntensity => %{expression_level: 0.7},
        PrismaticModalities.SocialInteraction.SocialInfluenceTactics => %{expression_level: 0.6},
        PrismaticModalities.SocialInteraction.SocialInitiationStyle => %{expression_level: 0.5},
        PrismaticModalities.VerbalCommunication.NarrativeConstruction => %{expression_level: 0.9},
        PrismaticModalities.VerbalCommunication.HumorIntegration => %{expression_level: 0.65},
        PrismaticModalities.CreativeExpressive.OriginalIdeaGeneration => %{expression_level: 0.55},
        PrismaticModalities.TaskAchievement.CompetitionEngagement => %{expression_level: 0.45}
      }

      times =
        for _ <- 1..100 do
          start = System.monotonic_time(:microsecond)
          _result = ViralityScorer.score(modality_expressions)
          stop = System.monotonic_time(:microsecond)
          # Convert to milliseconds
          (stop - start) / 1000
        end

      avg_time = Enum.sum(times) / length(times)
      max_time = Enum.max(times)

      IO.puts("\nVirality Scorer Performance:")
      IO.puts("  Average: #{Float.round(avg_time, 2)}ms")
      IO.puts("  Max: #{Float.round(max_time, 2)}ms")

      assert avg_time < 5.0, "Average time #{avg_time}ms exceeds 5ms target"
      assert max_time < 10.0, "Max time #{max_time}ms exceeds 10ms limit"
    end

    test "combined trait analysis pipeline completes under 15ms target", %{
      features: features,
      weak_signals: weak_signals
    } do
      # Simulate the full pipeline with mock modality expressions
      modality_expressions = %{
        PrismaticModalities.EmotionalExpression.EmotionalContagionSusceptibility => %{
          expression_level: 0.8
        },
        PrismaticModalities.EmotionalExpression.JoyExpressionIntensity => %{expression_level: 0.7},
        PrismaticModalities.SocialInteraction.SocialInfluenceTactics => %{expression_level: 0.6},
        PrismaticModalities.VerbalCommunication.NarrativeConstruction => %{expression_level: 0.9}
      }

      times =
        for _ <- 1..100 do
          start = System.monotonic_time(:microsecond)

          # Step 1: Build trait profile
          trait_profile = TraitProfileBuilder.build(features, weak_signals)

          # Step 2: Score virality (simulating without actual PrismaticModalities call)
          virality_scores = ViralityScorer.score(modality_expressions)

          # Step 3: Generate insights
          _insights = ViralityScorer.generate_insights(virality_scores)

          stop = System.monotonic_time(:microsecond)
          # Convert to milliseconds
          (stop - start) / 1000
        end

      avg_time = Enum.sum(times) / length(times)
      max_time = Enum.max(times)
      p95_time = Enum.at(Enum.sort(times), round(length(times) * 0.95))

      IO.puts("\nCombined Pipeline Performance:")
      IO.puts("  Average: #{Float.round(avg_time, 2)}ms")
      IO.puts("  P95: #{Float.round(p95_time, 2)}ms")
      IO.puts("  Max: #{Float.round(max_time, 2)}ms")

      assert avg_time < 15.0, "Average time #{avg_time}ms exceeds 15ms target"
      assert p95_time < 20.0, "P95 time #{p95_time}ms exceeds 20ms limit"
    end

    test "trait analysis is deterministic" do
      features = %{
        word_count: 200,
        sentences: 8,
        hashtags: ["#test"],
        mentions: ["@user"],
        emojis: ["😊"],
        sentiment_indicators: %{positive_count: 2, negative_count: 0},
        engagement_triggers: [:question]
      }

      weak_signals = [
        %{type: :emotional, impact: :positive, confidence: 0.7, description: "Personal story"}
      ]

      # Build multiple times and ensure results are identical (except timestamp)
      results =
        for _ <- 1..10 do
          TraitProfileBuilder.build(features, weak_signals)
          |> Map.delete(:_timestamp)
        end

      first_result = List.first(results)
      assert Enum.all?(results, &(&1 == first_result)), "Trait analysis must be deterministic"
    end
  end

  @tag :stress
  test "handles large feature sets efficiently" do
    # Create very large feature set
    large_features = %{
      word_count: 5000,
      sentences: 200,
      hashtags: for(i <- 1..50, do: "#tag#{i}"),
      mentions: for(i <- 1..30, do: "@user#{i}"),
      urls: for(i <- 1..20, do: "https://example#{i}.com"),
      emojis: for(i <- 1..100, do: "😊"),
      sentiment_indicators: %{positive_count: 50, negative_count: 10},
      engagement_triggers: [:question, :call_to_action, :urgency, :social_proof]
    }

    large_signals =
      for i <- 1..50 do
        %{
          type: Enum.random([:emotional, :trend, :format, :network, :platform]),
          impact: :positive,
          confidence: :rand.uniform(),
          description: "Signal #{i}"
        }
      end

    start = System.monotonic_time(:millisecond)
    result = TraitProfileBuilder.build(large_features, large_signals)
    stop = System.monotonic_time(:millisecond)

    time_ms = stop - start

    IO.puts("\nLarge Dataset Performance: #{time_ms}ms")

    assert is_map(result)
    assert time_ms < 50, "Large dataset processing took #{time_ms}ms, exceeds 50ms limit"
  end
end
