defmodule PrismaticStorage.RetryHelperTest do
  @moduledoc """
  Tests for PrismaticStorage.RetryHelper - Exponential backoff retry logic.

  Tests verify:
  - Retry with exponential backoff
  - Retryable error detection
  - Max retry attempts enforcement
  - Jitter application
  - Circuit breaker integration
  - Telemetry event emission
  """

  use ExUnit.Case, async: false
  doctest PrismaticStorage.RetryHelper

  alias PrismaticStorage.RetryHelper
  alias PrismaticStorage.CircuitBreaker

  @moduletag :retry
  @moduletag timeout: 30_000

  describe "retry_op/2 - successful operations" do
    test "returns result immediately on success" do
      result =
        RetryHelper.retry_op(fn ->
          {:ok, "success"}
        end)

      assert {:ok, "success"} == result
    end

    test "does not retry on successful operation" do
      attempt_count = :counters.new(1, [])

      result =
        RetryHelper.retry_op(fn ->
          :counters.add(attempt_count, 1, 1)
          {:ok, "success"}
        end)

      assert {:ok, "success"} == result
      assert :counters.get(attempt_count, 1) == 1
    end
  end

  describe "retry_op/2 - retryable errors" do
    test "retries on retryable errors" do
      attempt_count = :counters.new(1, [])

      result =
        RetryHelper.retry_op(
          fn ->
            :counters.add(attempt_count, 1, 1)
            count = :counters.get(attempt_count, 1)

            if count < 3 do
              throw(:timeout)
            else
              {:ok, "success after #{count} attempts"}
            end
          end,
          max_attempts: 5
        )

      assert {:ok, "success after 3 attempts"} == result
      assert :counters.get(attempt_count, 1) == 3
    end

    test "returns error after max attempts exceeded" do
      result =
        RetryHelper.retry_op(
          fn ->
            throw(:timeout)
          end,
          max_attempts: 3
        )

      assert {:error, :max_retries_exceeded} == result
    end

    test "retries with exponential backoff" do
      start_time = System.monotonic_time(:millisecond)

      RetryHelper.retry_op(
        fn ->
          throw(:timeout)
        end,
        max_attempts: 4,
        base_delay_ms: 100,
        max_delay_ms: 1000
      )

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should wait: ~100ms + ~200ms + ~400ms = ~700ms
      # With jitter, could be 630ms to 770ms
      assert duration >= 600,
             "Expected at least 600ms with backoff, got #{duration}ms"

      assert duration <= 1500,
             "Expected less than 1500ms with backoff, got #{duration}ms"
    end
  end

  describe "retry_op/2 - non-retryable errors" do
    test "does not retry on non-retryable errors" do
      attempt_count = :counters.new(1, [])

      result =
        RetryHelper.retry_op(
          fn ->
            :counters.add(attempt_count, 1, 1)
            {:error, :not_found}
          end,
          max_attempts: 5
        )

      assert {:error, :not_found} == result
      assert :counters.get(attempt_count, 1) == 1
    end
  end

  describe "retry_op/2 - configuration" do
    test "respects custom max_attempts" do
      attempt_count = :counters.new(1, [])

      RetryHelper.retry_op(
        fn ->
          :counters.add(attempt_count, 1, 1)
          throw(:timeout)
        end,
        max_attempts: 3
      )

      # Should attempt 3 times
      assert :counters.get(attempt_count, 1) == 3
    end

    test "respects custom base_delay_ms" do
      start_time = System.monotonic_time(:millisecond)

      RetryHelper.retry_op(
        fn ->
          throw(:timeout)
        end,
        max_attempts: 2,
        base_delay_ms: 200
      )

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should wait at least ~200ms for one retry
      assert duration >= 180,
             "Expected at least 180ms delay, got #{duration}ms"
    end

    test "respects max_delay_ms cap" do
      start_time = System.monotonic_time(:millisecond)

      RetryHelper.retry_op(
        fn ->
          throw(:timeout)
        end,
        max_attempts: 4,
        base_delay_ms: 1000,
        max_delay_ms: 500
      )

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # With max_delay_ms=500, should not exceed ~1500ms total
      # (3 retries × 500ms max each)
      assert duration <= 2000,
             "Expected less than 2000ms with max delay cap, got #{duration}ms"
    end
  end

  describe "backoff_delay/2" do
    test "calculates exponential backoff correctly" do
      # Attempt 1: base_delay * 2^0 = 100ms
      delay1 = RetryHelper.backoff_delay(1, base: 100, jitter: 0)
      assert delay1 == 100

      # Attempt 2: base_delay * 2^1 = 200ms
      delay2 = RetryHelper.backoff_delay(2, base: 100, jitter: 0)
      assert delay2 == 200

      # Attempt 3: base_delay * 2^2 = 400ms
      delay3 = RetryHelper.backoff_delay(3, base: 100, jitter: 0)
      assert delay3 == 400

      # Attempt 4: base_delay * 2^3 = 800ms
      delay4 = RetryHelper.backoff_delay(4, base: 100, jitter: 0)
      assert delay4 == 800
    end

    test "applies jitter correctly" do
      # With 10% jitter, delay should be ±10% of calculated value
      delays =
        for _ <- 1..100 do
          RetryHelper.backoff_delay(3, base: 100, jitter: 0.1)
        end

      # Expected: 400ms ± 10% = 360ms to 440ms
      assert Enum.all?(delays, fn delay -> delay >= 360 and delay <= 440 end)
    end

    test "respects max delay cap" do
      # Attempt 10: would be 100 * 2^9 = 51,200ms, but capped at 5000ms
      delay = RetryHelper.backoff_delay(10, base: 100, max: 5000, jitter: 0)
      assert delay <= 5000
    end
  end

  describe "retryable_error?/1" do
    test "identifies retryable errors" do
      assert RetryHelper.retryable_error?({:error, :timeout}) == true
      assert RetryHelper.retryable_error?({:error, :connection_refused}) == true
      assert RetryHelper.retryable_error?({:error, :econnrefused}) == true
    end

    test "identifies non-retryable errors" do
      assert RetryHelper.retryable_error?({:error, :not_found}) == false
      assert RetryHelper.retryable_error?({:error, :unauthorized}) == false
      assert RetryHelper.retryable_error?({:ok, "success"}) == false
    end
  end

  describe "retry_with_circuit_breaker/3" do
    setup do
      # Create unique circuit breaker for each test
      circuit_name = :"test_circuit_#{:erlang.unique_integer([:positive])}"

      CircuitBreaker.install(circuit_name,
        failure_threshold: 5,
        failure_window: 10_000,
        reset_timeout: 2_000
      )

      on_exit(fn ->
        CircuitBreaker.remove(circuit_name)
      end)

      {:ok, circuit_name: circuit_name}
    end

    test "combines retry and circuit breaker protection", %{circuit_name: circuit_name} do
      attempt_count = :counters.new(1, [])

      result =
        RetryHelper.retry_with_circuit_breaker(
          circuit_name,
          fn ->
            :counters.add(attempt_count, 1, 1)
            count = :counters.get(attempt_count, 1)

            if count < 3 do
              throw(:timeout)
            else
              {:ok, "success"}
            end
          end,
          max_attempts: 5
        )

      assert {:ok, "success"} == result
      assert :counters.get(attempt_count, 1) == 3
    end

    test "returns error immediately when circuit is OPEN", %{circuit_name: circuit_name} do
      # Open the circuit by exceeding failure threshold
      for _ <- 1..5 do
        CircuitBreaker.call(circuit_name, fn -> {:error, :failure} end)
      end

      assert CircuitBreaker.status(circuit_name) == :blown

      # Retry should immediately return :circuit_open without executing function
      executed = :not_executed

      result =
        RetryHelper.retry_with_circuit_breaker(
          circuit_name,
          fn ->
            executed = :executed
            {:ok, "should not happen"}
          end
        )

      assert {:error, :circuit_open} == result
      assert executed == :not_executed
    end

    test "falls back to retry-only if circuit breaker not found" do
      attempt_count = :counters.new(1, [])

      result =
        RetryHelper.retry_with_circuit_breaker(
          :non_existent_circuit,
          fn ->
            :counters.add(attempt_count, 1, 1)
            count = :counters.get(attempt_count, 1)

            if count < 2 do
              throw(:timeout)
            else
              {:ok, "success"}
            end
          end,
          max_attempts: 3
        )

      assert {:ok, "success"} == result
      assert :counters.get(attempt_count, 1) == 2
    end
  end

  describe "retry with exceptions" do
    test "handles exceptions and converts to error tuple" do
      result =
        RetryHelper.retry_op(
          fn ->
            raise "test exception"
          end,
          max_attempts: 1
        )

      assert {:error, {:exception, %RuntimeError{}}} = result
    end

    test "does not retry on exceptions" do
      attempt_count = :counters.new(1, [])

      RetryHelper.retry_op(
        fn ->
          :counters.add(attempt_count, 1, 1)
          raise "test exception"
        end,
        max_attempts: 5
      )

      # Should only attempt once (exceptions are not retryable)
      assert :counters.get(attempt_count, 1) == 1
    end
  end

  describe "concurrent retry operations" do
    @tag :concurrent
    test "handles concurrent retries correctly" do
      # Spawn 20 concurrent retry operations
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            RetryHelper.retry_op(
              fn ->
                # Simulate intermittent failures
                if :rand.uniform(100) > 70 do
                  {:ok, i}
                else
                  throw(:timeout)
                end
              end,
              max_attempts: 5
            )
          end)
        end

      # Wait for all tasks
      results = Task.await_many(tasks, 10_000)

      # Most should eventually succeed
      successful =
        Enum.count(results, fn
          {:ok, _} -> true
          _ -> false
        end)

      assert successful >= 15, "Expected at least 15 successful retries, got #{successful}"
    end
  end

  describe "real-world scenario - database connection" do
    test "retries database connection with exponential backoff" do
      # Simulate flaky database connection
      connection_attempts = :counters.new(1, [])

      result =
        RetryHelper.retry_op(
          fn ->
            :counters.add(connection_attempts, 1, 1)
            count = :counters.get(connection_attempts, 1)

            cond do
              count < 3 ->
                # First 2 attempts fail with timeout
                throw(:timeout)

              count == 3 ->
                # Third attempt succeeds
                {:ok, %{connection: "db_conn_#{count}", status: :connected}}

              true ->
                {:ok, %{connection: "db_conn_#{count}", status: :connected}}
            end
          end,
          max_attempts: 5,
          base_delay_ms: 100,
          max_delay_ms: 2000
        )

      assert {:ok, %{status: :connected}} = result
      assert :counters.get(connection_attempts, 1) == 3
    end
  end

  describe "real-world scenario - external API call" do
    test "retries external API with circuit breaker" do
      circuit_name = :"api_circuit_#{:erlang.unique_integer([:positive])}"

      CircuitBreaker.install(circuit_name,
        failure_threshold: 5,
        failure_window: 10_000,
        reset_timeout: 2_000
      )

      api_calls = :counters.new(1, [])

      result =
        RetryHelper.retry_with_circuit_breaker(
          circuit_name,
          fn ->
            :counters.add(api_calls, 1, 1)
            count = :counters.get(api_calls, 1)

            if count < 2 do
              throw(:connection_refused)
            else
              {:ok, %{status: 200, body: "API response"}}
            end
          end,
          max_attempts: 5,
          base_delay_ms: 200
        )

      assert {:ok, %{status: 200}} = result
      assert :counters.get(api_calls, 1) == 2

      CircuitBreaker.remove(circuit_name)
    end
  end
end
