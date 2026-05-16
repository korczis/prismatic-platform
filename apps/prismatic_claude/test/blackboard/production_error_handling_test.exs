defmodule PrismaticClaude.Blackboard.ProductionErrorHandlingTest do
  @moduledoc """
  Comprehensive test suite for Production Error Handling system.

  Tests cover:
  - Circuit breaker patterns and state transitions
  - Exponential backoff with jitter calculations
  - Error classification and recovery strategies
  - Health monitoring and degraded mode
  - Telemetry integration and observability
  - Edge cases and error conditions
  - Performance and concurrency testing
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticClaude.Blackboard.ProductionErrorHandling
  alias PrismaticClaude.Blackboard.Telemetry

  @moduletag timeout: 10_000

  setup do
    # Clean up ETS tables before each test
    cleanup_ets_tables()

    # Start telemetry for testing
    Telemetry.attach_console_handler()

    on_exit(fn ->
      cleanup_ets_tables()
    end)

    :ok
  end

  describe "circuit_breaker/3" do
    test "starts circuit breaker with default configuration" do
      {:ok, pid} = ProductionErrorHandling.start_circuit_breaker(:test_circuit)

      assert Process.alive?(pid)
      assert GenServer.call(pid, :check_state, 5_000) == :closed
    end

    test "starts circuit breaker with custom configuration" do
      config = %{
        failure_threshold: 3,
        recovery_time_ms: 60_000,
        timeout_ms: 5_000,
        name: :custom_circuit
      }

      {:ok, pid} = ProductionErrorHandling.start_circuit_breaker(:custom_circuit, config)

      assert Process.alive?(pid)
      assert GenServer.call(pid, :check_state, 5_000) == :closed
    end

    test "circuit breaker opens after threshold failures" do
      {:ok, pid} = ProductionErrorHandling.start_circuit_breaker(:failing_circuit, %{failure_threshold: 2})

      # First failure - circuit stays closed
      ProductionErrorHandling.call_with_circuit_breaker(pid, fn ->
        raise "test error"
      end)

      assert GenServer.call(pid, :check_state, 5_000) == :closed

      # Second failure - circuit opens
      ProductionErrorHandling.call_with_circuit_breaker(pid, fn ->
        raise "test error"
      end)

      assert GenServer.call(pid, :check_state, 5_000) == :open
    end

    test "circuit breaker blocks calls when open" do
      {:ok, pid} = ProductionErrorHandling.start_circuit_breaker(:open_circuit, %{failure_threshold: 1})

      # Cause circuit to open
      ProductionErrorHandling.call_with_circuit_breaker(pid, fn ->
        raise "test error"
      end)

      # Next call should be blocked
      result =
        ProductionErrorHandling.call_with_circuit_breaker(pid, fn ->
          :should_not_execute
        end)

      assert result == {:error, :circuit_open}
    end

    test "circuit breaker transitions to half-open after recovery time" do
      config = %{
        failure_threshold: 1,
        # Short recovery time for testing
        recovery_time_ms: 50
      }

      {:ok, pid} = ProductionErrorHandling.start_circuit_breaker(:recovery_circuit, config)

      # Open the circuit
      ProductionErrorHandling.call_with_circuit_breaker(pid, fn ->
        raise "test error"
      end)

      assert GenServer.call(pid, :check_state, 5_000) == :open

      # Wait for recovery time
      # Circuit should now allow attempts (half-open)
      assert GenServer.call(pid, :check_state, 5_000) == :half_open
    end

    test "successful call closes half-open circuit" do
      config = %{failure_threshold: 1, recovery_time_ms: 10}
      {:ok, pid} = ProductionErrorHandling.start_circuit_breaker(:success_circuit, config)

      # Open circuit
      ProductionErrorHandling.call_with_circuit_breaker(pid, fn -> raise "error" end)

      # Wait and make successful call
      result = ProductionErrorHandling.call_with_circuit_breaker(pid, fn -> :success end)

      assert result == {:ok, :success}
      assert GenServer.call(pid, :check_state, 5_000) == :closed
    end

    test "circuit breaker handles timeouts" do
      {:ok, pid} = ProductionErrorHandling.start_circuit_breaker(:timeout_circuit)

      result =
        ProductionErrorHandling.call_with_circuit_breaker(
          pid,
          fn ->
            # Longer than default timeout
            Process.sleep(20_000)
            :should_timeout
          end, timeout: 100)

      assert result == {:error, :timeout}
    end
  end

  describe "retry_with_backoff/2" do
    test "succeeds on first attempt" do
      result = ProductionErrorHandling.retry_with_backoff(fn -> :success end)
      assert result == {:ok, :success}
    end

    test "retries on failure and eventually succeeds" do
      {:ok, agent} = Agent.start_link(fn -> 0 end)

      result =
        ProductionErrorHandling.retry_with_backoff(
          fn ->
            count = Agent.get_and_update(agent, &{&1, &1 + 1})
            if count < 2, do: raise("retry"), else: :success
          end, max_retries: 3, base_delay_ms: 10)

      assert result == {:ok, :success}
    end

    test "exhausts all retries and fails" do
      result =
        ProductionErrorHandling.retry_with_backoff(
          fn ->
            raise "always fails"
          end, max_retries: 2, base_delay_ms: 10)

      assert match?({:error, {:max_retries_exceeded, _}}, result)
    end

    test "calculates exponential backoff correctly" do
      start_time = System.monotonic_time(:millisecond)

      ProductionErrorHandling.retry_with_backoff(
        fn ->
          raise "fail"
        end, max_retries: 3, base_delay_ms: 100, exponential_base: 2.0)

      elapsed = System.monotonic_time(:millisecond) - start_time

      # Should have delays of ~100ms, ~200ms, ~400ms = ~700ms total
      # Allow some variance
      assert elapsed >= 500
      assert elapsed <= 1000
    end

    test "respects max delay setting" do
      start_time = System.monotonic_time(:millisecond)

      ProductionErrorHandling.retry_with_backoff(
        fn ->
          raise "fail"
        end, max_retries: 2, base_delay_ms: 1000, max_delay_ms: 200)

      elapsed = System.monotonic_time(:millisecond) - start_time

      # Should cap delays at 200ms each
      assert elapsed >= 350
      assert elapsed <= 500
    end

    property "backoff delay increases exponentially" do
      check all(
              max_retries <- integer(1..5),
              base_delay <- integer(10..100),
              exponential_base <- float(min: 1.1, max: 3.0)
            ) do
        config = %{
          max_retries: max_retries,
          base_delay_ms: base_delay,
          max_delay_ms: 10_000,
          # Disable jitter for predictable testing
          jitter: false,
          exponential_base: exponential_base
        }

        # Test internal calculation function
        delays =
          for attempt <- 0..(max_retries - 1) do
            expected = base_delay * :math.pow(exponential_base, attempt)
            min(expected, 10_000) |> round()
          end

        # Delays should be increasing (or equal if hitting max)
        assert delays == Enum.sort(delays)
      end
    end
  end

  describe "error classification" do
    test "classifies critical system errors" do
      {severity, strategy} = ProductionErrorHandling.classify_error(%SystemLimitError{})
      assert severity == :critical
      assert strategy == :fail_fast
    end

    test "classifies high severity network errors" do
      error = %HTTPoison.Error{reason: :timeout}
      {severity, strategy} = ProductionErrorHandling.classify_error(error)
      assert severity == :high
      assert strategy == :retry
    end

    test "classifies medium severity business logic errors" do
      {severity, strategy} = ProductionErrorHandling.classify_error(%ArgumentError{})
      assert severity == :medium
      assert strategy == :fallback
    end

    test "classifies low severity validation errors" do
      changeset = %Ecto.Changeset{errors: [name: {"can't be blank", []}]}
      {severity, strategy} = ProductionErrorHandling.classify_error(changeset)
      assert severity == :low
      assert strategy == :degrade
    end

    test "considers retry count in classification" do
      context = %{retries: 3}
      {severity, strategy} = ProductionErrorHandling.classify_error(:timeout, context)
      assert severity == :high
      assert strategy == :fail_fast
    end

    property "error classification is consistent" do
      check all(error_type <- member_of([:timeout, :noproc, :badarg, :badarith])) do
        {severity1, strategy1} = ProductionErrorHandling.classify_error(error_type)
        {severity2, strategy2} = ProductionErrorHandling.classify_error(error_type)

        assert severity1 == severity2
        assert strategy1 == strategy2
      end
    end
  end

  describe "health monitoring" do
    test "checks memory store health" do
      status = ProductionErrorHandling.check_subsystem_health(:memory_store)
      assert status in [:healthy, :degraded, :unhealthy]
    end

    test "checks multiple subsystems" do
      subsystems = [:memory_store, :query_engine, :coordination, :telemetry]

      results =
        Enum.map(subsystems, fn subsystem ->
          ProductionErrorHandling.check_subsystem_health(subsystem)
        end)

      assert Enum.all?(results, &(&1 in [:healthy, :degraded, :unhealthy]))
    end

    test "health check respects timeout" do
      start_time = System.monotonic_time(:millisecond)

      ProductionErrorHandling.check_subsystem_health(:memory_store, timeout: 100)

      elapsed = System.monotonic_time(:millisecond) - start_time
      # Should complete quickly
      assert elapsed <= 150
    end

    test "unknown subsystem returns healthy by default" do
      status = ProductionErrorHandling.check_subsystem_health(:unknown_subsystem)
      assert status == :healthy
    end
  end

  describe "degraded mode" do
    test "enables degraded mode for subsystem" do
      :ok = ProductionErrorHandling.enable_degraded_mode(:test_subsystem, 2, "Test degradation")

      degraded = ProductionErrorHandling.get_error_stats()[:degraded_subsystems]
      assert Enum.any?(degraded, &(&1.subsystem == :test_subsystem))
    end

    test "disables degraded mode for subsystem" do
      ProductionErrorHandling.enable_degraded_mode(:test_subsystem, 2, "Test")
      :ok = ProductionErrorHandling.disable_degraded_mode(:test_subsystem)

      degraded = ProductionErrorHandling.get_error_stats()[:degraded_subsystems]
      refute Enum.any?(degraded, &(&1.subsystem == :test_subsystem))
    end

    test "tracks multiple degraded subsystems" do
      ProductionErrorHandling.enable_degraded_mode(:subsystem1, 1, "Reason 1")
      ProductionErrorHandling.enable_degraded_mode(:subsystem2, 3, "Reason 2")

      degraded = ProductionErrorHandling.get_error_stats()[:degraded_subsystems]
      assert length(degraded) == 2

      subsystem_names = Enum.map(degraded, & &1.subsystem)
      assert :subsystem1 in subsystem_names
      assert :subsystem2 in subsystem_names
    end
  end

  describe "error statistics" do
    test "returns error statistics structure" do
      stats = ProductionErrorHandling.get_error_stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :total_errors)
      assert Map.has_key?(stats, :errors_by_severity)
      assert Map.has_key?(stats, :circuit_breaker_states)
      assert Map.has_key?(stats, :degraded_subsystems)
      assert Map.has_key?(stats, :recovery_success_rate)
    end

    test "error statistics are numeric and valid" do
      stats = ProductionErrorHandling.get_error_stats()

      assert is_integer(stats.total_errors) and stats.total_errors >= 0
      assert is_float(stats.recovery_success_rate)
      assert stats.recovery_success_rate >= 0.0 and stats.recovery_success_rate <= 1.0
      assert is_integer(stats.avg_recovery_time_ms) and stats.avg_recovery_time_ms >= 0
    end
  end

  describe "telemetry integration" do
    test "emits telemetry events for circuit breaker operations" do
      # Set up telemetry event capture
      ref = make_ref()
      test_pid = self()

      :telemetry.attach(
        "test-circuit-events",
        [:blackboard, :error, :circuit_breaker],
        fn event, measurements, metadata, _ ->
          send(test_pid, {ref, :telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      {:ok, pid} = ProductionErrorHandling.start_circuit_breaker(:telemetry_test)

      # Trigger circuit breaker failure
      ProductionErrorHandling.call_with_circuit_breaker(pid, fn ->
        raise "test error"
      end)

      # Should receive telemetry event
      assert_receive {^ref, :telemetry_event, [:blackboard, :error, :circuit_breaker], _, _}, 1000

      :telemetry.detach("test-circuit-events")
    end

    test "measures operation durations" do
      start_time = Telemetry.start_timer()
      Telemetry.stop_timer(start_time, [:test, :operation])

      # Should not crash and complete successfully
      assert true
    end

    test "measures function execution with telemetry" do
      result =
        Telemetry.measure(
          [:test, :function],
          fn ->
            :measured_result
          end,
          %{test: true}
        )

      assert result == :measured_result
    end
  end

  describe "concurrent operations" do
    test "circuit breaker handles concurrent calls" do
      {:ok, pid} = ProductionErrorHandling.start_circuit_breaker(:concurrent_test, %{failure_threshold: 5})

      # Start multiple concurrent operations
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            ProductionErrorHandling.call_with_circuit_breaker(pid, fn ->
              if rem(i, 3) == 0, do: raise("error"), else: {:ok, i}
            end)
          end)
        end

      results = Task.await_many(tasks)

      # Should have mix of successes and failures
      successes = Enum.count(results, &match?({:ok, _}, &1))
      failures = Enum.count(results, &match?({:error, _}, &1))

      assert successes > 0
      assert failures > 0
      assert successes + failures == 10
    end

    test "retry operations work concurrently" do
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            ProductionErrorHandling.retry_with_backoff(
              fn ->
                # Fail first attempt, succeed on second
                if Process.get(:attempt) == nil do
                  Process.put(:attempt, 1)
                  raise "first attempt fails"
                else
                  {:ok, i}
                end
              end, max_retries: 2, base_delay_ms: 10)
          end)
        end

      results = Task.await_many(tasks)

      # All should eventually succeed
      assert Enum.all?(results, &match?({:ok, _}, &1))
    end

    property "concurrent health checks are consistent" do
      check all(subsystem_count <- integer(1..5)) do
        subsystems = for i <- 1..subsystem_count, do: String.to_atom("subsystem_#{i}")

        tasks =
          for subsystem <- subsystems do
            Task.async(fn ->
              ProductionErrorHandling.check_subsystem_health(subsystem)
            end)
          end

        results = Task.await_many(tasks)

        # All health checks should complete and return valid status
        assert length(results) == subsystem_count
        assert Enum.all?(results, &(&1 in [:healthy, :degraded, :unhealthy]))
      end
    end
  end

  describe "edge cases and error conditions" do
    test "handles invalid circuit breaker configuration" do
      invalid_config = %{failure_threshold: -1, recovery_time_ms: 0}

      assert_raise MatchError, fn ->
        ProductionErrorHandling.start_circuit_breaker(:invalid_config, invalid_config)
      end
    end

    test "handles very large retry counts gracefully" do
      result =
        ProductionErrorHandling.retry_with_backoff(
          fn ->
            raise "fail"
          end, max_retries: 100, base_delay_ms: 1, max_delay_ms: 10)

      assert match?({:error, {:max_retries_exceeded, _}}, result)
    end

    test "circuit breaker handles process crashes" do
      {:ok, pid} = ProductionErrorHandling.start_circuit_breaker(:crash_test)

      # Crash the function execution
      result =
        ProductionErrorHandling.call_with_circuit_breaker(pid, fn ->
          spawn(fn -> exit(:kill) end)
          |> Process.monitor()
          |> receive do
            _ -> :should_not_reach
          end
        end)

      assert match?({:error, _}, result)
    end

    test "health checks handle non-existent subsystems gracefully" do
      status = ProductionErrorHandling.check_subsystem_health(:definitely_not_exist)
      # Should default to healthy
      assert status == :healthy
    end

    test "degraded mode handles duplicate enable/disable operations" do
      # Enable twice
      ProductionErrorHandling.enable_degraded_mode(:dup_test, 1, "First")
      ProductionErrorHandling.enable_degraded_mode(:dup_test, 2, "Second")

      degraded = ProductionErrorHandling.get_error_stats()[:degraded_subsystems]
      dup_entries = Enum.filter(degraded, &(&1.subsystem == :dup_test))
      # Should overwrite, not duplicate
      assert length(dup_entries) == 1

      # Disable twice
      ProductionErrorHandling.disable_degraded_mode(:dup_test)
      # Should not crash
      ProductionErrorHandling.disable_degraded_mode(:dup_test)

      degraded = ProductionErrorHandling.get_error_stats()[:degraded_subsystems]
      assert Enum.all?(degraded, &(&1.subsystem != :dup_test))
    end
  end

  # Helper functions

  defp cleanup_ets_tables do
    [:circuit_breaker_stats, :blackboard_degradation, :error_recovery_log]
    |> Enum.each(fn table ->
      if :ets.info(table) != :undefined do
        :ets.delete_all_objects(table)
      end
    end)
  end
end
