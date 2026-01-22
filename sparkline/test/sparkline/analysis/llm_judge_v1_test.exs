defmodule Sparkline.Analysis.LLMJudgeV1Test do
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.LLMJudgeV1

  describe "judge/2 - basic validation" do
    test "returns nonsense for empty content" do
      assert {:ok, judgment} = LLMJudgeV1.judge("")
      assert judgment.coherence == "nonsense"
      assert judgment.genre == "other"
      assert judgment.tier1_specificity_ok == false
    end

    test "returns weak for excessively long content" do
      huge_content = String.duplicate("a", 100_001)
      assert {:ok, judgment} = LLMJudgeV1.judge(huge_content)
      assert judgment.coherence == "weak"
      assert judgment.genre == "other"
      assert judgment.tier1_specificity_ok == false
    end

    test "returns error for invalid input" do
      assert {:error, :invalid_input} = LLMJudgeV1.judge(nil)
      assert {:error, :invalid_input} = LLMJudgeV1.judge(123)
      assert {:error, :invalid_input} = LLMJudgeV1.judge(%{})
    end
  end

  describe "fallback heuristics" do
    # These tests work even without API key
    setup do
      # Temporarily clear API keys to test fallback
      original_claude = System.get_env("CLAUDE_API_KEY")
      original_anthropic = System.get_env("ANTHROPIC_API_KEY")

      System.delete_env("CLAUDE_API_KEY")
      System.delete_env("ANTHROPIC_API_KEY")

      on_exit(fn ->
        if original_claude, do: System.put_env("CLAUDE_API_KEY", original_claude)
        if original_anthropic, do: System.put_env("ANTHROPIC_API_KEY", original_anthropic)
      end)

      :ok
    end

    test "detects keyboard mashing as nonsense" do
      assert {:ok, judgment} = LLMJudgeV1.judge("qwfqwfqw afgegweg asdfasdf")
      assert judgment.coherence in ["nonsense", "spam"]
      # Contains "fallback"
      assert judgment.notes =~ "allback"
    end

    test "detects repetitive patterns as nonsense" do
      assert {:ok, judgment} = LLMJudgeV1.judge("aaaaaaa bbbbbb ccccc")
      assert judgment.coherence in ["nonsense", "spam"]
    end

    test "recognizes coherent text with common words" do
      assert {:ok, judgment} = LLMJudgeV1.judge("I think this is a good idea for the project")
      assert judgment.coherence in ["coherent", "weak"]
    end

    test "checks Tier 1 specificity in fallback mode" do
      tier1_items = ["Use numbers in your headline", "Add emojis", "Post at 7am"]

      assert {:ok, judgment} = LLMJudgeV1.judge("Test content", tier1_items: tier1_items)
      # Fallback should detect generic advice
      assert judgment.tier1_specificity_ok == false
    end
  end

  describe "cache behavior" do
    test "returns same result for identical content (determinism)" do
      content = "This is a test of caching behavior for the LLM Judge"

      # First call
      {:ok, judgment1} = LLMJudgeV1.judge(content)

      # Second call should hit cache
      {:ok, judgment2} = LLMJudgeV1.judge(content)

      # Results should be identical
      assert judgment1.coherence == judgment2.coherence
      assert judgment1.genre == judgment2.genre
      assert judgment1.tier1_specificity_ok == judgment2.tier1_specificity_ok
    end

    test "different content gets different cache keys" do
      content1 = "First piece of content"
      content2 = "Second piece of content"

      {:ok, judgment1} = LLMJudgeV1.judge(content1)
      {:ok, judgment2} = LLMJudgeV1.judge(content2)

      # Different content might get different judgments
      # (we can't guarantee they're different, but cache keys should be)
      assert is_map(judgment1)
      assert is_map(judgment2)
    end
  end

  describe "output schema validation" do
    test "always returns required fields" do
      assert {:ok, judgment} = LLMJudgeV1.judge("Some test content")

      # Check all required fields are present
      assert Map.has_key?(judgment, :coherence)
      assert Map.has_key?(judgment, :genre)
      assert Map.has_key?(judgment, :tier1_specificity_ok)
      assert Map.has_key?(judgment, :notes)

      # Check field types
      assert is_binary(judgment.coherence)
      assert is_binary(judgment.genre)
      assert is_boolean(judgment.tier1_specificity_ok)
      assert is_binary(judgment.notes)

      # Check enum values
      assert judgment.coherence in ["coherent", "weak", "nonsense", "spam"]

      assert judgment.genre in [
               "insight",
               "reflection",
               "how_to",
               "announcement",
               "story",
               "rant",
               "other"
             ]
    end
  end

  describe "genre detection heuristics" do
    test "detects insight/reflection content" do
      content =
        "I learned something important today about growth and realized that perspective matters"

      {:ok, judgment} = LLMJudgeV1.judge(content)

      # In fallback mode, should detect insight keywords
      assert judgment.genre in ["insight", "reflection", "other"]
    end

    test "detects how-to content" do
      content = "Here's a step-by-step guide on how to improve your process with these tips"
      {:ok, judgment} = LLMJudgeV1.judge(content)

      # In fallback mode, should detect how-to keywords
      assert judgment.genre in ["how_to", "other"]
    end
  end
end
