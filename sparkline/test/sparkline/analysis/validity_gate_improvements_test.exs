defmodule Sparkline.Analysis.ValidityGateImprovementsTest do
  @moduledoc """
  Tests for ValidityGate improvements to fix false negatives.

  Key improvements:
  1. Reduced minimum length from 10 to 3 characters
  2. Added whitelist for common short but valid queries
  3. Better heuristics for short meaningful inputs
  """
  use ExUnit.Case, async: true
  alias Sparkline.Analysis.ValidityGate

  describe "short but valid queries" do
    test "accepts common single-word commands" do
      valid_commands = ["help", "test", "viral", "stats", "post", "analyze"]

      for command <- valid_commands do
        assert {:ok, :valid} = ValidityGate.validate(command),
               "Should accept '#{command}' as valid"
      end
    end

    test "accepts common abbreviations and internet slang" do
      valid_abbrevs = ["lol", "wtf", "omg", "api", "seo", "roi"]

      for abbrev <- valid_abbrevs do
        assert {:ok, :valid} = ValidityGate.validate(abbrev),
               "Should accept '#{abbrev}' as valid"
      end
    end

    test "accepts HTTP status codes" do
      status_codes = ["200", "301", "404", "403", "500"]

      for code <- status_codes do
        assert {:ok, :valid} = ValidityGate.validate(code),
               "Should accept HTTP status code '#{code}' as valid"
      end
    end

    test "accepts short but meaningful phrases" do
      valid_phrases = [
        "best time",
        "go viral",
        "SEO tips",
        "AI help",
        "new idea",
        "test post"
      ]

      for phrase <- valid_phrases do
        assert {:ok, :valid} = ValidityGate.validate(phrase),
               "Should accept '#{phrase}' as valid"
      end
    end
  end

  describe "error message as input" do
    test "accepts the infamous 'Input lacks sufficient variety' message as input" do
      # This was the reported false negative - the error message itself being tested as input
      input = "Input lacks sufficient variety for analysis"

      assert {:ok, :valid} = ValidityGate.validate(input),
             "Should accept error message text as valid input"
    end
  end

  describe "legitimate content acceptance" do
    test "accepts various legitimate business queries" do
      valid_queries = [
        "marketing",
        "analysis",
        "content",
        "strategy",
        "viral content strategy",
        "marketing campaign ideas",
        "stock price analysis"
      ]

      for query <- valid_queries do
        assert {:ok, :valid} = ValidityGate.validate(query),
               "Should accept '#{query}' as valid business query"
      end
    end

    test "accepts questions" do
      questions = [
        "what works?",
        "how viral?",
        "when post?",
        "How can I make my content go viral?",
        "What's the best time to post on LinkedIn?"
      ]

      for question <- questions do
        assert {:ok, :valid} = ValidityGate.validate(question),
               "Should accept question: '#{question}'"
      end
    end

    test "accepts technical content" do
      technical = [
        "POST /api/v1",
        "GET request",
        "404 error",
        "API endpoint"
      ]

      for content <- technical do
        assert {:ok, :valid} = ValidityGate.validate(content),
               "Should accept technical content: '#{content}'"
      end
    end

    test "accepts foreign language greetings" do
      greetings = [
        "hola mundo",
        "bon jour",
        "guten tag"
      ]

      for greeting <- greetings do
        assert {:ok, :valid} = ValidityGate.validate(greeting),
               "Should accept foreign greeting: '#{greeting}'"
      end
    end
  end

  describe "nonsense rejection" do
    test "rejects keyboard mashing" do
      keyboard_mash = [
        "asfdasfasfasf",
        "qwertyasdfg",
        "asdfasdf",
        "qwerty"
      ]

      for mash <- keyboard_mash do
        assert {:invalid, %{failure_code: :keyboard_mash}} = ValidityGate.validate(mash),
               "Should reject keyboard mashing: '#{mash}'"
      end
    end

    test "rejects repetitive patterns" do
      repetitive = [
        "aaaaaaa",
        "123123123",
        "ababababab",
        "121212121212"
      ]

      for pattern <- repetitive do
        assert {:invalid, error} = ValidityGate.validate(pattern)

        assert error.failure_code in [:keyboard_mash, :repetitive],
               "Should reject repetitive pattern: '#{pattern}'"
      end
    end

    test "rejects empty or whitespace" do
      assert {:invalid, %{failure_code: :empty}} = ValidityGate.validate("")
      assert {:invalid, %{failure_code: :empty}} = ValidityGate.validate("  ")
      assert {:invalid, %{failure_code: :empty}} = ValidityGate.validate("\n\t")
    end

    test "rejects too short input (less than 3 chars unless whitelisted)" do
      # These should be rejected (not in whitelist and < 3 chars)
      too_short = ["x", "ab", "zz", "q", "12"]

      for input <- too_short do
        assert {:invalid, %{failure_code: :too_short}} = ValidityGate.validate(input),
               "Should reject too short: '#{input}'"
      end

      # But "AI" should pass (it's in the whitelist)
      assert {:ok, :valid} = ValidityGate.validate("AI")
    end
  end

  describe "edge cases" do
    test "handles mixed valid/invalid patterns correctly" do
      # Valid because it contains meaningful words
      assert {:ok, :valid} = ValidityGate.validate("this is a test sentence")

      # Invalid because it's just repetition
      assert {:invalid, _} = ValidityGate.validate("test test test")
    end

    test "handles very short valid acronyms" do
      # Two-letter acronyms that should be valid
      assert {:ok, :valid} = ValidityGate.validate("AI")
      # Add "it" to whitelist if needed
      assert {:ok, :valid} = ValidityGate.validate("IT")
      # Add "uk" to whitelist if needed
      assert {:ok, :valid} = ValidityGate.validate("UK")
    end
  end

  describe "regression tests" do
    test "original test cases still work" do
      # Valid content should pass
      assert {:ok, :valid} = ValidityGate.validate("This is a normal sentence about marketing.")
      assert {:ok, :valid} = ValidityGate.validate("How can I improve my social media presence?")

      # Nonsense should fail
      assert {:invalid, _} = ValidityGate.validate("asdfghjklzxcvbnm")
      assert {:invalid, _} = ValidityGate.validate("!!!!!!!!!!!!!")
    end
  end
end
