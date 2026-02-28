defmodule Sparkline.Analysis.TraitProfileBuilderEdgeCasesTest do
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.TraitProfileBuilder

  describe "edge cases and type safety" do
    test "handles nil weak_signals gracefully" do
      features = %{word_count: 100, hashtags: ["test"], emojis: []}

      # Should not raise an error
      result = TraitProfileBuilder.build(features, nil)

      assert is_map(result)
      assert Map.has_key?(result, :openness)
      assert is_float(result.openness)
    end

    test "handles non-list weak_signals gracefully" do
      features = %{word_count: 100}

      # Test with various non-list types
      for invalid_input <- [42, "string", %{not: "a_list"}, :atom] do
        # Should not raise an error
        result = TraitProfileBuilder.build(features, invalid_input)

        assert is_map(result)
        assert Map.has_key?(result, :openness)
      end
    end

    test "handles nil features gracefully" do
      weak_signals = []

      # Should not raise an error
      result = TraitProfileBuilder.build(nil, weak_signals)

      assert is_map(result)
      assert Map.has_key?(result, :openness)
      # Should use base values when features are nil
      assert result.openness == 0.5
    end

    test "handles both nil features and weak_signals" do
      # Should not raise an error
      result = TraitProfileBuilder.build(nil, nil)

      assert is_map(result)
      assert Map.has_key?(result, :openness)
      assert result.openness == 0.5
    end

    test "handles empty list of weak_signals" do
      features = %{word_count: 100}

      # Should not raise an error
      result = TraitProfileBuilder.build(features, [])

      assert is_map(result)
      assert Map.has_key?(result, :openness)
    end

    test "handles weak_signals with missing fields" do
      features = %{word_count: 100}

      weak_signals = [
        # Missing confidence and description
        %{type: :trend},
        # Missing type
        %{confidence: 0.8},
        # Completely empty
        %{}
      ]

      # Should not raise an error
      result = TraitProfileBuilder.build(features, weak_signals)

      assert is_map(result)
      assert Map.has_key?(result, :openness)
    end

    test "correctly processes valid inputs" do
      features = %{
        word_count: 150,
        hashtags: ["elixir", "phoenix"],
        emojis: ["😀"],
        engagement_triggers: [:question],
        sentences: 5,
        sentiment_indicators: %{positive_count: 3, negative_count: 1}
      }

      weak_signals = [
        %{type: :trend, confidence: 0.8, description: "trending topic", impact: :positive},
        %{type: :network, confidence: 0.7, description: "community engagement", impact: :positive}
      ]

      result = TraitProfileBuilder.build(features, weak_signals)

      assert is_map(result)
      # Should be boosted by hashtags, emojis, question, and trend
      assert result.openness > 0.5
      # Should be boosted by word count and sentence structure
      assert result.conscientiousness > 0.5
      # Should be boosted by network signal
      assert result.social_confidence > 0.5
    end
  end
end
