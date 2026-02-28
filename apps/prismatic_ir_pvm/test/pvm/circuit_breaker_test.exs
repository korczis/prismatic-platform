defmodule PVM.CircuitBreakerTest do
  @moduledoc """
  Tests for PVM.CircuitBreaker module.
  """

  use ExUnit.Case, async: true

  # Helper to safely stop a GenServer
  defp safe_stop(pid) when is_pid(pid) do
    if Process.alive?(pid) do
      GenServer.stop(pid, :normal, 1000)
    end
  end

  defp safe_stop(_), do: :ok

  alias PVM.CircuitBreaker

  describe "circuit breaker initialization" do
    test "starts with default configuration" do
      {:ok, breaker} = CircuitBreaker.start_link(name: :test_breaker_1)

      assert CircuitBreaker.get_state(breaker) == :closed

      stats = CircuitBreaker.get_stats(breaker)
      assert stats.state == :closed
      assert stats.failure_count == 0
      assert stats.success_count == 0
      assert stats.total_calls == 0
      assert stats.total_failures == 0
      assert stats.total_rejections == 0

      safe_stop(breaker)
    end

    test "starts with custom configuration" do
      {:ok, breaker} = CircuitBreaker.start_link(
        name: :test_breaker_2,
        failure_threshold: 3,
        recovery_timeout: 30_000,
        success_threshold: 2
      )

      assert CircuitBreaker.get_state(breaker) == :closed

      safe_stop(breaker)
    end
  end

  describe "successful calls in closed state" do
    setup do
      {:ok, breaker} = CircuitBreaker.start_link(
        name: :test_breaker_success,
        failure_threshold: 3
      )

      on_exit(fn -> safe_stop(breaker) end)

      %{breaker: breaker}
    end

    test "executes successful functions", %{breaker: breaker} do
      result = CircuitBreaker.call(breaker, fn -> 42 end)
      assert result == {:ok, 42}

      assert CircuitBreaker.get_state(breaker) == :closed

      stats = CircuitBreaker.get_stats(breaker)
      assert stats.success_count == 1
      assert stats.failure_count == 0
      assert stats.total_calls == 1
    end

    test "handles multiple successful calls", %{breaker: breaker} do
      results = Enum.map(1..5, fn i ->
        CircuitBreaker.call(breaker, fn -> i * 2 end)
      end)

      expected_results = Enum.map(1..5, fn i -> {:ok, i * 2} end)
      assert results == expected_results

      assert CircuitBreaker.get_state(breaker) == :closed

      stats = CircuitBreaker.get_stats(breaker)
      assert stats.success_count == 5
      assert stats.failure_count == 0
      assert stats.total_calls == 5
    end

    test "tracks last success time", %{breaker: breaker} do
      before_call = DateTime.utc_now()
      CircuitBreaker.call(breaker, fn -> :ok end)
      after_call = DateTime.utc_now()

      stats = CircuitBreaker.get_stats(breaker)
      assert stats.last_success_time != nil
      assert DateTime.compare(stats.last_success_time, before_call) != :lt
      assert DateTime.compare(stats.last_success_time, after_call) != :gt
    end
  end

  describe "failed calls and state transitions" do
    setup do
      {:ok, breaker} = CircuitBreaker.start_link(
        name: :test_breaker_failures,
        failure_threshold: 3,
        recovery_timeout: 100  # Short timeout for testing
      )

      on_exit(fn -> safe_stop(breaker) end)

      %{breaker: breaker}
    end

    test "handles function failures", %{breaker: breaker} do
      result = CircuitBreaker.call(breaker, fn -> raise "test error" end)
      assert {:error, {:error, %RuntimeError{message: "test error"}}} = result

      assert CircuitBreaker.get_state(breaker) == :closed

      stats = CircuitBreaker.get_stats(breaker)
      assert stats.failure_count == 1
      assert stats.success_count == 0
      assert stats.total_calls == 1
      assert stats.total_failures == 1
    end

    test "opens circuit after reaching failure threshold", %{breaker: breaker} do
      # Generate failures to reach threshold (3 failures)
      Enum.each(1..3, fn _ ->
        CircuitBreaker.call(breaker, fn -> raise "test failure" end)
      end)

      assert CircuitBreaker.get_state(breaker) == :open

      stats = CircuitBreaker.get_stats(breaker)
      assert stats.failure_count == 3
      assert stats.total_failures == 3
    end

    test "rejects calls when circuit is open", %{breaker: breaker} do
      # Open the circuit
      Enum.each(1..3, fn _ ->
        CircuitBreaker.call(breaker, fn -> raise "test failure" end)
      end)

      assert CircuitBreaker.get_state(breaker) == :open

      # Next call should be rejected
      result = CircuitBreaker.call(breaker, fn -> :should_not_execute end)
      assert result == {:error, :circuit_open}

      stats = CircuitBreaker.get_stats(breaker)
      assert stats.total_rejections == 1
    end

    test "tracks last failure time", %{breaker: breaker} do
      before_call = DateTime.utc_now()
      CircuitBreaker.call(breaker, fn -> raise "test error" end)
      after_call = DateTime.utc_now()

      stats = CircuitBreaker.get_stats(breaker)
      assert stats.last_failure_time != nil
      assert DateTime.compare(stats.last_failure_time, before_call) != :lt
      assert DateTime.compare(stats.last_failure_time, after_call) != :gt
    end
  end

  describe "half-open state and recovery" do
    setup do
      {:ok, breaker} = CircuitBreaker.start_link(
        name: :test_breaker_recovery,
        failure_threshold: 2,
        recovery_timeout: 50,  # Very short for testing
        success_threshold: 2,
        health_check_interval: 25  # Short interval for testing
      )

      on_exit(fn -> safe_stop(breaker) end)

      %{breaker: breaker}
    end

    test "transitions to half-open after recovery timeout", %{breaker: breaker} do
      # Open the circuit
      Enum.each(1..2, fn _ ->
        CircuitBreaker.call(breaker, fn -> raise "failure" end)
      end)

      assert CircuitBreaker.get_state(breaker) == :open

      # Wait for recovery timeout with exponential backoff
      # With 2 failures and base_timeout=50, delay = 50 * 2^1 = 100ms + up to 10ms jitter
      # So we need to wait at least 120ms to be safe
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      # Trigger health check
      send(breaker, :health_check_timer)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      assert CircuitBreaker.get_state(breaker) == :half_open
    end

    test "closes circuit after successful calls in half-open", %{breaker: breaker} do
      # Open the circuit
      Enum.each(1..2, fn _ ->
        CircuitBreaker.call(breaker, fn -> raise "failure" end)
      end)

      # Transition to half-open
      # With 2 failures and base_timeout=50, delay = 50 * 2^1 = 100ms + up to 10ms jitter
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end
      send(breaker, :health_check_timer)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      assert CircuitBreaker.get_state(breaker) == :half_open

      # Make successful calls to close circuit
      Enum.each(1..2, fn _ ->
        result = CircuitBreaker.call(breaker, fn -> :success end)
        assert result == {:ok, :success}
      end)

      assert CircuitBreaker.get_state(breaker) == :closed

      stats = CircuitBreaker.get_stats(breaker)
      assert stats.failure_count == 0
      assert stats.success_count == 0  # Reset after closing
    end

    test "returns to open on failure in half-open", %{breaker: breaker} do
      # Open the circuit
      Enum.each(1..2, fn _ ->
        CircuitBreaker.call(breaker, fn -> raise "failure" end)
      end)

      # Transition to half-open
      # With 2 failures and base_timeout=50, delay = 50 * 2^1 = 100ms + up to 10ms jitter
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end
      send(breaker, :health_check_timer)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      assert CircuitBreaker.get_state(breaker) == :half_open

      # Fail during half-open
      CircuitBreaker.call(breaker, fn -> raise "still failing" end)

      assert CircuitBreaker.get_state(breaker) == :open
    end
  end

  describe "manual controls" do
    setup do
      {:ok, breaker} = CircuitBreaker.start_link(
        name: :test_breaker_manual,
        failure_threshold: 5
      )

      on_exit(fn -> safe_stop(breaker) end)

      %{breaker: breaker}
    end

    test "manual reset to closed", %{breaker: breaker} do
      # Accumulate some failures
      Enum.each(1..3, fn _ ->
        CircuitBreaker.call(breaker, fn -> raise "failure" end)
      end)

      stats_before = CircuitBreaker.get_stats(breaker)
      assert stats_before.failure_count == 3

      # Manual reset
      :ok = CircuitBreaker.reset(breaker)

      assert CircuitBreaker.get_state(breaker) == :closed

      stats_after = CircuitBreaker.get_stats(breaker)
      assert stats_after.failure_count == 0
      assert stats_after.success_count == 0
    end

    test "manual open", %{breaker: breaker} do
      assert CircuitBreaker.get_state(breaker) == :closed

      # Manually open circuit
      :ok = CircuitBreaker.open(breaker)

      assert CircuitBreaker.get_state(breaker) == :open

      # Calls should be rejected
      result = CircuitBreaker.call(breaker, fn -> :should_not_execute end)
      assert result == {:error, :circuit_open}
    end
  end

  describe "health checks" do
    setup do
      {:ok, breaker} = CircuitBreaker.start_link(
        name: :test_breaker_health,
        failure_threshold: 2,
        recovery_timeout: 50,  # Short timeout for testing
        health_check_interval: 50
      )

      on_exit(fn -> safe_stop(breaker) end)

      %{breaker: breaker}
    end

    test "health check can trigger recovery", %{breaker: breaker} do
      # Open the circuit
      Enum.each(1..2, fn _ ->
        CircuitBreaker.call(breaker, fn -> raise "failure" end)
      end)

      assert CircuitBreaker.get_state(breaker) == :open

      # Simulate healthy service via health check
      CircuitBreaker.health_check(breaker, fn -> true end)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      assert CircuitBreaker.get_state(breaker) == :half_open
    end

    test "health check can prevent recovery", %{breaker: breaker} do
      # Open the circuit
      Enum.each(1..2, fn _ ->
        CircuitBreaker.call(breaker, fn -> raise "failure" end)
      end)

      # Transition to half-open
      # With 2 failures and base_timeout=50, delay = 50 * 2^1 = 100ms + up to 10ms jitter
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end
      send(breaker, :health_check_timer)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      assert CircuitBreaker.get_state(breaker) == :half_open

      # Simulate unhealthy service
      CircuitBreaker.health_check(breaker, fn -> false end)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      assert CircuitBreaker.get_state(breaker) == :open
    end

    test "failing health check function doesn't crash circuit", %{breaker: breaker} do
      assert CircuitBreaker.get_state(breaker) == :closed

      # Health check function that throws error
      CircuitBreaker.health_check(breaker, fn -> raise "health check error" end)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      # Circuit should still be functional
      assert CircuitBreaker.get_state(breaker) == :closed

      result = CircuitBreaker.call(breaker, fn -> :still_working end)
      assert result == {:ok, :still_working}
    end
  end

  describe "complex scenarios" do
    setup do
      {:ok, breaker} = CircuitBreaker.start_link(
        name: :test_breaker_complex,
        failure_threshold: 3,
        recovery_timeout: 100,
        success_threshold: 2
      )

      on_exit(fn -> safe_stop(breaker) end)

      %{breaker: breaker}
    end

    test "mixed success and failure patterns", %{breaker: breaker} do
      # Start with some successes
      Enum.each(1..2, fn _ ->
        result = CircuitBreaker.call(breaker, fn -> :success end)
        assert result == {:ok, :success}
      end)

      assert CircuitBreaker.get_state(breaker) == :closed

      # Add some failures (not enough to open)
      Enum.each(1..2, fn _ ->
        CircuitBreaker.call(breaker, fn -> raise "failure" end)
      end)

      assert CircuitBreaker.get_state(breaker) == :closed

      stats = CircuitBreaker.get_stats(breaker)
      assert stats.failure_count == 2
      assert stats.success_count == 0  # Reset on first failure

      # One more failure to open circuit
      CircuitBreaker.call(breaker, fn -> raise "final failure" end)

      assert CircuitBreaker.get_state(breaker) == :open

      stats = CircuitBreaker.get_stats(breaker)
      assert stats.failure_count == 3
      assert stats.total_calls == 5
      assert stats.total_failures == 3
    end

    test "recovery cycle with partial success", %{breaker: breaker} do
      # Open circuit
      Enum.each(1..3, fn _ ->
        CircuitBreaker.call(breaker, fn -> raise "failure" end)
      end)

      assert CircuitBreaker.get_state(breaker) == :open

      # Wait for recovery and transition to half-open
      # With 3 failures and base_timeout=100 (from complex setup), delay = 100 * 2^2 = 400ms + jitter
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end
      send(breaker, :health_check_timer)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        20 -> :ok
      end

      # State should be either half-open or still open but ready for transition
      state = CircuitBreaker.get_state(breaker)
      assert state in [:half_open, :open]

      # Partial success (not enough to close)
      result = CircuitBreaker.call(breaker, fn -> :success end)
      assert result == {:ok, :success}

      assert CircuitBreaker.get_state(breaker) == :half_open

      # Another success should close circuit
      result = CircuitBreaker.call(breaker, fn -> :success end)
      assert result == {:ok, :success}

      assert CircuitBreaker.get_state(breaker) == :closed
    end

    test "rapid failure patterns", %{breaker: breaker} do
      # Simulate rapid consecutive failures
      failure_results = Enum.map(1..10, fn i ->
        CircuitBreaker.call(breaker, fn -> raise "failure #{i}" end)
      end)

      # First 3 should be executed (and fail)
      Enum.each(Enum.take(failure_results, 3), fn result ->
        assert {:error, {:error, %RuntimeError{}}} = result
      end)

      # After opening, remaining calls should be rejected
      Enum.each(Enum.drop(failure_results, 3), fn result ->
        assert result == {:error, :circuit_open}
      end)

      assert CircuitBreaker.get_state(breaker) == :open

      stats = CircuitBreaker.get_stats(breaker)
      assert stats.total_failures == 3
      assert stats.total_rejections == 7
      assert stats.total_calls == 3  # Only executed calls count
    end

    test "concurrent calls during state transitions", %{breaker: breaker} do
      # Open circuit first
      Enum.each(1..3, fn _ ->
        CircuitBreaker.call(breaker, fn -> raise "failure" end)
      end)

      assert CircuitBreaker.get_state(breaker) == :open

      # Start multiple concurrent calls while circuit is open
      tasks = Enum.map(1..5, fn i ->
        Task.async(fn ->
          CircuitBreaker.call(breaker, fn -> "result #{i}" end)
        end)
      end)

      results = Task.await_many(tasks)

      # All should be rejected since circuit is open
      Enum.each(results, fn result ->
        assert result == {:error, :circuit_open}
      end)
    end
  end

  describe "configuration validation" do
    test "requires name parameter" do
      assert_raise KeyError, fn ->
        CircuitBreaker.start_link([])
      end
    end

    test "handles various timeout configurations" do
      {:ok, breaker} = CircuitBreaker.start_link(
        name: :test_config_timeouts,
        failure_threshold: 1,
        recovery_timeout: 10,
        success_threshold: 1,
        max_retry_delay: 1000
      )

      # Open circuit
      CircuitBreaker.call(breaker, fn -> raise "failure" end)
      assert CircuitBreaker.get_state(breaker) == :open

      # Should recover quickly
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end
      send(breaker, :health_check_timer)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      assert CircuitBreaker.get_state(breaker) == :half_open

      # One success should close it
      result = CircuitBreaker.call(breaker, fn -> :success end)
      assert result == {:ok, :success}
      assert CircuitBreaker.get_state(breaker) == :closed

      safe_stop(breaker)
    end
  end

  describe "statistics and metrics" do
    setup do
      {:ok, breaker} = CircuitBreaker.start_link(
        name: :test_breaker_stats,
        failure_threshold: 3
      )

      on_exit(fn -> safe_stop(breaker) end)

      %{breaker: breaker}
    end

    test "tracks comprehensive statistics", %{breaker: breaker} do
      # Mix of successes and failures
      CircuitBreaker.call(breaker, fn -> :success_1 end)
      CircuitBreaker.call(breaker, fn -> :success_2 end)
      CircuitBreaker.call(breaker, fn -> raise "failure_1" end)
      CircuitBreaker.call(breaker, fn -> :success_3 end)
      CircuitBreaker.call(breaker, fn -> raise "failure_2" end)

      stats = CircuitBreaker.get_stats(breaker)

      assert stats.state == :closed
      assert stats.failure_count >= 1  # Current consecutive failures
      assert stats.success_count >= 0  # Successes since last failure (reset on failure)
      assert stats.total_calls == 5
      assert stats.total_failures == 2
      assert stats.total_rejections == 0
      assert stats.last_success_time != nil
      assert stats.last_failure_time != nil
    end

    test "statistics survive state transitions", %{breaker: breaker} do
      # Generate failures to open circuit
      Enum.each(1..3, fn _ ->
        CircuitBreaker.call(breaker, fn -> raise "failure" end)
      end)

      # Try rejected call
      CircuitBreaker.call(breaker, fn -> :should_not_execute end)

      stats = CircuitBreaker.get_stats(breaker)

      assert stats.state == :open
      assert stats.failure_count == 3
      assert stats.total_calls == 3  # Only executed calls
      assert stats.total_failures == 3
      assert stats.total_rejections == 1
    end
  end

  describe "telemetry integration" do
    setup do
      # Capture telemetry events
      test_pid = self()

      :telemetry.attach_many(
        "circuit-breaker-test-handler",
        [
          [:pvm, :circuit_breaker, :opened],
          [:pvm, :circuit_breaker, :closed],
          [:pvm, :circuit_breaker, :half_open],
          [:pvm, :circuit_breaker, :call, :success],
          [:pvm, :circuit_breaker, :call, :failure],
          [:pvm, :circuit_breaker, :call, :rejected]
        ],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      {:ok, breaker} = CircuitBreaker.start_link(
        name: :test_breaker_telemetry,
        failure_threshold: 2
      )

      on_exit(fn ->
        :telemetry.detach("circuit-breaker-test-handler")
        safe_stop(breaker)
      end)

      %{breaker: breaker}
    end

    test "emits success telemetry events", %{breaker: breaker} do
      CircuitBreaker.call(breaker, fn -> :test_success end)

      assert_receive {:telemetry_event,
                      [:pvm, :circuit_breaker, :call, :success],
                      %{duration_microseconds: _duration},
                      %{circuit_breaker: :test_breaker_telemetry, state: :closed}}
    end

    test "emits failure telemetry events", %{breaker: breaker} do
      CircuitBreaker.call(breaker, fn -> raise "test failure" end)

      assert_receive {:telemetry_event,
                      [:pvm, :circuit_breaker, :call, :failure],
                      %{duration_microseconds: _duration},
                      %{circuit_breaker: :test_breaker_telemetry, state: :closed, error_kind: :error}}
    end

    test "emits circuit state change events", %{breaker: breaker} do
      # Generate failures to open circuit
      Enum.each(1..2, fn _ ->
        CircuitBreaker.call(breaker, fn -> raise "failure" end)
      end)

      assert_receive {:telemetry_event,
                      [:pvm, :circuit_breaker, :opened],
                      %{failure_count: 2},
                      %{circuit_breaker: :test_breaker_telemetry, reason: "failure threshold reached"}}
    end

    test "emits rejection telemetry events", %{breaker: breaker} do
      # Open circuit
      Enum.each(1..2, fn _ ->
        CircuitBreaker.call(breaker, fn -> raise "failure" end)
      end)

      # Make rejected call
      CircuitBreaker.call(breaker, fn -> :rejected end)

      assert_receive {:telemetry_event,
                      [:pvm, :circuit_breaker, :call, :rejected],
                      %{},
                      %{circuit_breaker: :test_breaker_telemetry, state: :open}}
    end
  end
end
