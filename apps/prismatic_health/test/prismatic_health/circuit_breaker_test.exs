defmodule PrismaticHealth.CircuitBreakerTest do
  use ExUnit.Case, async: false

  alias PrismaticHealth.CircuitBreaker

  setup do
    # Start the circuit breaker for each test
    start_supervised!({CircuitBreaker, []})
    :ok
  end

  describe "call/2 with successful function" do
    test "executes function and returns result when circuit is closed" do
      result = CircuitBreaker.call(:test_key, fn -> {:ok, "success"} end)
      assert {:ok, "success"} = result
    end

    test "tracks successful calls" do
      CircuitBreaker.call(:success_key, fn -> {:ok, "result"} end)
      stats = CircuitBreaker.get_stats(:success_key)

      assert stats.success_count >= 1
      assert stats.state == :closed
    end
  end

  describe "call/2 with failing function" do
    test "executes function and returns error when circuit is closed" do
      result = CircuitBreaker.call(:fail_key, fn -> raise "test error" end)
      assert {:error, _} = result
    end

    test "opens circuit after failure threshold is reached" do
      failure_threshold = 3

      # Cause enough failures to open the circuit
      for _i <- 1..failure_threshold do
        CircuitBreaker.call(:failing_key, fn -> raise "failure" end, failure_threshold: failure_threshold)
      end

      # Next call should be blocked
      result = CircuitBreaker.call(:failing_key, fn -> {:ok, "should not run"} end)
      assert {:error, :circuit_open} = result

      # Verify circuit state
      assert CircuitBreaker.get_state(:failing_key) == :open
    end

    test "tracks failure count correctly" do
      key = :failure_tracking

      # Make a few failing calls
      CircuitBreaker.call(key, fn -> raise "error" end)
      CircuitBreaker.call(key, fn -> raise "error" end)

      stats = CircuitBreaker.get_stats(key)
      assert stats.failure_count >= 2
    end
  end

  describe "circuit state transitions" do
    test "transitions from open to half_open after reset timeout" do
      key = :state_transition
      failure_threshold = 2
      reset_timeout = 100  # Short timeout for testing

      # Open the circuit
      for _i <- 1..failure_threshold do
        CircuitBreaker.call(key, fn -> raise "failure" end,
          failure_threshold: failure_threshold,
          reset_timeout: reset_timeout)
      end

      assert CircuitBreaker.get_state(key) == :open

      # Wait for reset timeout
      :timer.sleep(reset_timeout + 50)

      # Next call should transition to half_open
      CircuitBreaker.call(key, fn -> {:ok, "recovery attempt"} end)

      # The state might be :closed if the call succeeded, or :half_open during transition
      state = CircuitBreaker.get_state(key)
      assert state in [:half_open, :closed]
    end

    test "transitions from half_open to closed after successful calls" do
      key = :half_open_transition
      failure_threshold = 2
      success_threshold = 2
      reset_timeout = 100

      # Open the circuit first
      for _i <- 1..failure_threshold do
        CircuitBreaker.call(key, fn -> raise "failure" end,
          failure_threshold: failure_threshold,
          reset_timeout: reset_timeout,
          success_threshold: success_threshold)
      end

      # Wait for reset timeout
      :timer.sleep(reset_timeout + 50)

      # Make successful calls to close the circuit
      for _i <- 1..success_threshold do
        result = CircuitBreaker.call(key, fn -> {:ok, "success"} end,
          success_threshold: success_threshold)
        assert {:ok, "success"} = result
      end

      # Circuit should be closed now
      assert CircuitBreaker.get_state(key) == :closed
    end

    test "transitions from half_open back to open on failure" do
      key = :half_open_failure
      failure_threshold = 2
      reset_timeout = 100

      # Open the circuit
      for _i <- 1..failure_threshold do
        CircuitBreaker.call(key, fn -> raise "failure" end,
          failure_threshold: failure_threshold,
          reset_timeout: reset_timeout)
      end

      # Wait for reset timeout
      :timer.sleep(reset_timeout + 50)

      # Fail in half_open state
      CircuitBreaker.call(key, fn -> raise "still failing" end)

      # Should go back to open
      assert CircuitBreaker.get_state(key) == :open
    end
  end

  describe "timeout handling" do
    test "handles function timeouts correctly" do
      result = CircuitBreaker.call(:timeout_key, fn ->
        :timer.sleep(1000)
        {:ok, "too slow"}
      end, timeout: 100)

      assert {:error, :timeout} = result
    end

    test "counts timeouts as failures" do
      key = :timeout_failure

      CircuitBreaker.call(key, fn ->
        :timer.sleep(1000)
        {:ok, "slow"}
      end, timeout: 100)

      stats = CircuitBreaker.get_stats(key)
      assert stats.failure_count >= 1
    end
  end

  describe "configuration options" do
    test "respects custom failure threshold" do
      key = :custom_threshold
      custom_threshold = 5

      # Should not open until we reach the custom threshold
      for _i <- 1..(custom_threshold - 1) do
        CircuitBreaker.call(key, fn -> raise "failure" end, failure_threshold: custom_threshold)
      end

      assert CircuitBreaker.get_state(key) == :closed

      # One more failure should open it
      CircuitBreaker.call(key, fn -> raise "failure" end, failure_threshold: custom_threshold)
      assert CircuitBreaker.get_state(key) == :open
    end

    test "respects custom reset timeout" do
      key = :custom_timeout
      custom_timeout = 200
      failure_threshold = 2

      # Open the circuit
      for _i <- 1..failure_threshold do
        CircuitBreaker.call(key, fn -> raise "failure" end,
          failure_threshold: failure_threshold,
          reset_timeout: custom_timeout)
      end

      assert CircuitBreaker.get_state(key) == :open

      # Should still be open before timeout
      :timer.sleep(div(custom_timeout, 2))
      result = CircuitBreaker.call(key, fn -> {:ok, "early"} end)
      assert {:error, :circuit_open} = result

      # Should transition after timeout
      :timer.sleep(div(custom_timeout, 2) + 50)
      result = CircuitBreaker.call(key, fn -> {:ok, "after timeout"} end)
      assert {:ok, "after timeout"} = result
    end

    test "respects custom success threshold" do
      key = :custom_success
      success_threshold = 3
      failure_threshold = 2
      reset_timeout = 100

      # Open circuit
      for _i <- 1..failure_threshold do
        CircuitBreaker.call(key, fn -> raise "failure" end,
          failure_threshold: failure_threshold,
          reset_timeout: reset_timeout,
          success_threshold: success_threshold)
      end

      # Wait and then make successful calls
      :timer.sleep(reset_timeout + 50)

      # Should need custom_success_threshold successes to close
      for i <- 1..(success_threshold - 1) do
        CircuitBreaker.call(key, fn -> {:ok, "success #{i}"} end,
          success_threshold: success_threshold)
      end

      # Should still be in half_open or transitioning
      state = CircuitBreaker.get_state(key)
      assert state in [:half_open, :closed]

      # One more success should close it
      CircuitBreaker.call(key, fn -> {:ok, "final success"} end,
        success_threshold: success_threshold)
      assert CircuitBreaker.get_state(key) == :closed
    end
  end

  describe "reset/1" do
    test "manually resets circuit to closed state" do
      key = :manual_reset
      failure_threshold = 2

      # Open the circuit
      for _i <- 1..failure_threshold do
        CircuitBreaker.call(key, fn -> raise "failure" end, failure_threshold: failure_threshold)
      end

      assert CircuitBreaker.get_state(key) == :open

      # Reset manually
      CircuitBreaker.reset(key)
      assert CircuitBreaker.get_state(key) == :closed

      # Should allow calls through
      result = CircuitBreaker.call(key, fn -> {:ok, "working again"} end)
      assert {:ok, "working again"} = result
    end
  end

  describe "get_stats/1" do
    test "returns comprehensive circuit statistics" do
      key = :stats_test

      # Make some calls
      CircuitBreaker.call(key, fn -> {:ok, "success"} end)
      CircuitBreaker.call(key, fn -> raise "failure" end)

      stats = CircuitBreaker.get_stats(key)

      assert is_map(stats)
      assert Map.has_key?(stats, :state)
      assert Map.has_key?(stats, :failure_count)
      assert Map.has_key?(stats, :success_count)
      assert Map.has_key?(stats, :total_calls)
      assert is_atom(stats.state)
      assert is_integer(stats.failure_count)
      assert is_integer(stats.success_count)
      assert is_integer(stats.total_calls)
    end

    test "returns not_found for non-existent circuit" do
      stats = CircuitBreaker.get_stats(:non_existent)
      assert :not_found = stats
    end
  end

  describe "list_circuits/0" do
    test "returns list of all circuits" do
      # Create a few circuits
      CircuitBreaker.call(:circuit1, fn -> {:ok, "ok"} end)
      CircuitBreaker.call(:circuit2, fn -> {:ok, "ok"} end)

      circuits = CircuitBreaker.list_circuits()

      assert is_list(circuits)
      assert length(circuits) >= 2

      # Check that our circuits are in the list
      circuit_keys = Enum.map(circuits, & &1.key)
      assert :circuit1 in circuit_keys
      assert :circuit2 in circuit_keys
    end
  end

  describe "telemetry integration" do
    test "emits telemetry events for successful calls" do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-circuit-success",
        [:prismatic_health, :circuit_breaker, :call, :success],
        fn event, measurements, metadata, _config ->
          send(test_pid, {ref, :telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      CircuitBreaker.call(:telemetry_success, fn -> {:ok, "success"} end)

      assert_receive {^ref, :telemetry_event, event, measurements, metadata}, 1000

      assert event == [:prismatic_health, :circuit_breaker, :call, :success]
      assert Map.has_key?(measurements, :duration)
      assert Map.has_key?(metadata, :key)

      :telemetry.detach("test-circuit-success")
    end

    test "emits telemetry events for circuit state changes" do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-circuit-state-change",
        [:prismatic_health, :circuit_breaker, :state_change],
        fn event, measurements, metadata, _config ->
          send(test_pid, {ref, :telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      key = :telemetry_state_change
      failure_threshold = 2

      # Cause state change by opening circuit
      for _i <- 1..failure_threshold do
        CircuitBreaker.call(key, fn -> raise "failure" end, failure_threshold: failure_threshold)
      end

      assert_receive {^ref, :telemetry_event, event, measurements, metadata}, 1000

      assert event == [:prismatic_health, :circuit_breaker, :state_change]
      assert Map.has_key?(metadata, :key)
      assert Map.has_key?(metadata, :from)
      assert Map.has_key?(metadata, :to)
      assert metadata.to == :open

      :telemetry.detach("test-circuit-state-change")
    end
  end

  describe "concurrent access" do
    test "handles concurrent calls to same circuit safely" do
      key = :concurrent_test

      tasks = for i <- 1..10 do
        Task.async(fn ->
          if rem(i, 2) == 0 do
            CircuitBreaker.call(key, fn -> {:ok, "success #{i}"} end)
          else
            CircuitBreaker.call(key, fn -> raise "failure #{i}" end)
          end
        end)
      end

      # Wait for all tasks to complete
      results = Enum.map(tasks, &Task.await/1)

      # Should have a mix of successes and failures
      successes = Enum.count(results, &match?({:ok, _}, &1))
      errors = Enum.count(results, &match?({:error, _}, &1))

      assert successes + errors == 10
      assert successes > 0
      assert errors > 0

      # Circuit should still be in a valid state
      state = CircuitBreaker.get_state(key)
      assert state in [:closed, :open, :half_open]
    end
  end
end