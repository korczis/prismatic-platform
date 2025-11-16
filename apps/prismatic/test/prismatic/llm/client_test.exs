defmodule Prismatic.LLM.ClientTest do
  use ExUnit.Case, async: true
  doctest Prismatic.LLM.Client

  alias Prismatic.LLM.Client

  describe "run/3 with local adapter" do
    test "returns response with default model" do
      {:ok, response, usage} = Client.run(:local, "Hello, how are you?")

      assert is_binary(response)
      assert String.length(response) > 0

      assert is_map(usage)
      assert Map.has_key?(usage, :input_tokens)
      assert Map.has_key?(usage, :output_tokens)
      assert Map.has_key?(usage, :total_tokens)
    end

    test "accepts model option" do
      {:ok, response, usage} = Client.run(:local, "Test prompt", model: "llama3.1-8b")

      assert is_binary(response)
      assert is_map(usage)
    end

    test "supports streaming with callback" do
      chunks = []

      stream_fun = fn chunk ->
        send(self(), {:chunk, chunk})
      end

      {:ok, response, usage} = Client.run(:local, "Tell me a story", stream: stream_fun)

      # Should have received chunks
      chunks =
        receive_chunks([])
        |> Enum.reverse()

      assert length(chunks) > 0
      assert is_binary(response)
      assert is_map(usage)
    end

    test "estimates token usage" do
      prompt = "This is a test prompt for token estimation"
      {:ok, _response, usage} = Client.run(:local, prompt)

      assert usage.input_tokens > 0
      assert usage.output_tokens > 0
      assert usage.total_tokens == usage.input_tokens + usage.output_tokens
    end
  end

  describe "run/3 with different clients" do
    test "local client works" do
      {:ok, response, usage} = Client.run(:local, "Test")
      assert is_binary(response)
      assert is_map(usage)
    end

    # Note: These tests will only work if credentials are configured
    @tag :external
    test "claude client works with credentials" do
      if System.get_env("ANTHROPIC_API_KEY") do
        {:ok, response, usage} = Client.run(:claude, "Say hello")
        assert is_binary(response)
        assert is_map(usage)
      else
        :ok
      end
    end

    @tag :external
    test "openrouter client works with credentials" do
      if System.get_env("OPENROUTER_API_KEY") do
        {:ok, response, usage} = Client.run(:openrouter, "Say hello")
        assert is_binary(response)
        assert is_map(usage)
      else
        :ok
      end
    end
  end

  describe "error handling" do
    test "handles invalid client gracefully" do
      # The dispatcher should handle unknown clients
      # Currently it defaults to local, which should work
      {:ok, response, _usage} = Client.run(:invalid_client, "Test")
      assert is_binary(response)
    end
  end

  # Helper to collect chunks from mailbox
  defp receive_chunks(acc, timeout \\ 100) do
    receive do
      {:chunk, chunk} -> receive_chunks([chunk | acc], timeout)
    after
      timeout -> acc
    end
  end
end
