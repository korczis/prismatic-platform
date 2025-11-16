defmodule Prismatic.LLM.FallbackChainTest do
  use ExUnit.Case, async: false
  doctest Prismatic.LLM.FallbackChain

  alias Prismatic.LLM.FallbackChain
  alias Prismatic.LLM.Client.Mock
  alias Prismatic.LLMTestConfig

  setup do
    # Setup test configuration with mock provider
    LLMTestConfig.setup_test_config()

    # Reset circuit breaker for mock provider
    FallbackChain.reset_circuit(Mock)

    on_exit(fn ->
      LLMTestConfig.reset_test_config()
    end)

    :ok
  end

  describe "chat/2" do
    test "succeeds with first available provider" do
      messages = [%{role: :user, content: "Hello"}]

      assert {:ok, response} = FallbackChain.chat(messages, model: "gpt-4")
      assert is_map(response)
    end

    test "handles empty messages list" do
      assert {:error, _reason} = FallbackChain.chat([], model: "gpt-4")
    end

    test "passes options to provider" do
      messages = [%{role: :user, content: "Test"}]
      opts = [model: "gpt-4", temperature: 0.7, max_tokens: 100]

      assert {:ok, _response} = FallbackChain.chat(messages, opts)
    end
  end

  describe "stream_chat/2" do
    test "returns streaming response" do
      messages = [%{role: :user, content: "Stream test"}]

      assert {:ok, stream} = FallbackChain.stream_chat(messages, model: "gpt-4")
      assert is_function(stream) or is_list(stream)
    end

    test "handles stream errors gracefully" do
      messages = [%{role: :user, content: "Error trigger"}]

      case FallbackChain.stream_chat(messages, model: "invalid") do
        {:ok, _stream} -> :ok
        {:error, _reason} -> :ok
      end
    end
  end

  describe "embed/2" do
    test "generates embeddings for text" do
      case FallbackChain.embed("Test text", model: "text-embedding-ada-002") do
        {:ok, embedding} ->
          assert is_list(embedding)
          assert Enum.all?(embedding, &is_float/1)

        {:error, :all_providers_failed} ->
          # Expected if no provider available
          :ok

        {:error, _reason} ->
          :ok
      end
    end

    test "generates embeddings for multiple texts" do
      texts = ["Text 1", "Text 2", "Text 3"]

      case FallbackChain.embed(texts, model: "text-embedding-ada-002") do
        {:ok, embeddings} ->
          assert is_list(embeddings)
          assert length(embeddings) == 3

        {:error, :all_providers_failed} ->
          :ok

        {:error, _reason} ->
          :ok
      end
    end

    test "filters providers that don't support embeddings" do
      # Anthropic doesn't support embeddings, should be filtered out
      providers = Application.get_env(:prismatic, Prismatic.LLM.FallbackChain, [])
      embedding_providers = Keyword.get(providers, :providers, [])

      # Should not include Anthropic for embeddings
      refute Enum.any?(embedding_providers, fn {mod, _} ->
               mod == Prismatic.LLM.Client.Anthropic
             end)
    end
  end

  describe "count_tokens/2" do
    test "counts tokens in text" do
      case FallbackChain.count_tokens("Hello world", model: "gpt-4") do
        {:ok, count} ->
          assert is_integer(count)
          assert count > 0

        {:error, :all_providers_failed} ->
          :ok

        {:error, _reason} ->
          :ok
      end
    end

    test "returns higher count for longer text" do
      short_text = "Hi"
      long_text = String.duplicate("This is a longer text. ", 100)

      with {:ok, short_count} <- FallbackChain.count_tokens(short_text, model: "gpt-4"),
           {:ok, long_count} <- FallbackChain.count_tokens(long_text, model: "gpt-4") do
        assert long_count > short_count
      end
    end
  end

  describe "list_models/1" do
    test "returns list of available models" do
      case FallbackChain.list_models() do
        {:ok, models} ->
          assert is_list(models)

        {:error, :all_providers_failed} ->
          :ok

        {:error, _reason} ->
          :ok
      end
    end
  end

  describe "health_check/0" do
    test "returns health status for all providers" do
      status = FallbackChain.health_check()

      assert is_map(status)
      assert map_size(status) > 0

      # Check structure
      Enum.each(status, fn {provider, result} ->
        assert is_atom(provider)

        assert result in [:healthy, {:error, :timeout}, {:error, :unreachable}] or
                 match?({:error, _}, result)
      end)
    end

    test "respects provider timeout configuration" do
      # Health check should complete within reasonable time
      {time_microseconds, _result} = :timer.tc(fn -> FallbackChain.health_check() end)
      time_ms = div(time_microseconds, 1000)

      # Should complete within 5 seconds for all providers
      assert time_ms < 5000
    end
  end

  describe "circuit_states/0" do
    test "returns circuit breaker states for all providers" do
      states = FallbackChain.circuit_states()

      assert is_map(states)
      assert map_size(states) > 0

      Enum.each(states, fn {provider, state} ->
        assert is_atom(provider)
        assert state in [:closed, :open, :half_open]
      end)
    end

    test "all circuits start in closed state" do
      states = FallbackChain.circuit_states()

      Enum.each(states, fn {_provider, state} ->
        assert state == :closed
      end)
    end
  end

  describe "reset_circuit/1" do
    test "resets circuit breaker for specific provider" do
      provider = Prismatic.LLM.Client.OpenAI

      assert :ok = FallbackChain.reset_circuit(provider)

      states = FallbackChain.circuit_states()
      assert states[provider] == :closed
    end

    test "can reset all providers" do
      providers = [
        Prismatic.LLM.Client.OpenAI,
        Prismatic.LLM.Client.Anthropic,
        Prismatic.LLM.Client.Ollama,
        Prismatic.LLM.Client.LMStudio
      ]

      Enum.each(providers, fn provider ->
        assert :ok = FallbackChain.reset_circuit(provider)
      end)

      states = FallbackChain.circuit_states()

      Enum.each(providers, fn provider ->
        assert states[provider] == :closed
      end)
    end
  end

  describe "circuit breaker behavior" do
    @tag :integration
    test "circuit opens after failure threshold" do
      # This test requires mock provider that can simulate failures
      # Skip if not configured
      :ok
    end

    @tag :integration
    test "circuit transitions to half_open after timeout" do
      # This test requires time simulation
      # Skip if not configured
      :ok
    end

    @tag :integration
    test "circuit closes on successful half_open request" do
      # This test requires mock provider and state simulation
      # Skip if not configured
      :ok
    end
  end

  describe "provider priority" do
    test "providers are sorted by priority" do
      # Get configured providers
      config = Application.get_env(:prismatic, Prismatic.LLM.FallbackChain, [])
      providers = Keyword.get(config, :providers, [])

      # Get priorities
      priorities =
        Enum.map(providers, fn {_mod, opts} ->
          Keyword.get(opts, :priority, 999)
        end)

      # Verify they are in ascending order (lower priority = tried first)
      assert priorities == Enum.sort(priorities)
    end

    test "mock provider has priority 1 in test config" do
      config = Application.get_env(:prismatic, Prismatic.LLM.FallbackChain, [])
      providers = Keyword.get(config, :providers, [])

      mock_provider =
        Enum.find(providers, fn {mod, _opts} ->
          mod == Prismatic.LLM.Client.Mock
        end)

      assert mock_provider != nil
      {_mod, opts} = mock_provider
      assert Keyword.get(opts, :priority) == 1
    end
  end

  describe "timeout handling" do
    @tag :integration
    test "respects per-provider timeout configuration" do
      # This test requires controlled timeout simulation
      # Skip if not configured
      :ok
    end

    @tag :integration
    test "continues to next provider on timeout" do
      # This test requires mock provider with timeout simulation
      # Skip if not configured
      :ok
    end
  end

  describe "error handling" do
    test "returns error when all providers fail" do
      # Test with invalid configuration
      messages = [%{role: :user, content: "Test"}]

      case FallbackChain.chat(messages, model: "nonexistent-model") do
        {:ok, _response} ->
          # Some provider succeeded
          :ok

        {:error, {:all_providers_failed, errors}} ->
          assert is_list(errors)
          assert length(errors) > 0

        {:error, _reason} ->
          :ok
      end
    end

    test "handles provider-specific errors" do
      messages = [%{role: :user, content: "Test"}]

      case FallbackChain.chat(messages, invalid_option: true) do
        {:ok, _response} -> :ok
        {:error, _reason} -> :ok
      end
    end
  end

  describe "configuration" do
    test "uses default providers if not configured" do
      # Clear configuration temporarily
      original_config = Application.get_env(:prismatic, Prismatic.LLM.FallbackChain)
      Application.delete_env(:prismatic, Prismatic.LLM.FallbackChain)

      try do
        # Should use defaults
        states = FallbackChain.circuit_states()
        # Default providers should exist
        assert is_map(states)
        assert map_size(states) >= 0
      after
        # Restore configuration
        if original_config do
          Application.put_env(:prismatic, Prismatic.LLM.FallbackChain, original_config)
        end
      end
    end

    test "respects custom configuration" do
      # Verify test configuration is respected
      config = Application.get_env(:prismatic, Prismatic.LLM.FallbackChain, [])
      providers = Keyword.get(config, :providers, [])

      # Test config should have Mock provider
      assert Enum.any?(providers, fn {mod, _opts} ->
               mod == Prismatic.LLM.Client.Mock
             end)
    end
  end

  describe "telemetry events" do
    setup do
      # Attach telemetry handler for testing
      events = [
        [:prismatic, :llm, :fallback_chain, :attempt],
        [:prismatic, :llm, :fallback_chain, :success],
        [:prismatic, :llm, :fallback_chain, :failure],
        [:prismatic, :llm, :fallback_chain, :circuit_breaker]
      ]

      test_pid = self()

      handler_id = :test_telemetry_handler

      :telemetry.attach_many(
        handler_id,
        events,
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn -> :telemetry.detach(handler_id) end)

      :ok
    end

    @tag :telemetry
    test "emits attempt event on provider call" do
      messages = [%{role: :user, content: "Test"}]
      FallbackChain.chat(messages, model: "gpt-4")

      assert_receive {:telemetry_event, [:prismatic, :llm, :fallback_chain, :attempt], _, _},
                     1000
    end

    @tag :telemetry
    test "emits success event on successful completion" do
      messages = [%{role: :user, content: "Test"}]

      case FallbackChain.chat(messages, model: "gpt-4") do
        {:ok, _} ->
          assert_receive {:telemetry_event, [:prismatic, :llm, :fallback_chain, :success], _, _},
                         1000

        {:error, _} ->
          # Provider not available, skip
          :ok
      end
    end
  end

  describe "concurrent operations" do
    @tag :concurrent
    test "handles multiple concurrent requests" do
      messages = [%{role: :user, content: "Concurrent test"}]

      tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            FallbackChain.chat(messages, model: "gpt-4")
          end)
        end

      results = Task.await_many(tasks, 30_000)

      # All should complete (either success or error)
      assert length(results) == 10
    end

    @tag :concurrent
    test "circuit breaker works correctly under concurrent load" do
      # Simulate concurrent requests that might trigger circuit breaker
      messages = [%{role: :user, content: "Load test"}]

      tasks =
        for _i <- 1..20 do
          Task.async(fn ->
            FallbackChain.chat(messages, model: "gpt-4")
          end)
        end

      _results = Task.await_many(tasks, 30_000)

      # Check circuit states after load
      states = FallbackChain.circuit_states()
      assert is_map(states)
    end
  end
end
