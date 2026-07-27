defmodule PrismaticStorageCore.Traits.StorablePropertyTest do
  @moduledoc """
  Property-based tests for Storable trait contract.

  Validates that all storage adapters implementing the Storable trait
  maintain fundamental storage invariants across all possible inputs.

  Uses StreamData generators to test edge cases, concurrent operations,
  and data preservation guarantees.

  ## Test Coverage

  - **Data Integrity**: Put/get roundtrip preserves all data types
  - **Idempotency**: Delete operations are idempotent
  - **Consistency**: Batch and individual operations are equivalent
  - **Edge Cases**: Empty strings, nil, unicode, large values
  - **Concurrency**: Operations maintain consistency under concurrent load
  - **Overwrite Semantics**: Put overwrites previous values correctly
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  import PrismaticStorageCore.PropertyGenerators

  # Test with ETS adapter as reference implementation (if available).
  # storage_core cannot depend on prismatic_storage_ets (dependency cycle),
  # so per-app runs skip this module; umbrella-root runs exercise it fully.
  @ets_available Code.ensure_loaded?(PrismaticStorageEts)

  unless @ets_available do
    @moduletag skip: "PrismaticStorageEts not available (per-app run; covered at umbrella root)"
  end

  setup do
    # Each test gets its own unique table
    table_name = :"test_storable_#{System.unique_integer([:positive])}"
    adapter = PrismaticStorageEts.new(table_name: table_name)

    on_exit(fn ->
      # Cleanup table
      if :ets.info(table_name) != :undefined do
        :ets.delete(table_name)
      end
    end)

    {:ok, adapter: adapter, adapter_module: PrismaticStorageEts}
  end

  # =============================================================================
  # CORE STORABLE TRAIT PROPERTIES
  # =============================================================================

  property "put and get are consistent for all data types", %{
    adapter: adapter,
    adapter_module: mod
  } do
    check all(
            key <- storage_key(),
            value <- storage_value(),
            max_runs: 100
          ) do
      # Write value
      assert :ok = mod.put(adapter, key, value)

      # Read it back
      assert {:ok, retrieved} = mod.get(adapter, key)

      # Values should be identical
      assert retrieved == value, """
      Put/get roundtrip failed
      Key: #{inspect(key)}
      Expected: #{inspect(value)}
      Got: #{inspect(retrieved)}
      """

      # Cleanup
      mod.delete(adapter, key)
    end
  end

  property "delete is idempotent", %{adapter: adapter, adapter_module: mod} do
    check all(
            key <- storage_key(),
            max_runs: 100
          ) do
      # Ensure key doesn't exist
      mod.delete(adapter, key)

      # First delete
      assert :ok = mod.delete(adapter, key)

      # Second delete should still succeed
      assert :ok = mod.delete(adapter, key)

      # Third delete should still succeed
      assert :ok = mod.delete(adapter, key)

      # Get should still return not_found
      assert {:error, :not_found} = mod.get(adapter, key)
    end
  end

  property "get on non-existent key returns not_found", %{
    adapter: adapter,
    adapter_module: mod
  } do
    check all(
            key <- storage_key(),
            max_runs: 100
          ) do
      # Ensure key doesn't exist
      mod.delete(adapter, key)

      # Get should return error
      assert {:error, :not_found} = mod.get(adapter, key)
    end
  end

  property "overwriting values works correctly", %{adapter: adapter, adapter_module: mod} do
    check all(
            key <- storage_key(),
            value1 <- storage_value(),
            value2 <- storage_value(),
            max_runs: 100
          ) do
      # Write first value
      assert :ok = mod.put(adapter, key, value1)
      assert {:ok, ^value1} = mod.get(adapter, key)

      # Overwrite with second value
      assert :ok = mod.put(adapter, key, value2)
      assert {:ok, retrieved} = mod.get(adapter, key)

      # Should have second value, not first
      assert retrieved == value2

      # Cleanup
      mod.delete(adapter, key)
    end
  end

  property "delete removes key", %{adapter: adapter, adapter_module: mod} do
    check all(
            key <- storage_key(),
            value <- storage_value(),
            max_runs: 100
          ) do
      # Put value
      assert :ok = mod.put(adapter, key, value)
      assert {:ok, ^value} = mod.get(adapter, key)

      # Delete
      assert :ok = mod.delete(adapter, key)

      # Should be gone
      assert {:error, :not_found} = mod.get(adapter, key)
    end
  end

  # =============================================================================
  # EDGE CASE PROPERTIES
  # =============================================================================

  property "empty string keys are handled correctly", %{
    adapter: adapter,
    adapter_module: mod
  } do
    check all(
            value <- storage_value(),
            max_runs: 50
          ) do
      key = ""

      assert :ok = mod.put(adapter, key, value)
      assert {:ok, ^value} = mod.get(adapter, key)
      assert :ok = mod.delete(adapter, key)
    end
  end

  property "unicode keys are preserved correctly", %{adapter: adapter, adapter_module: mod} do
    unicode_keys = [
      "ąśźéñ",
      # Polish diacritics
      "中文",
      # Chinese
      "🚀🎉💻",
      # Emojis
      "Ελληνικά",
      # Greek
      "עברית",
      # Hebrew
      "Русский",
      # Cyrillic
      "日本語",
      # Japanese
      "한국어"
      # Korean
    ]

    check all(
            value <- storage_value(),
            max_runs: 50
          ) do
      Enum.each(unicode_keys, fn key ->
        assert :ok = mod.put(adapter, key, value)
        assert {:ok, ^value} = mod.get(adapter, key)
        assert :ok = mod.delete(adapter, key)
      end)
    end
  end

  property "very long keys are handled correctly", %{adapter: adapter, adapter_module: mod} do
    check all(
            value <- storage_value(),
            max_runs: 30
          ) do
      # Test various long key lengths
      key_lengths = [100, 1000, 10_000]

      Enum.each(key_lengths, fn length ->
        key = String.duplicate("a", length)
        assert :ok = mod.put(adapter, key, value)
        assert {:ok, ^value} = mod.get(adapter, key)
        assert :ok = mod.delete(adapter, key)
      end)
    end
  end

  property "special character keys are handled correctly", %{
    adapter: adapter,
    adapter_module: mod
  } do
    special_keys = [
      "key:with:colons",
      "key/with/slashes",
      "key-with-dashes",
      "key.with.dots",
      "key_with_underscores",
      "key with spaces",
      "key\twith\ttabs",
      "key\nwith\nnewlines",
      "key|with|pipes",
      "key@with@at",
      "key#with#hash",
      "key$with$dollar",
      "key%with%percent"
    ]

    check all(
            value <- storage_value(),
            max_runs: 50
          ) do
      Enum.each(special_keys, fn key ->
        assert :ok = mod.put(adapter, key, value)
        assert {:ok, ^value} = mod.get(adapter, key)
        assert :ok = mod.delete(adapter, key)
      end)
    end
  end

  property "nil values are preserved", %{adapter: adapter, adapter_module: mod} do
    check all(
            key <- storage_key(),
            max_runs: 50
          ) do
      assert :ok = mod.put(adapter, key, nil)
      assert {:ok, retrieved} = mod.get(adapter, key)
      assert retrieved == nil
      mod.delete(adapter, key)
    end
  end

  property "boolean values are preserved", %{adapter: adapter, adapter_module: mod} do
    check all(
            key <- storage_key(),
            value <- boolean(),
            max_runs: 50
          ) do
      assert :ok = mod.put(adapter, key, value)
      assert {:ok, ^value} = mod.get(adapter, key)
      mod.delete(adapter, key)
    end
  end

  property "large values are handled correctly", %{adapter: adapter, adapter_module: mod} do
    check all(
            key <- storage_key(),
            max_runs: 20
          ) do
      # Test various large value sizes
      sizes = [1_000, 10_000, 100_000, 1_000_000]

      Enum.each(sizes, fn size ->
        value = String.duplicate("x", size)
        assert :ok = mod.put(adapter, key, value)
        assert {:ok, retrieved} = mod.get(adapter, key)
        assert byte_size(retrieved) == size
        assert retrieved == value
        mod.delete(adapter, key)
      end)
    end
  end

  property "deeply nested maps are preserved", %{adapter: adapter, adapter_module: mod} do
    check all(
            key <- storage_key(),
            max_runs: 30
          ) do
      # Create deeply nested structure
      value = %{
        level1: %{
          level2: %{
            level3: %{
              level4: %{
                level5: %{
                  data: "deep value",
                  list: [1, 2, 3],
                  nested_list: [[1, 2], [3, 4]],
                  nested_map: %{inner: "value"}
                }
              }
            }
          }
        },
        parallel: %{
          branch1: %{
            leaf: "value1"
          },
          branch2: %{
            leaf: "value2"
          }
        }
      }

      assert :ok = mod.put(adapter, key, value)
      assert {:ok, retrieved} = mod.get(adapter, key)

      # Verify deep structure preserved
      assert get_in(retrieved, [:level1, :level2, :level3, :level4, :level5, :data]) ==
               "deep value"

      assert get_in(retrieved, [:level1, :level2, :level3, :level4, :level5, :list]) == [1, 2, 3]
      assert get_in(retrieved, [:parallel, :branch1, :leaf]) == "value1"
      assert get_in(retrieved, [:parallel, :branch2, :leaf]) == "value2"

      mod.delete(adapter, key)
    end
  end

  property "lists preserve order and duplicates", %{adapter: adapter, adapter_module: mod} do
    check all(
            key <- storage_key(),
            list <- list_of(one_of([integer(), string(:alphanumeric)]), max_length: 50),
            max_runs: 50
          ) do
      assert :ok = mod.put(adapter, key, list)
      assert {:ok, retrieved} = mod.get(adapter, key)

      # List structure and order preserved
      assert is_list(retrieved)
      assert length(retrieved) == length(list)
      assert retrieved == list

      mod.delete(adapter, key)
    end
  end

  property "tuples are preserved with correct arity", %{adapter: adapter, adapter_module: mod} do
    check all(
            key <- storage_key(),
            max_runs: 50
          ) do
      test_tuples = [
        {:ok},
        {:ok, "value"},
        {:ok, "value", 123},
        {:error, :not_found},
        {1, 2, 3, 4, 5}
      ]

      Enum.each(test_tuples, fn tuple ->
        assert :ok = mod.put(adapter, key, tuple)
        assert {:ok, ^tuple} = mod.get(adapter, key)
      end)

      mod.delete(adapter, key)
    end
  end

  property "binary data is preserved byte-for-byte", %{adapter: adapter, adapter_module: mod} do
    check all(
            key <- storage_key(),
            binary <- binary(min_length: 0, max_length: 1000),
            max_runs: 50
          ) do
      assert :ok = mod.put(adapter, key, binary)
      assert {:ok, retrieved} = mod.get(adapter, key)
      assert is_binary(retrieved)
      assert byte_size(retrieved) == byte_size(binary)
      assert retrieved == binary

      mod.delete(adapter, key)
    end
  end

  # =============================================================================
  # BATCH OPERATION PROPERTIES
  # =============================================================================

  property "batch put and individual puts are equivalent", %{
    adapter: adapter,
    adapter_module: mod
  } do
    check all(
            batch <- storage_batch(min_size: 1, max_size: 20),
            max_runs: 50
          ) do
      # Put items individually
      Enum.each(batch, fn {key, value} ->
        mod.put(adapter, "individual_#{key}", value)
      end)

      # Put items as batch
      batch_items = Enum.map(batch, fn {key, value} -> {"batch_#{key}", value} end)
      mod.put_batch(adapter, batch_items)

      # Both methods should produce same results
      Enum.each(batch, fn {key, value} ->
        {:ok, individual_value} = mod.get(adapter, "individual_#{key}")
        {:ok, batch_value} = mod.get(adapter, "batch_#{key}")
        assert individual_value == batch_value
        assert individual_value == value
      end)

      # Cleanup
      Enum.each(batch, fn {key, _} ->
        mod.delete(adapter, "individual_#{key}")
        mod.delete(adapter, "batch_#{key}")
      end)
    end
  end

  property "batch get returns all values correctly", %{adapter: adapter, adapter_module: mod} do
    check all(
            batch <- storage_batch(min_size: 1, max_size: 15),
            max_runs: 50
          ) do
      # Put all items
      mod.put_batch(adapter, batch)

      # Get all keys as batch
      keys = Enum.map(batch, fn {key, _} -> key end)
      {:ok, results} = mod.get_batch(adapter, keys)

      # All values should match
      # Convert results to map if it's a list of tuples
      results_map =
        if is_list(results) do
          Map.new(results)
        else
          results
        end

      assert map_size(results_map) == length(batch)

      Enum.each(batch, fn {key, value} ->
        assert Map.get(results_map, key) == value
      end)

      # Cleanup
      Enum.each(keys, &mod.delete(adapter, &1))
    end
  end

  property "batch delete removes all items", %{adapter: adapter, adapter_module: mod} do
    check all(
            batch <- storage_batch(min_size: 1, max_size: 15),
            max_runs: 50
          ) do
      # Put all items
      mod.put_batch(adapter, batch)

      # Verify all items exist
      Enum.each(batch, fn {key, value} ->
        assert {:ok, ^value} = mod.get(adapter, key)
      end)

      # Delete all keys as batch
      keys = Enum.map(batch, fn {key, _} -> key end)
      assert :ok = mod.delete_batch(adapter, keys)

      # All keys should be gone
      Enum.each(keys, fn key ->
        assert {:error, :not_found} = mod.get(adapter, key)
      end)
    end
  end

  property "empty batch operations succeed", %{adapter: adapter, adapter_module: mod} do
    check all(
            _seed <- integer(),
            max_runs: 20
          ) do
      # Empty batch put
      assert :ok = mod.put_batch(adapter, [])

      # Empty batch get
      assert {:ok, results} = mod.get_batch(adapter, [])
      assert results == %{} or results == []

      # Empty batch delete
      assert :ok = mod.delete_batch(adapter, [])
    end
  end

  # =============================================================================
  # CONCURRENT OPERATION PROPERTIES
  # =============================================================================

  property "concurrent puts maintain consistency", %{adapter: adapter, adapter_module: mod} do
    check all(
            batch <- storage_batch(min_size: 10, max_size: 50),
            max_runs: 30
          ) do
      # Perform concurrent puts
      tasks =
        Enum.map(batch, fn {key, value} ->
          Task.async(fn ->
            mod.put(adapter, key, value)
          end)
        end)

      # Wait for all to complete
      results = Enum.map(tasks, &Task.await/1)
      assert Enum.all?(results, &(&1 == :ok))

      # All values should be retrievable
      Enum.each(batch, fn {key, value} ->
        assert {:ok, ^value} = mod.get(adapter, key)
      end)

      # Cleanup
      keys = Enum.map(batch, fn {key, _} -> key end)
      mod.delete_batch(adapter, keys)
    end
  end

  property "concurrent reads return consistent values", %{adapter: adapter, adapter_module: mod} do
    check all(
            key <- storage_key(),
            value <- storage_value(),
            max_runs: 30
          ) do
      # Put initial value
      mod.put(adapter, key, value)

      # Perform 10 concurrent reads
      tasks =
        Enum.map(1..10, fn _ ->
          Task.async(fn ->
            mod.get(adapter, key)
          end)
        end)

      # All reads should return same value
      results = Enum.map(tasks, &Task.await/1)
      assert Enum.all?(results, fn result -> result == {:ok, value} end)

      # Cleanup
      mod.delete(adapter, key)
    end
  end

  property "concurrent puts to same key are eventually consistent", %{
    adapter: adapter,
    adapter_module: mod
  } do
    check all(
            key <- storage_key(),
            values <- list_of(storage_value(), min_length: 5, max_length: 10),
            max_runs: 30
          ) do
      # Perform concurrent puts to same key
      tasks =
        Enum.map(values, fn value ->
          Task.async(fn ->
            mod.put(adapter, key, value)
          end)
        end)

      # Wait for all operations
      results = Enum.map(tasks, &Task.await/1)
      assert Enum.all?(results, &(&1 == :ok))

      # Final value should be one of the values written
      assert {:ok, final_value} = mod.get(adapter, key)
      assert final_value in values

      # Cleanup
      mod.delete(adapter, key)
    end
  end

  property "mixed concurrent operations maintain consistency", %{
    adapter: adapter,
    adapter_module: mod
  } do
    check all(
            key <- storage_key(),
            values <- list_of(storage_value(), min_length: 5, max_length: 10),
            max_runs: 30
          ) do
      # Interleave puts, gets, and deletes
      tasks =
        Enum.flat_map(values, fn value ->
          [
            Task.async(fn -> mod.put(adapter, key, value) end),
            Task.async(fn -> mod.get(adapter, key) end),
            Task.async(fn -> mod.delete(adapter, key) end)
          ]
        end)

      # Wait for all operations
      results = Enum.map(tasks, &Task.await/1)

      # Should have mix of :ok and {:ok, _} or {:error, :not_found}
      assert Enum.any?(results, fn r -> r == :ok end)

      assert Enum.any?(results, fn r ->
               match?({:ok, _}, r) or match?({:error, _}, r)
             end)

      # Cleanup
      mod.delete(adapter, key)
    end
  end

  # =============================================================================
  # STRESS TEST PROPERTIES
  # =============================================================================

  property "adapter handles many unique keys", %{adapter: adapter, adapter_module: mod} do
    check all(
            batch <- storage_batch(min_size: 100, max_size: 500),
            max_runs: 10
          ) do
      # Put large batch
      mod.put_batch(adapter, batch)

      # Sample random keys and verify
      sample_keys = batch |> Enum.take_random(10) |> Enum.map(fn {k, _} -> k end)

      Enum.each(sample_keys, fn key ->
        {^key, expected_value} = Enum.find(batch, fn {k, _v} -> k == key end)
        assert {:ok, ^expected_value} = mod.get(adapter, key)
      end)

      # Cleanup
      keys = Enum.map(batch, fn {key, _} -> key end)
      mod.delete_batch(adapter, keys)
    end
  end

  property "rapid put/delete cycles work correctly", %{adapter: adapter, adapter_module: mod} do
    check all(
            key <- storage_key(),
            values <- list_of(storage_value(), min_length: 10, max_length: 20),
            max_runs: 20
          ) do
      # Rapid cycles of put/delete
      Enum.each(values, fn value ->
        assert :ok = mod.put(adapter, key, value)
        assert {:ok, ^value} = mod.get(adapter, key)
        assert :ok = mod.delete(adapter, key)
        assert {:error, :not_found} = mod.get(adapter, key)
      end)
    end
  end

  property "adapter survives random operation sequences", %{
    adapter: adapter,
    adapter_module: mod
  } do
    operations = [
      :put,
      :get,
      :delete,
      :put,
      :get
    ]

    check all(
            keys <- list_of(storage_key(), min_length: 5, max_length: 10),
            values <- list_of(storage_value(), min_length: 5, max_length: 10),
            max_runs: 20
          ) do
      # Execute random sequences of operations
      pairs = Enum.zip(keys, values)

      Enum.each(pairs, fn {key, value} ->
        Enum.each(operations, fn op ->
          case op do
            :put ->
              assert :ok = mod.put(adapter, key, value)

            :get ->
              # May or may not exist
              result = mod.get(adapter, key)
              assert match?({:ok, _}, result) or match?({:error, :not_found}, result)

            :delete ->
              assert :ok = mod.delete(adapter, key)
          end
        end)
      end)

      # Cleanup
      Enum.each(keys, &mod.delete(adapter, &1))
    end
  end
end
