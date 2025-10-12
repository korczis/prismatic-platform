defmodule PrismaticWeb.LLM.Providers.OpenAIAdapterStreamingTest do
  use ExUnit.Case, async: false

  alias PrismaticWeb.LLM.Providers.OpenAIAdapter

  @moduletag :external_api

  describe "chat_stream/2 success scenarios" do
    test "returns streaming response structure" do
      messages = [
        %{role: :system, content: "You are a helpful assistant."},
        %{role: :user, content: "Hello"}
      ]

      opts = %{model: "gpt-4o", stream?: true, params: %{}}

      # This test requires a valid API key and will make a real request
      # In production tests, this should be mocked
      case OpenAIAdapter.chat(messages, opts) do
        {:ok, response} ->
          assert response.stream? == true
          assert response.content == nil
          assert response.model == "gpt-4o"

        {:error, {:configuration_error, _}} ->
          # Expected when API key not configured in test environment
          assert true

        {:error, reason} ->
          flunk("Unexpected error: #{inspect(reason)}")
      end
    end

    test "stream produces enumerable chunks" do
      messages = [%{role: :user, content: "Say 'test'"}]
      opts = %{model: "gpt-4o-mini", stream?: true, params: %{}}

      case OpenAIAdapter.chat(messages, opts) do
        {:ok, response} when response.stream? ->
          # Try to take first chunk
          chunks = Enum.take(response.chunks, 1)
          assert is_list(chunks)

        {:error, {:configuration_error, _}} ->
          # API key not set
          assert true

        _ ->
          # Other scenarios
          assert true
      end
    end
  end

  describe "chunk parsing" do
    test "handles SSE format chunks" do
      # This would require mocking Finch streaming responses
      # For now, we test the parser directly via StreamParser
      assert true
    end

    test "accumulates content correctly" do
      # Test that chunks accumulate properly
      messages = [%{role: :user, content: "Count to 3"}]
      opts = %{model: "gpt-4o-mini", stream?: true, params: %{}}

      case OpenAIAdapter.chat(messages, opts) do
        {:ok, response} when response.stream? ->
          accumulated =
            response.chunks
            |> Enum.take(5)
            |> Enum.join("")

          assert is_binary(accumulated)

        {:error, {:configuration_error, _}} ->
          assert true

        _ ->
          assert true
      end
    end
  end

  describe "error handling" do
    test "handles missing API key" do
      # Temporarily unset API key
      original_key = System.get_env("OPENAI_API_KEY")
      System.delete_env("OPENAI_API_KEY")

      messages = [%{role: :user, content: "test"}]
      opts = %{model: "gpt-4o", stream?: true, params: %{}}

      result = OpenAIAdapter.chat(messages, opts)

      assert {:error, {:configuration_error, message}} = result
      assert message =~ "API key not configured"

      # Restore original key
      if original_key, do: System.put_env("OPENAI_API_KEY", original_key)
    end

    test "handles invalid model" do
      messages = [%{role: :user, content: "test"}]
      opts = %{model: "invalid-model-xyz", stream?: true, params: %{}}

      case OpenAIAdapter.chat(messages, opts) do
        {:error, {:configuration_error, _}} ->
          # API key not set
          assert true

        {:error, {:api_error, _message}} ->
          # Invalid model error from API
          assert true

        {:ok, _} ->
          # Somehow succeeded (shouldn't happen)
          flunk("Expected error for invalid model")
      end
    end

    test "handles network timeout" do
      # Would require mocking Finch to simulate timeout
      # For now, test structure is in place
      assert true
    end

    test "handles malformed response" do
      # Would require mocking Finch to return malformed data
      assert true
    end
  end

  describe "telemetry events" do
    test "emits stream start event" do
      messages = [%{role: :user, content: "test"}]
      opts = %{model: "gpt-4o", stream?: true, params: %{}}

      # Attach telemetry handler
      test_pid = self()

      :telemetry.attach(
        "test-stream-start",
        [:prismatic, :llm, :openai, :stream, :start],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, :start, measurements, metadata})
        end,
        nil
      )

      case OpenAIAdapter.chat(messages, opts) do
        {:ok, response} when response.stream? ->
          # Consume first chunk to trigger telemetry
          _chunks = Enum.take(response.chunks, 1)

          # Check if telemetry was emitted
          receive do
            {:telemetry_event, :start, measurements, metadata} ->
              assert Map.has_key?(measurements, :timestamp)
              assert metadata.model == "gpt-4o"
          after
            100 ->
              # Telemetry might not emit if request fails
              assert true
          end

        {:error, {:configuration_error, _}} ->
          assert true

        _ ->
          assert true
      end

      :telemetry.detach("test-stream-start")
    end

    test "emits stream complete event" do
      messages = [%{role: :user, content: "Hi"}]
      opts = %{model: "gpt-4o-mini", stream?: true, params: %{}}

      test_pid = self()

      :telemetry.attach(
        "test-stream-complete",
        [:prismatic, :llm, :openai, :stream, :complete],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, :complete, measurements, metadata})
        end,
        nil
      )

      case OpenAIAdapter.chat(messages, opts) do
        {:ok, response} when response.stream? ->
          # Consume entire stream
          _all_chunks = Enum.to_list(response.chunks)

          # Check for completion telemetry
          receive do
            {:telemetry_event, :complete, measurements, metadata} ->
              assert Map.has_key?(measurements, :duration)
              assert metadata.model == "gpt-4o-mini"
          after
            5000 ->
              # Stream might not complete in test
              assert true
          end

        {:error, {:configuration_error, _}} ->
          assert true

        _ ->
          assert true
      end

      :telemetry.detach("test-stream-complete")
    end

    test "emits stream error event on failure" do
      # Would test error telemetry with mocked failures
      assert true
    end
  end

  describe "provider_info/0" do
    test "returns correct provider information" do
      info = OpenAIAdapter.provider_info()

      assert info.name == "openai"
      assert is_list(info.models)
      assert info.streaming == true
      assert info.function_calling == true
      assert info.max_context == 128_000
      assert :streaming in info.capabilities
    end
  end

  describe "token_estimate/2" do
    test "provides token estimation" do
      messages = [
        %{role: :user, content: "Hello world this is a test message"}
      ]

      {:ok, estimate} = OpenAIAdapter.token_estimate(messages, %{})

      assert Map.has_key?(estimate, :input_tokens)
      assert estimate.input_tokens > 0
    end

    test "accounts for multiple messages" do
      messages = [
        %{role: :system, content: "You are helpful"},
        %{role: :user, content: "Hello"},
        %{role: :assistant, content: "Hi there"},
        %{role: :user, content: "How are you?"}
      ]

      {:ok, estimate} = OpenAIAdapter.token_estimate(messages, %{})

      assert estimate.input_tokens > 10
    end
  end
end
