# Testing Patterns Skill

Testing conventions and patterns for the Prismatic Platform.

## Test File Locations

- Unit tests: `apps/<app>/test/`
- Test helpers: `apps/<app>/test/support/`
- Test fixtures: `apps/<app>/test/fixtures/`
- Contract tests: `apps/prismatic_storage_core/test/`

## Running Tests

```bash
# All tests
mix test

# Specific app
mix test apps/prismatic_web/test/

# Specific file
mix test apps/prismatic_web/test/prismatic_web/live/some_live_test.exs

# Specific test by line number
mix test apps/prismatic_web/test/prismatic_web/live/some_live_test.exs:42

# With coverage
mix test --cover
```

## Test Structure (Arrange-Act-Assert)

```elixir
defmodule PrismaticSomething.FeatureTest do
  use ExUnit.Case, async: true

  alias PrismaticSomething.Feature

  describe "function_name/arity" do
    test "describes expected behavior" do
      # Arrange
      input = %{key: "value"}

      # Act
      result = Feature.function_name(input)

      # Assert
      assert {:ok, %{output: _}} = result
    end

    test "handles error case" do
      assert {:error, :invalid_input} = Feature.function_name(nil)
    end
  end
end
```

## Storage Adapter Contract Tests

```elixir
use PrismaticStorage.AdapterContractTest, adapter_module: MyAdapter
```

## LiveView Testing

```elixir
defmodule PrismaticWeb.FeatureLiveTest do
  use PrismaticWeb.ConnCase, async: true
  import Phoenix.LiveViewTest

  describe "index" do
    test "renders page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/feature")
      assert html =~ "Expected Content"
    end

    test "handles event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/feature")
      assert view
             |> element("button", "Click Me")
             |> render_click() =~ "Updated Content"
    end
  end
end
```

## Property-Based Testing

```elixir
use ExUnitProperties

property "function handles any string input" do
  check all input <- string(:printable) do
    assert {:ok, _} = Feature.process(input)
  end
end
```

## Test Coverage Target

- Business logic: 80%+ coverage
- All edge cases covered
- Error conditions tested
- Regression tests for every bug fix

## Rules

- ZERO stubs, mocks, or placeholders (NO MERCY)
- Every test must be production-quality
- One assertion per test when possible
- Clear test names describing what is being tested
- All tests must be async when possible (`async: true`)

## Regression Test Protocol

Every bug fix MUST:
1. Create regression test BEFORE fixing
2. Verify test fails with unfixed code
3. Apply fix
4. Verify test passes with fixed code
5. Report completion
