defmodule Sparkline.Analysis.OutputRewriteLLMTest do
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.OutputRewriteLLM

  describe "contains_forbidden_words?/1" do
    test "detects forbidden words in text" do
      assert OutputRewriteLLM.contains_forbidden_words?("You should try this")
      assert OutputRewriteLLM.contains_forbidden_words?("This could be better")
      assert OutputRewriteLLM.contains_forbidden_words?("We recommend optimizing")
      assert OutputRewriteLLM.contains_forbidden_words?("Consider improving performance")
    end

    test "returns false for clean text" do
      refute OutputRewriteLLM.contains_forbidden_words?("Analysis complete")
      refute OutputRewriteLLM.contains_forbidden_words?("Content patterns analyzed")
      refute OutputRewriteLLM.contains_forbidden_words?("Engagement factors identified")
    end

    test "case insensitive detection" do
      assert OutputRewriteLLM.contains_forbidden_words?("You SHOULD try this")
      assert OutputRewriteLLM.contains_forbidden_words?("This COULD be BETTER")
    end

    test "handles nil and non-string input" do
      refute OutputRewriteLLM.contains_forbidden_words?(nil)
      refute OutputRewriteLLM.contains_forbidden_words?(%{})
      refute OutputRewriteLLM.contains_forbidden_words?(123)
    end
  end

  describe "find_forbidden_words/1" do
    test "returns list of forbidden words found" do
      words = OutputRewriteLLM.find_forbidden_words("You should try to optimize this")
      assert "should" in words
      assert "try" in words
      assert "optimize" in words
    end

    test "returns empty list for clean text" do
      assert OutputRewriteLLM.find_forbidden_words("Analysis complete") == []
    end

    test "handles edge cases" do
      assert OutputRewriteLLM.find_forbidden_words(nil) == []
      assert OutputRewriteLLM.find_forbidden_words("") == []
    end
  end

  describe "rewrite/1 with mock LLM" do
    setup do
      # Mock the API key to avoid real API calls in tests
      original_env = System.get_env("ANTHROPIC_API_KEY")
      System.put_env("ANTHROPIC_API_KEY", "test-key")

      on_exit(fn ->
        if original_env do
          System.put_env("ANTHROPIC_API_KEY", original_env)
        else
          System.delete_env("ANTHROPIC_API_KEY")
        end
      end)

      :ok
    end

    test "returns original text if no forbidden words" do
      input = %{
        text: "Analysis complete",
        context: "interpretation",
        field_name: "headline"
      }

      assert {:ok, "Analysis complete"} = OutputRewriteLLM.rewrite(input)
    end

    test "handles API key missing gracefully" do
      System.delete_env("ANTHROPIC_API_KEY")
      Application.delete_env(:sparkline, :anthropic_api_key)

      input = %{
        text: "You should optimize this",
        context: "interpretation",
        field_name: "headline"
      }

      # When API key is missing, should return safe fallback
      assert {:ok, result} = OutputRewriteLLM.rewrite(input)
      # Fallback for headline is "Analysis complete"
      assert result == "Analysis complete"
    end
  end

  describe "rewrite_interpretation/1" do
    test "processes interpretation map fields" do
      interpretation = %{
        "headline" => "Analysis complete",
        "what_is_happening" => "Content patterns analyzed",
        "why_this_limits" => "Engagement factors identified",
        "summary" => "Analysis completed successfully"
      }

      result = OutputRewriteLLM.rewrite_interpretation(interpretation)

      # Since no forbidden words, should return unchanged
      assert result == interpretation
    end

    test "handles missing fields gracefully" do
      interpretation = %{
        "headline" => "Analysis complete"
      }

      result = OutputRewriteLLM.rewrite_interpretation(interpretation)
      assert result == interpretation
    end

    test "handles non-string values" do
      interpretation = %{
        "headline" => "Analysis complete",
        "score" => 0.75,
        "data" => %{nested: "value"}
      }

      result = OutputRewriteLLM.rewrite_interpretation(interpretation)
      assert result == interpretation
    end
  end

  describe "rewrite_counterfactuals/1" do
    test "processes counterfactual explanations" do
      counterfactuals = [
        %{"change" => "structure", "explanation" => "This shows potential", "delta" => 0.2},
        %{"change" => "timing", "explanation" => "Analysis indicates change", "delta" => 0.15}
      ]

      result = OutputRewriteLLM.rewrite_counterfactuals(counterfactuals)

      # Since no forbidden words, should return unchanged
      assert result == counterfactuals
    end

    test "handles missing explanation field" do
      counterfactuals = [
        %{"change" => "structure", "delta" => 0.2}
      ]

      result = OutputRewriteLLM.rewrite_counterfactuals(counterfactuals)
      assert result == counterfactuals
    end

    test "handles empty list" do
      assert OutputRewriteLLM.rewrite_counterfactuals([]) == []
    end
  end

  describe "fallback generation" do
    test "creates safe fallbacks for different field types" do
      # This tests the internal fallback logic indirectly
      # When API fails, it should generate safe fallback text

      # Test data with forbidden words
      test_cases = [
        {"headline", "You should optimize this", "Analysis complete"},
        {"what_is_happening", "We recommend improvements", "Content patterns analyzed"},
        {"why_this_limits", "This could be better", "Engagement factors identified"},
        {"summary", "Consider optimization", "Analysis completed successfully"},
        {"explanation", "This could improve engagement",
         "This modification shows potential for engagement change"}
      ]

      for {field, _input_text, expected_fallback} <- test_cases do
        # Without API key, should get fallback
        System.delete_env("ANTHROPIC_API_KEY")
        Application.delete_env(:sparkline, :anthropic_api_key)

        input = %{
          text: "Text with forbidden words: should, could, better",
          context: if(field == "explanation", do: "counterfactual", else: "interpretation"),
          field_name: field
        }

        {:ok, result} = OutputRewriteLLM.rewrite(input)
        assert result == expected_fallback
      end
    end
  end
end
