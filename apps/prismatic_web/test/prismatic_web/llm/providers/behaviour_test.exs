defmodule PrismaticWeb.LLM.Providers.BehaviourTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.LLM.Providers.Behaviour

  # Test implementation for behaviour verification
  defmodule TestProvider do
    @moduledoc false
    @behaviour Behaviour

    @impl true
    def chat(messages, config) do
      if config[:fail] do
        {:error, "Test failure"}
      else
        response = %{
          "content" => "Test response",
          "role" => "assistant",
          "usage" => %{"tokens" => 50}
        }

        {:ok, response}
      end
    end

    @impl true
    def stream_chat(_messages, _config, _callback) do
      {:error, "Streaming not implemented"}
    end

    @impl true
    def token_estimate(messages, _config) do
      # Simple estimation based on message count
      tokens = length(messages) * 10
      {:ok, tokens}
    end

    @impl true
    def cancel_request(request_id) do
      if request_id == "valid_id" do
        :ok
      else
        {:error, "Request not found"}
      end
    end
  end

  describe "provider_available?/1" do
    test "returns true for available providers" do
      assert Behaviour.provider_available?("openai")
      assert Behaviour.provider_available?("anthropic")
      assert Behaviour.provider_available?("ollama")
      assert Behaviour.provider_available?("lm_studio")
    end

    test "returns false for unavailable providers" do
      refute Behaviour.provider_available?("invalid_provider")
      refute Behaviour.provider_available?("")
      refute Behaviour.provider_available?(nil)
    end
  end

  describe "list_available_providers/0" do
    test "returns list of available providers" do
      providers = Behaviour.list_available_providers()
      assert "openai" in providers
      assert "anthropic" in providers
      assert "ollama" in providers
      assert "lm_studio" in providers
      assert length(providers) == 4
    end
  end

  describe "get_provider_module/1" do
    test "returns correct modules for providers" do
      assert {:ok, PrismaticWeb.LLM.Providers.OpenAIAdapter} =
               Behaviour.get_provider_module("openai")

      assert {:ok, PrismaticWeb.LLM.Providers.AnthropicAdapter} =
               Behaviour.get_provider_module("anthropic")

      assert {:ok, PrismaticWeb.LLM.Providers.OllamaAdapter} =
               Behaviour.get_provider_module("ollama")

      assert {:ok, PrismaticWeb.LLM.Providers.LMStudioAdapter} =
               Behaviour.get_provider_module("lm_studio")
    end

    test "returns error for invalid providers" do
      assert {:error, "Provider not found"} =
               Behaviour.get_provider_module("invalid")
    end
  end

  describe "validate_config/2" do
    test "validates openai config" do
      valid_config = %{
        "api_key" => "sk-test",
        "model" => "gpt-4",
        "temperature" => 0.7
      }

      assert :ok = Behaviour.validate_config("openai", valid_config)

      invalid_config = %{"model" => "gpt-4"}
      assert {:error, _} = Behaviour.validate_config("openai", invalid_config)
    end

    test "validates anthropic config" do
      valid_config = %{
        "api_key" => "sk-ant-test",
        "model" => "claude-3-sonnet-20240229",
        "max_tokens" => 1000
      }

      assert :ok = Behaviour.validate_config("anthropic", valid_config)

      invalid_config = %{"model" => "claude-3-sonnet-20240229"}
      assert {:error, _} = Behaviour.validate_config("anthropic", invalid_config)
    end

    test "validates ollama config" do
      valid_config = %{
        "base_url" => "http://localhost:11434",
        "model" => "llama2"
      }

      assert :ok = Behaviour.validate_config("ollama", valid_config)

      invalid_config = %{"model" => "llama2"}
      assert {:error, _} = Behaviour.validate_config("ollama", invalid_config)
    end

    test "validates lm_studio config" do
      valid_config = %{
        "base_url" => "http://localhost:1234",
        "model" => "local-model"
      }

      assert :ok = Behaviour.validate_config("lm_studio", valid_config)

      invalid_config = %{"model" => "local-model"}
      assert {:error, _} = Behaviour.validate_config("lm_studio", invalid_config)
    end

    test "returns error for invalid provider" do
      assert {:error, "Provider not found"} =
               Behaviour.validate_config("invalid", %{})
    end
  end

  describe "normalize_response/1" do
    test "normalizes various response formats" do
      # OpenAI format
      openai_response = %{
        "choices" => [
          %{
            "message" => %{
              "content" => "Hello world",
              "role" => "assistant"
            }
          }
        ],
        "usage" => %{"total_tokens" => 50}
      }

      normalized = Behaviour.normalize_response(openai_response)
      assert normalized.content == "Hello world"
      assert normalized.role == "assistant"
      assert normalized.usage.total_tokens == 50

      # Anthropic format
      anthropic_response = %{
        "content" => [%{"text" => "Hello world"}],
        "role" => "assistant",
        "usage" => %{"input_tokens" => 10, "output_tokens" => 40}
      }

      normalized = Behaviour.normalize_response(anthropic_response)
      assert normalized.content == "Hello world"
      assert normalized.role == "assistant"
      assert normalized.usage.total_tokens == 50

      # Simple format
      simple_response = %{
        "content" => "Hello world",
        "role" => "assistant"
      }

      normalized = Behaviour.normalize_response(simple_response)
      assert normalized.content == "Hello world"
      assert normalized.role == "assistant"
      assert normalized.usage.total_tokens == 0
    end
  end

  describe "format_messages/1" do
    test "formats messages for provider consumption" do
      messages = [
        %{role: "system", content: "You are helpful"},
        %{role: "user", content: "Hello"},
        %{role: "assistant", content: "Hi there"}
      ]

      formatted = Behaviour.format_messages(messages)

      assert length(formatted) == 3

      assert Enum.all?(formatted, fn msg ->
               Map.has_key?(msg, "role") && Map.has_key?(msg, "content")
             end)
    end

    test "handles empty message list" do
      assert [] = Behaviour.format_messages([])
    end

    test "converts atoms to strings" do
      messages = [%{role: :user, content: "Hello"}]
      formatted = Behaviour.format_messages(messages)

      assert [%{"role" => "user", "content" => "Hello"}] = formatted
    end
  end

  # Test that our TestProvider implements the behaviour correctly
  describe "TestProvider implementation" do
    test "implements chat/2 correctly" do
      messages = [%{"role" => "user", "content" => "Hello"}]

      assert {:ok, response} = TestProvider.chat(messages, %{})
      assert response["content"] == "Test response"
      assert response["role"] == "assistant"

      assert {:error, "Test failure"} = TestProvider.chat(messages, %{fail: true})
    end

    test "implements token_estimate/2 correctly" do
      messages = [%{"role" => "user", "content" => "Hello"}]

      assert {:ok, tokens} = TestProvider.token_estimate(messages, %{})
      assert tokens == 10
    end

    test "implements cancel_request/1 correctly" do
      assert :ok = TestProvider.cancel_request("valid_id")
      assert {:error, "Request not found"} = TestProvider.cancel_request("invalid_id")
    end

    test "stream_chat returns not implemented error" do
      messages = [%{"role" => "user", "content" => "Hello"}]
      callback = fn _ -> :ok end

      assert {:error, "Streaming not implemented"} =
               TestProvider.stream_chat(messages, %{}, callback)
    end
  end
end
