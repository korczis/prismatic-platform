defmodule Sparkline.Core.CounterfactualHeadlineFixTest do
  use ExUnit.Case, async: true

  alias Sparkline.Core.CounterfactualEngine

  describe "headline counterfactual generation" do
    setup do
      base_distribution = %{
        engagement_distribution: %{
          p10: 100,
          p25: 250,
          p50: 500,
          p75: 750,
          p90: 1000
        },
        viral_probability: 0.15
      }

      {:ok, base_distribution: base_distribution}
    end

    test "fixes malformed headline with emoji prefix", %{base_distribution: base} do
      # Test case that was producing "5 Ways to 🚀 Introducing our new feature"
      content_features = %{
        content: "🚀 Introducing our new feature",
        word_count: 4,
        sentences: 1,
        hashtags: [],
        mentions: []
      }

      result = CounterfactualEngine.analyze(base, content_features, "instagram", 9)

      # Find headline counterfactuals
      headline_counterfactuals =
        result.counterfactuals
        |> Enum.filter(fn scenario ->
          String.starts_with?(scenario.change, "headline_")
        end)

      # Check that generated headlines are grammatically correct
      Enum.each(headline_counterfactuals, fn scenario ->
        after_headline = scenario.implementation[:after]

        # Should NOT contain malformed patterns like "5 Ways to Introducing"
        refute String.contains?(after_headline, "Ways to Introducing"),
               "Malformed headline found: #{after_headline}"

        refute String.contains?(after_headline, "Ways to Announcing"),
               "Malformed headline found: #{after_headline}"

        refute String.contains?(after_headline, "Guide to Introducing"),
               "Malformed headline found: #{after_headline}"

        # Should NOT contain emojis in the middle of the sentence
        refute Regex.match?(~r/to\s+[🚀🎉🔥💡✨]/, after_headline),
               "Emoji in wrong position: #{after_headline}"
      end)
    end

    test "generates clean numbered headlines", %{base_distribution: base} do
      test_cases = [
        {"Introducing our new product",
         ["5 Reasons to Choose", "3 Things to Know About", "5 Ways to Improve Your"]},
        {"🎉 Announcing big news", ["3 Things to Know About", "5 Ways to Improve Your"]},
        {"Check out these amazing tips", ["7 Essential", "5 Ways to Improve Your"]},
        {"Our revolutionary new feature is here!",
         ["5 Reasons to Choose", "3 Things to Know About"]}
      ]

      Enum.each(test_cases, fn {headline, expected_patterns} ->
        content_features = %{
          content: headline,
          word_count: length(String.split(headline)),
          sentences: 1,
          hashtags: [],
          mentions: []
        }

        result = CounterfactualEngine.analyze(base, content_features, "instagram", 9)

        number_hook =
          result.counterfactuals
          |> Enum.find(fn s -> s.change == "headline_number_hook" end)

        if number_hook do
          after_headline = number_hook.implementation[:after]

          # Check that it matches at least one expected pattern
          matches_pattern =
            Enum.any?(expected_patterns, fn pattern ->
              String.contains?(after_headline, pattern)
            end)

          assert matches_pattern,
                 "Headline '#{after_headline}' doesn't match expected patterns for input '#{headline}'"

          # Verify it's grammatically correct (basic checks)
          assert Regex.match?(~r/^\d+ \w+/, after_headline),
                 "Numbered headline should start with number + word: #{after_headline}"
        end
      end)
    end

    test "generates clean question headlines", %{base_distribution: base} do
      test_cases = [
        {"New product launch", "Ready for the Next Big Thing"},
        {"Ultimate guide to marketing", "Want to Master"},
        {"Best solution for your business", "Looking for Better"},
        {"🔥 Hot new feature", "Ready for the Next Big Thing"}
      ]

      Enum.each(test_cases, fn {headline, expected_pattern} ->
        content_features = %{
          content: headline,
          word_count: length(String.split(headline)),
          sentences: 1,
          hashtags: [],
          mentions: []
        }

        result = CounterfactualEngine.analyze(base, content_features, "instagram", 9)

        question_hook =
          result.counterfactuals
          |> Enum.find(fn s -> s.change == "headline_question_hook" end)

        if question_hook do
          after_headline = question_hook.implementation[:after]

          # Should be a proper question
          assert String.ends_with?(after_headline, "?"),
                 "Question should end with ?: #{after_headline}"

          # Should contain expected pattern
          assert String.contains?(after_headline, expected_pattern),
                 "Expected pattern '#{expected_pattern}' not found in: #{after_headline}"

          # Should not have malformed grammar
          refute String.contains?(String.downcase(after_headline), "to introducing"),
                 "Malformed question: #{after_headline}"
        end
      end)
    end

    test "handles edge cases gracefully", %{base_distribution: base} do
      edge_cases = [
        # Empty headline
        "",
        # Only emojis
        "🚀🎉🔥",
        # Single character
        "A",
        # Repetitive words
        "the the the",
        # All caps with excessive punctuation
        "SCREAMING HEADLINE!!!!!!"
      ]

      Enum.each(edge_cases, fn headline ->
        content_features = %{
          content: headline,
          word_count: length(String.split(headline)),
          sentences: 1,
          hashtags: [],
          mentions: []
        }

        # Should not crash
        result = CounterfactualEngine.analyze(base, content_features, "instagram", 9)
        assert result

        # Any generated headlines should be readable
        headline_scenarios =
          result.counterfactuals
          |> Enum.filter(fn s -> String.starts_with?(s.change, "headline_") end)

        Enum.each(headline_scenarios, fn scenario ->
          after_headline = scenario.implementation[:after]

          # Should not be empty
          assert String.length(after_headline) > 0

          # Should not have multiple spaces
          refute String.contains?(after_headline, "  ")

          # Should not start or end with spaces
          assert after_headline == String.trim(after_headline)
        end)
      end)
    end

    test "preserves original headline in 'before' field", %{base_distribution: base} do
      original = "🚀 Introducing our amazing new product!"

      content_features = %{
        content: original,
        word_count: 5,
        sentences: 1,
        hashtags: [],
        mentions: []
      }

      result = CounterfactualEngine.analyze(base, content_features, "instagram", 9)

      headline_scenarios =
        result.counterfactuals
        |> Enum.filter(fn s -> String.starts_with?(s.change, "headline_") end)

      Enum.each(headline_scenarios, fn scenario ->
        assert scenario.implementation[:before] == original,
               "Original headline should be preserved exactly"
      end)
    end
  end
end
