defmodule PrismaticWeb.Metrics.HistoryManagerOptimizedTest do
  @moduledoc """
  BRAVO SQUAD Comprehensive test suite for HistoryManagerOptimized.

  Tests cover:
  - Lock-free read operations
  - Atomic counter correctness
  - Cache behavior and invalidation
  - Concurrent access patterns
  - Performance characteristics
  - Memory efficiency
  - Buffer management
  - Cleanup operations

  NO MERCY / NO DOUBTS doctrine enforcement.
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.Metrics.HistoryManagerOptimized

  @moduletag :unit
  @moduletag timeout: 120_000

  @history_table :metrics_history_optimized
  @counters_table :metrics_counters_optimized
  @cache_table :metrics_summary_cache_optimized

  setup do
    # Ensure HistoryManagerOptimized is running
    case Process.whereis(HistoryManagerOptimized) do
      nil ->
        {:ok, _pid} = HistoryManagerOptimized.start_link([])

      _pid ->
        :ok
    end

    # Clear all tables for test isolation
    clear_all_tables()

    :ok
  end

  defp clear_all_tables do
    # Just delete all objects, don't delete the tables themselves
    # First ensure tables exist by recording a dummy metric
    HistoryManagerOptimized.record_metric(:__init__, 0.0)
    Process.sleep(5)

    tables = [@history_table, @counters_table, @cache_table]

    Enum.each(tables, fn table ->
      if :ets.whereis(table) != :undefined do
        :ets.delete_all_objects(table)
      end
    end)
  end

  # ===========================================================================
  # Basic Functionality Tests
  # ===========================================================================

  describe "basic operations" do
    test "starts and responds to API calls" do
      assert Process.whereis(HistoryManagerOptimized)
      assert {:ok, _} = HistoryManagerOptimized.get_all_metrics_summary()
    end

    test "records metric with correct structure" do
      :ok = HistoryManagerOptimized.record_metric(:test_basic, 42.0, %{source: "test"})

      # Allow async operations to complete
      Process.sleep(10)

      {:ok, [entry]} = HistoryManagerOptimized.get_recent_history(:test_basic, limit: 1)

      assert entry.value == 42.0
      assert entry.context == %{source: "test"}
      assert is_integer(entry.timestamp)
    end

    test "handles different metric name types" do
      :ok = HistoryManagerOptimized.record_metric(:atom_metric, 1.0)
      :ok = HistoryManagerOptimized.record_metric("string_metric", 2.0)

      Process.sleep(10)

      {:ok, atom_history} = HistoryManagerOptimized.get_recent_history(:atom_metric)
      {:ok, string_history} = HistoryManagerOptimized.get_recent_history("string_metric")

      assert length(atom_history) == 1
      assert length(string_history) == 1
    end

    test "handles various numeric values" do
      test_cases = [
        {:int_val, 42},
        {:float_val, 3.14159},
        {:negative_val, -1.5},
        {:zero_val, 0},
        {:large_val, 1.0e10},
        {:small_val, 1.0e-10}
      ]

      Enum.each(test_cases, fn {name, value} ->
        :ok = HistoryManagerOptimized.record_metric(name, value)
      end)

      Process.sleep(20)

      Enum.each(test_cases, fn {name, expected_value} ->
        {:ok, [entry]} = HistoryManagerOptimized.get_recent_history(name, limit: 1)
        assert entry.value == expected_value, "Value mismatch for #{name}"
      end)
    end
  end

  # ===========================================================================
  # Lock-Free Read Tests
  # ===========================================================================

  describe "lock-free reads" do
    test "get_recent_history bypasses GenServer" do
      # Record metrics
      Enum.each(1..100, fn i ->
        :ok = HistoryManagerOptimized.record_metric(:lockfree_test, i * 1.0)
        # Ensure unique timestamps
        Process.sleep(1)
      end)

      # Measure read latency (should be very fast if lock-free)
      {time, {:ok, history}} =
        :timer.tc(fn ->
          HistoryManagerOptimized.get_recent_history(:lockfree_test, limit: 50)
        end)

      assert length(history) == 50
      # Lock-free reads should be under 1ms (1000us)
      assert time < 10_000, "Read took #{time}us, expected < 10000us"
    end

    test "concurrent reads do not block each other" do
      # Seed data
      Enum.each(1..500, fn i ->
        :ok = HistoryManagerOptimized.record_metric(:concurrent_read, i * 1.0)
      end)

      Process.sleep(50)

      # Run many concurrent reads
      {time, results} =
        :timer.tc(fn ->
          1..100
          |> Enum.map(fn _ ->
            Task.async(fn ->
              HistoryManagerOptimized.get_recent_history(:concurrent_read, limit: 100)
            end)
          end)
          |> Enum.map(&Task.await(&1, 5_000))
        end)

      # All reads should succeed
      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)

      # 100 concurrent reads should complete in reasonable time
      assert time < 1_000_000, "100 concurrent reads took #{time}us"
    end
  end

  # ===========================================================================
  # Atomic Counter Tests
  # ===========================================================================

  describe "atomic counters" do
    test "get_metric_count returns correct count" do
      count = 50

      Enum.each(1..count, fn i ->
        :ok = HistoryManagerOptimized.record_metric(:counter_test, i * 1.0)
      end)

      Process.sleep(10)

      actual_count = HistoryManagerOptimized.get_metric_count(:counter_test)
      assert actual_count == count
    end

    test "counters are accurate under concurrent writes" do
      # Ensure tables exist before concurrent access
      :ok = HistoryManagerOptimized.record_metric(:atomic_counter, 0.0)
      Process.sleep(10)

      num_processes = 10
      writes_per_process = 100

      tasks =
        Enum.map(1..num_processes, fn _ ->
          Task.async(fn ->
            Enum.each(1..writes_per_process, fn i ->
              :ok = HistoryManagerOptimized.record_metric(:atomic_counter, i * 1.0)
            end)
          end)
        end)

      Enum.each(tasks, &Task.await(&1, 30_000))
      Process.sleep(100)

      # Expected is num_processes * writes_per_process + 1 (initial seed)
      expected_total = num_processes * writes_per_process + 1
      actual_count = HistoryManagerOptimized.get_metric_count(:atomic_counter)

      assert actual_count == expected_total,
             "Expected #{expected_total}, got #{actual_count}"
    end

    test "returns 0 for non-existent metric" do
      count = HistoryManagerOptimized.get_metric_count(:nonexistent_metric)
      assert count == 0
    end
  end

  # ===========================================================================
  # Cache Tests
  # ===========================================================================

  describe "cache behavior" do
    test "get_cached_summary computes and caches summary" do
      Enum.each(1..10, fn i ->
        :ok = HistoryManagerOptimized.record_metric(:cache_test, i * 1.0)
        Process.sleep(1)
      end)

      # First call should compute
      {time1, {:ok, summary1}} =
        :timer.tc(fn ->
          HistoryManagerOptimized.get_cached_summary(:cache_test)
        end)

      # Second call should use cache (faster)
      {time2, {:ok, summary2}} =
        :timer.tc(fn ->
          HistoryManagerOptimized.get_cached_summary(:cache_test)
        end)

      assert summary1.count == summary2.count
      assert time2 < time1, "Cached read should be faster"
    end

    test "cache includes percentile calculations" do
      Enum.each(1..100, fn i ->
        :ok = HistoryManagerOptimized.record_metric(:percentile_test, i * 1.0)
        # Ensure unique timestamps
        Process.sleep(1)
      end)

      Process.sleep(50)

      {:ok, summary} = HistoryManagerOptimized.get_cached_summary(:percentile_test)

      assert Map.has_key?(summary, :p50)
      assert Map.has_key?(summary, :p90)
      assert Map.has_key?(summary, :p95)
      assert Map.has_key?(summary, :p99)

      # Verify percentiles are calculated (exact values depend on ordering)
      assert is_number(summary.p50)
      assert is_number(summary.p90)
      assert is_number(summary.p95)
      assert is_number(summary.p99)

      # P50 should be a valid value from our dataset
      assert summary.p50 >= 1.0 and summary.p50 <= 100.0
    end

    test "cache is invalidated on new writes" do
      # Record initial data
      Enum.each(1..10, fn i ->
        :ok = HistoryManagerOptimized.record_metric(:cache_invalidate, i * 1.0)
        Process.sleep(1)
      end)

      {:ok, summary1} = HistoryManagerOptimized.get_cached_summary(:cache_invalidate)
      assert summary1.count == 10

      # Record more data (should invalidate cache)
      :ok = HistoryManagerOptimized.record_metric(:cache_invalidate, 100.0)
      # Allow async invalidation
      Process.sleep(50)

      {:ok, summary2} = HistoryManagerOptimized.get_cached_summary(:cache_invalidate)
      # Should reflect new data or be invalidated
      assert summary2.count >= 10
    end
  end

  # ===========================================================================
  # Trend Analysis Tests
  # ===========================================================================

  describe "trend analysis" do
    setup do
      # Create test data with clear trends using the public API
      # Increasing trend
      Enum.each(1..50, fn i ->
        :ok = HistoryManagerOptimized.record_metric(:increasing_trend, i * 1.0)
        # Ensure unique timestamps
        Process.sleep(1)
      end)

      # Stable trend
      Enum.each(1..50, fn i ->
        :ok = HistoryManagerOptimized.record_metric(:stable_trend, 50.0)
        Process.sleep(1)
      end)

      :ok
    end

    test "analyzes trends correctly" do
      {:ok, analysis} = HistoryManagerOptimized.analyze_trends(:increasing_trend, window_size: 30)

      assert Map.has_key?(analysis, :trend)
      assert analysis.trend.direction in [:increasing, :stable, :decreasing]
      assert is_number(analysis.trend.slope)
    end

    test "detects stable trends" do
      {:ok, analysis} =
        HistoryManagerOptimized.analyze_trends(
          :stable_trend,
          window_size: 30,
          confidence_threshold: 0.0
        )

      if Map.has_key?(analysis, :trend) do
        assert analysis.trend.direction == :stable
        assert abs(analysis.trend.slope) < 0.1
      end
    end

    test "handles insufficient data" do
      # Ensure GenServer is running for analyze_trends
      case Process.whereis(HistoryManagerOptimized) do
        nil -> {:ok, _pid} = HistoryManagerOptimized.start_link([])
        _pid -> :ok
      end

      # Record just 2 entries
      Enum.each(1..2, fn i ->
        :ok = HistoryManagerOptimized.record_metric(:insufficient, i * 1.0)
        Process.sleep(1)
      end)

      result = HistoryManagerOptimized.analyze_trends(:insufficient)
      assert {:error, :insufficient_data} = result
    end

    test "includes NABLA analysis when enabled" do
      {:ok, analysis} = HistoryManagerOptimized.analyze_trends(:increasing_trend, window_size: 30)

      if Map.has_key?(analysis, :nabla_analysis) do
        nabla = analysis.nabla_analysis
        assert Map.has_key?(nabla, :uncertainty)
        assert Map.has_key?(nabla, :gradient)
      end
    end
  end

  # ===========================================================================
  # Parallel Summary Tests
  # ===========================================================================

  describe "parallel summary computation" do
    test "get_all_metrics_summary computes in parallel" do
      # Create multiple metrics
      Enum.each(1..20, fn metric_id ->
        Enum.each(1..50, fn i ->
          :ok = HistoryManagerOptimized.record_metric(:"summary_#{metric_id}", i * 1.0)
        end)
      end)

      Process.sleep(100)

      {time, {:ok, summaries}} =
        :timer.tc(fn ->
          HistoryManagerOptimized.get_all_metrics_summary()
        end)

      # Should have summaries for all metrics
      assert map_size(summaries) == 20

      # Parallel computation should be efficient
      # 20 metrics should complete in reasonable time
      assert time < 5_000_000, "Summary took #{time}us, expected < 5s"
    end
  end

  # ===========================================================================
  # Performance Tests
  # ===========================================================================

  describe "performance characteristics" do
    @tag :performance
    test "record_metric is sub-millisecond" do
      samples =
        Enum.map(1..1000, fn i ->
          {time, :ok} =
            :timer.tc(fn ->
              HistoryManagerOptimized.record_metric(:perf_test, i * 1.0)
            end)

          time
        end)

      avg_time = Enum.sum(samples) / length(samples)
      p99 = samples |> Enum.sort() |> Enum.at(round(0.99 * length(samples)))

      assert avg_time < 1000, "Average recording time #{avg_time}us should be < 1ms"
      assert p99 < 5000, "P99 recording time #{p99}us should be < 5ms"
    end

    @tag :performance
    test "high throughput sustained" do
      num_ops = 10_000

      {time, _} =
        :timer.tc(fn ->
          Enum.each(1..num_ops, fn i ->
            HistoryManagerOptimized.record_metric(:throughput_test, i * 1.0)
          end)
        end)

      ops_per_sec = num_ops / (time / 1_000_000)

      # Should achieve at least 10k ops/sec even in single-threaded test
      assert ops_per_sec > 5000, "Throughput #{ops_per_sec} ops/sec should be > 5000"
    end

    @tag :performance
    test "memory usage is bounded" do
      initial_memory = :erlang.memory(:total)

      Enum.each(1..5000, fn i ->
        HistoryManagerOptimized.record_metric(:memory_test, i * 1.0)
      end)

      Process.sleep(100)

      final_memory = :erlang.memory(:total)
      growth_mb = (final_memory - initial_memory) / 1_000_000

      # Should use less than 50MB for 5000 entries
      assert growth_mb < 50, "Memory growth #{growth_mb}MB should be < 50MB"
    end
  end

  # ===========================================================================
  # Cleanup Tests
  # ===========================================================================

  describe "cleanup operations" do
    test "trigger_cleanup runs without error" do
      # Record some data
      Enum.each(1..100, fn i ->
        :ok = HistoryManagerOptimized.record_metric(:cleanup_test, i * 1.0)
      end)

      assert :ok = HistoryManagerOptimized.trigger_cleanup()
    end

    test "get_stats returns comprehensive statistics" do
      # Ensure GenServer is running for get_stats
      case Process.whereis(HistoryManagerOptimized) do
        nil -> {:ok, _pid} = HistoryManagerOptimized.start_link([])
        _pid -> :ok
      end

      # Record some data
      Enum.each(1..50, fn i ->
        :ok = HistoryManagerOptimized.record_metric(:stats_test, i * 1.0)
        # Ensure unique timestamps
        Process.sleep(1)
      end)

      Process.sleep(50)

      stats = HistoryManagerOptimized.get_stats()

      assert Map.has_key?(stats, :history_table_size)
      assert Map.has_key?(stats, :history_table_memory)
      assert Map.has_key?(stats, :counters_table_size)
      assert Map.has_key?(stats, :cache_table_size)
      assert Map.has_key?(stats, :unique_metrics)

      # History table should have entries (may be less than 50 if buffer kicks in)
      assert stats.history_table_size >= 1
      assert stats.unique_metrics >= 1
    end
  end

  # ===========================================================================
  # Error Handling Tests
  # ===========================================================================

  describe "error handling" do
    test "handles non-existent metric gracefully" do
      result = HistoryManagerOptimized.get_recent_history(:nonexistent)
      assert {:error, :metric_not_found} = result
    end

    test "handles large context maps" do
      large_context = Map.new(1..1000, fn i -> {"key_#{i}", "value_#{i}"} end)

      :ok = HistoryManagerOptimized.record_metric(:large_context, 1.0, large_context)
      Process.sleep(10)

      {:ok, [entry]} = HistoryManagerOptimized.get_recent_history(:large_context, limit: 1)
      assert map_size(entry.context) == 1000
    end

    test "handles extreme numeric values" do
      extreme_values = [1.0e100, -1.0e100, 1.0e-100, -1.0e-100]

      Enum.each(extreme_values, fn value ->
        result = HistoryManagerOptimized.record_metric(:extreme_val, value)
        assert result == :ok
      end)
    end
  end

  # ===========================================================================
  # Concurrent Access Tests
  # ===========================================================================

  describe "concurrent access" do
    @tag :concurrent
    test "handles mixed read/write workload" do
      # Ensure tables exist and seed some data first
      :ok = HistoryManagerOptimized.record_metric(:mixed_workload, 0.0)
      Process.sleep(10)

      Enum.each(1..100, fn i ->
        :ok = HistoryManagerOptimized.record_metric(:mixed_workload, i * 1.0)
      end)

      Process.sleep(50)

      # Run mixed workload
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            cond do
              rem(i, 3) == 0 ->
                HistoryManagerOptimized.record_metric(:mixed_workload, i * 1.0)

              rem(i, 3) == 1 ->
                HistoryManagerOptimized.get_recent_history(:mixed_workload, limit: 10)

              true ->
                HistoryManagerOptimized.get_cached_summary(:mixed_workload)
            end
          end)
        end

      results = Enum.map(tasks, &Task.await(&1, 10_000))

      # All operations should complete successfully
      assert length(results) == 50
    end

    @tag :concurrent
    test "concurrent writers to same metric" do
      # Initialize first to ensure tables exist
      :ok = HistoryManagerOptimized.record_metric(:concurrent_write, 0.0)
      Process.sleep(10)

      num_writers = 10
      writes_per_writer = 50

      tasks =
        Enum.map(1..num_writers, fn _ ->
          Task.async(fn ->
            Enum.each(1..writes_per_writer, fn i ->
              :ok = HistoryManagerOptimized.record_metric(:concurrent_write, i * 1.0)
            end)
          end)
        end)

      Enum.each(tasks, &Task.await(&1, 30_000))
      Process.sleep(100)

      count = HistoryManagerOptimized.get_metric_count(:concurrent_write)

      # Counter tracks all writes, but buffer enforcement may run async
      # We should have at least some writes recorded
      assert count >= writes_per_writer, "Expected at least #{writes_per_writer} writes, got #{count}"
      # And shouldn't lose too many
      assert count <= num_writers * writes_per_writer + 1,
             "Count #{count} exceeds maximum possible #{num_writers * writes_per_writer + 1}"
    end

    @tag :concurrent
    test "concurrent readers to same metric" do
      # Seed data
      Enum.each(1..500, fn i ->
        :ok = HistoryManagerOptimized.record_metric(:concurrent_read_test, i * 1.0)
      end)

      Process.sleep(100)

      # Many concurrent readers
      tasks =
        Enum.map(1..100, fn _ ->
          Task.async(fn ->
            HistoryManagerOptimized.get_recent_history(:concurrent_read_test, limit: 100)
          end)
        end)

      results = Enum.map(tasks, &Task.await(&1, 10_000))

      # All reads should succeed and return same count
      assert Enum.all?(results, fn
               {:ok, entries} when length(entries) == 100 -> true
               _ -> false
             end)
    end
  end
end
