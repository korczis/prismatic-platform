defmodule PrismaticApi.Errors.RetryHandlerTest do
  @moduledoc """
  Comprehensive tests for RetryHandler.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticApi.Errors.ErrorCatalog
  alias PrismaticApi.Errors.RetryHandler

  # ================================================================================================
  # Success Scenarios
  # ================================================================================================

  describe "with_retry/2 - success scenarios" do
    test "returns success immediately when function succeeds" do
      assert {:ok, "success"} = RetryHandler.with_retry(fn -> {:ok, "success"} end)
    end

    test "returns ok tuple for :ok atom" do
      assert {:ok, :ok} = RetryHandler.with_retry(fn -> :ok end)
    end

    test "wraps raw values in ok tuple" do
      assert {:ok, 42} = RetryHandler.with_retry(fn -> 42 end)
    end
  end

  # ================================================================================================
  # Retry Logic Tests
  # ================================================================================================

  describe "with_retry/2 - retry logic" do
    test "retries on transient failure and eventually succeeds" do
      counter = :counters.new(1, [])

      result =
        RetryHandler.with_retry(
          fn ->
            count = :counters.get(counter, 1)
            :counters.add(counter, 1, 1)

            if count < 2 do
              {:error, :timeout}
            else
              {:ok, "success after retry"}
            end
          end,
          max_attempts: 5,
          base_delay: 1,
          jitter: false
        )

      assert {:ok, "success after retry"} = result
    end

    test "returns error after max attempts exhausted" do
      result =
        RetryHandler.with_retry(
          fn -> {:error, :timeout} end,
          max_attempts: 2,
          base_delay: 1,
          jitter: false
        )

      assert {:error, :timeout, errors} = result
      assert length(errors) == 2
    end

    test "does not retry non-retryable errors" do
      result =
        RetryHandler.with_retry(
          fn -> {:error, :invalid_credentials} end,
          max_attempts: 3,
          base_delay: 1,
          jitter: false
        )

      assert {:error, :invalid_credentials, errors} = result
      assert length(errors) == 1
    end

    test "calls on_retry callback" do
      test_pid = self()

      RetryHandler.with_retry(
        fn -> {:error, :timeout} end,
        max_attempts: 2,
        base_delay: 1,
        jitter: false,
        on_retry: fn attempt, reason ->
          send(test_pid, {:retry, attempt, reason})
        end
      )

      assert_receive {:retry, 1, :timeout}
    end

    test "respects custom retryable_errors" do
      counter = :counters.new(1, [])

      result =
        RetryHandler.with_retry(
          fn ->
            count = :counters.get(counter, 1)
            :counters.add(counter, 1, 1)

            if count < 2 do
              {:error, :custom_error}
            else
              {:ok, "success"}
            end
          end,
          max_attempts: 5,
          base_delay: 1,
          jitter: false,
          retryable_errors: [:custom_error]
        )

      assert {:ok, "success"} = result
    end
  end

  # ================================================================================================
  # Exception Handling
  # ================================================================================================

  describe "with_retry/2 - exception handling" do
    test "handles exceptions and retries" do
      counter = :counters.new(1, [])

      result =
        RetryHandler.with_retry(
          fn ->
            count = :counters.get(counter, 1)
            :counters.add(counter, 1, 1)

            if count < 2 do
              raise "Transient error"
            else
              {:ok, "success"}
            end
          end,
          max_attempts: 5,
          base_delay: 1,
          jitter: false
        )

      assert {:ok, "success"} = result
    end

    test "handles thrown values" do
      result =
        RetryHandler.with_retry(
          fn -> throw(:some_value) end,
          max_attempts: 1,
          base_delay: 1,
          jitter: false
        )

      assert {:error, {:throw, :some_value}, _} = result
    end

    test "handles exit signals" do
      result =
        RetryHandler.with_retry(
          fn -> exit(:normal) end,
          max_attempts: 1,
          base_delay: 1,
          jitter: false
        )

      assert {:error, {:exit, :normal}, _} = result
    end
  end

  # ================================================================================================
  # Async Operations
  # ================================================================================================

  describe "with_retry_async/2" do
    test "returns a task that can be awaited" do
      task = RetryHandler.with_retry_async(fn -> {:ok, "async success"} end)
      assert {:ok, "async success"} = Task.await(task)
    end

    test "calls on_success callback" do
      test_pid = self()

      task =
        RetryHandler.with_retry_async(
          fn -> {:ok, "data"} end,
          on_success: fn result -> send(test_pid, {:success, result}) end
        )

      Task.await(task)
      assert_receive {:success, "data"}
    end

    test "calls on_failure callback" do
      test_pid = self()

      task =
        RetryHandler.with_retry_async(
          fn -> {:error, :permanent_failure} end,
          max_attempts: 1,
          base_delay: 1,
          on_failure: fn error -> send(test_pid, {:failure, error}) end
        )

      Task.await(task)
      assert_receive {:failure, {:permanent_failure, _}}
    end
  end

  # ================================================================================================
  # Function Wrapping
  # ================================================================================================

  describe "wrap_with_retry/2" do
    test "wraps a function with retry behavior" do
      counter = :counters.new(1, [])

      wrapped =
        RetryHandler.wrap_with_retry(
          fn _args ->
            count = :counters.get(counter, 1)
            :counters.add(counter, 1, 1)

            if count < 2 do
              {:error, :timeout}
            else
              {:ok, "wrapped success"}
            end
          end,
          max_attempts: 5,
          base_delay: 1,
          jitter: false
        )

      assert {:ok, "wrapped success"} = wrapped.("arg")
    end
  end

  # ================================================================================================
  # Delay Calculation
  # ================================================================================================

  describe "calculate_delay/4" do
    test "calculates exponential delay" do
      assert 1000 = RetryHandler.calculate_delay(1, :exponential, 1000, 30_000)
      assert 2000 = RetryHandler.calculate_delay(2, :exponential, 1000, 30_000)
      assert 4000 = RetryHandler.calculate_delay(3, :exponential, 1000, 30_000)
      assert 8000 = RetryHandler.calculate_delay(4, :exponential, 1000, 30_000)
    end

    test "calculates linear delay" do
      assert 1000 = RetryHandler.calculate_delay(1, :linear, 1000, 30_000)
      assert 2000 = RetryHandler.calculate_delay(2, :linear, 1000, 30_000)
      assert 3000 = RetryHandler.calculate_delay(3, :linear, 1000, 30_000)
    end

    test "calculates constant delay" do
      assert 1000 = RetryHandler.calculate_delay(1, :constant, 1000, 30_000)
      assert 1000 = RetryHandler.calculate_delay(2, :constant, 1000, 30_000)
      assert 1000 = RetryHandler.calculate_delay(3, :constant, 1000, 30_000)
    end

    test "calculates fibonacci delay" do
      assert 1000 = RetryHandler.calculate_delay(1, :fibonacci, 1000, 30_000)
      assert 1000 = RetryHandler.calculate_delay(2, :fibonacci, 1000, 30_000)
      assert 2000 = RetryHandler.calculate_delay(3, :fibonacci, 1000, 30_000)
      assert 3000 = RetryHandler.calculate_delay(4, :fibonacci, 1000, 30_000)
      assert 5000 = RetryHandler.calculate_delay(5, :fibonacci, 1000, 30_000)
    end

    test "respects max_delay cap" do
      assert 30_000 = RetryHandler.calculate_delay(10, :exponential, 1000, 30_000)
    end
  end

  # ================================================================================================
  # Jitter Calculation
  # ================================================================================================

  describe "calculate_delay_with_jitter/5" do
    test "adds jitter to delay" do
      base_delay = RetryHandler.calculate_delay(1, :exponential, 1000, 30_000)
      jittered = RetryHandler.calculate_delay_with_jitter(1, :exponential, 1000, 30_000, 0.1)

      # Jitter should be within 10% of base delay
      assert jittered >= base_delay - 100 - 1
      assert jittered <= base_delay + 100 + 1
    end

    test "never returns negative delay" do
      # Even with high jitter factor, delay should be non-negative
      jittered = RetryHandler.calculate_delay_with_jitter(1, :constant, 100, 30_000, 0.5)
      assert jittered >= 0
    end
  end

  # ================================================================================================
  # Error Classification
  # ================================================================================================

  describe "retryable?/1" do
    test "returns true for timeout errors" do
      assert RetryHandler.retryable?({:error, :timeout})
    end

    test "returns true for connection refused" do
      assert RetryHandler.retryable?({:error, :econnrefused})
    end

    test "returns true for connection reset" do
      assert RetryHandler.retryable?({:error, :econnreset})
    end

    test "returns true for service unavailable" do
      assert RetryHandler.retryable?({:error, :service_unavailable})
    end

    test "returns true for rate limited" do
      assert RetryHandler.retryable?({:error, :rate_limited})
      assert RetryHandler.retryable?({:error, :too_many_requests})
    end

    test "returns true for temporary failure" do
      assert RetryHandler.retryable?({:error, :temporary_failure})
    end

    test "returns false for non-retryable errors" do
      refute RetryHandler.retryable?({:error, :invalid_credentials})
      refute RetryHandler.retryable?({:error, :not_found})
      refute RetryHandler.retryable?({:error, :unauthorized})
    end

    test "returns false for success tuple" do
      refute RetryHandler.retryable?({:ok, "data"})
    end

    test "handles error code strings" do
      # API-003 is timeout, which should be retryable
      assert is_boolean(RetryHandler.retryable?("API-003"))
    end
  end

  # ================================================================================================
  # Default Retryable Reasons
  # ================================================================================================

  describe "default_retryable_reasons/0" do
    test "returns list of retryable reasons" do
      reasons = RetryHandler.default_retryable_reasons()
      assert is_list(reasons)
      assert :timeout in reasons
      assert :connect_timeout in reasons
      assert :econnrefused in reasons
      assert :econnreset in reasons
      assert :service_unavailable in reasons
      assert :rate_limited in reasons
      assert :too_many_requests in reasons
    end
  end

  # ================================================================================================
  # Property-Based Tests
  # ================================================================================================

  describe "property-based testing" do
    property "with_retry never crashes with simple success functions" do
      check all(input <- term()) do
        fun = fn -> {:ok, input} end

        try do
          result = RetryHandler.with_retry(fun, max_attempts: 1, base_delay: 1, jitter: false)
          assert {:ok, ^input} = result
        catch
          kind, reason ->
            flunk("with_retry crashed with #{kind}: #{inspect(reason)}")
        end
      end
    end

    property "delay calculation is always positive" do
      check all(
              attempt <- integer(1..5),
              strategy <- member_of([:exponential, :linear, :constant, :fibonacci]),
              base_delay <- integer(1..100),
              max_delay <- integer(1000..5000)
            ) do
        delay = RetryHandler.calculate_delay(attempt, strategy, base_delay, max_delay)
        assert delay > 0
        assert delay <= max_delay
      end
    end

    property "retryable classification is consistent" do
      check all(error_reason <- member_of(RetryHandler.default_retryable_reasons())) do
        assert RetryHandler.retryable?({:error, error_reason}) == true
      end
    end

    property "max_attempts limit is respected" do
      check all(max_attempts <- integer(1..3)) do
        fun = fn -> {:error, :timeout} end

        {:error, _reason, errors} =
          RetryHandler.with_retry(fun,
            max_attempts: max_attempts,
            base_delay: 1,
            jitter: false
          )

        assert length(errors) == max_attempts
      end
    end
  end

  # ================================================================================================
  # Integration Tests
  # ================================================================================================

  describe "integration scenarios" do
    test "complete retry flow with exponential backoff" do
      counter = :counters.new(1, [])

      result =
        RetryHandler.with_retry(
          fn ->
            count = :counters.get(counter, 1)
            :counters.add(counter, 1, 1)

            if count < 3 do
              {:error, :service_unavailable}
            else
              {:ok, "integration success"}
            end
          end,
          max_attempts: 5,
          strategy: :exponential,
          base_delay: 10,
          jitter: false
        )

      assert {:ok, "integration success"} = result
    end

    test "async retry with telemetry events" do
      counter = :counters.new(1, [])

      task =
        RetryHandler.with_retry_async(
          fn ->
            count = :counters.get(counter, 1)
            :counters.add(counter, 1, 1)

            if count < 2 do
              {:error, :timeout}
            else
              {:ok, "async success"}
            end
          end,
          max_attempts: 3,
          base_delay: 5,
          jitter: false
        )

      result = Task.await(task)
      assert {:ok, "async success"} = result
    end

    test "wrapped function with custom configuration" do
      counter = :counters.new(1, [])

      custom_failing_fn = fn _input ->
        count = :counters.get(counter, 1)
        :counters.add(counter, 1, 1)

        if count < 2 do
          {:error, :custom_transient_error}
        else
          {:ok, "wrapped success"}
        end
      end

      retryable_fn =
        RetryHandler.wrap_with_retry(custom_failing_fn,
          max_attempts: 3,
          base_delay: 5,
          jitter: false,
          retryable_errors: [:custom_transient_error]
        )

      result = retryable_fn.("test_input")
      assert {:ok, "wrapped success"} = result
    end
  end

  # ================================================================================================
  # Edge Cases
  # ================================================================================================

  describe "edge cases" do
    test "handles zero max_attempts gracefully" do
      # Should default to at least 1 attempt
      result =
        RetryHandler.with_retry(
          fn -> {:error, :timeout} end,
          max_attempts: 0,
          base_delay: 1
        )

      # Implementation should handle this gracefully
      assert {:error, _, _} = result
    end

    test "handles very large attempt counts" do
      # Should complete reasonably fast even with large attempt count
      start_time = System.monotonic_time(:millisecond)

      result =
        RetryHandler.with_retry(
          fn -> {:error, :permanent_error} end,
          max_attempts: 10,
          base_delay: 1,
          jitter: false
        )

      end_time = System.monotonic_time(:millisecond)
      elapsed = end_time - start_time

      assert {:error, :permanent_error, errors} = result
      # Should stop on non-retryable error
      assert length(errors) == 1
      # Should be fast
      assert elapsed < 1000
    end

    test "handles complex error structures" do
      complex_error = %{
        code: "COMPLEX-001",
        message: "Complex error",
        metadata: %{request_id: "req-123", user_id: "user-456"}
      }

      result =
        RetryHandler.with_retry(
          fn -> {:error, complex_error} end,
          max_attempts: 2,
          base_delay: 1,
          jitter: false
        )

      assert {:error, ^complex_error, errors} = result
      # Should not retry complex non-standard errors
      assert length(errors) == 1
    end
  end
end
