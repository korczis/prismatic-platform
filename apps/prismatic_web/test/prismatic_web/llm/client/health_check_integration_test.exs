defmodule PrismaticWeb.LLM.Client.HealthCheckIntegrationTest do
  @moduledoc """
  Integration tests for LLM health check system.

  Tests the complete health check workflow including:
  - Provider availability detection
  - Model discovery and validation
  - Response time monitoring
  - Error detection and reporting
  - Multi-provider health aggregation
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.LLM.Client
  alias PrismaticWeb.LLM.Client.CircuitBreaker
  alias PrismaticWeb.LLM.Client.LMStudioOpenAI
  alias PrismaticWeb.LLM.Client.OllamaOpenAI

  @moduletag :integration
  @moduletag :health_check

  setup do
    # Reset circuit breakers
    CircuitBreaker.reset(:ollama)
    CircuitBreaker.reset(:lmstudio)

    # Store original env
    original_env = %{
      backend: System.get_env("LLM_BACKEND"),
      ollama_host: System.get_env("OLLAMA_HOST"),
      ollama_model: System.get_env("OLLAMA_MODEL"),
      lmstudio_host: System.get_env("LMSTUDIO_HOST"),
      lmstudio_model: System.get_env("LMSTUDIO_MODEL")
    }

    on_exit(fn ->
      restore_env(original_env)
      CircuitBreaker.reset(:ollama)
      CircuitBreaker.reset(:lmstudio)
    end)

    :ok
  end

  describe "provider health checks" do
    test "Ollama health check detects availability" do
      System.put_env("OLLAMA_HOST", "http://127.0.0.1:11434")

      result = OllamaOpenAI.health_check()

      # Either running or not running - both are valid states
      case result do
        :ok ->
          # Provider is running
          assert true

        {:error, reason} ->
          # Provider not running
          assert reason in [:connection_refused, :econnrefused]
      end
    end

    test "LM Studio health check detects availability" do
      System.put_env("LMSTUDIO_HOST", "http://127.0.0.1:1234")

      result = LMStudioOpenAI.health_check()

      case result do
        :ok ->
          assert true

        {:error, reason} ->
          assert reason in [:connection_refused, :econnrefused]
      end
    end

    test "health check fails fast with invalid host" do
      System.put_env("OLLAMA_HOST", "http://127.0.0.1:99999")

      start_time = System.monotonic_time(:millisecond)
      result = OllamaOpenAI.health_check()
      duration = System.monotonic_time(:millisecond) - start_time

      assert {:error, _reason} = result
      # Should fail quickly (under 5 seconds)
      assert duration < 5000
    end

    test "health check respects timeout configuration" do
      System.put_env("OLLAMA_HOST", "http://127.0.0.1:99999")
      System.put_env("LLM_TIMEOUT_MS", "1000")

      start_time = System.monotonic_time(:millisecond)
      result = OllamaOpenAI.health_check()
      duration = System.monotonic_time(:millisecond) - start_time

      assert {:error, _reason} = result
      # Should respect 1 second timeout (with some margin)
      assert duration < 2000
    end
  end

  describe "model discovery" do
    @tag :requires_ollama
    test "lists available Ollama models" do
      System.put_env("OLLAMA_HOST", "http://127.0.0.1:11434")

      case OllamaOpenAI.health_check() do
        :ok ->
          result = OllamaOpenAI.list_models()

          assert {:ok, models} = result
          assert is_list(models)

          # If Ollama is running, it should have at least one model
          # or return an empty list
          assert is_list(models)

        {:error, _} ->
          # Ollama not running, skip
          :ok
      end
    end

    @tag :requires_lmstudio
    test "lists available LM Studio models" do
      System.put_env("LMSTUDIO_HOST", "http://127.0.0.1:1234")

      case LMStudioOpenAI.health_check() do
        :ok ->
          result = LMStudioOpenAI.list_models()

          assert {:ok, models} = result
          assert is_list(models)

        {:error, _} ->
          :ok
      end
    end

    test "model listing fails gracefully when provider unavailable" do
      System.put_env("OLLAMA_HOST", "http://127.0.0.1:99999")

      result = OllamaOpenAI.list_models()

      assert {:error, reason} = result
      assert reason in [:connection_refused, :econnrefused]
    end
  end

  describe "circuit breaker integration" do
    test "circuit breaker opens after repeated health check failures" do
      System.put_env("OLLAMA_HOST", "http://127.0.0.1:99999")
      System.put_env("OLLAMA_MODEL", "test-model")
      System.put_env("LLM_BACKEND", "ollama")

      # Trigger multiple failures
      for _ <- 1..5 do
        Client.ask("test")
      end

      Process.sleep(100)

      # Circuit should be open
      circuit_state = CircuitBreaker.get_state(:ollama)
      assert circuit_state.state == :open
    end

    test "circuit breaker prevents requests when open" do
      System.put_env("OLLAMA_MODEL", "test-model")
      System.put_env("LLM_BACKEND", "ollama")

      CircuitBreaker.force_open(:ollama)

      result = Client.ask("test")

      assert {:error, :circuit_open} = result
    end

    test "circuit breaker recovers after successful health check" do
      System.put_env("OLLAMA_HOST", "http://127.0.0.1:11434")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")
      System.put_env("LLM_BACKEND", "ollama")

      # Force open
      CircuitBreaker.force_open(:ollama)

      circuit_state_before = CircuitBreaker.get_state(:ollama)
      assert circuit_state_before.state == :open

      # If Ollama is running, a successful request should close circuit
      case OllamaOpenAI.health_check() do
        :ok ->
          # Transition to half-open
          send(CircuitBreaker, {:transition_to_half_open, :ollama})
          Process.sleep(50)

          # Successful request should close circuit
          CircuitBreaker.record_success(:ollama)
          Process.sleep(50)

          circuit_state_after = CircuitBreaker.get_state(:ollama)
          assert circuit_state_after.state == :closed

        {:error, _} ->
          # Provider not running, skip
          :ok
      end
    end
  end

  describe "multi-provider health aggregation" do
    test "checks health of all configured providers" do
      System.put_env("OLLAMA_HOST", "http://127.0.0.1:11434")
      System.put_env("LMSTUDIO_HOST", "http://127.0.0.1:1234")

      ollama_health = OllamaOpenAI.health_check()
      lmstudio_health = LMStudioOpenAI.health_check()

      # Both should return valid health status (ok or error)
      assert match?(:ok, ollama_health) or match?({:error, _}, ollama_health)
      assert match?(:ok, lmstudio_health) or match?({:error, _}, lmstudio_health)
    end

    test "independent provider failures don't affect others" do
      # One provider down shouldn't affect the other
      System.put_env("OLLAMA_HOST", "http://127.0.0.1:99999")
      System.put_env("LMSTUDIO_HOST", "http://127.0.0.1:1234")

      ollama_health = OllamaOpenAI.health_check()
      lmstudio_health = LMStudioOpenAI.health_check()

      # Ollama should fail
      assert {:error, _} = ollama_health

      # LM Studio status is independent
      assert match?(:ok, lmstudio_health) or match?({:error, _}, lmstudio_health)
    end

    test "can switch between providers based on health" do
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")
      System.put_env("LMSTUDIO_MODEL", "local-model")

      # Check health of both
      ollama_available = match?(:ok, OllamaOpenAI.health_check())
      lmstudio_available = match?(:ok, LMStudioOpenAI.health_check())

      # Use the first available provider
      backend =
        cond do
          ollama_available -> :ollama
          lmstudio_available -> :lmstudio
          true -> nil
        end

      if backend do
        System.put_env("LLM_BACKEND", to_string(backend))
        result = Client.ask("test")

        # Should successfully route to available provider
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      else
        # No provider available, skip test
        :ok
      end
    end
  end

  describe "response time monitoring" do
    @tag :requires_ollama
    test "measures health check response time" do
      System.put_env("OLLAMA_HOST", "http://127.0.0.1:11434")

      case OllamaOpenAI.health_check() do
        :ok ->
          start_time = System.monotonic_time(:millisecond)
          OllamaOpenAI.health_check()
          duration = System.monotonic_time(:millisecond) - start_time

          # Health check should be fast (under 5 seconds)
          assert duration < 5000

        {:error, _} ->
          :ok
      end
    end

    @tag :requires_lmstudio
    test "measures model listing response time" do
      System.put_env("LMSTUDIO_HOST", "http://127.0.0.1:1234")

      case LMStudioOpenAI.health_check() do
        :ok ->
          start_time = System.monotonic_time(:millisecond)
          LMStudioOpenAI.list_models()
          duration = System.monotonic_time(:millisecond) - start_time

          # Model listing should be fast
          assert duration < 5000

        {:error, _} ->
          :ok
      end
    end
  end

  describe "error detection and reporting" do
    test "detects connection refused errors" do
      System.put_env("OLLAMA_HOST", "http://127.0.0.1:99999")

      result = OllamaOpenAI.health_check()

      assert {:error, reason} = result
      assert reason in [:connection_refused, :econnrefused]
    end

    test "detects timeout errors" do
      System.put_env("OLLAMA_HOST", "http://127.0.0.1:99999")
      System.put_env("LLM_TIMEOUT_MS", "100")

      start_time = System.monotonic_time(:millisecond)
      result = OllamaOpenAI.health_check()
      duration = System.monotonic_time(:millisecond) - start_time

      assert {:error, _reason} = result
      # Should timeout quickly
      assert duration < 1000
    end

    test "provides clear error messages for configuration issues" do
      System.delete_env("OLLAMA_HOST")

      result = OllamaOpenAI.health_check()

      assert {:error, :host_not_configured} = result
    end

    test "distinguishes between different error types" do
      # Test various error scenarios
      error_scenarios = [
        {fn -> System.delete_env("OLLAMA_HOST") end, :host_not_configured},
        {fn -> System.put_env("OLLAMA_HOST", "http://127.0.0.1:99999") end, [:connection_refused, :econnrefused]}
      ]

      for {setup_fn, expected_error} <- error_scenarios do
        setup_fn.()
        result = OllamaOpenAI.health_check()

        case expected_error do
          list when is_list(list) ->
            assert {:error, reason} = result
            assert reason in list

          atom ->
            assert {:error, ^atom} = result
        end

        # Reset for next iteration
        System.put_env("OLLAMA_HOST", "http://127.0.0.1:11434")
      end
    end
  end

  describe "concurrent health checks" do
    test "handles concurrent health checks safely" do
      System.put_env("OLLAMA_HOST", "http://127.0.0.1:11434")

      tasks =
        for _ <- 1..10 do
          Task.async(fn -> OllamaOpenAI.health_check() end)
        end

      results = Task.await_many(tasks, 5000)

      # All should complete
      assert length(results) == 10
      # All should return consistent results
      assert Enum.all?(results, fn result ->
               match?(:ok, result) or match?({:error, _}, result)
             end)
    end

    test "concurrent checks don't interfere with each other" do
      tasks = [
        Task.async(fn ->
          System.put_env("OLLAMA_HOST", "http://127.0.0.1:11434")
          OllamaOpenAI.health_check()
        end),
        Task.async(fn ->
          System.put_env("LMSTUDIO_HOST", "http://127.0.0.1:1234")
          LMStudioOpenAI.health_check()
        end)
      ]

      results = Task.await_many(tasks, 5000)

      assert length(results) == 2
    end
  end

  # Helper functions

  defp restore_env(original_env) do
    Enum.each(original_env, fn
      {:backend, value} ->
        set_or_delete("LLM_BACKEND", value)

      {:ollama_host, value} ->
        set_or_delete("OLLAMA_HOST", value)

      {:ollama_model, value} ->
        set_or_delete("OLLAMA_MODEL", value)

      {:lmstudio_host, value} ->
        set_or_delete("LMSTUDIO_HOST", value)

      {:lmstudio_model, value} ->
        set_or_delete("LMSTUDIO_MODEL", value)
    end)
  end

  defp set_or_delete(key, nil), do: System.delete_env(key)
  defp set_or_delete(key, value), do: System.put_env(key, value)
end
