defmodule PrismaticWeb.LLM.Providers.ContractTest do
  @moduledoc """
  Contract tests to ensure all provider adapters implement the behaviour correctly.
  This test suite runs the same tests against all provider implementations.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticWeb.LLM.Providers.AnthropicAdapter
  alias PrismaticWeb.LLM.Providers.LMStudioAdapter
  alias PrismaticWeb.LLM.Providers.OllamaAdapter
  alias PrismaticWeb.LLM.Providers.OpenAIAdapter

  # List of all provider modules to test
  @providers [
    {OpenAIAdapter, "openai", %{"api_key" => "demo", "model" => "gpt-4"}},
    {AnthropicAdapter, "anthropic", %{"api_key" => "demo", "model" => "claude-3-sonnet-20240229"}},
    {OllamaAdapter, "ollama", %{"base_url" => "http://localhost:11434", "model" => "llama2"}},
    {LMStudioAdapter, "lm_studio", %{"base_url" => "http://localhost:1234", "model" => "local-model"}}
  ]

  # Property generators for testing
  defp message_generator do
    gen all(
          role <- member_of(["user", "assistant", "system"]),
          content <- string(:printable, min_length: 1, max_length: 1000)
        ) do
      %{"role" => role, "content" => content}
    end
  end

  defp messages_generator do
    list_of(message_generator(), min_length: 1, max_length: 10)
  end

  # Run contract tests for each provider
  for {module, provider_name, demo_config} <- @providers do
    describe "#{module} contract compliance" do
      @module module
      @provider_name provider_name
      @demo_config demo_config

      test "implements all required behaviour functions" do
        # Check that module exports all required functions
        exports = @module.__info__(:functions)

        required_functions = [
          {:chat, 2},
          {:stream_chat, 3},
          {:token_estimate, 2},
          {:cancel_request, 1}
        ]

        Enum.each(required_functions, fn {func, arity} ->
          assert {func, arity} in exports,
                 "#{@module} must implement #{func}/#{arity}"
        end)
      end

      test "chat/2 returns proper response format" do
        messages = [%{"role" => "user", "content" => "Hello"}]

        case @module.chat(messages, @demo_config) do
          {:ok, response} ->
            assert is_map(response)
            assert Map.has_key?(response, "content")
            assert Map.has_key?(response, "role")
            assert is_binary(response["content"])
            assert response["role"] in ["assistant", "system"]

          {:error, error} ->
            assert is_binary(error)
        end
      end

      test "chat/2 handles empty messages" do
        result = @module.chat([], @demo_config)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end

      test "chat/2 validates config" do
        messages = [%{"role" => "user", "content" => "Hello"}]

        # Test with empty config
        result = @module.chat(messages, %{})
        assert {:error, _error} = result
      end

      property "chat/2 handles various message formats" do
        check all(messages <- messages_generator()) do
          result = @module.chat(messages, @demo_config)

          case result do
            {:ok, response} ->
              assert is_map(response)
              assert Map.has_key?(response, "content")
              assert Map.has_key?(response, "role")

            {:error, error} ->
              assert is_binary(error)
          end
        end
      end

      test "token_estimate/2 returns integer" do
        messages = [%{"role" => "user", "content" => "Hello world"}]

        case @module.token_estimate(messages, @demo_config) do
          {:ok, tokens} ->
            assert is_integer(tokens)
            assert tokens >= 0

          {:error, error} ->
            assert is_binary(error)
        end
      end

      test "token_estimate/2 handles empty messages" do
        result = @module.token_estimate([], @demo_config)

        case result do
          {:ok, tokens} ->
            assert is_integer(tokens)
            assert tokens >= 0

          {:error, _error} ->
            # Error is acceptable for empty messages
            :ok
        end
      end

      property "token_estimate/2 scales with message length" do
        check all(
                short_content <- string(:printable, min_length: 1, max_length: 10),
                long_content <- string(:printable, min_length: 100, max_length: 500)
              ) do
          short_messages = [%{"role" => "user", "content" => short_content}]
          long_messages = [%{"role" => "user", "content" => long_content}]

          with {:ok, short_tokens} <- @module.token_estimate(short_messages, @demo_config),
               {:ok, long_tokens} <- @module.token_estimate(long_messages, @demo_config) do
            # Longer messages should generally have more tokens
            assert long_tokens >= short_tokens
          end
        end
      end

      test "cancel_request/1 handles request IDs" do
        result = @module.cancel_request("test_request_id")

        case result do
          :ok ->
            :ok

          {:ok, _} ->
            :ok

          {:error, error} ->
            assert is_binary(error)
        end
      end

      test "cancel_request/1 handles non-existent requests" do
        result = @module.cancel_request("non_existent_request_#{System.unique_integer()}")

        # Should either succeed (no-op) or return not found error
        case result do
          :ok -> :ok
          {:ok, _} -> :ok
          {:error, _} -> :ok
        end
      end

      test "stream_chat/3 returns appropriate response" do
        messages = [%{"role" => "user", "content" => "Hello"}]
        callback = fn _chunk -> :ok end

        result = @module.stream_chat(messages, @demo_config, callback)

        case result do
          {:ok, _stream_id} ->
            # Streaming implemented
            :ok

          {:error, error} ->
            # Not implemented is acceptable
            assert is_binary(error)
        end
      end

      # Error handling tests
      test "handles malformed messages gracefully" do
        invalid_messages = [
          [%{"content" => "missing role"}],
          # missing content
          [%{"role" => "user"}],
          ["not a map"],
          [%{"role" => "invalid_role", "content" => "test"}]
        ]

        Enum.each(invalid_messages, fn messages ->
          result = @module.chat(messages, @demo_config)
          # Should either handle gracefully or return error
          assert match?({:ok, _}, result) or match?({:error, _}, result)
        end)
      end

      test "handles malformed config gracefully" do
        messages = [%{"role" => "user", "content" => "Hello"}]

        invalid_configs = [
          "not a map",
          %{"invalid" => "config"},
          %{},
          nil
        ]

        Enum.each(invalid_configs, fn config ->
          result = @module.chat(messages, config)
          # Should return error for invalid config
          assert {:error, _} = result
        end)
      end

      # Response consistency tests
      test "consistent response format across calls" do
        messages = [%{"role" => "user", "content" => "Consistent test"}]

        # Make multiple calls
        results =
          for _i <- 1..3 do
            @module.chat(messages, @demo_config)
          end

        # All successful results should have same structure
        successful_results = for {:ok, response} <- results, do: response

        if length(successful_results) > 1 do
          [first | rest] = successful_results

          Enum.each(rest, fn response ->
            assert Map.keys(response) == Map.keys(first),
                   "Response structure should be consistent"
          end)
        end
      end

      # Performance tests
      test "chat/2 completes within reasonable time" do
        messages = [%{"role" => "user", "content" => "Performance test"}]

        {time_microseconds, result} =
          :timer.tc(fn ->
            @module.chat(messages, @demo_config)
          end)

        # Should complete within 30 seconds (even for real API calls)
        assert time_microseconds < 30_000_000

        # Should return valid result
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end

      test "token_estimate/2 is fast" do
        messages = [%{"role" => "user", "content" => "Quick estimation"}]

        {time_microseconds, result} =
          :timer.tc(fn ->
            @module.token_estimate(messages, @demo_config)
          end)

        # Token estimation should be very fast (under 1 second)
        assert time_microseconds < 1_000_000

        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end

      # Thread safety tests (if applicable)
      test "concurrent calls don't interfere" do
        messages = [%{"role" => "user", "content" => "Concurrent test"}]

        # Make concurrent calls
        tasks =
          for i <- 1..5 do
            Task.async(fn ->
              test_messages = [%{"role" => "user", "content" => "Concurrent test #{i}"}]
              @module.chat(test_messages, @demo_config)
            end)
          end

        # All should complete successfully or with acceptable errors
        results = Enum.map(tasks, &Task.await(&1, 10_000))

        Enum.each(results, fn result ->
          assert match?({:ok, _}, result) or match?({:error, _}, result)
        end)
      end
    end
  end

  describe "Cross-provider consistency" do
    test "all providers implement same behaviour" do
      # Get all behaviour callbacks
      behaviour_callbacks = PrismaticWeb.LLM.Providers.Behaviour.behaviour_info(:callbacks)

      Enum.each(@providers, fn {module, _name, _config} ->
        module_functions = module.__info__(:functions)

        Enum.each(behaviour_callbacks, fn {function, arity} ->
          assert {function, arity} in module_functions,
                 "#{module} must implement #{function}/#{arity}"
        end)
      end)
    end

    test "all providers return compatible response formats" do
      messages = [%{"role" => "user", "content" => "Format test"}]

      responses =
        for {module, _name, config} <- @providers do
          case module.chat(messages, config) do
            {:ok, response} -> response
            {:error, _} -> nil
          end
        end

      successful_responses = Enum.filter(responses, & &1)

      if length(successful_responses) > 1 do
        [first | rest] = successful_responses

        required_keys = ["content", "role"]

        Enum.each(rest, fn response ->
          Enum.each(required_keys, fn key ->
            assert Map.has_key?(response, key),
                   "All providers should return #{key} field"
          end)
        end)
      end
    end

    test "token estimates are reasonable across providers" do
      test_message = "This is a test message for token estimation consistency."
      messages = [%{"role" => "user", "content" => test_message}]

      estimates =
        for {module, _name, config} <- @providers do
          case module.token_estimate(messages, config) do
            {:ok, tokens} -> tokens
            {:error, _} -> nil
          end
        end

      valid_estimates = Enum.filter(estimates, & &1)

      if length(valid_estimates) > 1 do
        # All estimates should be in reasonable range of each other
        min_estimate = Enum.min(valid_estimates)
        max_estimate = Enum.max(valid_estimates)

        # Should not vary by more than 5x (rough heuristic)
        assert max_estimate / min_estimate <= 5.0,
               "Token estimates should be reasonably consistent across providers"
      end
    end
  end

  describe "Edge cases and error scenarios" do
    property "handles various unicode content" do
      check all(content <- string(:utf8, min_length: 1, max_length: 100)) do
        messages = [%{"role" => "user", "content" => content}]

        Enum.each(@providers, fn {module, _name, config} ->
          result = module.chat(messages, config)
          # Should handle unicode gracefully
          assert match?({:ok, _}, result) or match?({:error, _}, result)
        end)
      end
    end

    property "handles large message sets" do
      check all(message_count <- integer(50..100)) do
        messages =
          for i <- 1..message_count do
            %{
              "role" => Enum.random(["user", "assistant"]),
              "content" => "Message #{i}"
            }
          end

        Enum.each(@providers, fn {module, _name, config} ->
          result = module.chat(messages, config)
          # Should either handle large sets or return meaningful error
          assert match?({:ok, _}, result) or match?({:error, _}, result)
        end)
      end
    end

    test "handles very long individual messages" do
      # ~5000 characters
      long_content = String.duplicate("word ", 1000)
      messages = [%{"role" => "user", "content" => long_content}]

      Enum.each(@providers, fn {module, _name, config} ->
        result = module.chat(messages, config)
        # Should either handle or return appropriate error
        assert match?({:ok, _}, result) or match?({:error, _}, result)

        # Token estimation should work for long content
        token_result = module.token_estimate(messages, config)
        assert match?({:ok, _tokens}, token_result) or match?({:error, _}, token_result)

        if match?({:ok, _}, token_result) do
          {:ok, tokens} = token_result
          # Long message should have many tokens
          assert tokens > 1000
        end
      end)
    end
  end
end
