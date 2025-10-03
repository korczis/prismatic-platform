defmodule Prismatic.Performance.OptimizerTest do
  use ExUnit.Case, async: true

  alias Prismatic.Performance.{
    Optimizer,
    ResultCache,
    ParallelCoordinator,
    PerformanceMonitor
  }

  setup do
    # Start performance optimization components
    {:ok, _cache} = start_supervised(ResultCache)
    {:ok, _coordinator} = start_supervised(ParallelCoordinator)
    {:ok, _monitor} = start_supervised(PerformanceMonitor)
    {:ok, _optimizer} = start_supervised(Optimizer)

    on_exit(fn ->
      ResultCache.clear_all()
      PerformanceMonitor.reset()
    end)

    :ok
  end

  describe "result caching" do
    test "caches investigation results" do
      key = "test-entity-123"
      value = %{investigation_id: "inv-abc", results: %{test: true}}

      # First access - cache miss
      assert :miss = ResultCache.get(key)

      # Store in cache
      :ok = ResultCache.put(key, value, ttl: 5000)

      # Second access - cache hit
      assert {:ok, ^value} = ResultCache.get(key)
    end

    test "respects TTL expiration" do
      key = "test-entity-ttl"
      value = %{data: "expires soon"}

      # Store with short TTL
      :ok = ResultCache.put(key, value, ttl: 100)

      # Immediately available
      assert {:ok, ^value} = ResultCache.get(key)

      # Wait for expiration
      Process.sleep(150)

      # Should be expired
      assert :miss = ResultCache.get(key)
    end

    test "provides cache statistics" do
      # Populate cache
      for i <- 1..10 do
        ResultCache.put("key-#{i}", %{data: i}, ttl: 5000)
      end

      {:ok, stats} = ResultCache.stats()

      assert stats.size == 10
      assert stats.max_size > 0
      assert stats.memory_bytes > 0
    end

    test "tracks hit rate" do
      key = "hit-rate-test"
      value = %{data: "test"}

      # Prime cache
      ResultCache.put(key, value, ttl: 5000)

      # Generate hits
      for _i <- 1..5 do
        {:ok, _} = ResultCache.get(key)
      end

      # Generate misses
      for i <- 1..5 do
        :miss = ResultCache.get("miss-key-#{i}")
      end

      {:ok, stats} = ResultCache.stats()
      assert stats.hit_count == 5
      assert stats.miss_count == 5
      assert stats.hit_rate == 50.0
    end
  end

  describe "performance monitoring" do
    test "records investigation metrics" do
      PerformanceMonitor.record_investigation(%{
        investigation_id: "inv-test-1",
        duration: 12_500,
        cached: false,
        success: true
      })

      {:ok, metrics} = PerformanceMonitor.get_metrics()

      assert metrics.investigations.total == 1
      assert metrics.investigations.avg_duration == 12_500
    end

    test "calculates percentiles correctly" do
      # Record multiple investigations with varying durations
      durations = [5000, 10_000, 15_000, 20_000, 25_000, 30_000, 35_000, 40_000, 45_000, 50_000]

      for duration <- durations do
        PerformanceMonitor.record_investigation(%{
          investigation_id: "inv-#{duration}",
          duration: duration,
          cached: false,
          success: true
        })
      end

      {:ok, metrics} = PerformanceMonitor.get_metrics()

      assert metrics.investigations.total == 10
      assert metrics.investigations.p50 > 0
      assert metrics.investigations.p95 > metrics.investigations.p50
      assert metrics.investigations.p99 >= metrics.investigations.p95
    end

    test "tracks success rate" do
      # Record successful investigations
      for i <- 1..8 do
        PerformanceMonitor.record_investigation(%{
          investigation_id: "inv-success-#{i}",
          duration: 10_000,
          cached: false,
          success: true
        })
      end

      # Record failed investigations
      for i <- 1..2 do
        PerformanceMonitor.record_investigation(%{
          investigation_id: "inv-fail-#{i}",
          duration: 5_000,
          cached: false,
          success: false
        })
      end

      {:ok, metrics} = PerformanceMonitor.get_metrics()

      assert metrics.investigations.total == 10
      assert metrics.investigations.success_rate == 80.0
    end

    test "exports Prometheus format" do
      PerformanceMonitor.record_investigation(%{
        investigation_id: "inv-prometheus",
        duration: 15_000,
        cached: false,
        success: true
      })

      {:ok, prometheus_text} = PerformanceMonitor.get_prometheus_metrics()

      assert prometheus_text =~ "prismatic_investigations_total"
      assert prometheus_text =~ "prismatic_investigation_duration_milliseconds"
      assert prometheus_text =~ "prismatic_cache_hit_rate"
    end
  end

  describe "optimization integration" do
    # Requires full investigation setup
    @tag :skip
    test "optimizes investigation execution" do
      entity_id = "12345678"
      context = %{entity_type: :company, entity_name: "Test Company"}

      # First execution - no cache
      start_time = System.monotonic_time(:millisecond)
      {:ok, investigation_id} = Optimizer.optimize_investigation(entity_id, context)
      duration_uncached = System.monotonic_time(:millisecond) - start_time

      # Second execution - should use cache
      start_time = System.monotonic_time(:millisecond)
      {:ok, ^investigation_id} = Optimizer.optimize_investigation(entity_id, context)
      duration_cached = System.monotonic_time(:millisecond) - start_time

      # Cached execution should be significantly faster
      assert duration_cached < duration_uncached / 2
    end
  end

  describe "performance benchmarking" do
    test "measures cache performance" do
      # Benchmark cache operations
      key = "benchmark-key"
      value = %{data: "benchmark value"}

      # Measure write performance
      write_times =
        for _i <- 1..1000 do
          start = System.monotonic_time(:microsecond)
          ResultCache.put(key, value, ttl: 5000)
          System.monotonic_time(:microsecond) - start
        end

      avg_write_time = Enum.sum(write_times) / length(write_times)
      # Should be sub-100 microseconds
      assert avg_write_time < 100

      # Measure read performance
      read_times =
        for _i <- 1..1000 do
          start = System.monotonic_time(:microsecond)
          ResultCache.get(key)
          System.monotonic_time(:microsecond) - start
        end

      avg_read_time = Enum.sum(read_times) / length(read_times)
      # Should be sub-50 microseconds
      assert avg_read_time < 50
    end

    test "measures concurrent cache access" do
      key = "concurrent-key"
      value = %{data: "concurrent value"}

      ResultCache.put(key, value, ttl: 5000)

      # Spawn multiple concurrent readers
      tasks =
        for _i <- 1..100 do
          Task.async(fn ->
            start = System.monotonic_time(:microsecond)
            {:ok, _} = ResultCache.get(key)
            System.monotonic_time(:microsecond) - start
          end)
        end

      durations = Task.await_many(tasks, 5000)
      avg_duration = Enum.sum(durations) / length(durations)

      # Concurrent reads should still be fast
      assert avg_duration < 100
    end
  end
end
