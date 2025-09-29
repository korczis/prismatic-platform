defmodule PrismaticWeb.LLM.Providers.OpenAIAdapterTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.LLM.Providers.OpenAIAdapter

  describe "chat/2" do
    test "returns demo response when API key is demo" do
      messages = [%{"role" => "user", "content" => "Hello"}]
      config = %{"api_key" => "demo", "model" => "gpt-4"}

      assert {:ok, response} = OpenAIAdapter.chat(messages, config)
      assert response["content"] =~ "OpenAI Demo Response"
      assert response["role"] == "assistant"
      assert is_map(response["usage"])
    end

    test "returns todo message for real API key" do
      messages = [%{"role" => "user", "content" => "Hello"}]
      config = %{"api_key" => "sk-real-key", "model" => "gpt-4"}

      assert {:ok, response} = OpenAIAdapter.chat(messages, config)
      assert response["content"] =~ "TODO: Implement real OpenAI API call"
      assert response["role"] == "assistant"
    end

    test "validates required config parameters" do
      messages = [%{"role" => "user", "content" => "Hello"}]

      # Missing API key
      assert {:error, error} = OpenAIAdapter.chat(messages, %{"model" => "gpt-4"})
      assert error =~ "Missing required config"

      # Missing model
      assert {:error, error} = OpenAIAdapter.chat(messages, %{"api_key" => "sk-test"})
      assert error =~ "Missing required config"
    end

    test "handles empty messages" do
      config = %{"api_key" => "demo", "model" => "gpt-4"}

      assert {:ok, response} = OpenAIAdapter.chat([], config)
      assert response["content"] =~ "No messages provided"
    end

    test "includes conversation context in demo response" do
      messages = [
        %{"role" => "system", "content" => "You are helpful"},
        %{"role" => "user", "content" => "What's 2+2?"}
      ]

      config = %{"api_key" => "demo", "model" => "gpt-4"}

      assert {:ok, response} = OpenAIAdapter.chat(messages, config)
      assert response["content"] =~ "2 messages"
      assert response["content"] =~ "What's 2+2?"
    end

    test "uses provided model in demo response" do
      messages = [%{"role" => "user", "content" => "Hello"}]
      config = %{"api_key" => "demo", "model" => "gpt-3.5-turbo"}

      assert {:ok, response} = OpenAIAdapter.chat(messages, config)
      assert response["content"] =~ "gpt-3.5-turbo"
    end
  end

  describe "stream_chat/3" do
    test "returns not implemented error" do
      messages = [%{"role" => "user", "content" => "Hello"}]
      config = %{"api_key" => "demo", "model" => "gpt-4"}
      callback = fn _ -> :ok end

      assert {:error, "Streaming not implemented yet"} =
               OpenAIAdapter.stream_chat(messages, config, callback)
    end
  end

  describe "token_estimate/2" do
    test "estimates tokens for demo mode" do
      messages = [
        %{"role" => "user", "content" => "Hello world"},
        %{"role" => "assistant", "content" => "Hi there!"}
      ]

      config = %{"api_key" => "demo", "model" => "gpt-4"}

      assert {:ok, tokens} = OpenAIAdapter.token_estimate(messages, config)
      assert is_integer(tokens)
      assert tokens > 0
    end

    test "includes model overhead in estimation" do
      messages = [%{"role" => "user", "content" => "Hi"}]
      config = %{"api_key" => "demo", "model" => "gpt-4"}

      assert {:ok, tokens} = OpenAIAdapter.token_estimate(messages, config)
      # Should include base overhead even for short message
      assert tokens >= 10
    end

    test "handles empty messages" do
      config = %{"api_key" => "demo", "model" => "gpt-4"}

      assert {:ok, tokens} = OpenAIAdapter.token_estimate([], config)
      # Base overhead only
      assert tokens == 5
    end

    test "validates required config for token estimation" do
      messages = [%{"role" => "user", "content" => "Hello"}]

      assert {:error, error} = OpenAIAdapter.token_estimate(messages, %{})
      assert error =~ "Missing required config"
    end
  end

  describe "cancel_request/1" do
    test "returns not implemented error" do
      assert {:error, "Request cancellation not implemented yet"} =
               OpenAIAdapter.cancel_request("request_id")
    end
  end

  # Test integration with behaviour helpers
  describe "provider behaviour integration" do
    test "can be called through behaviour interface" do
      messages = [%{"role" => "user", "content" => "Test"}]
      config = %{"api_key" => "demo", "model" => "gpt-4"}

      # This tests that the adapter properly implements the behaviour
      assert {:ok, response} = apply(OpenAIAdapter, :chat, [messages, config])
      assert is_map(response)
      assert Map.has_key?(response, "content")
      assert Map.has_key?(response, "role")
    end

    test "handles behaviour validation" do
      # Test that the module exports the required functions
      exports = OpenAIAdapter.__info__(:functions)

      required_functions = [:chat, :stream_chat, :token_estimate, :cancel_request]

      Enum.each(required_functions, fn func ->
        assert {func, 2} in exports or {func, 3} in exports or {func, 1} in exports,
               "Function #{func} not exported"
      end)
    end
  end

  describe "error handling" do
    test "handles malformed config gracefully" do
      messages = [%{"role" => "user", "content" => "Hello"}]

      # Non-map config
      assert {:error, _} = OpenAIAdapter.chat(messages, "invalid")

      # Config with wrong types
      assert {:error, _} = OpenAIAdapter.chat(messages, %{"api_key" => 123})
    end

    test "handles malformed messages gracefully" do
      config = %{"api_key" => "demo", "model" => "gpt-4"}

      # Non-list messages
      assert {:error, _} = OpenAIAdapter.chat("invalid", config)

      # Messages with missing fields
      # Missing role
      invalid_messages = [%{"content" => "Hello"}]
      assert {:error, _} = OpenAIAdapter.chat(invalid_messages, config)
    end
  end
end
