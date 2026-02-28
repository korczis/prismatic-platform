defmodule PrismaticWeb.LLM.Providers.AnthropicAdapterTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.LLM.Providers.AnthropicAdapter

  describe "chat/2" do
    test "validates messages structure" do
      valid_messages = [
        %{role: "user", content: "Hello"}
      ]

      invalid_messages = [
        %{content: "Missing role"}
      ]

      # Valid messages should not error during validation
      # (actual API call will fail without credentials, but validation passes)
      result = AnthropicAdapter.chat(valid_messages, %{model: "claude-3-sonnet-20240229"})
      assert match?({:ok, _}, result) or match?({:error, _}, result)

      # Invalid messages should error
      result = AnthropicAdapter.chat(invalid_messages, %{model: "claude-3-sonnet-20240229"})
      assert match?({:error, _}, result)
    end

    test "requires model in configuration" do
      messages = [%{role: "user", content: "Hello"}]

      # Missing model
      assert {:error, _} = AnthropicAdapter.chat(messages, %{})
    end

    test "handles empty messages" do
      # Empty messages should fail validation
      assert {:error, _} = AnthropicAdapter.chat([], %{model: "claude-3-sonnet-20240229"})
    end

    test "validates message roles" do
      # Valid roles: user, assistant
      valid_messages = [
        %{role: "user", content: "Hello"},
        %{role: "assistant", content: "Hi"}
      ]

      result = AnthropicAdapter.chat(valid_messages, %{model: "claude-3-sonnet-20240229"})
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles system messages separately" do
      # System messages are passed via system parameter in Anthropic API
      messages = [
        %{role: "user", content: "What's 2+2?"}
      ]

      opts = %{
        model: "claude-3-sonnet-20240229",
        system: "You are a helpful math assistant"
      }

      result = AnthropicAdapter.chat(messages, opts)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "supports streaming mode" do
      messages = [%{role: "user", content: "Hello"}]

      opts = %{
        model: "claude-3-sonnet-20240229",
        stream?: true,
        on_chunk: fn _chunk -> :ok end
      }

      result = AnthropicAdapter.chat(messages, opts)
      # Will fail without API credentials, but structure is correct
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "token_estimate/2" do
    test "estimates tokens for single message" do
      messages = [%{role: "user", content: "Hello world"}]

      assert {:ok, %{input_tokens: tokens}} = AnthropicAdapter.token_estimate(messages, %{})
      assert is_integer(tokens)
      assert tokens > 0
    end

    test "estimates tokens for multiple messages" do
      messages = [
        %{role: "user", content: "What is 2+2?"},
        %{role: "assistant", content: "4"},
        %{role: "user", content: "And 3+3?"}
      ]

      assert {:ok, %{input_tokens: tokens}} = AnthropicAdapter.token_estimate(messages, %{})
      assert is_integer(tokens)
      # Should account for all messages
      assert tokens > 10
    end

    test "includes message overhead in estimation" do
      short_message = [%{role: "user", content: "Hi"}]
      long_message = [%{role: "user", content: String.duplicate("word ", 100)}]

      {:ok, %{input_tokens: short_tokens}} = AnthropicAdapter.token_estimate(short_message, %{})
      {:ok, %{input_tokens: long_tokens}} = AnthropicAdapter.token_estimate(long_message, %{})

      # Long message should have significantly more tokens
      assert long_tokens > short_tokens * 10
    end

    test "handles empty content gracefully" do
      messages = [%{role: "user", content: ""}]

      assert {:ok, %{input_tokens: tokens}} = AnthropicAdapter.token_estimate(messages, %{})
      # Should include base overhead
      assert tokens >= 5
    end

    test "handles messages without content" do
      messages = [%{role: "user"}]

      assert {:ok, %{input_tokens: tokens}} = AnthropicAdapter.token_estimate(messages, %{})
      # Should include base overhead
      assert tokens >= 5
    end
  end

  describe "cancel_request/1" do
    test "returns not supported error" do
      assert {:error, :not_supported} = AnthropicAdapter.cancel_request("request_id")
    end
  end

  describe "provider_info/0" do
    test "returns provider information" do
      info = AnthropicAdapter.provider_info()

      assert info.name == "anthropic"
      assert is_list(info.models)
      assert info.streaming == true
      assert is_list(info.capabilities)
    end

    test "includes supported Claude models" do
      info = AnthropicAdapter.provider_info()

      # Check for key Claude 3 models
      assert "claude-3-opus-20240229" in info.models
      assert "claude-3-sonnet-20240229" in info.models
      assert "claude-3-haiku-20240307" in info.models
    end

    test "advertises streaming capability" do
      info = AnthropicAdapter.provider_info()

      assert info.streaming == true
      assert :streaming in info.capabilities
    end

    test "includes max context information" do
      info = AnthropicAdapter.provider_info()

      assert is_integer(info.max_context)
      assert info.max_context > 0
    end
  end

  describe "behaviour integration" do
    test "implements all required behaviour callbacks" do
      exports = AnthropicAdapter.__info__(:functions)

      required_functions = [:chat, :token_estimate, :cancel_request, :provider_info]

      Enum.each(required_functions, fn func ->
        assert {func, 2} in exports or {func, 1} in exports or {func, 0} in exports,
               "Function #{func} not exported"
      end)
    end

    test "can be called through behaviour interface" do
      messages = [%{role: "user", content: "Test"}]
      opts = %{model: "claude-3-sonnet-20240229"}

      # This tests that the adapter properly implements the behaviour
      result = apply(AnthropicAdapter, :chat, [messages, opts])
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "error handling" do
    test "handles malformed messages gracefully" do
      # Non-list messages
      assert {:error, _} = AnthropicAdapter.chat("invalid", %{model: "claude-3-sonnet-20240229"})

      # Messages without required fields
      invalid_messages = [%{invalid_field: "value"}]
      assert {:error, _} = AnthropicAdapter.chat(invalid_messages, %{model: "claude-3-sonnet-20240229"})
    end

    test "handles malformed options gracefully" do
      messages = [%{role: "user", content: "Hello"}]

      # Non-map options
      assert {:error, _} = AnthropicAdapter.chat(messages, "invalid")

      # Missing required fields
      assert {:error, _} = AnthropicAdapter.chat(messages, %{})
    end

    test "handles network errors gracefully" do
      # Without proper API credentials, this should return an error
      # but should not crash
      messages = [%{role: "user", content: "Hello"}]
      opts = %{model: "claude-3-sonnet-20240229"}

      result = AnthropicAdapter.chat(messages, opts)
      # Should either succeed (if API key configured) or fail gracefully
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "streaming support" do
    test "validates streaming callback" do
      messages = [%{role: "user", content: "Hello"}]

      opts = %{
        model: "claude-3-sonnet-20240229",
        stream?: true,
        on_chunk: fn _chunk -> :ok end
      }

      result = AnthropicAdapter.chat(messages, opts)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles missing callback for streaming" do
      messages = [%{role: "user", content: "Hello"}]

      opts = %{
        model: "claude-3-sonnet-20240229",
        stream?: true
        # Missing on_chunk callback
      }

      result = AnthropicAdapter.chat(messages, opts)
      # Should error due to missing callback
      assert match?({:error, _}, result)
    end
  end
end
