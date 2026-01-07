defmodule Sparkline.Core.EpistemicSafetyPlatformFixTest do
  @moduledoc """
  Regression tests for Wave 4 epistemic safety platform false positive fix.

  Tests that the "Insufficient signal: missing platform specification, content text"
  warning is not triggered when content and platform are provided via analysis context.
  """
  use ExUnit.Case
  alias Sparkline.Core.EpistemicSafety

  describe "check_insufficient_signal/3 with analysis context (Wave 4 fix)" do
    test "no warning when content and platform provided via analysis context" do
      # Features without content/platform (as extracted by extract_features)
      features = %{
        word_count: 50,
        hashtags: ["#test"],
        mentions: [],
        urls: [],
        engagement_triggers: []
      }

      # Analysis context with actual content and platform (from analysis record)
      analysis_context = %{
        input_content: "This is a great test post with sufficient content for analysis",
        input_metadata: %{
          # Platform provided as "x"
          "platform" => "x"
        }
      }

      weak_signals = [
        %{confidence: 0.7, type: :positive}
      ]

      # Check should not trigger insufficient signal when context provided
      {insufficient, message} =
        EpistemicSafety.check_insufficient_signal(features, weak_signals, analysis_context)

      refute insufficient, "Should not have insufficient signal"
      assert is_nil(message), "Should not have warning message"
    end

    test "warning when content missing even with analysis context" do
      features = %{
        word_count: 0,
        hashtags: [],
        mentions: []
      }

      analysis_context = %{
        # Empty content
        input_content: "",
        input_metadata: %{
          "platform" => "linkedin"
        }
      }

      weak_signals = []

      {insufficient, message} =
        EpistemicSafety.check_insufficient_signal(features, weak_signals, analysis_context)

      assert insufficient, "Should have insufficient signal"
      assert message =~ "content text", "Should mention missing content"
    end

    test "backward compatibility - works without analysis context" do
      # Old-style call without analysis context
      features = %{
        content: "Test content",
        platform: "twitter",
        word_count: 20,
        hashtags: ["#test"]
      }

      weak_signals = [
        %{confidence: 0.8, type: :trending}
      ]

      # Old 2-argument call still works
      {insufficient, _message} =
        EpistemicSafety.check_insufficient_signal(features, weak_signals)

      refute insufficient, "Should work with old-style features that include content/platform"
    end

    test "platform fallback to metadata field for backward compatibility" do
      features = %{
        word_count: 30,
        hashtags: ["#business"]
      }

      analysis_context = %{
        input_content: "Professional networking post",
        # No platform in input_metadata
        input_metadata: %{},
        metadata: %{
          # Platform in old metadata field
          "platform" => "linkedin"
        }
      }

      weak_signals = [
        %{confidence: 0.6, type: :professional}
      ]

      {insufficient, message} =
        EpistemicSafety.check_insufficient_signal(features, weak_signals, analysis_context)

      refute insufficient, "Should find platform in metadata fallback"
      assert is_nil(message)
    end

    test "platform defaults to unknown when missing everywhere" do
      features = %{
        word_count: 25,
        hashtags: []
      }

      analysis_context = %{
        input_content: "Some content",
        # No platform
        input_metadata: %{},
        # No platform
        metadata: %{}
      }

      weak_signals = []

      # Should still work with "unknown" platform default
      {insufficient, message} =
        EpistemicSafety.check_insufficient_signal(features, weak_signals, analysis_context)

      # May be insufficient due to low signal, but not due to missing platform
      if insufficient do
        refute message =~ "platform specification",
               "Should not complain about missing platform when defaulted to 'unknown'"
      end
    end

    test "handles various platform values correctly" do
      platforms = ["x", "twitter", "linkedin", "instagram", "tiktok", nil]

      for platform <- platforms do
        features = %{
          word_count: 100,
          hashtags: ["#test", "#content"],
          engagement_triggers: [:question, :call_to_action]
        }

        analysis_context = %{
          input_content: String.duplicate("Test content ", 20),
          input_metadata: if(platform, do: %{"platform" => platform}, else: %{})
        }

        weak_signals = [
          %{confidence: 0.9, type: :high_quality},
          %{confidence: 0.8, type: :trending}
        ]

        {insufficient, message} =
          EpistemicSafety.check_insufficient_signal(features, weak_signals, analysis_context)

        refute insufficient,
               "Should not have insufficient signal for platform: #{inspect(platform)}"

        assert is_nil(message)
      end
    end
  end

  describe "signal strength calculation with enhanced features" do
    test "properly calculates signal strength with content and platform added" do
      base_features = %{
        word_count: 50,
        hashtags: ["#ai", "#tech"],
        mentions: ["@user"],
        urls: ["https://example.com"]
      }

      # Without content/platform
      weak_signals = [%{confidence: 0.7}]

      {insufficient1, _} =
        EpistemicSafety.check_insufficient_signal(base_features, weak_signals)

      # With content/platform via context
      analysis_context = %{
        input_content: "Comprehensive content about AI and technology trends",
        input_metadata: %{"platform" => "linkedin"}
      }

      {insufficient2, _} =
        EpistemicSafety.check_insufficient_signal(base_features, weak_signals, analysis_context)

      # Should be less likely to be insufficient with added context
      if insufficient1 do
        refute insufficient2,
               "Adding content/platform context should improve signal strength"
      end
    end
  end
end
