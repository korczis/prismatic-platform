defmodule PrismaticApi.Types.TypeCacheComprehensiveTest do
  @moduledoc """
  Comprehensive tests for PrismaticApi.Types.TypeCache.

  NO MERCY, NO DOUBTS - 100% coverage mandate.

  This test file covers:
  - All public API functions (get/1, put/2, clear/0, size/0, keys/0)
  - All rescue blocks for ETS table unavailability
  - GenServer callbacks (init/1)
  - start_link/1 function
  - Concurrent access patterns
  - Edge cases with various key/value types
  - Property-based testing for cache operations

  Note: The TypeCache rescue blocks catch ArgumentError which is raised when
  the ETS table doesn't exist during lookup/insert/delete_all_objects/tab2list.
  The :ets.info/2 call returns :undefined rather than raising.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticApi.Types.TypeCache

  @ets_table :prismatic_api_type_cache

  # ============================================================================
  # Test Setup
  # ============================================================================

  setup do
    # Ensure TypeCache is running for standard tests
    ensure_type_cache_running()

    # Clear cache before each test
    TypeCache.clear()

    on_exit(fn ->
      # Make sure TypeCache is running after test
      ensure_type_cache_running()
    end)

    :ok
  end

  # ============================================================================
  # start_link/1 Tests
  # ============================================================================

  describe "start_link/1" do
    test "returns error when already started" do
      # TypeCache is already running from setup
      # Trying to start another should fail
      result = TypeCache.start_link([])
      assert {:error, {:already_started, _pid}} = result
    end

    test "starts successfully after being stopped" do
      # Get current PID
      original_pid = GenServer.whereis(TypeCache)
      assert original_pid != nil

      # Stop it
      GenServer.stop(original_pid, :normal, 1000)
      Process.sleep(50)

      # Wait for table to be destroyed
      wait_for_table_destruction()

      # Now start should succeed
      {:ok, new_pid} = TypeCache.start_link([])
      assert is_pid(new_pid)
      assert Process.alive?(new_pid)
      assert new_pid != original_pid

      # Verify it's functional
      assert TypeCache.put(:restart_test, "value") == :ok
      assert TypeCache.get(:restart_test) == {:ok, "value"}
    end

    test "accepts keyword options" do
      # Stop current server
      stop_type_cache_safely()

      # Start with custom options (they're ignored but should be accepted)
      {:ok, pid} = TypeCache.start_link(custom_option: true, another: "value")
      assert is_pid(pid)
      assert Process.alive?(pid)
    end
  end

  # ============================================================================
  # init/1 Tests
  # ============================================================================

  describe "init/1" do
    test "ETS table has correct options when running" do
      # TypeCache is already running from setup
      # Verify ETS table exists with correct settings
      table_info = :ets.info(@ets_table)
      assert table_info != :undefined
      assert Keyword.get(table_info, :type) == :set
      assert Keyword.get(table_info, :named_table) == true
      assert Keyword.get(table_info, :protection) == :public
      assert Keyword.get(table_info, :read_concurrency) == true
    end

    test "creates functional ETS table after restart" do
      # Stop and restart to verify init creates table correctly
      stop_type_cache_safely()

      {:ok, pid} = TypeCache.start_link([])
      assert Process.alive?(pid)

      # Verify the table is functional
      assert TypeCache.put(:init_test_key, :init_test_value) == :ok
      assert TypeCache.get(:init_test_key) == {:ok, :init_test_value}
    end
  end

  # ============================================================================
  # get/1 Tests - Complete Coverage
  # ============================================================================

  describe "get/1" do
    test "returns :miss for non-existent key" do
      result = TypeCache.get({:type, :nonexistent_key})
      assert result == :miss
    end

    test "returns {:ok, value} for existing key" do
      TypeCache.put({:type, :existing_key}, %{schema: "test"})
      result = TypeCache.get({:type, :existing_key})
      assert result == {:ok, %{schema: "test"}}
    end

    test "returns :miss when ETS table does not exist (rescue path)" do
      # Stop the GenServer which destroys the ETS table
      stop_type_cache_safely()

      # Ensure table is actually gone
      assert :ets.info(@ets_table) == :undefined

      # Now get should return :miss due to the rescue block
      # (ArgumentError is raised by :ets.lookup on non-existent table)
      result = TypeCache.get(:any_key)
      assert result == :miss

      # Restart for other tests
      {:ok, _pid} = TypeCache.start_link([])
    end

    test "handles atom keys" do
      TypeCache.put(:atom_key, "atom_value")
      assert TypeCache.get(:atom_key) == {:ok, "atom_value"}
    end

    test "handles string keys" do
      TypeCache.put("string_key", "string_value")
      assert TypeCache.get("string_key") == {:ok, "string_value"}
    end

    test "handles tuple keys" do
      TypeCache.put({:module, :function, 2}, %{spec: :some_spec})
      assert TypeCache.get({:module, :function, 2}) == {:ok, %{spec: :some_spec}}
    end

    test "handles complex nested keys" do
      complex_key = {:type, {Module.Name, :function, [{:arg1, :type1}, {:arg2, :type2}]}}
      complex_value = %{schema: %{type: :object, properties: %{}}}
      TypeCache.put(complex_key, complex_value)
      assert TypeCache.get(complex_key) == {:ok, complex_value}
    end

    test "handles nil values" do
      TypeCache.put(:nil_value_key, nil)
      assert TypeCache.get(:nil_value_key) == {:ok, nil}
    end

    test "handles empty map values" do
      TypeCache.put(:empty_map_key, %{})
      assert TypeCache.get(:empty_map_key) == {:ok, %{}}
    end

    test "handles empty list values" do
      TypeCache.put(:empty_list_key, [])
      assert TypeCache.get(:empty_list_key) == {:ok, []}
    end
  end

  # ============================================================================
  # put/2 Tests - Complete Coverage
  # ============================================================================

  describe "put/2" do
    test "stores value in cache and returns :ok" do
      result = TypeCache.put({:type, :test}, %{schema: "test"})
      assert result == :ok
    end

    test "allows retrieval of stored value" do
      TypeCache.put({:type, :retrieve}, %{data: "value"})
      assert TypeCache.get({:type, :retrieve}) == {:ok, %{data: "value"}}
    end

    test "overwrites existing value with same key" do
      TypeCache.put(:overwrite_key, "original")
      assert TypeCache.get(:overwrite_key) == {:ok, "original"}

      TypeCache.put(:overwrite_key, "updated")
      assert TypeCache.get(:overwrite_key) == {:ok, "updated"}
    end

    test "returns :ok when ETS table does not exist (rescue path)" do
      stop_type_cache_safely()

      # Ensure table is actually gone
      assert :ets.info(@ets_table) == :undefined

      # put should still return :ok due to the rescue block
      result = TypeCache.put(:any_key, :any_value)
      assert result == :ok

      # Restart for other tests
      {:ok, _pid} = TypeCache.start_link([])
    end

    test "handles various value types" do
      # Atom
      assert TypeCache.put(:atom_val, :value) == :ok
      assert TypeCache.get(:atom_val) == {:ok, :value}

      # Integer
      assert TypeCache.put(:int_val, 42) == :ok
      assert TypeCache.get(:int_val) == {:ok, 42}

      # Float
      assert TypeCache.put(:float_val, 3.14) == :ok
      assert TypeCache.get(:float_val) == {:ok, 3.14}

      # Binary
      assert TypeCache.put(:binary_val, "hello") == :ok
      assert TypeCache.get(:binary_val) == {:ok, "hello"}

      # List
      assert TypeCache.put(:list_val, [1, 2, 3]) == :ok
      assert TypeCache.get(:list_val) == {:ok, [1, 2, 3]}

      # Map
      assert TypeCache.put(:map_val, %{a: 1, b: 2}) == :ok
      assert TypeCache.get(:map_val) == {:ok, %{a: 1, b: 2}}

      # Tuple
      assert TypeCache.put(:tuple_val, {:ok, "result"}) == :ok
      assert TypeCache.get(:tuple_val) == {:ok, {:ok, "result"}}

      # PID (for testing edge cases)
      test_pid = self()
      assert TypeCache.put(:pid_val, test_pid) == :ok
      assert TypeCache.get(:pid_val) == {:ok, test_pid}

      # Reference
      ref = make_ref()
      assert TypeCache.put(:ref_val, ref) == :ok
      assert TypeCache.get(:ref_val) == {:ok, ref}
    end

    test "handles large values" do
      large_list = Enum.to_list(1..10_000)
      assert TypeCache.put(:large_list, large_list) == :ok
      assert TypeCache.get(:large_list) == {:ok, large_list}

      large_map = Map.new(1..1_000, fn i -> {:"key_#{i}", "value_#{i}"} end)
      assert TypeCache.put(:large_map, large_map) == :ok
      assert TypeCache.get(:large_map) == {:ok, large_map}
    end
  end

  # ============================================================================
  # clear/0 Tests - Complete Coverage
  # ============================================================================

  describe "clear/0" do
    test "clears all cached values" do
      TypeCache.put({:type, :clear1}, "value1")
      TypeCache.put({:type, :clear2}, "value2")
      TypeCache.put({:type, :clear3}, "value3")

      assert TypeCache.size() == 3

      result = TypeCache.clear()
      assert result == :ok
      assert TypeCache.size() == 0
    end

    test "returns :ok when cache is already empty" do
      TypeCache.clear()
      assert TypeCache.size() == 0

      result = TypeCache.clear()
      assert result == :ok
      assert TypeCache.size() == 0
    end

    test "returns :ok when ETS table does not exist (rescue path)" do
      stop_type_cache_safely()

      # Ensure table is actually gone
      assert :ets.info(@ets_table) == :undefined

      # clear should still return :ok due to the rescue block
      result = TypeCache.clear()
      assert result == :ok

      # Restart for other tests
      {:ok, _pid} = TypeCache.start_link([])
    end

    test "values are not retrievable after clear" do
      TypeCache.put(:key1, "val1")
      TypeCache.put(:key2, "val2")

      assert TypeCache.get(:key1) == {:ok, "val1"}
      assert TypeCache.get(:key2) == {:ok, "val2"}

      TypeCache.clear()

      assert TypeCache.get(:key1) == :miss
      assert TypeCache.get(:key2) == :miss
    end
  end

  # ============================================================================
  # size/0 Tests - Complete Coverage
  # ============================================================================

  describe "size/0" do
    test "returns 0 for empty cache" do
      TypeCache.clear()
      assert TypeCache.size() == 0
    end

    test "returns correct count after single insertion" do
      TypeCache.clear()
      TypeCache.put(:single_key, "value")
      assert TypeCache.size() == 1
    end

    test "returns correct count after multiple insertions" do
      TypeCache.clear()
      TypeCache.put(:key1, "value1")
      TypeCache.put(:key2, "value2")
      TypeCache.put(:key3, "value3")
      assert TypeCache.size() == 3
    end

    test "does not double-count overwrites" do
      TypeCache.clear()
      TypeCache.put(:same_key, "value1")
      TypeCache.put(:same_key, "value2")
      TypeCache.put(:same_key, "value3")
      assert TypeCache.size() == 1
    end

    # Note: :ets.info/2 returns :undefined instead of raising ArgumentError
    # when table doesn't exist, so the rescue block in size/0 is never triggered.
    # This test documents the actual behavior.
    test "returns :undefined when ETS table does not exist" do
      stop_type_cache_safely()

      # Ensure table is actually gone
      assert :ets.info(@ets_table) == :undefined

      # size returns :undefined because :ets.info/2 doesn't raise
      # The rescue block in TypeCache.size/0 is unreachable code
      result = TypeCache.size()
      assert result == :undefined

      # Restart for other tests
      {:ok, _pid} = TypeCache.start_link([])
    end

    test "decreases after clear" do
      TypeCache.clear()
      TypeCache.put(:key1, "v1")
      TypeCache.put(:key2, "v2")
      assert TypeCache.size() == 2

      TypeCache.clear()
      assert TypeCache.size() == 0
    end
  end

  # ============================================================================
  # keys/0 Tests - Complete Coverage
  # ============================================================================

  describe "keys/0" do
    test "returns empty list for empty cache" do
      TypeCache.clear()
      assert TypeCache.keys() == []
    end

    test "returns list of keys after insertions" do
      TypeCache.clear()
      TypeCache.put(:key1, "value1")
      TypeCache.put(:key2, "value2")

      keys = TypeCache.keys()
      assert is_list(keys)
      assert length(keys) == 2
      assert :key1 in keys
      assert :key2 in keys
    end

    test "does not include values in result" do
      TypeCache.clear()
      TypeCache.put(:my_key, "my_value")

      keys = TypeCache.keys()
      assert :my_key in keys
      refute "my_value" in keys
    end

    test "handles various key types" do
      TypeCache.clear()
      TypeCache.put(:atom_key, "v1")
      TypeCache.put("string_key", "v2")
      TypeCache.put({:tuple, :key}, "v3")
      TypeCache.put(123, "v4")

      keys = TypeCache.keys()
      assert length(keys) == 4
      assert :atom_key in keys
      assert "string_key" in keys
      assert {:tuple, :key} in keys
      assert 123 in keys
    end

    test "returns empty list when ETS table does not exist (rescue path)" do
      stop_type_cache_safely()

      # Ensure table is actually gone
      assert :ets.info(@ets_table) == :undefined

      # keys should return [] due to the rescue block
      # (ArgumentError is raised by :ets.tab2list on non-existent table)
      result = TypeCache.keys()
      assert result == []

      # Restart for other tests
      {:ok, _pid} = TypeCache.start_link([])
    end

    test "returns empty list after clear" do
      TypeCache.put(:key1, "v1")
      TypeCache.put(:key2, "v2")
      assert length(TypeCache.keys()) == 2

      TypeCache.clear()
      assert TypeCache.keys() == []
    end
  end

  # ============================================================================
  # Concurrent Access Tests
  # ============================================================================

  describe "concurrent access" do
    test "handles concurrent reads" do
      # Populate cache
      TypeCache.clear()

      for i <- 1..100 do
        TypeCache.put(:"key_#{i}", "value_#{i}")
      end

      # Concurrent reads from multiple processes
      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            key = :"key_#{i}"
            TypeCache.get(key)
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All reads should succeed
      Enum.each(Enum.with_index(results, 1), fn {result, i} ->
        assert result == {:ok, "value_#{i}"}
      end)
    end

    test "handles concurrent writes" do
      TypeCache.clear()

      # Concurrent writes from multiple processes
      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            TypeCache.put(:"concurrent_key_#{i}", "concurrent_value_#{i}")
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All writes should succeed
      assert Enum.all?(results, &(&1 == :ok))

      # Verify all values are present
      assert TypeCache.size() == 100
    end

    test "handles concurrent reads and writes" do
      TypeCache.clear()

      # Initial data
      for i <- 1..50 do
        TypeCache.put(:"mixed_key_#{i}", "initial_#{i}")
      end

      # Mix of reads and writes
      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            if rem(i, 2) == 0 do
              # Even: write new value
              TypeCache.put(:"mixed_key_#{i}", "updated_#{i}")
            else
              # Odd: read existing value
              TypeCache.get(:"mixed_key_#{rem(i, 50) + 1}")
            end
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All operations should complete
      assert length(results) == 100
    end

    test "handles concurrent size queries" do
      TypeCache.clear()

      for i <- 1..50 do
        TypeCache.put(:"size_key_#{i}", "value_#{i}")
      end

      tasks =
        for _i <- 1..20 do
          Task.async(fn ->
            TypeCache.size()
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All size queries should return 50
      assert Enum.all?(results, &(&1 == 50))
    end

    test "handles concurrent key queries" do
      TypeCache.clear()

      for i <- 1..10 do
        TypeCache.put(:"keys_test_#{i}", "value_#{i}")
      end

      tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            TypeCache.keys()
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All queries should return 10 keys
      assert Enum.all?(results, &(length(&1) == 10))
    end

    test "handles high-contention write scenario" do
      TypeCache.clear()

      # Many processes writing to the same key
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            TypeCache.put(:contention_key, "value_#{i}")
            TypeCache.get(:contention_key)
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All operations should complete successfully
      assert Enum.all?(results, fn result ->
               case result do
                 {:ok, _} -> true
                 _ -> false
               end
             end)

      # Only one entry should exist
      assert TypeCache.size() == 1
    end
  end

  # ============================================================================
  # Property-Based Tests
  # ============================================================================

  describe "property-based tests" do
    property "put followed by get returns the same value" do
      check all(
              key <- term(),
              value <- term()
            ) do
        TypeCache.put(key, value)
        assert TypeCache.get(key) == {:ok, value}
      end
    end

    property "size equals number of unique keys inserted" do
      check all(keys <- list_of(atom(:alphanumeric), max_length: 20)) do
        TypeCache.clear()

        Enum.each(keys, fn key ->
          TypeCache.put(key, "value")
        end)

        unique_count = keys |> Enum.uniq() |> length()
        assert TypeCache.size() == unique_count
      end
    end

    property "keys returns all inserted keys" do
      check all(key_value_pairs <- list_of({atom(:alphanumeric), term()}, max_length: 10)) do
        TypeCache.clear()

        Enum.each(key_value_pairs, fn {key, value} ->
          TypeCache.put(key, value)
        end)

        cached_keys = TypeCache.keys()
        expected_keys = key_value_pairs |> Enum.map(&elem(&1, 0)) |> Enum.uniq()

        assert length(cached_keys) == length(expected_keys)
        assert Enum.all?(expected_keys, &(&1 in cached_keys))
      end
    end

    property "clear resets size to 0" do
      check all(keys <- list_of(atom(:alphanumeric), min_length: 1, max_length: 10)) do
        TypeCache.clear()

        Enum.each(keys, fn key ->
          TypeCache.put(key, "value")
        end)

        assert TypeCache.size() > 0
        TypeCache.clear()
        assert TypeCache.size() == 0
      end
    end

    property "overwriting same key does not increase size" do
      check all(
              key <- atom(:alphanumeric),
              values <- list_of(term(), min_length: 2, max_length: 10)
            ) do
        TypeCache.clear()

        Enum.each(values, fn value ->
          TypeCache.put(key, value)
        end)

        assert TypeCache.size() == 1
      end
    end

    property "get returns last written value for key" do
      check all(
              key <- atom(:alphanumeric),
              values <- list_of(term(), min_length: 1, max_length: 5)
            ) do
        TypeCache.clear()

        Enum.each(values, fn value ->
          TypeCache.put(key, value)
        end)

        last_value = List.last(values)
        assert TypeCache.get(key) == {:ok, last_value}
      end
    end
  end

  # ============================================================================
  # Edge Cases and Boundary Tests
  # ============================================================================

  describe "edge cases" do
    test "handles empty string key" do
      TypeCache.put("", "empty_string_key")
      assert TypeCache.get("") == {:ok, "empty_string_key"}
    end

    test "handles empty atom key (via string)" do
      TypeCache.put(:"", "empty_atom_key")
      assert TypeCache.get(:"") == {:ok, "empty_atom_key"}
    end

    test "handles deeply nested structures as values" do
      deep_value = %{
        level1: %{
          level2: %{
            level3: %{
              level4: %{
                level5: [1, 2, 3, %{nested_list: [a: 1, b: 2]}]
              }
            }
          }
        }
      }

      TypeCache.put(:deep_key, deep_value)
      assert TypeCache.get(:deep_key) == {:ok, deep_value}
    end

    test "handles struct values" do
      struct_value = %URI{
        scheme: "https",
        host: "example.com",
        path: "/api",
        port: 443
      }

      TypeCache.put(:struct_key, struct_value)
      assert TypeCache.get(:struct_key) == {:ok, struct_value}
    end

    test "handles function values" do
      fun = fn x -> x * 2 end
      TypeCache.put(:fun_key, fun)
      {:ok, cached_fun} = TypeCache.get(:fun_key)
      assert cached_fun.(5) == 10
    end

    test "handles boolean values" do
      TypeCache.put(:true_key, true)
      TypeCache.put(:false_key, false)

      assert TypeCache.get(:true_key) == {:ok, true}
      assert TypeCache.get(:false_key) == {:ok, false}
    end

    test "handles keyword list values" do
      kw_list = [a: 1, b: 2, c: 3]
      TypeCache.put(:kw_key, kw_list)
      assert TypeCache.get(:kw_key) == {:ok, kw_list}
    end

    test "handles MapSet values" do
      mapset = MapSet.new([1, 2, 3, 4, 5])
      TypeCache.put(:mapset_key, mapset)
      assert TypeCache.get(:mapset_key) == {:ok, mapset}
    end

    test "handles Date and DateTime values" do
      date = Date.utc_today()
      datetime = DateTime.utc_now()

      TypeCache.put(:date_key, date)
      TypeCache.put(:datetime_key, datetime)

      assert TypeCache.get(:date_key) == {:ok, date}
      assert TypeCache.get(:datetime_key) == {:ok, datetime}
    end

    test "distinguishes between similar keys" do
      TypeCache.put(:key, "atom_key")
      TypeCache.put("key", "string_key")
      TypeCache.put({:key}, "tuple_key")

      assert TypeCache.get(:key) == {:ok, "atom_key"}
      assert TypeCache.get("key") == {:ok, "string_key"}
      assert TypeCache.get({:key}) == {:ok, "tuple_key"}
      assert TypeCache.size() == 3
    end

    test "handles integer keys" do
      TypeCache.put(0, "zero")
      TypeCache.put(1, "one")
      TypeCache.put(-1, "negative_one")
      TypeCache.put(999_999_999, "large_int")

      assert TypeCache.get(0) == {:ok, "zero"}
      assert TypeCache.get(1) == {:ok, "one"}
      assert TypeCache.get(-1) == {:ok, "negative_one"}
      assert TypeCache.get(999_999_999) == {:ok, "large_int"}
    end

    test "handles binary data values" do
      binary = <<0, 1, 2, 255, 128>>
      TypeCache.put(:binary_key, binary)
      assert TypeCache.get(:binary_key) == {:ok, binary}
    end

    test "handles Range values" do
      range = 1..100
      TypeCache.put(:range_key, range)
      assert TypeCache.get(:range_key) == {:ok, range}
    end
  end

  # ============================================================================
  # Memory and Performance Tests
  # ============================================================================

  describe "memory and performance" do
    test "handles large number of entries" do
      TypeCache.clear()
      entry_count = 10_000

      # Insert many entries
      for i <- 1..entry_count do
        TypeCache.put(:"perf_key_#{i}", %{value: i, data: "some_data_#{i}"})
      end

      assert TypeCache.size() == entry_count

      # Verify random access
      assert TypeCache.get(:perf_key_5000) == {:ok, %{value: 5000, data: "some_data_5000"}}
      assert TypeCache.get(:perf_key_1) == {:ok, %{value: 1, data: "some_data_1"}}
      assert TypeCache.get(:perf_key_9999) == {:ok, %{value: 9999, data: "some_data_9999"}}

      # Verify keys count
      assert length(TypeCache.keys()) == entry_count

      # Clean up
      TypeCache.clear()
    end

    test "clear is efficient for large caches" do
      TypeCache.clear()

      # Fill with entries
      for i <- 1..5_000 do
        TypeCache.put(:"clear_perf_#{i}", "value_#{i}")
      end

      # Measure clear time (should be fast)
      {time, result} = :timer.tc(fn -> TypeCache.clear() end)

      assert result == :ok
      assert TypeCache.size() == 0
      # Should complete in under 100ms (generous limit)
      assert time < 100_000
    end

    test "get performance is consistent regardless of cache size" do
      TypeCache.clear()

      # Populate with many entries
      for i <- 1..1_000 do
        TypeCache.put(:"bench_key_#{i}", "value_#{i}")
      end

      # Time 100 lookups
      {time, _} =
        :timer.tc(fn ->
          for _ <- 1..100 do
            TypeCache.get(:bench_key_500)
          end
        end)

      # 100 lookups should complete in under 10ms
      assert time < 10_000

      TypeCache.clear()
    end
  end

  # ============================================================================
  # Integration Tests - TypeCache with typical usage patterns
  # ============================================================================

  describe "typical usage patterns" do
    test "caching type specifications" do
      # Simulate caching OpenAPI schemas for types
      type_key = {:spec, {MyModule, :my_function, 2}}

      schema = %{
        type: :object,
        properties: %{
          name: %{type: :string},
          age: %{type: :integer}
        },
        required: [:name]
      }

      TypeCache.put(type_key, schema)
      assert TypeCache.get(type_key) == {:ok, schema}
    end

    test "caching multiple related types" do
      # Cache multiple type definitions
      types = [
        {{:spec, :type1}, %{type: :string}},
        {{:spec, :type2}, %{type: :integer}},
        {{:spec, :type3}, %{type: :boolean}},
        {{:spec, :type4}, %{type: :array, items: %{type: :string}}}
      ]

      Enum.each(types, fn {key, value} ->
        TypeCache.put(key, value)
      end)

      # Verify all were cached
      assert TypeCache.size() == 4

      # Verify retrieval
      Enum.each(types, fn {key, value} ->
        assert TypeCache.get(key) == {:ok, value}
      end)
    end

    test "cache invalidation workflow" do
      # Populate cache
      TypeCache.put(:old_type1, %{version: 1})
      TypeCache.put(:old_type2, %{version: 1})

      # Verify cache is populated
      assert TypeCache.size() == 2

      # Invalidate entire cache (e.g., after code reload)
      TypeCache.clear()

      # Verify cache is empty
      assert TypeCache.size() == 0
      assert TypeCache.get(:old_type1) == :miss
      assert TypeCache.get(:old_type2) == :miss

      # Repopulate with new data
      TypeCache.put(:old_type1, %{version: 2})
      TypeCache.put(:old_type2, %{version: 2})

      # Verify new data is cached
      assert TypeCache.get(:old_type1) == {:ok, %{version: 2}}
      assert TypeCache.get(:old_type2) == {:ok, %{version: 2}}
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp stop_type_cache_safely do
    case GenServer.whereis(TypeCache) do
      nil ->
        :ok

      pid ->
        try do
          GenServer.stop(pid, :normal, 1000)
        catch
          :exit, _ -> :ok
        end

        # Wait for process to fully terminate and table to be destroyed
        Process.sleep(50)
        # Ensure table is gone
        wait_for_table_destruction()
    end
  end

  defp wait_for_table_destruction(attempts \\ 10) do
    if :ets.info(@ets_table) != :undefined and attempts > 0 do
      Process.sleep(10)
      wait_for_table_destruction(attempts - 1)
    end
  end

  defp ensure_type_cache_running do
    case GenServer.whereis(TypeCache) do
      nil ->
        {:ok, _pid} = TypeCache.start_link([])
        :ok

      _pid ->
        :ok
    end
  end
end
