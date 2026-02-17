# Testing Specialist Rules

**Trigger**: `test/**/*.exs`, `*_test.exs`
**Mode**: Always On

## Test Structure
```elixir
defmodule Prismatic.MyModuleTest do
  use ExUnit.Case, async: true

  alias Prismatic.MyModule

  describe "function_name/1" do
    setup do
      {:ok, fixture: create_fixture()}
    end

    test "success case", %{fixture: fixture} do
      assert {:ok, result} = MyModule.function_name(fixture)
      assert result.field == expected_value
    end

    test "handles nil input" do
      assert {:error, :invalid_input} = MyModule.function_name(nil)
    end

    test "handles empty list" do
      assert {:ok, []} = MyModule.function_name([])
    end
  end
end
```

## Test Categories

### Unit Tests
- Test single function behavior
- Mock external dependencies
- Fast execution (<100ms)
- High coverage target

### Integration Tests
```elixir
defmodule Prismatic.IntegrationTest do
  use ExUnit.Case

  @moduletag :integration

  test "full workflow" do
    # Test real system interactions
  end
end
```

### Property Tests
```elixir
use ExUnitProperties

property "always returns list" do
  check all input <- list_of(integer()) do
    assert is_list(MyModule.process(input))
  end
end
```

## Assertions
```elixir
# Exact match
assert result == expected

# Pattern match
assert {:ok, %{id: id}} = result
assert is_integer(id)

# Exceptions
assert_raise ArgumentError, fn -> bad_function() end

# Async messages
assert_receive {:done, result}, 5000
```

## Coverage Requirements
- Minimum: 80% line coverage
- Bug fixes: 100% for affected code
- New features: 90%+ coverage
- Critical paths: 100%

## Running Tests
```bash
mix test                    # All tests
mix test test/path_test.exs # Single file
mix test --cover            # With coverage
mix test --only integration # Tagged tests
```

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
