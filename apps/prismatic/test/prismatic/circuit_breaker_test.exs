defmodule Prismatic.CircuitBreakerTest do
  use ExUnit.Case, async: false
  alias Prismatic.CircuitBreaker

  setup do
    # Start registry for circuit breakers
    start_supervised!({Registry, keys: :unique, name: Prismatic.CircuitBreakerRegistry})

    # Start a test circuit breaker
    {:ok, _pid} =
      CircuitBreaker.start_link(:test_service,
        failure_threshold: 3,
        recovery_timeout: 100,
        success_threshold: 2
      )

    :ok
  end

  describe "Circuit Breaker States" do
    test "starts in closed state" do
      assert CircuitBreaker.status(:test_service) == :closed
    end

    test "opens circuit after failure threshold" do
      # Cause 3 failures
      for _ <- 1..3 do
        CircuitBreaker.call(:test_service, fn -> {:error, :test_failure} end)
      end

      assert CircuitBreaker.status(:test_service) == :open
    end

    test "rejects calls when circuit is open" do
      # Open the circuit
      for _ <- 1..3 do
        CircuitBreaker.call(:test_service, fn -> {:error, :test_failure} end)
      end

      # Verify calls are rejected
      result = CircuitBreaker.call(:test_service, fn -> {:ok, :should_not_run} end)
      assert result == {:error, :circuit_open}
    end

    test "transitions to half-open after recovery timeout" do
      # Open the circuit
      for _ <- 1..3 do
        CircuitBreaker.call(:test_service, fn -> {:error, :test_failure} end)
      end

      assert CircuitBreaker.status(:test_service) == :open

      # Wait for recovery timeout
      Process.sleep(150)

      # First call should transition to half-open
      CircuitBreaker.call(:test_service, fn -> {:ok, :success} end)
      assert CircuitBreaker.status(:test_service) == :half_open
    end

    test "closes circuit after success threshold in half-open" do
      # Open the circuit
      for _ <- 1..3 do
        CircuitBreaker.call(:test_service, fn -> {:error, :test_failure} end)
      end

      # Wait for recovery
      Process.sleep(150)

      # Succeed twice to close circuit
      CircuitBreaker.call(:test_service, fn -> {:ok, :success} end)
      CircuitBreaker.call(:test_service, fn -> {:ok, :success} end)

      assert CircuitBreaker.status(:test_service) == :closed
    end

    test "reopens circuit if failure occurs in half-open" do
      # Open the circuit
      for _ <- 1..3 do
        CircuitBreaker.call(:test_service, fn -> {:error, :test_failure} end)
      end

      # Wait for recovery
      Process.sleep(150)

      # Transition to half-open
      CircuitBreaker.call(:test_service, fn -> {:ok, :success} end)
      assert CircuitBreaker.status(:test_service) == :half_open

      # Fail again - should reopen
      CircuitBreaker.call(:test_service, fn -> {:error, :failure_again} end)
      assert CircuitBreaker.status(:test_service) == :open
    end
  end

  describe "Fallback Behavior" do
    test "uses fallback when circuit is open" do
      # Open the circuit
      for _ <- 1..3 do
        CircuitBreaker.call(:test_service, fn -> {:error, :test_failure} end)
      end

      # Call with custom fallback
      result =
        CircuitBreaker.call(
          :test_service,
          fn -> {:ok, :should_not_run} end,
          fallback: fn -> {:ok, :fallback_value} end
        )

      assert result == {:ok, :fallback_value}
    end

    test "uses default fallback when none specified" do
      # Open the circuit
      for _ <- 1..3 do
        CircuitBreaker.call(:test_service, fn -> {:error, :test_failure} end)
      end

      result = CircuitBreaker.call(:test_service, fn -> {:ok, :should_not_run} end)
      assert result == {:error, :circuit_open}
    end
  end

  describe "Timeout Protection" do
    test "fails call when timeout is exceeded" do
      result =
        CircuitBreaker.call(
          :test_service,
          fn ->
            Process.sleep(200)
            {:ok, :late_response}
          end,
          timeout: 50
        )

      assert {:error, :timeout} = result
    end

    test "timeout counts as failure" do
      # Cause 3 timeouts
      for _ <- 1..3 do
        CircuitBreaker.call(
          :test_service,
          fn ->
            Process.sleep(100)
            {:ok, :late}
          end,
          timeout: 10
        )
      end

      assert CircuitBreaker.status(:test_service) == :open
    end
  end

  describe "Statistics" do
    test "tracks failure and success counts" do
      # 2 failures
      CircuitBreaker.call(:test_service, fn -> {:error, :fail1} end)
      CircuitBreaker.call(:test_service, fn -> {:error, :fail2} end)

      stats = CircuitBreaker.stats(:test_service)
      assert stats.failure_count == 2
      assert stats.status == :closed
    end

    test "provides comprehensive statistics" do
      stats = CircuitBreaker.stats(:test_service)

      assert stats.service == :test_service
      assert stats.status == :closed
      assert stats.failure_count == 0
      assert stats.success_count == 0
      assert is_map(stats.thresholds)
      assert stats.thresholds.failure == 3
      assert stats.thresholds.success == 2
    end
  end

  describe "Reset Functionality" do
    test "reset closes open circuit" do
      # Open the circuit
      for _ <- 1..3 do
        CircuitBreaker.call(:test_service, fn -> {:error, :test_failure} end)
      end

      assert CircuitBreaker.status(:test_service) == :open

      # Reset
      CircuitBreaker.reset(:test_service)

      assert CircuitBreaker.status(:test_service) == :closed
      stats = CircuitBreaker.stats(:test_service)
      assert stats.failure_count == 0
    end
  end

  describe "Exception Handling" do
    test "handles exceptions as failures" do
      # Cause 3 exceptions
      for _ <- 1..3 do
        CircuitBreaker.call(:test_service, fn ->
          raise "Test exception"
        end)
      end

      assert CircuitBreaker.status(:test_service) == :open
    end

    test "returns error tuple for exceptions" do
      result =
        CircuitBreaker.call(:test_service, fn ->
          raise "Test exception"
        end)

      assert {:error, _} = result
    end
  end
end
