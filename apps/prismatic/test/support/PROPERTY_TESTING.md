# Property-Based Testing Guide for Prismatic Storage

This guide explains how to use the property-based testing infrastructure for storage adapters in the Prismatic Platform.

## Table of Contents

- [Overview](#overview)
- [Quick Start](#quick-start)
- [Property Generators](#property-generators)
- [Adapter Invariant Tests](#adapter-invariant-tests)
- [Writing Custom Property Tests](#writing-custom-property-tests)
- [Best Practices](#best-practices)
- [Examples](#examples)

## Overview

Property-based testing uses randomly generated data to verify that certain properties (invariants) hold true across all possible inputs. This provides more comprehensive test coverage than traditional example-based tests.

### Benefits

- **Comprehensive Coverage**: Tests thousands of random inputs automatically
- **Edge Case Discovery**: Finds corner cases developers might miss
- **Specification Validation**: Verifies behavior holds for all inputs
- **Regression Prevention**: Random data catches issues that specific examples miss

### Components

1. **Property Generators** (`property_generators.ex`) - Generate random test data
2. **Adapter Property Tests** (`adapter_property_test.ex`) - Define storage invariants
3. **Adapter-Specific Tests** - Additional tests for specific adapters

## Quick Start

### 1. Add Property Tests to Your Adapter

```elixir
defmodule MyAdapter.PropertyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties
  use PrismaticTest.AdapterPropertyTest,
    adapter_module: MyAdapter,
    adapter_config: [...],
    iterations: 100

  # Standard invariant tests are automatically included
  # Add custom property tests here
end
```

### 2. Run Property Tests

```bash
# Run all property tests
mix test test/property

# Run specific adapter property tests
mix test apps/my_adapter/test/property/

# Run with more iterations for thorough testing
MIX_ENV=test mix test --only property --seed 0
```

## Property Generators

The `PrismaticTest.PropertyGenerators` module provides generators for creating random test data.

### Available Generators

#### Storage Keys

```elixir
# Generate various key patterns
storage_key()  # Random keys: alphanumeric, namespaced, UUIDs, numeric, complex

# Examples generated:
# "user:123"
# "uuid-550e8400-e29b-41d4-a716-446655440000"
# "id_42"
# "products:electronics:laptops"
```

#### Storage Values

```elixir
# Generate various value types
storage_value()  # Strings, maps, integers, floats, lists, booleans, nil

# Examples generated:
# "test string"
# %{name: "Alice", age: 30, active: true}
# [1, 2, "three", 4]
# 42.5
# nil
```

#### Batches

```elixir
# Generate batches of key-value pairs
storage_batch(min_size: 10, max_size: 100)

# Example generated:
# [
#   {"user:1", %{name: "Alice"}},
#   {"user:2", %{name: "Bob"}},
#   ...
# ]
```

#### Query Specifications

```elixir
# Generate query patterns
query_spec()  # Simple filters, range queries, complex conditions

# Examples generated:
# {:filter, [{"age", 25}]}
# {:range, {"created_at", 1000, 2000}}
# {:complex, [{:filter, [...]}, {:range, {...}}]}
```

#### Search Queries

```elixir
# Generate search query strings
search_query()  # Single words, phrases, boolean queries, wildcards

# Examples generated:
# "blue widget"
# "\"exact phrase\""
# "product AND available"
# "wid*"
```

#### Graph Data

```elixir
# Generate graph nodes
graph_node()

# Example generated:
# %{
#   label: "Person",
#   properties: %{name: "Alice", created_at: 1234567}
# }

# Generate relationships
graph_relationship()

# Example generated:
# %{
#   type: "KNOWS",
#   properties: %{since: 2020, strength: 0.8}
# }
```

#### Edge Cases

```elixir
# Generate edge case values
edge_case_value()

# Examples generated:
# "" (empty string)
# String.duplicate("a", 10000) (very long)
# "ąśźéñ中文🚀" (unicode)
# nil
# 0
# "' OR '1'='1" (SQL injection-like)
# "<script>alert('xss')</script>" (XSS-like)
```

### Using Generators

```elixir
property "my custom property" do
  check all key <- storage_key(),
            value <- storage_value(),
            batch <- storage_batch(min_size: 5, max_size: 20),
            max_runs: 100 do

    # Your test logic here
    assert my_property_holds(key, value, batch)
  end
end
```

## Adapter Invariant Tests

The `PrismaticTest.AdapterPropertyTest` module defines standard invariants that all storage adapters must satisfy.

### Included Invariants

#### 1. Put/Get Consistency

**Property**: Data written can be read back unchanged

```elixir
property "put and get are consistent" do
  check all key <- storage_key(),
            value <- storage_value() do

    :ok = Storable.put(adapter, key, value)
    {:ok, retrieved} = Storable.get(adapter, key)
    assert retrieved == value
  end
end
```

#### 2. Delete Idempotency

**Property**: Deleting non-existent keys doesn't error

```elixir
property "delete is idempotent" do
  check all key <- storage_key() do
    assert :ok = Storable.delete(adapter, key)
    assert :ok = Storable.delete(adapter, key)  # Second delete also succeeds
  end
end
```

#### 3. Batch Consistency

**Property**: Batch operations equivalent to individual operations

```elixir
property "batch put and individual puts are equivalent" do
  check all batch <- storage_batch(min_size: 1, max_size: 20) do
    # Put individually
    Enum.each(batch, fn {key, value} ->
      Storable.put(adapter, "individual_#{key}", value)
    end)

    # Put as batch
    batch_items = Enum.map(batch, fn {key, value} -> {"batch_#{key}", value} end)
    Storable.put_batch(adapter, batch_items)

    # Both methods produce same results
    Enum.each(batch, fn {key, value} ->
      {:ok, individual_value} = Storable.get(adapter, "individual_#{key}")
      {:ok, batch_value} = Storable.get(adapter, "batch_#{key}")
      assert individual_value == batch_value
    end)
  end
end
```

#### 4. Value Preservation

**Property**: Complex values preserved correctly

```elixir
property "complex values are preserved correctly" do
  check all key <- storage_key(),
            value <- map_value() do

    :ok = Storable.put(adapter, key, value)
    {:ok, retrieved} = Storable.get(adapter, key)

    assert is_map(retrieved)
    assert Map.keys(retrieved) == Map.keys(value)

    Enum.each(value, fn {k, v} ->
      assert Map.get(retrieved, k) == v
    end)
  end
end
```

#### 5. Overwrite Behavior

**Property**: Overwriting values works correctly

```elixir
property "overwriting values works correctly" do
  check all key <- storage_key(),
            value1 <- storage_value(),
            value2 <- storage_value() do

    :ok = Storable.put(adapter, key, value1)
    {:ok, ^value1} = Storable.get(adapter, key)

    :ok = Storable.put(adapter, key, value2)
    {:ok, ^value2} = Storable.get(adapter, key)

    # First value completely replaced
    {:ok, retrieved} = Storable.get(adapter, key)
    assert retrieved == value2
  end
end
```

#### 6. Not Found Behavior

**Property**: Get on non-existent key returns error

```elixir
property "get on non-existent key returns error" do
  check all key <- storage_key() do
    Storable.delete(adapter, key)  # Ensure doesn't exist
    assert {:error, :not_found} = Storable.get(adapter, key)
  end
end
```

#### 7. List Preservation

**Property**: Lists preserved with correct order

```elixir
property "lists are preserved with correct order" do
  check all key <- storage_key(),
            list <- list_value() do

    :ok = Storable.put(adapter, key, list)
    {:ok, retrieved} = Storable.get(adapter, key)

    assert is_list(retrieved)
    assert length(retrieved) == length(list)
    assert retrieved == list
  end
end
```

#### 8. Batch Get

**Property**: Batch get returns correct values

```elixir
property "batch get returns correct values" do
  check all batch <- storage_batch(min_size: 1, max_size: 15) do
    Storable.put_batch(adapter, batch)

    keys = Enum.map(batch, fn {key, _} -> key end)
    {:ok, results} = Storable.get_batch(adapter, keys)

    expected = Map.new(batch)
    assert map_size(results) == length(batch)

    Enum.each(batch, fn {key, value} ->
      assert Map.get(results, key) == value
    end)
  end
end
```

#### 9. Batch Delete

**Property**: Batch delete removes all items

```elixir
property "batch delete removes all items" do
  check all batch <- storage_batch(min_size: 1, max_size: 15) do
    Storable.put_batch(adapter, batch)

    keys = Enum.map(batch, fn {key, _} -> key end)
    :ok = Storable.delete_batch(adapter, keys)

    Enum.each(keys, fn key ->
      assert {:error, :not_found} = Storable.get(adapter, key)
    end)
  end
end
```

#### 10. Nil Handling

**Property**: Nil values handled correctly

```elixir
property "nil values are handled correctly" do
  check all key <- storage_key() do
    :ok = Storable.put(adapter, key, nil)
    {:ok, retrieved} = Storable.get(adapter, key)
    assert retrieved == nil
  end
end
```

## Writing Custom Property Tests

### Adapter-Specific Properties

Add custom properties specific to your adapter:

```elixir
defmodule MyAdapter.PropertyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties
  use PrismaticTest.AdapterPropertyTest,
    adapter_module: MyAdapter,
    adapter_config: [...]

  # Standard tests included automatically

  # Add custom adapter-specific property
  property "concurrent operations maintain consistency", %{adapter: adapter} do
    check all batch <- storage_batch(min_size: 10, max_size: 50),
              max_runs: 50 do

      tasks = Enum.map(batch, fn {key, value} ->
        Task.async(fn ->
          Storable.put(adapter, key, value)
        end)
      end)

      Enum.each(tasks, &Task.await/1)

      # Verify all values retrievable
      Enum.each(batch, fn {key, value} ->
        assert {:ok, ^value} = Storable.get(adapter, key)
      end)
    end
  end
end
```

### Testing Specific Behaviors

```elixir
# Test unicode support
property "unicode keys are handled correctly", %{adapter: adapter} do
  check all value <- storage_value(),
            max_runs: 50 do

    unicode_keys = ["ąśźéñ", "中文", "🚀🎉", "Ελληνικά"]

    Enum.each(unicode_keys, fn key ->
      assert :ok = Storable.put(adapter, key, value)
      assert {:ok, ^value} = Storable.get(adapter, key)
    end)
  end
end

# Test large values
property "large values are handled correctly", %{adapter: adapter} do
  check all key <- storage_key(),
            max_runs: 20 do

    sizes = [1_000, 10_000, 100_000]

    Enum.each(sizes, fn size ->
      value = String.duplicate("x", size)
      assert :ok = Storable.put(adapter, key, value)
      assert {:ok, ^value} = Storable.get(adapter, key)
      assert byte_size(value) == size
    end)
  end
end
```

## Best Practices

### 1. Use Appropriate Iteration Counts

```elixir
# Quick tests during development
use PrismaticTest.AdapterPropertyTest,
  adapter_module: MyAdapter,
  iterations: 50

# Thorough testing in CI
use PrismaticTest.AdapterPropertyTest,
  adapter_module: MyAdapter,
  iterations: 1000
```

### 2. Clean Up After Tests

```elixir
setup do
  adapter = MyAdapter.new(config)

  on_exit(fn ->
    if function_exported?(MyAdapter, :clear, 1) do
      MyAdapter.clear(adapter)
    end
  end)

  {:ok, adapter: adapter}
end
```

### 3. Use Descriptive Property Names

```elixir
# Good
property "concurrent reads return consistent values"

# Bad
property "test concurrency"
```

### 4. Test Realistic Scenarios

```elixir
# Test with realistic batch sizes
check all batch <- storage_batch(min_size: 10, max_size: 100)

# Not too small or unrealistically large
```

### 5. Balance Thoroughness and Speed

```elixir
# Standard tests: 100 iterations
property "standard behavior" do
  check all data <- my_generator(), max_runs: 100 do
    # ...
  end
end

# Expensive tests: fewer iterations
property "expensive operation" do
  check all large_data <- large_data_generator(), max_runs: 20 do
    # ...
  end
end
```

### 6. Document Complex Properties

```elixir
@doc """
This property verifies that under high concurrency, the adapter maintains
consistency by ensuring all written values are retrievable, even when:
- Multiple processes write simultaneously
- Values are overwritten during concurrent access
- Batch operations interleave with single operations
"""
property "maintains consistency under high concurrency" do
  # ...
end
```

### 7. Use Seeds for Reproducibility

```bash
# Run with specific seed for reproducibility
mix test --seed 12345

# Find failing seed and rerun
mix test test/property --seed 67890
```

### 8. Combine with Traditional Tests

```elixir
# Use traditional tests for specific scenarios
test "handles authentication errors", %{adapter: adapter} do
  assert {:error, :unauthorized} = Storable.put(adapter, "key", "value")
end

# Use property tests for general behavior
property "all valid operations succeed", %{adapter: adapter} do
  check all key <- storage_key(),
            value <- storage_value() do
    assert :ok = Storable.put(adapter, key, value)
  end
end
```

## Examples

### Example 1: ETS Adapter Property Tests

See `apps/prismatic_storage_ets/test/property/ets_adapter_property_test.exs` for complete example including:

- Standard invariant tests (automatically included)
- Concurrent operation tests
- Unicode key handling
- Large value handling
- Edge case testing

### Example 2: Custom Search Adapter Properties

```elixir
defmodule MySearchAdapter.PropertyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties
  use PrismaticTest.AdapterPropertyTest,
    adapter_module: MySearchAdapter,
    adapter_config: [index: "test"]

  property "search results are always subsets of indexed documents", %{adapter: adapter} do
    check all batch <- storage_batch(min_size: 10, max_size: 50),
              query <- search_query(),
              max_runs: 50 do

      # Index documents
      Storable.put_batch(adapter, batch)

      # Search
      {:ok, results} = Searchable.search(adapter, query)

      # All results must be from indexed documents
      indexed_ids = MapSet.new(batch, fn {key, _} -> key end)
      result_ids = MapSet.new(results, fn doc -> doc.id end)

      assert MapSet.subset?(result_ids, indexed_ids)
    end
  end
end
```

### Example 3: Testing Transaction Properties

```elixir
property "transactions are atomic", %{adapter: adapter} do
  check all batch <- storage_batch(min_size: 5, max_size: 10),
            max_runs: 30 do

    # Attempt transaction
    result = Transactional.transaction(adapter, fn ->
      Enum.each(batch, fn {key, value} ->
        Storable.put(adapter, key, value)
      end)

      # Randomly fail some transactions
      if :rand.uniform() < 0.3 do
        {:error, :simulated_failure}
      else
        :ok
      end
    end)

    case result do
      :ok ->
        # Transaction succeeded - all values should be present
        Enum.each(batch, fn {key, value} ->
          assert {:ok, ^value} = Storable.get(adapter, key)
        end)

      {:error, _} ->
        # Transaction failed - no values should be present
        Enum.each(batch, fn {key, _} ->
          assert {:error, :not_found} = Storable.get(adapter, key)
        end)
    end
  end
end
```

## Troubleshooting

### Tests Are Too Slow

- Reduce `max_runs` for expensive properties
- Use `async: true` in test module
- Profile to find slow generators

### Tests Are Flaky

- Check for race conditions
- Ensure proper cleanup between tests
- Use seeds to reproduce flaky tests
- Add explicit synchronization where needed

### Generator Creates Invalid Data

- Add constraints to generators
- Use `such_that` to filter invalid data
- Create custom generators with proper validation

### Property Violations Are Hard to Understand

- Add detailed assertion messages
- Log intermediate values
- Use `IO.inspect` during property checks
- Simplify property to isolate issue

## Further Reading

- [StreamData Documentation](https://hexdocs.pm/stream_data)
- [Property-Based Testing with PropEr, Erlang, and Elixir](https://pragprog.com/titles/fhproper/property-based-testing-with-proper-erlang-and-elixir/)
- [QuickCheck: A Lightweight Tool for Random Testing](https://www.cs.tufts.edu/~nr/cs257/archive/john-hughes/quick.pdf)

---

_Last updated: 2025-10-01_
_For questions or improvements, see the main project documentation._

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
