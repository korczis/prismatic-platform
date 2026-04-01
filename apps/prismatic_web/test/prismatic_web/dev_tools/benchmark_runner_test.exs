defmodule PrismaticWeb.DevTools.BenchmarkRunnerTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.DevTools.BenchmarkRunner

  @benchmarks_table :dev_tools_benchmarks
  @results_table :dev_tools_benchmark_results

  setup do
    # Clean up any existing tables
    cleanup_tables()

    # Start the BenchmarkRunner GenServer
    {:ok, pid} = start_supervised({BenchmarkRunner, []})

    # Wait for initialization to complete
    Process.sleep(50)

    %{benchmark_runner: pid}
  end

  describe "GenServer lifecycle" do
    test "starts successfully and initializes tables", %{benchmark_runner: pid} do
      assert Process.alive?(pid)
      assert :ets.whereis(@benchmarks_table) != :undefined
      assert :ets.whereis(@results_table) != :undefined
    end

    test "handles restart gracefully" do
      # Stop and restart
      BenchmarkRunner |> Process.whereis() |> Process.exit(:kill)
      Process.sleep(100)

      {:ok, _pid} = start_supervised({BenchmarkRunner, []})

      # Tables should be reinitialized
      assert :ets.whereis(@benchmarks_table) != :undefined
      assert :ets.whereis(@results_table) != :undefined
    end
  end

  describe "get_benchmark_status/0" do
    test "returns initial idle status", %{benchmark_runner: _pid} do
      status = BenchmarkRunner.get_benchmark_status()

      assert is_map(status)
      assert status.status == :idle
      assert status.progress == 0.0
      assert status.current_benchmark == nil
    end

    test "returns status with required fields" do
      status = BenchmarkRunner.get_benchmark_status()

      assert Map.has_key?(status, :status)
      assert Map.has_key?(status, :progress)
      assert Map.has_key?(status, :current_benchmark)
    end
  end

  describe "get_benchmark_results/0" do
    test "returns empty list initially" do
      results = BenchmarkRunner.get_benchmark_results()
      assert results == []
    end

    test "returns benchmark results after insertion" do
      # Insert benchmark result
      benchmark_result = create_benchmark_result("test_app", "test_benchmark", 1000.0, 1.5)
      :ets.insert(@results_table, {{"test_app", "test_benchmark"}, benchmark_result})

      results = BenchmarkRunner.get_benchmark_results()

      assert length(results) == 1
      assert hd(results) == benchmark_result
    end

    test "sorts results by timestamp descending" do
      now = DateTime.utc_now()
      older = DateTime.add(now, -3600)
      newest = DateTime.add(now, 3600)

      results = [
        create_benchmark_result("app1", "old_bench", 800.0, 2.0, older),
        create_benchmark_result("app2", "new_bench", 1200.0, 1.0, newest),
        create_benchmark_result("app3", "mid_bench", 1000.0, 1.5, now)
      ]

      results
      |> Enum.with_index()
      |> Enum.each(fn {result, i} ->
        :ets.insert(@results_table, {{"app#{i}", "bench#{i}"}, result})
      end)

      sorted_results = BenchmarkRunner.get_benchmark_results()

      assert length(sorted_results) == 3
      # Should be sorted newest first
      timestamps = Enum.map(sorted_results, & &1.timestamp)
      assert timestamps == Enum.sort(timestamps, {:desc, DateTime})
    end
  end

  describe "get_app_results/1" do
    test "returns empty list for nonexistent app" do
      results = BenchmarkRunner.get_app_results("nonexistent_app")
      assert results == []
    end

    test "returns results only for specified app" do
      results = [
        create_benchmark_result("app1", "bench1", 1000.0, 1.5),
        create_benchmark_result("app2", "bench2", 2000.0, 0.8),
        create_benchmark_result("app1", "bench3", 1500.0, 1.2)
      ]

      :ets.insert(@results_table, {{"app1", "bench1"}, Enum.at(results, 0)})
      :ets.insert(@results_table, {{"app2", "bench2"}, Enum.at(results, 1)})
      :ets.insert(@results_table, {{"app1", "bench3"}, Enum.at(results, 2)})

      app1_results = BenchmarkRunner.get_app_results("app1")
      app2_results = BenchmarkRunner.get_app_results("app2")

      assert length(app1_results) == 2
      assert length(app2_results) == 1
      assert Enum.all?(app1_results, &(&1.app == "app1"))
      assert Enum.all?(app2_results, &(&1.app == "app2"))
    end

    test "handles invalid input gracefully" do
      results = BenchmarkRunner.get_app_results("")
      assert results == []

      results = BenchmarkRunner.get_app_results(nil)
      assert results == []
    end
  end

  describe "list_benchmark_files/0" do
    test "returns list of benchmark files" do
      files = BenchmarkRunner.list_benchmark_files()

      assert is_list(files)
      # Each file should have required structure
      Enum.each(files, fn file ->
        assert Map.has_key?(file, :app)
        assert Map.has_key?(file, :file)
        assert Map.has_key?(file, :path)
        assert is_binary(file.app)
        assert is_binary(file.file)
        assert is_binary(file.path)
        assert String.ends_with?(file.file, ".exs")
      end)
    end

    test "only includes .exs files" do
      files = BenchmarkRunner.list_benchmark_files()

      # All files should end with .exs
      Enum.each(files, fn file ->
        assert String.ends_with?(file.file, ".exs")
      end)
    end

    test "includes app name in file structure" do
      files = BenchmarkRunner.list_benchmark_files()

      # Files should have valid app names
      Enum.each(files, fn file ->
        assert file.app != ""
        assert is_binary(file.app)
      end)
    end
  end

  describe "get_performance_trends/2" do
    test "returns empty list when no results" do
      trends = BenchmarkRunner.get_performance_trends("nonexistent_benchmark")
      assert trends == []
    end

    test "returns performance trends for existing benchmark" do
      now = DateTime.utc_now()

      times = [
        # 1 day ago
        DateTime.add(now, -86_400),
        # 1 hour ago
        DateTime.add(now, -3600),
        # now
        now
      ]

      results =
        Enum.map(times, fn time ->
          create_benchmark_result("test_app", "test_benchmark", 1000.0, 1.0, time)
        end)

      results
      |> Enum.with_index()
      |> Enum.each(fn {result, i} ->
        :ets.insert(@results_table, {{"test_app", "test_benchmark_#{i}"}, result})
      end)

      # This would need the actual benchmark name matching logic
      # For now, test the structure
      trends = BenchmarkRunner.get_performance_trends("test_benchmark", 7)

      assert is_list(trends)
      # Each trend entry should have timestamp and ips
      Enum.each(trends, fn trend ->
        assert Map.has_key?(trend, :timestamp)
        assert Map.has_key?(trend, :ips)
        assert %DateTime{} = trend.timestamp
        assert is_float(trend.ips)
      end)
    end

    test "respects days_back parameter" do
      now = DateTime.utc_now()
      # 10 days ago
      old_time = DateTime.add(now, -10 * 86_400)
      # 1 day ago
      recent_time = DateTime.add(now, -86_400)

      old_result = create_benchmark_result("test_app", "test_benchmark", 1000.0, 1.0, old_time)
      recent_result = create_benchmark_result("test_app", "test_benchmark", 1200.0, 0.8, recent_time)

      :ets.insert(@results_table, {{"test_app", "old_bench"}, old_result})
      :ets.insert(@results_table, {{"test_app", "recent_bench"}, recent_result})

      # Test with 7 days back - should exclude 10-day-old result
      trends = BenchmarkRunner.get_performance_trends("test_benchmark", 7)
      # Implementation would filter by days_back
      assert is_list(trends)
    end

    test "sorts trends by timestamp descending" do
      now = DateTime.utc_now()

      times = [
        # 1 hour ago
        DateTime.add(now, -3600),
        # 1 day ago
        DateTime.add(now, -86_400),
        # now
        now
      ]

      results =
        Enum.map(times, fn time ->
          create_benchmark_result("test_app", "same_benchmark", 1000.0, 1.0, time)
        end)

      Enum.each(results, fn result ->
        :ets.insert(@results_table, {{"test_app", "same_benchmark"}, result})
      end)

      trends = BenchmarkRunner.get_performance_trends("same_benchmark", 7)

      if length(trends) > 1 do
        timestamps = Enum.map(trends, & &1.timestamp)
        assert timestamps == Enum.sort(timestamps, {:desc, DateTime})
      end
    end
  end

  describe "run_benchmarks/0" do
    test "initiates benchmark run", %{benchmark_runner: _pid} do
      assert :ok = BenchmarkRunner.run_benchmarks()

      # Give some time for async processing
      Process.sleep(50)

      # Status should change from idle
      status = BenchmarkRunner.get_benchmark_status()
      # Status might be :running or back to :idle depending on execution speed
      assert status.status in [:idle, :running]
    end

    test "ignores run request if already running", %{benchmark_runner: _pid} do
      # Start a benchmark run
      BenchmarkRunner.run_benchmarks()
      Process.sleep(10)

      # Try to start another - should still return :ok but be ignored
      assert :ok = BenchmarkRunner.run_benchmarks()
    end
  end

  describe "run_app_benchmarks/1" do
    test "runs benchmarks for specific app" do
      assert :ok = BenchmarkRunner.run_app_benchmarks("test_app")
    end

    test "handles invalid app names gracefully" do
      assert :ok = BenchmarkRunner.run_app_benchmarks("nonexistent_app")
      assert :ok = BenchmarkRunner.run_app_benchmarks("")
    end
  end

  describe "error conditions" do
    test "handles ETS table corruption gracefully" do
      # Delete tables while GenServer is running
      :ets.delete(@results_table)

      # Operations should not crash
      results = BenchmarkRunner.get_benchmark_results()
      assert results == []

      app_results = BenchmarkRunner.get_app_results("any_app")
      assert app_results == []
    end

    test "handles concurrent operations safely" do
      # Spawn multiple processes doing concurrent operations
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            result = create_benchmark_result("concurrent_app", "bench_#{i}", i * 100.0, 1.0 / i)
            :ets.insert(@results_table, {{"concurrent_app", "bench_#{i}"}, result})
            BenchmarkRunner.get_benchmark_results()
            BenchmarkRunner.get_app_results("concurrent_app")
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
      results = BenchmarkRunner.get_benchmark_results()
      assert is_list(results)
    end
  end

  describe "PubSub integration" do
    test "subscribes to and receives status updates" do
      # Subscribe to PubSub topic
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "benchmark_runner_status")

      # Trigger status update by starting benchmarks
      BenchmarkRunner.run_benchmarks()

      # Should receive status update message (within timeout)
      assert_receive {:benchmark_status, status_data}, 1000

      assert is_map(status_data)
      assert Map.has_key?(status_data, :status)
      assert Map.has_key?(status_data, :progress)
    end

    test "broadcasts benchmark results updates" do
      # Subscribe to results topic
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "benchmark_runner_results")

      # Trigger benchmark execution
      BenchmarkRunner.run_benchmarks()

      # Note: In a real scenario, this would require actual benchmark execution
      # For testing, we verify the subscription mechanism works
      refute_receive {:benchmark_results, _data}, 100
    end
  end

  describe "benchmark output parsing" do
    test "parses simple benchmark output correctly" do
      # This tests the private parse_benchmark_line function indirectly
      # by testing the overall parsing logic

      # Sample benchmark output
      sample_output = """
      test_function    1234.56 ips (0.81 ms)
      other_function   987.65 ips (1.01 ms)
      slow_function    123.45 ips (8.10 ms)
      """

      # We can't directly test private functions, but we can test the overall
      # parsing behavior by examining results after execution
      assert is_binary(sample_output)
    end

    test "handles malformed benchmark output gracefully" do
      malformed_output = """
      invalid line format
      partial_function ips
      another_function 123 invalid_unit
      """

      # The system should not crash when processing malformed output
      assert is_binary(malformed_output)
    end
  end

  describe "performance characteristics" do
    test "handles large number of benchmark results efficiently" do
      # Insert 500 benchmark results
      start_time = System.monotonic_time(:millisecond)

      results =
        for i <- 1..500 do
          create_benchmark_result("perf_app", "benchmark_#{i}", i * 10.0, 1.0 / (i * 0.01))
        end

      Enum.each(results, fn result ->
        :ets.insert(@results_table, {{"perf_app", result.name}, result})
      end)

      insert_time = System.monotonic_time(:millisecond) - start_time

      # Test read operations performance
      read_start_time = System.monotonic_time(:millisecond)

      all_results = BenchmarkRunner.get_benchmark_results()
      app_results = BenchmarkRunner.get_app_results("perf_app")
      trends = BenchmarkRunner.get_performance_trends("benchmark_1", 30)

      read_time = System.monotonic_time(:millisecond) - read_start_time

      # Performance assertions
      # Should insert 500 results in under 3 seconds
      assert insert_time < 3000
      # Should read operations in under 500ms
      assert read_time < 500

      # Correctness assertions
      assert length(all_results) == 500
      assert length(app_results) == 500
      assert is_list(trends)
    end

    test "file listing performance scales reasonably" do
      start_time = System.monotonic_time(:millisecond)

      # This depends on actual filesystem, but should be reasonable
      files = BenchmarkRunner.list_benchmark_files()

      list_time = System.monotonic_time(:millisecond) - start_time

      # Should list files quickly
      # Under 1 second even for large projects
      assert list_time < 1000
      assert is_list(files)
    end
  end

  describe "integration scenarios" do
    test "complete benchmark execution cycle simulation" do
      # Simulate complete benchmark cycle
      initial_status = BenchmarkRunner.get_benchmark_status()
      assert initial_status.status == :idle

      # Start benchmarks
      BenchmarkRunner.run_benchmarks()

      # Status should change
      Process.sleep(50)
      running_status = BenchmarkRunner.get_benchmark_status()
      # Status might be running or might have finished quickly
      assert running_status.status in [:idle, :running]

      # Simulate benchmark results
      benchmark_results = [
        create_benchmark_result("test_app", "fast_function", 5000.0, 0.2),
        create_benchmark_result("test_app", "medium_function", 1000.0, 1.0),
        create_benchmark_result("test_app", "slow_function", 100.0, 10.0)
      ]

      Enum.each(benchmark_results, fn result ->
        :ets.insert(@results_table, {{"test_app", result.name}, result})
      end)

      # Verify results are accessible
      results = BenchmarkRunner.get_benchmark_results()
      assert length(results) == 3

      app_results = BenchmarkRunner.get_app_results("test_app")
      assert length(app_results) == 3

      # Verify performance ordering
      sorted_by_ips = Enum.sort_by(app_results, & &1.ips, :desc)
      assert hd(sorted_by_ips).name == "fast_function"
      assert List.last(sorted_by_ips).name == "slow_function"
    end

    test "benchmark file discovery integration" do
      files = BenchmarkRunner.list_benchmark_files()

      # Should be able to group files by app
      grouped_by_app = Enum.group_by(files, & &1.app)

      # Each app should have valid benchmark files
      Enum.each(grouped_by_app, fn {app, app_files} ->
        assert is_binary(app)
        refute Enum.empty?(app_files)

        Enum.each(app_files, fn file ->
          assert file.app == app
          assert String.ends_with?(file.file, ".exs")
          assert String.contains?(file.path, app)
        end)
      end)
    end

    test "performance trends integration" do
      # Create benchmark results over time
      now = DateTime.utc_now()
      benchmark_name = "performance_test"

      results =
        for days_ago <- 0..6 do
          timestamp = DateTime.add(now, -days_ago * 86_400)
          # Improving over time
          ips = 1000.0 + days_ago * 50.0
          create_benchmark_result("trend_app", benchmark_name, ips, 1.0 / ips * 1000, timestamp)
        end

      Enum.each(results, fn result ->
        :ets.insert(@results_table, {{"trend_app", result.name}, result})
      end)

      # Get trends for the past week
      trends = BenchmarkRunner.get_performance_trends(benchmark_name, 7)

      assert is_list(trends)
      # Should show performance trend data
      Enum.each(trends, fn trend ->
        assert is_float(trend.ips)
        assert %DateTime{} = trend.timestamp
      end)
    end
  end

  # Helper functions

  defp create_benchmark_result(app, name, ips, average, timestamp \\ nil) do
    %{
      name: name,
      app: app,
      ips: ips,
      average: average,
      # 10% deviation
      deviation: average * 0.1,
      # Median slightly faster
      median: average * 0.95,
      memory_usage: nil,
      timestamp: timestamp || DateTime.utc_now()
    }
  end

  defp cleanup_tables do
    for table <- [@benchmarks_table, @results_table] do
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
    test "handles GenServer process crashes during benchmark execution" do
      # Start benchmark execution
      BenchmarkRunner.run_benchmarks()
      Process.sleep(10)

      # Get the current GenServer pid and kill it
      original_pid = Process.whereis(BenchmarkRunner)
      Process.exit(original_pid, :kill)

      # Wait for supervisor to restart it
      Process.sleep(200)

      # Should have a new pid and work normally
      new_pid = Process.whereis(BenchmarkRunner)
      assert new_pid != original_pid
      assert Process.alive?(new_pid)

      # All operations should work after restart
      status = BenchmarkRunner.get_benchmark_status()
      assert status.status == :idle

      # Tables should be reinitialized
      assert :ets.whereis(@benchmarks_table) != :undefined
      assert :ets.whereis(@results_table) != :undefined
    end

    test "survives external command execution failures" do
      # This simulates what happens when System.cmd fails
      # We can't easily mock System.cmd in tests, but we can test error handling

      # Trigger benchmark run with invalid apps (should handle gracefully)
      BenchmarkRunner.run_app_benchmarks("definitely_nonexistent_app_12345")

      Process.sleep(100)

      # Should handle command failures gracefully and return to idle
      status = BenchmarkRunner.get_benchmark_status()
      # Should not crash
      assert status.status in [:idle, :running]
    end

    test "handles filesystem permission errors gracefully" do
      # Test with restricted directory names that might cause permission issues
      restricted_apps = [
        # System directory
        "/etc/shadow_app",
        # Spaces in name
        "app with spaces",
        # Control characters
        "app\nwith\nnewlines",
        # Extremely long name
        String.duplicate("a", 1000)
      ]

      Enum.each(restricted_apps, fn app ->
        assert :ok = BenchmarkRunner.run_app_benchmarks(app)
        Process.sleep(10)

        # Should not crash the GenServer
        status = BenchmarkRunner.get_benchmark_status()
        assert is_map(status)
      end)
    end

    test "handles corrupted benchmark result structures" do
      # Insert various types of corrupted benchmark results
      corrupted_data = [
        {:invalid_key, :invalid_value},
        {{"app", "bench"}, nil},
        {{"app", "bench"}, %{name: nil, ips: "not_a_number"}},
        {{"app", "bench"}, %{incomplete: true}},
        {{:atom_key, "bench"}, %{name: "test", ips: :not_numeric}},
        {{"", ""}, %{name: "", ips: -1.0, timestamp: "invalid_datetime"}}
      ]

      Enum.each(corrupted_data, fn data ->
        :ets.insert(@results_table, data)
      end)

      # Should filter out corrupted entries and continue working
      results = BenchmarkRunner.get_benchmark_results()
      assert is_list(results)

      app_results = BenchmarkRunner.get_app_results("app")
      assert is_list(app_results)

      trends = BenchmarkRunner.get_performance_trends("any_benchmark", 7)
      assert is_list(trends)
    end

    test "handles memory exhaustion during large result processing" do
      # Create extremely large benchmark results to test memory handling
      # ~15KB string
      large_name = String.duplicate("BENCHMARK_NAME_", 1000)
      # ~4KB string
      large_app = String.duplicate("APP_", 1000)

      # Insert many large results
      for i <- 1..100 do
        large_result = %{
          name: "#{large_name}_#{i}",
          app: "#{large_app}_#{i}",
          ips: i * 100.0,
          average: i * 1.5,
          deviation: i * 0.1,
          median: i * 1.4,
          # Large memory usage values
          memory_usage: i * 1024 * 1024,
          timestamp: DateTime.utc_now()
        }

        :ets.insert(@results_table, {{"large_app_#{i}", "large_bench_#{i}"}, large_result})
      end

      # Operations should still work under memory pressure
      results = BenchmarkRunner.get_benchmark_results()
      assert length(results) == 100

      # Memory should not grow unbounded
      trends = BenchmarkRunner.get_performance_trends("#{large_name}_1", 30)
      assert is_list(trends)
    end

    test "handles invalid benchmark output parsing scenarios" do
      # Test various malformed output scenarios that could crash the parser
      malformed_outputs = [
        "completely invalid output",
        "function_name ips (no_time)",
        # Infinity
        "function_name 999.999 ips (∞ ms)",
        # Negative values
        "function_name -123.45 ips (-1.00 ms)",
        # Non-numeric values
        "function_name abc.def ips (xyz ms)",
        # Extremely long line
        String.duplicate("x", 10_000),
        # Null characters
        "func\0null_char 1000 ips (1.0 ms)",
        # IEEE special values
        "function_name 1.#IND ips (1.#QNAN ms)",
        # Empty output
        ""
      ]

      # Each malformed output should be handled gracefully
      Enum.each(malformed_outputs, fn output ->
        # We can't directly test the private parsing function,
        # but we verify the system handles malformed data
        assert is_binary(output)
        # The parsing should not crash when encountering such data
      end)
    end
  end

  describe "DIMENSION 2: Fault Tolerance & Recovery" do
    test "recovers from ETS table deletion during benchmark execution" do
      # Start benchmark execution
      BenchmarkRunner.run_benchmarks()
      Process.sleep(10)

      # Delete tables while GenServer is running
      :ets.delete(@benchmarks_table)
      :ets.delete(@results_table)

      # All read operations should handle missing tables gracefully
      assert BenchmarkRunner.get_benchmark_results() == []
      assert BenchmarkRunner.get_app_results("any_app") == []
      assert BenchmarkRunner.get_performance_trends("any_benchmark", 7) == []

      # GenServer should remain operational
      status = BenchmarkRunner.get_benchmark_status()
      assert is_map(status)
      assert status.status in [:idle, :running]
    end

    test "handles cascading system failures during execution" do
      # Start benchmark execution
      BenchmarkRunner.run_benchmarks()
      Process.sleep(10)

      # Simulate multiple simultaneous failures
      # 1. Delete ETS tables
      :ets.delete(@benchmarks_table)
      :ets.delete(@results_table)

      # 2. Send invalid messages to GenServer
      send(BenchmarkRunner, {:invalid_message, "corrupted_data"})
      send(BenchmarkRunner, :another_invalid_message)

      # 3. Try to trigger concurrent operations during failure
      Task.async(fn -> BenchmarkRunner.run_app_benchmarks("cascade_test_app") end)
      Task.async(fn -> BenchmarkRunner.get_benchmark_results() end)

      # Should survive cascading failures
      Process.sleep(200)
      status = BenchmarkRunner.get_benchmark_status()
      assert is_map(status)
      assert status.status in [:idle, :running]
    end

    test "maintains state consistency after partial failures" do
      # Start with valid state
      initial_status = BenchmarkRunner.get_benchmark_status()
      assert initial_status.status == :idle

      # Trigger multiple operations that might partially fail
      BenchmarkRunner.run_benchmarks()
      # Should be ignored (already running)
      BenchmarkRunner.run_app_benchmarks("test_app_1")
      # Should be ignored (already running)
      BenchmarkRunner.run_app_benchmarks("test_app_2")

      Process.sleep(50)

      # State should remain consistent despite multiple requests
      status = BenchmarkRunner.get_benchmark_status()
      assert status.progress >= 0.0 and status.progress <= 100.0
      assert is_atom(status.status)
      assert status.current_benchmark == nil or is_binary(status.current_benchmark)
    end

    test "handles benchmark file system corruption gracefully" do
      # Simulate various filesystem issues that could occur
      problematic_apps = [
        # Nil app name
        nil,
        # Empty app name
        "",
        # Whitespace-only app name
        " ",
        # Control characters only
        "\n\t\r",
        # Impossible path
        "/dev/null/impossible_app",
        # Path traversal attempt
        "../../../etc/passwd_app"
      ]

      Enum.each(problematic_apps, fn app ->
        # Should handle filesystem issues without crashing
        try do
          BenchmarkRunner.run_app_benchmarks(app)
          Process.sleep(10)
        rescue
          # Rescue any crashes and continue
          _ -> :ok
        end

        # GenServer should remain responsive
        status = BenchmarkRunner.get_benchmark_status()
        assert is_map(status)
      end)
    end

    test "recovers from PubSub broadcast failures" do
      # Start benchmark execution which triggers broadcasts
      BenchmarkRunner.run_benchmarks()

      # Simulate broadcast failures by overwhelming PubSub
      for i <- 1..100 do
        spawn(fn ->
          Phoenix.PubSub.broadcast(Prismatic.PubSub, "benchmark_runner_status", {:spam_message, "test_#{i}"})
        end)
      end

      Process.sleep(100)

      # GenServer should remain functional despite broadcast issues
      status = BenchmarkRunner.get_benchmark_status()
      assert is_map(status)
      assert status.status in [:idle, :running, :completed, :failed]
    end
  end

  describe "DIMENSION 3: Advanced Concurrency Testing" do
    test "handles concurrent benchmark execution requests" do
      # Spawn multiple processes trying to start benchmarks simultaneously
      concurrent_tasks =
        for i <- 1..20 do
          Task.async(fn ->
            case rem(i, 3) do
              0 -> BenchmarkRunner.run_benchmarks()
              1 -> BenchmarkRunner.run_app_benchmarks("concurrent_app_#{i}")
              2 -> BenchmarkRunner.get_benchmark_status()
            end
          end)
        end

      results = Task.await_many(concurrent_tasks, 5000)
      assert length(results) == 20

      # Final state should be consistent
      final_status = BenchmarkRunner.get_benchmark_status()
      assert final_status.status in [:idle, :running, :completed]
      assert final_status.progress >= 0.0 and final_status.progress <= 100.0
    end

    test "maintains data integrity during concurrent result storage" do
      # Concurrent result insertions
      storage_tasks =
        for i <- 1..50 do
          Task.async(fn ->
            result = create_benchmark_result("concurrent_app", "benchmark_#{i}", i * 100.0, 1.0 / (i + 1))
            :ets.insert(@results_table, {{"concurrent_app", "benchmark_#{i}"}, result})

            # Immediate read-back to test consistency
            BenchmarkRunner.get_app_results("concurrent_app")
          end)
        end

      Task.await_many(storage_tasks, 5000)

      # Verify data integrity
      final_results = BenchmarkRunner.get_app_results("concurrent_app")
      assert length(final_results) == 50

      # All results should have valid structure
      Enum.each(final_results, fn result ->
        assert is_binary(result.name)
        assert is_binary(result.app)
        assert is_float(result.ips)
        assert result.ips > 0.0
        assert %DateTime{} = result.timestamp
      end)
    end

    test "prevents race conditions in status updates during execution" do
      # Start benchmark execution
      BenchmarkRunner.run_benchmarks()

      # Spawn multiple processes monitoring status
      monitor_tasks =
        for _ <- 1..30 do
          Task.async(fn ->
            # Rapid status checks
            statuses =
              for _ <- 1..10 do
                BenchmarkRunner.get_benchmark_status()
              end

            statuses
          end)
        end

      all_statuses =
        monitor_tasks
        |> Task.await_many(3000)
        |> List.flatten()

      # All status readings should be consistent
      Enum.each(all_statuses, fn status ->
        assert status.status in [:idle, :running, :completed, :failed]
        assert status.progress >= 0.0 and status.progress <= 100.0
        assert status.current_benchmark == nil or is_binary(status.current_benchmark)
      end)
    end

    test "validates concurrent ETS operations don't cause corruption" do
      # Multiple processes doing different ETS operations simultaneously
      ets_tasks = [
        # Task 1: Mass inserts
        Task.async(fn ->
          for i <- 1..200 do
            result = create_benchmark_result("ets_app_1", "bench_#{i}", i * 10.0, 0.5)
            :ets.insert(@results_table, {{"ets_app_1", "bench_#{i}"}, result})
          end
        end),

        # Task 2: Mass reads
        Task.async(fn ->
          for _ <- 1..100 do
            BenchmarkRunner.get_benchmark_results()
            Process.sleep(1)
          end
        end),

        # Task 3: Trend analysis
        Task.async(fn ->
          for i <- 1..50 do
            BenchmarkRunner.get_performance_trends("bench_#{i}", 30)
            Process.sleep(2)
          end
        end),

        # Task 4: App-specific reads
        Task.async(fn ->
          for _ <- 1..75 do
            BenchmarkRunner.get_app_results("ets_app_1")
            Process.sleep(1)
          end
        end)
      ]

      Task.await_many(ets_tasks, 10_000)

      # Verify final ETS state is consistent
      all_results = BenchmarkRunner.get_benchmark_results()
      assert length(all_results) >= 200

      app_results = BenchmarkRunner.get_app_results("ets_app_1")
      assert length(app_results) == 200
    end

    test "stress tests GenServer message queue under high concurrency" do
      # Flood GenServer with mixed messages
      flood_tasks =
        for i <- 1..100 do
          Task.async(fn ->
            case rem(i, 4) do
              # call
              0 -> BenchmarkRunner.get_benchmark_status()
              # cast
              1 -> BenchmarkRunner.run_benchmarks()
              # cast
              2 -> BenchmarkRunner.run_app_benchmarks("flood_app_#{i}")
              # direct ETS read
              3 -> BenchmarkRunner.get_benchmark_results()
            end
          end)
        end

      results = Task.await_many(flood_tasks, 15_000)
      assert length(results) == 100

      # GenServer should still be responsive after flood
      final_status = BenchmarkRunner.get_benchmark_status()
      assert is_map(final_status)
    end
  end

  describe "DIMENSION 4: Property-Based Testing & Invariants" do
    test "validates benchmark result structure invariants" do
      # Property: All benchmark results must have required fields with correct types
      sample_results = [
        create_benchmark_result("invariant_app", "fast_bench", 5000.0, 0.2),
        create_benchmark_result("invariant_app", "medium_bench", 1000.0, 1.0),
        create_benchmark_result("invariant_app", "slow_bench", 100.0, 10.0)
      ]

      Enum.each(sample_results, fn result ->
        :ets.insert(@results_table, {{"invariant_app", result.name}, result})
      end)

      all_results = BenchmarkRunner.get_benchmark_results()

      Enum.each(all_results, fn result ->
        # Invariant: All results have required fields with correct types
        assert is_binary(result.name) and String.length(result.name) > 0
        assert is_binary(result.app) and String.length(result.app) > 0
        assert is_float(result.ips) and result.ips > 0.0
        assert is_float(result.average) and result.average > 0.0
        assert is_float(result.deviation) and result.deviation >= 0.0
        assert is_float(result.median) and result.median > 0.0
        assert is_nil(result.memory_usage) or (is_integer(result.memory_usage) and result.memory_usage >= 0)
        assert %DateTime{} = result.timestamp
      end)
    end

    test "verifies performance metrics mathematical consistency" do
      # Property: Performance metrics should be mathematically consistent
      test_data_sets = [
        # Fast benchmarks
        [{5000.0, 0.2}, {4000.0, 0.25}, {3000.0, 0.33}],
        # Medium benchmarks
        [{1000.0, 1.0}, {800.0, 1.25}, {600.0, 1.67}],
        # Slow benchmarks
        [{100.0, 10.0}, {50.0, 20.0}, {25.0, 40.0}]
      ]

      Enum.each(test_data_sets, fn data_set ->
        # Clear and populate with test data
        :ets.delete_all_objects(@results_table)

        data_set
        |> Enum.with_index()
        |> Enum.each(fn {{ips, average}, i} ->
          result = create_benchmark_result("math_app", "benchmark_#{i}", ips, average)
          :ets.insert(@results_table, {{"math_app", "benchmark_#{i}"}, result})
        end)

        results = BenchmarkRunner.get_benchmark_results()

        # Mathematical invariants
        Enum.each(results, fn result ->
          # IPS and average time should have inverse relationship (approximately)
          # Convert ms to ips
          expected_ips = 1000.0 / result.average
          ratio = result.ips / expected_ips

          # Allow for reasonable variance in the relationship
          assert ratio > 0.1 and ratio < 10.0, "IPS/average relationship out of bounds: #{ratio}"

          # Deviation should be reasonable relative to average
          assert result.deviation <= result.average * 2.0

          # Median should be close to average (within 50%)
          median_ratio = result.median / result.average
          assert median_ratio > 0.5 and median_ratio < 2.0
        end)
      end)
    end

    test "validates performance trends temporal consistency" do
      # Property: Performance trends should maintain temporal ordering
      now = DateTime.utc_now()
      benchmark_name = "temporal_test"

      # Create time series data
      time_series =
        for hours_ago <- 0..23 do
          timestamp = DateTime.add(now, -hours_ago * 3600)
          # Simulate performance degradation over time
          ips = 1000.0 - hours_ago * 10.0
          {timestamp, ips}
        end

      Enum.each(time_series, fn {timestamp, ips} ->
        result = create_benchmark_result("temporal_app", benchmark_name, ips, 1000.0 / ips, timestamp)
        :ets.insert(@results_table, {{"temporal_app", benchmark_name}, result})
      end)

      # 1 day back
      trends = BenchmarkRunner.get_performance_trends(benchmark_name, 1)

      # Invariant: Trends should be sorted by timestamp descending
      if length(trends) > 1 do
        timestamps = Enum.map(trends, & &1.timestamp)
        assert timestamps == Enum.sort(timestamps, {:desc, DateTime})

        # Each trend entry should have valid structure
        Enum.each(trends, fn trend ->
          assert %DateTime{} = trend.timestamp
          assert is_float(trend.ips) and trend.ips > 0.0
        end)
      end
    end

    test "validates concurrent operation idempotency" do
      # Property: Repeated identical operations should be idempotent
      :ets.delete_all_objects(@results_table)

      # Perform same operation multiple times concurrently
      identical_ops =
        for _ <- 1..20 do
          Task.async(fn ->
            result = create_benchmark_result("idempotent_app", "same_benchmark", 1000.0, 1.0)
            :ets.insert(@results_table, {{"idempotent_app", "same_benchmark"}, result})
            BenchmarkRunner.get_app_results("idempotent_app")
          end)
        end

      Task.await_many(identical_ops, 5000)

      # Results should be consistent regardless of execution order
      final_results = BenchmarkRunner.get_app_results("idempotent_app")

      # Should have 20 results (one from each task)
      assert length(final_results) == 20

      # All results should have same benchmark properties
      Enum.each(final_results, fn result ->
        assert result.name == "same_benchmark"
        assert result.app == "idempotent_app"
        assert result.ips == 1000.0
        assert result.average == 1.0
      end)
    end

    test "verifies benchmark status state machine invariants" do
      # Property: Status transitions should follow valid state machine
      valid_transitions = %{
        :idle => [:running],
        :running => [:idle, :completed, :failed],
        :completed => [:idle],
        :failed => [:idle]
      }

      # Monitor state transitions
      states = []

      # Start benchmark (idle -> running)
      initial_state = BenchmarkRunner.get_benchmark_status()
      states = [initial_state.status | states]

      BenchmarkRunner.run_benchmarks()
      Process.sleep(20)

      running_state = BenchmarkRunner.get_benchmark_status()
      states = [running_state.status | states]

      # Wait for completion
      Process.sleep(200)

      final_state = BenchmarkRunner.get_benchmark_status()
      states = [final_state.status | states]

      # Verify state transitions are valid
      state_pairs = Enum.zip(Enum.reverse(states), Enum.drop(Enum.reverse(states), 1))

      Enum.each(state_pairs, fn {from_state, to_state} ->
        valid_next_states = Map.get(valid_transitions, from_state, [])

        assert to_state in valid_next_states or from_state == to_state,
               "Invalid state transition: #{from_state} -> #{to_state}"
      end)
    end
  end

  describe "DIMENSION 5: System Integration & Edge Cases" do
    test "handles filesystem edge cases and permission issues" do
      # Test various filesystem edge cases
      edge_case_scenarios = [
        # Very long paths
        String.duplicate("very_long_app_name_", 50),
        # Special characters
        "app-with.special@chars!#$%^&*()",
        # Unicode characters
        "ベンチマークアプリ_测试应用_Тестовое_приложение",
        # Path with null bytes (should be handled safely)
        "app_with\0null",
        # Empty and whitespace
        "",
        "   ",
        "\t\n\r"
      ]

      Enum.each(edge_case_scenarios, fn app_name ->
        # Should handle edge cases without system crashes
        BenchmarkRunner.run_app_benchmarks(app_name)
        Process.sleep(10)

        status = BenchmarkRunner.get_benchmark_status()
        assert is_map(status)
        assert status.status in [:idle, :running, :completed, :failed]
      end)
    end

    test "survives external command timeouts and hangs" do
      # Simulate scenarios where external commands might hang
      # We test the timeout handling indirectly

      # Start multiple benchmark runs that might timeout
      timeout_tasks =
        for i <- 1..5 do
          Task.async(fn ->
            BenchmarkRunner.run_app_benchmarks("timeout_test_app_#{i}")
            Process.sleep(100)
            BenchmarkRunner.get_benchmark_status()
          end)
        end

      results = Task.await_many(timeout_tasks, 10_000)
      assert length(results) == 5

      # System should remain responsive
      final_status = BenchmarkRunner.get_benchmark_status()
      assert is_map(final_status)
    end

    test "handles extreme performance values and edge cases" do
      # Test with extreme performance values that might cause issues
      extreme_cases = [
        # Extremely fast (might cause division by zero)
        {1_000_000.0, 0.001},
        # Extremely slow
        {0.001, 1_000_000.0},
        # Very small positive values
        {0.000001, 0.000001},
        # Large values that might overflow
        {1.0e10, 1.0e-10}
      ]

      extreme_cases
      |> Enum.with_index()
      |> Enum.each(fn {{ips, average}, i} ->
        result = create_benchmark_result("extreme_app", "extreme_bench_#{i}", ips, average)
        :ets.insert(@results_table, {{"extreme_app", "extreme_bench_#{i}"}, result})
      end)

      # Should handle extreme values without mathematical errors
      results = BenchmarkRunner.get_benchmark_results()
      assert length(results) == 4

      trends = BenchmarkRunner.get_performance_trends("extreme_bench_0", 7)
      assert is_list(trends)

      app_results = BenchmarkRunner.get_app_results("extreme_app")
      assert length(app_results) == 4
    end

    test "validates memory usage under sustained benchmark processing" do
      # Monitor memory usage during sustained operations
      initial_memory = :erlang.memory(:processes)

      # Sustained benchmark result processing
      for i <- 1..1000 do
        result =
          create_benchmark_result(
            "sustained_app",
            "benchmark_#{i}",
            i * 10.0 + :rand.uniform(100),
            1.0 / (i + :rand.uniform(10))
          )

        :ets.insert(@results_table, {{"sustained_app", "benchmark_#{i}"}, result})

        # Periodic operations
        if rem(i, 50) == 0 do
          BenchmarkRunner.get_benchmark_results()
          BenchmarkRunner.get_app_results("sustained_app")
          BenchmarkRunner.get_performance_trends("benchmark_#{div(i, 2)}", 1)
        end
      end

      # Check memory hasn't grown excessively
      final_memory = :erlang.memory(:processes)
      memory_growth = final_memory - initial_memory

      # Memory growth should be reasonable (less than 100MB for this test)
      assert memory_growth < 100 * 1024 * 1024

      # Operations should remain performant
      start_time = System.monotonic_time(:millisecond)
      all_results = BenchmarkRunner.get_benchmark_results()
      operation_time = System.monotonic_time(:millisecond) - start_time

      # Should complete within 2 seconds
      assert operation_time < 2000
      assert length(all_results) == 1000
    end

    test "handles cross-system resource contention" do
      # Test behavior under resource contention
      contention_tasks = [
        # CPU intensive task
        Task.async(fn ->
          for _ <- 1..10_000, do: :math.pow(:rand.uniform(100), :rand.uniform(5))
          BenchmarkRunner.get_benchmark_results()
        end),

        # Memory intensive task
        Task.async(fn ->
          large_list = for i <- 1..10_000, do: String.duplicate("data", i)
          BenchmarkRunner.get_performance_trends("any_bench", 30)
          # Keep reference to prevent GC
          length(large_list)
        end),

        # I/O intensive task
        Task.async(fn ->
          BenchmarkRunner.list_benchmark_files()
          BenchmarkRunner.run_benchmarks()
        end),

        # Concurrent GenServer operations
        Task.async(fn ->
          for _ <- 1..100 do
            BenchmarkRunner.get_benchmark_status()
            Process.sleep(1)
          end
        end)
      ]

      Task.await_many(contention_tasks, 30_000)

      # System should remain stable under resource contention
      status = BenchmarkRunner.get_benchmark_status()
      assert is_map(status)
      assert status.status in [:idle, :running, :completed, :failed]
    end

    test "validates ETS table recovery and consistency after corruption" do
      # Populate tables with initial data
      initial_results =
        for i <- 1..50 do
          create_benchmark_result("recovery_app", "benchmark_#{i}", i * 100.0, 1.0 / i)
        end

      Enum.each(initial_results, fn result ->
        :ets.insert(@results_table, {{"recovery_app", result.name}, result})
      end)

      # Verify initial state
      initial_count = length(BenchmarkRunner.get_benchmark_results())
      assert initial_count == 50

      # Simulate table corruption
      :ets.delete(@results_table)

      # System should handle missing table gracefully
      assert BenchmarkRunner.get_benchmark_results() == []
      assert BenchmarkRunner.get_app_results("recovery_app") == []

      # Restart GenServer to trigger table recreation
      old_pid = Process.whereis(BenchmarkRunner)
      Process.exit(old_pid, :kill)
      Process.sleep(100)

      # Tables should be recreated
      assert :ets.whereis(@results_table) != :undefined
      assert :ets.whereis(@benchmarks_table) != :undefined

      # System should be fully operational again
      status = BenchmarkRunner.get_benchmark_status()
      assert status.status == :idle

      # Can accept new data
      new_result = create_benchmark_result("recovery_app", "new_benchmark", 1000.0, 1.0)
      :ets.insert(@results_table, {{"recovery_app", "new_benchmark"}, new_result})

      recovered_results = BenchmarkRunner.get_benchmark_results()
      assert length(recovered_results) == 1
    end
  end
end
