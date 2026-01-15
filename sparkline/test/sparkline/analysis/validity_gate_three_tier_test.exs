defmodule Sparkline.Analysis.ValidityGateThreeTierTest do
  @moduledoc """
  Comprehensive test suite for three-tier ValidityGate classification system.

  Tests all three categories:
  - invalid_nonsense: HTTP 400/422, no credits, no analysis
  - valid_but_needs_more_context: HTTP 200, no credits, guidance message
  - valid_full_analysis: Full analysis with credit consumption
  """
  use ExUnit.Case, async: true
  alias Sparkline.Analysis.ValidityGate

  describe "three-tier classification system" do
    test "classifies mandatory test cases correctly" do
      # INVALID_NONSENSE ❌
      invalid_cases = [
        "qwfqwfqw afgegweg wfqwefqwe",
        "lknklndsgklfnsů\\d?",
        "asdfasdfasdf"
      ]

      for content <- invalid_cases do
        result = ValidityGate.classify_three_tier(content)
        assert result.classification == :invalid_nonsense
        assert result.confidence <= 0.3
        assert result.failure_code == :nonsensical
        assert result.warnings == []
      end

      # VALID_BUT_NEEDS_MORE_CONTEXT ⚠️
      needs_context_cases = [
        "help",
        "viral",
        "404",
        "Nice!",
        "Thoughts?"
      ]

      for content <- needs_context_cases do
        result = ValidityGate.classify_three_tier(content)

        assert result.classification == :valid_but_needs_more_context,
               "#{content} should be valid_but_needs_more_context but got #{result.classification}. Full result: #{inspect(result)}"

        assert result.confidence >= 0.6
        assert result.failure_code == nil
      end

      # VALID_FULL_ANALYSIS ✅
      full_analysis_cases = [
        "Launching today 🚀 It's your day!",
        "Niceboy ONE ring lets you pay anywhere.",
        "Ve spolupráci s mBank a Mastercard vám Niceboy přináší nejpohodlnější variantu placení..."
      ]

      for content <- full_analysis_cases do
        result = ValidityGate.classify_three_tier(content)

        assert result.classification == :valid_full_analysis,
               "#{content} should be valid_full_analysis but got #{result.classification}. Full result: #{inspect(result)}"

        assert result.confidence >= 0.7
        assert result.failure_code == nil
      end
    end
  end

  describe "invalid_nonsense classification" do
    test "detects keyboard mashing patterns" do
      keyboard_mash_cases = [
        "asfdasfasfasf",
        "qwertyasdfg",
        "hjkl;hjkl;hjkl",
        "zxcvbnm,./zxcvbnm"
      ]

      for content <- keyboard_mash_cases do
        result = ValidityGate.classify_three_tier(content)
        assert result.classification == :invalid_nonsense
        assert result.failure_code == :nonsensical
      end
    end

    test "detects repetitive patterns" do
      repetitive_cases = [
        "aaaaaaaaaa",
        "123123123123",
        "abababababab",
        "xoxoxoxoxoxo"
      ]

      for content <- repetitive_cases do
        result = ValidityGate.classify_three_tier(content)
        assert result.classification == :invalid_nonsense
        assert result.failure_code == :nonsensical
      end
    end

    test "detects content with no recognizable words" do
      no_words_cases = [
        "xzqvxzqv",
        "###%%%@@@",
        # Just emojis without context
        "😀😀😀😀😀😀😀😀😀😀",
        "1234567890!@#$%^&*()"
      ]

      for content <- no_words_cases do
        result = ValidityGate.classify_three_tier(content)

        assert result.classification == :invalid_nonsense,
               "#{content} should be invalid_nonsense but got #{result.classification}. Full result: #{inspect(result)}"

        assert result.failure_code == :nonsensical
      end
    end

    test "handles empty content" do
      result = ValidityGate.classify_three_tier("")
      assert result.classification == :invalid_nonsense
      assert result.confidence == 1.0
      assert result.failure_code == :nonsensical
      assert result.reason == "Empty content"
    end

    test "handles nil and non-string content" do
      result = ValidityGate.classify_three_tier(nil)
      assert result.classification == :invalid_nonsense
      assert result.confidence == 1.0
      assert result.failure_code == :nonsensical
    end
  end

  describe "valid_but_needs_more_context classification" do
    test "classifies short meaningful words" do
      short_meaningful = [
        "help",
        "test",
        "viral",
        "stats",
        "post",
        "analyze",
        "check",
        "score"
      ]

      for content <- short_meaningful do
        result = ValidityGate.classify_three_tier(content)
        assert result.classification == :valid_but_needs_more_context
        assert result.confidence >= 0.6
        assert result.failure_code == nil
      end
    end

    test "classifies short phrases" do
      short_phrases = [
        "Nice!",
        "Thoughts?",
        "What now?",
        "How much?",
        "When ready?",
        "Very cool",
        "Not bad"
      ]

      for content <- short_phrases do
        result = ValidityGate.classify_three_tier(content)
        assert result.classification == :valid_but_needs_more_context
        assert result.confidence >= 0.6
        assert result.failure_code == nil
      end
    end

    test "classifies questions and prompts" do
      questions = [
        "What do you think?",
        "How about this?",
        "Is this good?",
        "Can you help?",
        "What's next?"
      ]

      for content <- questions do
        result = ValidityGate.classify_three_tier(content)
        assert result.classification == :valid_but_needs_more_context
        assert result.confidence >= 0.6
        assert result.failure_code == nil
      end
    end

    test "provides helpful reason messages" do
      result = ValidityGate.classify_three_tier("help")
      assert String.contains?(result.reason, "context")
      assert String.contains?(result.reason, "analysis")
    end
  end

  describe "valid_full_analysis classification" do
    test "accepts multi-sentence content" do
      multi_sentences = [
        "This is a great product. It works very well.",
        "Launching today! Get your copy now. Limited time offer.",
        "Hello world. This is a test. Everything looks good."
      ]

      for content <- multi_sentences do
        result = ValidityGate.classify_three_tier(content)
        assert result.classification == :valid_full_analysis
        assert result.confidence >= 0.7
        assert result.failure_code == nil
      end
    end

    test "accepts long-form content" do
      long_content = """
      This is a comprehensive description of our new product launch.
      We've worked hard to create something truly special for our customers.
      The features include advanced analytics, real-time processing, and seamless integration.
      """

      result = ValidityGate.classify_three_tier(long_content)
      assert result.classification == :valid_full_analysis
      assert result.confidence >= 0.7
      assert result.failure_code == nil
    end

    test "accepts marketing content" do
      marketing_cases = [
        "Launching our new AI-powered analytics platform today!",
        "Special offer: Premium service at 50% discount",
        "Introducing the best solution for your business needs",
        "Limited time offer - buy now and save big",
        "Our customers love the new features we've added"
      ]

      for content <- marketing_cases do
        result = ValidityGate.classify_three_tier(content)

        assert result.classification == :valid_full_analysis,
               "Marketing content should be valid_full_analysis: #{content}"

        assert result.confidence >= 0.7
        assert result.failure_code == nil
      end
    end

    test "accepts multilingual content" do
      multilingual_cases = [
        "Ve spolupráci s mBank a Mastercard vám Niceboy přináší nejpohodlnější variantu placení",
        "Hola mundo! Este es un mensaje en español para nuestros usuarios",
        "Bonjour! Nous lançons aujourd'hui notre nouvelle plateforme"
      ]

      for content <- multilingual_cases do
        result = ValidityGate.classify_three_tier(content)
        assert result.classification == :valid_full_analysis
        assert result.confidence >= 0.7
        assert result.failure_code == nil
      end
    end

    test "accepts branded content with special characters" do
      branded_cases = [
        "Niceboy ONE™ - The smartest payment ring",
        "© 2024 TechCorp Ltd. All rights reserved.",
        "iPhone® 15 Pro Max available now",
        "Microsoft® Azure™ cloud platform"
      ]

      for content <- branded_cases do
        result = ValidityGate.classify_three_tier(content)
        assert result.classification == :valid_full_analysis
        assert result.confidence >= 0.7
        assert result.failure_code == nil
      end
    end

    test "never rejects content due to low variety" do
      # Repetitive but meaningful marketing content
      repetitive_marketing = """
      Buy now, buy now, buy now! Special deal today.
      Sale sale sale - everything must go!
      Best price, best price, best service guaranteed.
      """

      result = ValidityGate.classify_three_tier(repetitive_marketing)
      assert result.classification == :valid_full_analysis
      # May have low_variety warning but NOT rejected
      assert result.failure_code == nil
    end

    test "handles mixed language content correctly" do
      mixed_language = "Hello! Jak se máš? Comment ça va? ¿Cómo estás?"

      result = ValidityGate.classify_three_tier(mixed_language)
      assert result.classification == :valid_full_analysis
      assert result.confidence >= 0.7
      assert result.failure_code == nil
    end
  end

  describe "edge cases and corner cases" do
    test "handles content with only emojis plus text" do
      emoji_text = "🚀 Launching today! 🎉 Great news! 💯 Perfect score!"

      result = ValidityGate.classify_three_tier(emoji_text)
      assert result.classification == :valid_full_analysis
      assert result.confidence >= 0.7
    end

    test "handles numbers and codes in context" do
      codes_in_context = "Error 404 not found - please check the URL and try again"

      result = ValidityGate.classify_three_tier(codes_in_context)
      assert result.classification == :valid_full_analysis
      assert result.confidence >= 0.7
    end

    test "handles URLs and technical content" do
      technical_content = "POST /api/v1/analyze with JSON payload {\"content\": \"sample\"}"

      result = ValidityGate.classify_three_tier(technical_content)
      assert result.classification == :valid_full_analysis
      assert result.confidence >= 0.7
    end

    test "confidence levels are within required ranges" do
      # Invalid nonsense: confidence ≤ 0.3
      invalid_result = ValidityGate.classify_three_tier("qwfqwfqw")
      assert invalid_result.confidence <= 0.3

      # Needs context: confidence ≥ 0.6
      context_result = ValidityGate.classify_three_tier("help")
      assert context_result.confidence >= 0.6

      # Full analysis: confidence ≥ 0.7
      full_result = ValidityGate.classify_three_tier("This is a comprehensive test message.")
      assert full_result.confidence >= 0.7
    end

    test "JSON output format compliance" do
      result = ValidityGate.classify_three_tier("test content")

      # Must have exact required keys
      assert Map.has_key?(result, :classification)
      assert Map.has_key?(result, :confidence)
      assert Map.has_key?(result, :failure_code)
      assert Map.has_key?(result, :warnings)
      assert Map.has_key?(result, :reason)

      # Classification must be one of three values
      assert result.classification in [
               :invalid_nonsense,
               :valid_but_needs_more_context,
               :valid_full_analysis
             ]

      # Confidence must be float between 0.0 and 1.0
      assert is_float(result.confidence)
      assert result.confidence >= 0.0 and result.confidence <= 1.0

      # Warnings must be list
      assert is_list(result.warnings)

      # Reason must be string
      assert is_binary(result.reason)
    end
  end

  describe "regression tests" do
    test "previously failing cases now work correctly" do
      # Cases that were false negatives before
      previously_false_negatives = [
        "Input lacks sufficient variety for analysis",
        "help me with this",
        "viral content ideas",
        "404 error troubleshooting"
      ]

      for content <- previously_false_negatives do
        result = ValidityGate.classify_three_tier(content)
        # Should NOT be invalid_nonsense
        refute result.classification == :invalid_nonsense,
               "#{content} should not be classified as nonsense"

        # Should be either needs_context or full_analysis
        assert result.classification in [:valid_but_needs_more_context, :valid_full_analysis]
      end
    end

    test "maintains rejection of true nonsense" do
      # These should still be rejected
      true_nonsense = [
        "asdfghjklzxcvbnm",
        "qwertyuiop[]asdf",
        "mxklsdmvklsdmvk",
        "aaaaaaaaaaaaaaaa"
      ]

      for content <- true_nonsense do
        result = ValidityGate.classify_three_tier(content)

        assert result.classification == :invalid_nonsense,
               "True nonsense should still be rejected: #{content}"
      end
    end
  end

  describe "integration with Input struct" do
    test "handles Input struct with content" do
      input = %Sparkline.Analysis.Input{content: "This is a test message", input_type: :text}

      result = ValidityGate.classify_three_tier(input)
      assert result.classification == :valid_but_needs_more_context
    end

    test "handles Input struct with image type" do
      input = %Sparkline.Analysis.Input{content: nil, input_type: :image}

      result = ValidityGate.classify_three_tier(input)
      assert result.classification == :valid_full_analysis
      assert result.reason == "Image content ready for analysis"
    end
  end
end
