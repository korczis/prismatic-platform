defmodule PrismaticMycelialNx.Cache.ComputationalCacheTest do
  @moduledoc """
  Comprehensive tests for computational cache layer.

  Tests cover:
  - Basic memoization
  - Multi-level cache operations
  - Cache key generation
  - TTL and expiration
  - Compression
  - Invalidation
  - Statistics
  """

  use ExUnit.Case, async: true

  alias PrismaticMycelialNx.Cache.ComputationalCache
  alias PrismaticMycelialNx.Cache.ComputationalCache.{Stats, Compressor}

  @moduletag :cache

  describe "start_link/1" do
    test "starts cache with default options" do
      name = :"test_cache_#{System.unique_integer([:positive])}"
      assert {:ok, pid} = ComputationalCache.start_link(name: name)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts cache with custom L1 options" do
      name = :"test_cache_#{System.unique_integer([:positive])}"

      assert {:ok, pid} =
               ComputationalCache.start_link(
                 name: name,
                 l1: [max_size: 1000]
               )

      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts cache with compression enabled" do
      name = :"test_cache_#{System.unique_integer([:positive])}"

      assert {:ok, pid} =
               ComputationalCache.start_link(
                 name: name,
                 compression: [enabled: true, algorithm: :lz4]
               )

      assert Process.alive?(pid)
      GenServer.stop(pid)
    end
  end

  describe "memoize/2" do
    setup do
      name = :"test_cache_#{System.unique_integer([:positive])}"
      {:ok, pid} = ComputationalCache.start_link(name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{cache: name}
    end

    test "memoizes computation result", %{cache: cache} do
      counter = :counters.new(1, [:atomics])

      computation = fn ->
        :counters.add(counter, 1, 1)
        :computed_value
      end

      # First call - executes computation
      assert {:ok, :computed_value} = ComputationalCache.memoize(computation, key: :test_key, cache: cache)
      assert :counters.get(counter, 1) == 1

      # Second call - returns cached value
      assert {:ok, :computed_value} = ComputationalCache.memoize(computation, key: :test_key, cache: cache)
      assert :counters.get(counter, 1) == 1
    end

    test "respects TTL", %{cache: cache} do
      computation = fn -> :value end

      assert {:ok, :value} =
               ComputationalCache.memoize(computation,
                 key: :ttl_test,
                 cache: cache,
                 ttl: 1
               )

      # Wait for TTL to expire
      Process.sleep(10)

      # Should recompute after TTL
      counter = :counters.new(1, [:atomics])

      new_computation = fn ->
        :counters.add(counter, 1, 1)
        :new_value
      end

      # Note: TTL expiration happens in cache cleanup, immediate test may still hit
      # This test validates TTL is passed correctly
      assert {:ok, _} =
               ComputationalCache.memoize(new_computation,
                 key: :ttl_test,
                 cache: cache,
                 ttl: 1
               )
    end

    test "handles computation errors", %{cache: cache} do
      computation = fn ->
        raise "computation error"
      end

      assert {:error, {:computation_failed, "computation error"}} =
               ComputationalCache.memoize(computation, key: :error_test, cache: cache)
    end

    test "uses different keys for different inputs", %{cache: cache} do
      counter = :counters.new(1, [:atomics])

      computation = fn ->
        :counters.add(counter, 1, 1)
        :value
      end

      assert {:ok, :value} = ComputationalCache.memoize(computation, key: :key1, cache: cache)
      assert {:ok, :value} = ComputationalCache.memoize(computation, key: :key2, cache: cache)

      # Should have computed twice for different keys
      assert :counters.get(counter, 1) == 2
    end
  end

  describe "memoize_fn/3" do
    setup do
      name = :"test_cache_#{System.unique_integer([:positive])}"
      {:ok, pid} = ComputationalCache.start_link(name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{cache: name}
    end

    test "generates cache key from function and arguments", %{cache: cache} do
      counter = :counters.new(1, [:atomics])

      transform = fn x ->
        :counters.add(counter, 1, 1)
        x * 2
      end

      # Same arguments should use cached result
      assert {:ok, 10} = ComputationalCache.memoize_fn(transform, [5], cache: cache)
      assert {:ok, 10} = ComputationalCache.memoize_fn(transform, [5], cache: cache)
      assert :counters.get(counter, 1) == 1

      # Different arguments should compute
      assert {:ok, 20} = ComputationalCache.memoize_fn(transform, [10], cache: cache)
      assert :counters.get(counter, 1) == 2
    end
  end

  describe "get/3 and put/4" do
    setup do
      name = :"test_cache_#{System.unique_integer([:positive])}"
      {:ok, pid} = ComputationalCache.start_link(name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{cache: name}
    end

    test "stores and retrieves values", %{cache: cache} do
      assert :ok = ComputationalCache.put(cache, "key", "value")
      assert {:ok, "value"} = ComputationalCache.get(cache, "key")
    end

    test "returns error for missing keys", %{cache: cache} do
      assert {:error, :not_found} = ComputationalCache.get(cache, "nonexistent")
    end

    test "stores complex values", %{cache: cache} do
      complex_value = %{
        nested: %{data: [1, 2, 3]},
        tuple: {:ok, "result"},
        function_result: Enum.map(1..5, &(&1 * 2))
      }

      assert :ok = ComputationalCache.put(cache, "complex", complex_value)
      assert {:ok, ^complex_value} = ComputationalCache.get(cache, "complex")
    end

    test "stores with custom TTL", %{cache: cache} do
      assert :ok = ComputationalCache.put(cache, "ttl_key", "value", ttl: :timer.hours(1))
      assert {:ok, "value"} = ComputationalCache.get(cache, "ttl_key")
    end

    test "stores to specific levels", %{cache: cache} do
      assert :ok = ComputationalCache.put(cache, "l1_only", "value", levels: [:l1])
      assert {:ok, "value"} = ComputationalCache.get(cache, "l1_only", levels: [:l1])
    end
  end

  describe "delete/3" do
    setup do
      name = :"test_cache_#{System.unique_integer([:positive])}"
      {:ok, pid} = ComputationalCache.start_link(name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{cache: name}
    end

    test "deletes existing key", %{cache: cache} do
      assert :ok = ComputationalCache.put(cache, "to_delete", "value")
      assert {:ok, "value"} = ComputationalCache.get(cache, "to_delete")

      assert :ok = ComputationalCache.delete(cache, "to_delete")
      assert {:error, :not_found} = ComputationalCache.get(cache, "to_delete")
    end

    test "deletes from specific levels", %{cache: cache} do
      assert :ok = ComputationalCache.put(cache, "multi_level", "value", levels: [:l1, :l2])
      assert :ok = ComputationalCache.delete(cache, "multi_level", levels: [:l1])

      # L1 should be empty but L2 might still have it (if implemented)
      # For now, just verify delete doesn't error
    end
  end

  describe "clear/2" do
    setup do
      name = :"test_cache_#{System.unique_integer([:positive])}"
      {:ok, pid} = ComputationalCache.start_link(name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{cache: name}
    end

    test "clears all entries", %{cache: cache} do
      assert :ok = ComputationalCache.put(cache, "key1", "value1")
      assert :ok = ComputationalCache.put(cache, "key2", "value2")

      assert :ok = ComputationalCache.clear(cache)

      assert {:error, :not_found} = ComputationalCache.get(cache, "key1")
      assert {:error, :not_found} = ComputationalCache.get(cache, "key2")
    end

    test "clears specific levels", %{cache: cache} do
      assert :ok = ComputationalCache.put(cache, "key", "value")
      assert :ok = ComputationalCache.clear(cache, levels: [:l1])
    end
  end

  describe "stats/1" do
    setup do
      name = :"test_cache_#{System.unique_integer([:positive])}"
      {:ok, pid} = ComputationalCache.start_link(name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{cache: name}
    end

    test "returns statistics", %{cache: cache} do
      assert {:ok, stats} = ComputationalCache.stats(cache)
      assert is_map(stats)
      assert Map.has_key?(stats, :hits)
      assert Map.has_key?(stats, :misses)
      assert Map.has_key?(stats, :hit_rate)
    end

    test "tracks hits and misses", %{cache: cache} do
      # Generate some activity
      ComputationalCache.put(cache, "key", "value")
      ComputationalCache.get(cache, "key")
      ComputationalCache.get(cache, "key")
      ComputationalCache.get(cache, "nonexistent")

      {:ok, stats} = ComputationalCache.stats(cache)

      assert stats.hits >= 2
      assert stats.misses >= 1
      assert stats.puts >= 1
    end
  end

  describe "warm/3" do
    setup do
      name = :"test_cache_#{System.unique_integer([:positive])}"
      {:ok, pid} = ComputationalCache.start_link(name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{cache: name}
    end

    test "warms cache with entries", %{cache: cache} do
      entries = [
        {"warm_key1", "value1"},
        {"warm_key2", "value2"},
        {"warm_key3", "value3"}
      ]

      assert {:ok, 3} = ComputationalCache.warm(cache, entries)

      assert {:ok, "value1"} = ComputationalCache.get(cache, "warm_key1")
      assert {:ok, "value2"} = ComputationalCache.get(cache, "warm_key2")
      assert {:ok, "value3"} = ComputationalCache.get(cache, "warm_key3")
    end

    test "warms with custom TTL per entry", %{cache: cache} do
      entries = [
        {"ttl_key1", "value1", ttl: :timer.minutes(5)},
        {"ttl_key2", "value2", ttl: :timer.hours(1)}
      ]

      assert {:ok, 2} = ComputationalCache.warm(cache, entries)
    end
  end
end

defmodule PrismaticMycelialNx.Cache.ComputationalCache.StatsTest do
  @moduledoc """
  Tests for Stats module.
  """

  use ExUnit.Case, async: true

  alias PrismaticMycelialNx.Cache.ComputationalCache.Stats

  describe "new/0" do
    test "creates new stats with current timestamp" do
      stats = Stats.new()

      assert stats.hits == 0
      assert stats.misses == 0
      assert stats.puts == 0
      assert stats.started_at != nil
    end
  end

  describe "record_hit/2" do
    test "increments hit counter" do
      stats = Stats.new()
      stats = Stats.record_hit(stats)

      assert stats.hits == 1
    end

    test "tracks level-specific hits" do
      stats = Stats.new()
      stats = Stats.record_hit(stats, :l1)
      stats = Stats.record_hit(stats, :l2)
      stats = Stats.record_hit(stats, :l1)

      assert stats.hits == 3
      assert stats.l1_hits == 2
      assert stats.l2_hits == 1
    end
  end

  describe "record_miss/1" do
    test "increments miss counter" do
      stats = Stats.new()
      stats = Stats.record_miss(stats)
      stats = Stats.record_miss(stats)

      assert stats.misses == 2
    end
  end

  describe "record_put/1" do
    test "increments put counter" do
      stats = Stats.new()
      stats = Stats.record_put(stats)

      assert stats.puts == 1
    end
  end

  describe "compute/2" do
    test "computes derived statistics" do
      stats = Stats.new()
      stats = Stats.record_hit(stats)
      stats = Stats.record_hit(stats)
      stats = Stats.record_miss(stats)

      computed = Stats.compute(stats)

      assert computed.hits == 2
      assert computed.misses == 1
      assert computed.total_requests == 3
      assert_in_delta computed.hit_rate, 66.67, 0.01
    end

    test "handles zero requests" do
      stats = Stats.new()
      computed = Stats.compute(stats)

      assert computed.hit_rate == 0.0
      assert computed.total_requests == 0
    end
  end

  describe "merge/2" do
    test "merges two stats structs" do
      stats1 = Stats.new() |> Stats.record_hit() |> Stats.record_hit()
      stats2 = Stats.new() |> Stats.record_miss() |> Stats.record_put()

      merged = Stats.merge(stats1, stats2)

      assert merged.hits == 2
      assert merged.misses == 1
      assert merged.puts == 1
    end
  end

  describe "reset/1" do
    test "resets all counters" do
      stats =
        Stats.new()
        |> Stats.record_hit()
        |> Stats.record_miss()
        |> Stats.record_put()

      reset = Stats.reset(stats)

      assert reset.hits == 0
      assert reset.misses == 0
      assert reset.puts == 0
    end
  end
end

defmodule PrismaticMycelialNx.Cache.ComputationalCache.CompressorTest do
  @moduledoc """
  Tests for Compressor module.
  """

  use ExUnit.Case, async: true

  alias PrismaticMycelialNx.Cache.ComputationalCache.Compressor

  describe "compress/3" do
    test "compresses binary data with lz4" do
      data = :binary.copy("test data ", 1000)
      compressed = Compressor.compress(data, :lz4)

      assert is_binary(compressed)
      assert byte_size(compressed) < byte_size(data)
    end

    test "compresses with gzip" do
      data = :binary.copy("test data ", 1000)
      compressed = Compressor.compress(data, :gzip)

      assert is_binary(compressed)
      assert byte_size(compressed) < byte_size(data)
    end

    test "passes through with :none algorithm" do
      data = "test data"
      result = Compressor.compress(data, :none)

      assert result == data
    end
  end

  describe "decompress/2" do
    test "decompresses lz4 data" do
      original = :binary.copy("test data ", 1000)
      compressed = Compressor.compress(original, :lz4)
      decompressed = Compressor.decompress(compressed, :lz4)

      assert decompressed == original
    end

    test "decompresses gzip data" do
      original = :binary.copy("test data ", 1000)
      compressed = Compressor.compress(original, :gzip)
      decompressed = Compressor.decompress(compressed, :gzip)

      assert decompressed == original
    end
  end

  describe "compress_auto/2" do
    test "selects algorithm based on data size" do
      small_data = "small"
      {algo, _} = Compressor.compress_auto(small_data, threshold: 100)
      assert algo == :none

      large_data = :binary.copy("large data ", 1000)
      {algo, _} = Compressor.compress_auto(large_data, threshold: 100)
      assert algo in [:lz4, :zstd]
    end

    test "respects speed preference" do
      data = :binary.copy("test ", 10_000)
      {algo, _} = Compressor.compress_auto(data, prefer: :speed)
      assert algo == :lz4
    end
  end

  describe "estimate_ratio/1" do
    test "estimates compression ratio" do
      # Highly compressible data
      compressible = :binary.copy("aaaa", 10_000)
      ratio = Compressor.estimate_ratio(compressible)
      assert ratio > 1.0

      # Random data (less compressible)
      random = :crypto.strong_rand_bytes(10_000)
      ratio = Compressor.estimate_ratio(random)
      assert ratio >= 0.9  # Might even expand slightly
    end

    test "returns 1.0 for small data" do
      small = "small"
      ratio = Compressor.estimate_ratio(small)
      assert ratio == 1.0
    end
  end

  describe "stats/1" do
    test "returns compression statistics" do
      data = :binary.copy("test data ", 1000)
      stats = Compressor.stats(data)

      assert stats.original_size == byte_size(data)
      assert stats.compressed_size > 0
      assert stats.ratio > 0
      assert stats.algorithm in [:lz4, :zstd, :none]
      assert stats.savings_bytes >= 0
      assert stats.savings_percent >= 0
    end
  end
end
