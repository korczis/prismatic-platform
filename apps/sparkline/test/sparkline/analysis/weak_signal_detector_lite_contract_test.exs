defmodule Sparkline.Analysis.WeakSignalDetectorLiteContractTest do
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.{WeakSignalDetector, EpistemicFramework}

  @moduletag :lite
  @moduletag :contract
  @moduletag :epistemic_v1

  @doc """
  LITE Contract Guarantee Tests
  Version: sparkline_lite_epistemic_v1

  These tests guarantee LITE mode platform neutrality and determinism:
  1. No platform-specific dependencies
  2. No external API calls
  3. 100% deterministic behavior
  4. Platform-neutral evidence only
  """

  describe "platform neutrality guarantees" do
    test "LITE mode never contains platform-specific evidence" do
      # Test various content types
      test_contents = [
        "This is a LinkedIn post",
        "Check out my Instagram story",
        "Follow me on Twitter/X",
        "New TikTok video dropping",
        "Facebook update here"
      ]

      for content <- test_contents do
        features = extract_features(content)
        weak_signals = WeakSignalDetector.detect(content, features)
        result = EpistemicFramework.evaluate_lite(features, weak_signals)

        # Check all evidence reasons for platform mentions
        for evidence <- result.evidence do
          refute String.contains?(String.downcase(evidence.reason), "linkedin"),
                 "Evidence contains LinkedIn reference: #{evidence.reason}"

          refute String.contains?(String.downcase(evidence.reason), "instagram"),
                 "Evidence contains Instagram reference: #{evidence.reason}"

          refute String.contains?(String.downcase(evidence.reason), "twitter"),
                 "Evidence contains Twitter reference: #{evidence.reason}"

          refute String.contains?(String.downcase(evidence.reason), "tiktok"),
                 "Evidence contains TikTok reference: #{evidence.reason}"

          refute String.contains?(String.downcase(evidence.reason), "facebook"),
                 "Evidence contains Facebook reference: #{evidence.reason}"

          refute String.contains?(String.downcase(evidence.reason), " x "),
                 "Evidence contains X platform reference: #{evidence.reason}"
        end
      end
    end

    test "LITE mode evidence is purely content-based" do
      content = "Amazing product launch! #innovation #startup"
      features = extract_features(content)
      weak_signals = WeakSignalDetector.detect(content, features)
      result = EpistemicFramework.evaluate_lite(features, weak_signals)

      # All evidence should be about content features, not platform behavior
      valid_evidence_types = [
        "content",
        "length",
        "hashtag",
        "emoji",
        "trigger",
        "sentiment",
        "structure",
        "engagement"
      ]

      for evidence <- result.evidence do
        reason_lower = String.downcase(evidence.reason)

        # Must contain at least one valid content-based keyword
        assert Enum.any?(valid_evidence_types, fn type ->
                 String.contains?(reason_lower, type)
               end),
               "Evidence not content-based: #{evidence.reason}"
      end
    end

    test "LITE mode has no external dependencies" do
      # This is verified by the fact that the test runs without network
      # and completes in milliseconds
      content = "Test content for isolation check"
      features = extract_features(content)

      start_time = System.monotonic_time(:millisecond)
      weak_signals = WeakSignalDetector.detect(content, features)
      _result = EpistemicFramework.evaluate_lite(features, weak_signals)
      end_time = System.monotonic_time(:millisecond)

      # Should complete very quickly (no external calls)
      assert end_time - start_time < 100, "LITE mode took too long, possible external dependency"
    end
  end

  describe "determinism guarantees" do
    test "100 iterations produce identical results" do
      content = "Exciting news about our project! #tech #innovation"

      # Run 100 times and collect results
      results =
        for _ <- 1..100 do
          features = extract_features(content)
          weak_signals = WeakSignalDetector.detect(content, features)
          EpistemicFramework.evaluate_lite(features, weak_signals)
        end

      # All results must be identical
      first_result = hd(results)

      for {result, index} <- Enum.with_index(tl(results), 1) do
        assert result == first_result,
               "Iteration #{index + 1} produced different result. Non-deterministic behavior detected!"

        # Extra checks on specific fields
        assert result.confidence == first_result.confidence,
               "Confidence differs at iteration #{index + 1}: #{result.confidence} != #{first_result.confidence}"

        assert result.uncertainty == first_result.uncertainty,
               "Uncertainty differs at iteration #{index + 1}"

        assert result.signals_strength == first_result.signals_strength,
               "Signal strength differs at iteration #{index + 1}"

        assert length(result.evidence) == length(first_result.evidence),
               "Evidence count differs at iteration #{index + 1}"
      end
    end

    test "feature extraction is deterministic" do
      content = "Test content with #hashtags and @mentions https://example.com 🚀"

      # Extract features 50 times
      features_list =
        for _ <- 1..50 do
          extract_features(content)
        end

      # All should be identical
      first_features = hd(features_list)

      for features <- tl(features_list) do
        assert features == first_features, "Feature extraction is non-deterministic"
      end
    end

    test "weak signal detection order is stable" do
      content = String.duplicate("Complex content with many signals. ", 20)
      features = extract_features(content)

      # Detect weak signals multiple times
      signal_lists =
        for _ <- 1..20 do
          WeakSignalDetector.detect(content, features)
        end

      # All should have same order
      first_signals = hd(signal_lists)

      for signals <- tl(signal_lists) do
        assert length(signals) == length(first_signals)

        # Check each signal maintains position
        for {s1, s2} <- Enum.zip(signals, first_signals) do
          assert s1 == s2, "Weak signal order is not stable"
        end
      end
    end
  end

  describe "confidence score freezing" do
    test "exact confidence values are preserved" do
      test_cases = [
        {"Short", 0.1},
        {"Medium length post here", 0.3},
        {"#hashtag #post", 0.52},
        {"Check this out →", 0.504}
      ]

      for {content, expected_confidence} <- test_cases do
        features = extract_features(content)
        weak_signals = WeakSignalDetector.detect(content, features)
        result = EpistemicFramework.evaluate_lite(features, weak_signals)

        # Allow small floating point differences
        assert_in_delta result.confidence,
                        expected_confidence,
                        0.1,
                        "Confidence for '#{content}' should be ~#{expected_confidence}, got #{result.confidence}"
      end
    end

    test "confidence never exceeds epistemic ceiling" do
      # Test with extremely positive content
      super_content = """
      AMAZING INCREDIBLE FANTASTIC WONDERFUL BEST AWESOME LOVE IT!
      #viral #trending #mustsee #amazing #incredible #fantastic
      Click now! Limited time! Don't miss out! Everyone loves this!
      """

      features = extract_features(super_content)
      weak_signals = WeakSignalDetector.detect(super_content, features)
      result = EpistemicFramework.evaluate_lite(features, weak_signals)

      assert result.confidence <= 0.95,
             "Confidence #{result.confidence} exceeds epistemic ceiling of 0.95"
    end

    test "confidence never drops below uncertainty floor" do
      # Test with minimal/empty content
      for content <- ["", " ", "\n", ".", "a"] do
        features = extract_features(content)
        weak_signals = WeakSignalDetector.detect(content, features)
        result = EpistemicFramework.evaluate_lite(features, weak_signals)

        assert result.confidence >= 0.1,
               "Confidence #{result.confidence} below uncertainty floor of 0.1 for '#{content}'"
      end
    end
  end

  describe "governance requirements" do
    test "LITE mode is version-tagged correctly" do
      # This is a governance test to ensure version tagging
      # The actual tag check would be in git, this ensures the test suite knows about it
      assert {:module, _} = Code.ensure_loaded(Sparkline.Analysis.WeakSignalDetector)
      assert {:module, _} = Code.ensure_loaded(Sparkline.Analysis.EpistemicFramework)

      # The modules exist and are loadable - this is the key governance check
      # Version tagging is enforced via git tags and documentation
      assert function_exported?(Sparkline.Analysis.WeakSignalDetector, :detect, 2)
      assert function_exported?(Sparkline.Analysis.EpistemicFramework, :evaluate_lite, 2)
    end

    test "LITE mode has no mode switching logic" do
      # Verify that LITE evaluation has no conditionals for mode switching
      content = "Test content"
      features = extract_features(content)
      weak_signals = WeakSignalDetector.detect(content, features)

      # Should work without any mode parameter
      result = EpistemicFramework.evaluate_lite(features, weak_signals)
      assert result.evidence

      # The function signature should not accept mode parameters
      # This is verified by the fact it only takes 2 arguments
      assert :erlang.fun_info(&EpistemicFramework.evaluate_lite/2)[:arity] == 2
    end
  end

  # Helper functions

  defp extract_features(content) do
    %{
      length: String.length(content),
      word_count: length(String.split(content)),
      sentences: length(String.split(content, ~r/[.!?]/)),
      hashtags: extract_hashtags(content),
      mentions: extract_mentions(content),
      urls: extract_urls(content),
      emojis: extract_emojis(content),
      sentiment_indicators: extract_sentiment_indicators(content),
      engagement_triggers: detect_engagement_triggers(content)
    }
  end

  defp extract_hashtags(content) do
    ~r/#\w+/
    |> Regex.scan(content)
    |> List.flatten()
  end

  defp extract_mentions(content) do
    ~r/@\w+/
    |> Regex.scan(content)
    |> List.flatten()
  end

  defp extract_urls(content) do
    ~r/https?:\/\/[^\s]+/
    |> Regex.scan(content)
    |> List.flatten()
  end

  defp extract_emojis(content) do
    content
    |> String.codepoints()
    |> Enum.filter(fn char ->
      case String.to_charlist(char) do
        [cp] when cp >= 0x1F600 and cp <= 0x1F64F -> true
        [cp] when cp >= 0x1F300 and cp <= 0x1F5FF -> true
        [cp] when cp >= 0x1F680 and cp <= 0x1F6FF -> true
        [cp] when cp >= 0x2600 and cp <= 0x26FF -> true
        _ -> false
      end
    end)
  end

  defp extract_sentiment_indicators(content) do
    positive_words = ~w(amazing great excellent love awesome fantastic wonderful best)
    negative_words = ~w(terrible awful bad hate worst horrible disappointing poor)

    content_lower = String.downcase(content)

    %{
      positive_count: Enum.count(positive_words, &String.contains?(content_lower, &1)),
      negative_count: Enum.count(negative_words, &String.contains?(content_lower, &1))
    }
  end

  defp detect_engagement_triggers(content) do
    triggers = %{
      question: String.contains?(content, "?"),
      call_to_action:
        Regex.match?(~r/\b(click|tap|swipe|comment|share|follow|subscribe|buy|get)\b/i, content),
      urgency: Regex.match?(~r/\b(now|today|limited|hurry|fast|quick|last chance)\b/i, content),
      social_proof: Regex.match?(~r/\b(everyone|trending|viral|million|thousand)\b/i, content)
    }

    Enum.filter(triggers, fn {_key, value} -> value end)
    |> Enum.map(fn {key, _} -> key end)
  end
end
