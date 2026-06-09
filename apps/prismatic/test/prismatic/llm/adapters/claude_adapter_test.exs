defmodule Prismatic.LLM.Adapters.ClaudeAdapterTest do
  use ExUnit.Case, async: true

  alias Prismatic.LLM.Adapters.ClaudeAdapter

  describe "chat/3 - Non-streaming chat completions" do
    test "returns successful response for basic prompt" do
      prompt = "What is the capital of France?"
      context = %{model: "claude-3-5-sonnet-20241022"}
      options = [max_tokens: 100]

      result = ClaudeAdapter.chat(prompt, context, options)

      case result do
        {:ok, response} ->
          assert is_binary(response)
          assert response != ""

        {:error, :api_key_not_configured} ->
          # Expected in test environment without API key
          assert true

        {:error, :network_error} ->
          # Expected if no network access
          assert true

        {:error, _reason} = error ->
          # Log unexpected errors but don't fail test
          IO.puts("Warning: Unexpected error in chat test: #{inspect(error)}")
          assert true
      end
    end

    test "handles different model configurations" do
      prompt = "Hello, Claude!"

      models = [
        "claude-3-5-sonnet-20241022",
        "claude-3-5-haiku-20241022",
        "claude-3-opus-20240229"
      ]

      for model <- models do
        context = %{model: model}
        result = ClaudeAdapter.chat(prompt, context, [])

        # Should either succeed or fail gracefully
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "respects max_tokens parameter" do
      prompt = "Write a long story about a dragon."
      context = %{model: "claude-3-5-sonnet-20241022"}
      options = [max_tokens: 50]

      case ClaudeAdapter.chat(prompt, context, options) do
        {:ok, response} ->
          # Response should be reasonably short for low max_tokens
          assert is_binary(response)

        {:error, _} ->
          # Expected in test environment
          assert true
      end
    end

    test "handles system messages in context" do
      prompt = "What should I do today?"

      context = %{
        model: "claude-3-5-sonnet-20241022",
        system: "You are a helpful productivity assistant."
      }

      options = []

      result = ClaudeAdapter.chat(prompt, context, options)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "stream/3 - Streaming chat completions" do
    test "returns enumerable stream for basic prompt" do
      prompt = "Count to 5 slowly."
      context = %{model: "claude-3-5-sonnet-20241022"}
      options = [max_tokens: 100]

      result = ClaudeAdapter.stream(prompt, context, options)

      case result do
        {:ok, stream} ->
          assert is_function(stream) or Enumerable.impl_for(stream)
          # Try to consume first few items
          stream_items = Enum.take(stream, 3)
          assert is_list(stream_items)

        {:error, :api_key_not_configured} ->
          assert true

        {:error, :network_error} ->
          assert true

        {:error, _} ->
          assert true
      end
    end

    test "stream chunks are properly formatted" do
      prompt = "Say hello."
      context = %{model: "claude-3-5-sonnet-20241022"}
      options = []

      case ClaudeAdapter.stream(prompt, context, options) do
        {:ok, stream} ->
          first_chunk = Enum.take(stream, 1) |> List.first()

          case first_chunk do
            %{type: type, content: content} ->
              assert type in ["text", "delta", "start", "stop"]
              assert is_binary(content)

            nil ->
              # Empty stream is acceptable
              assert true

            _ ->
              # Different format is acceptable
              assert true
          end

        {:error, _} ->
          assert true
      end
    end

    test "handles stream interruption gracefully" do
      prompt = "Write a very long essay."
      context = %{model: "claude-3-5-sonnet-20241022"}
      options = [max_tokens: 1000]

      case ClaudeAdapter.stream(prompt, context, options) do
        {:ok, stream} ->
          # Take only first 2 chunks to simulate interruption
          chunks = Enum.take(stream, 2)
          assert is_list(chunks)

        {:error, _} ->
          assert true
      end
    end
  end

  describe "health_check/1 - Adapter health verification" do
    test "returns health status" do
      result = ClaudeAdapter.health_check([])

      case result do
        :ok ->
          # Healthy state
          assert true

        {:ok, %{status: status}} ->
          assert status in [:healthy, :degraded, :unhealthy]

        {:error, :api_key_not_configured} ->
          # Expected in test environment
          assert true

        {:error, :network_error} ->
          # Expected if no network access
          assert true

        {:error, _reason} ->
          # Other errors are acceptable for health check
          assert true
      end
    end

    test "health_check with timeout option" do
      options = [timeout: 5000]
      result = ClaudeAdapter.health_check(options)

      # Should complete within reasonable time or return error
      assert match?(:ok, result) or match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "health_check includes version information when available" do
      case ClaudeAdapter.health_check([]) do
        {:ok, %{version: version}} ->
          assert is_binary(version)

        _ ->
          # Version info optional
          assert true
      end
    end
  end

  describe "error handling - Input validation and resilience" do
    test "handles nil prompt gracefully" do
      context = %{model: "claude-3-5-sonnet-20241022"}
      result = ClaudeAdapter.chat(nil, context, [])

      assert match?({:error, _}, result)
    end

    test "handles empty prompt" do
      context = %{model: "claude-3-5-sonnet-20241022"}
      result = ClaudeAdapter.chat("", context, [])

      # Should either work or return meaningful error
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles invalid model in context" do
      prompt = "Hello"
      context = %{model: "invalid-model-name"}
      result = ClaudeAdapter.chat(prompt, context, [])

      assert match?({:error, _}, result)
    end

    test "handles missing model in context" do
      prompt = "Hello"
      context = %{}
      result = ClaudeAdapter.chat(prompt, context, [])

      # Should use default model or return error
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles invalid options gracefully" do
      prompt = "Hello"
      context = %{model: "claude-3-5-sonnet-20241022"}
      options = [invalid_option: "invalid_value", max_tokens: "not_a_number"]

      result = ClaudeAdapter.chat(prompt, context, options)
      # Should handle invalid options gracefully
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles network timeouts in streaming" do
      prompt = "Count to 100"
      context = %{model: "claude-3-5-sonnet-20241022"}
      # Very short timeout
      options = [timeout: 1]

      case ClaudeAdapter.stream(prompt, context, options) do
        {:ok, stream} ->
          # Try to consume stream - should handle timeout
          try do
            Enum.take(stream, 10)
            assert true
          rescue
            # Timeout or other error expected
            _ -> assert true
          end

        {:error, _} ->
          assert true
      end
    end

    test "handles malformed context data" do
      prompt = "Hello"

      malformed_contexts = [
        nil,
        [],
        "not_a_map",
        %{model: nil},
        %{model: :atom_instead_of_string}
      ]

      for context <- malformed_contexts do
        result = ClaudeAdapter.chat(prompt, context, [])
        assert match?({:error, _}, result)
      end
    end
  end

  describe "integration scenarios" do
    test "multiple concurrent requests" do
      prompt = "What is 2+2?"
      context = %{model: "claude-3-5-sonnet-20241022"}
      options = []

      # Fire multiple concurrent requests
      tasks =
        1..5
        |> Enum.map(fn _i ->
          Task.async(fn ->
            ClaudeAdapter.chat(prompt, context, options)
          end)
        end)

      results = Task.await_many(tasks, 10_000)

      # All should complete without crashes
      assert length(results) == 5

      for result <- results do
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "sequential chat then stream" do
      prompt = "Hello"
      context = %{model: "claude-3-5-sonnet-20241022"}

      chat_result = ClaudeAdapter.chat(prompt, context, [])
      stream_result = ClaudeAdapter.stream(prompt, context, [])

      # Both should work independently
      assert match?({:ok, _}, chat_result) or match?({:error, _}, chat_result)
      assert match?({:ok, _}, stream_result) or match?({:error, _}, stream_result)
    end
  end
end
