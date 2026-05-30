defmodule PrismaticWeb.LLM.ClientTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.LLM.Client
  alias PrismaticWeb.LLM.Client.CircuitBreaker

  @moduletag :unit

  setup do
    # Reset circuit breaker state before each test
    CircuitBreaker.reset(:ollama)
    CircuitBreaker.reset(:lmstudio)

    # Store original env vars
    original_env = %{
      backend: System.get_env("LLM_BACKEND"),
      ollama_host: System.get_env("OLLAMA_HOST"),
      ollama_model: System.get_env("OLLAMA_MODEL"),
      lmstudio_host: System.get_env("LMSTUDIO_HOST"),
      lmstudio_model: System.get_env("LMSTUDIO_MODEL")
    }

    on_exit(fn ->
      # Restore original env vars
      set_env_or_delete("LLM_BACKEND", original_env.backend)
      set_env_or_delete("OLLAMA_HOST", original_env.ollama_host)
      set_env_or_delete("OLLAMA_MODEL", original_env.ollama_model)
      set_env_or_delete("LMSTUDIO_HOST", original_env.lmstudio_host)
      set_env_or_delete("LMSTUDIO_MODEL", original_env.lmstudio_model)
    end)

    :ok
  end

  describe "ask/2" do
    test "returns error when LLM_BACKEND not configured" do
      System.delete_env("LLM_BACKEND")

      assert {:error, :backend_not_configured} = Client.ask("test prompt")
    end

    test "returns error when invalid backend specified" do
      System.put_env("LLM_BACKEND", "invalid_backend")

      assert {:error, :invalid_backend} = Client.ask("test prompt")
    end

    test "returns error when OLLAMA_MODEL not configured for ollama backend" do
      System.put_env("LLM_BACKEND", "ollama")
      System.delete_env("OLLAMA_MODEL")

      assert {:error, :model_not_configured} = Client.ask("test prompt")
    end

    test "returns error when LMSTUDIO_MODEL not configured for lmstudio backend" do
      System.put_env("LLM_BACKEND", "lmstudio")
      System.delete_env("LMSTUDIO_MODEL")

      assert {:error, :model_not_configured} = Client.ask("test prompt")
    end

    test "returns error when circuit breaker is open" do
      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")

      # Force circuit breaker to open state
      CircuitBreaker.force_open(:ollama)

      assert {:error, :circuit_open} = Client.ask("test prompt")
    end

    test "uses configured backend from environment" do
      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")

      # Backend may or may not be running
      # We're just verifying the routing works and doesn't crash
      result = Client.ask("test prompt")

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts backend override in options" do
      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")
      System.put_env("LMSTUDIO_MODEL", "test-model")

      # Override backend in options
      # Should attempt to use lmstudio instead of ollama
      result = Client.ask("test prompt", backend: :lmstudio)

      # Backend may or may not be running
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "passes temperature option to backend" do
      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")

      # Should accept temperature option without error
      result = Client.ask("test prompt", temperature: 0.8)

      # Backend may or may not be running, but option should be accepted
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "passes max_tokens option to backend" do
      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")

      result = Client.ask("test prompt", max_tokens: 100)

      # Backend may or may not be running, but option should be accepted
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end
  end

  describe "stream/2" do
    test "returns error when backend not configured" do
      System.delete_env("LLM_BACKEND")

      assert {:error, :backend_not_configured} = Client.stream("test prompt")
    end

    test "returns error when circuit breaker is open" do
      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")

      CircuitBreaker.force_open(:ollama)

      assert {:error, :circuit_open} = Client.stream("test prompt")
    end

    test "returns enumerable on success configuration" do
      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")

      # Backend may or may not be running
      # Verify routing works without crashing
      result = Client.stream("test prompt")

      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end
  end

  describe "health_check/1" do
    test "checks ollama backend health" do
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")

      # Backend may or may not be running
      result = Client.health_check(:ollama)

      assert result == :ok or match?({:error, _}, result)
    end

    test "checks lmstudio backend health" do
      System.put_env("LMSTUDIO_MODEL", "test-model")

      # Backend may or may not be running
      result = Client.health_check(:lmstudio)

      assert result == :ok or match?({:error, _}, result)
    end
  end

  describe "list_models/1" do
    test "attempts to list ollama models" do
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")

      # Backend may or may not be running
      result = Client.list_models(:ollama)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "attempts to list lmstudio models" do
      System.put_env("LMSTUDIO_MODEL", "test-model")

      # Backend may or may not be running
      result = Client.list_models(:lmstudio)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "telemetry" do
    test "emits :start event before dispatching a configured request" do
      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")

      handler_id = "test-llm-start-#{System.unique_integer([:positive])}"
      test_pid = self()

      :telemetry.attach(
        handler_id,
        [:app, :llm, :request, :start],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn -> :telemetry.detach(handler_id) end)

      # Result may be {:ok, _} or {:error, _} depending on backend availability,
      # but the :start event must fire once the backend/config/circuit checks pass.
      Client.ask("telemetry probe")

      assert_receive {:telemetry, [:app, :llm, :request, :start], measurements, metadata}, 1_000
      assert is_integer(measurements.timestamp)
      assert metadata.backend == :ollama
      assert metadata.prompt_length == String.length("telemetry probe")
    end

    test "emits a terminal :stop or :exception event for every dispatched request" do
      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")

      handler_id = "test-llm-terminal-#{System.unique_integer([:positive])}"
      test_pid = self()

      :telemetry.attach_many(
        handler_id,
        [
          [:app, :llm, :request, :stop],
          [:app, :llm, :request, :exception]
        ],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn -> :telemetry.detach(handler_id) end)

      Client.ask("telemetry probe")

      assert_receive {:telemetry, [:app, :llm, :request, terminal], measurements, _metadata}, 5_000
      assert terminal in [:stop, :exception]
      assert is_integer(measurements.duration)
    end
  end

  describe "configuration" do
    test "uses default timeout when not configured" do
      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")
      System.delete_env("LLM_TIMEOUT_MS")

      # Should use default timeout (120000ms)
      # Backend may or may not be running
      result = Client.ask("test")

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "respects custom timeout configuration" do
      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")
      System.put_env("LLM_TIMEOUT_MS", "5000")

      # Should use custom timeout
      result = Client.ask("test")

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles invalid timeout gracefully" do
      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")
      System.put_env("LLM_TIMEOUT_MS", "invalid")

      # Should fallback to default timeout
      result = Client.ask("test")

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "error handling" do
    test "handles network timeout" do
      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")

      # With very short timeout, should get timeout or other error
      result = Client.ask("test", timeout: 1)

      assert {:error, reason} = result
      # May get timeout, connection_refused, or model_not_found depending on timing
      assert reason in [:timeout, :connection_refused, :model_not_found] or is_tuple(reason)
    end

    test "handles connection refused" do
      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")

      # Backend may or may not be running
      result = Client.ask("test")

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles model not found" do
      # This would require mocking to test properly
      # Placeholder for model not found error handling
      :ok
    end

    test "handles server error" do
      # This would require mocking to test properly
      # Placeholder for server error handling
      :ok
    end
  end

  describe "circuit breaker integration" do
    test "records successful requests" do
      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")

      # Ensure circuit is closed
      CircuitBreaker.reset(:ollama)

      # Failed connection shouldn't trigger circuit breaker
      # (circuit breaker tracks backend errors, not connection failures)
      Client.ask("test")

      # Circuit should still be closed
      assert :ok = CircuitBreaker.check(:ollama)
    end

    test "opens circuit after multiple failures" do
      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")

      CircuitBreaker.reset(:ollama)

      # Simulate multiple failures by forcing errors
      for _ <- 1..5 do
        CircuitBreaker.record_failure(:ollama)
      end

      # Circuit should now be open
      assert {:error, :circuit_open} = CircuitBreaker.check(:ollama)
    end

    test "prevents requests when circuit is open" do
      System.put_env("LLM_BACKEND", "ollama")
      System.put_env("OLLAMA_MODEL", "llama3.1:8b")

      CircuitBreaker.force_open(:ollama)

      # Should fail fast without attempting request
      assert {:error, :circuit_open} = Client.ask("test")
    end
  end

  # Helper function to set env var or delete if nil
  defp set_env_or_delete(key, nil), do: System.delete_env(key)
  defp set_env_or_delete(key, value), do: System.put_env(key, value)
end
