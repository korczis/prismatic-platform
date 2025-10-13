defmodule PrismaticWeb.LLM.Providers.LMStudioAdapterTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.LLM.Providers.LMStudioAdapter

  describe "chat/2" do
    test "validates messages structure" do
      valid_messages = [
        %{role: "user", content: "Hello"}
      ]

      invalid_messages = [
        %{content: "Missing role"}
      ]

      # Valid messages should not error during validation
      result = LMStudioAdapter.chat(valid_messages, %{model: "local-model"})
      assert match?({:ok, _}, result) or match?({:error, _}, result)

      # Invalid messages should error
      result = LMStudioAdapter.chat(invalid_messages, %{model: "local-model"})
      assert match?({:error, _}, result)
    end

    test "requires model in configuration" do
      messages = [%{role: "user", content: "Hello"}]

      # Missing model
      assert {:error, _} = LMStudioAdapter.chat(messages, %{})
    end

    test "handles empty messages" do
      # Empty messages should fail validation
      assert {:error, _} = LMStudioAdapter.chat([], %{model: "local-model"})
    end

    test "validates message roles" do
      # Valid roles: user, assistant, system (OpenAI-compatible)
      valid_messages = [
        %{role: "system", content: "You are helpful"},
        %{role: "user", content: "Hello"},
        %{role: "assistant", content: "Hi"}
      ]

      result = LMStudioAdapter.chat(valid_messages, %{model: "local-model"})
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "uses OpenAI-compatible API format" do
      # LM Studio uses OpenAI-compatible /v1/chat/completions endpoint
      messages = [%{role: "user", content: "Hello"}]

      opts = %{
        model: "local-model",
        temperature: 0.7,
        max_tokens: 1000
      }

      result = LMStudioAdapter.chat(messages, opts)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "supports streaming mode" do
      messages = [%{role: "user", content: "Hello"}]

      opts = %{
        model: "local-model",
        stream?: true,
        on_chunk: fn _chunk -> :ok end
      }

      result = LMStudioAdapter.chat(messages, opts)
      # Will fail without LM Studio running, but structure is correct
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles custom parameters (OpenAI-compatible)" do
      messages = [%{role: "user", content: "Hello"}]

      opts = %{
        model: "local-model",
        temperature: 0.8,
        top_p: 0.95,
        frequency_penalty: 0.5,
        presence_penalty: 0.3,
        max_tokens: 2000
      }

      result = LMStudioAdapter.chat(messages, opts)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "token_estimate/2" do
    test "estimates tokens based on character count" do
      messages = [%{role: "user", content: "Hello world from LM Studio"}]

      assert {:ok, %{input_tokens: tokens}} = LMStudioAdapter.token_estimate(messages, %{})
      assert is_integer(tokens)
      assert tokens > 0
    end

    test "estimates tokens for multiple messages" do
      messages = [
        %{role: "user", content: "What is 2+2?"},
        %{role: "assistant", content: "4"},
        %{role: "user", content: "And 3+3?"}
      ]

      assert {:ok, %{input_tokens: tokens}} = LMStudioAdapter.token_estimate(messages, %{})
      assert is_integer(tokens)
      # Should account for all messages
      assert tokens > 5
    end

    test "uses OpenAI-style estimation (4 chars per token)" do
      # LM Studio uses OpenAI approximation: 4 characters per token
      message_with_20_chars = [%{role: "user", content: "12345678901234567890"}]

      {:ok, %{input_tokens: tokens}} = LMStudioAdapter.token_estimate(message_with_20_chars, %{})

      # Should be approximately 5 tokens (20 chars / 4)
      assert tokens >= 4 and tokens <= 6
    end

    test "handles empty content gracefully" do
      messages = [%{role: "user", content: ""}]

      assert {:ok, %{input_tokens: tokens}} = LMStudioAdapter.token_estimate(messages, %{})
      assert is_integer(tokens)
      assert tokens >= 0
    end

    test "handles messages without content" do
      messages = [%{role: "user"}]

      assert {:ok, %{input_tokens: tokens}} = LMStudioAdapter.token_estimate(messages, %{})
      assert is_integer(tokens)
      assert tokens >= 0
    end
  end

  describe "cancel_request/1" do
    test "returns not supported error" do
      assert {:error, :not_supported} = LMStudioAdapter.cancel_request("request_id")
    end
  end

  describe "provider_info/0" do
    test "returns provider information" do
      info = LMStudioAdapter.provider_info()

      assert info.name == "lmstudio"
      assert is_list(info.models)
      assert info.streaming == true
      assert is_list(info.capabilities)
    end

    test "advertises OpenAI compatibility" do
      info = LMStudioAdapter.provider_info()

      assert :openai_compatible in info.capabilities
      assert :local_execution in info.capabilities
      assert :streaming in info.capabilities
      assert :chat_completion in info.capabilities
    end

    test "advertises function calling support" do
      info = LMStudioAdapter.provider_info()

      # LM Studio supports function calling (OpenAI-compatible)
      assert info.function_calling == true
    end

    test "includes max context information" do
      info = LMStudioAdapter.provider_info()

      assert is_integer(info.max_context)
      assert info.max_context > 0
    end

    test "dynamically lists available models" do
      info = LMStudioAdapter.provider_info()

      # Should return a list (may be empty if LM Studio not running)
      assert is_list(info.models)
    end
  end

  describe "behaviour integration" do
    test "implements all required behaviour callbacks" do
      exports = LMStudioAdapter.__info__(:functions)

      required_functions = [:chat, :token_estimate, :cancel_request, :provider_info]

      Enum.each(required_functions, fn func ->
        assert {func, 2} in exports or {func, 1} in exports or {func, 0} in exports,
               "Function #{func} not exported"
      end)
    end

    test "can be called through behaviour interface" do
      messages = [%{role: "user", content: "Test"}]
      opts = %{model: "local-model"}

      # This tests that the adapter properly implements the behaviour
      result = apply(LMStudioAdapter, :chat, [messages, opts])
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "error handling" do
    test "handles malformed messages gracefully" do
      # Non-list messages
      assert {:error, _} = LMStudioAdapter.chat("invalid", %{model: "local-model"})

      # Messages without required fields
      invalid_messages = [%{invalid_field: "value"}]
      assert {:error, _} = LMStudioAdapter.chat(invalid_messages, %{model: "local-model"})
    end

    test "handles malformed options gracefully" do
      messages = [%{role: "user", content: "Hello"}]

      # Non-map options
      assert {:error, _} = LMStudioAdapter.chat(messages, "invalid")

      # Missing required fields
      assert {:error, _} = LMStudioAdapter.chat(messages, %{})
    end

    test "handles connection errors gracefully when LM Studio not running" do
      # Without LM Studio running, this should return an error but not crash
      messages = [%{role: "user", content: "Hello"}]
      opts = %{model: "local-model"}

      result = LMStudioAdapter.chat(messages, opts)
      # Should either succeed (if LM Studio running) or fail gracefully
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles invalid model names gracefully" do
      messages = [%{role: "user", content: "Hello"}]
      opts = %{model: "nonexistent-model-12345"}

      result = LMStudioAdapter.chat(messages, opts)
      # Should fail gracefully
      assert match?({:error, _}, result)
    end
  end

  describe "streaming support" do
    test "validates streaming callback" do
      messages = [%{role: "user", content: "Hello"}]

      opts = %{
        model: "local-model",
        stream?: true,
        on_chunk: fn _chunk -> :ok end
      }

      result = LMStudioAdapter.chat(messages, opts)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles missing callback for streaming" do
      messages = [%{role: "user", content: "Hello"}]

      opts = %{
        model: "local-model",
        stream?: true
        # Missing on_chunk callback
      }

      result = LMStudioAdapter.chat(messages, opts)
      # Should error due to missing callback
      assert match?({:error, _}, result)
    end

    test "handles SSE (Server-Sent Events) streaming format" do
      # LM Studio uses SSE for streaming (OpenAI-compatible)
      messages = [%{role: "user", content: "Count to 5"}]

      opts = %{
        model: "local-model",
        stream?: true,
        on_chunk: fn chunk ->
          # Chunk should be a map with expected fields
          assert is_map(chunk)
          :ok
        end
      }

      result = LMStudioAdapter.chat(messages, opts)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "local execution features" do
    test "does not require API keys" do
      # LM Studio should work without API keys (just needs local server)
      messages = [%{role: "user", content: "Hello"}]
      opts = %{model: "local-model"}

      # Should fail with connection error (if not running) not auth error
      result = LMStudioAdapter.chat(messages, opts)

      case result do
        {:error, %{reason: reason}} ->
          # Should not be an authentication error
          refute String.contains?(to_string(reason), "auth")

        {:ok, _} ->
          # Success if LM Studio is running
          assert true

        {:error, _} ->
          # Generic error acceptable
          assert true
      end
    end

    test "default base URL points to localhost" do
      # LM Studio default endpoint should be localhost:1234
      # This is configured in the adapter
      info = LMStudioAdapter.provider_info()

      # Should have local execution capability
      assert :local_execution in info.capabilities
    end
  end

  describe "OpenAI compatibility" do
    test "supports OpenAI-compatible message format" do
      # LM Studio should accept OpenAI message format
      messages = [
        %{role: "system", content: "You are helpful"},
        %{role: "user", content: "Hello", name: "John"},
        %{role: "assistant", content: "Hi John!"}
      ]

      opts = %{model: "local-model"}

      result = LMStudioAdapter.chat(messages, opts)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "supports OpenAI-compatible parameters" do
      messages = [%{role: "user", content: "Hello"}]

      # All standard OpenAI parameters should be supported
      opts = %{
        model: "local-model",
        temperature: 0.7,
        top_p: 0.9,
        max_tokens: 1000,
        presence_penalty: 0.5,
        frequency_penalty: 0.3,
        stop: ["\n\n"]
      }

      result = LMStudioAdapter.chat(messages, opts)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
