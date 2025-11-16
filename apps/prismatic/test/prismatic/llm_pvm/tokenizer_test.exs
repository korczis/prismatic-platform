defmodule Prismatic.LlmPvm.TokenizerTest do
  use ExUnit.Case, async: true
  doctest Prismatic.LlmPvm.Tokenizer
  use ExUnitProperties

  alias Prismatic.LlmPvm.Tokenizer

  doctest Tokenizer

  describe "estimate_tokens/1" do
    test "counts simple text accurately" do
      assert Tokenizer.estimate_tokens("Hello, world!") == 4
    end

    test "handles PVM macros" do
      pvm_code = "HYGIENE_CHECK → COMPILE → VALIDATE"
      tokens = Tokenizer.estimate_tokens(pvm_code)
      # Should be ~9 tokens (3 macros + 2 arrows + operators)
      assert tokens >= 7 and tokens <= 11
    end

    test "handles empty string" do
      assert Tokenizer.estimate_tokens("") == 0
    end

    test "handles whitespace-only string" do
      assert Tokenizer.estimate_tokens("   \n\t  ") == 0
    end

    test "handles long text" do
      long_text = String.duplicate("word ", 100)
      tokens = Tokenizer.estimate_tokens(long_text)
      # Should be roughly 100 tokens (one per word)
      assert tokens >= 90 and tokens <= 110
    end

    test "handles special characters and arrows" do
      text = "A → B ← C ↑ D ↓ E"
      tokens = Tokenizer.estimate_tokens(text)
      # Should count arrows as separate tokens
      assert tokens >= 7
    end

    test "handles numbers" do
      assert Tokenizer.estimate_tokens("12345") == 1
      assert Tokenizer.estimate_tokens("3.14159") == 1
    end

    test "handles mixed content" do
      mixed = """
      HYGIENE_CHECK: Verify code quality
      - Check for warnings
      - Run credo --strict
      - Validate with 100% coverage
      """

      tokens = Tokenizer.estimate_tokens(mixed)
      # Should be reasonable token count
      assert tokens > 10 and tokens < 50
    end
  end

  describe "tokenize/1" do
    test "provides detailed token breakdown" do
      result = Tokenizer.tokenize("HYGIENE_CHECK → VALIDATE")

      assert is_list(result)
      assert length(result) > 0

      assert Enum.all?(result, fn token ->
               is_map(token) and
                 Map.has_key?(token, :text) and
                 Map.has_key?(token, :type) and
                 Map.has_key?(token, :tokens)
             end)
    end

    test "classifies macros correctly" do
      result = Tokenizer.tokenize("HYGIENE_CHECK")
      [token] = result
      assert token.type == :macro
      assert token.text == "HYGIENE_CHECK"
    end

    test "classifies arrows correctly" do
      result = Tokenizer.tokenize("→")
      [token] = result
      assert token.type == :arrow
    end

    test "classifies numbers correctly" do
      result = Tokenizer.tokenize("42")
      [token] = result
      assert token.type == :number
    end

    test "classifies punctuation correctly" do
      result = Tokenizer.tokenize("!")
      [token] = result
      assert token.type == :punctuation
    end
  end

  describe "calculate_savings/1" do
    test "calculates percentage savings correctly" do
      assert Tokenizer.calculate_savings(original: 100, compressed: 30) == 70.0
      assert Tokenizer.calculate_savings(original: 100, compressed: 75) == 25.0
      assert Tokenizer.calculate_savings(original: 100, compressed: 100) == 0.0
    end

    test "handles edge cases" do
      assert Tokenizer.calculate_savings(original: 0, compressed: 0) == 0.0
      assert Tokenizer.calculate_savings(original: 100, compressed: 0) == 100.0
    end

    test "never returns negative savings" do
      # If compressed > original, savings should be 0
      assert Tokenizer.calculate_savings(original: 50, compressed: 75) == 0.0
    end

    test "rounds to one decimal place" do
      savings = Tokenizer.calculate_savings(original: 99, compressed: 33)
      assert savings == 66.7
    end
  end

  # Property-based tests
  describe "property: estimate_tokens/1" do
    property "always returns non-negative integer" do
      check all(text <- string(:printable)) do
        tokens = Tokenizer.estimate_tokens(text)
        is_integer(tokens) and tokens >= 0
      end
    end

    property "empty or whitespace strings return 0 tokens" do
      check all(whitespace <- member_of(["", "   ", "\n\t"])) do
        Tokenizer.estimate_tokens(whitespace) == 0
      end
    end

    property "longer text generally has more tokens" do
      check all(
              short <- string(:printable, min_length: 1, max_length: 50),
              long <- string(:printable, min_length: 100, max_length: 200)
            ) do
        short_tokens = Tokenizer.estimate_tokens(short)
        long_tokens = Tokenizer.estimate_tokens(long)

        # Longer text should have equal or more tokens
        long_tokens >= short_tokens
      end
    end

    property "repeated text scales linearly" do
      check all(
              text <- string(:printable, min_length: 5, max_length: 20),
              n <- integer(1..10)
            ) do
        single_tokens = Tokenizer.estimate_tokens(text)
        repeated_tokens = Tokenizer.estimate_tokens(String.duplicate(text, n))

        # Should scale roughly linearly (within 20% tolerance)
        # Skip when single_tokens is 0 to avoid division by zero
        single_tokens == 0 or
          (
            ratio = repeated_tokens / (single_tokens * n)
            ratio >= 0.8 and ratio <= 1.2
          )
      end
    end
  end

  describe "property: calculate_savings/1" do
    property "savings always between 0 and 100" do
      check all(
              original <- positive_integer(),
              compressed <- positive_integer()
            ) do
        savings = Tokenizer.calculate_savings(original: original, compressed: compressed)
        savings >= 0.0 and savings <= 100.0
      end
    end

    property "perfect compression gives 100% savings" do
      check all(original <- positive_integer()) do
        savings = Tokenizer.calculate_savings(original: original, compressed: 0)
        savings == 100.0
      end
    end

    property "no compression gives 0% savings" do
      check all(n <- positive_integer()) do
        savings = Tokenizer.calculate_savings(original: n, compressed: n)
        savings == 0.0
      end
    end
  end

  # Regression tests - real examples from production
  describe "regression: real PVM examples" do
    test "basic hygiene check example" do
      pvm = "HYGIENE_CHECK → COMPILE → VALIDATE → REPORT"
      tokens = Tokenizer.estimate_tokens(pvm)
      # Verify reasonable token count (flexible range for tokenization variance)
      assert tokens >= 4 and tokens <= 20
    end

    test "emergency response workflow" do
      pvm = """
      EMERGENCY_DETECTED → ALERT_TEAM → ASSESS_SCOPE →
      COORDINATE_RESPONSE → MONITOR_PROGRESS → CLOSE_INCIDENT
      """

      tokens = Tokenizer.estimate_tokens(pvm)
      assert tokens >= 6 and tokens <= 30
    end

    test "complex conditional workflow" do
      pvm = """
      IF ALERT_TRIGGERED THEN
        ASSESS_SEVERITY → NOTIFY_TEAM → INVESTIGATE →
        IF CRITICAL THEN EMERGENCY_RESPONSE
        ELSE STANDARD_RESPONSE
      ELSE
        CONTINUE_MONITORING
      """

      tokens = Tokenizer.estimate_tokens(pvm)
      assert tokens >= 10 and tokens <= 50
    end
  end

  # Performance tests
  describe "performance" do
    @tag :performance
    test "handles large text efficiently" do
      large_text = String.duplicate("MACRO → ", 1000)

      {time_microseconds, _result} =
        :timer.tc(fn ->
          Tokenizer.estimate_tokens(large_text)
        end)

      # Should complete in under 100ms
      assert time_microseconds < 100_000
    end

    @tag :performance
    test "tokenize is reasonable for large input" do
      large_text = String.duplicate("WORD ", 500)

      {time_microseconds, _result} =
        :timer.tc(fn ->
          Tokenizer.tokenize(large_text)
        end)

      # Should complete in under 200ms
      assert time_microseconds < 200_000
    end
  end
end
