defmodule Sparkline.Analysis.LLMTextClassifierTest do
  use ExUnit.Case, async: false
  alias Sparkline.Analysis.LLMTextClassifier

  describe "classify/1 with LLM disabled (fallback mode)" do
    setup do
      # Ensure no API key is set for fallback testing
      original_claude_key = System.get_env("CLAUDE_API_KEY")
      original_anthropic_key = System.get_env("ANTHROPIC_API_KEY")

      System.delete_env("CLAUDE_API_KEY")
      System.delete_env("ANTHROPIC_API_KEY")

      on_exit(fn ->
        if original_claude_key, do: System.put_env("CLAUDE_API_KEY", original_claude_key)
        if original_anthropic_key, do: System.put_env("ANTHROPIC_API_KEY", original_anthropic_key)
      end)

      :ok
    end

    test "classifies valid meaningful text" do
      valid_texts = [
        "This is a great product that I would recommend to anyone",
        "I love how this app makes my life easier",
        "The weather today is absolutely beautiful",
        "Can someone help me understand this concept better?",
        "Breaking news: Major announcement coming tomorrow"
      ]

      for text <- valid_texts do
        {:ok, result} = LLMTextClassifier.classify(text)

        assert result["valid"] == true, "Expected '#{text}' to be classified as valid"
        assert result["confidence"] >= 0.6, "Expected confidence >= 0.6 for valid text"
        assert is_nil(result["failure_code"]), "Valid text should have no failure code"
        assert is_binary(result["reason"]), "Should have a reason"
      end
    end

    test "classifies invalid gibberish text" do
      invalid_texts = [
        "qwfqwfqw afgegweg wfqwefqwe",
        "asfdasfasfasf",
        "blhbhlbkb",
        "zzzzzzzzzzz",
        "qqqqqqqqqq",
        "asdfasdfasdf",
        "qwertyqwerty",
        "hjklhjklhjkl"
      ]

      for text <- invalid_texts do
        {:ok, result} = LLMTextClassifier.classify(text)

        assert result["valid"] == false, "Expected '#{text}' to be classified as invalid"
        # Just check confidence is below valid threshold
        assert result["confidence"] < 0.6, "Expected confidence < 0.6 for gibberish"

        assert result["failure_code"] in ["nonsensical", "noise", "unclear_intent"],
               "Expected appropriate failure code for gibberish"

        assert is_binary(result["reason"]), "Should have a reason"
      end
    end

    test "classifies empty or too short text as invalid" do
      short_texts = [
        "",
        " ",
        "  \n  ",
        "a",
        "ab"
      ]

      for text <- short_texts do
        {:ok, result} = LLMTextClassifier.classify(text)

        assert result["valid"] == false, "Expected short text to be invalid"
        assert result["failure_code"] == "too_short", "Expected too_short failure code"
        assert is_binary(result["reason"]), "Should have a reason"
      end
    end

    test "classifies keyboard mashing patterns" do
      keyboard_patterns = [
        "qwerty",
        "asdfgh",
        "zxcvbn",
        "qweasd",
        "yuiop"
      ]

      for pattern <- keyboard_patterns do
        {:ok, result} = LLMTextClassifier.classify(pattern)

        assert result["valid"] == false, "Expected keyboard pattern '#{pattern}' to be invalid"

        assert result["failure_code"] in ["nonsensical", "noise", "unclear_intent"],
               "Expected appropriate failure code for keyboard patterns"
      end
    end

    test "classifies repetitive patterns as invalid" do
      repetitive_texts = [
        "abcabcabc",
        "123123123",
        "aaaaaaaaaa",
        "lololololo"
      ]

      for text <- repetitive_texts do
        {:ok, result} = LLMTextClassifier.classify(text)

        assert result["valid"] == false, "Expected repetitive text '#{text}' to be invalid"

        assert result["failure_code"] in ["noise", "nonsensical"],
               "Expected noise or nonsensical failure code for repetitive text"
      end
    end

    test "handles mixed valid and invalid content conservatively" do
      mixed_texts = [
        # Some valid words with gibberish
        "hello qwfqwfqw world",
        # Mixed content
        "the asdfasdf is good",
        # Starts with repetition
        "qqqq nice day"
      ]

      for text <- mixed_texts do
        {:ok, result} = LLMTextClassifier.classify(text)

        # Conservative approach: uncertain cases should be marked invalid
        if result["confidence"] < 0.6 do
          assert result["valid"] == false,
                 "Uncertain mixed content should be conservatively marked as invalid"
        end
      end
    end

    test "returns error for non-string input" do
      invalid_inputs = [
        nil,
        123,
        %{text: "hello"},
        ["hello"],
        :atom
      ]

      for input <- invalid_inputs do
        assert {:error, :invalid_input} = LLMTextClassifier.classify(input)
      end
    end
  end

  describe "classify/1 with mock LLM response" do
    @moduletag :integration

    test "integrates with Claude API when available" do
      # This test would require mocking the Req.post call
      # For now, we'll skip it unless we have a test API key
      api_key = System.get_env("CLAUDE_API_KEY_TEST")

      if api_key do
        System.put_env("CLAUDE_API_KEY", api_key)

        {:ok, result} = LLMTextClassifier.classify("This is a meaningful sentence for testing")

        assert result["valid"] == true
        assert result["confidence"] >= 0.6
        assert is_nil(result["failure_code"])
        assert is_binary(result["reason"])
      else
        # Skip test if no test API key available
        :ok
      end
    end

    test "handles API failures gracefully with fallback" do
      # Set a fake API key to trigger API call attempt
      System.put_env("CLAUDE_API_KEY", "fake_key_for_testing")

      # The API call will fail but should fallback to heuristic classification
      {:ok, result} = LLMTextClassifier.classify("This is a test sentence")

      # Should get a result even with API failure
      assert is_boolean(result["valid"])
      assert is_float(result["confidence"]) or is_integer(result["confidence"])
      assert is_binary(result["reason"])

      System.delete_env("CLAUDE_API_KEY")
    end
  end

  describe "edge cases" do
    setup do
      # Use fallback mode for predictable testing
      System.delete_env("CLAUDE_API_KEY")
      System.delete_env("ANTHROPIC_API_KEY")
      :ok
    end

    test "handles unicode and special characters" do
      texts = [
        # Mixed languages
        "Hello 世界! This is a test.",
        # Accented characters
        "Café résumé naïve",
        # Symbols and emoji
        "Price: $99.99 🎉",
        # Special formats
        "Email: test@example.com"
      ]

      for text <- texts do
        {:ok, result} = LLMTextClassifier.classify(text)
        assert is_map(result)
        assert Map.has_key?(result, "valid")
        assert Map.has_key?(result, "confidence")
      end
    end

    test "handles very long text by truncating" do
      long_text = String.duplicate("This is a sentence. ", 1000)

      {:ok, result} = LLMTextClassifier.classify(long_text)

      assert result["valid"] == true
      assert result["confidence"] >= 0.6
    end

    test "handles text with only punctuation or symbols" do
      symbol_texts = [
        "!!!!!!",
        "??????",
        "...",
        "@#$%^&*",
        "----"
      ]

      for text <- symbol_texts do
        {:ok, result} = LLMTextClassifier.classify(text)

        # These should generally be classified as invalid
        assert result["valid"] == false
        assert result["failure_code"] in ["nonsensical", "noise", "unclear_intent"]
      end
    end

    test "handles mixed-case gibberish" do
      mixed_gibberish = [
        "QwFqWfQw AfGeGwEg",
        "AsFdAsFaSfAsF",
        "BlHbHlBkB"
      ]

      for text <- mixed_gibberish do
        {:ok, result} = LLMTextClassifier.classify(text)

        assert result["valid"] == false
        assert result["failure_code"] in ["nonsensical", "noise", "unclear_intent"]
      end
    end
  end

  describe "confidence thresholds" do
    setup do
      System.delete_env("CLAUDE_API_KEY")
      System.delete_env("ANTHROPIC_API_KEY")
      :ok
    end

    test "applies conservative thresholds correctly" do
      # Test that confidence thresholds are applied
      test_cases = [
        {"This is definitely meaningful text", :valid, 0.6},
        {"qwfqwfqw afgegweg", :invalid, 0.3},
        {"", :invalid, 0.1}
      ]

      for {text, expected_validity, threshold} <- test_cases do
        {:ok, result} = LLMTextClassifier.classify(text)

        case expected_validity do
          :valid ->
            assert result["valid"] == true

            assert result["confidence"] >= threshold,
                   "Expected confidence >= #{threshold} for valid text '#{text}'"

          :invalid ->
            assert result["valid"] == false
            # For invalid text, just check that confidence is below valid threshold
            assert result["confidence"] < 0.6,
                   "Expected confidence < 0.6 for invalid text '#{text}', got #{result["confidence"]}"
        end
      end
    end
  end
end
