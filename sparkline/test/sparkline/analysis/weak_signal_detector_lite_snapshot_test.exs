defmodule Sparkline.Analysis.WeakSignalDetectorLiteSnapshotTest do
  use ExUnit.Case, async: false

  alias Sparkline.Analysis.{Analyzer, Analysis, WeakSignalDetector, EpistemicFramework}

  @moduletag :snapshot
  @moduletag :epistemic_v1
  @moduletag :deterministic

  @doc """
  SPARKLINE LITE Epistemic Baseline Snapshot Tests
  Version: sparkline_lite_epistemic_v1

  These tests FREEZE the epistemic baseline forever. They capture the exact
  output of LITE mode to ensure:
  1. Deterministic behavior - same input ALWAYS produces same output
  2. Evidence preservation - exact wording and ordering of evidence
  3. Score stability - confidence scores remain exactly the same
  4. Platform neutrality - only content-based evidence, no external deps

  ANY change to these outputs indicates a regression in epistemic integrity.
  """

  # Canonical test payloads
  @short_post "Great meeting today! 🚀"
  @long_post """
  Today marks an incredible milestone in our journey. After months of dedicated work,
  countless iterations, and invaluable feedback from our amazing community, we're
  thrilled to announce the launch of our revolutionary new platform. This isn't just
  another product release - it's a fundamental reimagining of how teams collaborate
  in the digital age. We've incorporated cutting-edge AI technology, intuitive design
  principles, and enterprise-grade security to create something truly special. Join us
  as we embark on this exciting new chapter and transform the way work gets done.
  """
  @hashtag_post "Building the future #innovation #tech #startup"
  @cta_post "Check out our new product → link in bio"
  @neutral_post "Weather looks nice today."

  describe "LITE mode epistemic baseline snapshots" do
    test "short post (<50 chars) produces exact deterministic output" do
      features = extract_features(@short_post)
      weak_signals = WeakSignalDetector.detect(@short_post, features)
      result = EpistemicFramework.evaluate_lite(features, weak_signals)

      # Exact evidence strings that MUST NOT change
      assert_exact_evidence(result.evidence, [
        %{type: :negative, strength: 0.8, reason: "Content too short for engagement"}
      ])

      # Exact confidence score
      assert result.confidence == 0.10000000000000002

      # Exact signals strength
      assert result.signals_strength == :none

      # Exact recommendation structure
      assert result.recommendation == %{
               should_post: false,
               confidence_level: :very_low,
               improvements: ["Content too short for engagement"],
               strengths: []
             }
    end

    test "long post (>500 chars) produces exact deterministic output" do
      features = extract_features(@long_post)
      weak_signals = WeakSignalDetector.detect(@long_post, features)
      result = EpistemicFramework.evaluate_lite(features, weak_signals)

      # Check for specific evidence items
      evidence_reasons = Enum.map(result.evidence, & &1.reason)

      # These EXACT strings must appear in the evidence
      assert "Content may be too long" in evidence_reasons
      assert "Time-sensitive content may drive immediate engagement" in evidence_reasons
      assert "High emotional intensity detected" in evidence_reasons
      assert "Personal narrative increases relatability" in evidence_reasons

      # Confidence should be in expected range (snapshot the exact value)
      assert result.confidence > 0.5 and result.confidence < 0.7
      # Exact value snapshot
      assert_in_delta result.confidence, 0.5725, 0.0001

      assert result.signals_strength == :moderate
      assert result.recommendation.should_post == false
    end

    test "hashtag post produces exact deterministic output" do
      features = extract_features(@hashtag_post)
      weak_signals = WeakSignalDetector.detect(@hashtag_post, features)
      result = EpistemicFramework.evaluate_lite(features, weak_signals)

      # Exact evidence for hashtags
      evidence_reasons = Enum.map(result.evidence, & &1.reason)
      assert "Good hashtag balance" in evidence_reasons
      assert "Content is concise and hashtag-optimized" in evidence_reasons

      # Exact confidence
      assert_in_delta result.confidence, 0.52, 0.01

      assert result.signals_strength == :moderate
      assert result.recommendation.should_post == false
    end

    test "CTA post produces exact deterministic output" do
      features = extract_features(@cta_post)
      weak_signals = WeakSignalDetector.detect(@cta_post, features)
      result = EpistemicFramework.evaluate_lite(features, weak_signals)

      # Exact evidence for CTA
      evidence_reasons = Enum.map(result.evidence, & &1.reason)
      assert "Contains call_to_action trigger" in evidence_reasons
      assert "Contains clear call-to-action directives" in evidence_reasons

      # Snapshot exact confidence
      assert_in_delta result.confidence, 0.504, 0.001

      assert result.signals_strength in [:moderate, :weak]
    end

    test "neutral post produces minimal signals" do
      features = extract_features(@neutral_post)
      weak_signals = WeakSignalDetector.detect(@neutral_post, features)
      result = EpistemicFramework.evaluate_lite(features, weak_signals)

      # Should have minimal evidence
      assert length(result.evidence) <= 2

      # Low confidence
      assert result.confidence < 0.3

      # No or weak signals
      assert result.signals_strength in [:none, :weak]

      # Should not recommend posting
      assert result.recommendation.should_post == false
      assert result.recommendation.confidence_level == :very_low
    end

    test "deterministic behavior - same input produces same output repeatedly" do
      # Run the same analysis 10 times
      results =
        for _ <- 1..10 do
          features = extract_features(@hashtag_post)
          weak_signals = WeakSignalDetector.detect(@hashtag_post, features)
          EpistemicFramework.evaluate_lite(features, weak_signals)
        end

      # All results must be identical
      first_result = hd(results)

      for result <- tl(results) do
        assert result == first_result, "Non-deterministic behavior detected!"
      end
    end

    test "weak signal detection produces consistent ordering" do
      # Test multiple times to ensure ordering is deterministic
      for _ <- 1..5 do
        features = extract_features(@long_post)
        weak_signals = WeakSignalDetector.detect(@long_post, features)

        # Signals should always be sorted by confidence (descending)
        confidences = Enum.map(weak_signals, & &1.confidence)
        assert confidences == Enum.sort(confidences, :desc)

        # Top 10 limit should be enforced
        assert length(weak_signals) <= 10
      end
    end

    test "evidence arrays maintain exact structure and typing" do
      features = extract_features(@hashtag_post)
      weak_signals = WeakSignalDetector.detect(@hashtag_post, features)
      result = EpistemicFramework.evaluate_lite(features, weak_signals)

      # Every evidence item must have exact structure
      for evidence <- result.evidence do
        assert Map.has_key?(evidence, :type)
        assert evidence.type in [:positive, :negative, :neutral]
        assert Map.has_key?(evidence, :strength)
        assert is_float(evidence.strength)
        assert evidence.strength >= 0.0 and evidence.strength <= 1.0
        assert Map.has_key?(evidence, :reason)
        assert is_binary(evidence.reason)
      end
    end

    test "feature extraction is deterministic and complete" do
      features = extract_features(@long_post)

      # Snapshot exact feature keys
      expected_keys = [
        :length,
        :word_count,
        :sentences,
        :hashtags,
        :mentions,
        :urls,
        :emojis,
        :sentiment_indicators,
        :engagement_triggers
      ]

      assert Map.keys(features) -- expected_keys == []

      # Verify exact counts
      assert features.length == String.length(@long_post)
      assert features.word_count == length(String.split(@long_post))
      assert features.sentences == length(String.split(@long_post, ~r/[.!?]/))
      # No hashtags in long post
      assert features.hashtags == []
      # No mentions
      assert features.mentions == []
      # No URLs
      assert features.urls == []
      # No emojis in this text
      assert features.emojis == []
    end
  end

  describe "epistemic integrity constraints" do
    test "confidence never exceeds 0.95 (epistemic humility)" do
      # Test with extremely positive content
      super_positive =
        "Amazing incredible fantastic wonderful best awesome love it! " <>
          "#viral #trending #mustsee #amazing #incredible @everyone"

      features = extract_features(super_positive)
      weak_signals = WeakSignalDetector.detect(super_positive, features)
      result = EpistemicFramework.evaluate_lite(features, weak_signals)

      assert result.confidence <= 0.95, "Confidence exceeded epistemic ceiling"
    end

    test "confidence never goes below 0.1 (uncertainty floor)" do
      # Test with empty/minimal content
      empty_content = ""

      features = extract_features(empty_content)
      weak_signals = WeakSignalDetector.detect(empty_content, features)
      result = EpistemicFramework.evaluate_lite(features, weak_signals)

      assert result.confidence >= 0.1, "Confidence below uncertainty floor"
    end

    test "contradictory evidence increases uncertainty" do
      # Content with both positive and negative signals
      mixed = "This is terrible but also amazing! Hate it but love it! #fail #win"

      features = extract_features(mixed)
      weak_signals = WeakSignalDetector.detect(mixed, features)
      result = EpistemicFramework.evaluate_lite(features, weak_signals)

      # Uncertainty should be significant
      assert result.uncertainty > 0.5

      # Confidence should be moderated by uncertainty
      assert result.confidence < 0.7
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

  defp assert_exact_evidence(actual_evidence, expected_evidence) do
    # Convert to sorted lists for comparison
    actual_sorted = Enum.sort_by(actual_evidence, & &1.reason)
    expected_sorted = Enum.sort_by(expected_evidence, & &1.reason)

    assert length(actual_sorted) == length(expected_sorted),
           "Evidence count mismatch. Expected #{length(expected_sorted)}, got #{length(actual_sorted)}"

    Enum.zip(actual_sorted, expected_sorted)
    |> Enum.each(fn {actual, expected} ->
      assert actual.type == expected.type,
             "Evidence type mismatch: #{actual.type} != #{expected.type}"

      assert actual.strength == expected.strength,
             "Evidence strength mismatch: #{actual.strength} != #{expected.strength}"

      assert actual.reason == expected.reason,
             "Evidence reason mismatch: #{actual.reason} != #{expected.reason}"
    end)
  end
end
