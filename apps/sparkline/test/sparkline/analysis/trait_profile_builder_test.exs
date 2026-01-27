defmodule Sparkline.Analysis.TraitProfileBuilderTest do
  use ExUnit.Case, async: true
  alias Sparkline.Analysis.TraitProfileBuilder

  describe "build/2" do
    test "returns trait profile with all required fields" do
      features = %{
        word_count: 100,
        sentences: 3,
        hashtags: ["#test"],
        mentions: [],
        urls: [],
        emojis: [],
        sentiment_indicators: %{positive_count: 1, negative_count: 0},
        engagement_triggers: []
      }

      weak_signals = []

      result = TraitProfileBuilder.build(features, weak_signals)

      # Check all core personality traits
      assert Map.has_key?(result, :openness)
      assert Map.has_key?(result, :conscientiousness)
      assert Map.has_key?(result, :extraversion)
      assert Map.has_key?(result, :agreeableness)
      assert Map.has_key?(result, :neuroticism)

      # Check communication traits
      assert Map.has_key?(result, :assertiveness)
      assert Map.has_key?(result, :enthusiasm)
      assert Map.has_key?(result, :warmth)

      # Check cognitive traits
      assert Map.has_key?(result, :analytical_thinking)
      assert Map.has_key?(result, :creativity)
      assert Map.has_key?(result, :curiosity)

      # Check social traits
      assert Map.has_key?(result, :social_confidence)
      assert Map.has_key?(result, :empathy)
      assert Map.has_key?(result, :leadership)

      # Check task traits
      assert Map.has_key?(result, :achievement_orientation)
      assert Map.has_key?(result, :persistence)
      assert Map.has_key?(result, :risk_taking)

      # Check meta fields
      assert Map.has_key?(result, :_version)
      assert Map.has_key?(result, :_timestamp)
    end

    test "all trait values are between 0.0 and 1.0" do
      features = %{
        # Very high
        word_count: 500,
        sentences: 20,
        hashtags: ["#1", "#2", "#3", "#4", "#5", "#6", "#7", "#8", "#9", "#10"],
        mentions: ["@user1", "@user2", "@user3", "@user4", "@user5"],
        urls: ["http://test1.com", "http://test2.com"],
        emojis: ["😊", "🎉", "❤️", "🔥", "💯"],
        sentiment_indicators: %{positive_count: 10, negative_count: 2},
        engagement_triggers: [:question, :call_to_action, :urgency, :social_proof]
      }

      weak_signals = [
        %{
          type: :emotional,
          impact: :positive,
          confidence: 0.9,
          description: "High emotional intensity"
        },
        %{type: :trend, impact: :positive, confidence: 0.8, description: "Trending topic"},
        %{type: :format, impact: :positive, confidence: 0.7, description: "List format"}
      ]

      result = TraitProfileBuilder.build(features, weak_signals)

      trait_keys = [
        :openness,
        :conscientiousness,
        :extraversion,
        :agreeableness,
        :neuroticism,
        :assertiveness,
        :enthusiasm,
        :warmth,
        :analytical_thinking,
        :creativity,
        :curiosity,
        :social_confidence,
        :empathy,
        :leadership,
        :achievement_orientation,
        :persistence,
        :risk_taking
      ]

      Enum.each(trait_keys, fn key ->
        value = Map.get(result, key)
        assert is_float(value), "#{key} should be a float"
        assert value >= 0.0 and value <= 1.0, "#{key} value #{value} out of range"
      end)
    end

    test "handles nil features gracefully" do
      result = TraitProfileBuilder.build(nil, [])

      assert is_map(result)
      # Base value
      assert Map.get(result, :openness) == 0.5
    end

    test "handles nil weak_signals gracefully" do
      features = %{word_count: 100, sentences: 2}
      result = TraitProfileBuilder.build(features, nil)

      assert is_map(result)
      assert Map.get(result, :openness) >= 0.0
    end

    test "openness increases with hashtags and emojis" do
      base_features = %{hashtags: [], emojis: []}

      rich_features = %{
        hashtags: ["#viral", "#trending", "#new"],
        emojis: ["😊", "🎉", "❤️"]
      }

      base_result = TraitProfileBuilder.build(base_features, [])
      rich_result = TraitProfileBuilder.build(rich_features, [])

      assert rich_result.openness > base_result.openness
    end

    test "conscientiousness increases with structure and length" do
      short_features = %{word_count: 50, sentences: 1}
      long_features = %{word_count: 250, sentences: 10}

      format_signal = %{
        type: :format,
        impact: :positive,
        confidence: 0.8,
        description: "List format improves readability"
      }

      short_result = TraitProfileBuilder.build(short_features, [])
      long_result = TraitProfileBuilder.build(long_features, [format_signal])

      assert long_result.conscientiousness > short_result.conscientiousness
    end

    test "extraversion increases with mentions and positive sentiment" do
      quiet_features = %{
        mentions: [],
        sentiment_indicators: %{positive_count: 0, negative_count: 0}
      }

      social_features = %{
        mentions: ["@friend1", "@friend2", "@friend3"],
        sentiment_indicators: %{positive_count: 5, negative_count: 0},
        content: "Amazing news everyone!"
      }

      quiet_result = TraitProfileBuilder.build(quiet_features, [])
      social_result = TraitProfileBuilder.build(social_features, [])

      assert social_result.extraversion > quiet_result.extraversion
    end

    test "neuroticism increases with urgency and negative sentiment" do
      calm_features = %{
        engagement_triggers: [],
        sentiment_indicators: %{positive_count: 3, negative_count: 0}
      }

      urgent_features = %{
        engagement_triggers: [:urgency],
        sentiment_indicators: %{positive_count: 0, negative_count: 3}
      }

      timing_signal = %{
        type: :timing,
        impact: :positive,
        confidence: 0.9,
        description: "Time-sensitive content"
      }

      calm_result = TraitProfileBuilder.build(calm_features, [])
      urgent_result = TraitProfileBuilder.build(urgent_features, [timing_signal])

      assert urgent_result.neuroticism > calm_result.neuroticism
    end

    test "curiosity increases significantly with questions" do
      statement_features = %{engagement_triggers: []}
      question_features = %{engagement_triggers: [:question], urls: ["http://source.com"]}

      statement_result = TraitProfileBuilder.build(statement_features, [])
      question_result = TraitProfileBuilder.build(question_features, [])

      assert question_result.curiosity > statement_result.curiosity
      # Questions should have strong impact on curiosity
      assert question_result.curiosity - statement_result.curiosity >= 0.3
    end

    test "leadership increases with call to action and thread format" do
      passive_features = %{engagement_triggers: [], word_count: 30, sentences: 1}

      leader_features = %{
        engagement_triggers: [:call_to_action],
        word_count: 150,
        sentences: 5
      }

      thread_signal = %{
        type: :format,
        impact: :positive,
        confidence: 0.8,
        description: "Thread format encourages continued reading"
      }

      passive_result = TraitProfileBuilder.build(passive_features, [])
      leader_result = TraitProfileBuilder.build(leader_features, [thread_signal])

      assert leader_result.leadership > passive_result.leadership
    end

    test "risk_taking increases with trending and timing signals" do
      safe_features = %{}

      risk_signals = [
        %{type: :trend, impact: :positive, confidence: 0.9, description: "Trending topic"},
        %{type: :timing, impact: :positive, confidence: 0.8, description: "Breaking news"},
        %{type: :emotional, impact: :positive, confidence: 0.7, description: "High intensity"}
      ]

      safe_result = TraitProfileBuilder.build(safe_features, [])
      risk_result = TraitProfileBuilder.build(safe_features, risk_signals)

      assert risk_result.risk_taking > safe_result.risk_taking
    end

    test "trait profile remains deterministic" do
      features = %{
        word_count: 150,
        sentences: 5,
        hashtags: ["#test", "#elixir"],
        mentions: ["@user"],
        emojis: ["😊"],
        sentiment_indicators: %{positive_count: 2, negative_count: 1},
        engagement_triggers: [:question, :call_to_action]
      }

      signals = [
        %{type: :emotional, impact: :positive, confidence: 0.7, description: "Personal story"},
        %{type: :format, impact: :positive, confidence: 0.8, description: "List format"}
      ]

      result1 = TraitProfileBuilder.build(features, signals)
      result2 = TraitProfileBuilder.build(features, signals)

      # Remove timestamp for comparison
      result1_traits = Map.delete(result1, :_timestamp)
      result2_traits = Map.delete(result2, :_timestamp)

      assert result1_traits == result2_traits
    end
  end
end
