defmodule Sparkline.Analysis.CounterfactualExposureTest do
  @moduledoc """
  Test to verify that all counterfactual scenarios are exposed in the API response.

  The API maintains backward compatibility by keeping the "counterfactuals" field
  as an array of top 3 scenarios, while adding "counterfactuals_all" with the
  complete list and "meta.counterfactuals_total" with the total count.
  """
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.{CoreEngine, ResponseFormatter, Input}

  describe "counterfactual exposure with backward compatibility" do
    test "exposes all counterfactuals via counterfactuals_all field" do
      # Create input with content that will generate multiple counterfactuals
      input_map = %{
        content: "Check out this new product launch",
        platform: "x",
        target_audience: "general",
        content_goal: "engagement",
        simulation_iterations: 100,
        input_metadata: %{
          # Not peak time, will generate timing counterfactual
          "current_hour" => 10
        }
      }

      # Create features that trigger various counterfactuals
      features = %{
        word_count: 6,
        length: 34,
        sentences: 1,
        # No hashtags - will trigger hashtag counterfactual
        hashtags: [],
        mentions: [],
        urls: [],
        # No emojis - may trigger structure counterfactual
        emojis: [],
        engagement_triggers: ["product launch"],
        sentiment_indicators: %{positive_count: 1},
        confidence_score: 0.7,
        quality_score: 0.75
      }

      # Simple weak signals
      weak_signals = [
        %{
          type: :trend,
          impact: :positive,
          confidence: 0.7,
          description: "Product launch trending"
        }
      ]

      # Run CORE analysis
      core_result = CoreEngine.analyze(input_map, features, weak_signals)

      # Create Input struct for ResponseFormatter
      input =
        Input.from_params(%{
          "content" => input_map.content,
          "platform" => input_map.platform,
          "timing" => 10
        })

      # Format response
      formatted = ResponseFormatter.format_response(core_result, input, false)

      # Verify backward compatibility - counterfactuals should always be an array
      counterfactuals = formatted[:counterfactuals]

      assert is_list(counterfactuals),
             "counterfactuals must be an array for backward compatibility"

      assert length(counterfactuals) <= 3, "counterfactuals should contain at most 3 items"

      # Verify new field - counterfactuals_all contains all scenarios
      counterfactuals_all = formatted[:counterfactuals_all]
      assert is_list(counterfactuals_all), "counterfactuals_all must be an array"

      # Verify meta contains total count
      meta = formatted[:meta]
      assert is_map(meta), "meta must be present"
      counterfactuals_total = meta[:counterfactuals_total]
      assert is_integer(counterfactuals_total), "meta.counterfactuals_total must be an integer"
      assert counterfactuals_total >= 0, "meta.counterfactuals_total must be non-negative"

      # Verify consistency
      assert length(counterfactuals_all) == counterfactuals_total,
             "counterfactuals_all length should match meta.counterfactuals_total"

      # If we have more than 3 counterfactuals, verify truncation
      if counterfactuals_total > 3 do
        assert length(counterfactuals) == 3,
               "counterfactuals should be truncated to 3 when more are available"

        # Verify that counterfactuals is the top 3 from counterfactuals_all
        top_3 = Enum.take(counterfactuals_all, 3)

        assert counterfactuals == top_3,
               "counterfactuals should be the top 3 items from counterfactuals_all"

        IO.puts(
          "✅ SUCCESS: Found #{counterfactuals_total} total counterfactuals (showing top 3 in 'counterfactuals', all #{counterfactuals_total} in 'counterfactuals_all')"
        )
      else
        # When we have 3 or fewer, both fields should have the same content
        assert counterfactuals == counterfactuals_all,
               "When 3 or fewer scenarios exist, counterfactuals and counterfactuals_all should be identical"

        IO.puts(
          "✅ SUCCESS: Generated #{counterfactuals_total} counterfactuals (both fields contain all)"
        )
      end
    end

    test "maintains backward compatibility with fewer counterfactuals" do
      # Create input that might generate fewer counterfactuals
      input_map = %{
        content: "Short post",
        platform: "x",
        target_audience: "general",
        content_goal: "engagement",
        simulation_iterations: 100,
        input_metadata: %{
          # Peak time, no timing counterfactual
          "current_hour" => 17
        }
      }

      features = %{
        word_count: 2,
        length: 10,
        sentences: 1,
        # Has hashtag - no hashtag counterfactual
        hashtags: ["#tech"],
        mentions: [],
        urls: [],
        emojis: [],
        engagement_triggers: [],
        sentiment_indicators: %{positive_count: 0},
        confidence_score: 0.5,
        quality_score: 0.5
      }

      weak_signals = []

      core_result = CoreEngine.analyze(input_map, features, weak_signals)

      input =
        Input.from_params(%{
          "content" => input_map.content,
          "platform" => input_map.platform,
          "timing" => 17
        })

      formatted = ResponseFormatter.format_response(core_result, input, false)

      # Verify the structure is consistent regardless of count
      counterfactuals = formatted[:counterfactuals]
      counterfactuals_all = formatted[:counterfactuals_all]
      counterfactuals_total = formatted[:meta][:counterfactuals_total]

      # All fields should be present
      assert is_list(counterfactuals), "counterfactuals must always be an array"
      assert is_list(counterfactuals_all), "counterfactuals_all must always be an array"

      assert is_integer(counterfactuals_total),
             "meta.counterfactuals_total must always be present"

      # Verify consistency
      assert length(counterfactuals_all) == counterfactuals_total,
             "counterfactuals_all length should match meta.counterfactuals_total"

      if counterfactuals_total <= 3 do
        # When 3 or fewer, both arrays should be identical
        assert counterfactuals == counterfactuals_all,
               "With #{counterfactuals_total} scenarios, both arrays should be identical"

        IO.puts(
          "✅ Backward compatibility: #{counterfactuals_total} counterfactuals - both fields identical"
        )
      else
        # Even simple content might generate more than 3 scenarios
        assert length(counterfactuals) == 3,
               "counterfactuals should always show top 3"

        assert counterfactuals == Enum.take(counterfactuals_all, 3),
               "counterfactuals should be top 3 from counterfactuals_all"

        IO.puts(
          "✅ Unexpected richness: #{counterfactuals_total} counterfactuals generated from simple content"
        )
      end
    end

    test "handles edge case with exactly 3 counterfactuals" do
      # Mock a result with exactly 3 scenarios
      mock_result = %{
        counterfactuals: %{
          scenarios: [
            %{modification_type: "timing", predicted_improvement: 0.15, confidence: 0.8},
            %{modification_type: "hashtags", predicted_improvement: 0.12, confidence: 0.75},
            %{modification_type: "length", predicted_improvement: 0.08, confidence: 0.7}
          ]
        }
      }

      input =
        Input.from_params(%{
          "content" => "Test content",
          "platform" => "x",
          "timing" => 12
        })

      formatted = ResponseFormatter.format_response(mock_result, input, false)

      counterfactuals = formatted[:counterfactuals]
      counterfactuals_all = formatted[:counterfactuals_all]
      counterfactuals_total = formatted[:meta][:counterfactuals_total]

      assert length(counterfactuals) == 3, "Should have exactly 3 in counterfactuals"
      assert length(counterfactuals_all) == 3, "Should have exactly 3 in counterfactuals_all"
      assert counterfactuals_total == 3, "Total should be 3"

      assert counterfactuals == counterfactuals_all,
             "Both arrays should be identical with exactly 3"

      IO.puts("✅ Edge case: Exactly 3 counterfactuals handled correctly")
    end

    test "handles edge case with no counterfactuals" do
      # Mock a result with no scenarios
      mock_result = %{
        counterfactuals: %{scenarios: []}
      }

      input =
        Input.from_params(%{
          "content" => "Test content",
          "platform" => "x",
          "timing" => 12
        })

      formatted = ResponseFormatter.format_response(mock_result, input, false)

      counterfactuals = formatted[:counterfactuals]
      counterfactuals_all = formatted[:counterfactuals_all]
      counterfactuals_total = formatted[:meta][:counterfactuals_total]

      assert counterfactuals == [], "Should be empty array"
      assert counterfactuals_all == [], "Should be empty array"
      assert counterfactuals_total == 0, "Total should be 0"

      IO.puts("✅ Edge case: Zero counterfactuals handled correctly")
    end
  end
end
