+++
title = "ExUnit"
weight = 11
[extra]
category = "quality"
description = "Elixir's built-in test framework providing assertions, async test execution, doctests, and comprehensive test organization."
related_terms = ["property-based-testing", "code-coverage", "qdp", "mix", "clean-run", "dialyzer", "typespec", "beam"]
+++

## Definition

ExUnit is Elixir's built-in unit testing framework, included in the standard library and requiring no external dependencies. It provides a complete testing infrastructure: test case organization through modules, rich assertion macros with detailed failure messages, setup and teardown callbacks at both test and module scope, asynchronous test execution for parallelism, doctests that verify code examples embedded in documentation, tag-based filtering for selective test runs, and comprehensive failure formatting with diff output for easy debugging.

ExUnit follows a deliberately simple design philosophy -- test modules are regular Elixir modules that `use ExUnit.Case`, and individual tests are functions defined with the `test` macro. This simplicity enables tests to leverage the full power of Elixir's [pattern matching](@/glossary/pattern-matching.md), [pipe operator](@/glossary/pipe-operator.md), and [immutable data](@/glossary/immutability.md) without framework-specific abstractions obscuring what is being tested.

The framework runs via `mix test` and integrates with the broader Elixir toolchain: [code coverage](@/glossary/code-coverage.md) reporting through Erlang's `:cover` module, [Dialyzer](@/glossary/dialyzer.md) type checking on test modules, and CI/CD pipeline integration through structured output formatters. ExUnit's async execution model spawns each test module as a separate [BEAM](@/glossary/beam.md) process, enabling true parallel execution while maintaining isolation -- a crashed test cannot affect other tests running concurrently.

## Implementation in Prismatic Platform

The Prismatic Platform maintains 5,532 test files running through ExUnit across all 90 umbrella applications. The NO MERCY doctrine mandates 100% test coverage for all new code, with mandatory regression tests for every bug fix (the Mandatory Regression Test Protocol requires that every fix includes a test proving the bug existed and is now resolved). ExUnit is configured with `--warnings-as-errors` to catch test-time compilation warnings, ensuring the [Clean Run](@/glossary/clean-run.md) standard applies to test code as well as production code.

The platform uses ExUnit's async mode extensively for parallel test execution, reducing the full test suite runtime from what would be hours to minutes. Contract tests validate adapter compliance through shared test modules (`PrismaticStorage.AdapterContractTest`), ensuring that all storage implementations (ETS, Ecto, Meilisearch, KuzuDB) behave identically. [Property-based testing](@/glossary/property-based-testing.md) via StreamData complements ExUnit's example-based tests for critical business logic.

## Test Structure and Organization

ExUnit tests follow the Arrange-Act-Assert pattern within a clean module structure:

```elixir
defmodule PrismaticPerimeter.SecurityRatingTest do
  use ExUnit.Case, async: true

  alias PrismaticPerimeter.SecurityRating

  describe "calculate/1" do
    test "returns A grade for score above 850" do
      # Arrange
      assets = build_assets(vulnerabilities: 0, tls_valid: true)

      # Act
      result = SecurityRating.calculate(assets)

      # Assert
      assert result.grade == :A
      assert result.score >= 850
      assert result.score <= 900
    end

    test "returns F grade when critical vulnerabilities exist" do
      assets = build_assets(vulnerabilities: 5, severity: :critical)

      result = SecurityRating.calculate(assets)

      assert result.grade == :F
      assert result.score < 400
    end

    test "returns error tuple for invalid input" do
      assert {:error, :invalid_assets} = SecurityRating.calculate(nil)
    end
  end

  defp build_assets(opts) do
    %{
      vulnerabilities: Keyword.get(opts, :vulnerabilities, 0),
      tls_valid: Keyword.get(opts, :tls_valid, true),
      severity: Keyword.get(opts, :severity, :none)
    }
  end
end
```

| Element | Purpose | Usage |
|---------|---------|-------|
| `use ExUnit.Case` | Imports test macros and registers module | Required in every test module |
| `async: true` | Enables parallel execution with other async modules | Default for isolated tests |
| `describe` | Groups related tests under a named context | Organizes by function or scenario |
| `test` | Defines an individual test case | One assertion focus per test |
| `setup` | Runs before each test in the module | State initialization, fixture creation |
| `setup_all` | Runs once before all tests in the module | Expensive resource initialization |
| `@tag` | Attaches metadata to tests for filtering | Environment-specific, slow, integration |

## Assertion System

ExUnit provides rich assertions with detailed failure output including value diffs:

```elixir
# Value assertions
assert value == expected
assert value != other
assert value > threshold

# Pattern matching assertions
assert {:ok, %{grade: :A}} = SecurityRating.calculate(assets)
assert %{score: score} when score > 800 = result

# Exception assertions
assert_raise ArgumentError, fn ->
  SecurityRating.calculate("invalid")
end

assert_raise ArgumentError, ~r/expected.*map/, fn ->
  SecurityRating.calculate("invalid")
end

# Receive assertions (message passing)
assert_receive {:rating_calculated, ^entity_id}, 5000
refute_receive {:error, _}, 100

# Approximate assertions
assert_in_delta result.score, 780.0, 5.0
```

| Assertion | Tests For | Failure Output |
|-----------|-----------|---------------|
| `assert expr` | Truthiness | Shows actual value |
| `assert left == right` | Equality with diff | Side-by-side value diff |
| `assert pattern = expr` | Pattern match | Shows non-matching value |
| `assert_raise` | Exception raising | Shows actual exception or none |
| `assert_receive` | Message arrival | Shows mailbox contents |
| `refute expr` | Falsiness | Shows truthy value |
| `assert_in_delta` | Approximate equality | Shows delta exceeded |

## Setup and Teardown Callbacks

ExUnit provides two levels of setup callbacks for test fixture management:

```elixir
defmodule PrismaticAgents.RegistryIntegrationTest do
  use ExUnit.Case, async: true

  # Runs once before all tests -- expensive initialization
  setup_all do
    {:ok, pid} = PrismaticAgents.Registry.start_link(name: :test_registry)
    %{registry: pid}
  end

  # Runs before each test -- per-test state
  setup %{registry: registry} do
    agent = PrismaticAgents.Registry.register(registry, :test_agent, %{tier: :l2})
    on_exit(fn -> PrismaticAgents.Registry.deregister(registry, agent.id) end)
    %{agent: agent}
  end

  test "registered agent is discoverable", %{registry: registry, agent: agent} do
    assert {:ok, ^agent} = PrismaticAgents.Registry.lookup(registry, agent.id)
  end
end
```

The `on_exit/1` callback registers cleanup functions that execute after the test completes, regardless of pass/fail status. This ensures resources are properly released even when tests crash.

## Async Execution Model

ExUnit's async execution leverages the [BEAM](@/glossary/beam.md) to run test modules in parallel:

| Mode | Declaration | Behavior | Use When |
|------|-------------|----------|----------|
| **Async** | `use ExUnit.Case, async: true` | Runs concurrently with other async modules | Tests have no shared state |
| **Synchronous** | `use ExUnit.Case` (default) | Runs sequentially, one module at a time | Tests share database, files, or ports |
| **Partitioned** | `mix test --partitions N` | Splits test suite across CI workers | Large suites in CI pipelines |

Within an async module, tests still execute sequentially. The parallelism is between modules -- multiple async modules run simultaneously as separate BEAM processes. Synchronous modules execute alone, ensuring they have exclusive access to shared resources like databases.

```bash
# Run all tests with 4 parallel async module groups
mix test --max-cases 4

# Run specific test file
mix test test/prismatic_perimeter/security_rating_test.exs

# Run specific test by line number
mix test test/prismatic_perimeter/security_rating_test.exs:15

# Run only tagged tests
mix test --only integration

# Exclude slow tests
mix test --exclude slow
```

## Doctests

ExUnit can extract and execute code examples from module documentation, ensuring documentation stays accurate:

```elixir
defmodule PrismaticPerimeter.RiskScore do
  @moduledoc """
  Calculates risk scores for discovered assets.

  ## Examples

      iex> PrismaticPerimeter.RiskScore.calculate(%{vuln_count: 0})
      {:ok, 0.0}

      iex> PrismaticPerimeter.RiskScore.calculate(%{vuln_count: 3})
      {:ok, 7.5}

  """

  @doc """
  Normalizes a score to the 0-100 range.

  ## Examples

      iex> PrismaticPerimeter.RiskScore.normalize(750, {300, 900})
      75.0

  """
  @spec normalize(number(), {number(), number()}) :: float()
  def normalize(score, {min, max}), do: (score - min) / (max - min) * 100
end

# In the test file
defmodule PrismaticPerimeter.RiskScoreTest do
  use ExUnit.Case, async: true
  doctest PrismaticPerimeter.RiskScore
end
```

## Contract Testing Pattern

Prismatic uses a shared contract test pattern to verify that all storage adapter implementations conform to the same behaviour:

```elixir
defmodule PrismaticStorage.AdapterContractTest do
  @moduledoc "Shared contract tests for all storage adapters."

  defmacro __using__(opts) do
    adapter_module = Keyword.fetch!(opts, :adapter_module)

    quote do
      use ExUnit.Case, async: true

      @adapter unquote(adapter_module)

      test "stores and retrieves a value" do
        assert :ok = @adapter.put("key", "value")
        assert {:ok, "value"} = @adapter.get("key")
      end

      test "returns error for missing key" do
        assert {:error, :not_found} = @adapter.get("nonexistent")
      end

      test "deletes a value" do
        :ok = @adapter.put("key", "value")
        assert :ok = @adapter.delete("key")
        assert {:error, :not_found} = @adapter.get("key")
      end
    end
  end
end

# Applied to each adapter
defmodule PrismaticStorage.ETS.AdapterTest do
  use PrismaticStorage.AdapterContractTest, adapter_module: PrismaticStorage.ETS
end
```

## Test Configuration

ExUnit is configured in `test/test_helper.exs` and through Mix configuration:

```elixir
# test/test_helper.exs
ExUnit.start(
  capture_log: true,          # Suppress Logger output in tests
  max_cases: System.schedulers_online() * 2,
  exclude: [:skip],           # Default exclusions
  formatters: [ExUnit.CLIFormatter, JUnitFormatter]
)

# In mix.exs
def project do
  [
    test_coverage: [tool: ExCoveralls],
    preferred_cli_env: [
      coveralls: :test,
      "coveralls.html": :test
    ]
  ]
end
```

## Best Practices

**Use Async Mode by Default**: Mark test modules with `async: true` unless they share mutable state (database, files, ports). Async modules run in parallel, dramatically reducing test suite execution time across the 90 umbrella applications.

**Follow Arrange-Act-Assert Pattern**: Structure every test with clear setup, execution, and verification phases. This makes tests self-documenting and easy to debug when they fail.

**Write Contract Tests for Shared Behaviors**: Use shared test modules (like `PrismaticStorage.AdapterContractTest`) to verify that all implementations of a behaviour conform to the same contract, preventing inconsistencies across storage adapters.

**Include Regression Tests for Every Bug Fix**: The Mandatory Regression Test Protocol requires that every bug fix includes a test proving the bug existed before the fix and is resolved after. This prevents regression and validates the fix.

## Use Cases

- **Unit Testing Business Logic**: Testing security rating calculations, compliance assessment rules, and risk scoring algorithms with example-based assertions
- **Contract Testing Storage Adapters**: Verifying that ETS, Ecto, Meilisearch, and KuzuDB adapters all conform to the storage adapter behaviour contract
- **Documentation Verification**: Using doctests to ensure code examples in module documentation remain accurate and executable across releases
- **Integration Testing API Endpoints**: Testing the auto-introspecting REST API dispatch through Phoenix test connections with plug pipeline execution
- **Regression Prevention**: Maintaining 5,532 test files that guard against regression across the platform's 90 umbrella applications

## Related Concepts

- [Property-Based Testing](@/glossary/property-based-testing.md) - Generative testing complementing ExUnit examples
- [Code Coverage](@/glossary/code-coverage.md) - Coverage measurement via `mix test --cover`
- [QDP](@/glossary/qdp.md) - Quality metric requiring comprehensive test coverage
- [Mix](@/glossary/mix.md) - Build tool that runs ExUnit via `mix test`
- [Clean Run](@/glossary/clean-run.md) - Zero-warning standard applied to test compilation
- [Dialyzer](@/glossary/dialyzer.md) - Static analysis applicable to test modules
- [BEAM](@/glossary/beam.md) - VM enabling async test execution through process isolation
- [Pattern Matching](@/glossary/pattern-matching.md) - Core assertion mechanism in ExUnit
- [Typespec](@/glossary/typespec.md) - Type annotations verified alongside tests
- [Immutability](@/glossary/immutability.md) - Data model ensuring test isolation

## See Also

- [Architecture](@/architecture/_index.md) - Platform testing architecture
- [Applications](@/apps/_index.md) - Umbrella apps with independent test suites

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)