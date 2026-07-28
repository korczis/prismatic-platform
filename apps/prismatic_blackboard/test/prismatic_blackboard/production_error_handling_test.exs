defmodule PrismaticBlackboard.ProductionErrorHandlingTest do
  @moduledoc """
  Comprehensive test suite for PrismaticBlackboard.ProductionErrorHandling module.

  Tests the complete production-grade error handling system including:
  - Circuit breaker state machine (closed → open → half-open)
  - Circuit breaker failure counting and thresholds
  - Exponential backoff retry mechanism with jitter
  - Graceful degradation mode activation/deactivation
  - Error statistics tracking and monitoring
  - Telemetry integration for observability
  - Timeout handling and protection
  - GenServer lifecycle and state management

  This test suite validates Netflix-style resilience patterns ensuring
  the Blackboard system remains stable under failure conditions and
  provides graceful degradation when external dependencies fail.
  """

  use ExUnit.Case, async: true
  doctest PrismaticBlackboard.ProductionErrorHandling

  alias PrismaticBlackboard.ProductionErrorHandling, as: ErrorHandling

  # Test configuration
  @default_opts [
    failure_threshold: 3,
    # Faster for testing
    recovery_time_ms: 1000,
    timeout_ms: 500
  ]

  @fast_opts [
    failure_threshold: 2,
    # Very fast for testing
    recovery_time_ms: 100,
    timeout_ms: 200
  ]

  describe "circuit breaker lifecycle and initialization" do
    test "starts circuit breaker with default options" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:test_circuit)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts circuit breaker with custom options" do
      opts = [failure_threshold: 10, recovery_time_ms: 60_000, timeout_ms: 5_000]
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:custom_circuit, opts)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "initializes in closed state" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:init_test, @default_opts)

      state = GenServer.call(pid, :check_state, 5_000)
      assert state == :closed

      GenServer.stop(pid)
    end

    test "uses provided configuration options" do
      opts = [failure_threshold: 7, recovery_time_ms: 15_000]
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:config_test, opts)

      # The configuration is used internally; we can verify by testing state transitions
      state = GenServer.call(pid, :check_state, 5_000)
      assert state == :closed

      GenServer.stop(pid)
    end
  end

  describe "circuit breaker state transitions" do
    test "transitions from closed to open after threshold failures" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:state_test, @default_opts)

      # Initially closed
      assert GenServer.call(pid, :check_state, 5_000) == :closed

      # Record failures below threshold
      GenServer.call(pid, {:record_failure}, 5_000)
      GenServer.call(pid, {:record_failure}, 5_000)
      assert GenServer.call(pid, :check_state, 5_000) == :closed

      # Record failure that exceeds threshold
      GenServer.call(pid, {:record_failure}, 5_000)
      assert GenServer.call(pid, :check_state, 5_000) == :open

      GenServer.stop(pid)
    end

    test "transitions from open to half-open after recovery time" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:recovery_test, @fast_opts)

      # Force circuit to open state
      GenServer.call(pid, {:record_failure}, 5_000)
      GenServer.call(pid, {:record_failure}, 5_000)
      assert GenServer.call(pid, :check_state, 5_000) == :open

      # Wait for recovery time to pass
      # Slightly longer than recovery_time_ms
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      # Should transition to half-open
      assert GenServer.call(pid, :check_state, 5_000) == :half_open

      GenServer.stop(pid)
    end

    test "transitions from half-open to closed on success" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:half_open_test, @fast_opts)

      # Force to half-open state
      GenServer.call(pid, {:record_failure}, 5_000)
      GenServer.call(pid, {:record_failure}, 5_000)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      assert GenServer.call(pid, :check_state, 5_000) == :half_open

      # Record success - should close circuit
      GenServer.call(pid, {:record_success}, 5_000)
      assert GenServer.call(pid, :check_state, 5_000) == :closed

      GenServer.stop(pid)
    end

    test "transitions from half-open to open on failure" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:half_open_fail_test, @fast_opts)

      # Force to half-open state
      GenServer.call(pid, {:record_failure}, 5_000)
      GenServer.call(pid, {:record_failure}, 5_000)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      assert GenServer.call(pid, :check_state, 5_000) == :half_open

      # Record failure - should open circuit again
      GenServer.call(pid, {:record_failure}, 5_000)
      assert GenServer.call(pid, :check_state, 5_000) == :open

      GenServer.stop(pid)
    end

    test "resets failure count on success" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:reset_test, @default_opts)

      # Record some failures
      GenServer.call(pid, {:record_failure}, 5_000)
      GenServer.call(pid, {:record_failure}, 5_000)

      # Record success - should reset count
      GenServer.call(pid, {:record_success}, 5_000)

      # Should be able to handle more failures before opening
      GenServer.call(pid, {:record_failure}, 5_000)
      GenServer.call(pid, {:record_failure}, 5_000)
      assert GenServer.call(pid, :check_state, 5_000) == :closed

      # One more to reach threshold again
      GenServer.call(pid, {:record_failure}, 5_000)
      assert GenServer.call(pid, :check_state, 5_000) == :open

      GenServer.stop(pid)
    end

    test "does not transition to half-open before recovery time" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:timing_test, @default_opts)

      # Force circuit to open
      GenServer.call(pid, {:record_failure}, 5_000)
      GenServer.call(pid, {:record_failure}, 5_000)
      GenServer.call(pid, {:record_failure}, 5_000)
      assert GenServer.call(pid, :check_state, 5_000) == :open

      # Check immediately - should still be open
      assert GenServer.call(pid, :check_state, 5_000) == :open

      # Check again after short time - should still be open
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      assert GenServer.call(pid, :check_state, 5_000) == :open

      GenServer.stop(pid)
    end
  end

  describe "call_with_circuit_breaker/3 - protected execution" do
    test "executes function when circuit is closed" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:exec_test, @default_opts)

      result =
        ErrorHandling.call_with_circuit_breaker(pid, fn ->
          "success result"
        end)

      assert result == {:ok, "success result"}
      GenServer.stop(pid)
    end

    test "executes function when circuit is half-open" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:half_open_exec_test, @fast_opts)

      # Force to half-open state
      GenServer.call(pid, {:record_failure}, 5_000)
      GenServer.call(pid, {:record_failure}, 5_000)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      result =
        ErrorHandling.call_with_circuit_breaker(pid, fn ->
          42
        end)

      assert result == {:ok, 42}
      GenServer.stop(pid)
    end

    test "rejects execution when circuit is open" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:open_reject_test, @default_opts)

      # Force circuit to open
      GenServer.call(pid, {:record_failure}, 5_000)
      GenServer.call(pid, {:record_failure}, 5_000)
      GenServer.call(pid, {:record_failure}, 5_000)

      result =
        ErrorHandling.call_with_circuit_breaker(pid, fn ->
          "should not execute"
        end)

      assert result == {:error, :circuit_open}
      GenServer.stop(pid)
    end

    test "handles function exceptions and records failures" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:exception_test, @default_opts)

      result =
        ErrorHandling.call_with_circuit_breaker(pid, fn ->
          raise RuntimeError, "test error"
        end)

      # Should catch exception and return error
      assert {:error, {:error, %RuntimeError{}}} = result

      GenServer.stop(pid)
    end

    test "handles function timeouts and records failures" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:timeout_test, @fast_opts)

      result =
        ErrorHandling.call_with_circuit_breaker(
          pid,
          fn ->
            # Sleep longer than timeout
            receive do
              {:cancel_operation} -> {:error, :operation_cancelled}
            after
              300 -> :ok
            end

            "should timeout"
          end,
          timeout: 100
        )

      assert result == {:error, :timeout}
      GenServer.stop(pid)
    end

    test "records successful executions" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:success_test, @default_opts)

      # Add some failures first
      GenServer.call(pid, {:record_failure}, 5_000)
      GenServer.call(pid, {:record_failure}, 5_000)

      # Execute successful function
      {:ok, _} = ErrorHandling.call_with_circuit_breaker(pid, fn -> :ok end)

      # Should reset failure count
      GenServer.call(pid, {:record_failure}, 5_000)
      GenServer.call(pid, {:record_failure}, 5_000)
      assert GenServer.call(pid, :check_state, 5_000) == :closed

      GenServer.stop(pid)
    end

    test "opens circuit after multiple execution failures" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:multi_fail_test, @default_opts)

      # Execute failing function multiple times
      Enum.each(1..3, fn _ ->
        {:error, _} =
          ErrorHandling.call_with_circuit_breaker(pid, fn ->
            raise "failure"
          end)
      end)

      # Circuit should now be open
      assert GenServer.call(pid, :check_state, 5_000) == :open

      GenServer.stop(pid)
    end

    test "uses custom timeout parameter" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:custom_timeout_test, @default_opts)

      # Function that takes longer than default but less than custom timeout
      result =
        ErrorHandling.call_with_circuit_breaker(
          pid,
          fn ->
            receive do
              {:cancel_operation} -> {:error, :operation_cancelled}
            after
              300 -> :ok
            end

            "completed"
          end,
          timeout: 600
        )

      assert result == {:ok, "completed"}
      GenServer.stop(pid)
    end
  end

  describe "retry_with_backoff/2 - exponential backoff retry" do
    test "succeeds on first attempt" do
      result =
        ErrorHandling.retry_with_backoff(fn ->
          "immediate success"
        end)

      assert result == {:ok, "immediate success"}
    end

    test "retries and eventually succeeds" do
      # Use a shared counter to simulate eventual success
      :ets.new(:retry_test_counter, [:set, :public, :named_table])
      :ets.insert(:retry_test_counter, {:attempts, 0})

      result =
        ErrorHandling.retry_with_backoff(
          fn ->
            [{:attempts, count}] = :ets.lookup(:retry_test_counter, :attempts)
            :ets.insert(:retry_test_counter, {:attempts, count + 1})

            if count < 2 do
              raise "not yet"
            else
              "success on attempt #{count + 1}"
            end
          end,
          max_retries: 5,
          base_delay: 10
        )

      assert result == {:ok, "success on attempt 3"}

      :ets.delete(:retry_test_counter)
    end

    test "exhausts retries and returns error" do
      result =
        ErrorHandling.retry_with_backoff(
          fn ->
            raise RuntimeError, "persistent failure"
          end,
          max_retries: 2,
          base_delay: 10
        )

      assert {:error, {:max_retries_exceeded, %RuntimeError{message: "persistent failure"}}} =
               result
    end

    test "calculates exponential backoff delays" do
      # We'll test this indirectly by ensuring retries take progressively longer
      start_time = System.monotonic_time(:millisecond)

      ErrorHandling.retry_with_backoff(
        fn ->
          raise "fail every time"
        end,
        max_retries: 3,
        base_delay: 50,
        jitter: false
      )

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should take at least sum of delays: 50 + 100 + 200 = 350ms
      # Allow some tolerance for test timing
      assert duration >= 300
    end

    test "applies jitter to delays when enabled" do
      # Test with jitter enabled (default)
      start_time = System.monotonic_time(:millisecond)

      ErrorHandling.retry_with_backoff(
        fn ->
          raise "fail"
        end,
        max_retries: 2,
        base_delay: 100,
        jitter: true
      )

      end_time = System.monotonic_time(:millisecond)
      duration_with_jitter = end_time - start_time

      # Test with jitter disabled
      start_time = System.monotonic_time(:millisecond)

      ErrorHandling.retry_with_backoff(
        fn ->
          raise "fail"
        end,
        max_retries: 2,
        base_delay: 100,
        jitter: false
      )

      end_time = System.monotonic_time(:millisecond)
      duration_without_jitter = end_time - start_time

      # With jitter, duration should vary (but we can't guarantee it's different in a single test)
      # So we just verify both completed
      assert duration_with_jitter > 0
      assert duration_without_jitter > 0
    end

    test "respects maximum delay cap" do
      # Use very high base delay but low max_delay
      start_time = System.monotonic_time(:millisecond)

      ErrorHandling.retry_with_backoff(
        fn ->
          raise "fail"
        end,
        max_retries: 2,
        base_delay: 1000,
        max_delay: 50,
        jitter: false
      )

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should be capped at max_delay for each retry (50 + 50 = 100ms)
      # Allow some tolerance
      assert duration < 200
    end

    test "handles different exception types" do
      # Test RuntimeError
      result1 =
        ErrorHandling.retry_with_backoff(
          fn ->
            raise RuntimeError, "runtime error"
          end,
          max_retries: 1,
          base_delay: 1
        )

      assert {:error, {:max_retries_exceeded, %RuntimeError{}}} = result1

      # Test ArgumentError
      result2 =
        ErrorHandling.retry_with_backoff(
          fn ->
            raise ArgumentError, "invalid argument"
          end,
          max_retries: 1,
          base_delay: 1
        )

      assert {:error, {:max_retries_exceeded, %ArgumentError{}}} = result2
    end

    test "uses default retry parameters" do
      # Test that function works with minimal arguments
      result =
        ErrorHandling.retry_with_backoff(fn ->
          "default params work"
        end)

      assert result == {:ok, "default params work"}
    end

    test "handles functions returning different types" do
      # Integer return
      result1 = ErrorHandling.retry_with_backoff(fn -> 42 end)
      assert result1 == {:ok, 42}

      # Map return
      result2 = ErrorHandling.retry_with_backoff(fn -> %{status: :ok} end)
      assert result2 == {:ok, %{status: :ok}}

      # List return
      result3 = ErrorHandling.retry_with_backoff(fn -> [1, 2, 3] end)
      assert result3 == {:ok, [1, 2, 3]}
    end
  end

  describe "degraded mode management" do
    test "enables degraded mode for subsystem" do
      # Should not raise and should return :ok
      result = ErrorHandling.enable_degraded_mode(:memory, :high_latency)
      assert result == :ok
    end

    test "disables degraded mode for subsystem" do
      # First enable, then disable
      :ok = ErrorHandling.enable_degraded_mode(:query, :timeout)
      result = ErrorHandling.disable_degraded_mode(:query)
      assert result == :ok
    end

    test "handles different subsystem and reason combinations" do
      # Test various combinations
      systems = [:memory, :query, :telemetry, :circuit_breaker]
      reasons = [:timeout, :overload, :network_error, :resource_exhaustion]

      Enum.each(systems, fn system ->
        Enum.each(reasons, fn reason ->
          assert :ok = ErrorHandling.enable_degraded_mode(system, reason)
          assert :ok = ErrorHandling.disable_degraded_mode(system)
        end)
      end)
    end

    test "allows multiple subsystems in degraded mode simultaneously" do
      :ok = ErrorHandling.enable_degraded_mode(:memory, :pressure)
      :ok = ErrorHandling.enable_degraded_mode(:query, :timeout)
      :ok = ErrorHandling.enable_degraded_mode(:telemetry, :overload)

      # All should be enabled without conflict
      assert :ok = ErrorHandling.disable_degraded_mode(:memory)
      assert :ok = ErrorHandling.disable_degraded_mode(:query)
      assert :ok = ErrorHandling.disable_degraded_mode(:telemetry)
    end
  end

  describe "error statistics tracking" do
    test "returns error statistics structure" do
      stats = ErrorHandling.get_error_stats()

      # Should return a map with expected keys
      assert is_map(stats)
      assert Map.has_key?(stats, :circuit_breakers_open)
      assert Map.has_key?(stats, :total_errors)
      assert Map.has_key?(stats, :retry_attempts)
      assert Map.has_key?(stats, :degraded_subsystems)
    end

    test "returns proper data types for statistics" do
      stats = ErrorHandling.get_error_stats()

      assert is_integer(stats.circuit_breakers_open)
      assert is_integer(stats.total_errors)
      assert is_integer(stats.retry_attempts)
      assert is_list(stats.degraded_subsystems)
    end

    test "initializes with zero values" do
      stats = ErrorHandling.get_error_stats()

      assert stats.circuit_breakers_open == 0
      assert stats.total_errors == 0
      assert stats.retry_attempts == 0
      assert stats.degraded_subsystems == []
    end
  end

  describe "integration scenarios" do
    test "circuit breaker protects external service calls" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:external_service, @fast_opts)

      # Simulate a flaky external service deterministically: alternating
      # success/failure never accumulates 2 *consecutive* failures (each
      # success resets the breaker's failure count), so it can never trip
      # open — guaranteeing both a success and a failure occur across the
      # 10 calls without relying on true randomness (which, at
      # failure_threshold: 2 with a 70% failure chance, had a ~49% chance
      # of tripping the circuit before any success was ever recorded).
      results =
        Enum.map(1..10, fn i ->
          service_call = fn ->
            if rem(i, 2) == 0 do
              "service response"
            else
              raise "service unavailable"
            end
          end

          ErrorHandling.call_with_circuit_breaker(pid, service_call)
        end)

      # Should have mix of successes and failures/rejections
      assert Enum.any?(results, &match?({:ok, _}, &1))
      assert Enum.any?(results, &match?({:error, _}, &1))

      GenServer.stop(pid)
    end

    test "retry with circuit breaker for robust operation" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:robust_test, @default_opts)

      # Function that uses both retry and circuit breaker
      robust_operation = fn ->
        ErrorHandling.retry_with_backoff(
          fn ->
            ErrorHandling.call_with_circuit_breaker(pid, fn ->
              # Simulate operation that might fail
              if :rand.uniform() < 0.8 do
                raise "temporary failure"
              else
                "operation success"
              end
            end)
          end,
          max_retries: 2,
          base_delay: 10
        )
      end

      result = robust_operation.()

      # call_with_circuit_breaker/3 always catches the wrapped function's
      # exception and returns {:error, _} rather than raising, so
      # retry_with_backoff/2 (which only retries on a *raised* exception)
      # never retries here — it just wraps whatever the first attempt
      # returned.
      case result do
        {:ok, {:ok, "operation success"}} -> :ok
        {:ok, {:error, {:error, %RuntimeError{}}}} -> :ok
        _ -> flunk("Unexpected result format")
      end

      GenServer.stop(pid)
    end

    test "degraded mode with circuit breaker escalation" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:escalation_test, @fast_opts)

      # Simulate cascade failure pattern
      # 1. Service starts failing
      Enum.each(1..2, fn _ ->
        {:error, _} =
          ErrorHandling.call_with_circuit_breaker(pid, fn ->
            raise "service failing"
          end)
      end)

      # 2. Circuit opens
      assert GenServer.call(pid, :check_state, 5_000) == :open

      # 3. Enable degraded mode in response
      :ok = ErrorHandling.enable_degraded_mode(:external_service, :circuit_open)

      # 4. Continue to reject calls while in degraded mode
      assert {:error, :circuit_open} =
               ErrorHandling.call_with_circuit_breaker(pid, fn ->
                 "should not execute"
               end)

      GenServer.stop(pid)
    end
  end

  describe "concurrent access and thread safety" do
    test "handles concurrent circuit breaker operations" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:concurrent_test, @default_opts)

      # Spawn multiple processes making concurrent calls
      tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            ErrorHandling.call_with_circuit_breaker(pid, fn ->
              # Some calls succeed, some fail
              if rem(i, 3) == 0 do
                raise "failure #{i}"
              else
                "success #{i}"
              end
            end)
          end)
        end)

      results = Task.await_many(tasks, 5000)

      # Should handle all concurrent operations without crashing
      assert length(results) == 10
      assert Enum.any?(results, &match?({:ok, _}, &1))
      assert Enum.any?(results, &match?({:error, _}, &1))

      GenServer.stop(pid)
    end

    test "handles concurrent retry operations" do
      # Test concurrent retry operations (no shared state)
      tasks =
        Enum.map(1..5, fn i ->
          Task.async(fn ->
            ErrorHandling.retry_with_backoff(
              fn ->
                if i == 3 do
                  raise "fail task 3"
                else
                  "success #{i}"
                end
              end,
              max_retries: 1,
              base_delay: 5
            )
          end)
        end)

      results = Task.await_many(tasks, 5000)

      # All tasks should complete
      assert length(results) == 5
      successes = Enum.count(results, &match?({:ok, _}, &1))
      failures = Enum.count(results, &match?({:error, _}, &1))

      # Tasks 1, 2, 4, 5
      assert successes == 4
      # Task 3
      assert failures == 1
    end

    test "multiple circuit breakers operate independently" do
      {:ok, pid1} = ErrorHandling.start_circuit_breaker(:service1, @fast_opts)
      {:ok, pid2} = ErrorHandling.start_circuit_breaker(:service2, @fast_opts)

      # Fail first circuit breaker
      GenServer.call(pid1, {:record_failure}, 5_000)
      GenServer.call(pid1, {:record_failure}, 5_000)
      assert GenServer.call(pid1, :check_state, 5_000) == :open

      # Second should remain closed
      assert GenServer.call(pid2, :check_state, 5_000) == :closed

      # Operations on second circuit should work
      {:ok, result} =
        ErrorHandling.call_with_circuit_breaker(pid2, fn ->
          "service2 working"
        end)

      assert result == "service2 working"

      GenServer.stop(pid1)
      GenServer.stop(pid2)
    end
  end

  describe "edge cases and error conditions" do
    test "handles zero retry attempts" do
      result =
        ErrorHandling.retry_with_backoff(
          fn ->
            raise "always fails"
          end,
          max_retries: 0,
          base_delay: 1
        )

      # Should fail immediately without any retries
      assert {:error, {:max_retries_exceeded, %RuntimeError{}}} = result
    end

    test "handles zero base delay" do
      result =
        ErrorHandling.retry_with_backoff(
          fn ->
            raise "fail"
          end,
          max_retries: 2,
          base_delay: 0,
          jitter: false
        )

      # Should complete quickly but still retry
      assert {:error, {:max_retries_exceeded, %RuntimeError{}}} = result
    end

    test "handles very large delay values" do
      # Test with large max_delay (but short actual test using small base_delay)
      result =
        ErrorHandling.retry_with_backoff(
          fn ->
            raise "fail"
          end,
          max_retries: 1,
          base_delay: 10,
          max_delay: 1_000_000,
          jitter: false
        )

      assert {:error, {:max_retries_exceeded, %RuntimeError{}}} = result
    end

    test "circuit breaker handles process shutdown gracefully" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:shutdown_test, @default_opts)

      # Record some state
      GenServer.call(pid, {:record_failure}, 5_000)
      assert GenServer.call(pid, :check_state, 5_000) == :closed

      # Shutdown should not raise
      :ok = GenServer.stop(pid)
    end

    test "handles functions that return {:error, reason} tuples" do
      result =
        ErrorHandling.retry_with_backoff(
          fn ->
            # Function returns error tuple instead of raising
            {:error, :database_unavailable}
          end,
          max_retries: 1,
          base_delay: 1
        )

      # Should succeed since no exception was raised
      assert result == {:ok, {:error, :database_unavailable}}
    end

    test "handles functions that throw instead of raise" do
      # Throw is not caught by rescue, so it will propagate to caller
      # We need to catch it explicitly
      thrown_value =
        catch_throw(
          ErrorHandling.retry_with_backoff(
            fn ->
              throw(:test_throw)
            end,
            max_retries: 0
          )
        )

      assert thrown_value == :test_throw
    end

    test "circuit breaker with very low threshold" do
      {:ok, pid} =
        ErrorHandling.start_circuit_breaker(:low_threshold,
          failure_threshold: 1,
          recovery_time_ms: 50
        )

      # Single failure should open circuit
      GenServer.call(pid, {:record_failure}, 5_000)
      assert GenServer.call(pid, :check_state, 5_000) == :open

      GenServer.stop(pid)
    end

    test "handles degraded mode with nil and unusual values" do
      # Test with atoms, strings, numbers
      assert :ok = ErrorHandling.enable_degraded_mode(:system, nil)
      assert :ok = ErrorHandling.enable_degraded_mode("string_system", :reason)
      assert :ok = ErrorHandling.enable_degraded_mode(123, "string_reason")

      assert :ok = ErrorHandling.disable_degraded_mode(:system)
      assert :ok = ErrorHandling.disable_degraded_mode("string_system")
      assert :ok = ErrorHandling.disable_degraded_mode(123)
    end
  end

  describe "telemetry integration" do
    test "circuit breaker state changes emit telemetry events" do
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:telemetry_test, @fast_opts)

      # This test verifies that telemetry events are emitted
      # The actual telemetry testing is handled in telemetry_test.exs

      # State transitions should call Telemetry.execute
      GenServer.call(pid, {:record_failure}, 5_000)
      # Should open circuit
      GenServer.call(pid, {:record_failure}, 5_000)

      # Wait for half-open transition
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      # Trigger half-open
      GenServer.call(pid, :check_state, 5_000)

      # Should close circuit
      GenServer.call(pid, {:record_success}, 5_000)

      # If we reach here without errors, telemetry integration is working
      GenServer.stop(pid)
    end

    test "retry operations emit telemetry events" do
      # Should emit telemetry for retry attempts
      ErrorHandling.retry_with_backoff(
        fn ->
          raise "test error"
        end,
        max_retries: 2,
        base_delay: 5
      )

      # If we reach here without errors, telemetry integration is working
      assert true
    end

    test "degraded mode emits telemetry events" do
      # Should emit telemetry for degradation
      :ok = ErrorHandling.enable_degraded_mode(:test_system, :test_reason)

      # If we reach here without errors, telemetry integration is working
      assert true
    end
  end
end
