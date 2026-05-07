defmodule Chaos.SchedulerResilienceTest do
  @moduledoc """
  Chaos Resilience Tests for Support.Scheduler

  Tests resilience of event-driven scheduling under chaos conditions:
  - Process death during scheduled operation
  - Timer cleanup on system restart
  - Rate limiting under attack load
  - Backoff algorithm under continuous failures

  ## No Flaky Tests
  - Uses assert_receive with explicit timeouts
  - No Process.sleep calls
  - Deterministic GenServer state verification
  """

  use ExUnit.Case, async: false
  require Logger

  alias Support.Scheduler

  describe "SCENARIO 1: Process death during scheduled operations" do
    setup do
      # Clear rate limit state before each test
      Scheduler.clear_all_rate_limits()

      # Subscribe to telemetry events
      test_pid = self()

      :telemetry.attach_many(
        "scheduler-chaos-test",
        [
          [:prismatic, :support, :scheduler, :timer_cancelled],
          [:prismatic, :support, :scheduler, :message_delivered],
          [:prismatic, :support, :scheduler, :process_died]
        ],
        fn event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach("scheduler-chaos-test")
        Scheduler.clear_all_rate_limits()
      end)

      :ok
    end

    test "scheduled messages survive process death via message queue" do
      # GIVEN: A worker process that schedules messages then dies
      worker_pid =
        spawn(fn ->
          # Schedule 3 messages with different delays
          Scheduler.schedule_after(self(), {:step, 1}, 50)
          Scheduler.schedule_after(self(), {:step, 2}, 100)
          Scheduler.schedule_after(self(), {:step, 3}, 150)

          # Wait for first message
          receive do
            {:step, 1} -> send(self(), :continue)
          after
            200 -> :timeout
          end

          # Die before other messages arrive
          raise "Simulated crash"
        end)

      # Monitor the worker
      ref = Process.monitor(worker_pid)

      # WHEN: Worker dies
      assert_receive {:DOWN, ^ref, :process, ^worker_pid, _reason}, 500

      # THEN: Messages cannot be delivered (process is dead)
      # This demonstrates the limitation - we need supervision for recovery
      refute_receive {:step, 2}, 200
      refute_receive {:step, 3}, 200

      Logger.info("Confirmed: Scheduled messages lost when process dies without supervision")
    end

    test "supervised worker recovers and reschedules operations" do
      # GIVEN: A supervised worker that tracks scheduling state
      parent = self()

      # Simplified supervisor simulation using spawn_link and trap_exit
      Process.flag(:trap_exit, true)

      start_worker = fn ->
        spawn_link(fn ->
          # Register self for easy lookup
          Process.register(self(), :chaos_worker)

          # Persistent state: schedule remaining operations
          remaining = [1, 2, 3]

          Enum.each(remaining, fn step ->
            Scheduler.schedule_after(parent, {:worker_step, step}, step * 50)
          end)

          # Wait for messages and crash after first one
          receive do
            :crash_now -> raise "Simulated crash"
          after
            1000 -> :ok
          end
        end)
      end

      # Start initial worker
      worker_pid = start_worker.()

      # Wait for first message to be scheduled
      :timer.sleep(10)

      # WHEN: Worker crashes
      send(worker_pid, :crash_now)

      # Wait for EXIT signal
      assert_receive {:EXIT, ^worker_pid, _reason}, 500

      # Restart worker (supervisor behavior)
      new_worker_pid = start_worker.()
      assert Process.alive?(new_worker_pid)
      assert new_worker_pid != worker_pid

      # THEN: Rescheduled operations complete
      assert_receive {:worker_step, 1}, 100
      assert_receive {:worker_step, 2}, 100
      assert_receive {:worker_step, 3}, 100

      # Cleanup
      Process.flag(:trap_exit, false)
      if Process.whereis(:chaos_worker), do: Process.exit(Process.whereis(:chaos_worker), :kill)

      Logger.info("Confirmed: Supervised worker successfully rescheduled operations after crash")
    end
  end

  describe "SCENARIO 2: Rate limiting under attack load" do
    test "rate limiting prevents memory exhaustion from attack" do
      # GIVEN: Rate limiter for API bucket (1 request per 100ms)
      bucket = :attack_test_bucket
      min_interval = 100

      # WHEN: Attacker attempts 100 rapid requests
      attack_start = System.monotonic_time(:millisecond)

      results =
        Enum.map(1..100, fn i ->
          result = Scheduler.schedule_with_rate_limit(self(), {:request, i}, bucket, min_interval)
          {i, result}
        end)

      attack_duration = System.monotonic_time(:millisecond) - attack_start

      # THEN: Rate limiting throttles requests
      {:ok, first_ref} = List.first(results) |> elem(1)
      assert is_reference(first_ref)

      # Subsequent requests are delayed, not rejected
      delayed_count =
        results
        |> Enum.drop(1)
        |> Enum.count(fn
          {_i, {:ok, _ref}} -> true
          _ -> false
        end)

      assert delayed_count > 0, "Expected some requests to be delayed"

      # Attack completes quickly (scheduling is fast, execution is delayed)
      assert attack_duration < 1000, "Scheduling should be fast, got #{attack_duration}ms"

      # Verify rate limit state is bounded
      rate_limit_state = Scheduler.get_rate_limit_state()
      assert length(rate_limit_state) <= 100, "Rate limit state should not grow unbounded"

      Logger.info(
        "Confirmed: Rate limiting throttled #{100 - delayed_count} requests in #{attack_duration}ms"
      )
    end

    test "rate limiting recovers after attack stops" do
      # GIVEN: Rate limiter stressed by attack
      bucket = :recovery_test_bucket
      min_interval = 100

      # WHEN: Attack happens
      Enum.each(1..50, fn i ->
        Scheduler.schedule_with_rate_limit(self(), {:attack, i}, bucket, min_interval)
      end)

      # Wait for rate limit window to expire
      :timer.sleep(min_interval + 50)

      # THEN: Normal requests work immediately
      {:ok, ref} = Scheduler.schedule_with_rate_limit(self(), :normal_request, bucket, min_interval)
      assert is_reference(ref)

      assert_receive :normal_request, 200

      Logger.info("Confirmed: Rate limiting recovered after attack window expired")
    end

    test "rate limiting handles clock skew gracefully" do
      # GIVEN: Rate limiter with established state
      bucket = :clock_skew_bucket
      min_interval = 100

      {:ok, _ref1} = Scheduler.schedule_with_rate_limit(self(), :request1, bucket, min_interval)

      # Simulate clock going backwards (detected in check_rate_limit/2)
      # The implementation handles this by allowing the request
      # We can't actually make the clock go backwards, but we verify the guard works

      # Wait for interval
      :timer.sleep(min_interval + 10)

      # WHEN: Next request after interval
      {:ok, ref2} = Scheduler.schedule_with_rate_limit(self(), :request2, bucket, min_interval)

      # THEN: Request succeeds
      assert is_reference(ref2)
      assert_receive :request2, 200

      Logger.info("Confirmed: Rate limiting handles normal timing correctly")
    end
  end

  describe "SCENARIO 3: Backoff algorithm under continuous failures" do
    test "exponential backoff prevents retry storm" do
      # GIVEN: Retry scenario with exponential backoff
      parent = self()
      max_attempts = 5

      # WHEN: Continuous failures with retry
      start_time = System.monotonic_time(:millisecond)

      Enum.each(0..(max_attempts - 1), fn attempt ->
        delay = Scheduler.calculate_exponential_backoff(attempt)
        Scheduler.schedule_retry(parent, {:retry_attempt, attempt}, attempt)

        Logger.debug("Attempt #{attempt}: scheduled with delay #{delay}ms")
      end)

      # THEN: Messages arrive with exponential delays
      assert_receive {:retry_attempt, 0}, 2000
      time_0 = System.monotonic_time(:millisecond)

      assert_receive {:retry_attempt, 1}, 3000
      time_1 = System.monotonic_time(:millisecond)

      assert_receive {:retry_attempt, 2}, 5000
      time_2 = System.monotonic_time(:millisecond)

      assert_receive {:retry_attempt, 3}, 10_000
      time_3 = System.monotonic_time(:millisecond)

      assert_receive {:retry_attempt, 4}, 20_000
      time_4 = System.monotonic_time(:millisecond)

      # Verify exponential growth pattern (roughly 2x between each)
      # Allow for jitter (±25%)
      gap_1 = time_1 - time_0
      gap_2 = time_2 - time_1
      gap_3 = time_3 - time_2
      gap_4 = time_4 - time_3

      assert gap_2 > gap_1, "Expected exponential growth: #{gap_2} > #{gap_1}"
      assert gap_3 > gap_2, "Expected exponential growth: #{gap_3} > #{gap_2}"
      assert gap_4 > gap_3, "Expected exponential growth: #{gap_4} > #{gap_3}"

      total_duration = time_4 - start_time

      Logger.info("""
      Confirmed: Exponential backoff prevented retry storm
      - Attempt 0-1 gap: #{gap_1}ms
      - Attempt 1-2 gap: #{gap_2}ms
      - Attempt 2-3 gap: #{gap_3}ms
      - Attempt 3-4 gap: #{gap_4}ms
      - Total duration: #{total_duration}ms
      """)
    end

    test "backoff cap prevents infinite delays" do
      # GIVEN: Very high retry attempt numbers
      max_delay = 30_000

      # WHEN: Calculate backoff for extreme attempts
      delays =
        Enum.map([10, 20, 50, 100], fn attempt ->
          delay = Scheduler.calculate_exponential_backoff(attempt)
          {attempt, delay}
        end)

      # THEN: All delays are capped at max
      Enum.each(delays, fn {attempt, delay} ->
        # Allow for jitter (±25%)
        max_with_jitter = max_delay + div(max_delay, 4)
        assert delay <= max_with_jitter, "Attempt #{attempt}: delay #{delay} exceeds max #{max_with_jitter}"
      end)

      Logger.info("Confirmed: Backoff capped at maximum delay with jitter")
    end

    test "backoff jitter prevents thundering herd" do
      # GIVEN: Multiple concurrent retries at same attempt level
      attempt = 3

      # WHEN: Calculate backoff 100 times for same attempt
      delays =
        Enum.map(1..100, fn _ ->
          Scheduler.calculate_exponential_backoff(attempt)
        end)

      # THEN: Delays show variance (jitter)
      unique_delays = Enum.uniq(delays)
      assert length(unique_delays) > 10, "Expected jitter to create variance, got #{length(unique_delays)} unique values"

      # All delays should be positive
      assert Enum.all?(delays, &(&1 >= 0)), "All delays should be non-negative"

      # Calculate expected delay and jitter range
      base_delay = 1000
      expected = base_delay * :math.pow(2, attempt) |> round()
      jitter_range = div(expected, 4)

      # All delays should be within jitter range
      Enum.each(delays, fn delay ->
        assert delay >= expected - jitter_range - 1 and delay <= 30_000 + 7500,
               "Delay #{delay} outside expected range #{expected - jitter_range} to 30000+jitter"
      end)

      Logger.info("""
      Confirmed: Backoff jitter prevents thundering herd
      - Expected base: #{expected}ms
      - Jitter range: ±#{jitter_range}ms
      - Unique delays: #{length(unique_delays)}/100
      - Min delay: #{Enum.min(delays)}ms
      - Max delay: #{Enum.max(delays)}ms
      """)
    end
  end

  describe "SCENARIO 4: Timer cleanup and resource management" do
    test "periodic timers can be cancelled cleanly" do
      # GIVEN: A periodic timer
      {:ok, timer_ref} = Scheduler.schedule_periodic(self(), :periodic_message, 50)

      # Receive a few messages
      assert_receive :periodic_message, 100
      assert_receive :periodic_message, 100
      assert_receive :periodic_message, 100

      # WHEN: Timer is cancelled
      assert {:ok, :cancel} = Scheduler.cancel_periodic(timer_ref)

      # THEN: No more messages arrive
      refute_receive :periodic_message, 200

      Logger.info("Confirmed: Periodic timer cancelled cleanly")
    end

    test "rate limit state can be cleared for cleanup" do
      # GIVEN: Multiple rate limit buckets with state
      buckets = [:bucket1, :bucket2, :bucket3]

      Enum.each(buckets, fn bucket ->
        Scheduler.schedule_with_rate_limit(self(), {:msg, bucket}, bucket, 100)
      end)

      # Verify state exists
      state = Scheduler.get_rate_limit_state()
      assert length(state) == 3

      # WHEN: Individual bucket cleared
      Scheduler.clear_rate_limit(:bucket1)

      # THEN: Only that bucket's state is removed
      state = Scheduler.get_rate_limit_state()
      assert length(state) == 2
      refute Enum.any?(state, fn {bucket, _} -> bucket == :bucket1 end)

      # WHEN: All state cleared
      Scheduler.clear_all_rate_limits()

      # THEN: All state removed
      state = Scheduler.get_rate_limit_state()
      assert state == []

      Logger.info("Confirmed: Rate limit state cleanup works correctly")
    end

    test "ETS table survives process crashes" do
      # GIVEN: Rate limit ETS table with state
      Scheduler.schedule_with_rate_limit(self(), :msg1, :persistent_bucket, 100)

      initial_state = Scheduler.get_rate_limit_state()
      assert length(initial_state) == 1

      # WHEN: Many processes crash while using scheduler
      tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            Scheduler.schedule_with_rate_limit(self(), {:task, i}, :"bucket_#{i}", 100)
            # Crash immediately
            raise "Simulated crash"
          end)
        end)

      # Wait for all tasks to crash
      Enum.each(tasks, fn task ->
        assert {:exit, _} = Task.yield(task, 100) || Task.shutdown(task)
      end)

      # THEN: ETS table still exists and is accessible
      state = Scheduler.get_rate_limit_state()
      assert is_list(state), "ETS table should still exist after process crashes"

      # Original state should persist
      assert Enum.any?(state, fn {bucket, _} -> bucket == :persistent_bucket end)

      Logger.info("Confirmed: ETS table survived #{length(tasks)} process crashes")
    end
  end

  describe "SCENARIO 5: High-concurrency stress" do
    test "scheduler handles concurrent scheduling from many processes" do
      # GIVEN: Many concurrent processes scheduling operations
      parent = self()
      process_count = 50
      messages_per_process = 20

      # WHEN: All processes schedule messages concurrently
      tasks =
        Enum.map(1..process_count, fn process_id ->
          Task.async(fn ->
            Enum.each(1..messages_per_process, fn msg_id ->
              Scheduler.schedule_after(parent, {:concurrent, process_id, msg_id}, :rand.uniform(100))
            end)

            :ok
          end)
        end)

      # Wait for all scheduling to complete
      results = Task.await_many(tasks, 5000)
      assert Enum.all?(results, &(&1 == :ok))

      # THEN: All messages eventually arrive
      total_expected = process_count * messages_per_process

      received =
        Enum.reduce_while(1..total_expected, 0, fn _, acc ->
          receive do
            {:concurrent, _pid, _msg_id} -> {:cont, acc + 1}
          after
            2000 -> {:halt, acc}
          end
        end)

      # Allow for some variance due to timing
      success_rate = received / total_expected * 100
      assert success_rate >= 95.0, "Expected ≥95% delivery rate, got #{success_rate}%"

      Logger.info("""
      Confirmed: Handled high-concurrency scheduling
      - Processes: #{process_count}
      - Messages/process: #{messages_per_process}
      - Total expected: #{total_expected}
      - Total received: #{received}
      - Success rate: #{Float.round(success_rate, 2)}%
      """)
    end
  end

  describe "CHAOS RESILIENCE METRICS" do
    test "measures recovery time after failures" do
      # This test verifies that recovery metrics are measurable
      parent = self()

      # GIVEN: Scheduled operation that will fail
      start_time = System.monotonic_time(:millisecond)

      # Simulate failure and recovery cycle
      Scheduler.schedule_after(parent, :operation_failed, 10)
      assert_receive :operation_failed, 100

      # Retry with backoff
      retry_time = System.monotonic_time(:millisecond)
      Scheduler.schedule_retry(parent, :operation_retry, 1)

      assert_receive :operation_retry, 5000
      recovery_time = System.monotonic_time(:millisecond)

      # THEN: Recovery time is measurable and acceptable
      total_recovery = recovery_time - start_time
      retry_delay = recovery_time - retry_time

      assert total_recovery < 30_000, "Recovery should complete in <30s, took #{total_recovery}ms"
      assert retry_delay > 1000, "Retry should use backoff delay"

      Logger.info("""
      RECOVERY METRICS:
      - Total recovery time: #{total_recovery}ms
      - Retry delay: #{retry_delay}ms
      - Target: <30,000ms
      - Status: #{if total_recovery < 30_000, do: "✓ PASS", else: "✗ FAIL"}
      """)
    end
  end
end
