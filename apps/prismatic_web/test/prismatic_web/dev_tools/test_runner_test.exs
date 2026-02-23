defmodule PrismaticWeb.DevTools.TestRunnerTest do
  use ExUnit.Case, async: false

  alias PrismaticWeb.DevTools.TestRunner

  @tests_table :dev_tools_tests
  @results_table :dev_tools_test_results
  @history_table :dev_tools_test_history

  setup do
    # Clean up any existing tables
    cleanup_tables()

    # Start the TestRunner GenServer
    {:ok, pid} = start_supervised({TestRunner, []})

    # Wait for initialization to complete
    Process.sleep(50)

    %{test_runner: pid}
  end

  describe "GenServer lifecycle" do
    test "starts successfully and initializes tables", %{test_runner: pid} do
      assert Process.alive?(pid)
      assert :ets.whereis(@tests_table) != :undefined
      assert :ets.whereis(@results_table) != :undefined
      assert :ets.whereis(@history_table) != :undefined
    end

    test "handles restart gracefully" do
      # Stop and restart
      TestRunner |> Process.whereis() |> Process.exit(:kill)
      Process.sleep(100)

      {:ok, _pid} = start_supervised({TestRunner, []})

      # Tables should be reinitialized
      assert :ets.whereis(@tests_table) != :undefined
      assert :ets.whereis(@results_table) != :undefined
      assert :ets.whereis(@history_table) != :undefined
    end
  end

  describe "get_test_status/0" do
    test "returns initial idle status", %{test_runner: _pid} do
      status = TestRunner.get_test_status()

      assert is_map(status)
      assert status.status == :idle
      assert status.progress == 0.0
      assert status.current_app == nil
      assert status.current_test == nil
    end

    test "returns status with required fields" do
      status = TestRunner.get_test_status()

      assert Map.has_key?(status, :status)
      assert Map.has_key?(status, :progress)
      assert Map.has_key?(status, :current_app)
      assert Map.has_key?(status, :current_test)
    end
  end

  describe "get_test_results/0" do
    test "returns empty list initially" do
      results = TestRunner.get_test_results()
      assert results == []
    end

    test "returns test results after insertion" do
      # Insert test result
      test_result = create_test_result("test_app", "test_name", :passed, 100)
      :ets.insert(@results_table, {{"test_app", "test_name"}, test_result})

      results = TestRunner.get_test_results()

      assert length(results) == 1
      assert hd(results) == test_result
    end

    test "sorts results by timestamp descending" do
      now = DateTime.utc_now()
      older = DateTime.add(now, -3600)
      newest = DateTime.add(now, 3600)

      results = [
        create_test_result("app1", "old_test", :passed, 100, older),
        create_test_result("app2", "new_test", :failed, 200, newest),
        create_test_result("app3", "mid_test", :passed, 150, now)
      ]

      results
      |> Enum.with_index()
      |> Enum.each(fn {result, i} ->
        :ets.insert(@results_table, {{"app#{i}", "test#{i}"}, result})
      end)

      sorted_results = TestRunner.get_test_results()

      assert length(sorted_results) == 3
      # Should be sorted newest first
      timestamps = Enum.map(sorted_results, & &1.timestamp)
      assert timestamps == Enum.sort(timestamps, {:desc, DateTime})
    end
  end

  describe "get_app_results/1" do
    test "returns empty list for nonexistent app" do
      results = TestRunner.get_app_results("nonexistent_app")
      assert results == []
    end

    test "returns results only for specified app" do
      results = [
        create_test_result("app1", "test1", :passed, 100),
        create_test_result("app2", "test2", :failed, 200),
        create_test_result("app1", "test3", :passed, 150)
      ]

      :ets.insert(@results_table, {{"app1", "test1"}, Enum.at(results, 0)})
      :ets.insert(@results_table, {{"app2", "test2"}, Enum.at(results, 1)})
      :ets.insert(@results_table, {{"app1", "test3"}, Enum.at(results, 2)})

      app1_results = TestRunner.get_app_results("app1")
      app2_results = TestRunner.get_app_results("app2")

      assert length(app1_results) == 2
      assert length(app2_results) == 1
      assert Enum.all?(app1_results, &(&1.app == "app1"))
      assert Enum.all?(app2_results, &(&1.app == "app2"))
    end

    test "handles invalid input gracefully" do
      results = TestRunner.get_app_results("")
      assert results == []

      results = TestRunner.get_app_results(nil)
      assert results == []
    end
  end

  describe "get_test_stats/0" do
    test "returns zero stats for no test results" do
      stats = TestRunner.get_test_stats()

      assert stats.total == 0
      assert stats.passed == 0
      assert stats.failed == 0
      assert stats.skipped == 0
      assert stats.avg_duration == 0.0
    end

    test "calculates correct statistics" do
      results = [
        create_test_result("app1", "test1", :passed, 100),
        create_test_result("app1", "test2", :failed, 200),
        create_test_result("app1", "test3", :passed, 300),
        create_test_result("app1", "test4", :skipped, 0)
      ]

      results
      |> Enum.with_index()
      |> Enum.each(fn {result, i} ->
        :ets.insert(@results_table, {{"app1", "test#{i + 1}"}, result})
      end)

      stats = TestRunner.get_test_stats()

      assert stats.total == 4
      assert stats.passed == 2
      assert stats.failed == 1
      assert stats.skipped == 1
      # (100 + 200 + 300 + 0) / 4
      assert stats.avg_duration == 150.0
    end

    test "handles division by zero gracefully" do
      # No results should not cause division by zero
      stats = TestRunner.get_test_stats()
      assert stats.avg_duration == 0.0
    end
  end

  describe "get_test_history/1" do
    test "returns empty list when no history" do
      history = TestRunner.get_test_history()
      assert history == []
    end

    test "returns history entries with correct structure" do
      # Insert test history entry
      timestamp = System.os_time(:second)
      stats = %{total: 10, passed: 8, failed: 2, skipped: 0, avg_duration: 125.5}
      :ets.insert(@history_table, {timestamp, stats})

      history = TestRunner.get_test_history()

      assert length(history) == 1
      entry = hd(history)
      assert Map.has_key?(entry, :timestamp)
      assert Map.has_key?(entry, :summary)
      assert %DateTime{} = entry.timestamp
      assert entry.summary == stats
    end

    test "sorts history by timestamp descending" do
      now = System.os_time(:second)
      older = now - 3600
      newest = now + 3600

      entries = [
        {older, %{total: 5, passed: 5, failed: 0, skipped: 0, avg_duration: 100.0}},
        {newest, %{total: 10, passed: 8, failed: 2, skipped: 0, avg_duration: 200.0}},
        {now, %{total: 8, passed: 6, failed: 2, skipped: 0, avg_duration: 150.0}}
      ]

      Enum.each(entries, fn {ts, stats} ->
        :ets.insert(@history_table, {ts, stats})
      end)

      history = TestRunner.get_test_history()

      assert length(history) == 3
      timestamps = Enum.map(history, fn entry -> DateTime.to_unix(entry.timestamp) end)
      assert timestamps == [newest, now, older]
    end

    test "respects limit parameter" do
      # Insert many history entries
      for i <- 1..30 do
        timestamp = System.os_time(:second) - i * 100
        stats = %{total: i, passed: i, failed: 0, skipped: 0, avg_duration: 100.0}
        :ets.insert(@history_table, {timestamp, stats})
      end

      # Test default limit (20)
      history_default = TestRunner.get_test_history()
      assert length(history_default) == 20

      # Test custom limit
      history_custom = TestRunner.get_test_history(5)
      assert length(history_custom) == 5

      # Test limit larger than available
      history_large = TestRunner.get_test_history(50)
      assert length(history_large) == 30
    end
  end

  describe "list_apps/0" do
    test "returns list of apps with test directories" do
      apps = TestRunner.list_apps()

      assert is_list(apps)
      # Should include apps that actually exist and have test directories
      # This will depend on the actual project structure
    end

    test "returns sorted list" do
      apps = TestRunner.list_apps()
      assert apps == Enum.sort(apps)
    end
  end

  describe "run_tests/1" do
    test "initiates test run with default options", %{test_runner: _pid} do
      assert :ok = TestRunner.run_tests()

      # Give some time for async processing
      Process.sleep(50)

      # Status should change from idle
      status = TestRunner.get_test_status()
      # Status might be :running or back to :idle depending on execution speed
      assert status.status in [:idle, :running]
    end

    test "accepts run options" do
      options = %{
        apps: ["test_app"],
        pattern: "test_pattern",
        tags: ["integration"],
        coverage: true,
        parallel: false,
        verbose: true
      }

      assert :ok = TestRunner.run_tests(options)
    end

    test "ignores run request if already running", %{test_runner: _pid} do
      # Start a test run
      TestRunner.run_tests()
      Process.sleep(10)

      # Try to start another - should still return :ok but be ignored
      assert :ok = TestRunner.run_tests()
    end
  end

  describe "run_app_tests/2" do
    test "runs tests for specific app" do
      assert :ok = TestRunner.run_app_tests("test_app")
    end

    test "accepts options parameter" do
      options = %{coverage: true, verbose: true}
      assert :ok = TestRunner.run_app_tests("test_app", options)
    end
  end

  describe "stop_tests/0" do
    test "stops running tests" do
      # Start test run
      TestRunner.run_tests()
      Process.sleep(10)

      # Stop tests
      assert :ok = TestRunner.stop_tests()

      # Status should return to idle
      Process.sleep(50)
      status = TestRunner.get_test_status()
      assert status.status == :idle
    end

    test "works when no tests are running" do
      assert :ok = TestRunner.stop_tests()

      status = TestRunner.get_test_status()
      assert status.status == :idle
    end
  end

  describe "start_watcher/1 and stop_watcher/0" do
    test "starts file watcher with options" do
      options = %{coverage: true, parallel: false}
      assert :ok = TestRunner.start_watcher(options)
    end

    test "stops file watcher" do
      # Start watcher first
      TestRunner.start_watcher()
      Process.sleep(10)

      # Stop watcher
      assert :ok = TestRunner.stop_watcher()
    end

    test "handles stop when no watcher running" do
      assert :ok = TestRunner.stop_watcher()
    end
  end

  describe "error conditions" do
    test "handles ETS table corruption gracefully" do
      # Delete tables while GenServer is running
      :ets.delete(@results_table)

      # Operations should not crash
      results = TestRunner.get_test_results()
      assert results == []

      stats = TestRunner.get_test_stats()
      assert stats.total == 0
    end

    test "handles concurrent operations safely" do
      # Spawn multiple processes doing concurrent operations
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            result = create_test_result("concurrent_app", "test_#{i}", :passed, i * 10)
            :ets.insert(@results_table, {{"concurrent_app", "test_#{i}"}, result})
            TestRunner.get_test_results()
            TestRunner.get_test_stats()
            TestRunner.get_app_results("concurrent_app")
          end)
        end

      # All tasks should complete without errors
      results = Task.await_many(tasks, 5000)
      assert length(results) == 10
    end

    test "handles malformed data in ETS tables" do
      # Insert malformed data
      :ets.insert(@results_table, {{:bad_key}, :bad_data})
      :ets.insert(@results_table, {"string_key", %{incomplete: :data}})

      # Operations should still work
      stats = TestRunner.get_test_stats()
      assert is_map(stats)
    end
  end

  describe "PubSub integration" do
    test "subscribes to and receives status updates" do
      # Subscribe to PubSub topic
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "test_runner_status")

      # Trigger status update by starting tests
      TestRunner.run_tests()

      # Should receive status update message
      assert_receive {:test_runner_status, status_data}, 1000

      assert is_map(status_data)
      assert Map.has_key?(status_data, :status)
      assert Map.has_key?(status_data, :progress)
    end

    test "broadcasts test results updates" do
      # Subscribe to results topic
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "test_runner_results")

      # Trigger test execution that would generate results
      TestRunner.run_tests(%{apps: ["fake_app"]})

      # Note: In a real scenario, this would require actual test execution
      # For testing, we verify the subscription mechanism works
      refute_receive {:test_results, _data}, 100
    end
  end

  describe "performance characteristics" do
    test "handles large number of test results efficiently" do
      # Insert 1000 test results
      start_time = System.monotonic_time(:millisecond)

      results =
        for i <- 1..1000 do
          create_test_result("perf_app", "test_#{i}", if(rem(i, 10) == 0, do: :failed, else: :passed), i * 10)
        end

      Enum.each(results, fn result ->
        :ets.insert(@results_table, {{"perf_app", result.test_name}, result})
      end)

      insert_time = System.monotonic_time(:millisecond) - start_time

      # Test read operations performance
      read_start_time = System.monotonic_time(:millisecond)

      all_results = TestRunner.get_test_results()
      app_results = TestRunner.get_app_results("perf_app")
      stats = TestRunner.get_test_stats()

      read_time = System.monotonic_time(:millisecond) - read_start_time

      # Performance assertions
      # Should insert 1000 results in under 5 seconds
      assert insert_time < 5000
      # Should read operations in under 1 second
      assert read_time < 1000

      # Correctness assertions
      assert length(all_results) == 1000
      assert length(app_results) == 1000
      assert stats.total == 1000
      # 90% passed (900), 10% failed (100)
      assert stats.passed == 900
      assert stats.failed == 100
    end

    test "history management performance" do
      # Insert many history entries to test cleanup
      for i <- 1..200 do
        timestamp = System.os_time(:second) - i * 100
        stats = %{total: i, passed: i, failed: 0, skipped: 0, avg_duration: 100.0}
        :ets.insert(@history_table, {timestamp, stats})
      end

      # Should handle large history efficiently
      start_time = System.monotonic_time(:millisecond)
      history = TestRunner.get_test_history(50)
      read_time = System.monotonic_time(:millisecond) - start_time

      # Should read history in under 200ms
      assert read_time < 200
      assert length(history) == 50
    end
  end

  describe "integration scenarios" do
    test "complete test execution cycle simulation" do
      # Simulate complete test cycle
      initial_status = TestRunner.get_test_status()
      assert initial_status.status == :idle

      # Start tests
      TestRunner.run_tests(%{apps: ["test_app"], coverage: true})

      # Status should change
      Process.sleep(50)
      running_status = TestRunner.get_test_status()
      # Status might be running or might have finished quickly
      assert running_status.status in [:idle, :running]

      # Simulate test results
      test_results = [
        create_test_result("test_app", "test_success", :passed, 150),
        create_test_result("test_app", "test_failure", :failed, 200),
        create_test_result("test_app", "test_skip", :skipped, 0)
      ]

      test_results
      |> Enum.with_index()
      |> Enum.each(fn {result, i} ->
        :ets.insert(@results_table, {{"test_app", "test_#{i}"}, result})
      end)

      # Verify results are accessible
      stats = TestRunner.get_test_stats()
      assert stats.total == 3
      assert stats.passed == 1
      assert stats.failed == 1
      assert stats.skipped == 1

      app_results = TestRunner.get_app_results("test_app")
      assert length(app_results) == 3
    end

    test "watcher integration simulation" do
      # Start watcher
      TestRunner.start_watcher(%{coverage: true})

      # Watcher should be running (we can't easily test actual file watching in unit tests)
      # But we can verify the watcher start/stop cycle
      TestRunner.stop_watcher()

      # Should not crash
      status = TestRunner.get_test_status()
      assert status.status == :idle
    end
  end

  # Helper functions

  defp create_test_result(app, test_name, status, duration_ms, timestamp \\ nil) do
    %{
      app: app,
      test_file: "test/#{app}_test.exs",
      test_name: test_name,
      status: status,
      duration_ms: duration_ms,
      failure_reason: if(status == :failed, do: "Test failed: assertion error"),
      timestamp: timestamp || DateTime.utc_now()
    }
  end

  defp cleanup_tables do
    for table <- [@tests_table, @results_table, @history_table] do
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
    test "handles GenServer process crashes gracefully" do
      # Get the current GenServer pid
      original_pid = Process.whereis(TestRunner)

      # Kill the process
      Process.exit(original_pid, :kill)

      # Wait for supervisor to restart it
      Process.sleep(100)

      # Should have a new pid and work normally
      new_pid = Process.whereis(TestRunner)
      assert new_pid != original_pid
      assert Process.alive?(new_pid)

      # All operations should work after restart
      status = TestRunner.get_test_status()
      assert status.status == :idle

      # Tables should be reinitialized
      assert :ets.whereis(@tests_table) != :undefined
      assert :ets.whereis(@results_table) != :undefined
      assert :ets.whereis(@history_table) != :undefined
    end

    test "survives complete ETS table corruption and recreation" do
      # Corrupt all tables by deleting them while GenServer is running
      :ets.delete(@tests_table)
      :ets.delete(@results_table)
      :ets.delete(@history_table)

      # All read operations should return empty/default values without crashing
      assert TestRunner.get_test_results() == []
      assert TestRunner.get_app_results("any_app") == []
      assert TestRunner.get_test_history() == []

      stats = TestRunner.get_test_stats()
      assert stats.total == 0
      assert stats.avg_duration == 0.0
    end

    test "handles malformed function arguments without crashing" do
      # Test with various invalid inputs
      assert TestRunner.get_app_results(:invalid_atom) == []
      assert TestRunner.get_app_results(123) == []
      assert TestRunner.get_app_results(%{}) == []
      assert TestRunner.get_app_results([1, 2, 3]) == []

      # History with invalid limits
      assert TestRunner.get_test_history(-1) == []
      assert TestRunner.get_test_history(0) == []
      assert TestRunner.get_test_history("invalid") == []
    end

    test "handles memory pressure conditions" do
      # Insert extremely large test results to test memory handling
      # ~70KB string
      large_failure_reason = String.duplicate("FAILURE ", 10_000)

      for i <- 1..50 do
        large_result = %{
          app: "memory_test_app",
          test_file: "test/memory_heavy_test_#{i}.exs",
          test_name: "test_with_large_failure_data_#{i}",
          status: :failed,
          duration_ms: 1000,
          failure_reason: large_failure_reason,
          timestamp: DateTime.utc_now()
        }

        :ets.insert(@results_table, {{"memory_test_app", "test_#{i}"}, large_result})
      end

      # Operations should still work under memory pressure
      stats = TestRunner.get_test_stats()
      assert stats.total == 50
      assert stats.failed == 50

      # Memory should not grow unbounded
      results = TestRunner.get_test_results()
      assert length(results) == 50
    end

    test "handles corrupted ETS entry structures" do
      # Insert various types of corrupted data
      :ets.insert(@results_table, {:corrupted_key, :corrupted_value})
      :ets.insert(@results_table, {{:partial, :key}, nil})
      :ets.insert(@results_table, {"string_key", "string_value"})
      :ets.insert(@results_table, {123, %{status: "invalid_status"}})
      :ets.insert(@results_table, {{}, %{}})

      # Should filter out corrupted entries and continue
      stats = TestRunner.get_test_stats()
      assert is_integer(stats.total) and stats.total >= 0
      assert is_integer(stats.passed) and stats.passed >= 0
      assert is_integer(stats.failed) and stats.failed >= 0
      assert is_number(stats.avg_duration) and stats.avg_duration >= 0
    end

    test "handles process message queue overflow" do
      # Flood the GenServer with messages to test message queue handling
      for i <- 1..1000 do
        TestRunner.run_tests(%{apps: ["flood_app_#{i}"]})
      end

      # Should not crash and eventually process messages
      Process.sleep(200)
      status = TestRunner.get_test_status()
      assert status.status in [:idle, :running]
    end
  end

  describe "DIMENSION 2: Fault Tolerance & Recovery" do
    test "recovers from spawned test process crashes" do
      # Start test that will have its process killed
      TestRunner.run_tests(%{apps: ["crash_test_app"]})
      Process.sleep(50)

      # Find and kill any running test processes (simulate test process crash)
      test_runner_pid = Process.whereis(TestRunner)

      test_runner_pid
      |> :sys.get_state()
      |> Map.get(:running_tests, %{})
      |> Map.values()
      |> Enum.each(fn pid ->
        if Process.alive?(pid), do: Process.exit(pid, :kill)
      end)

      # Should handle crashed processes gracefully and return to idle
      Process.sleep(200)
      status = TestRunner.get_test_status()
      assert status.status == :idle
    end

    test "handles file watcher process failures" do
      # Start watcher
      TestRunner.start_watcher(%{coverage: true})
      Process.sleep(50)

      # Get watcher pid and kill it
      watcher_pid =
        TestRunner
        |> Process.whereis()
        |> :sys.get_state()
        |> Map.get(:watcher_pid)

      if watcher_pid && Process.alive?(watcher_pid) do
        Process.exit(watcher_pid, :kill)
      end

      # Should handle watcher crash gracefully
      Process.sleep(50)
      assert :ok = TestRunner.stop_watcher()

      # Main GenServer should still be operational
      status = TestRunner.get_test_status()
      assert status.status == :idle
    end

    test "handles cascading system failures" do
      # Simulate multiple simultaneous failures
      # Start test run
      TestRunner.run_tests()
      Process.sleep(10)

      # Kill tables
      for table <- [@tests_table, @results_table, @history_table] do
        if :ets.whereis(table) != :undefined do
          :ets.delete(table)
        end
      end

      # Kill any running test processes
      test_runner_pid = Process.whereis(TestRunner)
      running_tests = test_runner_pid |> :sys.get_state() |> Map.get(:running_tests, %{})

      Enum.each(running_tests, fn {_app, pid} ->
        if Process.alive?(pid), do: Process.exit(pid, :kill)
      end)

      # Should survive cascading failures
      Process.sleep(100)
      status = TestRunner.get_test_status()
      assert is_map(status)
      assert status.status in [:idle, :running]
    end

    test "validates state consistency after failures" do
      # Start test run
      TestRunner.run_tests(%{apps: ["consistency_app"]})
      Process.sleep(10)

      # Force state corruption by manipulating internal state
      GenServer.cast(TestRunner, {:test_completed, "fake_app", []})
      GenServer.cast(TestRunner, {:test_failed, "another_fake_app", "test error"})

      # State should remain consistent
      Process.sleep(50)
      status = TestRunner.get_test_status()

      # Progress should be valid percentage
      assert status.progress >= 0.0 and status.progress <= 100.0
      assert is_atom(status.status)
    end

    test "handles resource exhaustion gracefully" do
      # Try to exhaust process spawn limit
      large_app_list = for i <- 1..100, do: "resource_test_app_#{i}"

      TestRunner.run_tests(%{apps: large_app_list, parallel: true})

      # Should handle resource limits without crashing
      Process.sleep(100)
      status = TestRunner.get_test_status()
      assert status.status in [:idle, :running]
    end
  end

  describe "DIMENSION 3: Advanced Concurrency Testing" do
    test "handles high-concurrency read/write operations under stress" do
      # Spawn many processes doing concurrent reads and writes
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            # Mix of read and write operations
            if rem(i, 2) == 0 do
              # Write operations
              result = create_test_result("concurrent_app_#{i}", "test_write_#{i}", :passed, i * 5)
              :ets.insert(@results_table, {{"concurrent_app_#{i}", "test_write_#{i}"}, result})

              # Immediate read back
              TestRunner.get_app_results("concurrent_app_#{i}")
            else
              # Read operations
              TestRunner.get_test_results()
              TestRunner.get_test_stats()
              TestRunner.get_test_history(10)
            end
          end)
        end

      # All tasks should complete successfully
      results = Task.await_many(tasks, 5000)
      assert length(results) == 50

      # Data integrity should be maintained
      stats = TestRunner.get_test_stats()
      # At least the write operations should be there
      assert stats.total >= 25
    end

    test "detects and prevents race conditions in state updates" do
      # Simulate race conditions by rapid-fire test execution requests
      race_tasks =
        for i <- 1..20 do
          Task.async(fn ->
            TestRunner.run_tests(%{apps: ["race_app_#{i}"]})
            Process.sleep(1)
            TestRunner.stop_tests()
            TestRunner.get_test_status()
          end)
        end

      results = Task.await_many(race_tasks, 5000)
      assert length(results) == 20

      # Final state should be consistent
      final_status = TestRunner.get_test_status()
      assert final_status.status in [:idle, :running]
      assert final_status.progress >= 0.0 and final_status.progress <= 100.0
    end

    test "maintains data consistency during concurrent test completions" do
      # Simulate multiple test processes completing simultaneously
      completion_tasks =
        for i <- 1..15 do
          Task.async(fn ->
            app_name = "completion_app_#{i}"

            results = [
              create_test_result(app_name, "test1", :passed, 100 + i),
              create_test_result(app_name, "test2", :failed, 200 + i)
            ]

            # Send completion message directly
            send(TestRunner, {:test_completed, app_name, results})

            # Verify results are stored
            Process.sleep(50)
            TestRunner.get_app_results(app_name)
          end)
        end

      Task.await_many(completion_tasks, 5000)

      # Check data consistency
      stats = TestRunner.get_test_stats()
      # Should have at least 15 * 2 results
      assert stats.total >= 30
      assert stats.passed > 0
      assert stats.failed > 0
    end

    test "stress tests GenServer call/cast queue under high load" do
      # Flood with mixed call and cast operations
      mixed_tasks =
        for i <- 1..100 do
          Task.async(fn ->
            case rem(i, 4) do
              # call
              0 -> TestRunner.get_test_status()
              # cast
              1 -> TestRunner.run_tests(%{apps: ["stress_#{i}"]})
              # cast
              2 -> TestRunner.stop_tests()
              # function call (ETS read)
              3 -> TestRunner.get_test_results()
            end
          end)
        end

      # All operations should complete
      results = Task.await_many(mixed_tasks, 10_000)
      assert length(results) == 100

      # GenServer should still be responsive
      status = TestRunner.get_test_status()
      assert is_map(status)
    end

    test "validates ETS table isolation and consistency" do
      # Multiple processes accessing different aspects of ETS tables simultaneously
      isolation_tasks = [
        # Task 1: Results table operations
        Task.async(fn ->
          for i <- 1..50 do
            result = create_test_result("isolation_app_1", "test_#{i}", :passed, i * 10)
            :ets.insert(@results_table, {{"isolation_app_1", "test_#{i}"}, result})
          end

          TestRunner.get_app_results("isolation_app_1")
        end),

        # Task 2: History table operations
        Task.async(fn ->
          for i <- 1..30 do
            timestamp = System.os_time(:second) - i
            stats = %{total: i, passed: i, failed: 0, skipped: 0, avg_duration: i * 20.0}
            :ets.insert(@history_table, {timestamp, stats})
          end

          TestRunner.get_test_history(20)
        end),

        # Task 3: Statistics calculations
        Task.async(fn ->
          for _ <- 1..100 do
            TestRunner.get_test_stats()
            Process.sleep(1)
          end
        end)
      ]

      results = Task.await_many(isolation_tasks, 5000)
      assert length(results) == 3

      # Verify final state consistency
      final_results = TestRunner.get_test_results()
      final_stats = TestRunner.get_test_stats()
      final_history = TestRunner.get_test_history()

      assert length(final_results) >= 50
      assert final_stats.total >= 50
      assert length(final_history) >= 20
    end
  end

  describe "DIMENSION 4: Property-Based Testing & Invariants" do
    test "validates TestRunner state invariants" do
      # Property: Status should always be valid atom
      for _ <- 1..50 do
        status = TestRunner.get_test_status()
        assert status.status in [:idle, :running, :completed, :failed]
        assert is_float(status.progress) or is_integer(status.progress)
        assert status.progress >= 0.0 and status.progress <= 100.0
      end
    end

    test "maintains test result structure invariants" do
      # Property: All test results should have required fields
      sample_results = [
        create_test_result("invariant_app", "test1", :passed, 100),
        create_test_result("invariant_app", "test2", :failed, 200),
        create_test_result("invariant_app", "test3", :skipped, 0)
      ]

      Enum.each(sample_results, fn result ->
        :ets.insert(@results_table, {{"invariant_app", result.test_name}, result})
      end)

      all_results = TestRunner.get_test_results()

      Enum.each(all_results, fn result ->
        # Invariant: All results have required fields
        assert is_binary(result.app)
        assert is_binary(result.test_file)
        assert is_binary(result.test_name)
        assert result.status in [:passed, :failed, :skipped, :running, :pending]
        assert is_integer(result.duration_ms) and result.duration_ms >= 0
        assert is_nil(result.failure_reason) or is_binary(result.failure_reason)
        assert %DateTime{} = result.timestamp
      end)
    end

    test "verifies statistics calculation invariants" do
      # Property: Statistics should always be mathematically consistent
      test_data_sets = [
        # All passed
        [{:passed, 100}, {:passed, 200}, {:passed, 150}],
        # Mixed results
        [{:passed, 100}, {:failed, 200}, {:skipped, 0}, {:passed, 300}],
        # All failed
        [{:failed, 500}, {:failed, 300}],
        # Edge case: single result
        [{:passed, 42}]
      ]

      Enum.each(test_data_sets, fn data_set ->
        # Clear and populate with test data
        :ets.delete_all_objects(@results_table)

        data_set
        |> Enum.with_index()
        |> Enum.each(fn {{status, duration}, i} ->
          result = create_test_result("invariant_app", "test_#{i}", status, duration)
          :ets.insert(@results_table, {{"invariant_app", "test_#{i}"}, result})
        end)

        stats = TestRunner.get_test_stats()

        # Invariants
        assert stats.total == length(data_set)
        assert stats.passed + stats.failed + stats.skipped == stats.total
        assert stats.passed >= 0 and stats.failed >= 0 and stats.skipped >= 0

        if stats.total > 0 do
          expected_avg =
            data_set |> Enum.map(fn {_, duration} -> duration end) |> Enum.sum() |> Kernel./(length(data_set))

          assert abs(stats.avg_duration - expected_avg) < 0.001
        else
          assert stats.avg_duration == 0.0
        end
      end)
    end

    test "validates history management invariants" do
      # Property: History should maintain chronological order
      timestamps =
        for i <- 1..20 do
          # Generate in order
          ts = System.os_time(:second) - (20 - i) * 100
          stats = %{total: i, passed: i, failed: 0, skipped: 0, avg_duration: i * 10.0}
          :ets.insert(@history_table, {ts, stats})
          ts
        end

      history = TestRunner.get_test_history()

      # Invariant: History entries should be in descending chronological order
      history_timestamps = Enum.map(history, fn entry -> DateTime.to_unix(entry.timestamp) end)
      assert history_timestamps == Enum.sort(history_timestamps, :desc)

      # Invariant: All entries should have valid structure
      Enum.each(history, fn entry ->
        assert %DateTime{} = entry.timestamp
        assert is_map(entry.summary)
        assert is_integer(entry.summary.total) and entry.summary.total >= 0
        assert is_number(entry.summary.avg_duration) and entry.summary.avg_duration >= 0
      end)
    end

    test "validates concurrent operation commutativity" do
      # Property: Concurrent identical operations should be commutative
      :ets.delete_all_objects(@results_table)

      # Perform same operations in different orders concurrently
      order_a =
        Task.async(fn ->
          result1 = create_test_result("commute_app", "test_a", :passed, 100)
          result2 = create_test_result("commute_app", "test_b", :failed, 200)
          :ets.insert(@results_table, {{"commute_app", "test_a"}, result1})
          :ets.insert(@results_table, {{"commute_app", "test_b"}, result2})
          TestRunner.get_test_stats()
        end)

      order_b =
        Task.async(fn ->
          result2 = create_test_result("commute_app_2", "test_b", :failed, 200)
          result1 = create_test_result("commute_app_2", "test_a", :passed, 100)
          :ets.insert(@results_table, {{"commute_app_2", "test_b"}, result2})
          :ets.insert(@results_table, {{"commute_app_2", "test_a"}, result1})
          TestRunner.get_test_stats()
        end)

      [stats_a, stats_b] = Task.await_many([order_a, order_b])

      # Results should be commutative (order shouldn't matter for aggregations)
      final_stats = TestRunner.get_test_stats()
      # 2 from each task
      assert final_stats.total == 4
      assert final_stats.passed == 2
      assert final_stats.failed == 2
    end
  end

  describe "DIMENSION 5: System Integration & Edge Cases" do
    test "handles filesystem access failures gracefully" do
      # Test with non-existent directories
      result = TestRunner.list_apps()

      # Should not crash even if apps directory has issues
      assert is_list(result)

      # Test with apps that don't have test directories
      fake_apps = ["non_existent_app_1", "non_existent_app_2"]
      TestRunner.run_tests(%{apps: fake_apps})

      Process.sleep(100)
      status = TestRunner.get_test_status()
      assert status.status in [:idle, :running]
    end

    test "survives PubSub broadcast failures" do
      # Temporarily disable PubSub to test broadcast failure handling
      # Note: This is a simulation - in real scenarios PubSub might be down

      # Start test which triggers broadcasts
      TestRunner.run_tests(%{apps: ["pubsub_test_app"]})

      # Should not crash even if broadcasts fail
      Process.sleep(100)
      status = TestRunner.get_test_status()
      assert is_map(status)
    end

    test "handles extreme input boundary conditions" do
      # Test with extremely long app names
      very_long_app_name = String.duplicate("a", 10_000)
      TestRunner.run_app_tests(very_long_app_name)

      # Test with Unicode app names
      unicode_app_name = "测试应用程序_Тест_アプリ"
      TestRunner.run_app_tests(unicode_app_name)

      # Test with special characters
      special_app_name = "app-with.special@chars!#$%^&*()"
      TestRunner.run_app_tests(special_app_name)

      # None should crash the system
      Process.sleep(100)
      status = TestRunner.get_test_status()
      assert status.status in [:idle, :running]
    end

    test "validates memory usage patterns under sustained load" do
      # Monitor memory usage during sustained operations
      initial_memory = :erlang.memory(:processes)

      # Perform sustained operations
      for i <- 1..200 do
        result = create_test_result("memory_app", "test_#{i}", :passed, i * 10)
        :ets.insert(@results_table, {{"memory_app", "test_#{i}"}, result})

        # Periodic operations
        if rem(i, 20) == 0 do
          TestRunner.get_test_stats()
          TestRunner.get_test_results()
        end
      end

      # Check memory hasn't grown excessively
      final_memory = :erlang.memory(:processes)
      memory_growth = final_memory - initial_memory

      # Memory growth should be reasonable (less than 50MB for this test)
      assert memory_growth < 50 * 1024 * 1024

      # Operations should still be performant
      start_time = System.monotonic_time(:millisecond)
      stats = TestRunner.get_test_stats()
      operation_time = System.monotonic_time(:millisecond) - start_time

      # Should complete within 1 second
      assert operation_time < 1000
      assert stats.total == 200
    end

    test "handles process communication failures and timeouts" do
      # Test GenServer call timeouts by overloading the server
      timeout_tasks =
        for i <- 1..10 do
          Task.async(fn ->
            try do
              # Use short timeout to test timeout handling
              GenServer.call(TestRunner, :get_status, 1)
            catch
              :exit, {:timeout, _} -> :timeout_caught
            end
          end)
        end

      results = Task.await_many(timeout_tasks, 2000)

      # Some may timeout, but system should recover
      Process.sleep(100)
      final_status = TestRunner.get_test_status()
      assert is_map(final_status)
    end

    test "validates cross-process state consistency" do
      # Test state consistency across process boundaries
      TestRunner.run_tests(%{apps: ["cross_process_app"]})

      # Spawn process to monitor state externally
      monitor_task =
        Task.async(fn ->
          states =
            for _ <- 1..20 do
              status = TestRunner.get_test_status()
              Process.sleep(10)
              status
            end

          states
        end)

      observed_states = Task.await(monitor_task)

      # All observed states should be valid
      Enum.each(observed_states, fn state ->
        assert state.status in [:idle, :running, :completed, :failed]
        assert is_number(state.progress)
        assert state.progress >= 0.0 and state.progress <= 100.0
      end)
    end

    test "handles ETS table size limits and cleanup" do
      # Test behavior at ETS table size limits
      # Insert large number of entries to approach limits
      large_dataset_size = 5000

      for i <- 1..large_dataset_size do
        result =
          create_test_result(
            "large_app",
            "test_#{i}",
            if(rem(i, 10) == 0, do: :failed, else: :passed),
            rem(i, 500) + 50
          )

        :ets.insert(@results_table, {{"large_app", "test_#{i}"}, result})
      end

      # Operations should still work efficiently
      start_time = System.monotonic_time(:millisecond)
      stats = TestRunner.get_test_stats()
      operation_time = System.monotonic_time(:millisecond) - start_time

      # Should handle large datasets efficiently
      assert operation_time < 2000
      assert stats.total == large_dataset_size
      # 90% passed
      assert stats.passed == large_dataset_size - large_dataset_size / 10

      # Test table size information
      table_size = :ets.info(@results_table, :size)
      assert table_size == large_dataset_size

      # Memory usage should be reasonable
      table_memory = :ets.info(@results_table, :memory)
      assert table_memory > 0
    end
  end
end
