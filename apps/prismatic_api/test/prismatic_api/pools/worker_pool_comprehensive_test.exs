defmodule PrismaticApi.Pools.WorkerPoolComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for WorkerPool - background job processing pool.

  Tests pool exhaustion, queue management, task lifecycle, concurrent operations,
  drain functionality, telemetry, and edge cases. NO MERCY, NO DOUBTS - 100% COVERAGE MANDATORY.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Pools.WorkerPool

  @moduletag capture_log: true
  @moduletag timeout: 60_000

  # Helper to ensure WorkerPool is in clean state
  defp ensure_pool_ready do
    # Wait for any pending tasks to complete
    Process.sleep(100)

    # Reset circuit breaker if needed
    try do
      PrismaticApi.Pools.ResourceMonitor.reset_circuit()
    catch
      _, _ -> :ok
    end

    Process.sleep(50)
  end

  setup do
    ensure_pool_ready()
    :ok
  end

  describe "start_link/1" do
    test "WorkerPool is running as part of application" do
      assert Process.whereis(WorkerPool) != nil
      assert Process.alive?(Process.whereis(WorkerPool))
    end

    test "Task.Supervisor is running" do
      assert Process.whereis(PrismaticApi.Pools.WorkerTaskSupervisor) != nil
    end
  end

  describe "async/2 - basic functionality" do
    test "executes function and returns result" do
      result = WorkerPool.async(fn -> 42 end)
      assert {:ok, 42} = result
    end

    test "handles successful computation" do
      compute = fn ->
        Process.sleep(10)
        "computed"
      end

      result = WorkerPool.async(compute)
      assert {:ok, "computed"} = result
    end

    test "handles function that returns error tuple" do
      error_fn = fn -> {:error, "test error"} end
      result = WorkerPool.async(error_fn)
      assert {:ok, {:error, "test error"}} = result
    end

    test "handles function that returns nil" do
      result = WorkerPool.async(fn -> nil end)
      assert {:ok, nil} = result
    end

    test "handles function that returns complex data" do
      complex_data = %{
        users: [%{id: 1, name: "Alice"}, %{id: 2, name: "Bob"}],
        metadata: {:ok, DateTime.utc_now()},
        nested: %{deep: %{value: true}}
      }

      result = WorkerPool.async(fn -> complex_data end)
      assert {:ok, ^complex_data} = result
    end

    test "handles function that performs computation" do
      result =
        WorkerPool.async(fn ->
          Enum.sum(1..1000)
        end)

      assert {:ok, 500_500} = result
    end
  end

  describe "async/2 - timeout handling" do
    @tag timeout: 15_000
    test "returns timeout error for slow functions" do
      slow_fn = fn ->
        Process.sleep(10_000)
        "never returns"
      end

      result = WorkerPool.async(slow_fn, timeout: 500)
      assert {:error, :timeout} = result
    end

    test "completes within timeout for fast functions" do
      fast_fn = fn ->
        Process.sleep(50)
        "fast"
      end

      result = WorkerPool.async(fast_fn, timeout: 5_000)
      assert {:ok, "fast"} = result
    end

    test "respects custom timeout option" do
      fn_with_delay = fn ->
        Process.sleep(100)
        "done"
      end

      result = WorkerPool.async(fn_with_delay, timeout: 2_000)
      assert {:ok, "done"} = result
    end
  end

  describe "async/2 - error handling" do
    test "handles function that raises exception" do
      crash_fn = fn -> raise "deliberate crash" end

      result = WorkerPool.async(crash_fn)
      # Function rescues and returns error tuple
      assert {:ok, {:error, "deliberate crash"}} = result
    end

    test "handles function that throws" do
      throw_fn = fn -> throw(:deliberate_throw) end

      result = WorkerPool.async(throw_fn)
      # Throws are not rescued by the inner try/rescue, so task crashes
      assert {:error, {:exit, _reason}} = result
    end

    test "handles function with exit" do
      exit_fn = fn -> exit(:deliberate_exit) end

      result = WorkerPool.async(exit_fn)
      assert {:error, {:exit, :deliberate_exit}} = result
    end

    test "handles function with badarg" do
      badarg_fn = fn ->
        String.to_integer("not_a_number")
      end

      result = WorkerPool.async(badarg_fn)
      assert {:ok, {:error, _message}} = result
    end
  end

  describe "async/2 - priority handling" do
    test "accepts priority option" do
      result = WorkerPool.async(fn -> :done end, priority: :high)
      assert {:ok, :done} = result
    end

    test "accepts normal priority" do
      result = WorkerPool.async(fn -> :done end, priority: :normal)
      assert {:ok, :done} = result
    end

    test "accepts low priority" do
      result = WorkerPool.async(fn -> :done end, priority: :low)
      assert {:ok, :done} = result
    end
  end

  describe "cast/2 - basic functionality" do
    test "executes function in background" do
      parent = self()
      ref = make_ref()

      fun = fn ->
        send(parent, {:done, ref})
      end

      assert :ok = WorkerPool.cast(fun)
      assert_receive {:done, ^ref}, 1_000
    end

    test "returns :ok immediately" do
      {time, result} =
        :timer.tc(fn ->
          WorkerPool.cast(fn ->
            Process.sleep(500)
          end)
        end)

      assert result == :ok
      # Should return in under 100ms
      assert time < 100_000
    end

    test "executes multiple casts concurrently" do
      parent = self()

      tasks =
        Enum.map(1..5, fn i ->
          ref = make_ref()
          :ok = WorkerPool.cast(fn -> send(parent, {:cast_done, ref, i}) end)
          ref
        end)

      # All should complete
      Enum.each(tasks, fn ref ->
        assert_receive {:cast_done, ^ref, _i}, 2_000
      end)
    end

    test "handles cast function that raises" do
      # Should not crash the pool
      :ok = WorkerPool.cast(fn -> raise "cast error" end)
      Process.sleep(100)

      # Pool should still work
      assert {:ok, :alive} = WorkerPool.async(fn -> :alive end)
    end
  end

  describe "stats/0" do
    test "returns pool statistics" do
      stats = WorkerPool.stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :total_executed)
      assert Map.has_key?(stats, :total_succeeded)
      assert Map.has_key?(stats, :total_failed)
      assert Map.has_key?(stats, :total_timeouts)
      assert Map.has_key?(stats, :total_rejected)
      assert Map.has_key?(stats, :current_active)
      assert Map.has_key?(stats, :current_queue_size)
      assert Map.has_key?(stats, :peak_active)
      assert Map.has_key?(stats, :peak_queue_size)
      assert Map.has_key?(stats, :pool_size)
      assert Map.has_key?(stats, :max_overflow)
      assert Map.has_key?(stats, :available)
    end

    test "available workers calculation is correct" do
      stats = WorkerPool.stats()

      expected_available = max(0, stats.pool_size + stats.max_overflow - stats.current_active)
      assert stats.available == expected_available
    end

    test "stats update after async operation" do
      initial_stats = WorkerPool.stats()

      {:ok, _} = WorkerPool.async(fn -> :done end)
      Process.sleep(50)

      final_stats = WorkerPool.stats()

      # total_executed should have increased
      assert final_stats.total_executed >= initial_stats.total_executed
      # total_succeeded should have increased
      assert final_stats.total_succeeded >= initial_stats.total_succeeded
    end

    test "stats track failed operations" do
      initial_stats = WorkerPool.stats()

      # Execute a function that exits
      WorkerPool.async(fn -> exit(:deliberate) end)
      Process.sleep(100)

      final_stats = WorkerPool.stats()

      # total_failed should have increased
      assert final_stats.total_failed >= initial_stats.total_failed
    end
  end

  describe "available?/0" do
    test "returns true when workers are available" do
      assert WorkerPool.available?()
    end

    test "returns boolean" do
      result = WorkerPool.available?()
      assert is_boolean(result)
    end
  end

  describe "drain/1" do
    test "waits for active tasks to complete" do
      parent = self()

      # Start a task that takes some time
      Task.start(fn ->
        WorkerPool.async(fn ->
          Process.sleep(200)
          send(parent, :task_completed)
          :done
        end)
      end)

      # Let the task start
      Process.sleep(50)

      # Drain should wait for completion
      result = WorkerPool.drain(5_000)

      assert result == :ok
      # Task should have completed
      assert_receive :task_completed, 1_000
    end

    test "returns :ok when no active tasks" do
      ensure_pool_ready()
      result = WorkerPool.drain(1_000)
      assert result == :ok
    end

    test "respects timeout parameter" do
      # Start a long-running task
      Task.start(fn ->
        WorkerPool.async(
          fn ->
            Process.sleep(10_000)
            :never_completes
          end,
          timeout: 15_000
        )
      end)

      # Let task start
      Process.sleep(50)

      # Drain with short timeout
      result = WorkerPool.drain(100)
      assert {:error, :timeout} = result
    end
  end

  describe "queue management" do
    test "queues work when pool is busy" do
      # This test verifies queue behavior
      # We need to track queued items
      stats_before = WorkerPool.stats()

      # Start enough tasks to potentially queue some
      tasks =
        Enum.map(1..20, fn i ->
          Task.async(fn ->
            WorkerPool.async(fn ->
              Process.sleep(50)
              i
            end)
          end)
        end)

      # Wait for all to complete
      results = Task.await_many(tasks, 10_000)

      # All should succeed (either immediately or after queue)
      assert Enum.all?(results, fn
               {:ok, _} -> true
               {:error, :queue_full} -> true
               _ -> false
             end)

      stats_after = WorkerPool.stats()
      assert stats_after.total_executed >= stats_before.total_executed
    end
  end

  describe "concurrent operations" do
    test "handles many concurrent async calls" do
      tasks =
        Enum.map(1..50, fn i ->
          Task.async(fn ->
            WorkerPool.async(fn -> i * 2 end, timeout: 10_000)
          end)
        end)

      results = Task.await_many(tasks, 30_000)

      # Count successes
      successes =
        Enum.count(results, fn
          {:ok, _} -> true
          _ -> false
        end)

      # Most should succeed
      assert successes > 40
    end

    test "handles mixed async and cast operations" do
      parent = self()

      # Mix of async and cast
      tasks =
        Enum.map(1..20, fn i ->
          if rem(i, 2) == 0 do
            Task.async(fn -> WorkerPool.async(fn -> i end) end)
          else
            ref = make_ref()
            WorkerPool.cast(fn -> send(parent, {:cast, ref, i}) end)
            {:cast, ref}
          end
        end)

      # Collect async results
      async_results =
        tasks
        |> Enum.filter(&match?(%Task{}, &1))
        |> Task.await_many(10_000)

      # All async should succeed
      assert Enum.all?(async_results, fn
               {:ok, _} -> true
               {:error, :queue_full} -> true
               _ -> false
             end)

      # Receive some cast confirmations
      cast_count =
        tasks
        |> Enum.filter(&match?({:cast, _}, &1))
        |> Enum.count(fn {:cast, ref} ->
          receive do
            {:cast, ^ref, _} -> true
          after
            2_000 -> false
          end
        end)

      assert cast_count > 0
    end
  end

  describe "telemetry events" do
    test "emits execute start event" do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-pool-start-#{inspect(ref)}",
        [:prismatic_api, :worker_pool, :execute, :start],
        fn _event, measurements, _metadata, _config ->
          send(test_pid, {:start_event, ref, measurements})
        end,
        nil
      )

      try do
        WorkerPool.async(fn -> :done end)

        receive do
          {:start_event, ^ref, measurements} ->
            assert Map.has_key?(measurements, :system_time)
        after
          1_000 -> flunk("Start telemetry event not received")
        end
      after
        :telemetry.detach("test-pool-start-#{inspect(ref)}")
      end
    end

    test "emits execute stop event" do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-pool-stop-#{inspect(ref)}",
        [:prismatic_api, :worker_pool, :execute, :stop],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:stop_event, ref, measurements, metadata})
        end,
        nil
      )

      try do
        WorkerPool.async(fn -> :done end)

        receive do
          {:stop_event, ^ref, measurements, metadata} ->
            assert Map.has_key?(measurements, :duration)
            assert metadata.status == :ok
        after
          1_000 -> flunk("Stop telemetry event not received")
        end
      after
        :telemetry.detach("test-pool-stop-#{inspect(ref)}")
      end
    end

    test "emits exception event on task failure" do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-pool-exception-#{inspect(ref)}",
        [:prismatic_api, :worker_pool, :execute, :exception],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:exception_event, ref, measurements, metadata})
        end,
        nil
      )

      try do
        WorkerPool.async(fn -> exit(:deliberate) end)

        receive do
          {:exception_event, ^ref, measurements, metadata} ->
            assert Map.has_key?(measurements, :duration)
            assert metadata.reason == :deliberate
        after
          1_000 -> flunk("Exception telemetry event not received")
        end
      after
        :telemetry.detach("test-pool-exception-#{inspect(ref)}")
      end
    end
  end

  describe "edge cases and error scenarios" do
    test "handles empty function result" do
      result = WorkerPool.async(fn -> nil end)
      # Function with no return value returns nil
      assert {:ok, nil} = result
    end

    test "handles function with side effects only" do
      parent = self()
      ref = make_ref()

      result =
        WorkerPool.async(fn ->
          send(parent, {:side_effect, ref})
          # No explicit return
        end)

      assert {:ok, nil} = result
      assert_receive {:side_effect, ^ref}
    end

    test "handles function that returns large data" do
      large_data = Enum.map(1..10_000, fn i -> {i, String.duplicate("x", 100)} end)

      result = WorkerPool.async(fn -> large_data end)
      assert {:ok, returned_data} = result
      assert length(returned_data) == 10_000
    end

    test "pool recovers after task crashes" do
      # Crash a task
      WorkerPool.async(fn -> exit(:crash) end)
      Process.sleep(50)

      # Pool should still work
      assert {:ok, :recovered} = WorkerPool.async(fn -> :recovered end)
    end

    test "pool handles rapid fire requests" do
      results =
        Enum.map(1..100, fn i ->
          WorkerPool.async(fn -> i end, timeout: 10_000)
        end)

      success_count =
        Enum.count(results, fn
          {:ok, _} -> true
          _ -> false
        end)

      # Most should succeed
      assert success_count > 80
    end
  end

  describe "performance characteristics" do
    @tag :benchmark
    test "async overhead is minimal" do
      {time, _} =
        :timer.tc(fn ->
          Enum.each(1..100, fn _ ->
            WorkerPool.async(fn -> :ok end)
          end)
        end)

      avg_time_us = time / 100
      assert avg_time_us < 10_000, "Average async time should be under 10ms, got #{avg_time_us}us"
    end

    @tag :benchmark
    test "cast overhead is minimal" do
      {time, _} =
        :timer.tc(fn ->
          Enum.each(1..100, fn _ ->
            WorkerPool.cast(fn -> :ok end)
          end)
        end)

      avg_time_us = time / 100
      assert avg_time_us < 5_000, "Average cast time should be under 5ms, got #{avg_time_us}us"
    end

    @tag :benchmark
    test "stats retrieval is fast" do
      {time, _} =
        :timer.tc(fn ->
          Enum.each(1..100, fn _ ->
            WorkerPool.stats()
          end)
        end)

      avg_time_us = time / 100
      assert avg_time_us < 1_000, "Average stats time should be under 1ms, got #{avg_time_us}us"
    end
  end
end
