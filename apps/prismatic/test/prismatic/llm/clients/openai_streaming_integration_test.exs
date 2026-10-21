defmodule Prismatic.LLM.Clients.OpenAIStreamingIntegrationTest do
  @moduledoc """
  Integration tests for OpenAI streaming client.

  These tests verify the complete SSE streaming pipeline:
  - Real-time token streaming
  - Error handling and recovery
  - Usage tracking
  - Stream interruption
  - Connection failures
  """

  # async: false because "mock streaming tests" mutates the OPENAI_API_KEY env var.
  use ExUnit.Case, async: false

  alias Prismatic.LLM.Clients.OpenAI

  # Skip the live tests when no API key is configured. `not/1` only accepts a boolean,
  # so `not System.get_env(...)` raised ArgumentError and the file never compiled.
  @skip_integration is_nil(System.get_env("OPENAI_API_KEY"))

  describe "streaming integration" do
    @tag :integration
    @tag :live_network
    @tag skip: @skip_integration
    test "streams tokens in real-time from OpenAI" do
      if @skip_integration do
        IO.puts("Skipping OpenAI integration test - no API key configured")
        assert true
      else
        stream_fun = fn token ->
          # Simulate real-time processing
          send(self(), {:token, token})
        end

        {:ok, response, usage} =
          OpenAI.run(
            "gpt-3.5-turbo",
            "Say 'Hello streaming world' in exactly those words",
            stream: stream_fun,
            max_tokens: 10
          )

        # Verify we received tokens
        received_tokens = collect_tokens([])
        assert received_tokens != []

        # Verify complete response
        assert is_binary(response)
        assert String.contains?(response, "Hello")

        # Verify usage tracking
        assert usage.input_tokens > 0
        assert usage.output_tokens > 0
        assert usage.total_tokens == usage.input_tokens + usage.output_tokens
      end
    end

    @tag :integration
    @tag :live_network
    @tag skip: @skip_integration
    test "handles streaming errors gracefully" do
      if @skip_integration do
        assert true
      else
        # Test with invalid model
        stream_fun = fn _token -> :ok end

        result =
          OpenAI.run(
            "invalid-model-name",
            "Test prompt",
            stream: stream_fun
          )

        assert {:error, _reason} = result
      end
    end
  end

  describe "mock streaming tests" do
    test "streaming with an empty API key returns the typed config error" do
      original_key = System.get_env("OPENAI_API_KEY")

      on_exit(fn ->
        if original_key do
          System.put_env("OPENAI_API_KEY", original_key)
        else
          System.delete_env("OPENAI_API_KEY")
        end
      end)

      System.put_env("OPENAI_API_KEY", "")
      test_pid = self()

      stream_fun = fn token -> send(test_pid, {:token, token}) end

      result = OpenAI.run("gpt-4o", "Test streaming without a key", stream: stream_fun)

      assert {:error, {:config, {:empty_env, "OPENAI_API_KEY"}}} = result
      refute match?({:ok, _, _}, result), "a Local mock response came back"
      assert collect_tokens([]) == []
    end
  end

  defp collect_tokens(acc) do
    receive do
      {:token, token} -> collect_tokens([token | acc])
    after
      100 -> Enum.reverse(acc)
    end
  end
end
