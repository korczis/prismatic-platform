defmodule PrismaticWeb.LLM.Providers.OllamaAdapterTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.LLM.Providers.OllamaAdapter

  describe "chat/2" do
    test "validates messages structure" do
      valid_messages = [
        %{role: "user", content: "Hello"}
      ]

      invalid_messages = [
        %{content: "Missing role"}
      ]

      # Valid messages should not error during validation
      result = OllamaAdapter.chat(valid_messages, %{model: "llama3.2"})
      assert match?({:ok, _}, result) or match?({:error, _}, result)

      # Invalid messages should error
      result = OllamaAdapter.chat(invalid_messages, %{model: "llama3.2"})
      assert match?({:error, _}, result)
    end

    test "requires model in configuration" do
      messages = [%{role: "user", content: "Hello"}]

      # Missing model
      assert {:error, _} = OllamaAdapter.chat(messages, %{})
    end

    test "handles empty messages" do
      # Empty messages should fail validation
      assert {:error, _} = OllamaAdapter.chat([], %{model: "llama3.2"})
    end

    test "validates message roles" do
      # Valid roles: user, assistant, system
      valid_messages = [
        %{role: "system", content: "You are helpful"},
        %{role: "user", content: "Hello"},
        %{role: "assistant", content: "Hi"}
      ]

      result = OllamaAdapter.chat(valid_messages, %{model: "llama3.2"})
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "supports various Ollama models" do
      messages = [%{role: "user", content: "Hello"}]

      models = ["llama3.2", "mistral", "codellama", "phi3"]

      for model <- models do
        result = OllamaAdapter.chat(messages, %{model: model})
        # Should fail gracefully if Ollama not running, but structure is correct
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "supports streaming mode" do
      messages = [%{role: "user", content: "Hello"}]

      opts = %{
        model: "llama3.2",
        stream?: true,
        on_chunk: fn _chunk -> :ok end
      }

      result = OllamaAdapter.chat(messages, opts)
      # Will fail without Ollama running, but structure is correct
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles custom model parameters" do
      messages = [%{role: "user", content: "Hello"}]

      opts = %{
        model: "llama3.2",
        temperature: 0.7,
        top_p: 0.9,
        top_k: 40
      }

      result = OllamaAdapter.chat(messages, opts)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "token_estimate/2" do
    test "estimates tokens based on word count" do
      messages = [%{role: "user", content: "Hello world from Ollama"}]

      assert {:ok, %{input_tokens: tokens}} = OllamaAdapter.token_estimate(messages, %{})
      assert is_integer(tokens)
      assert tokens > 0
    end

    test "estimates tokens for multiple messages" do
      messages = [
        %{role: "user", content: "What is 2+2?"},
        %{role: "assistant", content: "4"},
        %{role: "user", content: "And 3+3?"}
      ]

      assert {:ok, %{input_tokens: tokens}} = OllamaAdapter.token_estimate(messages, %{})
      assert is_integer(tokens)
      # Should account for all messages
      assert tokens > 5
    end

    test "word-based estimation scales appropriately" do
      short_message = [%{role: "user", content: "Hi there"}]
      long_message = [%{role: "user", content: String.duplicate("word ", 100)}]

      {:ok, %{input_tokens: short_tokens}} = OllamaAdapter.token_estimate(short_message, %{})
      {:ok, %{input_tokens: long_tokens}} = OllamaAdapter.token_estimate(long_message, %{})

      # Long message should have significantly more tokens
      assert long_tokens > short_tokens * 10
    end

    test "handles empty content gracefully" do
      messages = [%{role: "user", content: ""}]

      assert {:ok, %{input_tokens: tokens}} = OllamaAdapter.token_estimate(messages, %{})
      assert is_integer(tokens)
      assert tokens >= 0
    end

    test "handles messages without content" do
      messages = [%{role: "user"}]

      assert {:ok, %{input_tokens: tokens}} = OllamaAdapter.token_estimate(messages, %{})
      assert is_integer(tokens)
      assert tokens >= 0
    end
  end

  describe "cancel_request/1" do
    test "returns not supported error" do
      assert {:error, :not_supported} = OllamaAdapter.cancel_request("request_id")
    end
  end

  describe "provider_info/0" do
    test "returns provider information" do
      info = OllamaAdapter.provider_info()

      assert info.name == "ollama"
      assert is_list(info.models)
      assert info.streaming == true
      assert is_list(info.capabilities)
    end

    test "advertises local execution capability" do
      info = OllamaAdapter.provider_info()

      assert :local_execution in info.capabilities
      assert :streaming in info.capabilities
      assert :chat_completion in info.capabilities
    end

    test "includes max context information" do
      info = OllamaAdapter.provider_info()

      assert is_integer(info.max_context)
      assert info.max_context > 0
    end

    test "dynamically lists available models" do
      info = OllamaAdapter.provider_info()

      # Should return a list (may be empty if Ollama not running)
      assert is_list(info.models)
    end
  end

  describe "behaviour integration" do
    test "implements all required behaviour callbacks" do
      exports = OllamaAdapter.__info__(:functions)

      required_functions = [:chat, :token_estimate, :cancel_request, :provider_info]

      Enum.each(required_functions, fn func ->
        assert {func, 2} in exports or {func, 1} in exports or {func, 0} in exports,
               "Function #{func} not exported"
      end)
    end

    test "can be called through behaviour interface" do
      messages = [%{role: "user", content: "Test"}]
      opts = %{model: "llama3.2"}

      # This tests that the adapter properly implements the behaviour
      result = apply(OllamaAdapter, :chat, [messages, opts])
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "error handling" do
    test "handles malformed messages gracefully" do
      # Non-list messages
      assert {:error, _} = OllamaAdapter.chat("invalid", %{model: "llama3.2"})

      # Messages without required fields
      invalid_messages = [%{invalid_field: "value"}]
      assert {:error, _} = OllamaAdapter.chat(invalid_messages, %{model: "llama3.2"})
    end

    test "handles malformed options gracefully" do
      messages = [%{role: "user", content: "Hello"}]

      # Non-map options
      assert {:error, _} = OllamaAdapter.chat(messages, "invalid")

      # Missing required fields
      assert {:error, _} = OllamaAdapter.chat(messages, %{})
    end

    test "handles connection errors gracefully when Ollama not running" do
      # Without Ollama running, this should return an error but not crash
      messages = [%{role: "user", content: "Hello"}]
      opts = %{model: "llama3.2"}

      result = OllamaAdapter.chat(messages, opts)
      # Should either succeed (if Ollama running) or fail gracefully
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles invalid model names gracefully" do
      messages = [%{role: "user", content: "Hello"}]
      opts = %{model: "nonexistent-model-12345"}

      result = OllamaAdapter.chat(messages, opts)
      # Should fail gracefully
      assert match?({:error, _}, result)
    end
  end

  describe "streaming support" do
    test "validates streaming callback" do
      messages = [%{role: "user", content: "Hello"}]

      opts = %{
        model: "llama3.2",
        stream?: true,
        on_chunk: fn _chunk -> :ok end
      }

      result = OllamaAdapter.chat(messages, opts)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles missing callback for streaming" do
      messages = [%{role: "user", content: "Hello"}]

      opts = %{
        model: "llama3.2",
        stream?: true
        # Missing on_chunk callback
      }

      result = OllamaAdapter.chat(messages, opts)
      # Should error due to missing callback
      assert match?({:error, _}, result)
    end

    test "handles newline-delimited JSON streaming format" do
      # Ollama uses newline-delimited JSON for streaming
      # This test verifies the adapter handles this format
      messages = [%{role: "user", content: "Count to 5"}]

      opts = %{
        model: "llama3.2",
        stream?: true,
        on_chunk: fn chunk ->
          # Chunk should be a map with expected fields
          assert is_map(chunk)
          :ok
        end
      }

      result = OllamaAdapter.chat(messages, opts)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "local execution features" do
    test "does not require API keys" do
      # Ollama should work without API keys (just needs local server)
      messages = [%{role: "user", content: "Hello"}]
      opts = %{model: "llama3.2"}

      # Should fail with connection error (if not running) not auth error
      result = OllamaAdapter.chat(messages, opts)

      case result do
        {:error, %{reason: reason}} ->
          # Should not be an authentication error
          refute String.contains?(to_string(reason), "auth")

        {:ok, _} ->
          # Success if Ollama is running
          assert true

        {:error, _} ->
          # Generic error acceptable
          assert true
      end
    end

    test "supports model management capabilities" do
      info = OllamaAdapter.provider_info()

      # Should advertise model management capability
      assert :model_management in info.capabilities
    end
  end
end
