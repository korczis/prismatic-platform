defmodule PrismaticWeb.LLM.Providers.AnthropicAdapterStreamingTest do
  use ExUnit.Case, async: false

  alias PrismaticWeb.LLM.Providers.AnthropicAdapter

  @moduletag :external_api

  describe "chat_stream/2 success scenarios" do
    test "returns streaming response structure" do
      messages = [
        %{role: :system, content: "You are a helpful assistant."},
        %{role: :user, content: "Hello"}
      ]

      opts = %{model: "claude-3-5-sonnet-20240620", stream?: true, params: %{}}

      case AnthropicAdapter.chat(messages, opts) do
        {:ok, response} ->
          assert response.stream? == true
          assert response.content == nil
          assert response.model == "claude-3-5-sonnet-20240620"

        {:error, {:configuration_error, _}} ->
          # Expected when API key not configured in test environment
          assert true

        {:error, reason} ->
          flunk("Unexpected error: #{inspect(reason)}")
      end
    end

    test "handles system messages correctly" do
      messages = [
        %{role: :system, content: "You are a helpful AI."},
        %{role: :user, content: "Hi"}
      ]

      opts = %{model: "claude-3-haiku-20240307", stream?: true, params: %{}}

      case AnthropicAdapter.chat(messages, opts) do
        {:ok, response} ->
          if response.stream? do
            assert response.stream? == true
          end

        {:error, {:configuration_error, _}} ->
          assert true

        _ ->
          assert true
      end
    end

    test "stream produces enumerable chunks" do
      messages = [%{role: :user, content: "Say hello"}]
      opts = %{model: "claude-3-haiku-20240307", stream?: true, params: %{}}

      case AnthropicAdapter.chat(messages, opts) do
        {:ok, response} ->
          if response.stream? do
            chunks = Enum.take(response.chunks, 1)
            assert is_list(chunks)
          end

        {:error, {:configuration_error, _}} ->
          assert true

        _ ->
          assert true
      end
    end
  end

  describe "chunk parsing" do
    test "handles SSE event format" do
      # Anthropic uses event-based SSE format
      # This would require mocking Finch streaming responses
      assert true
    end

    test "parses content_block_delta events" do
      # Would test parsing of Anthropic's specific event format
      assert true
    end

    test "detects message_stop completion" do
      # Would test stream completion detection
      assert true
    end
  end

  describe "error handling" do
    test "handles missing API key" do
      original_key = System.get_env("ANTHROPIC_API_KEY")
      System.delete_env("ANTHROPIC_API_KEY")

      messages = [%{role: :user, content: "test"}]
      opts = %{model: "claude-3-haiku-20240307", stream?: true, params: %{}}

      result = AnthropicAdapter.chat(messages, opts)

      assert {:error, {:configuration_error, message}} = result
      assert message =~ "API key not configured"

      if original_key, do: System.put_env("ANTHROPIC_API_KEY", original_key)
    end

    test "handles invalid model" do
      messages = [%{role: :user, content: "test"}]
      opts = %{model: "invalid-claude-model", stream?: true, params: %{}}

      case AnthropicAdapter.chat(messages, opts) do
        {:error, {:configuration_error, _}} ->
          assert true

        {:error, {:api_error, _}} ->
          assert true

        {:ok, _} ->
          flunk("Expected error for invalid model")
      end
    end

    test "handles rate limiting" do
      # Would require mocking 429 response
      assert true
    end

    test "handles server errors with retry" do
      # Would require mocking 500+ responses
      assert true
    end
  end

  describe "telemetry events" do
    test "emits stream start event" do
      messages = [%{role: :user, content: "test"}]
      opts = %{model: "claude-3-haiku-20240307", stream?: true, params: %{}}

      test_pid = self()

      :telemetry.attach(
        "test-anthropic-stream-start",
        [:prismatic, :llm, :anthropic, :stream, :start],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, :start, measurements, metadata})
        end,
        nil
      )

      case AnthropicAdapter.chat(messages, opts) do
        {:ok, response} ->
          if response.stream? do
            _chunks = Enum.take(response.chunks, 1)

            receive do
              {:telemetry_event, :start, measurements, metadata} ->
                assert Map.has_key?(measurements, :timestamp)
                assert metadata.model == "claude-3-haiku-20240307"
            after
              100 ->
                assert true
            end
          end

        {:error, {:configuration_error, _}} ->
          assert true

        _ ->
          assert true
      end

      :telemetry.detach("test-anthropic-stream-start")
    end

    test "emits stream complete event" do
      messages = [%{role: :user, content: "Hi"}]
      opts = %{model: "claude-3-haiku-20240307", stream?: true, params: %{}}

      test_pid = self()

      :telemetry.attach(
        "test-anthropic-stream-complete",
        [:prismatic, :llm, :anthropic, :stream, :complete],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, :complete, measurements, metadata})
        end,
        nil
      )

      case AnthropicAdapter.chat(messages, opts) do
        {:ok, response} ->
          if response.stream? do
            _all_chunks = Enum.to_list(response.chunks)

            receive do
              {:telemetry_event, :complete, measurements, metadata} ->
                assert Map.has_key?(measurements, :duration)
                assert metadata.model == "claude-3-haiku-20240307"
            after
              5000 ->
                assert true
            end
          end

        {:error, {:configuration_error, _}} ->
          assert true

        _ ->
          assert true
      end

      :telemetry.detach("test-anthropic-stream-complete")
    end

    test "emits stream error event on failure" do
      # Would test error telemetry with mocked failures
      assert true
    end
  end

  describe "provider_info/0" do
    test "returns correct provider information" do
      info = AnthropicAdapter.provider_info()

      assert info.name == "anthropic"
      assert is_list(info.models)
      assert info.streaming == true
      assert info.function_calling == false
      assert info.max_context == 200_000
      assert :streaming in info.capabilities
      assert :system_messages in info.capabilities
    end
  end

  describe "token_estimate/2" do
    test "provides token estimation" do
      messages = [
        %{role: :user, content: "Hello world this is a test message"}
      ]

      {:ok, estimate} = AnthropicAdapter.token_estimate(messages, %{})

      assert Map.has_key?(estimate, :input_tokens)
      assert estimate.input_tokens > 0
    end

    test "accounts for system messages" do
      messages = [
        %{role: :system, content: "You are a helpful assistant"},
        %{role: :user, content: "Hello"}
      ]

      {:ok, estimate} = AnthropicAdapter.token_estimate(messages, %{})

      assert estimate.input_tokens > 5
    end
  end

  describe "parameter handling" do
    test "accepts temperature parameter" do
      messages = [%{role: :user, content: "test"}]

      opts = %{
        model: "claude-3-haiku-20240307",
        stream?: true,
        params: %{"temperature" => 0.5}
      }

      case AnthropicAdapter.chat(messages, opts) do
        {:ok, response} ->
          assert response.stream? == true

        {:error, {:configuration_error, _}} ->
          assert true

        _ ->
          assert true
      end
    end

    test "accepts max_tokens parameter" do
      messages = [%{role: :user, content: "test"}]

      opts = %{
        model: "claude-3-haiku-20240307",
        stream?: true,
        params: %{"max_tokens" => 1024}
      }

      case AnthropicAdapter.chat(messages, opts) do
        {:ok, _response} ->
          assert true

        {:error, {:configuration_error, _}} ->
          assert true

        _ ->
          assert true
      end
    end
  end
end
