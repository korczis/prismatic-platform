# Prismatic Storage Trait Tests

Comprehensive property-based testing infrastructure for storage trait validation.

## Overview

This directory contains property-based tests that validate fundamental storage trait behaviors using **StreamData** generators. These tests ensure that all storage adapters implementing Prismatic Storage traits maintain critical invariants across all possible inputs.

## Test Philosophy

### Property-Based Testing

Unlike traditional example-based tests, property tests define **invariants** that should hold true for all inputs:

```elixir
# Example-based: Tests specific cases
test "put and get work" do
  adapter.put("key", "value")
  assert {:ok, "value"} = adapter.get("key")
end

# Property-based: Tests ALL cases
property "put and get are consistent" do
  check all key <- storage_key(),
            value <- storage_value() do
    adapter.put(key, value)
    assert {:ok, ^value} = adapter.get(key)
  end
end
```

**Benefits**:
- **Comprehensive edge case coverage** - Generators create unexpected inputs
- **Regression prevention** - Once found, edge cases remain tested
- **Specification as tests** - Properties document expected behavior
- **Generative testing** - Finds bugs humans wouldn't think to test

## Test Structure

### Storable Trait Properties

**File**: `storable_property_test.exs` (27 properties)

#### Core Properties (5)
1. **Put/get consistency** - Roundtrip preserves all data types
2. **Delete idempotency** - Multiple deletes always succeed
3. **Non-existent keys** - Get returns `:not_found`
4. **Overwrite semantics** - Put replaces previous values
5. **Delete removes keys** - After delete, get returns error

#### Edge Case Properties (11)
6. **Empty string keys** - "" is valid key
7. **Unicode keys** - Chinese, emojis, Hebrew, etc.
8. **Very long keys** - 100, 1000, 10,000 character keys
9. **Special character keys** - Colons, slashes, spaces, tabs, newlines
10. **Nil values** - nil is valid value
11. **Boolean values** - true/false preserved
12. **Large values** - 1KB, 10KB, 100KB, 1MB values
13. **Deeply nested maps** - 5+ levels of nesting
14. **Lists preserve order** - List ordering maintained
15. **Tuples preserve arity** - 1-5 element tuples
16. **Binary data** - Raw bytes preserved exactly

#### Batch Operation Properties (4)
17. **Batch vs individual puts** - Equivalent results
18. **Batch get correctness** - All values retrieved
19. **Batch delete completeness** - All items removed
20. **Empty batch operations** - Empty batches succeed

#### Concurrent Operation Properties (4)
21. **Concurrent puts** - Multiple writers maintain consistency
22. **Concurrent reads** - Multiple readers see consistent data
23. **Same-key concurrent puts** - Eventually consistent
24. **Mixed operations** - Puts, gets, deletes interleaved

#### Stress Test Properties (3)
25. **Many unique keys** - 100-500 keys handled correctly
26. **Rapid put/delete cycles** - Frequent updates work
27. **Random operation sequences** - Adapter survives chaos

## Running Tests

### Run All Trait Tests

```bash
# From project root
mix test apps/prismatic_storage_core/test/traits/

# Specific trait
mix test apps/prismatic_storage_core/test/traits/storable_property_test.exs
```

### Run with Custom Iterations

```bash
# Default: 100 iterations per property
mix test apps/prismatic_storage_core/test/traits/

# CI/CD: 1000 iterations for thorough testing
mix test apps/prismatic_storage_core/test/traits/ --seed 0 --max-cases 1
```

### Debugging Failing Properties

```elixir
# Add :verbose tag to see generated values
property "...", [:verbose] do
  check all key <- storage_key() do
    # StreamData will print generated values
  end
end

# Use specific seed to reproduce failures
mix test --seed 942205
```

## Test Coverage Matrix

| Trait | Contract Tests | Property Tests | Concurrent Tests | Status |
|-------|---------------|----------------|------------------|--------|
| **Storable** | ✅ | ✅ (27 props) | ✅ | Complete |
| **Identifiable** | ✅ | ⚠️ Planned | ⚠️ Planned | Partial |
| **Queryable** | ✅ | ⚠️ Planned | ⚠️ Planned | Partial |
| **Streamable** | ✅ | ⚠️ Planned | ⚠️ Planned | Partial |
| **Transactional** | ✅ | ⚠️ Planned | ⚠️ Planned | Partial |
| **Observable** | ✅ | ⚠️ Planned | ⚠️ Planned | Partial |
| **CanonicalStorable** | ✅ | ⚠️ Planned | ⚠️ Planned | Partial |

## Adapter Test Matrix

| Adapter | Contract Tests | Property Tests | Performance Tests | Status |
|---------|---------------|----------------|-------------------|--------|
| **ETS** | ✅ | ✅ | ⚠️ Partial | Good |
| **Ecto** | ✅ | ❌ Missing | ❌ Missing | Needs Work |
| **Meilisearch** | ✅ | ❌ Missing | ❌ Missing | Needs Work |
| **Redis** | ✅ | ❌ Missing | ❌ Missing | Needs Work |
| **KuzuDB** | ✅ | ❌ Missing | ❌ Missing | Needs Work |
| **OsintReports** | ✅ | ❌ Missing | ❌ Missing | Needs Work |

## Writing New Property Tests

### 1. Define Trait Properties

```elixir
defmodule PrismaticStorageCore.Traits.QueryablePropertyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  import PrismaticTest.PropertyGenerators

  property "query returns all matching items" do
    check all items <- storage_batch(),
              filter_fn <- query_filter() do
      # Test implementation
    end
  end
end
```

### 2. Use Existing Generators

Available generators in `PrismaticTest.PropertyGenerators`:
- `storage_key()` - Valid storage keys
- `storage_value()` - Any storage value
- `storage_batch()` - Key-value pairs
- `string_value()` - String values
- `map_value()` - Map values
- `list_value()` - List values

### 3. Test Against Reference Implementation

Use ETS adapter as reference for new properties:

```elixir
setup do
  adapter = PrismaticStorageEts.new(table_name: :test_table)
  {:ok, adapter: adapter, adapter_module: PrismaticStorageEts}
end
```

## Property Test Patterns

### Pattern 1: Roundtrip Preservation

```elixir
property "operation preserves data" do
  check all input <- generator() do
    output = transform(input)
    assert inverse_transform(output) == input
  end
end
```

### Pattern 2: Idempotency

```elixir
property "operation is idempotent" do
  check all input <- generator() do
    result1 = operation(input)
    result2 = operation(input)
    assert result1 == result2
  end
end
```

### Pattern 3: Consistency

```elixir
property "operations are consistent" do
  check all input <- generator() do
    result_a = approach_a(input)
    result_b = approach_b(input)
    assert result_a == result_b
  end
end
```

### Pattern 4: Invariants

```elixir
property "invariant always holds" do
  check all state <- state_generator(),
            operation <- operation_generator() do
    new_state = apply_operation(state, operation)
    assert invariant_holds?(new_state)
  end
end
```

## Common Generators

### Custom Key Generator

```elixir
def namespaced_key do
  gen all namespace <- string(:alphanumeric, min_length: 3, max_length: 10),
          id <- integer(1..1_000_000) do
    "#{namespace}:#{id}"
  end
end
```

### Custom Value Generator

```elixir
def user_value do
  fixed_map(%{
    id: integer(1..1_000_000),
    name: string(:alphanumeric, max_length: 50),
    email: email_generator(),
    active: boolean()
  })
end
```

## Performance Considerations

### Optimize Test Execution

```elixir
# Use async: true for independent tests
use ExUnit.Case, async: true

# Cleanup in on_exit for proper resource management
setup do
  adapter = create_adapter()
  on_exit(fn -> cleanup_adapter(adapter) end)
  {:ok, adapter: adapter}
end

# Reduce iterations for slow properties
property "slow operation", max_runs: 20 do
  # ...
end
```

### Parallel Property Execution

ExUnit runs async test modules in parallel automatically. Each property test module should be async-safe.

## Integration with CI/CD

### Quality Gates

```yaml
# .gitlab-ci.yml
test_properties:
  script:
    - mix test apps/prismatic_storage_core/test/traits/ --cover
    - mix coveralls.json
  coverage: '/\[TOTAL\]\s+(\d+\.\d+)%/'
  rules:
    - if: '$CI_PIPELINE_SOURCE == "merge_request_event"'
  allow_failure: false  # Block merge if properties fail
```

### Iteration Configuration

```elixir
# config/test.exs
config :stream_data,
  max_runs: System.get_env("PROPERTY_TEST_ITERATIONS", "100") |> String.to_integer()
```

```bash
# Local development
mix test  # 100 iterations

# CI/CD pipeline
PROPERTY_TEST_ITERATIONS=1000 mix test  # 1000 iterations
```

## Troubleshooting

### Common Issues

#### 1. Non-deterministic Failures

**Problem**: Tests fail intermittently

**Solution**: Use deterministic seeds
```bash
# Find seed from failure
mix test
# => Randomized with seed 942205

# Reproduce with same seed
mix test --seed 942205
```

#### 2. Slow Property Tests

**Problem**: Tests take too long

**Solution**: Reduce iterations or optimize generators
```elixir
# Option 1: Reduce iterations
property "...", max_runs: 20 do

# Option 2: Optimize generator
def fast_key do
  # Use simpler generator
  string(:alphanumeric, max_length: 20)
end
```

#### 3. Shrinking Takes Forever

**Problem**: StreamData shrinking is slow

**Solution**: Limit shrinking attempts
```elixir
check all(
  value <- generator(),
  max_shrinking_steps: 100  # Limit shrinking
) do
  # ...
end
```

## Resources

- **StreamData Docs**: https://hexdocs.pm/stream_data
- **PropCheck** (alternative): https://hexdocs.pm/propcheck
- **Property-Based Testing Book**: "Property-Based Testing with PropEr, Erlang, and Elixir"
- **QuickCheck Paper**: Original property testing paper by Koen Claessen and John Hughes

## Contributing

### Adding New Properties

1. Identify invariant to test
2. Write property using existing generators
3. Run with high iterations (`max_runs: 1000`)
4. Document expected behavior
5. Submit PR with property test

### Generator Guidelines

- **Simple generators first** - Compose complex from simple
- **Document generated values** - Clear examples in @doc
- **Reusable generators** - Add to PropertyGenerators module
- **Efficient generation** - Avoid expensive generators in loops

---

**Last Updated**: 2025-10-12
**Coverage**: 27 Storable properties, more traits planned
**Status**: Foundation complete, expansion in progress

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
