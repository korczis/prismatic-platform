defmodule Sparkline.Analysis.ValidityGateTest do
  @moduledoc """
  Comprehensive test suite for ValidityGate input validation.

  Tests all layers of validation and edge cases to ensure
  bulletproof protection against invalid inputs.
  """

  use ExUnit.Case, async: true
  alias Sparkline.Analysis.{Input, ValidityGate}

  describe "deterministic validation layer" do
    test "rejects empty content" do
      assert {:invalid, error} = ValidityGate.validate("")
      assert error.failure_code == :empty
      assert error.layer == :deterministic
      assert error.confidence == 1.0
    end

    test "rejects whitespace-only content" do
      assert {:invalid, error} = ValidityGate.validate("   \t\n  ")
      assert error.failure_code == :empty
      assert error.layer == :deterministic
    end

    test "rejects content too short" do
      assert {:invalid, error} = ValidityGate.validate("hi")
      assert error.failure_code == :too_short
      assert error.layer == :deterministic
      assert error.confidence == 1.0
    end

    test "rejects keyboard mashing patterns" do
      test_cases = [
        "asdfasdfasdf",
        "qwertyqwerty",
        "zxcvzxcvzxcv",
        "qwerasdfzxcv",
        "12345123451234"
      ]

      for content <- test_cases do
        assert {:invalid, error} = ValidityGate.validate(content)
        assert error.failure_code == :keyboard_mash
        assert error.layer == :deterministic
      end
    end

    test "rejects highly repetitive content" do
      test_cases = [
        "aaaaaaaaaaaaa",
        "bbbbbbbbbbbb",
        "111111111111",
        "xxxxxxxxxxxxxxxxx"
      ]

      for content <- test_cases do
        assert {:invalid, error} = ValidityGate.validate(content)
        assert error.failure_code == :repetitive
        assert error.layer == :deterministic
      end
    end

    test "rejects escape sequences" do
      test_cases = [
        "\\n\\t\\r\\n",
        "\\x41\\x42\\x43",
        "\\u0041\\u0042",
        "\\\\\\\\\\\\",
        "\\d\\w\\s"
      ]

      for content <- test_cases do
        assert {:invalid, error} = ValidityGate.validate(content)
        assert error.failure_code in [:escape_sequences, :too_short, :noise]
      end
    end

    test "rejects low character diversity" do
      assert {:invalid, error} = ValidityGate.validate("abababababab")
      assert error.failure_code in [:noise, :keyboard_mash]
    end
  end

  describe "heuristic validation layer" do
    test "rejects content without recognizable words" do
      test_cases = [
        "xqz vfg bhj mkl",
        "zzzxxx qqq ppp",
        # No vowels
        "bcdfghjklmnpqrstvwxyz"
      ]

      for content <- test_cases do
        result = ValidityGate.validate(content)
        assert {:invalid, _error} = result
      end
    end

    test "rejects random gibberish" do
      test_cases = [
        "fg hjk lm np qrs tuv wx yz",
        "abc def ghi jkl mno pqr",
        "zzz xxx ccc vvv bbb nnn mmm"
      ]

      for content <- test_cases do
        result = ValidityGate.validate(content)
        assert {:invalid, _error} = result
      end
    end

    test "rejects malformed encoding" do
      # Note: Some of these may be caught by earlier layers
      test_cases = [
        # Null byte
        "test\x00content",
        # DEL character
        "data\x7Fmore",
        # Replacement character
        "text�replacement"
      ]

      for content <- test_cases do
        result = ValidityGate.validate(content)
        # Should be invalid (may be caught by different layers)
        assert {:invalid, _} = result
      end
    end
  end

  describe "valid content acceptance" do
    test "accepts meaningful sentences" do
      valid_cases = [
        "This is a valid sentence with meaning.",
        "Machine learning revolutionizes data analysis.",
        "The quick brown fox jumps over the lazy dog.",
        "AI-powered content optimization platform launched today!",
        "How can we improve user engagement on social media?"
      ]

      for content <- valid_cases do
        assert {:ok, :valid} = ValidityGate.validate(content)
      end
    end

    test "accepts short but meaningful content" do
      valid_cases = [
        "Hello world!",
        "Great work team!",
        "Launch day!",
        "New feature released"
      ]

      for content <- valid_cases do
        assert {:ok, :valid} = ValidityGate.validate(content)
      end
    end

    test "accepts content with emojis and special characters" do
      valid_cases = [
        "🚀 Launching our new product today!",
        "Amazing results! 📈 Growth exceeded 200%",
        "Check out our @company #innovation",
        "Visit us at https://example.com"
      ]

      for content <- valid_cases do
        assert {:ok, :valid} = ValidityGate.validate(content)
      end
    end

    test "accepts multi-language content" do
      valid_cases = [
        # French
        "Bonjour le monde!",
        # Spanish
        "Hola mundo!",
        # German
        "Hallo Welt!",
        # English + Japanese
        "Hello world! こんにちは"
      ]

      for content <- valid_cases do
        assert {:ok, :valid} = ValidityGate.validate(content)
      end
    end
  end

  describe "edge cases" do
    test "handles the specific example: lknklndsgklfnsů\\d?" do
      assert {:invalid, error} = ValidityGate.validate("lknklndsgklfnsů\\d?")
      assert error.failure_code in [:unclear_intent, :random_characters, :noise]
      assert error.confidence > 0.7
    end

    test "handles mixed valid and invalid patterns" do
      # Mostly gibberish with one valid word
      assert {:invalid, _} = ValidityGate.validate("asdf hello qwerty")

      # Valid start but ends in gibberish
      assert {:invalid, _} = ValidityGate.validate("This is asdfqwerty")

      # Short valid phrase should pass
      assert {:ok, :valid} = ValidityGate.validate("This is valid")
    end

    test "handles borderline cases appropriately" do
      # Just at minimum length with meaning
      assert {:ok, :valid} = ValidityGate.validate("Valid text")

      # Just below minimum length
      assert {:invalid, error} = ValidityGate.validate("Short")
      assert error.failure_code == :too_short

      # Repetitive but with some variety
      assert {:invalid, _} = ValidityGate.validate("ababababcdcd")
    end
  end

  describe "Input struct integration" do
    test "validates Input with text content" do
      input = %Input{
        content: "This is valid content for analysis",
        input_type: :text,
        platform: "x"
      }

      assert {:ok, :valid} = ValidityGate.validate(input)
    end

    test "validates Input with invalid content" do
      input = %Input{
        content: "asdfasdfasdf",
        input_type: :text,
        platform: "x"
      }

      assert {:invalid, error} = ValidityGate.validate(input)
      assert error.failure_code == :keyboard_mash
    end

    test "skips validation for image-only input" do
      input = %Input{
        content: nil,
        input_type: :image,
        image_url: "https://example.com/image.jpg",
        platform: "instagram"
      }

      assert {:ok, :valid} = ValidityGate.validate(input)
    end

    test "validates combined input (text + image)" do
      input = %Input{
        content: "Check out this image!",
        input_type: :combined,
        image_url: "https://example.com/image.jpg",
        platform: "instagram"
      }

      assert {:ok, :valid} = ValidityGate.validate(input)
    end
  end

  describe "error formatting" do
    test "formats error for API response" do
      {:invalid, error} = ValidityGate.validate("asdfasdf")
      formatted = ValidityGate.format_error(error)

      assert formatted.code == "invalid_content"
      assert formatted.message =~ "keyboard"
      assert formatted.details.failure_code == :keyboard_mash
      assert formatted.details.suggestion =~ "real content"
      assert formatted.details.validation_layer == :deterministic
    end

    test "provides helpful suggestions for each failure type" do
      test_cases = [
        {"", :empty, "provide actual content"},
        {"hi", :too_short, "more descriptive"},
        {"asdfasdf", :keyboard_mash, "random keystrokes"},
        {"aaaaaaa", :repetitive, "repeated characters"},
        {"abcdefg", :noise, "actual words"}
      ]

      for {content, expected_code, suggestion_pattern} <- test_cases do
        {:invalid, error} = ValidityGate.validate(content)
        formatted = ValidityGate.format_error(error)

        assert error.failure_code == expected_code
        assert formatted.details.suggestion =~ suggestion_pattern
      end
    end
  end

  describe "performance characteristics" do
    test "deterministic validation is fast" do
      content = "This is a valid sentence for testing performance."

      {time, result} =
        :timer.tc(fn ->
          ValidityGate.validate(content)
        end)

      assert {:ok, :valid} = result
      # Should complete in under 1ms
      assert time < 1000
    end

    test "handles large valid content efficiently" do
      # Generate a large valid text
      content =
        Enum.join(
          for _ <- 1..100 do
            "This is a valid sentence with meaningful content. "
          end
        )

      {time, result} =
        :timer.tc(fn ->
          ValidityGate.validate(content)
        end)

      assert {:ok, :valid} = result
      # Should still be fast even with large content
      assert time < 5000
    end
  end

  describe "LLM classifier trigger conditions" do
    test "example of suspicion score calculation" do
      # This would only trigger LLM if suspicion > 0.5
      # Short content adds suspicion
      short_content = "maybe valid"

      # In production, this might trigger LLM
      result = ValidityGate.validate(short_content)

      # But with current implementation, short valid text passes
      assert {:ok, :valid} = result
    end
  end
end
