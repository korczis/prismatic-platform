defmodule PrismaticWeb.LLM.LMStudioIntegrationTest do
  @moduledoc """
  Integration tests for LM Studio local provider.

  Tests real connection to LM Studio server running on localhost:1234.

  ## Prerequisites

  1. Install LM Studio from https://lmstudio.ai/
  2. Load a model in LM Studio
  3. Start the local server (Enable "Local Server" in LM Studio)

  ## Running Tests

      # Run only if LM Studio is available
      LMSTUDIO_AVAILABLE=true mix test test/prismatic_web/llm/lmstudio_integration_test.exs

      # Skip if LM Studio not running
      mix test --exclude lmstudio_integration

  ## Environment Variables

  - `LMSTUDIO_BASE_URL` - LM Studio server URL (default: http://localhost:1234)
  - `LMSTUDIO_MODEL` - Model to use for testing (default: auto-detected)
  - `LMSTUDIO_AVAILABLE` - Set to "true" to run these tests
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.LLM.ProviderManager

  @moduletag :lmstudio_integration
  @moduletag timeout: 60_000

  @lmstudio_base_url System.get_env("LMSTUDIO_BASE_URL", "http://localhost:1234")

  setup do
    # Skip if LM Studio not explicitly enabled
    if System.get_env("LMSTUDIO_AVAILABLE") == "true" do
      # Check if LM Studio is actually running
      case check_lmstudio_available() do
        {:ok, model} ->
          {:ok, base_url: @lmstudio_base_url, model: model, skip: false}

        {:error, reason} ->
          IO.puts("\n⚠️  LM Studio not available: #{inspect(reason)}")
          IO.puts("Start LM Studio and enable Local Server")
          {:ok, skip: true}
      end
    else
      {:ok, skip: true}
    end
  end

  describe "LM Studio connectivity" do
    test "can connect to LM Studio server", %{skip: skip} do
      if skip, do: :skip

      assert {:ok, _model} = check_lmstudio_available()
    end

    test "can list available models", %{skip: skip} do
      if skip, do: :skip

      case ProviderManager.list_models_for_provider("lmstudio") do
        {:ok, models} ->
          assert is_list(models)
          assert length(models) > 0
          IO.puts("\n✓ Available LM Studio models: #{inspect(models)}")

        {:error, reason} ->
          flunk("Failed to list models: #{inspect(reason)}")
      end
    end

    test "model is loaded", %{skip: skip, model: model} do
      if skip, do: :skip

      if model do
        IO.puts("\n✓ LM Studio model loaded: #{model}")
      else
        IO.puts("\n⚠️  No model loaded in LM Studio")
        IO.puts("Load a model in LM Studio UI before running tests")
        :skip
      end
    end
  end

  describe "LM Studio chat completion" do
    test "can generate simple response", %{skip: skip, model: model} do
      if skip || is_nil(model), do: :skip

      messages = [
        %{"role" => "user", "content" => "Say hello in one word"}
      ]

      config = %{base_url: @lmstudio_base_url}
      opts = [max_tokens: 50, temperature: 0.7]

      case ProviderManager.chat("lmstudio", model, messages, config, opts) do
        {:ok, response} ->
          assert is_map(response)
          assert Map.has_key?(response, "choices")
          assert is_list(response["choices"])
          assert length(response["choices"]) > 0

          [first_choice | _] = response["choices"]
          content = get_in(first_choice, ["message", "content"])
          assert is_binary(content)
          assert String.length(content) > 0

          IO.puts("\n✓ LM Studio response: #{content}")

        {:error, reason} ->
          flunk("Chat failed: #{inspect(reason)}")
      end
    end

    test "handles Czech language", %{skip: skip, model: model} do
      if skip || is_nil(model), do: :skip

      messages = [
        %{
          "role" => "user",
          "content" => "Odpověz v češtině jednou větou: Co je to umělá inteligence?"
        }
      ]

      config = %{base_url: @lmstudio_base_url}
      opts = [max_tokens: 100]

      case ProviderManager.chat("lmstudio", model, messages, config, opts) do
        {:ok, response} ->
          content = get_in(response, ["choices", Access.at(0), "message", "content"])
          assert is_binary(content)
          assert String.length(content) > 0

          IO.puts("\n✓ LM Studio Czech response: #{content}")

        {:error, reason} ->
          flunk("Czech chat failed: #{inspect(reason)}")
      end
    end

    test "handles conversation context", %{skip: skip, model: model} do
      if skip || is_nil(model), do: :skip

      messages = [
        %{"role" => "user", "content" => "My name is Bob"},
        %{"role" => "assistant", "content" => "Hello Bob! Nice to meet you."},
        %{"role" => "user", "content" => "What is my name?"}
      ]

      config = %{base_url: @lmstudio_base_url}
      opts = [max_tokens: 50]

      case ProviderManager.chat("lmstudio", model, messages, config, opts) do
        {:ok, response} ->
          content = get_in(response, ["choices", Access.at(0), "message", "content"])
          assert content =~ ~r/Bob/i

          IO.puts("\n✓ LM Studio context response: #{content}")

        {:error, reason} ->
          flunk("Context chat failed: #{inspect(reason)}")
      end
    end

    test "handles system prompts", %{skip: skip, model: model} do
      if skip || is_nil(model), do: :skip

      messages = [
        %{
          "role" => "system",
          "content" => "You are a helpful assistant that always responds in exactly 3 words."
        },
        %{"role" => "user", "content" => "Hello"}
      ]

      config = %{base_url: @lmstudio_base_url}
      opts = [max_tokens: 50]

      case ProviderManager.chat("lmstudio", model, messages, config, opts) do
        {:ok, response} ->
          content = get_in(response, ["choices", Access.at(0), "message", "content"])
          assert is_binary(content)

          IO.puts("\n✓ LM Studio system prompt response: #{content}")

        {:error, reason} ->
          flunk("System prompt test failed: #{inspect(reason)}")
      end
    end
  end

  describe "LM Studio performance" do
    test "response time is reasonable", %{skip: skip, model: model} do
      if skip || is_nil(model), do: :skip

      messages = [%{"role" => "user", "content" => "Hi"}]
      config = %{base_url: @lmstudio_base_url}
      opts = [max_tokens: 10]

      start_time = System.monotonic_time(:millisecond)

      case ProviderManager.chat("lmstudio", model, messages, config, opts) do
        {:ok, _response} ->
          elapsed = System.monotonic_time(:millisecond) - start_time

          IO.puts("\n✓ LM Studio response time: #{elapsed}ms")

          # Local LM Studio should respond within 30 seconds
          assert elapsed < 30_000

        {:error, reason} ->
          flunk("Performance test failed: #{inspect(reason)}")
      end
    end

    test "handles concurrent requests", %{skip: skip, model: model} do
      if skip || is_nil(model), do: :skip

      config = %{base_url: @lmstudio_base_url}
      opts = [max_tokens: 20]

      tasks =
        for i <- 1..3 do
          Task.async(fn ->
            messages = [%{"role" => "user", "content" => "Count to #{i}"}]
            ProviderManager.chat("lmstudio", model, messages, config, opts)
          end)
        end

      results = Task.await_many(tasks, 60_000)

      successful =
        Enum.count(results, fn
          {:ok, _} -> true
          _ -> false
        end)

      assert successful >= 2
      IO.puts("\n✓ LM Studio concurrent requests: #{successful}/3 successful")
    end
  end

  describe "LM Studio error handling" do
    test "handles invalid parameters", %{skip: skip, model: model} do
      if skip || is_nil(model), do: :skip

      messages = [%{"role" => "user", "content" => "Hello"}]
      config = %{base_url: @lmstudio_base_url}
      # Invalid temperature
      opts = [temperature: 999.9]

      case ProviderManager.chat("lmstudio", model, messages, config, opts) do
        {:error, reason} ->
          assert is_atom(reason) or is_tuple(reason)
          IO.puts("\n✓ LM Studio error handling: #{inspect(reason)}")

        {:ok, _} ->
          # Some providers may normalize invalid params
          IO.puts("\n✓ LM Studio normalized invalid parameters")
      end
    end

    test "handles connection failure", %{skip: skip, model: model} do
      if skip || is_nil(model), do: :skip

      messages = [%{"role" => "user", "content" => "Hello"}]
      # Use invalid URL
      config = %{base_url: "http://localhost:99999"}
      opts = [timeout: 1000]

      case ProviderManager.chat("lmstudio", model, messages, config, opts) do
        {:error, reason} ->
          assert reason in [:timeout, :econnrefused, {:http, _}]
          IO.puts("\n✓ LM Studio connection error handling: #{inspect(reason)}")

        {:ok, _} ->
          flunk("Should have failed with connection error")
      end
    end
  end

  describe "LM Studio token usage" do
    test "returns token usage information", %{skip: skip, model: model} do
      if skip || is_nil(model), do: :skip

      messages = [%{"role" => "user", "content" => "Count to three"}]
      config = %{base_url: @lmstudio_base_url}
      opts = [max_tokens: 30]

      case ProviderManager.chat("lmstudio", model, messages, config, opts) do
        {:ok, response} ->
          if Map.has_key?(response, "usage") do
            usage = response["usage"]
            assert is_map(usage)

            if Map.has_key?(usage, "total_tokens") do
              assert is_integer(usage["total_tokens"])
              assert usage["total_tokens"] > 0
            end

            IO.puts("\n✓ LM Studio token usage: #{inspect(usage)}")
          else
            IO.puts("\n✓ LM Studio response (no usage data)")
          end

        {:error, reason} ->
          flunk("Token usage test failed: #{inspect(reason)}")
      end
    end
  end

  describe "LM Studio streaming" do
    @tag :skip
    test "supports streaming responses", %{skip: skip, model: model} do
      if skip || is_nil(model), do: :skip

      messages = [%{"role" => "user", "content" => "Count to five slowly"}]
      config = %{base_url: @lmstudio_base_url}

      chunks = []

      callback = fn chunk ->
        chunks = [chunk | chunks]
        IO.write(".")
        chunks
      end

      opts = [stream: true, callback: callback, max_tokens: 50]

      case ProviderManager.chat("lmstudio", model, messages, config, opts) do
        {:ok, _result} ->
          IO.puts("\n✓ LM Studio streaming: #{length(chunks)} chunks received")
          assert length(chunks) > 0

        {:error, :streaming_not_supported} ->
          IO.puts("\n⚠️  LM Studio streaming not implemented yet")
          :skip

        {:error, reason} ->
          flunk("Streaming test failed: #{inspect(reason)}")
      end
    end
  end

  # Private helper functions

  defp check_lmstudio_available do
    url = "#{@lmstudio_base_url}/v1/models"

    case HTTPoison.get(url, [], recv_timeout: 5000) do
      {:ok, %{status_code: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, %{"data" => models}} when is_list(models) and length(models) > 0 ->
            # Get first available model
            [first_model | _] = models
            model_id = Map.get(first_model, "id")
            {:ok, model_id}

          {:ok, %{"data" => []}} ->
            {:error, :no_models_loaded}

          _ ->
            {:error, :invalid_response}
        end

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
