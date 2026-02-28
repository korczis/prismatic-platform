+++
title = "Storage Testing Patterns - Code Fragments"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "agent", "elixir"]
source = ".claude/fragments"
source_file = ".claude/fragments/storage-testing-patterns.md"
provider = "any"
variables = ["customization_notes", "czech_entity_ico", "integration_target", "ip_address", "person_name", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 9510
use_cases = ["Code snippet integration", "Reusable component", "Elixir module generation", "Test pattern reference"]
related_prompts = ["cross-pollination-matrix", "testing-integration-patterns", "cognitive-modeling-patterns", "chatgpt-integration-patterns", "intelligence-fusion-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

> **Comprehensive Testing Approaches for Storage Systems**
>
> This document provides patterns for testing storage systems with contract testing, property-based
> testing, performance benchmarking, integration testing, and error simulation for resilience testing.

## Contract Testing for Behavioral Consistency

### Universal Storage Adapter Contract Test

```elixir
defmodule PrismaticStorageCore.Testing.AdapterContractTest do
  @moduledoc """
  Universal contract test suite ensuring behavioral consistency across all storage adapters.

  This test suite verifies that all adapters implement the same behavioral contracts,
  regardless of their underlying storage technology.
  """

  defmacro __using__(opts) do
    adapter_module = Keyword.fetch!(opts, :adapter_module)
    config = Keyword.get(opts, :config, [])

    quote bind_quoted: [adapter_module: adapter_module, config: config] do
      use ExUnit.Case, async: false
      import PrismaticStorageCore.Testing.AdapterContractTest

      setup do
        # Initialize adapter with test configuration
        {:ok, adapter} = unquote(adapter_module).new(unquote(config))

        # Cleanup any existing test data
        cleanup_test_data(adapter)

        on_exit(fn ->
          cleanup_test_data(adapter)
        end)

        %{adapter: adapter}
      end

      # Core storage operations contract
      describe "basic storage operations" do
        test "put and get operations work correctly", %{adapter: adapter} do
          key = "test_key_#{System.unique_integer()}"
          value = "test_value_#{:rand.uniform(1000)}"

          # Put operation should succeed
          assert :ok = adapter.put(key, value)

          # Get operation should return the same value
          assert {:ok, ^value} = adapter.get(key)
        end

        test "get non-existent key returns not_found", %{adapter: adapter} do
          non_existent_key = "non_existent_#{System.unique_integer()}"

          assert {:error, :not_found} = adapter.get(non_existent_key)
        end

        test "delete operation removes key", %{adapter: adapter} do
          key = "delete_test_#{System.unique_integer()}"
          value = "to_be_deleted"

          # Put and verify it exists
          assert :ok = adapter.put(key, value)
          assert {:ok, ^value} = adapter.get(key)

          # Delete and verify it's gone
          assert :ok = adapter.delete(key)
          assert {:error, :not_found} = adapter.get(key)
        end

        test "exists? operation works correctly", %{adapter: adapter} do
          key = "exists_test_#{System.unique_integer()}"
          value = "exists_value"

          # Should not exist initially
          refute adapter.exists?(key)

          # Should exist after put
          assert :ok = adapter.put(key, value)
          assert adapter.exists?(key)

          # Should not exist after delete
          assert :ok = adapter.delete(key)
          refute adapter.exists?(key)
        end
      end

      # Batch operations contract
      describe "batch operations" do
        test "batch put operations work correctly", %{adapter: adapter} do
          key_value_pairs = Enum.map(1..10, fn i ->
            {"batch_key_#{i}_#{System.unique_integer()}", "batch_value_#{i}"}
          end)

          # Batch put should succeed
          assert {:ok, _count} = adapter.put_batch(key_value_pairs)

          # All keys should be retrievable
          Enum.each(key_value_pairs, fn {key, expected_value} ->
            assert {:ok, ^expected_value} = adapter.get(key)
          end)
        end

        test "batch get operations work correctly", %{adapter: adapter} do
          key_value_pairs = Enum.map(1..5, fn i ->
            {"batch_get_key_#{i}_#{System.unique_integer()}", "batch_get_value_#{i}"}
          end)

          # Put all values individually
          Enum.each(key_value_pairs, fn {key, value} ->
            assert :ok = adapter.put(key, value)
          end)

          # Batch get should return all values
          keys = Enum.map(key_value_pairs, &elem(&1, 0))
          results = adapter.get_batch(keys)

          Enum.each(key_value_pairs, fn {key, expected_value} ->
            assert {:ok, ^expected_value} = Map.get(results, key)
          end)
        end
      end

      # Edge cases and error handling contract
      describe "edge cases and error handling" do
        test "handles empty keys appropriately", %{adapter: adapter} do
          case adapter.put("", "empty_key_value") do
            :ok ->
              assert {:ok, "empty_key_value"} = adapter.get("")
            {:error, _reason} ->
              # Empty keys not supported - this is also valid
              assert {:error, _} = adapter.get("")
          end
        end

        test "handles large values correctly", %{adapter: adapter} do
          key = "large_value_test_#{System.unique_integer()}"
          # Create a 1MB value
          large_value = String.duplicate("x", 1024 * 1024)

          case adapter.put(key, large_value) do
            :ok ->
              assert {:ok, ^large_value} = adapter.get(key)
            {:error, :value_too_large} ->
              # Adapter has size limits - this is valid
              :ok
            {:error, reason} ->
              flunk("Unexpected error for large value: #{inspect(reason)}")
          end
        end

        test "handles unicode and special characters", %{adapter: adapter} do
          key = "unicode_test_#{System.unique_integer()}"
          unicode_value = "🚀 Hello, 世界! Здравствуй мир! 🌍"

          assert :ok = adapter.put(key, unicode_value)
          assert {:ok, ^unicode_value} = adapter.get(key)
        end

        test "handles concurrent access correctly", %{adapter: adapter} do
          key = "concurrent_test_#{System.unique_integer()}"
          num_writers = 10

          # Multiple processes writing to the same key
          tasks = Enum.map(1..num_writers, fn i ->
            Task.async(fn ->
              adapter.put(key, "value_#{i}")
            end)
          end)

          results = Task.await_many(tasks)

          # All writes should succeed (last writer wins)
          Enum.each(results, fn result ->
            assert result == :ok
          end)

          # Should have some value (which specific value depends on timing)
          assert {:ok, _some_value} = adapter.get(key)
        end
      end

      # Performance contract
      describe "performance characteristics" do
        test "operations complete within reasonable time", %{adapter: adapter} do
          key = "perf_test_#{System.unique_integer()}"
          value = "performance_test_value"

          # Put operation should complete quickly
          {put_time, put_result} = :timer.tc(fn -> adapter.put(key, value) end)
          assert put_result == :ok
          assert put_time < 10_000  # Less than 10ms

          # Get operation should complete quickly
          {get_time, get_result} = :timer.tc(fn -> adapter.get(key) end)
          assert {:ok, ^value} = get_result
          assert get_time < 5_000   # Less than 5ms
        end

        test "batch operations are more efficient than individual operations", %{adapter: adapter} do
          num_operations = 100
          key_value_pairs = Enum.map(1..num_operations, fn i ->
            {"batch_perf_#{i}_#{System.unique_integer()}", "batch_perf_value_#{i}"}
          end)

          # Time individual operations
          {individual_time, _} = :timer.tc(fn ->
            Enum.each(key_value_pairs, fn {key, value} ->
              adapter.put(key, value)
            end)
          end)

          # Clear data for fair comparison
          Enum.each(key_value_pairs, fn {key, _} ->
            adapter.delete(key)
          end)

          # Time batch operation
          {batch_time, _} = :timer.tc(fn ->
            adapter.put_batch(key_value_pairs)
          end)

          # Batch should be more efficient (allow some margin for overhead)
          assert batch_time < individual_time * 0.8
        end
      end

      # Health check contract
      describe "health check operations" do
        test "health check returns comprehensive status", %{adapter: adapter} do
          case adapter.health_check() do
            {:ok, health_info} ->
              assert is_map(health_info)
              assert Map.has_key?(health_info, :status)
              assert health_info.status == :healthy
              assert Map.has_key?(health_info, :timestamp)

            {:error, health_error} ->
              # If health check fails, error should be descriptive
              assert is_map(health_error)
              assert Map.has_key?(health_error, :status)
              assert health_error.status == :unhealthy
          end
        end
      end

      # Helper functions
      defp cleanup_test_data(adapter) do
        # Try to clean up any test data
        # This is adapter-specific, so we'll try common patterns
        try do
          # If adapter supports scanning/listing, use that
          if function_exported?(adapter.__struct__, :scan_keys, 1) do
            adapter.scan_keys()
            |> Enum.filter(&String.contains?(&1, ["test_", "batch_", "concurrent_", "perf_"]))
            |> Enum.each(&adapter.delete/1)
          end
        rescue
          _ -> :ok  # Ignore cleanup errors
        end
      end
    end
  end
end
```

### Adapter-Specific Contract Extensions

```elixir
defmodule PrismaticStorageCore.Testing.QueryableContractTest do
  @moduledoc """
  Contract test for adapters that implement the Queryable trait.

  Verifies advanced querying capabilities work consistently.
  """

  defmacro __using__(opts) do
    adapter_module = Keyword.fetch!(opts, :adapter_module)
    config = Keyword.get(opts, :config, [])

    quote bind_quoted: [adapter_module: adapter_module, config: config] do
      use ExUnit.Case, async: false

      setup do
        {:ok, adapter} = unquote(adapter_module).new(unquote(config))

        # Setup test data
        test_data = [
          %{id: 1, name: "Alice", age: 30, department: "Engineering"},
          %{id: 2, name: "Bob", age: 25, department: "Marketing"},
          %{id: 3, name: "Charlie", age: 35, department: "Engineering"},
          %{id: 4, name: "Diana", age: 28, department: "Sales"}
        ]

        Enum.each(test_data, fn record ->
          adapter.put("user_#{record.id}", record)
        end)

        on_exit(fn ->
          Enum.each(test_data, fn record ->
            adapter.delete("user_#{record.id}")
          end)
        end)

        %{adapter: adapter, test_data: test_data}
      end

      describe "query operations" do
        test "simple equality filter works", %{adapter: adapter} do
          query = %{
            filters: [{:eq, :department, "Engineering"}],
            sorts: [],
            limit: nil,
            offset: 0,
            projections: :all
          }

          {:ok, results} = adapter.query(query)

          assert length(results) == 2
          assert Enum.all?(results, &(&1.department == "Engineering"))
        end

        test "comparison filters work", %{adapter: adapter} do
          query = %{
            filters: [{:gt, :age, 28}],
            sorts: [],
            limit: nil,
            offset: 0,
            projections: :all
          }

          {:ok, results} = adapter.query(query)

          assert length(results) == 2
          assert Enum.all?(results, &(&1.age > 28))
        end

        test "compound filters work", %{adapter: adapter} do
          query = %{
            filters: [
              {:and, [
                {:eq, :department, "Engineering"},
                {:gte, :age, 30}
              ]}
            ],
            sorts: [],
            limit: nil,
            offset: 0,
            projections: :all
          }

          {:ok, results} = adapter.query(query)

          assert length(results) == 2
          assert Enum.all?(results, fn record ->
            record.department == "Engineering" && record.age >= 30
          end)
        end

        test "sorting works correctly", %{adapter: adapter} do
          query = %{
            filters: [],
            sorts: [{:age, :asc}],
            limit: nil,
            offset: 0,
            projections: :all
          }

          {:ok, results} = adapter.query(query)

          ages = Enum.map(results, & &1.age)
          assert ages == Enum.sort(ages)
        end

        test "limit and offset work correctly", %{adapter: adapter} do
          query = %{
            filters: [],
            sorts: [{:id, :asc}],
            limit: 2,
            offset: 1,
            projections: :all
          }

          {:ok, results} = adapter.query(query)

          assert length(results) == 2
          assert List.first(results).id == 2  # Offset by 1
        end
      end

      describe "streaming query operations" do
        test "query stream produces same results as regular query", %{adapter: adapter} do
          query = %{
            filters: [{:gte, :age, 25}],
            sorts: [{:age, :asc}],
            limit: nil,
            offset: 0,
            projections: :all
          }

          {:ok, regular_results} = adapter.query(query)
          stream_results = adapter.query_stream(query) |> Enum.to_list()

          assert regular_results == stream_results
        end
      end

      describe "index operations" do
        test "can create and use indexes", %{adapter: adapter} do
          # Create index (if supported)
          case adapter.create_index([:department]) do
            :ok ->
              # Verify index exists
              {:ok, indexes} = adapter.list_indexes()
              assert Enum.any?(indexes, fn index ->
                index.fields == [:department]
              end)

              # Query using index should still work
              query = %{
                filters: [{:eq, :department, "Engineering"}],
                sorts: [],
                limit: nil,
                offset: 0,
                projections: :all
              }

              {:ok, results} = adapter.query(query)
              assert length(results) == 2

            {:error, :not_supported} ->
              # Index creation not supported - skip test
              :ok
          end
        end
      end
    end
  end
end
```

## Property-Based Testing with PropCheck

### Storage Property Tests

```elixir
defmodule PrismaticStorageCore.Testing.StorageProperties do
  @moduledoc """
  Property-based testing for storage operations using PropCheck.

  Generates random test cases to verify storage behavior under
  various conditions and edge cases.
  """

  use PropCheck
  use ExUnit.Case

  # Generators for test data
  def key_generator do
    oneof([
      # Normal string keys
      utf8(10),
      # Numeric keys (as strings)
      let(n <- integer(), do: to_string(n)),
      # Binary keys
      binary(20),
      # Atom keys
      let(s <- utf8(5), do: String.to_atom(s))
    ])
  end

  def value_generator do
    oneof([
      # Simple values
      utf8(100),
      integer(),
      boolean(),
      atom(),
      # Complex structures
      map(utf8(10), oneof([utf8(50), integer(), boolean()])),
      list(oneof([utf8(20), integer()])),
      # Large values
      binary(1024),
      # Nested structures
      %{
        id: integer(),
        data: map(utf8(5), utf8(20)),
        metadata: %{
          created_at: integer(),
          tags: list(utf8(10))
        }
      }
    ])
  end

  def operation_generator do
    frequency([
      {5, {:put, key_generator(), value_generator()}},
      {3, {:get, key_generator()}},
      {2, {:delete, key_generator()}},
      {1, {:exists, key_generator()}}
    ])
  end

  # Property: Put then Get returns the same value
  property "put and get are consistent", [:verbose] do
    forall {adapter_state, key, value} <- {adapter_gen(), key_generator(), value_generator()} do
      case adapter_state.put(key, value) do
        :ok ->
          case adapter_state.get(key) do
            {:ok, retrieved_value} -> retrieved_value == value
            {:error, _} -> false
          end
        {:error, _} ->
          # Put failed, which is acceptable for some cases
          true
      end
    end
  end

  # Property: Delete makes key non-existent
  property "delete removes keys", [:verbose] do
    forall {adapter_state, key, value} <- {adapter_gen(), key_generator(), value_generator()} do
      # First put the key
      case adapter_state.put(key, value) do
        :ok ->
          # Then delete it
          case adapter_state.delete(key) do
            :ok ->
              # Should not exist anymore
              case adapter_state.get(key) do
                {:error, :not_found} -> true
                {:ok, _} -> false
                {:error, _} -> true  # Other errors acceptable
              end
            {:error, _} ->
              # Delete failed - acceptable in some cases
              true
          end
        {:error, _} ->
          # Put failed - can't test delete
          true
      end
    end
  end

  # Property: Exists reflects actual presence
  property "exists reflects key presence", [:verbose] do
    forall {adapter_state, key, value} <- {adapter_gen(), key_generator(), value_generator()} do
      # Test before putting
      exists_before = adapter_state.exists?(key)
      get_before = adapter_state.get(key)

      exists_consistency_before = case {exists_before, get_before} do
        {true, {:ok, _}} -> true
        {false, {:error, :not_found}} -> true
        {false, {:error, _}} -> true  # Other errors acceptable
        _ -> false
      end

      # Put the key
      case adapter_state.put(key, value) do
        :ok ->
          # Test after putting
          exists_after = adapter_state.exists?(key)
          get_after = adapter_state.get(key)

          exists_consistency_after = case {exists_after, get_after} do
            {true, {:ok, _}} -> true
            {false, {:error, :not_found}} -> false  # Should exist after put
            _ -> false
          end

          exists_consistency_before && exists_consistency_after

        {:error, _} ->
          # Put failed, so only test initial consistency
          exists_consistency_before
      end
    end
  end

  # Property: Batch operations equivalent to individual operations
  property "batch operations equivalent to individual", [:verbose] do
    forall {adapter_state, key_value_pairs} <- {adapter_gen(), list({key_generator(), value_generator()})} do
      # Limit size for performance
      limited_pairs = Enum.take(key_value_pairs, 10)

      # Test batch put vs individual puts
      case adapter_state.put_batch(limited_pairs) do
        {:ok, _count} ->
          # Verify all keys can be retrieved
          Enum.all?(limited_pairs, fn {key, expected_value} ->
            case adapter_state.get(key) do
              {:ok, ^expected_value} -> true
              _ -> false
            end
          end)

        {:error, _} ->
          # Batch put failed - try individual puts for comparison
          individual_results = Enum.map(limited_pairs, fn {key, value} ->
            adapter_state.put(key, value)
          end)

          # If individual puts would have failed too, that's consistent
          Enum.any?(individual_results, &match?({:error, _}, &1))
      end
    end
  end

  # Property: Operations are idempotent where expected
  property "put operations are idempotent", [:verbose] do
    forall {adapter_state, key, value} <- {adapter_gen(), key_generator(), value_generator()} do
      result1 = adapter_state.put(key, value)
      result2 = adapter_state.put(key, value)

      case {result1, result2} do
        {:ok, :ok} ->
          # Both succeeded, should have same effect
          {:ok, retrieved} = adapter_state.get(key)
          retrieved == value

        {{:error, reason1}, {:error, reason2}} ->
          # Both failed with same reason - consistent
          reason1 == reason2

        _ ->
          # Inconsistent results - should not happen
          false
      end
    end
  end

  # Property: Sequential consistency for single key
  property "sequential consistency for single key", [:verbose] do
    forall {adapter_state, key, values} <- {adapter_gen(), key_generator(), list(value_generator())} do
      # Limit operations for performance
      limited_values = Enum.take(values, 5)

      # Apply operations sequentially
      final_result = Enum.reduce(limited_values, nil, fn value, _acc ->
        case adapter_state.put(key, value) do
          :ok -> {:ok, value}
          error -> error
        end
      end)

      case final_result do
        {:ok, expected_final_value} ->
          # Final get should return the last successful put
          case adapter_state.get(key) do
            {:ok, ^expected_final_value} -> true
            _ -> false
          end

        {:error, _} ->
          # All puts failed - acceptable
          true

        nil ->
          # No values to test
          true
      end
    end
  end

  # Generator for adapter instances
  defp adapter_gen do
    # This would need to be implemented based on your actual adapter
    # For testing, create a simple in-memory adapter
    let _ <- return(:ok) do
      %TestAdapter{data: %{}}
    end
  end

  # Simple test adapter for property testing
  defmodule TestAdapter do
    defstruct [:data]

    def put(%__MODULE__{data: data} = adapter, key, value) do
      new_data = Map.put(data, key, value)
      new_adapter = %{adapter | data: new_data}
      Agent.update(:test_adapter_state, fn _ -> new_adapter end)
      :ok
    end

    def get(%__MODULE__{data: data}, key) do
      case Map.get(data, key) do
        nil -> {:error, :not_found}
        value -> {:ok, value}
      end
    end

    def delete(%__MODULE__{data: data} = adapter, key) do
      new_data = Map.delete(data, key)
      new_adapter = %{adapter | data: new_data}
      Agent.update(:test_adapter_state, fn _ -> new_adapter end)
      :ok
    end

    def exists?(%__MODULE__{data: data}, key) do
      Map.has_key?(data, key)
    end

    def put_batch(%__MODULE__{} = adapter, key_value_pairs) do
      results = Enum.map(key_value_pairs, fn {key, value} ->
        put(adapter, key, value)
      end)

      if Enum.all?(results, &(&1 == :ok)) do
        {:ok, length(key_value_pairs)}
      else
        {:error, :batch_put_failed}
      end
    end
  end
end
```

## Integration Testing Across Adapters

### Cross-Adapter Migration Testing

```elixir
defmodule PrismaticStorageCore.Testing.MigrationTests do
  @moduledoc """
  Integration tests for migrating data between different storage adapters.

  Verifies that data can be moved seamlessly between storage backends
  while maintaining consistency and integrity.
  """

  use ExUnit.Case, async: false

  @adapters [
    {PrismaticStorageETS.Adapter, []},
    {PrismaticStorageEcto.Adapter, [repo: TestRepo]},
    # Add other adapters as they become available
  ]

  describe "cross-adapter migration" do
    test "data migrates correctly between all adapter pairs" do
      # Test migration between every pair of adapters
      for {source_adapter_mod, source_config} <- @adapters,
          {dest_adapter_mod, dest_config} <- @adapters,
          source_adapter_mod != dest_adapter_mod do

        test_migration_between_adapters(
          {source_adapter_mod, source_config},
          {dest_adapter_mod, dest_config}
        )
      end
    end

    test "large dataset migration maintains integrity" do
      # Test with larger datasets
      {source_adapter_mod, source_config} = List.first(@adapters)
      {dest_adapter_mod, dest_config} = List.last(@adapters)

      {:ok, source_adapter} = source_adapter_mod.new(source_config)
      {:ok, dest_adapter} = dest_adapter_mod.new(dest_config)

      # Generate large test dataset
      large_dataset = generate_large_test_dataset(10_000)

      # Store in source adapter
      Enum.each(large_dataset, fn {key, value} ->
        assert :ok = source_adapter.put(key, value)
      end)

      # Migrate to destination
      migration_result = PrismaticStorageCore.Migration.migrate_all(
        source_adapter,
        dest_adapter,
        batch_size: 100
      )

      assert {:ok, migrated_count} = migration_result
      assert migrated_count == length(large_dataset)

      # Verify all data in destination
      Enum.each(large_dataset, fn {key, expected_value} ->
        assert {:ok, ^expected_value} = dest_adapter.get(key)
      end)

      # Cleanup
      cleanup_adapters([source_adapter, dest_adapter])
    end

    test "migration handles conflicts gracefully" do
      {source_adapter_mod, source_config} = List.first(@adapters)
      {dest_adapter_mod, dest_config} = List.last(@adapters)

      {:ok, source_adapter} = source_adapter_mod.new(source_config)
      {:ok, dest_adapter} = dest_adapter_mod.new(dest_config)

      # Create conflicting data
      conflict_key = "conflict_key_#{System.unique_integer()}"
      source_value = "source_value"
      dest_value = "dest_value"

      assert :ok = source_adapter.put(conflict_key, source_value)
      assert :ok = dest_adapter.put(conflict_key, dest_value)

      # Migration with conflict resolution
      migration_result = PrismaticStorageCore.Migration.migrate_all(
        source_adapter,
        dest_adapter,
        conflict_resolution: :source_wins
      )

      assert {:ok, _count} = migration_result

      # Verify conflict resolution
      assert {:ok, ^source_value} = dest_adapter.get(conflict_key)

      cleanup_adapters([source_adapter, dest_adapter])
    end
  end

  describe "streaming migration" do
    test "streaming migration handles backpressure correctly" do
      {source_adapter_mod, source_config} = List.first(@adapters)
      {dest_adapter_mod, dest_config} = List.last(@adapters)

      {:ok, source_adapter} = source_adapter_mod.new(source_config)
      {:ok, dest_adapter} = dest_adapter_mod.new(dest_config)

      # Create dataset
      dataset = generate_test_dataset(1000)

      Enum.each(dataset, fn {key, value} ->
        assert :ok = source_adapter.put(key, value)
      end)

      # Migrate with controlled backpressure
      migration_stream = PrismaticStorageCore.Migration.stream_migrate(
        source_adapter,
        dest_adapter,
        stages: 2,
        buffer_size: 10
      )

      # Consume stream and track progress
      progress = migration_stream
      |> Stream.with_index()
      |> Stream.each(fn {_result, index} ->
        if rem(index, 100) == 0 do
          IO.puts("Migrated #{index} items")
        end
      end)
      |> Enum.count()

      assert progress == length(dataset)

      # Verify all data migrated
      Enum.each(dataset, fn {key, expected_value} ->
        assert {:ok, ^expected_value} = dest_adapter.get(key)
      end)

      cleanup_adapters([source_adapter, dest_adapter])
    end
  end

  defp test_migration_between_adapters({source_mod, source_config}, {dest_mod, dest_config}) do
    {:ok, source_adapter} = source_mod.new(source_config)
    {:ok, dest_adapter} = dest_mod.new(dest_config)

    # Generate test data
    test_data = generate_test_dataset(100)

    # Store data in source
    Enum.each(test_data, fn {key, value} ->
      assert :ok = source_adapter.put(key, value)
    end)

    # Migrate to destination
    migration_result = PrismaticStorageCore.Migration.migrate_all(
      source_adapter,
      dest_adapter
    )

    assert {:ok, migrated_count} = migration_result
    assert migrated_count == length(test_data)

    # Verify data integrity
    Enum.each(test_data, fn {key, expected_value} ->
      assert {:ok, ^expected_value} = dest_adapter.get(key)
    end)

    cleanup_adapters([source_adapter, dest_adapter])
  end

  defp generate_test_dataset(size) do
    Enum.map(1..size, fn i ->
      key = "test_key_#{i}_#{System.unique_integer()}"
      value = %{
        id: i,
        data: "test_data_#{i}",
        timestamp: System.system_time(),
        metadata: %{
          type: "test",
          size: :rand.uniform(1000)
        }
      }
      {key, value}
    end)
  end

  defp generate_large_test_dataset(size) do
    Enum.map(1..size, fn i ->
      key = "large_test_key_#{i}"
      # Create larger value
      large_data = String.duplicate("data_#{i}_", 100)
      value = %{
        id: i,
        large_field: large_data,
        timestamp: System.system_time()
      }
      {key, value}
    end)
  end

  defp cleanup_adapters(adapters) do
    Enum.each(adapters, fn adapter ->
      try do
        # Try different cleanup methods
        if function_exported?(adapter.__struct__, :clear_all, 1) do
          adapter.clear_all()
        end
      rescue
        _ -> :ok
      end
    end)
  end
end
```

## Error Simulation and Resilience Testing

### Chaos Engineering for Storage Systems

```elixir
defmodule PrismaticStorageCore.Testing.ChaosTests do
  @moduledoc """
  Chaos engineering tests for storage system resilience.

  Simulates various failure conditions to verify system behavior
  under adverse conditions.
  """

  use ExUnit.Case, async: false

  describe "network failure simulation" do
    test "adapter handles network timeouts gracefully" do
      adapter = create_fault_injecting_adapter(:network_timeout)

      # Should handle timeout errors gracefully
      result = adapter.put("test_key", "test_value")

      case result do
        {:error, :timeout} -> :ok
        {:error, :network_error} -> :ok
        {:error, _other} -> :ok
        :ok -> flunk("Expected network error")
      end
    end

    test "adapter retries on transient network errors" do
      adapter = create_fault_injecting_adapter(:transient_network_error)

      # Should eventually succeed after retries
      result = retry_with_timeout(fn ->
        adapter.put("retry_test", "retry_value")
      end, 5000)

      assert result == :ok
    end
  end

  describe "memory pressure simulation" do
    test "adapter handles memory pressure gracefully" do
      adapter = create_memory_constrained_adapter()

      # Fill up memory
      large_values = Enum.map(1..100, fn i ->
        {"large_key_#{i}", String.duplicate("x", 10_000)}
      end)

      # Should either succeed or fail gracefully
      results = Enum.map(large_values, fn {key, value} ->
        adapter.put(key, value)
      end)

      # At least some operations should succeed
      success_count = Enum.count(results, &(&1 == :ok))
      assert success_count > 0

      # No unexpected crashes
      assert Process.alive?(self())
    end
  end

  describe "concurrent access chaos" do
    test "adapter handles concurrent access correctly under stress" do
      adapter = create_test_adapter()

      # High concurrency stress test
      num_processes = 100
      operations_per_process = 100

      tasks = Enum.map(1..num_processes, fn process_id ->
        Task.async(fn ->
          Enum.map(1..operations_per_process, fn op_id ->
            key = "chaos_key_#{process_id}_#{op_id}"
            value = "chaos_value_#{process_id}_#{op_id}"

            operation = :rand.uniform(3)
            case operation do
              1 -> adapter.put(key, value)
              2 -> adapter.get(key)
              3 -> adapter.delete(key)
            end
          end)
        end)
      end)

      results = Task.await_many(tasks, 30_000)

      # Should complete without crashing
      assert length(results) == num_processes

      # Adapter should still be responsive
      assert :ok = adapter.put("post_chaos_test", "still_working")
      assert {:ok, "still_working"} = adapter.get("post_chaos_test")
    end
  end

  describe "data corruption simulation" do
    test "adapter detects and handles corrupted data" do
      adapter = create_corruption_detecting_adapter()

      # Store valid data
      assert :ok = adapter.put("valid_key", "valid_data")

      # Simulate corruption
      simulate_data_corruption(adapter, "valid_key")

      # Should detect corruption
      result = adapter.get("valid_key")

      case result do
        {:error, :data_corrupted} -> :ok
        {:error, :checksum_mismatch} -> :ok
        {:error, _other} -> :ok
        {:ok, _} -> flunk("Should have detected corruption")
      end
    end
  end

  describe "partial failure scenarios" do
    test "adapter handles partial batch failures" do
      adapter = create_selective_failure_adapter()

      # Mix of keys that will succeed and fail
      batch_data = [
        {"success_key_1", "success_value_1"},
        {"fail_key_1", "fail_value_1"},      # This will fail
        {"success_key_2", "success_value_2"},
        {"fail_key_2", "fail_value_2"},      # This will fail
        {"success_key_3", "success_value_3"}
      ]

      result = adapter.put_batch(batch_data)

      case result do
        {:partial_success, succeeded, failed} ->
          assert length(succeeded) == 3
          assert length(failed) == 2

        {:error, :partial_failure} ->
          # Some adapters may report partial failures differently
          :ok

        other ->
          flunk("Unexpected result: #{inspect(other)}")
      end
    end
  end

  describe "recovery testing" do
    test "adapter recovers correctly after failures" do
      adapter = create_recoverable_adapter()

      # Normal operation
      assert :ok = adapter.put("pre_failure", "pre_failure_value")

      # Simulate failure
      simulate_adapter_failure(adapter)

      # Should be unable to operate during failure
      assert {:error, _} = adapter.put("during_failure", "during_failure_value")

      # Simulate recovery
      simulate_adapter_recovery(adapter)

      # Should work normally after recovery
      assert :ok = adapter.put("post_recovery", "post_recovery_value")
      assert {:ok, "post_recovery_value"} = adapter.get("post_recovery")

      # Previous data should still be accessible
      assert {:ok, "pre_failure_value"} = adapter.get("pre_failure")
    end
  end

  # Helper functions for creating test adapters with specific failure modes

  defp create_fault_injecting_adapter(fault_type) do
    %FaultInjectingAdapter{
      underlying_adapter: create_test_adapter(),
      fault_type: fault_type,
      fault_rate: 0.3  # 30% failure rate
    }
  end

  defp create_memory_constrained_adapter do
    %MemoryConstrainedAdapter{
      underlying_adapter: create_test_adapter(),
      max_memory_mb: 10  # Very low limit
    }
  end

  defp create_corruption_detecting_adapter do
    %CorruptionDetectingAdapter{
      underlying_adapter: create_test_adapter(),
      enable_checksums: true
    }
  end

  defp create_selective_failure_adapter do
    %SelectiveFailureAdapter{
      underlying_adapter: create_test_adapter(),
      failure_patterns: ["fail_key_"]
    }
  end

  defp create_recoverable_adapter do
    %RecoverableAdapter{
      underlying_adapter: create_test_adapter(),
      state: :healthy
    }
  end

  defp create_test_adapter do
    # Simple in-memory adapter for testing
    %TestAdapter{data: %{}}
  end

  defp retry_with_timeout(fun, timeout_ms) do
    start_time = System.monotonic_time(:millisecond)

    retry_fun = fn retry_fun ->
      case fun.() do
        :ok -> :ok
        {:error, _} ->
          if System.monotonic_time(:millisecond) - start_time > timeout_ms do
            {:error, :timeout}
          else
            :timer.sleep(100)
            retry_fun.(retry_fun)
          end
      end
    end

    retry_fun.(retry_fun)
  end

  defp simulate_data_corruption(_adapter, _key) do
    # Implementation would depend on adapter
    # For testing, we could modify the underlying storage
    :ok
  end

  defp simulate_adapter_failure(adapter) do
    # Implementation would set adapter to failed state
    Agent.update(adapter.state_agent, fn _ -> :failed end)
  end

  defp simulate_adapter_recovery(adapter) do
    # Implementation would restore adapter to working state
    Agent.update(adapter.state_agent, fn _ -> :healthy end)
  end

  # Mock adapter implementations for testing

  defmodule FaultInjectingAdapter do
    defstruct [:underlying_adapter, :fault_type, :fault_rate]

    def put(%__MODULE__{} = adapter, key, value) do
      if should_inject_fault?(adapter) do
        {:error, adapter.fault_type}
      else
        adapter.underlying_adapter.put(key, value)
      end
    end

    def get(%__MODULE__{} = adapter, key) do
      if should_inject_fault?(adapter) do
        {:error, adapter.fault_type}
      else
        adapter.underlying_adapter.get(key)
      end
    end

    defp should_inject_fault?(adapter) do
      :rand.uniform() < adapter.fault_rate
    end
  end

  defmodule TestAdapter do
    defstruct [:data]

    def put(%__MODULE__{} = adapter, key, value) do
      new_data = Map.put(adapter.data, key, value)
      %{adapter | data: new_data}
      :ok
    end

    def get(%__MODULE__{data: data}, key) do
      case Map.get(data, key) do
        nil -> {:error, :not_found}
        value -> {:ok, value}
      end
    end

    def delete(%__MODULE__{} = adapter, key) do
      new_data = Map.delete(adapter.data, key)
      %{adapter | data: new_data}
      :ok
    end

    def put_batch(%__MODULE__{} = adapter, key_value_pairs) do
      Enum.each(key_value_pairs, fn {key, value} ->
        put(adapter, key, value)
      end)
      {:ok, length(key_value_pairs)}
    end
  end
end
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
