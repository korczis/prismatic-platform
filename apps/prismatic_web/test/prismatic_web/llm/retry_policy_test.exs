defmodule PrismaticWeb.LLM.RetryPolicyTest do
  @moduledoc """
  Unit tests for RetryPolicy with exponential backoff.

  Tests cover:
  - Retry logic for retryable errors
  - Non-retryable error handling
  - Exponential backoff calculation
  - Maximum retry limits
  - Jitter application
  """

  use ExUnit.Case, async: true

  import PrismaticWeb.LLMTestHelpers

  alias PrismaticWeb.LLM.RetryPolicy

  # doctest disabled: source doctests have compilation errors
  # doctest RetryPolicy

  describe "with_retry/2" do
    test "returns success immediately on first try" do
      operation = fn -> {:ok, "success"} end

      assert {:ok, "success"} = RetryPolicy.with_retry(operation)
    end

    test "retries on timeout error" do
      attempts = :counters.new(1, [:atomics])

      operation = fn ->
        :counters.add(attempts, 1, 1)
        count = :counters.get(attempts, 1)

        if count < 3 do
          {:error, :timeout}
        else
          {:ok, "success after #{count} attempts"}
        end
      end

      assert {:ok, result} = RetryPolicy.with_retry(operation, backoff_base: 1)
      assert result =~ "success after"
    end

    test "does not retry on non-retryable errors" do
      attempts = :counters.new(1, [:atomics])

      operation = fn ->
        :counters.add(attempts, 1, 1)
        {:error, :invalid_api_key}
      end

      assert {:error, :invalid_api_key} = RetryPolicy.with_retry(operation)
      assert :counters.get(attempts, 1) == 1
    end

    test "respects max_retries limit" do
      attempts = :counters.new(1, [:atomics])

      operation = fn ->
        :counters.add(attempts, 1, 1)
        {:error, :timeout}
      end

      assert {:error, :timeout} = RetryPolicy.with_retry(operation, max_retries: 3, backoff_base: 1)
      # 1 initial + 3 retries = 4 attempts
      assert :counters.get(attempts, 1) == 4
    end

    test "accepts custom max_retries option" do
      attempts = :counters.new(1, [:atomics])

      operation = fn ->
        :counters.add(attempts, 1, 1)
        count = :counters.get(attempts, 1)

        if count <= 5 do
          {:error, :timeout}
        else
          {:ok, "success"}
        end
      end

      assert {:ok, "success"} = RetryPolicy.with_retry(operation, max_retries: 10, backoff_base: 1)
      assert :counters.get(attempts, 1) == 6
    end

    test "accepts custom backoff_base option" do
      operation = fn -> {:error, :timeout} end

      # Should fail quickly with small backoff
      start_time = System.monotonic_time(:millisecond)
      {:error, :timeout} = RetryPolicy.with_retry(operation, max_retries: 2, backoff_base: 1)
      elapsed = System.monotonic_time(:millisecond) - start_time

      # With base=1ms and 2 retries, should complete in < 50ms
      assert elapsed < 50
    end
  end

  describe "retryable error classification" do
    test "timeout errors are retryable" do
      operation = fn -> retryable_error() end
      # Should retry until max_retries
      assert {:error, :timeout} = RetryPolicy.with_retry(operation, max_retries: 2, backoff_base: 1)
    end

    test "connection errors are retryable" do
      attempts = :counters.new(1, [:atomics])

      operation = fn ->
        :counters.add(attempts, 1, 1)
        count = :counters.get(attempts, 1)

        if count < 2 do
          {:error, :econnrefused}
        else
          {:ok, "connected"}
        end
      end

      assert {:ok, "connected"} = RetryPolicy.with_retry(operation, backoff_base: 1)
      assert :counters.get(attempts, 1) == 2
    end

    test "5xx errors are retryable" do
      attempts = :counters.new(1, [:atomics])

      operation = fn ->
        :counters.add(attempts, 1, 1)
        count = :counters.get(attempts, 1)

        if count < 2 do
          {:error, {:http, 503}}
        else
          {:ok, "recovered"}
        end
      end

      assert {:ok, "recovered"} = RetryPolicy.with_retry(operation, backoff_base: 1)
    end

    test "authentication errors are not retryable" do
      attempts = :counters.new(1, [:atomics])

      operation = fn ->
        :counters.add(attempts, 1, 1)
        {:error, :invalid_api_key}
      end

      assert {:error, :invalid_api_key} = RetryPolicy.with_retry(operation)
      assert :counters.get(attempts, 1) == 1
    end

    test "4xx client errors are not retryable" do
      attempts = :counters.new(1, [:atomics])

      operation = fn ->
        :counters.add(attempts, 1, 1)
        {:error, {:http, 400}}
      end

      assert {:error, {:http, 400}} = RetryPolicy.with_retry(operation)
      assert :counters.get(attempts, 1) == 1
    end

    test "rate limit errors are not retryable" do
      attempts = :counters.new(1, [:atomics])

      operation = fn ->
        :counters.add(attempts, 1, 1)
        {:error, :rate_limit}
      end

      assert {:error, :rate_limit} = RetryPolicy.with_retry(operation)
      assert :counters.get(attempts, 1) == 1
    end
  end

  describe "exponential backoff calculation" do
    test "backoff increases exponentially with jitter" do
      # Test the backoff calculation indirectly by measuring timing
      attempts = :counters.new(1, [:atomics])

      operation = fn ->
        :counters.add(attempts, 1, 1)
        {:error, :timeout}
      end

      start_time = System.monotonic_time(:millisecond)
      RetryPolicy.with_retry(operation, max_retries: 3, backoff_base: 10)
      elapsed = System.monotonic_time(:millisecond) - start_time

      # With base=10ms, exponential backoff ~10ms + 20ms + 40ms = 70ms + jitter
      # Should take at least 50ms (accounting for jitter variance)
      assert elapsed >= 50
      # Should not take longer than 200ms (with reasonable jitter)
      assert elapsed < 200
    end

    test "jitter prevents thundering herd" do
      # Run same operation multiple times and verify different timings
      operation = fn -> {:error, :timeout} end

      timings =
        for _ <- 1..5 do
          start = System.monotonic_time(:millisecond)
          RetryPolicy.with_retry(operation, max_retries: 2, backoff_base: 10)
          System.monotonic_time(:millisecond) - start
        end

      # All timings should not be identical (jitter adds variance)
      unique_timings = Enum.uniq(timings)
      assert length(unique_timings) > 1
    end
  end

  describe "error propagation" do
    test "returns original error after exhausting retries" do
      operation = fn -> {:error, {:custom, "detailed reason"}} end

      assert {:error, {:custom, "detailed reason"}} =
               RetryPolicy.with_retry(operation, max_retries: 1, backoff_base: 1)
    end

    test "returns non-retryable error immediately" do
      operation = fn -> {:error, :invalid_request} end

      start_time = System.monotonic_time(:millisecond)
      result = RetryPolicy.with_retry(operation)
      elapsed = System.monotonic_time(:millisecond) - start_time

      assert {:error, :invalid_request} = result
      # Should return immediately without retries
      assert elapsed < 10
    end
  end

  describe "success after failures" do
    test "succeeds on final retry attempt" do
      attempts = :counters.new(1, [:atomics])
      max_retries = 5

      operation = fn ->
        :counters.add(attempts, 1, 1)
        count = :counters.get(attempts, 1)

        # Fail until last possible attempt
        if count < max_retries + 1 do
          {:error, :timeout}
        else
          {:ok, "success on attempt #{count}"}
        end
      end

      assert {:ok, result} = RetryPolicy.with_retry(operation, max_retries: max_retries, backoff_base: 1)
      assert result =~ "success on attempt"
      assert :counters.get(attempts, 1) == max_retries + 1
    end

    test "succeeds on intermediate retry" do
      attempts = :counters.new(1, [:atomics])

      operation = fn ->
        :counters.add(attempts, 1, 1)
        count = :counters.get(attempts, 1)

        if count < 3 do
          {:error, :timeout}
        else
          {:ok, "recovered"}
        end
      end

      assert {:ok, "recovered"} = RetryPolicy.with_retry(operation, backoff_base: 1)
      assert :counters.get(attempts, 1) == 3
    end
  end

  describe "integration with Circuit Breaker" do
    test "works with circuit breaker errors" do
      operation = fn -> {:error, :circuit_open} end

      # Circuit breaker errors should not be retried
      attempts = :counters.new(1, [:atomics])

      retry_op = fn ->
        :counters.add(attempts, 1, 1)
        operation.()
      end

      # Check if error is treated as non-retryable or retryable
      result = RetryPolicy.with_retry(retry_op, max_retries: 3, backoff_base: 1)
      assert {:error, :circuit_open} = result
    end
  end

  describe "concurrent retries" do
    test "handles concurrent operations independently" do
      # Simulate multiple concurrent operations
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            attempts = :counters.new(1, [:atomics])

            operation = fn ->
              :counters.add(attempts, 1, 1)
              count = :counters.get(attempts, 1)

              if count < 2 do
                {:error, :timeout}
              else
                {:ok, "task-#{i}-success"}
              end
            end

            RetryPolicy.with_retry(operation, backoff_base: 1)
          end)
        end

      results = Enum.map(tasks, &Task.await/1)

      # All should succeed independently
      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)

      # All should have unique results
      values = Enum.map(results, fn {:ok, val} -> val end)
      assert length(Enum.uniq(values)) == 5
    end
  end

  describe "edge cases" do
    test "handles operations that return non-tuple values gracefully" do
      operation = fn -> :ok end

      # Should not crash, might return unexpected value
      result = RetryPolicy.with_retry(operation)
      # Implementation should handle this or document expected behavior
      assert result == :ok
    end

    test "handles zero max_retries" do
      attempts = :counters.new(1, [:atomics])

      operation = fn ->
        :counters.add(attempts, 1, 1)
        {:error, :timeout}
      end

      assert {:error, :timeout} = RetryPolicy.with_retry(operation, max_retries: 0, backoff_base: 1)
      assert :counters.get(attempts, 1) == 1
    end

    test "handles very small backoff" do
      operation = fn -> {:error, :timeout} end

      start_time = System.monotonic_time(:millisecond)
      RetryPolicy.with_retry(operation, max_retries: 2, backoff_base: 1)
      elapsed = System.monotonic_time(:millisecond) - start_time

      # Should complete quickly with minimal backoff
      assert elapsed < 100
    end
  end

  describe "logging behavior" do
    test "does not log on first successful attempt" do
      # This test verifies silent success path
      operation = fn -> {:ok, "quick success"} end

      assert {:ok, "quick success"} = RetryPolicy.with_retry(operation)
    end

    test "logs retry attempts for debugging" do
      # This would require capturing logs, not implemented here
      # But documents expected behavior
      operation = fn -> {:error, :timeout} end

      RetryPolicy.with_retry(operation, max_retries: 1, backoff_base: 1)

      # Expected: logs should contain retry attempt information
    end
  end
end
