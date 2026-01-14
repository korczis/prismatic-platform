defmodule Sparkline.Analysis.InterpretationLLMTest do
  use ExUnit.Case, async: false
  alias Sparkline.Analysis.InterpretationLLM

  describe "interpret/1" do
    test "returns error when API key is not configured" do
      # Ensure no API key is set
      original_key = System.get_env("ANTHROPIC_API_KEY")
      System.delete_env("ANTHROPIC_API_KEY")
      Application.delete_env(:sparkline, :anthropic_api_key)

      engine_response = %{
        decision: "post",
        confidence: 0.85,
        score: 87.5
      }

      assert {:error, :api_key_missing} = InterpretationLLM.interpret(engine_response)

      # Restore key if it was set
      if original_key, do: System.put_env("ANTHROPIC_API_KEY", original_key)
    end

    test "returns error for invalid input" do
      assert {:error, :invalid_input} = InterpretationLLM.interpret(nil)
      assert {:error, :invalid_input} = InterpretationLLM.interpret("not a map")
      assert {:error, :invalid_input} = InterpretationLLM.interpret([])
    end

    test "handles missing optional fields in engine response gracefully when key is missing" do
      # Ensure no API key
      original_key = System.get_env("ANTHROPIC_API_KEY")
      System.delete_env("ANTHROPIC_API_KEY")

      # Minimal engine response - should not crash
      engine_response = %{}
      assert {:error, :api_key_missing} = InterpretationLLM.interpret(engine_response)

      # Restore key if it was set
      if original_key, do: System.put_env("ANTHROPIC_API_KEY", original_key)
    end
  end

  @tag :integration
  describe "interpret/1 integration" do
    @tag :skip
    test "actually calls Anthropic API if ANTHROPIC_API_KEY is set" do
      # This test will only run if you have a real API key set
      # It's marked as skip by default to avoid CI failures

      if System.get_env("ANTHROPIC_API_KEY") do
        engine_response = %{
          decision: "post",
          confidence: 0.85,
          score: 87.5,
          platform_intelligence: %{
            decision_gates: %{
              "x" => %{"score" => 0.85, "decision" => "post"}
            }
          },
          counterfactuals: [
            %{change: "Add data", delta: 10, explanation: "Data improves credibility"}
          ]
        }

        assert {:ok, interpretation} = InterpretationLLM.interpret(engine_response)
        assert is_binary(interpretation.headline)
        assert is_binary(interpretation.what_is_happening)
        assert is_binary(interpretation.why_this_limits)
        assert is_binary(interpretation.summary)
      else
        :skip
      end
    end
  end
end
