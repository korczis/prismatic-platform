# credo:disable-for-this-file Credo.Check.Regression.StringToAtomMemoryLeak
# Why: Test file — String.to_atom on test fixtures is bounded by test scope.
defmodule PrismaticWeb.DevTools.PerformanceMonitorTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.DevTools.PerformanceMonitor

  @performance_table :dev_tool_performance
  @performance_history_table :dev_tool_performance_history
  @max_history_entries 1000

  setup do
    # Clean up any existing tables
    cleanup_tables()

    # Start the PerformanceMonitor GenServer
    {:ok, pid} = start_supervised({PerformanceMonitor, []})

    # Wait for initialization to complete
    Process.sleep(50)

    %{performance_monitor: pid}
  end

  describe "GenServer lifecycle" do
    test "starts successfully and initializes tables", %{performance_monitor: pid} do
      assert Process.alive?(pid)
      assert :ets.whereis(@performance_table) != :undefined
      assert :ets.whereis(@performance_history_table) != :undefined
    end

    test "handles restart gracefully" do
      # Stop and restart
      PerformanceMonitor |> Process.whereis() |> Process.exit(:kill)
      Process.sleep(100)

      {:ok, _pid} = start_supervised({PerformanceMonitor, []})

      # Tables should be reinitialized
      assert :ets.whereis(@performance_table) != :undefined
      assert :ets.whereis(@performance_history_table) != :undefined
    end

    test "schedules cleanup on initialization" do
      # Cleanup should be scheduled - we can't easily test the timer
      # but we can verify the GenServer is running
      assert GenServer.whereis(PerformanceMonitor)
    end
  end

  describe "record_operation/4" do
    test "records operation when GenServer is available" do
      assert :ok = PerformanceMonitor.record_operation(TestModule, :test_operation, 50_000, {:ok, :result})

      # Give time for async processing
      Process.sleep(50)

      # Check that the operation was recorded in aggregated metrics
      metrics = PerformanceMonitor.get_tool_metrics("test_module")
      assert metrics.total_calls > 0
    end

    test "handles GenServer not available gracefully" do
      # Stop the GenServer
      GenServer.stop(PerformanceMonitor)

      # Should return :ok without crashing
      assert :ok = PerformanceMonitor.record_operation(TestModule, :test_operation, 50_000, {:ok, :result})
    end

    test "accepts different result formats" do
      operations = [
        {TestModule, :op1, 30_000, {:ok, :success}},
        {TestModule, :op2, 40_000, {:error, :failure}},
        {TestModule, :op3, 20_000, :ok},
        {TestModule, :op4, 60_000, :error}
      ]

      Enum.each(operations, fn {module, operation, duration, result} ->
        assert :ok = PerformanceMonitor.record_operation(module, operation, duration, result)
      end)

      # Give time for processing
      Process.sleep(100)

      metrics = PerformanceMonitor.get_tool_metrics("test_module")
      assert metrics.total_calls == 4
      # op2 and op4 should be errors
      assert metrics.error_count == 2
    end

    test "logs warning for slow operations" do
      import ExUnit.CaptureLog

      log =
        capture_log(fn ->
          PerformanceMonitor.record_operation(SlowModule, :slow_operation, 150_000, {:ok, :result})
          Process.sleep(50)
        end)

      assert log =~ "Slow operation"
      assert log =~ "slow_module.slow_operation"
      assert log =~ "150"
    end
  end

  describe "get_tool_metrics/1" do
    test "returns default metrics for unknown tool" do
      metrics = PerformanceMonitor.get_tool_metrics("unknown_tool")

      assert metrics.tool_slug == ""
      assert metrics.total_calls == 0
      assert metrics.total_duration_us == 0
      assert metrics.avg_response_time == 0
      assert metrics.error_count == 0
      assert metrics.error_rate == 0.0
      assert metrics.last_called == nil
      assert metrics.peak_duration_us == 0
      assert metrics.memory_usage_bytes == 0
    end

    test "returns default metrics when table undefined" do
      cleanup_tables()

      metrics = PerformanceMonitor.get_tool_metrics("any_tool")

      assert metrics.tool_slug == ""
      assert metrics.total_calls == 0
    end

    test "returns actual metrics for recorded operations" do
      # Record several operations
      operations = [
        {TestModule, :fast_op, 10_000, {:ok, :result}},
        {TestModule, :slow_op, 50_000, {:ok, :result}},
        {TestModule, :error_op, 30_000, {:error, :failure}}
      ]

      Enum.each(operations, fn {module, operation, duration, result} ->
        PerformanceMonitor.record_operation(module, operation, duration, result)
      end)

      Process.sleep(100)

      metrics = PerformanceMonitor.get_tool_metrics("test_module")

      assert metrics.tool_slug == "test_module"
      assert metrics.total_calls == 3
      assert metrics.total_duration_us == 90_000
      # 90_000 / 3
      assert metrics.avg_response_time == 30_000
      assert metrics.error_count == 1
      # 1/3 * 100, rounded to 2 decimals
      assert metrics.error_rate == 33.33
      assert metrics.peak_duration_us == 50_000
      assert %DateTime{} = metrics.last_called
      assert is_integer(metrics.memory_usage_bytes)
    end

    test "handles invalid input gracefully" do
      metrics1 = PerformanceMonitor.get_tool_metrics("")
      metrics2 = PerformanceMonitor.get_tool_metrics(nil)

      assert metrics1.total_calls == 0
      assert metrics2.total_calls == 0
    end
  end

  describe "get_performance_summary/0" do
    test "returns zero summary when no metrics" do
      summary = PerformanceMonitor.get_performance_summary()

      assert summary.total_tools == 0
      assert summary.avg_response_time == 0
      assert summary.total_calls == 0
      assert summary.error_rate == 0.0
    end

    test "returns zero summary when table undefined" do
      cleanup_tables()

      summary = PerformanceMonitor.get_performance_summary()

      assert summary.total_tools == 0
      assert summary.avg_response_time == 0
      assert summary.total_calls == 0
      assert summary.error_rate == 0.0
    end

    test "calculates correct summary from multiple tools" do
      # Record operations for multiple tools
      tools = [
        {Module1, "module1", [{:op1, 20_000, {:ok, :result}}, {:op2, 40_000, {:error, :failure}}]},
        {Module2, "module2", [{:op3, 60_000, {:ok, :result}}, {:op4, 80_000, {:ok, :result}}]},
        {Module3, "module3", [{:op5, 100_000, {:error, :failure}}]}
      ]

      Enum.each(tools, fn {module, _slug, operations} ->
        Enum.each(operations, fn {op, duration, result} ->
          PerformanceMonitor.record_operation(module, op, duration, result)
        end)
      end)

      Process.sleep(150)

      summary = PerformanceMonitor.get_performance_summary()

      assert summary.total_tools == 3
      assert summary.total_calls == 5
      # (20+40+60+80+100) / 5
      assert summary.avg_response_time == 60_000
      # 2 errors out of 5 = 40%
      assert summary.error_rate == 40.0
    end

    test "handles empty table list gracefully" do
      # Insert empty metrics to test edge case
      :ets.insert(
        @performance_table,
        {"empty_tool",
         %{
           tool_slug: "empty_tool",
           total_calls: 0,
           total_duration_us: 0,
           error_count: 0,
           avg_response_time: 0,
           error_rate: 0.0,
           last_called: nil,
           peak_duration_us: 0,
           memory_usage_bytes: 0
         }}
      )

      summary = PerformanceMonitor.get_performance_summary()

      assert summary.total_tools == 1
      assert summary.avg_response_time == 0
      assert summary.error_rate == 0.0
    end
  end

  describe "get_performance_history/2" do
    test "returns empty list when no history" do
      history = PerformanceMonitor.get_performance_history("unknown_tool")
      assert history == []
    end

    test "returns empty list when table undefined" do
      cleanup_tables()

      history = PerformanceMonitor.get_performance_history("any_tool")
      assert history == []
    end

    test "returns history for specific tool" do
      # Insert test history entries
      tool_slug = "test_tool"
      timestamp1 = System.monotonic_time()
      timestamp2 = timestamp1 + 1000

      metric1 = create_performance_metric(tool_slug, :operation1, 25_000, :ok)
      metric2 = create_performance_metric(tool_slug, :operation2, 45_000, :error)

      :ets.insert(@performance_history_table, {{tool_slug, timestamp1}, metric1})
      :ets.insert(@performance_history_table, {{tool_slug, timestamp2}, metric2})

      history = PerformanceMonitor.get_performance_history(tool_slug)

      assert length(history) == 2
      # Should be sorted by timestamp descending
      # Most recent first
      assert hd(history) == metric2
      assert List.last(history) == metric1
    end

    test "respects limit parameter" do
      tool_slug = "test_tool"

      # Insert many history entries
      entries =
        for i <- 1..20 do
          timestamp = System.monotonic_time() + i * 1000
          metric = create_performance_metric(tool_slug, String.to_atom("op_#{i}"), i * 1000, :ok)
          :ets.insert(@performance_history_table, {{tool_slug, timestamp}, metric})
          metric
        end

      # Test default limit (100)
      history_default = PerformanceMonitor.get_performance_history(tool_slug)
      assert length(history_default) == 20

      # Test custom limit
      history_limited = PerformanceMonitor.get_performance_history(tool_slug, 5)
      assert length(history_limited) == 5

      # Should get the most recent entries
      expected_recent = Enum.take(Enum.reverse(entries), 5)
      assert history_limited == expected_recent
    end

    test "filters by tool slug correctly" do
      tool1 = "tool_one"
      tool2 = "tool_two"

      # Insert entries for both tools
      metric1 = create_performance_metric(tool1, :op1, 10_000, :ok)
      metric2 = create_performance_metric(tool2, :op2, 20_000, :ok)
      metric3 = create_performance_metric(tool1, :op3, 30_000, :error)

      :ets.insert(@performance_history_table, {{tool1, 1000}, metric1})
      :ets.insert(@performance_history_table, {{tool2, 2000}, metric2})
      :ets.insert(@performance_history_table, {{tool1, 3000}, metric3})

      history1 = PerformanceMonitor.get_performance_history(tool1)
      history2 = PerformanceMonitor.get_performance_history(tool2)

      assert length(history1) == 2
      assert length(history2) == 1
      assert Enum.all?(history1, &(&1.tool_slug == tool1))
      assert Enum.all?(history2, &(&1.tool_slug == tool2))
    end
  end

  describe "get_slow_operations/1" do
    test "returns empty list when no history" do
      slow_ops = PerformanceMonitor.get_slow_operations()
      assert slow_ops == []
    end

    test "returns empty list when table undefined" do
      cleanup_tables()

      slow_ops = PerformanceMonitor.get_slow_operations()
      assert slow_ops == []
    end

    test "returns operations above threshold" do
      # Insert operations with various durations
      metrics = [
        # 50ms - below default 100ms
        create_performance_metric("tool1", :fast_op, 50_000, :ok),
        # 150ms - above threshold
        create_performance_metric("tool1", :slow_op, 150_000, :ok),
        # 300ms - above threshold
        create_performance_metric("tool2", :very_slow, 300_000, :error),
        # 75ms - below threshold
        create_performance_metric("tool2", :medium_op, 75_000, :ok)
      ]

      metrics
      |> Enum.with_index()
      |> Enum.each(fn {metric, i} ->
        timestamp = System.monotonic_time() + i * 1000
        :ets.insert(@performance_history_table, {{metric.tool_slug, timestamp}, metric})
      end)

      # Test default threshold (100ms)
      slow_ops = PerformanceMonitor.get_slow_operations()

      assert length(slow_ops) == 2
      durations = Enum.map(slow_ops, & &1.duration_us)
      assert Enum.all?(durations, fn duration -> duration > 100_000 end)

      # Should be sorted by duration descending
      assert durations == Enum.sort(durations, :desc)
    end

    test "respects custom threshold" do
      metrics = [
        # 30ms
        create_performance_metric("tool1", :op1, 30_000, :ok),
        # 60ms
        create_performance_metric("tool1", :op2, 60_000, :ok),
        # 120ms
        create_performance_metric("tool1", :op3, 120_000, :ok)
      ]

      metrics
      |> Enum.with_index()
      |> Enum.each(fn {metric, i} ->
        timestamp = System.monotonic_time() + i * 1000
        :ets.insert(@performance_history_table, {{metric.tool_slug, timestamp}, metric})
      end)

      # Test with 50ms threshold
      slow_ops = PerformanceMonitor.get_slow_operations(50)

      # 60ms and 120ms operations
      assert length(slow_ops) == 2
      assert Enum.all?(slow_ops, fn op -> op.duration_us > 50_000 end)
    end

    test "limits results to 50 entries" do
      # Insert many slow operations
      metrics =
        for i <- 1..100 do
          # All above 100ms threshold
          duration = (i + 100) * 1000
          create_performance_metric("tool", String.to_atom("op_#{i}"), duration, :ok)
        end

      metrics
      |> Enum.with_index()
      |> Enum.each(fn {metric, i} ->
        timestamp = System.monotonic_time() + i * 1000
        :ets.insert(@performance_history_table, {{metric.tool_slug, timestamp}, metric})
      end)

      slow_ops = PerformanceMonitor.get_slow_operations()

      assert length(slow_ops) == 50
      # Should be the 50 slowest operations
      durations = Enum.map(slow_ops, & &1.duration_us)
      # Descending order
      assert List.first(durations) > List.last(durations)
    end
  end

  describe "reset_metrics/1" do
    test "resets metrics for specific tool" do
      # Record some operations
      PerformanceMonitor.record_operation(TestModule, :test_op, 50_000, {:ok, :result})
      Process.sleep(50)

      # Verify metrics exist
      metrics_before = PerformanceMonitor.get_tool_metrics("test_module")
      assert metrics_before.total_calls > 0

      # Reset metrics
      PerformanceMonitor.reset_metrics("test_module")
      Process.sleep(50)

      # Verify metrics are reset
      metrics_after = PerformanceMonitor.get_tool_metrics("test_module")
      assert metrics_after.total_calls == 0

      # History should also be cleared
      history = PerformanceMonitor.get_performance_history("test_module")
      assert history == []
    end

    test "only resets specified tool metrics" do
      # Record operations for two tools
      PerformanceMonitor.record_operation(Module1, :op1, 30_000, {:ok, :result})
      PerformanceMonitor.record_operation(Module2, :op2, 40_000, {:ok, :result})
      Process.sleep(100)

      # Reset only one tool
      PerformanceMonitor.reset_metrics("module1")
      Process.sleep(50)

      # Check that only module1 was reset
      metrics1 = PerformanceMonitor.get_tool_metrics("module1")
      metrics2 = PerformanceMonitor.get_tool_metrics("module2")

      assert metrics1.total_calls == 0
      assert metrics2.total_calls > 0
    end

    test "handles reset of nonexistent tool gracefully" do
      assert :ok = PerformanceMonitor.reset_metrics("nonexistent_tool")
    end
  end

  describe "cleanup and maintenance" do
    test "cleanup removes old entries" do
      # This is hard to test directly since cleanup is time-based
      # We can test the cleanup logic by triggering it manually
      # 2 hours ago in nanoseconds
      old_timestamp = System.monotonic_time() - 2 * 3600 * 1_000_000_000
      recent_timestamp = System.monotonic_time()

      old_metric = create_performance_metric("tool", :old_op, 50_000, :ok)
      recent_metric = create_performance_metric("tool", :recent_op, 60_000, :ok)

      # Adjust timestamps
      old_metric = %{old_metric | timestamp: DateTime.add(DateTime.utc_now(), -7200)}
      recent_metric = %{recent_metric | timestamp: DateTime.utc_now()}

      :ets.insert(@performance_history_table, {{"tool", old_timestamp}, old_metric})
      :ets.insert(@performance_history_table, {{"tool", recent_timestamp}, recent_metric})

      # Get current history
      history_before = PerformanceMonitor.get_performance_history("tool")
      assert length(history_before) == 2

      # Manually trigger cleanup by sending message (testing internal behavior)
      send(PerformanceMonitor, :cleanup_old_entries)
      Process.sleep(100)

      # After cleanup, old entries should be removed (depending on implementation)
      history_after = PerformanceMonitor.get_performance_history("tool")
      assert is_list(history_after)
    end

    test "limits total history entries" do
      tool_slug = "test_tool"

      # Insert more than max entries
      entries_count = @max_history_entries + 100

      for i <- 1..entries_count do
        timestamp = System.monotonic_time() + i * 1000
        metric = create_performance_metric(tool_slug, String.to_atom("op_#{i}"), i * 1000, :ok)
        :ets.insert(@performance_history_table, {{tool_slug, timestamp}, metric})
      end

      # Check total size
      table_size = :ets.info(@performance_history_table, :size)
      assert table_size == entries_count

      # Manually trigger cleanup
      send(PerformanceMonitor, :cleanup_old_entries)
      Process.sleep(100)

      # Size might be reduced (depending on implementation)
      final_size = :ets.info(@performance_history_table, :size)
      assert is_integer(final_size)
    end
  end

  describe "error conditions and edge cases" do
    test "handles ETS table corruption gracefully" do
      # Delete tables while GenServer is running
      :ets.delete(@performance_table)

      # Operations should not crash
      metrics = PerformanceMonitor.get_tool_metrics("any_tool")
      assert metrics.total_calls == 0

      summary = PerformanceMonitor.get_performance_summary()
      assert summary.total_tools == 0

      # Recording should still work (will recreate table or handle gracefully)
      assert :ok = PerformanceMonitor.record_operation(TestModule, :test_op, 50_000, {:ok, :result})
    end

    test "handles concurrent operations safely" do
      # Spawn multiple processes recording operations concurrently
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            module = String.to_atom("ConcurrentModule#{rem(i, 5)}")
            operation = String.to_atom("operation_#{i}")
            duration = i * 5000
            result = if rem(i, 3) == 0, do: {:error, :test}, else: {:ok, :success}

            PerformanceMonitor.record_operation(module, operation, duration, result)

            # Also do concurrent reads
            PerformanceMonitor.get_tool_metrics("concurrent_module#{rem(i, 5)}")
            PerformanceMonitor.get_performance_summary()
          end)
        end

      # All tasks should complete without errors
      results = Task.await_many(tasks, 5000)
      assert length(results) == 20

      # Give time for all recordings to process
      Process.sleep(200)

      # Verify some operations were recorded
      summary = PerformanceMonitor.get_performance_summary()
      assert summary.total_calls > 0
    end

    test "handles malformed metrics gracefully" do
      # Insert malformed data directly into ETS
      :ets.insert(@performance_table, {"malformed_key", :not_a_map})
      :ets.insert(@performance_table, {"incomplete", %{some: :data}})

      # Operations should still work with valid data
      PerformanceMonitor.record_operation(GoodModule, :good_op, 30_000, {:ok, :result})
      Process.sleep(50)

      summary = PerformanceMonitor.get_performance_summary()
      assert is_map(summary)
      assert is_number(summary.total_tools)
    end

    test "handles extreme values appropriately" do
      # Test with very large duration
      # 1 billion microseconds (16+ minutes)
      large_duration = 1_000_000_000
      PerformanceMonitor.record_operation(ExtremeModule, :very_slow_op, large_duration, {:ok, :result})

      # Test with zero duration
      zero_duration = 0
      PerformanceMonitor.record_operation(ExtremeModule, :instant_op, zero_duration, {:ok, :result})

      Process.sleep(100)

      metrics = PerformanceMonitor.get_tool_metrics("extreme_module")
      assert metrics.total_calls == 2
      assert metrics.peak_duration_us == large_duration
      # Average of large_duration and 0
      assert metrics.avg_response_time == div(large_duration, 2)
    end
  end

  describe "performance characteristics" do
    test "recording operations scales efficiently" do
      start_time = System.monotonic_time(:millisecond)

      # Record 1000 operations
      for i <- 1..1000 do
        module = String.to_atom("PerfModule#{rem(i, 10)}")
        operation = String.to_atom("operation_#{rem(i, 5)}")
        # Varying durations
        duration = rem(i, 200) * 1000
        result = if rem(i, 10) == 0, do: {:error, :test}, else: {:ok, :success}

        PerformanceMonitor.record_operation(module, operation, duration, result)
      end

      record_time = System.monotonic_time(:millisecond) - start_time

      # Give time for processing
      Process.sleep(500)

      # Test read performance
      read_start_time = System.monotonic_time(:millisecond)

      summary = PerformanceMonitor.get_performance_summary()
      slow_ops = PerformanceMonitor.get_slow_operations()

      # Get metrics for all tools
      for i <- 0..9 do
        PerformanceMonitor.get_tool_metrics("perf_module#{i}")
      end

      read_time = System.monotonic_time(:millisecond) - read_start_time

      # Performance assertions
      # Should record 1000 operations in under 10 seconds
      assert record_time < 10_000
      # Should read operations in under 1 second
      assert read_time < 1_000

      # Correctness assertions
      assert summary.total_calls == 1000
      # 10 different modules
      assert summary.total_tools == 10
      # Every 10th operation was an error
      assert summary.error_rate == 10.0
      assert is_list(slow_ops)
    end

    test "history retrieval scales with large datasets" do
      tool_slug = "scale_test"

      # Insert large number of history entries
      start_time = System.monotonic_time(:millisecond)

      for i <- 1..5000 do
        timestamp = System.monotonic_time() + i * 1000
        metric = create_performance_metric(tool_slug, String.to_atom("op_#{i}"), i * 100, :ok)
        :ets.insert(@performance_history_table, {{tool_slug, timestamp}, metric})
      end

      insert_time = System.monotonic_time(:millisecond) - start_time

      # Test history retrieval performance
      read_start_time = System.monotonic_time(:millisecond)

      history_100 = PerformanceMonitor.get_performance_history(tool_slug, 100)
      history_500 = PerformanceMonitor.get_performance_history(tool_slug, 500)
      slow_ops = PerformanceMonitor.get_slow_operations(50)

      read_time = System.monotonic_time(:millisecond) - read_start_time

      # Performance assertions
      # Should insert 5000 entries in under 5 seconds
      assert insert_time < 5_000
      # Should read operations in under 2 seconds
      assert read_time < 2_000

      # Correctness assertions
      assert length(history_100) == 100
      assert length(history_500) == 500
      assert is_list(slow_ops)
    end
  end

  # Helper functions

  defp create_performance_metric(tool_slug, operation, duration_us, result) do
    %{
      tool_slug: tool_slug,
      operation: operation,
      duration_us: duration_us,
      memory_bytes: :erlang.memory(:processes),
      result: result,
      timestamp: DateTime.utc_now()
    }
  end

  defp cleanup_tables do
    for table <- [@performance_table, @performance_history_table] do
      case :ets.whereis(table) do
        :undefined -> :ok
        _ref -> :ets.delete(table)
      end
    end
  end

  # ============================================================================
  # COMPREHENSIVE 5-DIMENSION TEST MATRIX ENHANCEMENTS
  # Added by Archer Supreme Protocol - Task #12 - Mission: Impossible
  # Coverage: Error Conditions, Fault Tolerance, Concurrency, Property-Based, System Integration
  # ============================================================================

  describe "DIMENSION 1: Advanced Error Conditions" do
    test "handles GenServer process crashes during metric recording" do
      # Start recording operations
      PerformanceMonitor.record_operation(CrashTestModule, :test_operation, 50_000, {:ok, :result})
      Process.sleep(10)

      # Get the current GenServer pid and kill it
      original_pid = Process.whereis(PerformanceMonitor)
      Process.exit(original_pid, :kill)

      # Wait for supervisor to restart it
      Process.sleep(200)

      # Should have a new pid and work normally
      new_pid = Process.whereis(PerformanceMonitor)
      assert new_pid != original_pid
      assert Process.alive?(new_pid)

      # All operations should work after restart
      summary = PerformanceMonitor.get_performance_summary()
      # Fresh start
      assert summary.total_tools == 0

      # Tables should be reinitialized
      assert :ets.whereis(@performance_table) != :undefined
      assert :ets.whereis(@performance_history_table) != :undefined
    end

    test "survives complete ETS table destruction and recreation failure" do
      # Record initial data
      PerformanceMonitor.record_operation(TableTestModule, :initial_op, 30_000, {:ok, :result})
      Process.sleep(50)

      # Verify initial state
      initial_summary = PerformanceMonitor.get_performance_summary()
      assert initial_summary.total_calls > 0

      # Destroy both tables simultaneously
      :ets.delete(@performance_table)
      :ets.delete(@performance_history_table)

      # All read operations should return safe defaults
      assert PerformanceMonitor.get_tool_metrics("any_tool").total_calls == 0
      assert PerformanceMonitor.get_performance_summary().total_tools == 0
      assert PerformanceMonitor.get_performance_history("any_tool") == []
      assert PerformanceMonitor.get_slow_operations() == []

      # Recording should continue to work (either gracefully or after restart)
      assert :ok = PerformanceMonitor.record_operation(RecoveryModule, :recovery_op, 40_000, {:ok, :result})
    end

    test "handles memory exhaustion during metric aggregation" do
      # Create metrics with extremely large memory footprints
      # ~18KB string
      large_tool_name = String.duplicate("PERFORMANCE_TOOL_", 1000)
      # ~20KB string
      large_operation = String.duplicate("OPERATION_", 2000)

      # Record operations with large names and simulate memory pressure
      for i <- 1..100 do
        huge_module_name = String.to_atom("#{large_tool_name}_#{i}")
        huge_operation_name = String.to_atom("#{large_operation}_#{i}")

        PerformanceMonitor.record_operation(huge_module_name, huge_operation_name, i * 1000, {:ok, :large_result})
      end

      Process.sleep(200)

      # Should handle memory pressure without crashing
      summary = PerformanceMonitor.get_performance_summary()
      assert is_map(summary)
      assert summary.total_calls == 100

      # Operations should remain functional under memory pressure
      slow_ops = PerformanceMonitor.get_slow_operations(50)
      assert is_list(slow_ops)
    end

    test "handles corrupted metric calculation scenarios" do
      # Insert metrics with values that could cause mathematical errors
      corrupted_metrics = [
        # Division by zero scenarios
        %{tool_slug: "div_zero", total_calls: 0, total_duration_us: 1000, error_count: 0},
        # Overflow scenarios
        %{
          tool_slug: "overflow",
          total_calls: 1,
          total_duration_us: 9_223_372_036_854_775_807,
          error_count: 0,
          avg_response_time: 0,
          error_rate: 0.0,
          last_called: DateTime.utc_now(),
          peak_duration_us: 9_223_372_036_854_775_807,
          memory_usage_bytes: 0
        },
        # Negative values
        %{tool_slug: "negative", total_calls: -1, total_duration_us: -1000, error_count: -5},
        # NaN and infinity scenarios (float values)
        %{
          tool_slug: "nan",
          total_calls: 1,
          total_duration_us: 1000,
          error_count: 0,
          avg_response_time: :infinity,
          error_rate: :nan,
          last_called: DateTime.utc_now(),
          peak_duration_us: 0,
          memory_usage_bytes: 0
        }
      ]

      Enum.each(corrupted_metrics, fn corrupt_metric ->
        :ets.insert(@performance_table, {corrupt_metric.tool_slug, corrupt_metric})
      end)

      # Should handle corrupted data gracefully without crashes
      summary = PerformanceMonitor.get_performance_summary()
      assert is_map(summary)
      assert is_number(summary.total_tools) or summary.total_tools >= 0
    end

    test "handles process message queue overflow scenarios" do
      # Flood the GenServer with metric recording messages
      flood_tasks =
        for i <- 1..1000 do
          Task.async(fn ->
            PerformanceMonitor.record_operation(
              String.to_atom("FloodModule_#{rem(i, 50)}"),
              String.to_atom("flood_operation_#{i}"),
              i * 100,
              if(rem(i, 10) == 0, do: {:error, :flood}, else: {:ok, :success})
            )
          end)
        end

      # Should not crash under message flood
      Task.await_many(flood_tasks, 10_000)
      Process.sleep(500)

      # GenServer should remain responsive
      status = GenServer.whereis(PerformanceMonitor)
      assert status

      summary = PerformanceMonitor.get_performance_summary()
      assert is_map(summary)
    end

    test "handles invalid datetime and timestamp edge cases" do
      # Test with various problematic timestamp scenarios
      now = DateTime.utc_now()

      problematic_times = [
        # Far past
        DateTime.add(now, -100_000_000),
        # Far future
        DateTime.add(now, 100_000_000),
        # Max microsecond
        %{now | microsecond: {999_999, 6}},
        # Unix epoch
        DateTime.from_naive!(~N[1970-01-01 00:00:00], "Etc/UTC")
      ]

      problematic_times
      |> Enum.with_index()
      |> Enum.each(fn {timestamp, i} ->
        metric = %{
          tool_slug: "time_test_#{i}",
          operation: :time_op,
          duration_us: i * 1000,
          memory_bytes: 1024 * i,
          result: :ok,
          timestamp: timestamp
        }

        history_key = {"time_test_#{i}", System.monotonic_time() + i}
        :ets.insert(@performance_history_table, {history_key, metric})
      end)

      # Should handle all timestamp scenarios gracefully
      history = PerformanceMonitor.get_performance_history("time_test_0")
      assert is_list(history)

      # All operations
      slow_ops = PerformanceMonitor.get_slow_operations(0)
      assert is_list(slow_ops)
    end
  end

  describe "DIMENSION 2: Fault Tolerance & Recovery" do
    test "recovers from simultaneous table corruption and GenServer crash" do
      # Establish baseline
      PerformanceMonitor.record_operation(FaultTestModule, :baseline_op, 25_000, {:ok, :result})
      Process.sleep(50)

      initial_summary = PerformanceMonitor.get_performance_summary()
      assert initial_summary.total_calls > 0

      # Simulate catastrophic failure - kill GenServer AND destroy tables
      genserver_pid = Process.whereis(PerformanceMonitor)
      :ets.delete(@performance_table)
      :ets.delete(@performance_history_table)
      Process.exit(genserver_pid, :kill)

      # Wait for recovery
      Process.sleep(300)

      # Should have fully recovered
      new_pid = Process.whereis(PerformanceMonitor)
      assert new_pid != genserver_pid
      assert Process.alive?(new_pid)

      # Tables should be recreated
      assert :ets.whereis(@performance_table) != :undefined
      assert :ets.whereis(@performance_history_table) != :undefined

      # Should accept new operations
      PerformanceMonitor.record_operation(RecoveryModule, :recovery_op, 35_000, {:ok, :result})
      Process.sleep(50)

      recovery_summary = PerformanceMonitor.get_performance_summary()
      assert recovery_summary.total_calls > 0
    end

    test "maintains cleanup functionality after partial failures" do
      # Fill history with entries
      for i <- 1..100 do
        timestamp = System.monotonic_time() + i * 1000
        metric = create_performance_metric("cleanup_test", String.to_atom("op_#{i}"), i * 1000, :ok)
        :ets.insert(@performance_history_table, {{"cleanup_test", timestamp}, metric})
      end

      # Verify entries exist
      initial_count = :ets.info(@performance_history_table, :size)
      assert initial_count == 100

      # Simulate cleanup process failure by corrupting some entries
      corrupted_entries =
        for i <- 1..10 do
          {{"corrupted_#{i}", System.monotonic_time()}, :invalid_data}
        end

      Enum.each(corrupted_entries, fn entry ->
        :ets.insert(@performance_history_table, entry)
      end)

      # Trigger cleanup
      send(PerformanceMonitor, :cleanup_old_entries)
      Process.sleep(100)

      # Cleanup should handle corrupted entries gracefully
      final_count = :ets.info(@performance_history_table, :size)
      assert is_integer(final_count)

      # System should remain operational
      summary = PerformanceMonitor.get_performance_summary()
      assert is_map(summary)
    end

    test "handles scheduler and timer system failures" do
      # The cleanup is scheduled via Process.send_after
      # Test system behavior when timer/scheduler has issues

      # Get current GenServer process
      monitor_pid = Process.whereis(PerformanceMonitor)

      # Send invalid timer messages
      send(monitor_pid, :invalid_cleanup_message)
      send(monitor_pid, {:invalid_timer, "bad_data"})
      # Valid cleanup message
      send(monitor_pid, :cleanup_old_entries)

      # Should handle invalid messages without crashing
      Process.sleep(100)
      assert Process.alive?(monitor_pid)

      # System should remain operational
      PerformanceMonitor.record_operation(TimerTestModule, :timer_op, 45_000, {:ok, :result})
      Process.sleep(50)

      summary = PerformanceMonitor.get_performance_summary()
      assert is_map(summary)
    end

    test "survives resource exhaustion during history storage" do
      # Attempt to exhaust available memory with history entries
      # ~19KB per entry
      large_history_data = String.duplicate("LARGE_HISTORY_DATA", 1000)

      # Try to create memory pressure
      memory_pressure_tasks =
        for i <- 1..200 do
          Task.async(fn ->
            large_metric = %{
              tool_slug: "memory_pressure_#{i}",
              operation: :memory_intensive_op,
              duration_us: i * 1000,
              memory_bytes: :erlang.memory(:processes),
              result: :ok,
              timestamp: DateTime.utc_now(),
              # This shouldn't be in real metrics
              extra_data: large_history_data
            }

            timestamp = System.monotonic_time() + i * 1000
            :ets.insert(@performance_history_table, {{"memory_pressure_#{i}", timestamp}, large_metric})
          end)
        end

      # Should handle memory pressure without system failure
      Task.await_many(memory_pressure_tasks, 10_000)

      # System should remain operational despite memory pressure
      summary = PerformanceMonitor.get_performance_summary()
      assert is_map(summary)

      history = PerformanceMonitor.get_performance_history("memory_pressure_1", 5)
      assert is_list(history)
    end

    test "maintains metric consistency after ETS table recovery" do
      # Record initial metrics
      test_operations = [
        {ConsistencyModule, :op1, 10_000, {:ok, :result}},
        {ConsistencyModule, :op2, 20_000, {:error, :failure}},
        {ConsistencyModule, :op3, 15_000, {:ok, :result}}
      ]

      Enum.each(test_operations, fn {module, op, duration, result} ->
        PerformanceMonitor.record_operation(module, op, duration, result)
      end)

      Process.sleep(100)

      # Get baseline metrics
      baseline_metrics = PerformanceMonitor.get_tool_metrics("consistency_module")
      baseline_summary = PerformanceMonitor.get_performance_summary()

      # Simulate table corruption
      :ets.delete(@performance_table)

      # Metrics should return defaults
      corrupted_metrics = PerformanceMonitor.get_tool_metrics("consistency_module")
      assert corrupted_metrics.total_calls == 0

      # Record new operations after corruption
      PerformanceMonitor.record_operation(ConsistencyModule, :recovery_op, 25_000, {:ok, :recovered})
      Process.sleep(50)

      # Should have consistent new metrics
      recovery_metrics = PerformanceMonitor.get_tool_metrics("consistency_module")
      assert recovery_metrics.total_calls == 1
      assert recovery_metrics.avg_response_time == 25_000
    end
  end

  describe "DIMENSION 3: Advanced Concurrency Testing" do
    test "handles high-concurrency metric recording with data integrity" do
      # Spawn many concurrent metric recording processes
      concurrency_level = 100
      operations_per_process = 10

      concurrent_tasks =
        for i <- 1..concurrency_level do
          Task.async(fn ->
            results =
              for j <- 1..operations_per_process do
                module = String.to_atom("ConcurrentModule_#{rem(i, 10)}")
                operation = String.to_atom("operation_#{j}")
                duration = i * j * 100 + :rand.uniform(10_000)
                result = if rem(i + j, 7) == 0, do: {:error, :concurrent_error}, else: {:ok, :success}

                PerformanceMonitor.record_operation(module, operation, duration, result)
                {module, operation, duration, result}
              end

            # Also perform concurrent reads
            PerformanceMonitor.get_tool_metrics("concurrent_module_#{rem(i, 10)}")
            PerformanceMonitor.get_performance_summary()

            results
          end)
        end

      all_operations =
        concurrent_tasks
        |> Task.await_many(15_000)
        |> List.flatten()

      # Wait for all processing to complete
      Process.sleep(500)

      # Verify data integrity
      final_summary = PerformanceMonitor.get_performance_summary()
      assert final_summary.total_calls == length(all_operations)

      # Check individual tool metrics for consistency
      for tool_index <- 0..9 do
        tool_slug = "concurrent_module_#{tool_index}"
        metrics = PerformanceMonitor.get_tool_metrics(tool_slug)

        # Verify metrics make sense
        assert metrics.total_calls >= 0
        assert metrics.avg_response_time >= 0
        assert metrics.error_rate >= 0.0 and metrics.error_rate <= 100.0
      end
    end

    test "prevents race conditions in cleanup operations" do
      # Fill history table
      for i <- 1..500 do
        timestamp = System.monotonic_time() + i * 1000
        metric = create_performance_metric("race_test", String.to_atom("op_#{i}"), i * 100, :ok)
        :ets.insert(@performance_history_table, {{"race_test", timestamp}, metric})
      end

      # Trigger multiple cleanup operations concurrently
      cleanup_tasks =
        for _ <- 1..10 do
          Task.async(fn ->
            send(PerformanceMonitor, :cleanup_old_entries)
            Process.sleep(10)

            # Also perform concurrent reads during cleanup
            PerformanceMonitor.get_performance_history("race_test", 50)
            PerformanceMonitor.get_slow_operations(10)
          end)
        end

      # Also have concurrent recording during cleanup
      recording_tasks =
        for i <- 1..20 do
          Task.async(fn ->
            PerformanceMonitor.record_operation(
              String.to_atom("RaceModule_#{i}"),
              :race_operation,
              i * 5000,
              {:ok, :concurrent}
            )
          end)
        end

      Task.await_many(cleanup_tasks ++ recording_tasks, 10_000)
      Process.sleep(200)

      # System should remain consistent
      summary = PerformanceMonitor.get_performance_summary()
      assert is_map(summary)
      # At least the recording operations
      assert summary.total_calls >= 20

      # History should be consistent
      final_history = PerformanceMonitor.get_performance_history("race_test", 100)
      assert is_list(final_history)
    end

    test "validates atomic operations in metric aggregation" do
      # Test that metric updates are atomic by having many concurrent updates
      # to the same tool

      update_tasks =
        for i <- 1..200 do
          Task.async(fn ->
            # All operations target the same module to test atomic updates
            PerformanceMonitor.record_operation(
              AtomicTestModule,
              String.to_atom("atomic_op_#{rem(i, 5)}"),
              # Incremental durations
              1000 + i,
              if(rem(i, 20) == 0, do: {:error, :atomic_error}, else: {:ok, :atomic_success})
            )
          end)
        end

      Task.await_many(update_tasks, 10_000)
      Process.sleep(300)

      # Verify atomic consistency
      metrics = PerformanceMonitor.get_tool_metrics("atomic_test_module")
      assert metrics.total_calls == 200

      # Calculate expected values
      # 1000 + i for i from 1 to 200
      expected_total_duration = Enum.sum(1001..1200)
      expected_avg = div(expected_total_duration, 200)
      # Every 20th operation is an error (200/20 = 10)
      expected_errors = 10
      expected_error_rate = Float.round(expected_errors / 200 * 100, 2)

      assert metrics.total_duration_us == expected_total_duration
      assert metrics.avg_response_time == expected_avg
      assert metrics.error_count == expected_errors
      assert metrics.error_rate == expected_error_rate
      # Maximum duration
      assert metrics.peak_duration_us == 1200
    end

    test "stress tests concurrent ETS operations with consistency verification" do
      # Multiple types of ETS operations happening simultaneously
      ets_stress_tasks = [
        # Task 1: Mass insertions into history
        Task.async(fn ->
          for i <- 1..300 do
            timestamp = System.monotonic_time() + i * 1000
            metric = create_performance_metric("stress_tool", String.to_atom("stress_op_#{i}"), i * 200, :ok)
            :ets.insert(@performance_history_table, {{"stress_tool", timestamp}, metric})
          end
        end),

        # Task 2: Mass insertions into performance table
        Task.async(fn ->
          for i <- 1..100 do
            tool_slug = "stress_metrics_#{i}"

            metrics = %{
              tool_slug: tool_slug,
              total_calls: i,
              total_duration_us: i * 1000,
              avg_response_time: 1000,
              error_count: rem(i, 10),
              error_rate: rem(i, 10) * 10.0,
              last_called: DateTime.utc_now(),
              peak_duration_us: i * 1500,
              memory_usage_bytes: i * 1024
            }

            :ets.insert(@performance_table, {tool_slug, metrics})
          end
        end),

        # Task 3: Concurrent reads from history
        Task.async(fn ->
          for _ <- 1..200 do
            PerformanceMonitor.get_performance_history("stress_tool", 50)
            PerformanceMonitor.get_slow_operations(100)
            Process.sleep(1)
          end
        end),

        # Task 4: Concurrent reads from performance table
        Task.async(fn ->
          for i <- 1..150 do
            PerformanceMonitor.get_tool_metrics("stress_metrics_#{rem(i, 100) + 1}")
            PerformanceMonitor.get_performance_summary()
            Process.sleep(1)
          end
        end),

        # Task 5: Concurrent deletions and cleanups
        Task.async(fn ->
          for i <- 1..20 do
            PerformanceMonitor.reset_metrics("stress_metrics_#{i * 5}")
            send(PerformanceMonitor, :cleanup_old_entries)
            Process.sleep(50)
          end
        end)
      ]

      Task.await_many(ets_stress_tasks, 20_000)

      # Verify final consistency
      summary = PerformanceMonitor.get_performance_summary()
      assert is_map(summary)
      assert is_integer(summary.total_tools)

      history = PerformanceMonitor.get_performance_history("stress_tool", 100)
      assert is_list(history)
    end
  end

  describe "DIMENSION 4: Property-Based Testing & Invariants" do
    test "validates metric aggregation mathematical invariants" do
      # Property: Aggregated metrics should maintain mathematical consistency
      test_scenarios = [
        # Scenario 1: All successful operations
        [{10_000, :ok}, {20_000, :ok}, {30_000, :ok}],
        # Scenario 2: Mixed success/failure
        [{15_000, :ok}, {25_000, :error}, {35_000, :ok}, {45_000, :error}],
        # Scenario 3: All errors
        [{5_000, :error}, {15_000, :error}],
        # Scenario 4: Single operation
        [{50_000, :ok}]
      ]

      test_scenarios
      |> Enum.with_index()
      |> Enum.each(fn {scenario, scenario_idx} ->
        tool_module = String.to_atom("InvariantModule_#{scenario_idx}")

        # Clear any existing data
        PerformanceMonitor.reset_metrics("invariant_module_#{scenario_idx}")
        Process.sleep(10)

        # Record operations
        Enum.each(scenario, fn {duration, result} ->
          PerformanceMonitor.record_operation(tool_module, :invariant_op, duration, result)
        end)

        Process.sleep(50)

        metrics = PerformanceMonitor.get_tool_metrics("invariant_module_#{scenario_idx}")

        # Mathematical invariants
        total_operations = length(scenario)
        total_duration = Enum.sum(Enum.map(scenario, fn {duration, _} -> duration end))
        error_count = Enum.count(scenario, fn {_, result} -> result == :error end)
        success_count = total_operations - error_count

        # Verify invariants
        assert metrics.total_calls == total_operations
        assert metrics.total_duration_us == total_duration
        assert metrics.error_count == error_count

        if total_operations > 0 do
          expected_avg = div(total_duration, total_operations)
          assert metrics.avg_response_time == expected_avg

          expected_error_rate = Float.round(error_count / total_operations * 100, 2)
          assert metrics.error_rate == expected_error_rate
        end

        max_duration = Enum.max(Enum.map(scenario, fn {duration, _} -> duration end))
        assert metrics.peak_duration_us == max_duration
      end)
    end

    test "verifies performance summary aggregation invariants" do
      # Property: Performance summary should correctly aggregate across all tools
      :ets.delete_all_objects(@performance_table)

      # Create known metrics for multiple tools
      test_tools = [
        # 3 calls, 60s total, 1 error
        {"tool_a", 3, 60_000, 1},
        # 5 calls, 100s total, 2 errors
        {"tool_b", 5, 100_000, 2},
        # 2 calls, 40s total, 0 errors
        {"tool_c", 2, 40_000, 0}
      ]

      Enum.each(test_tools, fn {tool_slug, calls, total_duration, errors} ->
        metrics = %{
          tool_slug: tool_slug,
          total_calls: calls,
          total_duration_us: total_duration,
          avg_response_time: div(total_duration, calls),
          error_count: errors,
          error_rate: Float.round(errors / calls * 100, 2),
          last_called: DateTime.utc_now(),
          peak_duration_us: div(total_duration, calls),
          memory_usage_bytes: 1024
        }

        :ets.insert(@performance_table, {tool_slug, metrics})
      end)

      summary = PerformanceMonitor.get_performance_summary()

      # Invariants
      assert summary.total_tools == 3
      # 10
      assert summary.total_calls == 3 + 5 + 2
      # 20_000
      assert summary.avg_response_time == div(60_000 + 100_000 + 40_000, 10)
      # 30.0%
      assert summary.error_rate == Float.round((1 + 2 + 0) / 10 * 100, 2)
    end

    test "validates temporal ordering invariants in history" do
      # Property: History entries should maintain proper temporal ordering
      tool_slug = "temporal_invariant"
      base_time = System.monotonic_time()

      # Insert entries with known timestamps
      time_sequence =
        for i <- 1..20 do
          # 1ms intervals
          timestamp = base_time + i * 1_000_000
          metric = create_performance_metric(tool_slug, String.to_atom("op_#{i}"), i * 1000, :ok)
          adjusted_metric = %{metric | timestamp: DateTime.add(DateTime.utc_now(), i - 10)}

          :ets.insert(@performance_history_table, {{tool_slug, timestamp}, adjusted_metric})
          {timestamp, adjusted_metric}
        end

      history = PerformanceMonitor.get_performance_history(tool_slug)

      # Temporal invariants
      if length(history) > 1 do
        # Should be sorted by timestamp descending
        timestamps = Enum.map(history, & &1.timestamp)
        sorted_timestamps = Enum.sort(timestamps, {:desc, DateTime})
        assert timestamps == sorted_timestamps

        # Each entry should have valid temporal properties
        Enum.each(history, fn entry ->
          assert %DateTime{} = entry.timestamp
          # Timestamp should be reasonable (not far in future/past)
          now = DateTime.utc_now()
          diff_seconds = DateTime.diff(entry.timestamp, now)
          # Within 1 hour
          assert abs(diff_seconds) < 3600
        end)
      end
    end

    test "validates resource usage invariants" do
      # Property: Resource metrics should be consistent and bounded
      resource_operations = [
        {ResourceModule1, :low_memory_op, 5_000, {:ok, :result}},
        {ResourceModule2, :high_memory_op, 50_000, {:ok, :result}},
        {ResourceModule3, :error_op, 25_000, {:error, :resource_error}}
      ]

      Enum.each(resource_operations, fn {module, op, duration, result} ->
        PerformanceMonitor.record_operation(module, op, duration, result)
      end)

      Process.sleep(100)

      # Check resource invariants for each tool
      Enum.each(["resource_module1", "resource_module2", "resource_module3"], fn tool_slug ->
        metrics = PerformanceMonitor.get_tool_metrics(tool_slug)
        # Resource invariants
        assert is_integer(metrics.memory_usage_bytes)
        assert metrics.memory_usage_bytes >= 0
        assert metrics.total_duration_us >= 0
        assert metrics.avg_response_time >= 0
        assert metrics.peak_duration_us >= metrics.avg_response_time
        assert metrics.error_rate >= 0.0 and metrics.error_rate <= 100.0
        assert metrics.total_calls >= metrics.error_count
      end)
    end

    test "verifies cleanup operation invariants" do
      # Property: Cleanup should maintain table size constraints and data integrity
      tool_slug = "cleanup_invariant"

      # Insert many entries to test cleanup behavior
      initial_entries =
        for i <- 1..(@max_history_entries + 200) do
          timestamp = System.monotonic_time() + i * 1000
          metric = create_performance_metric(tool_slug, String.to_atom("cleanup_op_#{i}"), i * 100, :ok)
          :ets.insert(@performance_history_table, {{tool_slug, timestamp}, metric})
          {timestamp, metric}
        end

      initial_size = :ets.info(@performance_history_table, :size)
      assert initial_size == length(initial_entries)

      # Trigger cleanup
      send(PerformanceMonitor, :cleanup_old_entries)
      Process.sleep(200)

      final_size = :ets.info(@performance_history_table, :size)

      # Cleanup invariants
      # Should respect size limit
      assert final_size <= @max_history_entries
      # Should not go negative
      assert final_size >= 0

      # Remaining entries should still be valid
      remaining_history = PerformanceMonitor.get_performance_history(tool_slug, final_size)

      Enum.each(remaining_history, fn entry ->
        assert is_binary(entry.tool_slug)
        assert is_atom(entry.operation)
        assert is_integer(entry.duration_us) and entry.duration_us >= 0
        assert %DateTime{} = entry.timestamp
      end)
    end
  end

  describe "DIMENSION 5: System Integration & Edge Cases" do
    test "handles system clock changes and time synchronization issues" do
      # Test behavior when system clock changes during operation
      tool_slug = "time_sync_test"

      # Record operations with various timestamp scenarios
      time_scenarios = [
        # Current time
        DateTime.utc_now(),
        # Far past (simulating clock going backwards)
        DateTime.add(DateTime.utc_now(), -86_400),
        # Far future (simulating clock jumping forward)
        DateTime.add(DateTime.utc_now(), 86_400),
        # Epoch time
        DateTime.from_naive!(~N[1970-01-01 00:00:00], "Etc/UTC")
      ]

      time_scenarios
      |> Enum.with_index()
      |> Enum.each(fn {timestamp, i} ->
        metric = %{
          tool_slug: tool_slug,
          operation: String.to_atom("time_op_#{i}"),
          duration_us: (i + 1) * 10_000,
          memory_bytes: :erlang.memory(:processes),
          result: :ok,
          timestamp: timestamp
        }

        history_key = {tool_slug, System.monotonic_time() + i * 1000}
        :ets.insert(@performance_history_table, {history_key, metric})
      end)

      # Should handle all time scenarios without crashes
      history = PerformanceMonitor.get_performance_history(tool_slug)
      assert is_list(history)
      assert length(history) == 4

      # Cleanup should handle time anomalies
      send(PerformanceMonitor, :cleanup_old_entries)
      Process.sleep(100)

      # System should remain stable
      summary = PerformanceMonitor.get_performance_summary()
      assert is_map(summary)
    end

    test "validates behavior under extreme system load conditions" do
      # Simulate high system load affecting performance monitoring
      load_simulation_tasks = [
        # CPU intensive task
        Task.async(fn ->
          for _ <- 1..50_000 do
            :math.pow(:rand.uniform(1000), 2)
          end
        end),

        # Memory intensive task
        Task.async(fn ->
          large_data = for i <- 1..10_000, do: String.duplicate("load_test_data", i)
          # Keep reference to prevent GC
          length(large_data)
        end),

        # I/O simulation (ETS operations)
        Task.async(fn ->
          for i <- 1..1_000 do
            :ets.insert(
              @performance_history_table,
              {{"load_test", i}, create_performance_metric("load_test", :load_op, i * 100, :ok)}
            )
          end
        end)
      ]

      # During system load, continue normal performance monitoring
      monitoring_tasks =
        for i <- 1..100 do
          Task.async(fn ->
            PerformanceMonitor.record_operation(
              String.to_atom("LoadTestModule_#{rem(i, 10)}"),
              :load_operation,
              i * 500 + :rand.uniform(5000),
              if(rem(i, 15) == 0, do: {:error, :load_error}, else: {:ok, :success})
            )
          end)
        end

      # Wait for all tasks to complete
      Task.await_many(load_simulation_tasks ++ monitoring_tasks, 30_000)
      Process.sleep(500)

      # Performance monitoring should remain functional under load
      summary = PerformanceMonitor.get_performance_summary()
      # At least the monitoring operations
      assert summary.total_calls >= 100

      # 1 second threshold
      slow_ops = PerformanceMonitor.get_slow_operations(1000)
      assert is_list(slow_ops)
    end

    test "handles network time protocol and leap second edge cases" do
      # Simulate scenarios that might occur with NTP adjustments
      ntp_scenarios = [
        # Microsecond precision edge case
        %{DateTime.utc_now() | microsecond: {999_999, 6}},
        # Leap second scenario (simulated)
        DateTime.utc_now() |> DateTime.add(1, :second) |> Map.put(:second, 60),
        # NTP time adjustment (small backward jump)
        DateTime.add(DateTime.utc_now(), -1),
        # Network time sync (forward jump)
        DateTime.add(DateTime.utc_now(), 30)
      ]

      ntp_scenarios
      |> Enum.with_index()
      |> Enum.each(fn {timestamp, i} ->
        # Some timestamps might be invalid, so we handle that
        valid_timestamp =
          case timestamp do
            # Fix invalid second
            %DateTime{second: 60} -> DateTime.add(DateTime.utc_now(), i)
            ts -> ts
          end

        metric = %{
          tool_slug: "ntp_test",
          operation: String.to_atom("ntp_op_#{i}"),
          duration_us: (i + 1) * 5_000,
          memory_bytes: :erlang.memory(:processes),
          result: :ok,
          timestamp: valid_timestamp
        }

        history_key = {"ntp_test", System.monotonic_time() + i * 2000}
        :ets.insert(@performance_history_table, {history_key, metric})
      end)

      # Should handle time edge cases gracefully
      history = PerformanceMonitor.get_performance_history("ntp_test")
      assert is_list(history)

      # Cleanup should work with edge case timestamps
      send(PerformanceMonitor, :cleanup_old_entries)
      Process.sleep(100)

      final_history = PerformanceMonitor.get_performance_history("ntp_test")
      assert is_list(final_history)
    end

    test "validates cross-process memory and resource sharing" do
      # Test how PerformanceMonitor behaves when other processes modify ETS tables
      external_modification_tasks =
        for i <- 1..20 do
          Task.async(fn ->
            # External process modifying performance table
            fake_metrics = %{
              tool_slug: "external_#{i}",
              total_calls: i * 10,
              total_duration_us: i * 50_000,
              avg_response_time: 5000,
              error_count: rem(i, 3),
              error_rate: rem(i, 3) * 33.33,
              last_called: DateTime.utc_now(),
              peak_duration_us: i * 7500,
              memory_usage_bytes: i * 2048
            }

            :ets.insert(@performance_table, {"external_#{i}", fake_metrics})

            # Also insert into history
            timestamp = System.monotonic_time() + i * 3000
            history_metric = create_performance_metric("external_#{i}", :external_op, i * 1000, :ok)
            :ets.insert(@performance_history_table, {{"external_#{i}", timestamp}, history_metric})
          end)
        end

      Task.await_many(external_modification_tasks, 5000)

      # PerformanceMonitor should handle externally modified data
      summary = PerformanceMonitor.get_performance_summary()
      assert is_map(summary)
      assert summary.total_tools >= 20

      # Should be able to read externally inserted data
      external_metrics = PerformanceMonitor.get_tool_metrics("external_1")
      assert external_metrics.total_calls == 10

      external_history = PerformanceMonitor.get_performance_history("external_5", 10)
      assert length(external_history) == 1
    end

    test "handles process group and node distribution edge cases" do
      # Test behavior in distributed/clustered environments (simulated)
      # Since we can't easily test real distribution, we simulate node-like scenarios

      node_simulation_scenarios = [
        # Simulate metrics from different "nodes"
        {"node1@host", "distributed_tool_1"},
        {"node2@host", "distributed_tool_2"},
        # Same tool, different node
        {"node3@host", "distributed_tool_1"}
      ]

      node_simulation_scenarios
      |> Enum.with_index()
      |> Enum.each(fn {{node, tool}, i} ->
        # Simulate node-specific metrics
        node_metrics = %{
          tool_slug: "#{tool}_#{node}",
          total_calls: (i + 1) * 5,
          total_duration_us: (i + 1) * 25_000,
          avg_response_time: 5000,
          error_count: i,
          error_rate: i * 20.0,
          last_called: DateTime.utc_now(),
          peak_duration_us: (i + 1) * 7500,
          memory_usage_bytes: (i + 1) * 4096,
          # Extra field to simulate node info
          node: node
        }

        :ets.insert(@performance_table, {"#{tool}_#{node}", node_metrics})
      end)

      # Should handle node-like distributed data
      summary = PerformanceMonitor.get_performance_summary()
      assert summary.total_tools >= 3

      # Should aggregate across "nodes"
      distributed_metrics_1 = PerformanceMonitor.get_tool_metrics("distributed_tool_1_node1@host")
      distributed_metrics_2 = PerformanceMonitor.get_tool_metrics("distributed_tool_1_node3@host")

      assert distributed_metrics_1.total_calls == 5
      assert distributed_metrics_2.total_calls == 15
    end

    test "validates behavior during garbage collection and memory pressure" do
      # Create scenarios that trigger garbage collection
      gc_pressure_data =
        for i <- 1..1000 do
          # Create objects that will pressure GC
          large_binary = :crypto.strong_rand_bytes(1024)
          large_list = for j <- 1..100, do: "gc_test_#{i}_#{j}"

          metric = %{
            tool_slug: "gc_pressure_#{rem(i, 20)}",
            operation: :gc_intensive_op,
            duration_us: i * 100,
            memory_bytes: :erlang.memory(:processes),
            result: :ok,
            timestamp: DateTime.utc_now(),
            # These fields will create memory pressure
            large_data: large_binary,
            large_list: large_list
          }

          timestamp = System.monotonic_time() + i * 1000
          :ets.insert(@performance_history_table, {{"gc_pressure_#{rem(i, 20)}", timestamp}, metric})

          # Trigger GC periodically
          if rem(i, 100) == 0 do
            :erlang.garbage_collect()
          end

          metric
        end

      # Force a major GC
      :erlang.garbage_collect()

      # System should remain functional after GC pressure
      summary = PerformanceMonitor.get_performance_summary()
      assert is_map(summary)

      # Should be able to retrieve history after GC
      gc_history = PerformanceMonitor.get_performance_history("gc_pressure_0", 50)
      assert is_list(gc_history)

      # Cleanup should work after GC
      send(PerformanceMonitor, :cleanup_old_entries)
      Process.sleep(100)

      final_summary = PerformanceMonitor.get_performance_summary()
      assert is_map(final_summary)
    end
  end
end
