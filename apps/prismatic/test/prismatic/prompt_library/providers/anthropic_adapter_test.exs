defmodule Prismatic.PromptLibrary.Providers.AnthropicAdapterTest do
  @moduledoc """
  Credential-free unit tests for `AnthropicAdapter`. `configured?/0` reads only
  `ANTHROPIC_API_KEY` (no network); `execute/2` short-circuits to a typed
  `:provider_not_configured` error before any client call when it's absent. A
  single optional `@tag :live_llm` smoke test is included but self-skips
  unless a real key is present, so the default run never touches the network.
  """

  # async: false — deletes/asserts on the shared ANTHROPIC_API_KEY env var.
  use ExUnit.Case, async: false

  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.ExecutionRequest
  alias Prismatic.PromptLibrary.Providers.AnthropicAdapter
  alias Prismatic.PromptLibrary.ProviderResponse

  defp request do
    %ExecutionRequest{
      messages: [
        %{role: :system, content: "You are terse."},
        %{role: :user, content: "Say hi."}
      ],
      provider: :anthropic,
      model: "some-model"
    }
  end

  defp with_env_deleted(key, fun) do
    original = System.get_env(key)
    System.delete_env(key)

    try do
      fun.()
    after
      case original do
        nil -> System.delete_env(key)
        value -> System.put_env(key, value)
      end
    end
  end

  test "id/0 and capabilities/1" do
    assert AnthropicAdapter.id() == :anthropic
    assert is_map(AnthropicAdapter.capabilities(nil))
    assert is_map(AnthropicAdapter.capabilities("some-model"))
  end

  test "count_tokens/3 returns a chars/4 estimate without a network call" do
    messages = [%{role: :user, content: String.duplicate("y", 20)}]
    assert {:ok, 5} = AnthropicAdapter.count_tokens(messages, "some-model", [])
  end

  test "configured?/0 returns false cleanly when ANTHROPIC_API_KEY is absent" do
    with_env_deleted("ANTHROPIC_API_KEY", fn ->
      refute AnthropicAdapter.configured?()
    end)
  end

  test "execute/2 returns {:error, %Error{code: :provider_not_configured}} when unconfigured" do
    with_env_deleted("ANTHROPIC_API_KEY", fn ->
      assert {:error, %Error{code: :provider_not_configured}} =
               AnthropicAdapter.execute(request())
    end)
  end

  test "health_check/1 returns an error rather than raising or hitting the network when unconfigured" do
    with_env_deleted("ANTHROPIC_API_KEY", fn ->
      assert {:error, _} = AnthropicAdapter.health_check([])
    end)
  end

  describe "live smoke (opt-in only)" do
    @tag :live_llm
    test "returns a normalized ProviderResponse when a real key is present" do
      if AnthropicAdapter.configured?() do
        req = %ExecutionRequest{
          messages: [%{role: :user, content: "Reply with the single word: pong"}],
          provider: :anthropic,
          model: "claude-3-5-haiku-20241022",
          max_output_tokens: 16
        }

        assert {:ok, %ProviderResponse{provider: :anthropic}} = AnthropicAdapter.execute(req)
      else
        # No credential in this environment — nothing to smoke-test.
        assert true
      end
    end
  end
end
