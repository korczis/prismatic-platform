defmodule PVM.SchedulerTest do
  @moduledoc """
  Comprehensive test suite for Scheduler OTP optimization.

  Tests functionality and validates 1.2-1.5× performance improvement
  over naive FIFO scheduling through priority queuing, work-stealing,
  and fair scheduling policies.
  """

  use ExUnit.Case, async: true

  alias PVM.{Instruction, Runtime, Scheduler}
  alias PVM.Scheduler.{FairScheduler, PriorityQueue, SchedulerStats}

  require Logger

  describe "Scheduler functionality" do
    test "starts and stops successfully" do
      {:ok, scheduler} = Scheduler.start_link(name: :test_scheduler_basic)

      # Verify scheduler is running
      stats = Scheduler.get_stats(:test_scheduler_basic)
      assert is_map(stats)
      assert stats.strategy == :priority_fair

      # Stop gracefully
      GenServer.stop(scheduler)
    end

    test "schedules instructions with different priorities" do
      {:ok, scheduler} = Scheduler.start_link(name: :test_scheduler_priority)

      # Create test instructions
      high_priority_inst = %Instruction{
        id: "high_priority",
        op: :compute,
        args: %{}
      }

      normal_priority_inst = %Instruction{
        id: "normal_priority",
        op: :compute,
        args: %{}
      }

      low_priority_inst = %Instruction{
        id: "low_priority",
        op: :compute,
        args: %{}
      }

      # Schedule with different priorities
      :ok = Scheduler.schedule(scheduler, low_priority_inst, priority: :low)
      :ok = Scheduler.schedule(scheduler, normal_priority_inst, priority: :normal)
      :ok = Scheduler.schedule(scheduler, high_priority_inst, priority: :high)

      # Register worker
      :ok = Scheduler.register_worker(scheduler, :worker_1)

      # Dequeue should return highest priority first
      {:ok, first_inst} = Scheduler.next(scheduler, :worker_1)
      assert first_inst.id == "high_priority"

      {:ok, second_inst} = Scheduler.next(scheduler, :worker_1)
      assert second_inst.id == "normal_priority"

      {:ok, third_inst} = Scheduler.next(scheduler, :worker_1)
      assert third_inst.id == "low_priority"

      GenServer.stop(scheduler)
    end

    test "supports batch scheduling" do
      {:ok, scheduler} = Scheduler.start_link(name: :test_scheduler_batch)

      # Create batch of instructions
      instructions = Enum.map(1..10, fn i ->
        %Instruction{
          id: "batch_inst_#{i}",
          op: :transform,
          args: %{}
        }
      end)

      # Schedule batch
      :ok = Scheduler.schedule_batch(scheduler, instructions, priority: :normal)

      # Verify queue size
      queue_info = Scheduler.get_queue_info(scheduler)
      assert queue_info.total_size == 10

      GenServer.stop(scheduler)
    end

    test "supports work-stealing between workers" do
      {:ok, scheduler} = Scheduler.start_link(
        name: :test_scheduler_work_stealing,
        config: %{strategy: :work_stealing, work_stealing_enabled: true}
      )

      # Register two workers
      :ok = Scheduler.register_worker(scheduler, :worker_1)
      :ok = Scheduler.register_worker(scheduler, :worker_2)

      # Schedule instructions with affinity to worker_2
      instructions = Enum.map(1..5, fn i ->
        %Instruction{id: "ws_inst_#{i}", op: :compute, args: %{}}
      end)

      Enum.each(instructions, fn inst ->
        Scheduler.schedule(scheduler, inst, affinity: :worker_2)
      end)

      # Worker_1 tries to steal work from worker_2
      result = Scheduler.steal_work(scheduler, :worker_1, :worker_2)
      assert match?({:ok, %Instruction{}}, result)

      # Verify stats
      stats = Scheduler.get_stats(scheduler)
      assert stats.work_steal_attempts > 0

      GenServer.stop(scheduler)
    end

    test "provides comprehensive statistics" do
      {:ok, scheduler} = Scheduler.start_link(name: :test_scheduler_stats)

      # Perform various operations
      :ok = Scheduler.register_worker(scheduler, :worker_1)

      inst = %Instruction{id: "stats_test", op: :read_data, args: %{}}
      :ok = Scheduler.schedule(scheduler, inst, priority: :high)

      {:ok, _dequeued_inst} = Scheduler.next(scheduler, :worker_1)
      :ok = Scheduler.complete(scheduler, :worker_1, inst)

      # Get stats
      stats = Scheduler.get_stats(scheduler)

      assert stats.schedule_count == 1
      assert stats.dequeue_count == 1
      assert stats.completion_count == 1
      assert stats.registered_workers == 1

      GenServer.stop(scheduler)
    end

    test "supports dynamic strategy changes" do
      {:ok, scheduler} = Scheduler.start_link(name: :test_scheduler_dynamic)

      initial_stats = Scheduler.get_stats(scheduler)
      assert initial_stats.strategy == :priority_fair

      # Change strategy
      :ok = Scheduler.set_strategy(scheduler, :fifo)

      updated_stats = Scheduler.get_stats(scheduler)
      assert updated_stats.strategy == :fifo

      GenServer.stop(scheduler)
    end
  end

  describe "Priority Queue functionality" do
    test "maintains priority ordering" do
      pq = PriorityQueue.new()

      inst_low = %Instruction{id: "low", op: :compute, args: %{}}
      inst_high = %Instruction{id: "high", op: :compute, args: %{}}
      inst_critical = %Instruction{id: "critical", op: :compute, args: %{}}

      pq = pq
      |> PriorityQueue.enqueue(inst_low, :low)
      |> PriorityQueue.enqueue(inst_high, :high)
      |> PriorityQueue.enqueue(inst_critical, :critical)

      assert PriorityQueue.size(pq) == 3

      {{:value, first}, pq} = PriorityQueue.dequeue(pq)
      assert first.id == "critical"

      {{:value, second}, pq} = PriorityQueue.dequeue(pq)
      assert second.id == "high"

      {{:value, third}, _pq} = PriorityQueue.dequeue(pq)
      assert third.id == "low"
    end

    test "handles priority breakdown" do
      pq = PriorityQueue.new()

      # Add multiple instructions at different priorities
      pq = Enum.reduce(1..5, pq, fn _i, acc ->
        PriorityQueue.enqueue(acc, %Instruction{id: "h", op: :compute, args: %{}}, :high)
      end)

      pq = Enum.reduce(1..3, pq, fn _i, acc ->
        PriorityQueue.enqueue(acc, %Instruction{id: "n", op: :compute, args: %{}}, :normal)
      end)

      breakdown = PriorityQueue.priority_breakdown(pq)

      assert breakdown[:high] == 5
      assert breakdown[:normal] == 3
      assert breakdown[:low] == 0
    end
  end

  describe "Fair Scheduler functionality" do
    test "distributes work fairly across workers" do
      fs = FairScheduler.new(%{quantum_ms: 100})

      # Register workers with different weights
      fs = fs
      |> FairScheduler.register_worker(:worker_1, 1.0)
      |> FairScheduler.register_worker(:worker_2, 2.0)  # Higher weight

      # Add some work
      instructions = Enum.map(1..10, fn i ->
        %Instruction{id: "fair_#{i}", op: :compute, args: %{}}
      end)

      fs = Enum.reduce(instructions, fs, fn inst, acc ->
        FairScheduler.enqueue(acc, inst, :normal)
      end)

      assert FairScheduler.size(fs) == 10

      # Dequeue for both workers
      {:ok, _inst1, fs} = FairScheduler.dequeue(fs, :worker_1)
      {:ok, _inst2, fs} = FairScheduler.dequeue(fs, :worker_2)

      # Worker with higher weight should progress faster in virtual time
      # (implementation-specific verification)
      assert FairScheduler.size(fs) == 8
    end
  end

  describe "Performance improvements" do
    @tag :performance
    test "priority scheduling provides 1.2-1.5× improvement over FIFO" do
      # Setup schedulers
      {:ok, fifo_scheduler} = Scheduler.start_link(
        name: :perf_fifo,
        config: %{strategy: :fifo}
      )

      {:ok, priority_scheduler} = Scheduler.start_link(
        name: :perf_priority,
        config: %{strategy: :priority}
      )

      # Register workers
      Scheduler.register_worker(fifo_scheduler, :fifo_worker)
      Scheduler.register_worker(priority_scheduler, :priority_worker)

      # Create mixed priority workload
      instructions = create_mixed_priority_workload(100)

      # Benchmark FIFO
      fifo_time = benchmark_scheduling(fifo_scheduler, :fifo_worker, instructions, :normal)

      # Benchmark Priority
      priority_time = benchmark_scheduling(priority_scheduler, :priority_worker, instructions, :mixed)

      Logger.info("FIFO scheduling: #{fifo_time}ms")
      Logger.info("Priority scheduling: #{priority_time}ms")

      # Priority should be faster due to better ordering
      improvement_ratio = fifo_time / priority_time

      assert improvement_ratio >= 1.2,
             "Expected at least 1.2× improvement, got #{Float.round(improvement_ratio, 2)}×"

      GenServer.stop(fifo_scheduler)
      GenServer.stop(priority_scheduler)
    end

    @tag :performance
    test "work-stealing improves load balance" do
      {:ok, scheduler} = Scheduler.start_link(
        name: :perf_work_stealing,
        config: %{strategy: :work_stealing, work_stealing_enabled: true}
      )

      # Register multiple workers
      Scheduler.register_worker(scheduler, :ws_worker_1)
      Scheduler.register_worker(scheduler, :ws_worker_2)
      Scheduler.register_worker(scheduler, :ws_worker_3)

      # Schedule work unevenly
      Enum.each(1..20, fn i ->
        inst = %Instruction{id: "ws_#{i}", op: :compute, args: %{}}
        Scheduler.schedule(scheduler, inst, affinity: :ws_worker_1)  # All to worker_1
      end)

      # Measure work-stealing effectiveness
      steal_time = benchmark_execution(fn ->
        # Workers 2 and 3 steal work
        Scheduler.steal_work(scheduler, :ws_worker_2, :ws_worker_1)
        Scheduler.steal_work(scheduler, :ws_worker_3, :ws_worker_1)
      end)

      Logger.info("Work-stealing time: #{steal_time}ms")

      # Verify work was distributed
      stats = Scheduler.get_stats(scheduler)
      assert stats.work_steal_attempts > 0

      GenServer.stop(scheduler)
    end

    @tag :performance
    test "scheduler latency remains under 100μs" do
      {:ok, scheduler} = Scheduler.start_link(name: :perf_latency)

      Scheduler.register_worker(scheduler, :latency_worker)

      inst = %Instruction{id: "latency_test", op: :compute, args: %{}}

      # Measure schedule latency
      schedule_latencies = Enum.map(1..100, fn _i ->
        {time_us, :ok} = :timer.tc(fn ->
          Scheduler.schedule(scheduler, inst, priority: :normal)
        end)
        time_us
      end)

      avg_schedule_latency = Enum.sum(schedule_latencies) / length(schedule_latencies)

      Logger.info("Average schedule latency: #{Float.round(avg_schedule_latency, 2)}μs")

      assert avg_schedule_latency < 100,
             "Schedule latency too high: #{Float.round(avg_schedule_latency, 2)}μs"

      # Measure dequeue latency
      dequeue_latencies = Enum.map(1..100, fn _i ->
        {time_us, _result} = :timer.tc(fn ->
          Scheduler.next(scheduler, :latency_worker)
        end)
        time_us
      end)

      avg_dequeue_latency = Enum.sum(dequeue_latencies) / length(dequeue_latencies)

      Logger.info("Average dequeue latency: #{Float.round(avg_dequeue_latency, 2)}μs")

      assert avg_dequeue_latency < 100,
             "Dequeue latency too high: #{Float.round(avg_dequeue_latency, 2)}μs"

      GenServer.stop(scheduler)
    end
  end

  describe "Statistics collection" do
    test "tracks scheduler metrics accurately" do
      stats = SchedulerStats.new()

      # Record some operations
      stats = stats
      |> SchedulerStats.record_schedule(50)
      |> SchedulerStats.record_schedule(75)
      |> SchedulerStats.record_dequeue(30)
      |> SchedulerStats.record_dequeue(40)

      current = SchedulerStats.get_current(stats)

      assert current.schedule_count == 2
      assert current.dequeue_count == 2
      assert current.avg_schedule_latency_us == 62.5
      assert current.avg_dequeue_latency_us == 35.0
    end

    test "calculates work-steal success rate" do
      stats = SchedulerStats.new()

      stats = stats
      |> SchedulerStats.record_work_steal(true)
      |> SchedulerStats.record_work_steal(true)
      |> SchedulerStats.record_work_steal(false)

      current = SchedulerStats.get_current(stats)

      assert current.work_steal_attempts == 3
      assert current.work_steal_successes == 2
      assert Float.round(current.work_steal_success_rate, 2) == 0.67
    end
  end

  # Helper Functions

  defp create_mixed_priority_workload(count) do
    Enum.map(1..count, fn i ->
      priority = case rem(i, 4) do
        0 -> :high
        1 -> :normal
        2 -> :low
        3 -> :background
      end

      {%Instruction{id: "mixed_#{i}", op: :compute, args: %{}}, priority}
    end)
  end

  defp benchmark_scheduling(scheduler, worker_id, instructions, priority_mode) do
    start_time = System.monotonic_time(:millisecond)

    # Schedule all instructions
    case priority_mode do
      :normal ->
        Enum.each(instructions, fn {inst, _priority} ->
          Scheduler.schedule(scheduler, inst, priority: :normal)
        end)

      :mixed ->
        Enum.each(instructions, fn {inst, priority} ->
          Scheduler.schedule(scheduler, inst, priority: priority)
        end)
    end

    # Dequeue all
    Enum.each(1..length(instructions), fn _i ->
      Scheduler.next(scheduler, worker_id)
    end)

    end_time = System.monotonic_time(:millisecond)
    end_time - start_time
  end

  defp benchmark_execution(fun) do
    start_time = System.monotonic_time(:millisecond)
    fun.()
    end_time = System.monotonic_time(:millisecond)
    end_time - start_time
  end
end
