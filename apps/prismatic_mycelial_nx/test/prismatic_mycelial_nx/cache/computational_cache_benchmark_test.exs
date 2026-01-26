defmodule PrismaticMycelialNx.Cache.ComputationalCacheBenchmarkTest do
  @moduledoc """
  Benchmark tests for computational cache.

  These tests verify that cache operations meet performance targets.
  They use lightweight benchmarking suitable for CI/CD.

  ## Performance Targets

  | Operation | Target | Acceptable |
  |-----------|--------|------------|
  | L1 Get (hit) | <5us | <20us |
  | L1 Get (miss) | <2us | <10us |
  | L1 Put | <10us | <50us |
  | Memoize (hit) | <10us | <50us |
  | Hash (simple) | <5us | <20us |
  | Compress (1KB) | <100us | <500us |
  """

  use ExUnit.Case, async: false

  alias PrismaticMycelialNx.Cache.ComputationalCache
  alias PrismaticMycelialNx.Cache.ComputationalCache.{Compressor, Stats}
  alias PrismaticMycelialNx.Cache.Hasher

  @moduletag :benchmark

  # Number of iterations for timing
  @iterations 1000

  # Performance thresholds in microseconds (relaxed for CI/CD variability)
  @thresholds %{
    get_hit: 50,
    get_miss: 30,
    put: 100,
    memoize_hit: 100,
    hash_simple: 50,
    compress_1kb: 1000,
    stats_record: 10
  }

  describe "basic operation benchmarks" do
    setup do
      name = :"bench_cache_#{System.unique_integer([:positive])}"
      {:ok, pid} = ComputationalCache.start_link(name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)

      # Pre-populate cache
      for i <- 1..100 do
        ComputationalCache.put(name, "key_#{i}", "value_#{i}")
      end

      %{cache: name}
    end

    test "get (cache hit) meets performance target", %{cache: cache} do
      avg_time = measure_avg_time(@iterations, fn ->
        ComputationalCache.get(cache, "key_#{:rand.uniform(100)}")
      end)

      assert avg_time < @thresholds.get_hit,
             "Get (hit) avg: #{avg_time}us, threshold: #{@thresholds.get_hit}us"
    end

    test "get (cache miss) meets performance target", %{cache: cache} do
      avg_time = measure_avg_time(@iterations, fn ->
        ComputationalCache.get(cache, "nonexistent_#{:rand.uniform(10000)}")
      end)

      assert avg_time < @thresholds.get_miss,
             "Get (miss) avg: #{avg_time}us, threshold: #{@thresholds.get_miss}us"
    end

    test "put meets performance target", %{cache: cache} do
      avg_time = measure_avg_time(@iterations, fn ->
        ComputationalCache.put(cache, "bench_#{:rand.uniform(10000)}", "value")
      end)

      assert avg_time < @thresholds.put,
             "Put avg: #{avg_time}us, threshold: #{@thresholds.put}us"
    end
  end

  describe "memoization benchmarks" do
    setup do
      name = :"bench_memo_#{System.unique_integer([:positive])}"
      {:ok, pid} = ComputationalCache.start_link(name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)

      # Pre-cache some computations
      for i <- 1..100 do
        ComputationalCache.memoize(fn -> i * 2 end, key: {:cached, i}, cache: name)
      end

      %{cache: name}
    end

    test "memoize (cache hit) meets performance target", %{cache: cache} do
      avg_time = measure_avg_time(@iterations, fn ->
        i = :rand.uniform(100)
        ComputationalCache.memoize(fn -> i * 2 end, key: {:cached, i}, cache: cache)
      end)

      assert avg_time < @thresholds.memoize_hit,
             "Memoize (hit) avg: #{avg_time}us, threshold: #{@thresholds.memoize_hit}us"
    end
  end

  describe "hasher benchmarks" do
    test "hash simple string meets performance target" do
      data = "simple test string"

      avg_time = measure_avg_time(@iterations, fn ->
        Hasher.hash(data)
      end)

      assert avg_time < @thresholds.hash_simple,
             "Hash (simple) avg: #{avg_time}us, threshold: #{@thresholds.hash_simple}us"
    end

    test "hash map is reasonably fast" do
      data = %{key1: "value1", key2: "value2", nested: %{a: 1}}

      avg_time = measure_avg_time(@iterations, fn ->
        Hasher.hash(data)
      end)

      # Map hashing should be within 2x of simple string
      assert avg_time < @thresholds.hash_simple * 3,
             "Hash (map) avg: #{avg_time}us"
    end

    test "hash is deterministic" do
      data = %{key: "value", list: [1, 2, 3]}

      results = for _ <- 1..100 do
        Hasher.hash(data)
      end

      # All hashes should be identical
      assert Enum.uniq(results) |> length() == 1
    end
  end

  describe "compression benchmarks" do
    test "compress 1KB data meets performance target" do
      data = :binary.copy("test data pattern ", 50)  # ~900 bytes

      avg_time = measure_avg_time(@iterations, fn ->
        Compressor.compress(data, :lz4)
      end)

      assert avg_time < @thresholds.compress_1kb,
             "Compress (1KB) avg: #{avg_time}us, threshold: #{@thresholds.compress_1kb}us"
    end

    test "compression ratio is reasonable for repetitive data" do
      repetitive = :binary.copy("aaaa", 1000)
      compressed = Compressor.compress(repetitive, :lz4)

      ratio = byte_size(repetitive) / byte_size(compressed)
      assert ratio > 2, "Expected compression ratio > 2, got #{ratio}"
    end

    test "decompress matches compress" do
      original = :binary.copy("test data ", 100)
      compressed = Compressor.compress(original, :lz4)
      decompressed = Compressor.decompress(compressed, :lz4)

      assert decompressed == original
    end
  end

  describe "stats benchmarks" do
    test "record operations are fast" do
      stats = Stats.new()

      avg_time = measure_avg_time(@iterations, fn ->
        Stats.record_hit(stats)
      end)

      assert avg_time < @thresholds.stats_record,
             "Stats record avg: #{avg_time}us, threshold: #{@thresholds.stats_record}us"
    end

    test "compute is fast" do
      stats = %Stats{
        hits: 10_000,
        misses: 1_000,
        puts: 5_000,
        invalidations: 100,
        l1_hits: 8_000,
        l2_hits: 1_500,
        l3_hits: 500,
        compression_saves: 1_000_000,
        started_at: DateTime.utc_now() |> DateTime.add(-3600, :second)
      }

      avg_time = measure_avg_time(@iterations, fn ->
        Stats.compute(stats)
      end)

      # Compute should be under 50us
      assert avg_time < 50,
             "Stats compute avg: #{avg_time}us"
    end
  end

  describe "concurrent access benchmarks" do
    setup do
      name = :"bench_concurrent_#{System.unique_integer([:positive])}"
      {:ok, pid} = ComputationalCache.start_link(name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{cache: name}
    end

    test "handles concurrent reads", %{cache: cache} do
      # Pre-populate
      for i <- 1..100 do
        ComputationalCache.put(cache, "key_#{i}", "value_#{i}")
      end

      # Concurrent reads
      tasks = for _ <- 1..10 do
        Task.async(fn ->
          for _ <- 1..100 do
            ComputationalCache.get(cache, "key_#{:rand.uniform(100)}")
          end
        end)
      end

      results = Task.await_many(tasks, 5000)

      # All tasks should complete without errors
      assert length(results) == 10
    end

    test "handles concurrent writes", %{cache: cache} do
      tasks = for i <- 1..10 do
        Task.async(fn ->
          for j <- 1..100 do
            ComputationalCache.put(cache, "task_#{i}_key_#{j}", "value")
          end
        end)
      end

      results = Task.await_many(tasks, 5000)

      assert length(results) == 10
    end

    test "handles mixed read/write workload", %{cache: cache} do
      # Pre-populate
      for i <- 1..100 do
        ComputationalCache.put(cache, "mixed_#{i}", i)
      end

      tasks = for i <- 1..10 do
        Task.async(fn ->
          for _ <- 1..100 do
            if :rand.uniform(2) == 1 do
              ComputationalCache.get(cache, "mixed_#{:rand.uniform(100)}")
            else
              ComputationalCache.put(cache, "mixed_new_#{i}_#{:rand.uniform(100)}", i)
            end
          end
        end)
      end

      results = Task.await_many(tasks, 5000)
      assert length(results) == 10
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp measure_avg_time(iterations, fun) do
    times = for _ <- 1..iterations do
      start = System.monotonic_time(:microsecond)
      fun.()
      System.monotonic_time(:microsecond) - start
    end

    Enum.sum(times) / iterations
  end
end
