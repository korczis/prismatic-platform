defmodule Sparkline.Analysis.TraitProfileBuilderNilSafetyTest do
  use ExUnit.Case, async: true
  alias Sparkline.Analysis.TraitProfileBuilder

  describe "nil input handling" do
    test "build handles nil features and nil weak_signals" do
      # This should not crash
      result = TraitProfileBuilder.build(nil, nil)

      assert is_map(result)
      assert Map.has_key?(result, :openness)
      assert Map.has_key?(result, :conscientiousness)
      assert Map.has_key?(result, :extraversion)
    end

    test "build handles non-list weak_signals by converting to empty list" do
      # Pass a map instead of list for weak_signals
      result = TraitProfileBuilder.build(%{}, %{})

      assert is_map(result)
      assert Map.has_key?(result, :openness)
    end

    test "build handles non-map features by converting to empty map" do
      # Pass a list instead of map for features
      result = TraitProfileBuilder.build([], [])

      assert is_map(result)
      assert Map.has_key?(result, :openness)
    end

    test "build returns valid scores between 0 and 1" do
      result = TraitProfileBuilder.build(nil, nil)

      trait_keys = [
        # Core personality traits
        :openness,
        :conscientiousness,
        :extraversion,
        :agreeableness,
        :neuroticism,
        # Communication traits
        :assertiveness,
        :enthusiasm,
        :warmth,
        # Cognitive traits
        :analytical_thinking,
        :creativity,
        :curiosity,
        # Social traits
        :social_confidence,
        :empathy,
        :leadership,
        # Task traits
        :achievement_orientation,
        :persistence,
        :risk_taking
      ]

      Enum.each(trait_keys, fn key ->
        value = Map.get(result, key)

        assert is_float(value) or is_integer(value),
               "#{key} should be numeric, got: #{inspect(value)}"

        assert value >= 0 and value <= 1,
               "#{key} should be between 0 and 1, got: #{value}"
      end)
    end
  end

  describe "normal operation" do
    test "build processes valid inputs correctly" do
      features = %{
        hashtags: ["#trending", "#viral"],
        mentions: ["@user1", "@user2"],
        question_count: 2
      }

      weak_signals = [
        %{
          type: :timing,
          impact: :positive,
          confidence: 0.7,
          description: "Time-sensitive content may drive immediate engagement"
        },
        %{
          type: :emotional,
          impact: :positive,
          confidence: 0.6,
          description: "Personal narrative increases relatability"
        }
      ]

      result = TraitProfileBuilder.build(features, weak_signals)

      assert is_map(result)
      # Hashtags should increase openness
      assert Map.get(result, :openness) > 0.5
    end
  end
end
