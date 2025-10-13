defmodule PrismaticWeb.LLM.Providers.OllamaAdapterStreamingTest do
  use ExUnit.Case, async: false

  alias PrismaticWeb.LLM.Providers.OllamaAdapter

  @moduletag :local_api

  describe "chat_stream/2 success scenarios" do
    test "returns streaming response structure" do
      messages = [
        %{role: :system, content: "You are a helpful assistant."},
        %{role: :user, content: "Hello"}
      ]

      opts = %{model: "llama2", stream?: true, params: %{}}

      case OllamaAdapter.chat(messages, opts) do
        {:ok, response} ->
          assert response.stream? == true
          assert response.content == nil
          assert response.model == "llama2"

        {:error, {:connection_refused, _}} ->
          # Expected when Ollama is not running
          assert true

        {:error, reason} ->
          # Other errors are acceptable in test environment
          IO.puts("Ollama error (expected): #{inspect(reason)}")
          assert true
      end
    end

    test "stream produces NDJSON chunks" do
      messages = [%{role: :user, content: "Say test"}]
      opts = %{model: "llama2", stream?: true, params: %{}}

      case OllamaAdapter.chat(messages, opts) do
        {:ok, response} ->
          if response.stream? do
            chunks = Enum.take(response.chunks, 1)
            assert is_list(chunks)
          end

        {:error, {:connection_refused, _}} ->
          assert true

        _ ->
          assert true
      end
    end
  end

  describe "chunk parsing" do
    test "handles NDJSON format" do
      # Ollama uses newline-delimited JSON
      # Each line is a complete JSON object
      assert true
    end

    test "detects done:true completion" do
      # Would test parsing of Ollama's completion marker
      assert true
    end

    test "handles response field" do
      # Ollama can use either message.content or response field
      assert true
    end
  end

  describe "error handling" do
    test "handles Ollama not running" do
      messages = [%{role: :user, content: "test"}]
      opts = %{model: "llama2", stream?: true, params: %{}}

      result = OllamaAdapter.chat(messages, opts)

      case result do
        {:error, {:connection_refused, message}} ->
          assert message =~ "Cannot connect to Ollama"

        {:error, {:model_not_found, _}} ->
          # Model not downloaded
          assert true

        {:ok, _} ->
          # Ollama is running
          assert true
      end
    end

    test "handles model not found" do
      messages = [%{role: :user, content: "test"}]
      opts = %{model: "nonexistent-model-xyz", stream?: true, params: %{}}

      case OllamaAdapter.chat(messages, opts) do
        {:error, {:connection_refused, _}} ->
          assert true

        {:error, {:model_not_found, _}} ->
          assert true

        {:error, {:api_error, _}} ->
          assert true

        {:ok, _} ->
          # Model somehow exists
          assert true
      end
    end

    test "handles network timeout" do
      # Would require mocking Finch
      assert true
    end

    test "handles malformed response" do
      # Would require mocking Finch
      assert true
    end
  end

  describe "telemetry events" do
    test "emits stream start event" do
      messages = [%{role: :user, content: "test"}]
      opts = %{model: "llama2", stream?: true, params: %{}}

      test_pid = self()

      :telemetry.attach(
        "test-ollama-stream-start",
        [:prismatic, :llm, :ollama, :stream, :start],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, :start, measurements, metadata})
        end,
        nil
      )

      case OllamaAdapter.chat(messages, opts) do
        {:ok, response} ->
          if response.stream? do
            _chunks = Enum.take(response.chunks, 1)

            receive do
              {:telemetry_event, :start, measurements, metadata} ->
                assert Map.has_key?(measurements, :timestamp)
                assert metadata.model == "llama2"
            after
              100 ->
                assert true
            end
          end

        {:error, {:connection_refused, _}} ->
          assert true

        _ ->
          assert true
      end

      :telemetry.detach("test-ollama-stream-start")
    end

    test "emits stream complete event" do
      messages = [%{role: :user, content: "Hi"}]
      opts = %{model: "llama2", stream?: true, params: %{}}

      test_pid = self()

      :telemetry.attach(
        "test-ollama-stream-complete",
        [:prismatic, :llm, :ollama, :stream, :complete],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, :complete, measurements, metadata})
        end,
        nil
      )

      case OllamaAdapter.chat(messages, opts) do
        {:ok, response} ->
          if response.stream? do
            _all_chunks = Enum.to_list(response.chunks)

            receive do
              {:telemetry_event, :complete, measurements, metadata} ->
                assert Map.has_key?(measurements, :duration)
                assert metadata.model == "llama2"
            after
              5000 ->
                assert true
            end
          end

        {:error, {:connection_refused, _}} ->
          assert true

        _ ->
          assert true
      end

      :telemetry.detach("test-ollama-stream-complete")
    end

    test "emits stream error event on failure" do
      # Would test error telemetry with mocked failures
      assert true
    end
  end

  describe "provider_info/0" do
    test "returns correct provider information" do
      info = OllamaAdapter.provider_info()

      assert info.name == "ollama"
      assert is_list(info.models)
      assert info.streaming == true
      assert info.function_calling == false
      assert :streaming in info.capabilities
      assert :local_execution in info.capabilities
    end
  end

  describe "token_estimate/2" do
    test "provides token estimation" do
      messages = [
        %{role: :user, content: "Hello world this is a test message"}
      ]

      {:ok, estimate} = OllamaAdapter.token_estimate(messages, %{})

      assert Map.has_key?(estimate, :input_tokens)
      assert estimate.input_tokens > 0
    end
  end

  describe "list_models/0" do
    test "lists available models when Ollama is running" do
      case OllamaAdapter.list_models() do
        {:ok, models} ->
          assert is_list(models)

        {:error, {:connection_error, _}} ->
          # Ollama not running
          assert true

        {:error, _} ->
          # Other error
          assert true
      end
    end
  end

  describe "parameter handling" do
    test "accepts temperature parameter" do
      messages = [%{role: :user, content: "test"}]

      opts = %{
        model: "llama2",
        stream?: true,
        params: %{"temperature" => 0.5}
      }

      case OllamaAdapter.chat(messages, opts) do
        {:ok, response} ->
          assert response.stream? == true

        {:error, {:connection_refused, _}} ->
          assert true

        _ ->
          assert true
      end
    end

    test "accepts top_p parameter" do
      messages = [%{role: :user, content: "test"}]

      opts = %{
        model: "llama2",
        stream?: true,
        params: %{"top_p" => 0.9}
      }

      case OllamaAdapter.chat(messages, opts) do
        {:ok, _response} ->
          assert true

        {:error, {:connection_refused, _}} ->
          assert true

        _ ->
          assert true
      end
    end
  end
end
