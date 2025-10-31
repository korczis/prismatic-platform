defmodule PrismaticWeb.LLM.Client.CircuitBreakerTest do
  @moduledoc """
  Comprehensive test suite for Circuit Breaker pattern implementation.

  Tests cover:
  - State transitions (closed → open via failures)
  - Failure threshold triggering
  - Recovery scenarios
  - Concurrent operation safety
  - Telemetry event emission
  - Backend isolation

  Note: This test suite only uses the public API of CircuitBreaker.
  Automatic state transitions (open → half_open → closed) are tested
  indirectly through the behavior they expose.
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.LLM.Client.CircuitBreaker

  @moduletag :unit
  @moduletag :circuit_breaker

  setup do
    # Reset circuit breaker state before each test
    CircuitBreaker.reset(:ollama)
    CircuitBreaker.reset(:lmstudio)

    :ok
  end

  describe "initial state" do
    test "circuit starts in closed state" do
      state = CircuitBreaker.get_state(:ollama)

      assert state.state == :closed
      assert state.failures == 0
      assert state.opened_at == nil
    end

    test "all backends start independently" do
      ollama_state = CircuitBreaker.get_state(:ollama)
      lmstudio_state = CircuitBreaker.get_state(:lmstudio)

      assert ollama_state.state == :closed
      assert lmstudio_state.state == :closed
    end
  end

  describe "check/1 - request authorization" do
    test "allows requests when circuit is closed" do
      assert :ok == CircuitBreaker.check(:ollama)
    end

    test "rejects requests when circuit is open" do
      # Force circuit open
      CircuitBreaker.force_open(:ollama)

      assert {:error, :circuit_open} == CircuitBreaker.check(:ollama)
    end
  end

  describe "record_success/1 - success handling" do
    test "resets failure count to zero on success in closed state" do
      # Record some failures
      CircuitBreaker.record_failure(:ollama)
      CircuitBreaker.record_failure(:ollama)

      state_before = CircuitBreaker.get_state(:ollama)
      assert state_before.failures == 2

      # Record success - should reset failures to 0 in closed state
      CircuitBreaker.record_success(:ollama)
      Process.sleep(50)

      state_after = CircuitBreaker.get_state(:ollama)
      assert state_after.failures == 0
    end

    test "success in closed state keeps circuit closed" do
      CircuitBreaker.record_success(:ollama)
      Process.sleep(50)

      state = CircuitBreaker.get_state(:ollama)
      assert state.state == :closed
    end
  end

  describe "record_failure/1 - failure handling" do
    test "increments failure count" do
      CircuitBreaker.record_failure(:ollama)
      Process.sleep(50)

      state = CircuitBreaker.get_state(:ollama)
      assert state.failures == 1
    end

    test "opens circuit when failure threshold reached" do
      # Default threshold is 5 failures
      for _ <- 1..5 do
        CircuitBreaker.record_failure(:ollama)
      end

      Process.sleep(100)

      state = CircuitBreaker.get_state(:ollama)
      assert state.state == :open
      assert state.opened_at
    end

    test "circuit stays closed with fewer than threshold failures" do
      # Record 4 failures (threshold is 5)
      for _ <- 1..4 do
        CircuitBreaker.record_failure(:ollama)
      end

      Process.sleep(50)

      state = CircuitBreaker.get_state(:ollama)
      assert state.state == :closed
      assert state.failures == 4
    end
  end

  describe "state transitions" do
    test "closed → open transition" do
      initial_state = CircuitBreaker.get_state(:ollama)
      assert initial_state.state == :closed

      # Trigger threshold failures
      for _ <- 1..5 do
        CircuitBreaker.record_failure(:ollama)
      end

      Process.sleep(100)

      final_state = CircuitBreaker.get_state(:ollama)
      assert final_state.state == :open
    end

    test "open state records timestamp" do
      for _ <- 1..5 do
        CircuitBreaker.record_failure(:ollama)
      end

      Process.sleep(100)

      state = CircuitBreaker.get_state(:ollama)
      assert state.state == :open
      assert is_integer(state.opened_at)
      # opened_at might be negative (native time), just verify it's set
      assert state.opened_at
    end
  end

  describe "backend isolation" do
    test "failures in one backend don't affect others" do
      # Open ollama circuit
      for _ <- 1..5 do
        CircuitBreaker.record_failure(:ollama)
      end

      Process.sleep(100)

      ollama_state = CircuitBreaker.get_state(:ollama)
      lmstudio_state = CircuitBreaker.get_state(:lmstudio)

      assert ollama_state.state == :open
      assert lmstudio_state.state == :closed
    end

    test "each backend maintains independent failure count" do
      CircuitBreaker.record_failure(:ollama)
      CircuitBreaker.record_failure(:ollama)

      CircuitBreaker.record_failure(:lmstudio)

      Process.sleep(50)

      ollama_state = CircuitBreaker.get_state(:ollama)
      lmstudio_state = CircuitBreaker.get_state(:lmstudio)

      assert ollama_state.failures == 2
      assert lmstudio_state.failures == 1
    end
  end

  describe "reset/1 - manual reset" do
    test "resets circuit to closed state" do
      # Open circuit
      CircuitBreaker.force_open(:ollama)

      state_before = CircuitBreaker.get_state(:ollama)
      assert state_before.state == :open

      # Reset
      CircuitBreaker.reset(:ollama)
      Process.sleep(50)

      state_after = CircuitBreaker.get_state(:ollama)
      assert state_after.state == :closed
      assert state_after.failures == 0
    end

    test "reset clears failure count" do
      CircuitBreaker.record_failure(:ollama)
      CircuitBreaker.record_failure(:ollama)
      Process.sleep(50)

      CircuitBreaker.reset(:ollama)
      Process.sleep(50)

      state = CircuitBreaker.get_state(:ollama)
      assert state.failures == 0
    end

    test "reset clears opened_at timestamp" do
      CircuitBreaker.force_open(:ollama)
      Process.sleep(50)

      CircuitBreaker.reset(:ollama)
      Process.sleep(50)

      state = CircuitBreaker.get_state(:ollama)
      assert state.opened_at == nil
    end
  end

  describe "force_open/1 - testing helper" do
    test "immediately opens circuit" do
      initial_state = CircuitBreaker.get_state(:ollama)
      assert initial_state.state == :closed

      CircuitBreaker.force_open(:ollama)
      Process.sleep(50)

      state = CircuitBreaker.get_state(:ollama)
      assert state.state == :open
    end

    test "forced open circuit rejects requests" do
      CircuitBreaker.force_open(:ollama)
      Process.sleep(50)

      assert {:error, :circuit_open} == CircuitBreaker.check(:ollama)
    end
  end

  describe "concurrent operations" do
    test "handles concurrent failure recording" do
      tasks =
        for _ <- 1..10 do
          Task.async(fn ->
            CircuitBreaker.record_failure(:ollama)
          end)
        end

      Task.await_many(tasks)
      Process.sleep(100)

      state = CircuitBreaker.get_state(:ollama)
      # Circuit should be open after 10 failures (threshold is 5)
      assert state.state == :open
      assert state.failures >= 5
    end

    test "handles concurrent success recording" do
      # Pre-populate with failures
      for _ <- 1..3 do
        CircuitBreaker.record_failure(:ollama)
      end

      Process.sleep(50)

      tasks =
        for _ <- 1..3 do
          Task.async(fn ->
            CircuitBreaker.record_success(:ollama)
          end)
        end

      Task.await_many(tasks)
      Process.sleep(100)

      state = CircuitBreaker.get_state(:ollama)
      # All failures should be cleared
      assert state.failures == 0
      assert state.state == :closed
    end

    test "handles concurrent check requests" do
      tasks =
        for _ <- 1..20 do
          Task.async(fn ->
            CircuitBreaker.check(:ollama)
          end)
        end

      results = Task.await_many(tasks)

      # All checks should succeed when circuit is closed
      assert Enum.all?(results, fn result -> result == :ok end)
    end

    test "concurrent checks on open circuit all fail" do
      CircuitBreaker.force_open(:ollama)
      Process.sleep(50)

      tasks =
        for _ <- 1..10 do
          Task.async(fn ->
            CircuitBreaker.check(:ollama)
          end)
        end

      results = Task.await_many(tasks)

      # All should return circuit_open error
      assert Enum.all?(results, fn result -> result == {:error, :circuit_open} end)
    end
  end

  describe "telemetry integration" do
    test "emits telemetry event when circuit opens" do
      test_pid = self()

      :telemetry.attach(
        "circuit-open-test",
        [:app, :llm, :circuit_breaker, :open],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, :open, measurements, metadata})
        end,
        nil
      )

      # Trigger circuit open
      for _ <- 1..5 do
        CircuitBreaker.record_failure(:ollama)
      end

      assert_receive {:telemetry, :open, measurements, metadata}, 500

      assert metadata.backend == :ollama
      assert is_map(measurements)
      # Measurements should have failure count
      assert measurements.failures == 5

      :telemetry.detach("circuit-open-test")
    end
  end

  describe "edge cases" do
    test "handles rapid state transitions" do
      # Rapidly cycle through operations
      for _ <- 1..3 do
        CircuitBreaker.force_open(:ollama)
        Process.sleep(10)
        CircuitBreaker.reset(:ollama)
        Process.sleep(10)
      end

      # Should end in valid state
      state = CircuitBreaker.get_state(:ollama)
      assert state.state in [:closed, :open, :half_open]
    end

    test "get_state returns valid structure for unknown backend" do
      # Should not crash, might return default state
      result = CircuitBreaker.get_state(:unknown_backend)
      assert is_map(result) or result == nil
    end

    test "recording failures near threshold" do
      # Record exactly at threshold
      for _ <- 1..5 do
        CircuitBreaker.record_failure(:ollama)
      end

      Process.sleep(100)

      state = CircuitBreaker.get_state(:ollama)
      assert state.state == :open

      # Reset and try one less than threshold
      CircuitBreaker.reset(:ollama)
      Process.sleep(50)

      for _ <- 1..4 do
        CircuitBreaker.record_failure(:ollama)
      end

      Process.sleep(100)

      state = CircuitBreaker.get_state(:ollama)
      assert state.state == :closed
      assert state.failures == 4
    end
  end

  describe "failure recovery" do
    test "success resets failure count immediately" do
      # Build up failures
      for _ <- 1..4 do
        CircuitBreaker.record_failure(:ollama)
      end

      Process.sleep(50)

      # Single success resets all failures in closed state
      CircuitBreaker.record_success(:ollama)
      Process.sleep(50)

      state = CircuitBreaker.get_state(:ollama)
      assert state.failures == 0
      assert state.state == :closed
    end

    test "circuit doesn't open if successes interspersed with failures" do
      # Alternate failures and successes
      for _ <- 1..3 do
        CircuitBreaker.record_failure(:ollama)
        CircuitBreaker.record_failure(:ollama)
        Process.sleep(20)
        # Success resets all failures
        CircuitBreaker.record_success(:ollama)
        Process.sleep(20)
      end

      state = CircuitBreaker.get_state(:ollama)
      # Should never reach threshold of 5 because successes reset count
      assert state.state == :closed
      assert state.failures == 0
    end
  end
end
