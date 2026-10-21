defmodule Prismatic.LLM.Client.OpenAITest do
  @moduledoc """
  Tests for the `Prismatic.LLM.Client.OpenAI` facade.

  The facade maps `Prismatic.LLM.Clients.OpenAI` results into chat-style maps and
  passes every `{:error, reason}` through unchanged. HTTP is served by a
  `Req.Test` stub injected through
  `config :prismatic, Prismatic.LLM.Clients.OpenAI, req_options: [...]`, so no
  socket is opened. The suite is `async: false` because it mutates
  `OPENAI_API_KEY` and application env; `setup` restores both.
  """

  use ExUnit.Case, async: false

  alias Prismatic.LLM.Client.OpenAI, as: Facade
  alias Prismatic.LLM.Clients.OpenAI, as: OpenAIClient

  @stub OpenAIClient
  @missing {:config, {:missing_env, "OPENAI_API_KEY"}}
  @empty {:config, {:empty_env, "OPENAI_API_KEY"}}

  setup do
    original_api_key = System.get_env("OPENAI_API_KEY")
    original_app_env = Application.fetch_env(:prismatic, OpenAIClient)
    test_pid = self()

    Application.put_env(:prismatic, OpenAIClient, req_options: [plug: {Req.Test, @stub}])

    Req.Test.stub(@stub, fn conn ->
      send(test_pid, :openai_hit)

      Req.Test.json(conn, %{
        "choices" => [%{"message" => %{"role" => "assistant", "content" => "Hello there"}}],
        "usage" => %{"prompt_tokens" => 5, "completion_tokens" => 2, "total_tokens" => 7}
      })
    end)

    on_exit(fn ->
      if original_api_key do
        System.put_env("OPENAI_API_KEY", original_api_key)
      else
        System.delete_env("OPENAI_API_KEY")
      end

      case original_app_env do
        {:ok, value} -> Application.put_env(:prismatic, OpenAIClient, value)
        :error -> Application.delete_env(:prismatic, OpenAIClient)
      end
    end)

    :ok
  end

  describe "chat/2 with an API key" do
    test "maps the client result into a chat response" do
      System.put_env("OPENAI_API_KEY", "sk-test-facade")

      assert {:ok, %{content: "Hello there", model: "gpt-4o", usage: usage}} =
               Facade.chat([%{role: "user", content: "Hi"}])

      assert usage == %{input_tokens: 5, output_tokens: 2, total_tokens: 7}
      assert_received :openai_hit
    end
  end

  describe "missing or empty API key" do
    for {label, key_value, expected} <- [
          {"unset", nil, @missing},
          {"empty", "", @empty}
        ] do
      @key_value key_value
      @expected expected

      test "chat/2 passes the typed config error through when the key is #{label}" do
        put_key(@key_value)

        assert Facade.chat([%{role: "user", content: "Hi"}]) == {:error, @expected}
        refute_received :openai_hit
      end

      test "stream_chat/2 passes the typed config error through when the key is #{label}" do
        put_key(@key_value)

        assert Facade.stream_chat([%{role: "user", content: "Hi"}]) == {:error, @expected}
        refute_received {:chunk, _}
        refute_received :openai_hit
      end

      test "health_check/0,1 return the typed config error when the key is #{label}" do
        put_key(@key_value)

        assert Facade.health_check() == {:error, @expected}
        assert Facade.health_check(verbose: true) == {:error, @expected}
      end
    end
  end

  describe "health_check/0 with an API key" do
    test "returns :ok without an HTTP call" do
      System.put_env("OPENAI_API_KEY", "sk-test-facade")

      assert Facade.health_check() == :ok
      refute_received :openai_hit
    end
  end

  defp put_key(nil), do: System.delete_env("OPENAI_API_KEY")
  defp put_key(value), do: System.put_env("OPENAI_API_KEY", value)
end
