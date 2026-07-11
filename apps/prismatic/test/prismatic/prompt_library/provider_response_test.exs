defmodule Prismatic.PromptLibrary.ProviderResponseTest do
  use ExUnit.Case, async: true

  alias Prismatic.PromptLibrary.ProviderResponse

  describe "struct" do
    test "requires provider, model, raw_text, finish_reason, usage, and latency_ms" do
      assert_raise ArgumentError, fn ->
        struct!(ProviderResponse, provider: :mock, model: "x")
      end
    end

    test "builds with required fields and defaults metadata to an empty map" do
      resp = %ProviderResponse{
        provider: :mock,
        model: "test-model",
        raw_text: "hello",
        finish_reason: :stop,
        usage: %{input_tokens: 10, output_tokens: 5, total_tokens: 15},
        latency_ms: 42
      }

      assert resp.metadata == %{}
      assert resp.usage.total_tokens == 15
    end

    test "accepts every documented finish_reason value" do
      for reason <- [:stop, :length, :content_filter, :tool_use, :error, :unknown] do
        resp = %ProviderResponse{
          provider: :mock,
          model: "m",
          raw_text: "",
          finish_reason: reason,
          usage: %{input_tokens: nil, output_tokens: nil, total_tokens: nil},
          latency_ms: 0
        }

        assert resp.finish_reason == reason
      end
    end
  end
end
