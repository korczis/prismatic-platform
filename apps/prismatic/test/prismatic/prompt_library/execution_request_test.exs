defmodule Prismatic.PromptLibrary.ExecutionRequestTest do
  use ExUnit.Case, async: true

  alias Prismatic.PromptLibrary.ExecutionRequest

  describe "struct" do
    test "requires messages, provider, and model" do
      assert_raise ArgumentError, fn ->
        struct!(ExecutionRequest, provider: :mock, model: "x")
      end
    end

    test "applies documented defaults" do
      req =
        %ExecutionRequest{
          messages: [%{role: :user, content: "hi"}],
          provider: :mock,
          model: "test-model"
        }

      assert req.stop == []
      assert req.timeout_ms == 30_000
      assert req.metadata == %{}
      assert req.temperature == nil
      assert req.response_contract == nil
    end

    test "accepts explicit overrides" do
      req = %ExecutionRequest{
        messages: [%{role: :system, content: "sys"}, %{role: :user, content: "hi"}],
        provider: :anthropic,
        model: "claude",
        temperature: 0.2,
        top_p: 0.9,
        max_output_tokens: 512,
        stop: ["\n\n"],
        response_contract: %{"type" => "plain_text"},
        timeout_ms: 5_000,
        prompt_definition_id: "def-1",
        prompt_version_id: "ver-1",
        metadata: %{trace_id: "abc"}
      }

      assert length(req.messages) == 2
      assert req.timeout_ms == 5_000
      assert req.metadata.trace_id == "abc"
    end
  end
end
