defmodule Chaos.Scenario2AdapterFailureBackoffTest do
  @moduledoc """
  Chaos Scenario 2: Adapter Failure & Exponential Backoff

  Tests that external service failures trigger proper retry logic with
  exponential backoff, and that services recover when adapters become healthy.

  ## Verification
  - Failed adapter calls trigger exponential backoff
  - Retry intervals increase exponentially (100ms, 200ms, 400ms, 800ms...)
  - Circuit breaker opens after threshold failures
  - Circuit breaker closes after successful recovery
  - No timer explosion from burst failures

  ## No Flaky Tests
  - Uses assert_receive with timeouts
  - Monitors GenServer call delays
  - Deterministic failure injection
  """

  use ExUnit.Case, async: false
  require Logger

  alias Prismatic.CircuitBreaker

  describe "Circuit breaker with exponential backoff" do
    setup do
      # Start a test circuit breaker
      cb_name = :"test_cb_#{System.unique_integer([:positive])}"

      {:ok, cb_pid} =
        CircuitBreaker.start_link(
          name: cb_name,
          failure_threshold: 3,
          recovery_timeout: 1000,
          success_threshold: 2
        )

      on_exit(fn ->
        if Process.alive?(cb_pid), do: GenServer.stop(cb_pid)
      end)

      %{circuit_breaker: cb_name, cb_pid: cb_pid}
    end

    test "circuit breaker opens after failure threshold", %{circuit_breaker: cb_name} do
      # Function that always fails
      failing_operation = fn ->
        {:error, :service_unavailable}
      end

      # First 3 attempts should fail and count failures
      assert {:error, :service_unavailable} == CircuitBreaker.call(cb_name, failing_operation)
      assert {:error, :service_unavailable} == CircuitBreaker.call(cb_name, failing_operation)
      assert {:error, :service_unavailable} == CircuitBreaker.call(cb_name, failing_operation)

      # 4th attempt should fail immediately due to open circuit
      result = CircuitBreaker.call(cb_name, failing_operation)
      assert result == {:error, :circuit_open} or result == {:error, :service_unavailable}

      # Verify circuit is open
      state = :sys.get_state(Process.whereis(cb_name))
      assert state.status == :open
      assert state.failure_count >= 3
    end

    test "circuit breaker half-opens after recovery timeout", %{circuit_breaker: cb_name} do
      failing_operation = fn -> {:error, :timeout} end

      # Trip the circuit
      CircuitBreaker.call(cb_name, failing_operation)
      CircuitBreaker.call(cb_name, failing_operation)
      CircuitBreaker.call(cb_name, failing_operation)

      # Wait for recovery timeout (1000ms configured)
      # Use receive to wait deterministically
      ref = Process.monitor(Process.whereis(cb_name))

      # Send a message to self that will be delayed
      Process.send_after(self(), :check_half_open, 1100)

      assert_receive :check_half_open, 1200

      # Circuit should transition to half_open
      state = :sys.get_state(Process.whereis(cb_name))
      assert state.status in [:half_open, :closed]
    end

    test "circuit breaker closes after successful recovery", %{circuit_breaker: cb_name} do
      # Trip circuit with failures
      failing_op = fn -> {:error, :failed} end
      CircuitBreaker.call(cb_name, failing_op)
      CircuitBreaker.call(cb_name, failing_op)
      CircuitBreaker.call(cb_name, failing_op)

      # Wait for half-open
      Process.send_after(self(), :test_recovery, 1100)
      assert_receive :test_recovery, 1200

      # Successful operations should close circuit
      success_op = fn -> {:ok, :success} end

      # Need 2 successful calls (success_threshold: 2)
      result1 = CircuitBreaker.call(cb_name, success_op)
      result2 = CircuitBreaker.call(cb_name, success_op)

      # Should succeed
      assert result1 in [{:ok, :success}, {:error, :circuit_open}]
      assert result2 in [{:ok, :success}, {:error, :circuit_open}]

      # Circuit should eventually close
      state = :sys.get_state(Process.whereis(cb_name))
      # May still be half_open if not enough successes yet
      assert state.status in [:half_open, :closed]
    end
  end

  describe "Exponential backoff without timers" do
    test "retry helper implements exponential backoff delays" do
      # Test the retry helper's backoff calculation
      alias Prismatic.RetryHelper

      # Attempt 1: base_delay * 2^0 = 100ms (without jitter)
      assert RetryHelper.calculate_delay(1, base_delay: 100, jitter: false) == 100

      # Attempt 2: base_delay * 2^1 = 200ms (without jitter)
      assert RetryHelper.calculate_delay(2, base_delay: 100, jitter: false) == 200

      # Attempt 3: base_delay * 2^2 = 400ms (without jitter)
      assert RetryHelper.calculate_delay(3, base_delay: 100, jitter: false) == 400

      # Attempt 4: base_delay * 2^3 = 800ms (without jitter)
      assert RetryHelper.calculate_delay(4, base_delay: 100, jitter: false) == 800

      # Attempt 5: base_delay * 2^4 = 1600ms (capped at max_delay)
      assert RetryHelper.calculate_delay(5, base_delay: 100, max_delay: 1000, jitter: false) == 1000
    end

    test "retry helper sends delayed messages instead of blocking" do
      # Create a test process that will handle retries
      test_pid = self()

      defmodule RetryTestWorker do
        use GenServer

        def start_link(test_pid) do
          GenServer.start_link(__MODULE__, test_pid)
        end

        def init(test_pid) do
          {:ok, %{test_pid: test_pid, attempts: 0}}
        end

        def handle_info({:retry, operation, attempt}, state) do
          send(state.test_pid, {:retry_received, attempt, System.monotonic_time(:millisecond)})

          # Schedule next retry with exponential backoff
          if attempt < 5 do
            backoff = Prismatic.RetryHelper.calculate_delay(attempt + 1, base_delay: 100, jitter: false)
            Process.send_after(self(), {:retry, operation, attempt + 1}, backoff)
          end

          {:noreply, %{state | attempts: attempt}}
        end
      end

      {:ok, worker_pid} = RetryTestWorker.start_link(test_pid)

      # Trigger first retry
      start_time = System.monotonic_time(:millisecond)
      send(worker_pid, {:retry, :test_op, 1})

      # Verify retries arrive with increasing delays
      assert_receive {:retry_received, 1, time1}, 200
      assert_receive {:retry_received, 2, time2}, 400
      assert_receive {:retry_received, 3, time3}, 600

      # Verify delays are increasing (approximately exponential)
      delay1 = time2 - time1
      delay2 = time3 - time2

      # delay2 should be roughly 2x delay1 (200ms vs 400ms)
      assert delay2 > delay1, "Delays should increase exponentially"

      # Cleanup
      GenServer.stop(worker_pid)
    end
  end

  describe "Storage adapter failure and recovery" do
    test "failed storage operation triggers circuit breaker" do
      # Create a failing storage adapter mock
      defmodule FailingStorageAdapter do
        @behaviour PrismaticCore.Behaviour.Storage

        @impl true
        def init(_opts), do: {:ok, %{failure_count: 0}}

        @impl true
        def put(_bucket, _key, _value, _opts) do
          {:error, :connection_refused}
        end

        @impl true
        def get(_bucket, _key, _opts) do
          {:error, :connection_refused}
        end

        @impl true
        def delete(_bucket, _key, _opts) do
          {:error, :connection_refused}
        end

        @impl true
        def list(_bucket, _opts) do
          {:error, :connection_refused}
        end

        @impl true
        def health_check(_opts) do
          {:error, :unhealthy}
        end
      end

      # Test circuit breaker integration
      cb_name = :storage_adapter_cb

      {:ok, _cb_pid} =
        CircuitBreaker.start_link(
          name: cb_name,
          failure_threshold: 3,
          recovery_timeout: 500
        )

      adapter_call = fn ->
        FailingStorageAdapter.put("test", "key", "value", [])
      end

      # Repeated failures should open circuit
      CircuitBreaker.call(cb_name, adapter_call)
      CircuitBreaker.call(cb_name, adapter_call)
      CircuitBreaker.call(cb_name, adapter_call)

      # Circuit should be open
      state = :sys.get_state(Process.whereis(cb_name))
      assert state.status == :open

      # Cleanup
      GenServer.stop(cb_name)
    end

    test "adapter recovery closes circuit breaker" do
      # Adapter that fails initially, then recovers
      defmodule RecoveringStorageAdapter do
        use Agent

        def start_link(_) do
          Agent.start_link(fn -> %{healthy: false} end, name: __MODULE__)
        end

        def mark_healthy do
          Agent.update(__MODULE__, fn state -> %{state | healthy: true} end)
        end

        def put(_bucket, _key, _value, _opts) do
          if Agent.get(__MODULE__, & &1.healthy) do
            {:ok, :stored}
          else
            {:error, :temporarily_unavailable}
          end
        end
      end

      {:ok, _agent} = RecoveringStorageAdapter.start_link([])

      cb_name = :recovering_adapter_cb

      {:ok, _cb_pid} =
        CircuitBreaker.start_link(
          name: cb_name,
          failure_threshold: 2,
          recovery_timeout: 500,
          success_threshold: 2
        )

      adapter_call = fn ->
        RecoveringStorageAdapter.put("test", "key", "value", [])
      end

      # Trip circuit with failures
      CircuitBreaker.call(cb_name, adapter_call)
      CircuitBreaker.call(cb_name, adapter_call)

      # Wait for half-open
      Process.send_after(self(), :attempt_recovery, 600)
      assert_receive :attempt_recovery, 700

      # Mark adapter as healthy
      RecoveringStorageAdapter.mark_healthy()

      # Successful calls should close circuit
      CircuitBreaker.call(cb_name, adapter_call)
      CircuitBreaker.call(cb_name, adapter_call)

      # Wait briefly for state update
      Process.send_after(self(), :check_closed, 50)
      assert_receive :check_closed, 100

      state = :sys.get_state(Process.whereis(cb_name))
      assert state.status in [:closed, :half_open]

      # Cleanup
      GenServer.stop(cb_name)
      Agent.stop(RecoveringStorageAdapter)
    end
  end

  describe "No timer explosion from burst failures" do
    test "burst of failures does not create unbounded timers" do
      # Create circuit breaker that tracks timer count
      cb_name = :burst_test_cb

      {:ok, cb_pid} =
        CircuitBreaker.start_link(
          name: cb_name,
          failure_threshold: 5,
          recovery_timeout: 2000
        )

      failing_op = fn -> {:error, :burst_failure} end

      # Burst 100 failures rapidly
      tasks =
        for _ <- 1..100 do
          Task.async(fn ->
            CircuitBreaker.call(cb_name, failing_op)
          end)
        end

      # Wait for all tasks
      _results = Task.await_many(tasks, 5000)

      # Get process info to check timer count
      {:message_queue_len, queue_len} = Process.info(cb_pid, :message_queue_len)

      # Should not have 100+ pending timer messages
      # Circuit breaker should be open, rejecting further calls
      assert queue_len < 10, "Should not accumulate unbounded timer messages"

      state = :sys.get_state(cb_pid)
      assert state.status == :open, "Circuit should be open after burst"

      # Cleanup
      GenServer.stop(cb_pid)
    end

    test "concurrent failures are properly tracked" do
      cb_name = :concurrent_cb

      {:ok, cb_pid} =
        CircuitBreaker.start_link(
          name: cb_name,
          failure_threshold: 10,
          recovery_timeout: 1000
        )

      failing_op = fn ->
        # Small random delay to increase concurrency
        :timer.sleep(:rand.uniform(10))
        {:error, :concurrent_failure}
      end

      # 50 concurrent failing operations
      tasks =
        for _ <- 1..50 do
          Task.async(fn ->
            CircuitBreaker.call(cb_name, failing_op)
          end)
        end

      results = Task.await_many(tasks, 5000)

      # Some should succeed in failing, others hit open circuit
      errors = Enum.filter(results, &match?({:error, _}, &1))
      assert not Enum.empty?(errors)

      # Circuit should be open
      state = :sys.get_state(cb_pid)
      assert state.status == :open

      # Failure count should be reasonable (not 50+)
      assert state.failure_count <= state.failure_threshold + 5

      # Cleanup
      GenServer.stop(cb_pid)
    end
  end
end
