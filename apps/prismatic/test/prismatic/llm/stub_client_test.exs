defmodule Prismatic.LLM.StubClientTest do
  use ExUnit.Case, async: true

  alias Prismatic.LLM.StubClient

  @moduletag :llm_backend

  describe "list_providers/0" do
    test "returns exactly 4 providers" do
      providers = StubClient.list_providers()

      assert length(providers) == 4
    end

    test "includes OpenAI provider" do
      providers = StubClient.list_providers()

      openai = Enum.find(providers, &(&1.id == "openai"))

      assert openai
      assert openai.name == "OpenAI"
      assert openai.icon == "cpu-chip"
    end

    test "includes Anthropic provider" do
      providers = StubClient.list_providers()

      anthropic = Enum.find(providers, &(&1.id == "anthropic"))

      assert anthropic
      assert anthropic.name == "Anthropic"
      assert anthropic.icon == "sparkles"
    end

    test "includes Google provider" do
      providers = StubClient.list_providers()

      google = Enum.find(providers, &(&1.id == "google"))

      assert google
      assert google.name == "Google"
      assert google.icon == "cube"
    end

    test "includes Mistral provider" do
      providers = StubClient.list_providers()

      mistral = Enum.find(providers, &(&1.id == "mistral"))

      assert mistral
      assert mistral.name == "Mistral"
      assert mistral.icon == "bolt"
    end

    test "all providers have required fields" do
      providers = StubClient.list_providers()

      for provider <- providers do
        assert provider.id
        assert provider.name
        assert provider.icon
        assert is_list(provider.models)
      end
    end
  end

  describe "capabilities/1" do
    test "returns capabilities for OpenAI" do
      capabilities = StubClient.capabilities("openai")

      assert capabilities.streaming == true
      assert capabilities.function_calling == true
      assert capabilities.vision == true
      assert is_list(capabilities.models)
    end

    test "returns capabilities for Anthropic" do
      capabilities = StubClient.capabilities("anthropic")

      assert capabilities.streaming == true
      assert capabilities.function_calling == true
      assert is_list(capabilities.models)
    end

    test "returns capabilities for Google" do
      capabilities = StubClient.capabilities("google")

      assert capabilities.streaming == true
      assert is_list(capabilities.models)
    end

    test "returns capabilities for Mistral" do
      capabilities = StubClient.capabilities("mistral")

      assert capabilities.streaming == true
      assert is_list(capabilities.models)
    end

    test "includes model list with details" do
      capabilities = StubClient.capabilities("openai")

      gpt4 = Enum.find(capabilities.models, &(&1.id == "gpt-4"))

      assert gpt4
      assert gpt4.name
      assert gpt4.context_window
      assert gpt4.pricing
    end

    test "returns error for unknown provider" do
      assert {:error, :unknown_provider} = StubClient.capabilities("unknown")
    end
  end

  describe "send/4" do
    test "returns assistant response for user message" do
      {:ok, response} =
        StubClient.send(
          "openai",
          "general",
          "main",
          %{role: "user", content: "Hello"}
        )

      assert response.role == "assistant"
      assert is_binary(response.content)
      assert response.timestamp
    end

    test "response varies based on provider" do
      {:ok, openai_response} =
        StubClient.send(
          "openai",
          "general",
          "main",
          %{role: "user", content: "Hello"}
        )

      {:ok, anthropic_response} =
        StubClient.send(
          "anthropic",
          "general",
          "main",
          %{role: "user", content: "Hello"}
        )

      # Different providers may have different response patterns
      assert openai_response.provider == "openai"
      assert anthropic_response.provider == "anthropic"
    end

    test "includes model information in response" do
      {:ok, response} =
        StubClient.send(
          "openai",
          "general",
          "main",
          %{role: "user", content: "Hello"}
        )

      assert response.model
    end

    test "includes token usage in response" do
      {:ok, response} =
        StubClient.send(
          "openai",
          "general",
          "main",
          %{role: "user", content: "Hello"}
        )

      assert response.tokens
      assert is_integer(response.tokens)
    end

    test "handles long messages" do
      long_message = String.duplicate("test ", 500)

      {:ok, response} =
        StubClient.send(
          "openai",
          "general",
          "main",
          %{role: "user", content: long_message}
        )

      assert response.role == "assistant"
    end

    test "returns error for unknown provider" do
      assert {:error, :unknown_provider} =
               StubClient.send(
                 "unknown",
                 "general",
                 "main",
                 %{role: "user", content: "Hello"}
               )
    end

    test "simulates network delay" do
      start_time = System.monotonic_time(:millisecond)

      {:ok, _response} =
        StubClient.send(
          "openai",
          "general",
          "main",
          %{role: "user", content: "Hello"}
        )

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Stub simulates ~100ms delay
      assert duration >= 50
    end
  end

  describe "stream_send/4 (streaming responses)" do
    test "returns stream of chunks" do
      stream =
        StubClient.stream_send(
          "openai",
          "general",
          "main",
          %{role: "user", content: "Hello"}
        )

      chunks = Enum.to_list(stream)

      assert length(chunks) > 0
      assert Enum.all?(chunks, &is_binary/1)
    end

    test "chunks can be concatenated to full response" do
      stream =
        StubClient.stream_send(
          "openai",
          "general",
          "main",
          %{role: "user", content: "Hello"}
        )

      full_response = Enum.join(stream, "")

      assert String.length(full_response) > 0
    end

    test "streaming simulates realistic delays" do
      stream =
        StubClient.stream_send(
          "openai",
          "general",
          "main",
          %{role: "user", content: "Hello"}
        )

      start_time = System.monotonic_time(:millisecond)
      Enum.to_list(stream)
      end_time = System.monotonic_time(:millisecond)

      duration = end_time - start_time

      # Should take some time to stream
      assert duration >= 100
    end
  end

  describe "suggestions/2" do
    test "returns contextual suggestions for general channel" do
      suggestions = StubClient.suggestions("openai", "general/main")

      assert is_list(suggestions)
      assert length(suggestions) > 0
      assert Enum.all?(suggestions, &is_binary/1)
    end

    test "returns different suggestions for different channels" do
      general_suggestions = StubClient.suggestions("openai", "general/main")
      research_suggestions = StubClient.suggestions("openai", "research/experiments")

      assert general_suggestions != research_suggestions
    end

    test "returns provider-specific suggestions" do
      openai_suggestions = StubClient.suggestions("openai", "general/main")
      anthropic_suggestions = StubClient.suggestions("anthropic", "general/main")

      # May be different based on provider capabilities
      assert is_list(openai_suggestions)
      assert is_list(anthropic_suggestions)
    end

    test "suggestions are relevant prompts" do
      suggestions = StubClient.suggestions("openai", "research/experiments")

      # Research channel should have research-related suggestions
      assert Enum.any?(suggestions, &String.contains?(&1, ["analyze", "explain", "summarize"]))
    end

    test "limits number of suggestions" do
      suggestions = StubClient.suggestions("openai", "general/main")

      # Typically 3-5 suggestions
      assert length(suggestions) <= 5
    end
  end

  describe "slash commands" do
    test "/help returns help message" do
      {:ok, response} =
        StubClient.send(
          "openai",
          "general",
          "main",
          %{role: "user", content: "/help"}
        )

      assert response.role == "system"
      assert String.contains?(response.content, ["help", "commands"])
    end

    test "/model lists available models" do
      {:ok, response} =
        StubClient.send(
          "openai",
          "general",
          "main",
          %{role: "user", content: "/model"}
        )

      assert response.role == "system"
      assert String.contains?(response.content, "model")
    end

    test "/agents lists available agents" do
      {:ok, response} =
        StubClient.send(
          "openai",
          "general",
          "main",
          %{role: "user", content: "/agents"}
        )

      assert response.role == "system"
      assert String.contains?(response.content, "agent")
    end

    test "/join creates new channel" do
      {:ok, response} =
        StubClient.send(
          "openai",
          "general",
          "main",
          %{role: "user", content: "/join #new-channel"}
        )

      assert response.role == "system"
      assert String.contains?(response.content, "new-channel")
    end

    test "/nick changes display name" do
      {:ok, response} =
        StubClient.send(
          "openai",
          "general",
          "main",
          %{role: "user", content: "/nick Alice"}
        )

      assert response.role == "system"
      assert String.contains?(response.content, "Alice")
    end

    test "unknown slash command returns error" do
      {:ok, response} =
        StubClient.send(
          "openai",
          "general",
          "main",
          %{role: "user", content: "/invalid"}
        )

      assert response.role == "system"
      assert String.contains?(response.content, ["unknown", "invalid"])
    end
  end

  describe "edge cases" do
    test "handles empty message content" do
      {:ok, response} =
        StubClient.send(
          "openai",
          "general",
          "main",
          %{role: "user", content: ""}
        )

      assert response.role == "assistant"
    end

    test "handles unicode characters" do
      {:ok, response} =
        StubClient.send(
          "openai",
          "general",
          "main",
          %{role: "user", content: "你好 🌍 Здравствуй"}
        )

      assert response.role == "assistant"
    end

    test "handles code blocks in messages" do
      code = """
      ```elixir
      defmodule Test do
        def hello, do: :world
      end
      ```
      """

      {:ok, response} =
        StubClient.send(
          "openai",
          "general",
          "main",
          %{role: "user", content: code}
        )

      assert response.role == "assistant"
    end
  end

  describe "coverage targets" do
    # Target: 100% (behaviour contract)
    # - list_providers/0: ✓
    # - capabilities/1: ✓
    # - send/4: ✓
    # - stream_send/4: ✓
    # - suggestions/2: ✓
  end
end
