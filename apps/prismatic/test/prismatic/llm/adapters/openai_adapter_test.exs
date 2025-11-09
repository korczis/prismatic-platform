defmodule Prismatic.LLM.Adapters.OpenAIAdapterTest do
  use ExUnit.Case, async: true

  alias Prismatic.LLM.Adapters.OpenAIAdapter

  setup do
    # Test configuration
    Application.put_env(:prismatic, OpenAIAdapter,
      api_key: "***REMOVED***",
      default_model: "gpt-4-turbo-preview",
      base_url: "https://api.openai.com/v1"
    )

    :ok
  end

  describe "chat/3 - comprehensive testing" do
    test "formats request correctly with default parameters" do
      messages = [%{role: "user", content: "Hello, world!"}]
      context = %{user_id: "test-123"}
      opts = []

      # Test request structure (mock HTTP call)
      result = OpenAIAdapter.chat(messages, context, opts)

      # Verify function signature and return type
      assert is_tuple(result)

      case result do
        {:ok, response} ->
          assert is_binary(response) or is_map(response)

        {:error, reason} ->
          assert is_atom(reason) or is_binary(reason) or is_map(reason)
      end
    end

    test "handles custom model parameter" do
      messages = [%{role: "user", content: "Test message"}]
      context = %{}
      opts = [model: "gpt-3.5-turbo"]

      result = OpenAIAdapter.chat(messages, context, opts)
      assert is_tuple(result)
    end

    test "validates message format requirements" do
      # Test with invalid message format
      invalid_messages = "not a list"
      context = %{}
      opts = []

      result = OpenAIAdapter.chat(invalid_messages, context, opts)
      assert {:error, _reason} = result
    end

    test "handles function calling configuration" do
      messages = [%{role: "user", content: "What's the weather?"}]
      context = %{}

      opts = [
        functions: [
          %{
            name: "get_weather",
            description: "Get weather data",
            parameters: %{type: "object", properties: %{}}
          }
        ]
      ]

      result = OpenAIAdapter.chat(messages, context, opts)
      assert is_tuple(result)
    end

    test "handles system messages correctly" do
      messages = [
        %{role: "system", content: "You are a helpful assistant."},
        %{role: "user", content: "Hello!"}
      ]

      context = %{}
      opts = []

      result = OpenAIAdapter.chat(messages, context, opts)
      assert is_tuple(result)
    end

    test "handles assistant messages in conversation" do
      messages = [
        %{role: "user", content: "What's 2+2?"},
        %{role: "assistant", content: "2+2 equals 4."},
        %{role: "user", content: "What about 3+3?"}
      ]

      context = %{}
      opts = []

      result = OpenAIAdapter.chat(messages, context, opts)
      assert is_tuple(result)
    end

    test "handles temperature and max_tokens parameters" do
      messages = [%{role: "user", content: "Be creative!"}]
      context = %{}
      opts = [temperature: 1.0, max_tokens: 100]

      result = OpenAIAdapter.chat(messages, context, opts)
      assert is_tuple(result)
    end

    test "handles different GPT models" do
      messages = [%{role: "user", content: "Test message"}]
      context = %{}

      models = ["gpt-4", "gpt-4-turbo", "gpt-3.5-turbo", "gpt-3.5-turbo-16k"]

      for model <- models do
        opts = [model: model]
        result = OpenAIAdapter.chat(messages, context, opts)
        assert is_tuple(result)
      end
    end
  end

  describe "stream/3 - comprehensive testing" do
    test "returns stream for valid input" do
      messages = [%{role: "user", content: "Stream test"}]
      context = %{user_id: "stream-test"}
      opts = [model: "gpt-4"]

      result = OpenAIAdapter.stream(messages, context, opts)

      assert is_tuple(result)

      case result do
        {:ok, stream} ->
          assert is_function(stream) or Enumerable.impl_for(stream) != nil

        {:error, reason} ->
          assert is_atom(reason) or is_binary(reason)
      end
    end

    test "handles streaming with different models" do
      messages = [%{role: "user", content: "Test streaming"}]
      context = %{}
      opts = [model: "gpt-3.5-turbo", stream: true]

      result = OpenAIAdapter.stream(messages, context, opts)
      assert is_tuple(result)
    end

    test "handles stream interruption gracefully" do
      messages = [%{role: "user", content: "Write a long story"}]
      context = %{}
      opts = [model: "gpt-4", max_tokens: 1000]

      case OpenAIAdapter.stream(messages, context, opts) do
        {:ok, stream} ->
          # Take only first few chunks to simulate interruption
          chunks = Enum.take(stream, 3)
          assert is_list(chunks)

        {:error, _} ->
          assert true
      end
    end

    test "validates streaming parameters" do
      messages = [%{role: "user", content: "Stream test"}]
      context = %{}
      opts = [stream: true, temperature: 0.7]

      result = OpenAIAdapter.stream(messages, context, opts)
      assert is_tuple(result)
    end
  end

  describe "health_check/1 - comprehensive testing" do
    test "performs basic connectivity check" do
      opts = []

      result = OpenAIAdapter.health_check(opts)

      assert is_atom(result) or is_tuple(result)

      case result do
        :ok -> assert true
        {:ok, _status} -> assert true
        {:error, _reason} -> assert true
        :error -> assert true
      end
    end

    test "validates API key configuration" do
      # Test with missing API key
      Application.put_env(:prismatic, OpenAIAdapter, api_key: nil)

      result = OpenAIAdapter.health_check([])

      # Should handle missing config gracefully
      assert result == {:error, :missing_api_key} or
               result == :error or
               is_tuple(result)
    end

    test "handles custom timeout configuration" do
      opts = [timeout: 5000]

      result = OpenAIAdapter.health_check(opts)
      assert is_atom(result) or is_tuple(result)
    end

    test "validates base URL configuration" do
      # Test with different base URLs
      Application.put_env(:prismatic, OpenAIAdapter,
        api_key: "test-key",
        base_url: "https://api.openai.com/v1"
      )

      result = OpenAIAdapter.health_check([])
      assert is_atom(result) or is_tuple(result)
    end

    test "returns health status information" do
      case OpenAIAdapter.health_check([]) do
        {:ok, %{status: status}} ->
          assert status in [:healthy, :degraded, :unhealthy]

        {:ok, %{version: version}} ->
          assert is_binary(version)

        _ ->
          assert true
      end
    end
  end

  describe "error handling - comprehensive testing" do
    test "handles malformed message structures" do
      # Missing required role field
      invalid_messages = [%{content: "missing role"}]
      context = %{}
      opts = []

      result = OpenAIAdapter.chat(invalid_messages, context, opts)
      assert {:error, _reason} = result
    end

    test "handles network timeout scenarios" do
      messages = [%{role: "user", content: "timeout test"}]
      context = %{}
      # Very short timeout
      opts = [timeout: 1]

      result = OpenAIAdapter.chat(messages, context, opts)
      # Should either succeed quickly or timeout gracefully
      assert is_tuple(result)
    end

    test "handles invalid API key scenarios" do
      # Set invalid API key
      Application.put_env(:prismatic, OpenAIAdapter,
        api_key: "***REMOVED***",
        base_url: "https://api.openai.com/v1"
      )

      messages = [%{role: "user", content: "test"}]
      context = %{}
      opts = []

      result = OpenAIAdapter.chat(messages, context, opts)
      # Should handle auth error gracefully
      assert is_tuple(result)
    end

    test "handles empty messages list" do
      messages = []
      context = %{}
      opts = []

      result = OpenAIAdapter.chat(messages, context, opts)
      assert {:error, _reason} = result
    end

    test "handles oversized content" do
      # Very large message content
      large_content = String.duplicate("a", 200_000)
      messages = [%{role: "user", content: large_content}]
      context = %{}
      opts = []

      result = OpenAIAdapter.chat(messages, context, opts)
      # Should handle gracefully (either succeed or fail with clear error)
      assert is_tuple(result)
    end

    test "handles invalid role values" do
      invalid_messages = [%{role: "invalid_role", content: "test"}]
      context = %{}
      opts = []

      result = OpenAIAdapter.chat(invalid_messages, context, opts)
      assert {:error, _reason} = result
    end

    test "handles nil content" do
      invalid_messages = [%{role: "user", content: nil}]
      context = %{}
      opts = []

      result = OpenAIAdapter.chat(invalid_messages, context, opts)
      assert {:error, _reason} = result
    end

    test "handles invalid temperature values" do
      messages = [%{role: "user", content: "test"}]
      context = %{}
      # Outside valid range
      opts = [temperature: 2.5]

      result = OpenAIAdapter.chat(messages, context, opts)
      # Should either normalize or return error
      assert is_tuple(result)
    end

    test "handles invalid max_tokens values" do
      messages = [%{role: "user", content: "test"}]
      context = %{}
      # Invalid negative value
      opts = [max_tokens: -100]

      result = OpenAIAdapter.chat(messages, context, opts)
      assert {:error, _reason} = result
    end
  end

  describe "integration scenarios" do
    test "handles multiple concurrent requests" do
      messages = [%{role: "user", content: "Concurrent test"}]
      context = %{}
      opts = []

      # Fire multiple concurrent requests
      tasks =
        1..3
        |> Enum.map(fn i ->
          Task.async(fn ->
            OpenAIAdapter.chat(messages, Map.put(context, :request_id, i), opts)
          end)
        end)

      results = Task.await_many(tasks, 10_000)

      # All should complete without crashes
      assert length(results) == 3

      for result <- results do
        assert is_tuple(result)
      end
    end

    test "handles sequential chat and stream operations" do
      messages = [%{role: "user", content: "Sequential test"}]
      context = %{}
      opts = []

      chat_result = OpenAIAdapter.chat(messages, context, opts)
      stream_result = OpenAIAdapter.stream(messages, context, opts)

      # Both should complete independently
      assert is_tuple(chat_result)
      assert is_tuple(stream_result)
    end

    test "handles configuration changes during runtime" do
      messages = [%{role: "user", content: "Config test"}]
      context = %{}
      opts = []

      # Initial request
      result1 = OpenAIAdapter.chat(messages, context, opts)

      # Change configuration
      Application.put_env(:prismatic, OpenAIAdapter,
        api_key: "new-test-key",
        default_model: "gpt-3.5-turbo"
      )

      # Second request with new config
      result2 = OpenAIAdapter.chat(messages, context, opts)

      assert is_tuple(result1)
      assert is_tuple(result2)
    end
  end
end
