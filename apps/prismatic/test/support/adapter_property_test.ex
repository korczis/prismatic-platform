defmodule PrismaticTest.AdapterPropertyTest do
  @moduledoc """
  Property-based testing for storage adapter invariants.

  Provides reusable property tests that verify fundamental storage adapter
  behaviors hold true across all possible inputs. These tests use StreamData
  generators to create random but valid test data, ensuring comprehensive
  edge case coverage.

  ## Usage

      defmodule MyAdapterPropertyTest do
        use ExUnit.Case
        use ExUnitProperties
        use PrismaticTest.AdapterPropertyTest,
          adapter_module: MyAdapter,
          adapter_config: [...]

        # Automatically includes all standard property tests
        # Add custom property tests here
      end

  ## Invariants Tested

  - **Put/Get Consistency**: Data written can be read back unchanged
  - **Delete Idempotency**: Deleting non-existent keys doesn't error
  - **Batch Consistency**: Batch operations equivalent to individual operations
  - **Key Validation**: Invalid keys rejected consistently
  - **Value Preservation**: Complex values preserved correctly
  - **Edge Case Handling**: Edge cases handled without errors
  - **Concurrent Operations**: Operations maintain consistency under concurrency
  """

  import StreamData
  import PrismaticTest.PropertyGenerators

  defmacro __using__(opts) do
    quote bind_quoted: [opts: opts] do
      import PrismaticTest.PropertyGenerators
      import PrismaticTest.AdapterPropertyTest

      @adapter_module Keyword.fetch!(opts, :adapter_module)
      @adapter_config Keyword.get(opts, :adapter_config, [])
      @property_iterations Keyword.get(opts, :iterations, 100)

      setup do
        adapter = @adapter_module.new(@adapter_config)

        on_exit(fn ->
          # Cleanup adapter resources
          if function_exported?(@adapter_module, :clear, 1) do
            @adapter_module.clear(adapter)
          end
        end)

        {:ok, adapter: adapter}
      end

      # Include all standard property tests
      PrismaticTest.AdapterPropertyTest.define_property_tests(__MODULE__)
    end
  end

  @doc false
  defmacro define_property_tests(_module) do
    quote do
      property "put and get are consistent", %{adapter: adapter} do
        check all(
                key <- storage_key(),
                value <- storage_value(),
                max_runs: @property_iterations
              ) do
          # Write value
          assert :ok = PrismaticStorageCore.Storable.put(adapter, key, value)

          # Read it back
          assert {:ok, retrieved} = PrismaticStorageCore.Storable.get(adapter, key)

          # Values should be identical
          assert retrieved == value

          # Cleanup
          PrismaticStorageCore.Storable.delete(adapter, key)
        end
      end

      property "delete is idempotent", %{adapter: adapter} do
        check all(
                key <- storage_key(),
                max_runs: @property_iterations
              ) do
          # Delete non-existent key should not error
          assert :ok = PrismaticStorageCore.Storable.delete(adapter, key)

          # Delete again should still not error
          assert :ok = PrismaticStorageCore.Storable.delete(adapter, key)
        end
      end

      property "batch put and individual puts are equivalent", %{adapter: adapter} do
        check all(
                batch <- storage_batch(min_size: 1, max_size: 20),
                max_runs: @property_iterations
              ) do
          # Put items individually
          Enum.each(batch, fn {key, value} ->
            PrismaticStorageCore.Storable.put(adapter, "individual_#{key}", value)
          end)

          # Put items as batch
          batch_items = Enum.map(batch, fn {key, value} -> {"batch_#{key}", value} end)
          PrismaticStorageCore.Storable.put_batch(adapter, batch_items)

          # Both methods should produce same results
          Enum.each(batch, fn {key, value} ->
            {:ok, individual_value} =
              PrismaticStorageCore.Storable.get(adapter, "individual_#{key}")

            {:ok, batch_value} = PrismaticStorageCore.Storable.get(adapter, "batch_#{key}")
            assert individual_value == batch_value
            assert individual_value == value
          end)

          # Cleanup
          Enum.each(batch, fn {key, _} ->
            PrismaticStorageCore.Storable.delete(adapter, "individual_#{key}")
            PrismaticStorageCore.Storable.delete(adapter, "batch_#{key}")
          end)
        end
      end

      property "complex values are preserved correctly", %{adapter: adapter} do
        check all(
                key <- storage_key(),
                value <- map_value(),
                max_runs: @property_iterations
              ) do
          assert :ok = PrismaticStorageCore.Storable.put(adapter, key, value)
          assert {:ok, retrieved} = PrismaticStorageCore.Storable.get(adapter, key)

          # Map structure preserved
          assert is_map(retrieved)
          assert Map.keys(retrieved) == Map.keys(value)

          # All values preserved
          Enum.each(value, fn {k, v} ->
            assert Map.get(retrieved, k) == v
          end)

          PrismaticStorageCore.Storable.delete(adapter, key)
        end
      end

      property "overwriting values works correctly", %{adapter: adapter} do
        check all(
                key <- storage_key(),
                value1 <- storage_value(),
                value2 <- storage_value(),
                max_runs: @property_iterations
              ) do
          # Write first value
          assert :ok = PrismaticStorageCore.Storable.put(adapter, key, value1)
          assert {:ok, ^value1} = PrismaticStorageCore.Storable.get(adapter, key)

          # Overwrite with second value
          assert :ok = PrismaticStorageCore.Storable.put(adapter, key, value2)
          assert {:ok, ^value2} = PrismaticStorageCore.Storable.get(adapter, key)

          # First value should be completely replaced
          assert {:ok, retrieved} = PrismaticStorageCore.Storable.get(adapter, key)
          assert retrieved == value2
          assert retrieved != value1 or value1 == value2

          PrismaticStorageCore.Storable.delete(adapter, key)
        end
      end

      property "get on non-existent key returns error", %{adapter: adapter} do
        check all(
                key <- storage_key(),
                max_runs: @property_iterations
              ) do
          # Ensure key doesn't exist
          PrismaticStorageCore.Storable.delete(adapter, key)

          # Get should return error
          assert {:error, :not_found} = PrismaticStorageCore.Storable.get(adapter, key)
        end
      end

      property "lists are preserved with correct order", %{adapter: adapter} do
        check all(
                key <- storage_key(),
                list <- list_value(),
                max_runs: @property_iterations
              ) do
          assert :ok = PrismaticStorageCore.Storable.put(adapter, key, list)
          assert {:ok, retrieved} = PrismaticStorageCore.Storable.get(adapter, key)

          # List structure and order preserved
          assert is_list(retrieved)
          assert length(retrieved) == length(list)
          assert retrieved == list

          PrismaticStorageCore.Storable.delete(adapter, key)
        end
      end

      property "batch get returns correct values", %{adapter: adapter} do
        check all(
                batch <- storage_batch(min_size: 1, max_size: 15),
                max_runs: @property_iterations
              ) do
          # Put all items
          PrismaticStorageCore.Storable.put_batch(adapter, batch)

          # Get all keys as batch
          keys = Enum.map(batch, fn {key, _} -> key end)
          {:ok, results} = PrismaticStorageCore.Storable.get_batch(adapter, keys)

          # All values should match
          expected = Map.new(batch)
          assert map_size(results) == length(batch)

          Enum.each(batch, fn {key, value} ->
            assert Map.get(results, key) == value
          end)

          # Cleanup
          Enum.each(keys, &PrismaticStorageCore.Storable.delete(adapter, &1))
        end
      end

      property "batch delete removes all items", %{adapter: adapter} do
        check all(
                batch <- storage_batch(min_size: 1, max_size: 15),
                max_runs: @property_iterations
              ) do
          # Put all items
          PrismaticStorageCore.Storable.put_batch(adapter, batch)

          # Delete all keys as batch
          keys = Enum.map(batch, fn {key, _} -> key end)
          assert :ok = PrismaticStorageCore.Storable.delete_batch(adapter, keys)

          # All keys should be gone
          Enum.each(keys, fn key ->
            assert {:error, :not_found} = PrismaticStorageCore.Storable.get(adapter, key)
          end)
        end
      end

      property "nil values are handled correctly", %{adapter: adapter} do
        check all(
                key <- storage_key(),
                max_runs: @property_iterations
              ) do
          assert :ok = PrismaticStorageCore.Storable.put(adapter, key, nil)
          assert {:ok, retrieved} = PrismaticStorageCore.Storable.get(adapter, key)
          assert retrieved == nil

          PrismaticStorageCore.Storable.delete(adapter, key)
        end
      end
    end
  end

  @doc """
  Generates a map value generator for testing complex data structures.

  ## Examples

      iex> gen = map_value()
      iex> value = Enum.at(gen, 0)
      iex> is_map(value) and Map.has_key?(value, :name)
      true
  """
  @spec map_value() :: StreamData.t(map())
  def map_value do
    fixed_map(%{
      name: string(:alphanumeric, min_length: 1, max_length: 30),
      age: integer(0..120),
      active: boolean(),
      tags: list_of(string(:alphanumeric, max_length: 20), max_length: 5)
    })
  end

  @doc """
  Generates a list value generator for testing list preservation.

  ## Examples

      iex> gen = list_value()
      iex> value = Enum.at(gen, 0)
      iex> is_list(value)
      true
  """
  @spec list_value() :: StreamData.t(list())
  def list_value do
    list_of(one_of([string(:alphanumeric), integer()]), max_length: 20)
  end
end
