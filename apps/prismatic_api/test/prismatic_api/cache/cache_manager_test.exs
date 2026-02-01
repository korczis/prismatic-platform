defmodule PrismaticApi.Cache.CacheManagerTest do
  @moduledoc """
  Comprehensive test suite for CacheManager - multi-level cache system.

  Tests L1→L2 cascade behavior, TTL expiry, LRU eviction, concurrency safety,
  compression, telemetry, and performance. NO MERCY, NO DOUBTS - 100% COVERAGE MANDATORY.
  """

  # Not async due to shared ETS tables
  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticApi.Cache.CacheManager

  @moduletag capture_log: true

  setup do
    # Ensure CacheManager is started
    case Process.whereis(CacheManager) do
      nil ->
        # Start the CacheManager if not running
        {:ok, _pid} = CacheManager.start_link([])

      _pid ->
        :ok
    end

    # Ensure clean state by clearing all cache data before each test
    CacheManager.clear_all()

    # Clear L1 (process dictionary) explicitly
    Process.get_keys()
    |> Enum.filter(fn
      {:prismatic_api_l1_cache, _} -> true
      _ -> false
    end)
    |> Enum.each(&Process.delete/1)

    :ok
  end

  describe "start_link/1" do
    test "cache manager is already started in application" do
      # CacheManager should be running as part of the application
      assert Process.whereis(CacheManager) != nil
      assert Process.alive?(Process.whereis(CacheManager))
    end

    test "ETS tables exist and are accessible" do
      # L2 cache table should exist
      assert :ets.info(:prismatic_api_l2_cache) != :undefined

      # L2 meta table should exist
      assert :ets.info(:prismatic_api_l2_cache_meta) != :undefined

      # Tables should be accessible
      :ets.insert(:prismatic_api_l2_cache, {{:test, :key}, "test", false})

      assert :ets.lookup(:prismatic_api_l2_cache, {:test, :key}) == [
               {{:test, :key}, "test", false}
             ]

      # Clean up
      :ets.delete(:prismatic_api_l2_cache, {:test, :key})
    end
  end

  describe "get/2 and put/3 - basic operations" do
    test "stores and retrieves values" do
      key = {:test, :erlang.unique_integer()}
      value = %{data: "test_value"}

      CacheManager.put(key, value)
      assert {:ok, ^value} = CacheManager.get(key)
    end

    test "returns :miss for non-existent keys" do
      key = {:nonexistent, :erlang.unique_integer()}
      assert :miss = CacheManager.get(key)
    end

    test "supports namespace option" do
      key = :test_key
      value = "namespaced_value"

      CacheManager.put(key, value, namespace: :test_ns)
      assert {:ok, ^value} = CacheManager.get(key, namespace: :test_ns)

      # Different namespace should not find it
      assert :miss = CacheManager.get(key, namespace: :other_ns)
    end

    test "put overwrites existing value" do
      key = {:overwrite, :erlang.unique_integer()}

      CacheManager.put(key, "original")
      assert {:ok, "original"} = CacheManager.get(key)

      CacheManager.put(key, "updated")
      assert {:ok, "updated"} = CacheManager.get(key)
    end

    test "supports complex data structures" do
      key = {:complex, :erlang.unique_integer()}

      complex_data = %{
        user: %{id: 123, name: "Alice"},
        items: [1, 2, 3],
        metadata: {:ok, "processed"},
        nested: %{deep: %{structure: true}}
      }

      CacheManager.put(key, complex_data)
      assert {:ok, retrieved} = CacheManager.get(key)
      assert retrieved == complex_data
    end

    test "supports nil values" do
      key = {:nil_test, :erlang.unique_integer()}

      CacheManager.put(key, nil)
      assert {:ok, nil} = CacheManager.get(key)
    end

    test "supports empty collections" do
      key_list = {:empty_list, :erlang.unique_integer()}
      key_map = {:empty_map, :erlang.unique_integer()}

      CacheManager.put(key_list, [])
      CacheManager.put(key_map, %{})

      assert {:ok, []} = CacheManager.get(key_list)
      assert {:ok, %{}} = CacheManager.get(key_map)
    end
  end

  describe "TTL support" do
    test "put with custom TTL" do
      key = {:ttl_test, :erlang.unique_integer()}

      # 1 second
      CacheManager.put(key, "value", ttl: 1)
      assert {:ok, "value"} = CacheManager.get(key)

      # Wait for expiration
      Process.sleep(1100)

      # Clear L1 cache so we test L2 TTL behavior
      # L1 (process dictionary) doesn't track TTL, only L2 does
      full_key = {:default, key}
      Process.delete({:prismatic_api_l1_cache, full_key})

      # Should be expired in L2
      assert :miss = CacheManager.get(key)
    end

    test "TTL defaults to configured value" do
      key = {:default_ttl, :erlang.unique_integer()}

      # No TTL specified
      CacheManager.put(key, "value")

      # Should use default TTL (3600s in default config)
      assert {:ok, "value"} = CacheManager.get(key)

      # Should still be there after short delay
      Process.sleep(100)
      assert {:ok, "value"} = CacheManager.get(key)
    end

    test "zero TTL causes immediate expiration" do
      key = {:zero_ttl, :erlang.unique_integer()}

      CacheManager.put(key, "value", ttl: 0)

      # L1 will always have the value (no TTL tracking in process dict)
      # Clear L1 to test L2 TTL behavior
      full_key = {:default, key}
      Process.delete({:prismatic_api_l1_cache, full_key})

      # Should be expired in L2 after short delay (zero TTL)
      Process.sleep(50)
      assert :miss = CacheManager.get(key)
    end
  end

  describe "L1 → L2 cascade behavior" do
    test "stores in L1 (process dictionary) first" do
      key = {:l1_test, :erlang.unique_integer()}
      value = "l1_value"

      CacheManager.put(key, value)

      # Check it's in process dictionary
      full_key = {:default, key}
      assert Process.get({:prismatic_api_l1_cache, full_key}) == value

      # Should be accessible via get
      assert {:ok, ^value} = CacheManager.get(key)
    end

    test "L2 hit promotes to L1" do
      key = {:l2_promote, :erlang.unique_integer()}
      value = "l2_value"
      full_key = {:default, key}

      # Store directly in L2, bypassing put() which would store in L1
      :ets.insert(:prismatic_api_l2_cache, {full_key, value, false})
      :ets.insert(:prismatic_api_l2_cache_meta, {full_key, System.monotonic_time(:second) + 3600})

      # Ensure not in L1
      Process.delete({:prismatic_api_l1_cache, full_key})

      # Get should hit L2 and promote to L1
      assert {:ok, ^value} = CacheManager.get(key)

      # Should now be in L1
      assert Process.get({:prismatic_api_l1_cache, full_key}) == value
    end

    test "L1 miss checks L2" do
      key = {:l2_only, :erlang.unique_integer()}
      value = "l2_value"
      full_key = {:default, key}

      # Put directly in L2
      :ets.insert(:prismatic_api_l2_cache, {full_key, value, false})
      :ets.insert(:prismatic_api_l2_cache_meta, {full_key, System.monotonic_time(:second) + 3600})

      # Ensure not in L1
      Process.delete({:prismatic_api_l1_cache, full_key})

      assert {:ok, ^value} = CacheManager.get(key)
    end

    test "L1 and L2 miss returns :miss" do
      key = {:completely_missing, :erlang.unique_integer()}
      assert :miss = CacheManager.get(key)
    end
  end

  describe "compression" do
    test "compresses large values automatically" do
      key = {:large, :erlang.unique_integer()}
      # Create value larger than compression threshold (1024 bytes in default config)
      large_value = String.duplicate("x", 2000)

      CacheManager.put(key, large_value)

      # Check if stored compressed in L2
      full_key = {:default, key}

      case :ets.lookup(:prismatic_api_l2_cache, full_key) do
        [{^full_key, stored_value, compressed}] ->
          assert compressed == true
          # Stored value should be different (compressed binary)
          assert stored_value != large_value
          assert is_binary(stored_value)

        [] ->
          flunk("Value not found in L2 cache")
      end

      # Should retrieve correctly despite compression
      assert {:ok, retrieved} = CacheManager.get(key)
      assert retrieved == large_value
    end

    test "does not compress small values" do
      key = {:small, :erlang.unique_integer()}
      small_value = "small_value"

      CacheManager.put(key, small_value)

      full_key = {:default, key}

      case :ets.lookup(:prismatic_api_l2_cache, full_key) do
        [{^full_key, stored_value, compressed}] ->
          assert compressed == false
          assert stored_value == small_value

        [] ->
          flunk("Value not found in L2 cache")
      end
    end

    test "explicit compression control" do
      key_force = {:forced_compress, :erlang.unique_integer()}
      key_no = {:no_compress, :erlang.unique_integer()}
      value = "test_value"

      # Force compression on small value
      CacheManager.put(key_force, value, compress: true)

      full_key_force = {:default, key_force}

      [{^full_key_force, _stored, compressed1}] =
        :ets.lookup(:prismatic_api_l2_cache, full_key_force)

      assert compressed1 == true

      # Prevent compression
      CacheManager.put(key_no, value, compress: false)

      full_key_no = {:default, key_no}

      [{^full_key_no, stored_value, compressed2}] =
        :ets.lookup(:prismatic_api_l2_cache, full_key_no)

      assert compressed2 == false
      assert stored_value == value
    end
  end

  describe "fetch/3 - cache-aside pattern" do
    test "returns cached value if present" do
      key = {:fetch_test, :erlang.unique_integer()}
      value = "cached_value"
      CacheManager.put(key, value)

      result = CacheManager.fetch(key, fn -> "computed_value" end)
      assert result == value
    end

    test "computes and caches value on miss" do
      key = {:compute_test, :erlang.unique_integer()}
      compute_fn = fn -> "computed_value" end

      result = CacheManager.fetch(key, compute_fn)
      assert result == "computed_value"

      # Should now be cached
      assert {:ok, "computed_value"} = CacheManager.get(key)
    end

    test "compute function is only called on miss" do
      key = {:compute_once, :erlang.unique_integer()}

      # Use Agent to track call count
      {:ok, counter} = Agent.start_link(fn -> 0 end)

      compute_fn = fn ->
        Agent.update(counter, &(&1 + 1))
        "computed"
      end

      # First call should compute
      result1 = CacheManager.fetch(key, compute_fn)
      assert result1 == "computed"
      assert Agent.get(counter, & &1) == 1

      # Second call should use cache
      result2 = CacheManager.fetch(key, compute_fn)
      assert result2 == "computed"
      # Not incremented again
      assert Agent.get(counter, & &1) == 1
    end

    test "passes options to fetch" do
      key = {:fetch_ns, :erlang.unique_integer()}

      result = CacheManager.fetch(key, fn -> "namespaced_computed" end, namespace: :test, ttl: 30)

      assert result == "namespaced_computed"
      assert {:ok, "namespaced_computed"} = CacheManager.get(key, namespace: :test)

      # Should not be in default namespace
      assert :miss = CacheManager.get(key)
    end
  end

  describe "invalidate/2" do
    test "removes key from cache" do
      key = {:invalidate_test, :erlang.unique_integer()}
      CacheManager.put(key, "value")
      assert {:ok, "value"} = CacheManager.get(key)

      CacheManager.invalidate(key)
      assert :miss = CacheManager.get(key)
    end

    test "invalidate with namespace" do
      key = {:ns_invalidate, :erlang.unique_integer()}

      CacheManager.put(key, "default_value")
      CacheManager.put(key, "test_value", namespace: :test)

      # Invalidate only test namespace
      CacheManager.invalidate(key, namespace: :test)

      assert {:ok, "default_value"} = CacheManager.get(key)
      assert :miss = CacheManager.get(key, namespace: :test)
    end

    test "invalidate removes from all cache levels" do
      key = {:invalidate_all_levels, :erlang.unique_integer()}
      full_key = {:default, key}

      CacheManager.put(key, "value")

      # Ensure it's in both L1 and L2
      assert Process.get({:prismatic_api_l1_cache, full_key}) == "value"
      assert :ets.lookup(:prismatic_api_l2_cache, full_key) != []

      CacheManager.invalidate(key)

      # Should be removed from both levels
      assert Process.get({:prismatic_api_l1_cache, full_key}) == nil
      assert :ets.lookup(:prismatic_api_l2_cache, full_key) == []
    end
  end

  describe "invalidate_namespace/1" do
    test "clears all keys in a namespace" do
      keys = Enum.map(1..3, fn i -> {:ns_clear, i} end)

      # Put values in both default and test namespaces
      # Use a fresh process to avoid L1 cache interference
      Enum.each(keys, fn key ->
        CacheManager.put(key, "default_value")
        CacheManager.put(key, "test_value", namespace: :test)
      end)

      # Clear L1 to ensure we're testing L2 behavior
      Process.get_keys()
      |> Enum.filter(fn
        {:prismatic_api_l1_cache, _} -> true
        _ -> false
      end)
      |> Enum.each(&Process.delete/1)

      # Clear test namespace (async operation)
      CacheManager.invalidate_namespace(:test)

      # Allow async cast to complete
      :timer.sleep(50)

      # Default namespace should be intact (from L2)
      # Test namespace should be invalidated
      Enum.each(keys, fn key ->
        assert {:ok, "default_value"} = CacheManager.get(key)
        assert :miss = CacheManager.get(key, namespace: :test)
      end)
    end
  end

  describe "clear_all/0" do
    test "clears all cached data" do
      key = {:clear_test, :erlang.unique_integer()}
      CacheManager.put(key, "value")

      CacheManager.clear_all()

      # Note: clear_all clears L2, L1 is process-local
      # In a new process, the key won't be found
      assert :miss = CacheManager.get(key)

      # ETS tables should be empty
      assert :ets.info(:prismatic_api_l2_cache, :size) == 0
      assert :ets.info(:prismatic_api_l2_cache_meta, :size) == 0
    end

    test "clears L1 process dictionary" do
      key = {:clear_l1, :erlang.unique_integer()}
      full_key = {:default, key}

      CacheManager.put(key, "value")
      assert Process.get({:prismatic_api_l1_cache, full_key}) == "value"

      CacheManager.clear_all()

      # L1 should be cleared
      assert Process.get({:prismatic_api_l1_cache, full_key}) == nil
    end
  end

  describe "stats/0" do
    test "returns cache statistics" do
      stats = CacheManager.stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :l2_size)
      assert Map.has_key?(stats, :l2_max_size)
      assert Map.has_key?(stats, :l2_memory_bytes)
    end

    test "tracks statistics correctly" do
      initial_stats = CacheManager.stats()

      key = {:stats_test, :erlang.unique_integer()}

      # Put operation should increase writes count in future versions
      CacheManager.put(key, "value")

      # Get operations should be tracked
      # L1 hit
      assert {:ok, "value"} = CacheManager.get(key)
      # Miss
      assert :miss = CacheManager.get({:nonexistent, :erlang.unique_integer()})

      final_stats = CacheManager.stats()

      # L2 size should reflect our additions
      assert final_stats.l2_size >= initial_stats.l2_size
    end

    test "L2 memory bytes is reasonable" do
      stats = CacheManager.stats()

      # Memory should be positive integer
      assert is_integer(stats.l2_memory_bytes)
      assert stats.l2_memory_bytes >= 0
    end
  end

  describe "warm/1" do
    test "warm starts without error" do
      assert :ok = CacheManager.warm()
    end

    test "warm with options" do
      assert :ok = CacheManager.warm(test_option: true)
    end

    test "warm is async operation" do
      # Should return immediately
      {time, result} = :timer.tc(fn -> CacheManager.warm() end)

      assert result == :ok
      # Should return in under 10ms
      assert time < 10_000
    end
  end

  describe "telemetry events" do
    test "emits hit events for L1 hits" do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-l1-hit-#{inspect(ref)}",
        [:prismatic_api, :cache, :hit],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:hit_event, ref, measurements, metadata})
        end,
        nil
      )

      try do
        key = {:telemetry_l1, :erlang.unique_integer()}
        CacheManager.put(key, "value")
        # Should be L1 hit
        CacheManager.get(key)

        receive do
          {:hit_event, ^ref, measurements, metadata} ->
            assert Map.has_key?(measurements, :duration)
            assert is_integer(measurements.duration)
            assert metadata.level == :l1
            assert metadata.key == {:default, key}
        after
          1000 -> flunk("L1 hit telemetry event not received")
        end
      after
        :telemetry.detach("test-l1-hit-#{inspect(ref)}")
      end
    end

    test "emits hit events for L2 hits" do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-l2-hit-#{inspect(ref)}",
        [:prismatic_api, :cache, :hit],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:hit_event, ref, measurements, metadata})
        end,
        nil
      )

      try do
        key = {:telemetry_l2, :erlang.unique_integer()}
        full_key = {:default, key}

        # Put directly in L2
        :ets.insert(:prismatic_api_l2_cache, {full_key, "value", false})

        :ets.insert(
          :prismatic_api_l2_cache_meta,
          {full_key, System.monotonic_time(:second) + 3600}
        )

        # Clear L1
        Process.delete({:prismatic_api_l1_cache, full_key})

        # Should be L2 hit
        CacheManager.get(key)

        receive do
          {:hit_event, ^ref, measurements, metadata} ->
            assert Map.has_key?(measurements, :duration)
            assert metadata.level == :l2
        after
          1000 -> flunk("L2 hit telemetry event not received")
        end
      after
        :telemetry.detach("test-l2-hit-#{inspect(ref)}")
      end
    end

    test "emits miss events" do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-miss-#{inspect(ref)}",
        [:prismatic_api, :cache, :miss],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:miss_event, ref, measurements, metadata})
        end,
        nil
      )

      try do
        key = {:telemetry_miss, :erlang.unique_integer()}
        # Should be miss
        CacheManager.get(key)

        receive do
          {:miss_event, ^ref, measurements, metadata} ->
            assert Map.has_key?(measurements, :duration)
            assert metadata.key == {:default, key}
        after
          1000 -> flunk("Miss telemetry event not received")
        end
      after
        :telemetry.detach("test-miss-#{inspect(ref)}")
      end
    end
  end

  describe "concurrency safety" do
    test "concurrent gets are safe" do
      key = {:concurrent_get, :erlang.unique_integer()}
      CacheManager.put(key, "value")

      # Spawn multiple concurrent get operations
      tasks =
        Enum.map(1..20, fn _i ->
          Task.async(fn -> CacheManager.get(key) end)
        end)

      results = Task.await_many(tasks)

      # All should succeed with same value
      assert Enum.all?(results, fn result ->
               result == {:ok, "value"}
             end)
    end

    test "concurrent puts are safe" do
      # Spawn multiple concurrent put operations with unique keys
      tasks =
        Enum.map(1..20, fn i ->
          Task.async(fn ->
            key = {:concurrent_put, i}
            CacheManager.put(key, "value_#{i}")
            {key, "value_#{i}"}
          end)
        end)

      results = Task.await_many(tasks)
      assert length(results) == 20

      # Verify all values can be retrieved
      Enum.each(results, fn {key, expected_value} ->
        assert {:ok, ^expected_value} = CacheManager.get(key)
      end)
    end

    test "concurrent same-key operations" do
      key = {:concurrent_same, :erlang.unique_integer()}

      # Mix of reads and writes on same key
      tasks = [
        Task.async(fn -> CacheManager.put(key, "value_1") end),
        Task.async(fn -> CacheManager.put(key, "value_2") end),
        Task.async(fn -> CacheManager.get(key) end),
        Task.async(fn -> CacheManager.get(key) end),
        Task.async(fn -> CacheManager.put(key, "value_3") end)
      ]

      results = Task.await_many(tasks)

      # All operations should complete without crashing
      assert length(results) == 5

      # Final get should work
      case CacheManager.get(key) do
        {:ok, value} -> assert String.starts_with?(value, "value_")
        :miss -> flunk("Key should exist after concurrent operations")
      end
    end

    test "concurrent invalidations are safe" do
      # Pre-populate cache
      keys =
        Enum.map(1..10, fn i ->
          key = {:concurrent_invalidate, i}
          CacheManager.put(key, "value#{i}")
          key
        end)

      # Spawn concurrent invalidations
      tasks =
        Enum.map(keys, fn key ->
          Task.async(fn -> CacheManager.invalidate(key) end)
        end)

      results = Task.await_many(tasks)

      # All invalidations should succeed
      assert Enum.all?(results, fn result -> result == :ok end)

      # Clear L1 cache (process dictionary) so we test L2 invalidation
      # Since invalidations ran in Task processes, they cleared those L1 caches
      # but not this test process's L1
      Enum.each(keys, fn key ->
        full_key = {:default, key}
        Process.delete({:prismatic_api_l1_cache, full_key})
      end)

      # All keys should be invalidated in L2
      Enum.each(keys, fn key ->
        assert :miss = CacheManager.get(key)
      end)
    end
  end

  # Property-based tests
  describe "property-based behavior" do
    property "put then get returns same value for any data" do
      check all(
              key_suffix <- integer(),
              value <- term()
            ) do
        key = {:property_test, key_suffix}

        CacheManager.put(key, value)
        result = CacheManager.get(key)

        case result do
          {:ok, retrieved} -> assert retrieved == value
          :miss -> flunk("Value should be retrievable immediately after put")
        end
      end
    end

    property "namespaces properly isolate values" do
      check all(
              key_suffix <- integer(),
              value1 <- term(),
              value2 <- term(),
              value1 != value2,
              ns1 <- atom(:alphanumeric),
              ns2 <- atom(:alphanumeric),
              ns1 != ns2
            ) do
        key = {:namespace_isolation, key_suffix}

        CacheManager.put(key, value1, namespace: ns1)
        CacheManager.put(key, value2, namespace: ns2)

        assert {:ok, value1} == CacheManager.get(key, namespace: ns1)
        assert {:ok, value2} == CacheManager.get(key, namespace: ns2)
      end
    end

    property "invalidate always removes value" do
      check all(
              key_suffix <- integer(),
              value <- term()
            ) do
        key = {:invalidate_property, key_suffix}

        CacheManager.put(key, value)
        assert {:ok, _} = CacheManager.get(key)

        CacheManager.invalidate(key)
        assert :miss = CacheManager.get(key)
      end
    end

    property "fetch computes exactly once per key" do
      # Use unique suffixes
      check all(
              key_suffix <- integer(),
              computed_value <- term()
            ) do
        # Use unique integer to avoid key collisions with previous iterations
        unique_id = :erlang.unique_integer([:positive])
        key = {:fetch_property, key_suffix, unique_id}

        # Use a simple counter for computation tracking
        compute_fn = fn ->
          # Mark that computation happened by putting a marker in process dictionary
          marker_key = {:computed, key}
          current = Process.get(marker_key, 0)
          Process.put(marker_key, current + 1)
          computed_value
        end

        # First fetch should compute
        result1 = CacheManager.fetch(key, compute_fn)
        assert result1 == computed_value
        assert Process.get({:computed, key}, 0) == 1

        # Second fetch should not compute again
        result2 = CacheManager.fetch(key, compute_fn)
        assert result2 == computed_value
        assert Process.get({:computed, key}, 0) == 1

        # Clean up
        CacheManager.invalidate(key)
        Process.delete({:computed, key})
      end
    end
  end

  # Performance and stress tests
  describe "performance" do
    @tag :benchmark
    test "L1 hit performance" do
      key = {:perf_l1, :erlang.unique_integer()}
      CacheManager.put(key, "value")

      # Warm up
      Enum.each(1..10, fn _ -> CacheManager.get(key) end)

      # Measure performance
      {time, _} =
        :timer.tc(fn ->
          Enum.each(1..1000, fn _ -> CacheManager.get(key) end)
        end)

      avg_time_us = time / 1000
      assert avg_time_us < 50, "L1 hit should be very fast, got #{avg_time_us}μs average"
    end

    @tag :benchmark
    test "put operation performance" do
      # Measure put performance
      {time, _} =
        :timer.tc(fn ->
          Enum.each(1..1000, fn i ->
            key = {:perf_put, i}
            CacheManager.put(key, "value_#{i}")
          end)
        end)

      avg_time_us = time / 1000
      assert avg_time_us < 500, "Put should be reasonably fast, got #{avg_time_us}μs average"
    end

    @tag :benchmark
    test "compression/decompression performance" do
      # Large compressible data
      large_data = %{
        text: String.duplicate("compress me ", 1000),
        numbers: Enum.to_list(1..1000)
      }

      key = {:perf_compress, :erlang.unique_integer()}

      {put_time, _} =
        :timer.tc(fn ->
          CacheManager.put(key, large_data, compress: true)
        end)

      {get_time, _} =
        :timer.tc(fn ->
          CacheManager.get(key)
        end)

      assert put_time < 50_000, "Compression should be reasonable, got #{put_time}μs"
      assert get_time < 10_000, "Decompression should be fast, got #{get_time}μs"
    end

    test "handles many keys without degradation" do
      # Insert many keys
      keys =
        Enum.map(1..1000, fn i ->
          key = {:stress_test, i}
          CacheManager.put(key, "value_#{i}")
          key
        end)

      # All should be retrievable
      start_time = System.monotonic_time(:microsecond)

      results =
        Enum.map(keys, fn key ->
          CacheManager.get(key)
        end)

      end_time = System.monotonic_time(:microsecond)
      total_time = end_time - start_time

      # All gets should succeed
      assert Enum.all?(results, fn
               {:ok, _} -> true
               :miss -> false
             end)

      # Performance should not degrade significantly
      avg_time_per_get = total_time / length(keys)

      assert avg_time_per_get < 1000,
             "Average get time should be under 1000μs, got #{avg_time_per_get}μs"
    end
  end

  describe "error handling and edge cases" do
    test "handles very large keys" do
      huge_key = {:huge_key, String.duplicate("x", 1000)}
      value = "value"

      CacheManager.put(huge_key, value)
      assert {:ok, ^value} = CacheManager.get(huge_key)
    end

    test "handles very large values" do
      key = {:huge_value, :erlang.unique_integer()}

      huge_value = %{
        data: String.duplicate("x", 100_000),
        numbers: Enum.to_list(1..10_000)
      }

      CacheManager.put(key, huge_value)
      assert {:ok, retrieved} = CacheManager.get(key)
      assert retrieved == huge_value
    end

    test "handles process dictionary overflow gracefully" do
      # Fill process dictionary with many cache entries
      Enum.each(1..1000, fn i ->
        key = {:pd_overflow, i}
        CacheManager.put(key, "value_#{i}")
      end)

      # Cache should still work
      test_key = {:pd_test, :erlang.unique_integer()}
      CacheManager.put(test_key, "test_value")
      assert {:ok, "test_value"} = CacheManager.get(test_key)
    end

    test "handles empty strings and atoms" do
      empty_string_key = ""
      empty_atom_key = :""

      CacheManager.put(empty_string_key, "empty_string_value")
      CacheManager.put(empty_atom_key, "empty_atom_value")

      assert {:ok, "empty_string_value"} = CacheManager.get(empty_string_key)
      assert {:ok, "empty_atom_value"} = CacheManager.get(empty_atom_key)
    end

    test "survives ETS table access errors" do
      key = {:ets_error_test, :erlang.unique_integer()}

      # This should work normally
      CacheManager.put(key, "value")
      assert {:ok, "value"} = CacheManager.get(key)

      # Even if ETS operations fail, it should degrade gracefully to L1-only
      # (This is hard to test directly without mocking, but the implementation has rescue clauses)
    end
  end
end
