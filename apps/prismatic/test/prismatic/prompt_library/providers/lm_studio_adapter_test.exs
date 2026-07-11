defmodule Prismatic.PromptLibrary.Providers.LMStudioAdapterTest do
  @moduledoc """
  Credential-free unit tests for `LMStudioAdapter`. `configured?/0` reads only
  `LMSTUDIO_BASE_URL` (no network); `execute/2` short-circuits to a typed
  `:provider_not_configured` error before any client call when it's absent.
  """

  # async: false — deletes/asserts on the shared LMSTUDIO_BASE_URL env var.
  use ExUnit.Case, async: false

  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.ExecutionRequest
  alias Prismatic.PromptLibrary.Providers.LMStudioAdapter

  defp request do
    %ExecutionRequest{
      messages: [
        %{role: :system, content: "You are terse."},
        %{role: :user, content: "Say hi."}
      ],
      provider: :lm_studio,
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
    assert LMStudioAdapter.id() == :lm_studio
    assert is_map(LMStudioAdapter.capabilities(nil))
    assert is_map(LMStudioAdapter.capabilities("some-model"))
  end

  test "count_tokens/3 returns a chars/4 estimate without a network call" do
    messages = [%{role: :user, content: String.duplicate("y", 20)}]
    assert {:ok, 5} = LMStudioAdapter.count_tokens(messages, "some-model", [])
  end

  test "configured?/0 returns false cleanly when LMSTUDIO_BASE_URL is absent" do
    with_env_deleted("LMSTUDIO_BASE_URL", fn ->
      refute LMStudioAdapter.configured?()
    end)
  end

  test "execute/2 returns {:error, %Error{code: :provider_not_configured}} when unconfigured" do
    with_env_deleted("LMSTUDIO_BASE_URL", fn ->
      assert {:error, %Error{code: :provider_not_configured}} =
               LMStudioAdapter.execute(request())
    end)
  end

  test "health_check/1 returns an error rather than raising or hitting the network when unconfigured" do
    with_env_deleted("LMSTUDIO_BASE_URL", fn ->
      assert {:error, _} = LMStudioAdapter.health_check([])
    end)
  end

  test "list_models/1 short-circuits when unconfigured" do
    with_env_deleted("LMSTUDIO_BASE_URL", fn ->
      assert {:error, :provider_not_configured} = LMStudioAdapter.list_models([])
    end)
  end
end
