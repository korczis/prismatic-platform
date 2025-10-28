defmodule PrismaticWeb.LLM.OllamaIntegrationTest do
  @moduledoc """
  Integration tests for Ollama local provider.

  Tests real connection to Ollama server running on localhost:11434.

  ## Prerequisites

  Start Ollama server before running these tests:

      ollama serve

  Pull a model (e.g., llama3.2):

      ollama pull llama3.2

  ## Running Tests

      # Run only if Ollama is available
      OLLAMA_AVAILABLE=true mix test test/prismatic_web/llm/ollama_integration_test.exs

      # Skip if Ollama not running
      mix test --exclude ollama_integration

  ## Environment Variables

  - `OLLAMA_BASE_URL` - Ollama server URL (default: http://localhost:11434)
  - `OLLAMA_MODEL` - Model to use for testing (default: llama3.2)
  - `OLLAMA_AVAILABLE` - Set to "true" to run these tests
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.LLM.ProviderManager

  @moduletag :ollama_integration
  @moduletag timeout: 60_000

  @ollama_base_url System.get_env("OLLAMA_BASE_URL", "http://localhost:11434")
  @ollama_model System.get_env("OLLAMA_MODEL", "llama3.2")

  setup do
    # Skip if Ollama not explicitly enabled
    unless System.get_env("OLLAMA_AVAILABLE") == "true" do
      {:ok, skip: true}
    else
      # Check if Ollama is actually running
      case check_ollama_available() do
        :ok ->
          {:ok, base_url: @ollama_base_url, model: @ollama_model}

        {:error, reason} ->
          IO.puts("\n⚠️  Ollama not available: #{inspect(reason)}")
          IO.puts("Start Ollama with: ollama serve")
          {:ok, skip: true}
      end
    end
  end

  describe "Ollama connectivity" do
    test "can connect to Ollama server", %{skip: skip} do
      if skip, do: :skip

      assert :ok = check_ollama_available()
    end

    test "can list available models", %{skip: skip} do
      if skip, do: :skip

      case ProviderManager.list_models_for_provider("ollama") do
        {:ok, models} ->
          assert is_list(models)
          assert length(models) > 0
          IO.puts("\n✓ Available Ollama models: #{inspect(models)}")

        {:error, reason} ->
          flunk("Failed to list models: #{inspect(reason)}")
      end
    end

    test "model is available", %{skip: skip, model: model} do
      if skip, do: :skip

      {:ok, models} = ProviderManager.list_models_for_provider("ollama")

      if model in models do
        IO.puts("\n✓ Model #{model} is available")
      else
        IO.puts("\n⚠️  Model #{model} not found. Available: #{inspect(models)}")
        IO.puts("Pull model with: ollama pull #{model}")
        :skip
      end
    end
  end

  describe "Ollama chat completion" do
    test "can generate simple response", %{skip: skip, model: model} do
      if skip, do: :skip

      messages = [
        %{"role" => "user", "content" => "Say hello in one word"}
      ]

      config = %{base_url: @ollama_base_url}
      opts = [max_tokens: 50, temperature: 0.7]

      case ProviderManager.chat("ollama", model, messages, config, opts) do
        {:ok, response} ->
          assert is_map(response)
          assert Map.has_key?(response, "choices")
          assert is_list(response["choices"])
          assert length(response["choices"]) > 0

          [first_choice | _] = response["choices"]
          content = get_in(first_choice, ["message", "content"])
          assert is_binary(content)
          assert String.length(content) > 0

          IO.puts("\n✓ Ollama response: #{content}")

        {:error, reason} ->
          flunk("Chat failed: #{inspect(reason)}")
      end
    end

    test "handles Czech language", %{skip: skip, model: model} do
      if skip, do: :skip

      messages = [
        %{
          "role" => "user",
          "content" => "Odpověz v češtině jednou větou: Co je to umělá inteligence?"
        }
      ]

      config = %{base_url: @ollama_base_url}
      opts = [max_tokens: 100]

      case ProviderManager.chat("ollama", model, messages, config, opts) do
        {:ok, response} ->
          content = get_in(response, ["choices", Access.at(0), "message", "content"])
          assert is_binary(content)
          # Should contain Czech characters
          assert content =~ ~r/[áčďéěíňóřšťúůýž]/i

          IO.puts("\n✓ Ollama Czech response: #{content}")

        {:error, reason} ->
          flunk("Czech chat failed: #{inspect(reason)}")
      end
    end

    test "handles conversation context", %{skip: skip, model: model} do
      if skip, do: :skip

      messages = [
        %{"role" => "user", "content" => "My name is Alice"},
        %{"role" => "assistant", "content" => "Hello Alice! Nice to meet you."},
        %{"role" => "user", "content" => "What is my name?"}
      ]

      config = %{base_url: @ollama_base_url}
      opts = [max_tokens: 50]

      case ProviderManager.chat("ollama", model, messages, config, opts) do
        {:ok, response} ->
          content = get_in(response, ["choices", Access.at(0), "message", "content"])
          assert content =~ ~r/Alice/i

          IO.puts("\n✓ Ollama context response: #{content}")

        {:error, reason} ->
          flunk("Context chat failed: #{inspect(reason)}")
      end
    end
  end

  describe "Ollama performance" do
    test "response time is reasonable", %{skip: skip, model: model} do
      if skip, do: :skip

      messages = [%{"role" => "user", "content" => "Hello"}]
      config = %{base_url: @ollama_base_url}
      opts = [max_tokens: 20]

      start_time = System.monotonic_time(:millisecond)

      case ProviderManager.chat("ollama", model, messages, config, opts) do
        {:ok, _response} ->
          elapsed = System.monotonic_time(:millisecond) - start_time

          IO.puts("\n✓ Ollama response time: #{elapsed}ms")

          # Local Ollama should respond within 30 seconds
          assert elapsed < 30_000

        {:error, reason} ->
          flunk("Performance test failed: #{inspect(reason)}")
      end
    end
  end

  describe "Ollama error handling" do
    test "handles invalid model gracefully", %{skip: skip} do
      if skip, do: :skip

      messages = [%{"role" => "user", "content" => "Hello"}]
      config = %{base_url: @ollama_base_url}

      case ProviderManager.chat("ollama", "nonexistent-model-xyz", messages, config, []) do
        {:error, reason} ->
          assert is_atom(reason) or is_tuple(reason)
          IO.puts("\n✓ Ollama error handling: #{inspect(reason)}")

        {:ok, _} ->
          flunk("Should have failed with invalid model")
      end
    end

    test "handles connection timeout", %{skip: skip, model: model} do
      if skip, do: :skip

      messages = [%{"role" => "user", "content" => "Hello"}]
      # Use invalid URL to trigger timeout
      config = %{base_url: "http://localhost:99999"}
      opts = [timeout: 1000]

      case ProviderManager.chat("ollama", model, messages, config, opts) do
        {:error, reason} ->
          assert reason in [:timeout, :econnrefused, {:http, _}]
          IO.puts("\n✓ Ollama timeout handling: #{inspect(reason)}")

        {:ok, _} ->
          flunk("Should have timed out")
      end
    end
  end

  describe "Ollama token usage" do
    test "returns token usage information", %{skip: skip, model: model} do
      if skip, do: :skip

      messages = [%{"role" => "user", "content" => "Count to five"}]
      config = %{base_url: @ollama_base_url}
      opts = [max_tokens: 50]

      case ProviderManager.chat("ollama", model, messages, config, opts) do
        {:ok, response} ->
          # Ollama may or may not return usage info
          if Map.has_key?(response, "usage") do
            usage = response["usage"]
            assert is_map(usage)
            IO.puts("\n✓ Ollama token usage: #{inspect(usage)}")
          else
            IO.puts("\n✓ Ollama response (no usage data)")
          end

        {:error, reason} ->
          flunk("Token usage test failed: #{inspect(reason)}")
      end
    end
  end

  # Private helper functions

  defp check_ollama_available do
    url = "#{@ollama_base_url}/api/tags"

    case HTTPoison.get(url, [], recv_timeout: 5000) do
      {:ok, %{status_code: 200}} ->
        :ok

      {:ok, %{status_code: code}} ->
        {:error, {:unexpected_status, code}}

      {:error, %{reason: reason}} ->
        {:error, reason}
    end
  rescue
    _ ->
      {:error, :connection_failed}
  end
end
