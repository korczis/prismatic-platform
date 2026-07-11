defmodule Prismatic.PromptLibrary.Providers.AdapterHelpersTest do
  use ExUnit.Case, async: true

  alias Prismatic.PromptLibrary.Providers.AdapterHelpers

  describe "system_and_messages/1" do
    test "splits system/developer messages from chat messages" do
      messages = [
        %{role: :system, content: "sys"},
        %{role: :developer, content: "dev"},
        %{role: :user, content: "hi"},
        %{role: :assistant, content: "hello"}
      ]

      {system, chat} = AdapterHelpers.system_and_messages(messages)

      assert system == "sys\n\ndev"
      assert chat == [%{role: "user", content: "hi"}, %{role: "assistant", content: "hello"}]
    end

    test "returns nil system when no system/developer messages present" do
      {system, _chat} = AdapterHelpers.system_and_messages([%{role: :user, content: "hi"}])
      assert system == nil
    end
  end

  describe "flatten_to_prompt/1" do
    test "flattens with role prefixes for non-user roles" do
      messages = [%{role: :system, content: "sys"}, %{role: :user, content: "hi"}]
      assert AdapterHelpers.flatten_to_prompt(messages) == "[system] sys\n\nhi"
    end
  end

  describe "to_role_maps/1" do
    test "preserves the original role atom" do
      messages = [%{role: :assistant, content: "hello"}]
      assert AdapterHelpers.to_role_maps(messages) == [%{role: :assistant, content: "hello"}]
    end
  end

  describe "estimate_tokens/1" do
    test "estimates chars/4" do
      assert AdapterHelpers.estimate_tokens([%{role: :user, content: String.duplicate("y", 20)}]) ==
               {:ok, 5}
    end

    test "never raises for a non-list" do
      assert AdapterHelpers.estimate_tokens(nil) == {:ok, 0}
    end
  end

  describe "classify_error/1" do
    test "classifies rate limiting" do
      assert AdapterHelpers.classify_error("429 rate limit exceeded") == :rate_limited
    end

    test "classifies timeout" do
      assert AdapterHelpers.classify_error(:timeout) == :request_timeout
    end

    test "classifies connection refused as provider_unavailable" do
      assert AdapterHelpers.classify_error("econnrefused") == :provider_unavailable
    end

    test "defaults to provider_error" do
      assert AdapterHelpers.classify_error("something weird") == :provider_error
    end
  end

  describe "error_from/2" do
    test "builds a typed Error with retryable? inferred from the code" do
      {:error, err} = AdapterHelpers.error_from(:timeout)
      assert err.code == :request_timeout
      assert err.retryable? == true
      assert err.cause == :timeout
    end
  end

  describe "ok_response/1" do
    test "builds a normalized ProviderResponse with usage totals derived" do
      {:ok, resp} =
        AdapterHelpers.ok_response(
          provider: :mock,
          model: "m",
          raw_text: "hi",
          usage: %{"prompt_tokens" => 3, "completion_tokens" => 2}
        )

      assert resp.usage == %{input_tokens: 3, output_tokens: 2, total_tokens: 5}
      assert resp.finish_reason == :stop
    end
  end

  describe "normalize_usage/1" do
    test "handles nil" do
      assert AdapterHelpers.normalize_usage(nil) ==
               %{input_tokens: nil, output_tokens: nil, total_tokens: nil}
    end
  end

  describe "elapsed_ms/1 and now_mono/0" do
    test "elapsed is non-negative and monotonic" do
      start = AdapterHelpers.now_mono()
      assert AdapterHelpers.elapsed_ms(start) >= 0
    end
  end
end
