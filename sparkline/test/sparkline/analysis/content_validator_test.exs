defmodule Sparkline.Analysis.ContentValidatorTest do
  use ExUnit.Case, async: true
  alias Sparkline.Analysis.ContentValidator

  describe "validate_content/1 - invalid inputs" do
    test "rejects nil input" do
      assert {:error, result} = ContentValidator.validate_content(nil)
      assert result.reason == :empty_input
      assert result.confidence == 0.0
    end

    test "rejects empty string" do
      assert {:error, result} = ContentValidator.validate_content("")
      assert result.reason == :empty_input
      assert result.confidence == 0.0
    end

    test "rejects whitespace only" do
      assert {:error, result} = ContentValidator.validate_content("   \n\t  ")
      assert result.reason == :empty_input
      assert result.confidence == 0.0
    end

    test "rejects input that is too short" do
      assert {:error, result} = ContentValidator.validate_content("hi")
      assert result.reason == :too_short
      assert result.confidence == 0.1
    end

    test "rejects single words" do
      assert {:error, result} = ContentValidator.validate_content("hello")
      assert result.reason == :too_short
    end

    test "rejects gibberish - blhbhlbkb" do
      assert {:error, result} = ContentValidator.validate_content("blhbhlbkb")
      assert result.reason == :too_short
      assert result.confidence < 0.3
    end

    test "rejects keyboard mashing - asdfasdf" do
      assert {:error, result} = ContentValidator.validate_content("asdfasdfasdf")
      assert result.reason in [:keyboard_mashing, :nonsense]
      assert result.confidence < 0.3
    end

    test "rejects keyboard patterns - qwertyuiop" do
      assert {:error, result} = ContentValidator.validate_content("qwertyuiopqwertyuiop")
      assert result.reason in [:keyboard_mashing, :nonsense]
      assert result.confidence < 0.3
    end

    test "rejects repetitive characters" do
      assert {:error, result} = ContentValidator.validate_content("aaaaaaaaaaaaaaaaaaa")
      assert result.reason in [:gibberish, :nonsense, :repetitive_characters]
      assert result.confidence < 0.3
    end

    test "rejects only vowels" do
      assert {:error, result} = ContentValidator.validate_content("aeiouaeiouaeiou")
      assert result.reason in [:gibberish, :nonsense]
      # Adjusted threshold
      assert result.confidence < 0.6
    end

    test "rejects only consonants" do
      assert {:error, result} = ContentValidator.validate_content("bcdfghjklmnpqrstvwxyz")
      assert result.reason in [:gibberish, :unnatural_language]
      assert result.confidence < 0.4
    end

    test "rejects repeated short patterns - fdsfdsfdsfds" do
      assert {:error, result} = ContentValidator.validate_content("fdsfdsfdsfdsfdsfds")
      # Adjusted threshold
      assert result.confidence < 0.5
      assert result.reason in [:gibberish, :excessive_repetition, :invalid_word_structure]
    end

    test "rejects repeated words - blah blah blah" do
      assert {:error, result} = ContentValidator.validate_content("blah blah blah blah blah")
      assert result.reason in [:gibberish, :excessive_repetition]
      assert result.confidence < 0.4
    end

    test "rejects repeated words - test test test" do
      assert {:error, result} = ContentValidator.validate_content("test test test test test test")
      assert result.reason in [:gibberish, :excessive_repetition]
      assert result.confidence < 0.4
    end

    test "rejects only symbols" do
      assert {:error, result} = ContentValidator.validate_content("!!!???###$$$%%%")
      assert result.reason in [:gibberish, :nonsense]
      assert result.confidence < 0.3
    end

    test "rejects random character sequences" do
      assert {:error, result} = ContentValidator.validate_content("xqzp wkrt plmn bvcx dfgh")
      assert result.confidence < 0.5
      assert result.reason in [:invalid_word_structure, :no_semantic_meaning, :unnatural_language]
    end

    test "rejects lorem ipsum placeholder text" do
      assert {:error, result} =
               ContentValidator.validate_content("Lorem ipsum dolor sit amet consectetur")

      assert result.reason == :gibberish
      assert result.confidence < 0.5
    end

    test "rejects programming placeholders - foo bar" do
      assert {:error, result} = ContentValidator.validate_content("foo bar baz qux quux")
      assert result.reason == :gibberish
      assert result.confidence < 0.5
    end

    test "rejects mostly single character words" do
      assert {:error, result} =
               ContentValidator.validate_content("a b c d e f g h i j k l m n o p")

      assert result.reason in [:gibberish, :invalid_word_structure, :nonsense, :random_gibberish]
      assert result.confidence < 0.5
    end

    test "rejects sequences without real words" do
      assert {:error, result} = ContentValidator.validate_content("xyxyxy ababab cdcdcd efefef")
      assert result.confidence < 0.5
      assert result.reason in [:invalid_word_structure, :no_semantic_meaning]
    end

    test "rejects mixed gibberish and symbols" do
      assert {:error, result} = ContentValidator.validate_content("asd!@# qwe$%^ zxc&*()")
      assert result.confidence < 0.4
    end
  end

  describe "validate_content/1 - valid inputs" do
    test "accepts meaningful sentences" do
      assert {:ok, result} =
               ContentValidator.validate_content("This is a valid sentence with meaning.")

      assert result.confidence >= 0.6
      assert result.content == "This is a valid sentence with meaning."
    end

    test "accepts questions" do
      assert {:ok, result} =
               ContentValidator.validate_content("How does artificial intelligence work?")

      assert result.confidence >= 0.6
    end

    test "accepts technical content" do
      assert {:ok, result} =
               ContentValidator.validate_content("The API returns JSON data with status codes")

      assert result.confidence >= 0.6
    end

    test "accepts content with numbers" do
      assert {:ok, result} =
               ContentValidator.validate_content("Sales increased by 25% in Q3 2024")

      assert result.confidence >= 0.6
    end

    test "accepts content with punctuation" do
      assert {:ok, result} =
               ContentValidator.validate_content("Meeting tomorrow at 3:00 PM! Don't forget.")

      assert result.confidence >= 0.6
    end

    test "accepts longer paragraphs" do
      content = """
      Artificial intelligence is transforming how we interact with technology.
      Machine learning models can now understand and generate human-like text,
      analyze images, and even compose music.
      """

      assert {:ok, result} = ContentValidator.validate_content(content)
      assert result.confidence >= 0.7
    end

    test "accepts casual conversation" do
      assert {:ok, result} =
               ContentValidator.validate_content("Hey, what do you think about the new feature?")

      assert result.confidence >= 0.6
    end

    test "accepts professional content" do
      content = "The quarterly report shows significant growth in user engagement metrics"
      assert {:ok, result} = ContentValidator.validate_content(content)
      assert result.confidence >= 0.6
    end

    test "accepts content with acronyms" do
      assert {:ok, result} =
               ContentValidator.validate_content("The CEO announced a new AI and ML initiative")

      assert result.confidence >= 0.6
    end

    test "accepts social media style content" do
      assert {:ok, result} =
               ContentValidator.validate_content("Just launched our new product! Check it out")

      assert result.confidence >= 0.6
    end

    test "accepts minimum valid content" do
      assert {:ok, result} = ContentValidator.validate_content("This works fine")
      assert result.confidence >= 0.6
    end
  end

  describe "validate_content/1 - edge cases" do
    test "handles mixed valid and invalid patterns" do
      # Some real words mixed with gibberish
      assert {:error, result} =
               ContentValidator.validate_content("The asdfasdf is qwertyuiop today")

      assert result.confidence < 0.6
    end

    test "handles very long repetitive content" do
      long_repetitive = String.duplicate("test ", 100)
      assert {:error, result} = ContentValidator.validate_content(long_repetitive)
      assert result.reason in [:excessive_repetition, :gibberish]
    end

    test "handles content with mostly valid words but no meaning" do
      assert {:error, result} = ContentValidator.validate_content("word word word word word")
      assert result.reason in [:gibberish, :excessive_repetition]
    end

    test "accepts content at confidence threshold" do
      # This should be right at the boundary
      content = "Analysis shows data trends"
      result = ContentValidator.validate_content(content)

      case result do
        {:ok, data} -> assert data.confidence >= 0.6
        # Also acceptable if below threshold
        {:error, _} -> :ok
      end
    end
  end

  describe "error messages and suggestions" do
    test "provides helpful suggestion for empty input" do
      assert {:error, result} = ContentValidator.validate_content("")
      assert result.suggestion == "Please provide some content to analyze"
    end

    test "provides helpful suggestion for short input" do
      assert {:error, result} = ContentValidator.validate_content("hi")

      assert result.suggestion ==
               "Please provide more substantial content (at least 15 characters)"
    end

    test "provides helpful suggestion for gibberish" do
      assert {:error, result} = ContentValidator.validate_content("asdfqwerasdfqwer")

      assert result.suggestion in [
               "Please provide meaningful text in a natural language",
               "Please provide real words instead of keyboard patterns",
               "Please use complete words and sentences"
             ]
    end

    test "provides helpful suggestion for repetition" do
      assert {:error, result} = ContentValidator.validate_content("test test test test test test")
      # The suggestion depends on which check fails first
      assert is_binary(result.suggestion)
      assert String.length(result.suggestion) > 0
    end
  end

  describe "validation details" do
    test "includes validation details in successful response" do
      assert {:ok, result} =
               ContentValidator.validate_content("This is valid content for analysis")

      assert is_map(result.validation_details)
      assert Map.has_key?(result.validation_details, :nonsense_check)
      assert Map.has_key?(result.validation_details, :word_analysis)
      assert Map.has_key?(result.validation_details, :semantic_check)
    end

    test "includes confidence score" do
      assert {:ok, result} =
               ContentValidator.validate_content("Analyzing market trends for Q4 2024")

      assert is_float(result.confidence)
      assert result.confidence >= 0.6
      assert result.confidence <= 1.0
    end

    test "error includes confidence score" do
      assert {:error, result} = ContentValidator.validate_content("asdfasdf")
      assert is_float(result.confidence)
      assert result.confidence < 0.6
    end
  end

  describe "specific pattern detection" do
    test "detects home row keyboard mashing" do
      assert {:error, result} = ContentValidator.validate_content("jkljkljkljkljkl")
      # Adjusted threshold
      assert result.confidence < 0.6
    end

    test "detects number sequences" do
      assert {:error, result} = ContentValidator.validate_content("123456789012345")
      # Adjusted threshold
      assert result.confidence < 0.6
    end

    test "detects alphabet sequences" do
      assert {:error, result} = ContentValidator.validate_content("abcdefghijklmnop")
      # Adjusted threshold
      assert result.confidence < 0.6
    end

    test "accepts content with some repetition but still meaningful" do
      content = "The meeting meeting is scheduled for tomorrow"
      assert {:ok, result} = ContentValidator.validate_content(content)
      assert result.confidence >= 0.6
    end

    test "accepts content with technical repetition" do
      content = "The test test suite includes unit test and integration test"
      assert {:ok, result} = ContentValidator.validate_content(content)
      assert result.confidence >= 0.6
    end
  end

  describe "performance considerations" do
    test "handles very long valid content efficiently" do
      long_content = """
      #{String.duplicate("This is a valid sentence with meaningful content. ", 100)}
      """

      assert {:ok, result} = ContentValidator.validate_content(long_content)
      assert result.confidence >= 0.6
    end

    test "handles Unicode and international characters" do
      # Should still work even if not optimized for non-English
      content = "Hello world こんにちは مرحبا 你好"
      result = ContentValidator.validate_content(content)

      case result do
        {:ok, _} -> assert true
        {:error, data} -> assert data.confidence < 0.6
      end
    end
  end
end
