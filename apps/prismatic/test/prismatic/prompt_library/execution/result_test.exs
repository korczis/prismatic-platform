defmodule Prismatic.PromptLibrary.Execution.ResultTest do
  use ExUnit.Case, async: true

  alias Prismatic.PromptLibrary.Execution.Result

  describe "struct" do
    test "requires execution_id, provider, model, raw_text, attempts, and inserted_at" do
      assert_raise ArgumentError, fn ->
        struct!(Result, provider: :mock, model: "m")
      end
    end

    test "applies documented defaults" do
      result = %Result{
        execution_id: "exec-1",
        provider: :mock,
        model: "m",
        raw_text: "hi",
        attempts: [],
        inserted_at: DateTime.utc_now()
      }

      assert result.output_valid? == false
      assert result.attempts == []
      assert result.output == nil
      assert result.usage == nil
      assert result.validation == nil
    end

    test "carries full provenance when built with all fields" do
      now = DateTime.utc_now()

      attempt = %{
        attempt: 1,
        provider: :mock,
        model: "m",
        outcome: :ok,
        error_code: nil,
        duration_ms: 12
      }

      result = %Result{
        execution_id: "exec-2",
        prompt_definition_id: "def-1",
        prompt_version_id: "ver-1",
        prompt_content_hash: "sha256:abc",
        provider: :mock,
        model: "m",
        output: %{"ok" => true},
        raw_text: ~s({"ok": true}),
        output_valid?: true,
        usage: %{input_tokens: 5, output_tokens: 3, total_tokens: 8},
        latency_ms: 42,
        attempts: [attempt],
        validation: {:ok, %{"ok" => true}},
        inserted_at: now
      }

      assert result.attempts == [attempt]
      assert result.output_valid? == true
      assert result.usage.total_tokens == 8
      assert result.inserted_at == now
    end
  end
end
