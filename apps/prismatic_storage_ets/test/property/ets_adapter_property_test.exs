defmodule PrismaticStorageEts.Property.EtsAdapterPropertyTest do
  @moduledoc """
  Property-based tests for ETS adapter invariants.

  Uses StreamData generators to verify ETS adapter maintains all expected
  storage invariants across randomly generated inputs.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  use PrismaticTest.AdapterPropertyTest,
    adapter_module: PrismaticStorageEts,
    adapter_config: [table_name: :ets_property_test, table_opts: [:set, :public]],
    iterations: 100

  # Standard property tests are automatically included via __using__

  # ETS-specific property tests below

  property "concurrent puts maintain consistency", %{adapter: adapter} do
    check all(
            batch <- storage_batch(min_size: 10, max_size: 50),
            max_runs: 50
          ) do
      # Perform concurrent puts
      tasks =
        Enum.map(batch, fn {key, value} ->
          Task.async(fn ->
            PrismaticStorageCore.Storable.put(adapter, key, value)
          end)
        end)

      # Wait for all to complete
      Enum.each(tasks, &Task.await/1)

      # All values should be retrievable
      Enum.each(batch, fn {key, value} ->
        assert {:ok, ^value} = PrismaticStorageCore.Storable.get(adapter, key)
      end)

      # Cleanup
      keys = Enum.map(batch, fn {key, _} -> key end)
      PrismaticStorageCore.Storable.delete_batch(adapter, keys)
    end
  end

  property "concurrent reads return consistent values", %{adapter: adapter} do
    check all(
            key <- storage_key(),
            value <- storage_value(),
            max_runs: 50
          ) do
      # Put initial value
      PrismaticStorageCore.Storable.put(adapter, key, value)

      # Perform 10 concurrent reads
      tasks =
        Enum.map(1..10, fn _ ->
          Task.async(fn ->
            PrismaticStorageCore.Storable.get(adapter, key)
          end)
        end)

      # All reads should return same value
      results = Enum.map(tasks, &Task.await/1)
      assert Enum.all?(results, fn result -> result == {:ok, value} end)

      # Cleanup
      PrismaticStorageCore.Storable.delete(adapter, key)
    end
  end

  property "mixed concurrent operations maintain consistency", %{adapter: adapter} do
    check all(
            key <- storage_key(),
            values <- list_of(storage_value(), min_length: 5, max_length: 10),
            max_runs: 50
          ) do
      # Interleave puts, gets, and deletes
      tasks =
        Enum.flat_map(values, fn value ->
          [
            Task.async(fn -> PrismaticStorageCore.Storable.put(adapter, key, value) end),
            Task.async(fn -> PrismaticStorageCore.Storable.get(adapter, key) end)
          ]
        end)

      # Wait for all operations
      results = Enum.map(tasks, &Task.await/1)

      # Should have mix of :ok and {:ok, _} or {:error, :not_found}
      assert Enum.any?(results, fn r -> r == :ok end)
      assert Enum.any?(results, fn r -> match?({:ok, _}, r) or match?({:error, _}, r) end)

      # Cleanup
      PrismaticStorageCore.Storable.delete(adapter, key)
    end
  end

  property "table can handle many unique keys", %{adapter: adapter} do
    check all(
            batch <- storage_batch(min_size: 100, max_size: 500),
            max_runs: 20
          ) do
      # Put large batch
      PrismaticStorageCore.Storable.put_batch(adapter, batch)

      # Sample random keys and verify
      sample_keys = batch |> Enum.take_random(10) |> Enum.map(fn {k, _} -> k end)

      Enum.each(sample_keys, fn key ->
        expected_value = Enum.find_value(batch, fn {k, v} -> if k == key, do: v end)
        assert {:ok, ^expected_value} = PrismaticStorageCore.Storable.get(adapter, key)
      end)

      # Cleanup
      keys = Enum.map(batch, fn {key, _} -> key end)
      PrismaticStorageCore.Storable.delete_batch(adapter, keys)
    end
  end

  property "empty string keys are handled correctly", %{adapter: adapter} do
    check all(
            value <- storage_value(),
            max_runs: 50
          ) do
      key = ""

      assert :ok = PrismaticStorageCore.Storable.put(adapter, key, value)
      assert {:ok, ^value} = PrismaticStorageCore.Storable.get(adapter, key)
      assert :ok = PrismaticStorageCore.Storable.delete(adapter, key)
    end
  end

  property "unicode keys are handled correctly", %{adapter: adapter} do
    check all(
            value <- storage_value(),
            max_runs: 50
          ) do
      unicode_keys = [
        "ąśźéñ",
        "中文",
        "🚀🎉",
        "Ελληνικά",
        "עברית"
      ]

      Enum.each(unicode_keys, fn key ->
        assert :ok = PrismaticStorageCore.Storable.put(adapter, key, value)
        assert {:ok, ^value} = PrismaticStorageCore.Storable.get(adapter, key)
        assert :ok = PrismaticStorageCore.Storable.delete(adapter, key)
      end)
    end
  end

  property "very long keys are handled correctly", %{adapter: adapter} do
    check all(
            value <- storage_value(),
            max_runs: 30
          ) do
      # Test various long key lengths
      key_lengths = [100, 1000, 10_000]

      Enum.each(key_lengths, fn length ->
        key = String.duplicate("a", length)
        assert :ok = PrismaticStorageCore.Storable.put(adapter, key, value)
        assert {:ok, ^value} = PrismaticStorageCore.Storable.get(adapter, key)
        assert :ok = PrismaticStorageCore.Storable.delete(adapter, key)
      end)
    end
  end

  property "special character keys are handled correctly", %{adapter: adapter} do
    check all(
            value <- storage_value(),
            max_runs: 50
          ) do
      special_keys = [
        "key:with:colons",
        "key/with/slashes",
        "key-with-dashes",
        "key.with.dots",
        "key_with_underscores",
        "key with spaces",
        "key\twith\ttabs",
        "key\nwith\nnewlines"
      ]

      Enum.each(special_keys, fn key ->
        assert :ok = PrismaticStorageCore.Storable.put(adapter, key, value)
        assert {:ok, ^value} = PrismaticStorageCore.Storable.get(adapter, key)
        assert :ok = PrismaticStorageCore.Storable.delete(adapter, key)
      end)
    end
  end

  property "deeply nested maps are preserved", %{adapter: adapter} do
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
                data: "deep value",
                list: [1, 2, 3],
                nested_list: [[1, 2], [3, 4]]
              }
            }
          }
        },
        parallel: %{
          branch: %{
            leaf: "value"
          }
        }
      }

      assert :ok = PrismaticStorageCore.Storable.put(adapter, key, value)
      assert {:ok, retrieved} = PrismaticStorageCore.Storable.get(adapter, key)

      # Verify deep structure preserved
      assert get_in(retrieved, [:level1, :level2, :level3, :level4, :data]) == "deep value"
      assert get_in(retrieved, [:level1, :level2, :level3, :level4, :list]) == [1, 2, 3]
      assert get_in(retrieved, [:parallel, :branch, :leaf]) == "value"

      PrismaticStorageCore.Storable.delete(adapter, key)
    end
  end

  property "large values are handled correctly", %{adapter: adapter} do
    check all(
            key <- storage_key(),
            max_runs: 20
          ) do
      # Test various large value sizes
      sizes = [1_000, 10_000, 100_000]

      Enum.each(sizes, fn size ->
        value = String.duplicate("x", size)
        assert :ok = PrismaticStorageCore.Storable.put(adapter, key, value)
        assert {:ok, ^value} = PrismaticStorageCore.Storable.get(adapter, key)
        assert byte_size(value) == size
        PrismaticStorageCore.Storable.delete(adapter, key)
      end)
    end
  end
end
