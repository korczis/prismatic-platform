+++
title = "Prismatic Testing"
weight = 10
[extra]
icon = "beaker"
color = "cyan"
description = "Comprehensive testing framework with property-based testing and contract verification"
category = "Quality"
files = "380"
status = "Production"
port = "N/A"
+++

## Overview

Prismatic Testing provides the platform's comprehensive testing infrastructure, including unit test utilities, [property-based testing](@/glossary/property-based-testing.md) generators, integration test harnesses, contract testing for storage adapters, and end-to-end test orchestration across the 90-application umbrella.

The framework enforces the [NO MERCY](@/glossary/no-mercy.md) doctrine requirement of 100% test coverage with zero stubs, mocks, or placeholder implementations. Every test validates real behavior against real (or in-memory) backends.

## Key Features

### Contract Testing

The adapter contract test framework verifies that every [storage adapter](/apps/prismatic-storage/) correctly implements the required protocols.

```elixir
# Use the contract test macro in any adapter test
defmodule MyAdapter.ContractTest do
  use PrismaticStorage.AdapterContractTest,
    adapter_module: MyAdapter

  # Automatically generates tests for:
  # - Readable protocol compliance
  # - Writable protocol compliance
  # - Queryable protocol compliance (if implemented)
  # - Error handling patterns
  # - Concurrent access safety
end
```

### Property-Based Testing

StreamData-powered property tests generate thousands of random inputs to find edge cases that example-based tests miss.

```elixir
defmodule PrismaticTesting.Generators do
  use ExUnitProperties

  # Domain-specific generators
  def ico_generator do
    StreamData.string(:alphanumeric, length: 8)
  end

  def ip_address_generator do
    gen all(
      a <- StreamData.integer(0..255),
      b <- StreamData.integer(0..255),
      c <- StreamData.integer(0..255),
      d <- StreamData.integer(0..255)
    ) do
      "#{a}.#{b}.#{c}.#{d}"
    end
  end

  def risk_score_generator do
    StreamData.integer(0..100)
  end

  def domain_generator do
    gen all(
      name <- StreamData.string(:alphanumeric, min_length: 3, max_length: 20),
      tld <- StreamData.member_of(["com", "org", "net", "io", "cz"])
    ) do
      "#{String.downcase(name)}.#{tld}"
    end
  end
end
```

### Test Phase Organization

| Phase | Tests | Coverage |
|-------|-------|----------|
| **Phase 1** | 36 | Workflow and Step unit tests |
| **Phase 2** | 41 | Storage, Web, and Agent integration |
| **Phase 3** | 44 | End-to-end across applications |
| **Total** | 121+ | Full platform coverage |

### Test Utilities

```elixir
# Shared test helpers
defmodule PrismaticTesting.Helpers do
  @doc "Create a temporary ETS table for isolated testing"
  def with_test_table(name, opts \\ [], fun) do
    table = :ets.new(name, opts ++ [:public, :set])
    try do
      fun.(table)
    after
      :ets.delete(table)
    end
  end

  @doc "Assert result matches {:ok, _} pattern"
  defmacro assert_ok(expr) do
    quote do
      assert {:ok, _} = unquote(expr)
    end
  end

  @doc "Assert result matches {:error, _} pattern"
  defmacro assert_error(expr) do
    quote do
      assert {:error, _} = unquote(expr)
    end
  end

  @doc "Run with timeout protection"
  def with_timeout(timeout_ms, fun) do
    task = Task.async(fun)
    Task.await(task, timeout_ms)
  end
end
```

## Architecture

```
PrismaticTesting
├── ContractTests       # Adapter protocol verification
├── Generators          # StreamData property generators
├── Helpers             # Shared test utilities
├── Factories           # Test data factories
├── Integration         # Cross-app integration harnesses
└── E2E                 # End-to-end test orchestration
```

### Test Execution Flow

```
mix test → Phase 1 (Unit) → Phase 2 (Integration) → Phase 3 (E2E)
              ↓                    ↓                      ↓
         36 tests              41 tests               44 tests
              ↓                    ↓                      ↓
         Quality Gates → Coverage Report → Regression Check
```

## Dependencies

| Application | Relationship |
|-------------|-------------|
| [Prismatic Storage](/apps/prismatic-storage/) | Contract testing for all adapters |
| [Prismatic Safety](/apps/prismatic-safety/) | Quality gate verification |
| [Prismatic Agents](/apps/prismatic-agents/) | Agent behavior testing |
| [Prismatic Web](/apps/prismatic-web/) | [LiveView](@/glossary/liveview.md) integration tests |

## Usage

```bash
# Run all tests
mix test

# Run with coverage
mix test --cover

# Run specific phase
mix test apps/prismatic_testing/test/phase1/

# Run property-based tests
mix test --only property

# Run contract tests for a specific adapter
mix test apps/prismatic_storage_ets/test/contract_test.exs
```

## Quality Enforcement

### NO MERCY Test Requirements
- 100% coverage on business logic
- Zero stubs or mocks in production test suites
- Every bug fix requires a [regression test](@/glossary/regression-test.md)
- Property-based tests for all data transformation functions
- Contract tests for every storage adapter

### Pre-Commit Integration
Tests run automatically via the [Prismatic Safety](/apps/prismatic-safety/) pre-commit hook:
```bash
# Pre-commit test gate (automatic)
mix test --warnings-as-errors
mix credo --strict
mix dialyzer
```

## Related Agents

- [CI/CD Guardrails Enforcer](@/agents/cicd-guardrails-enforcer.md) -- Enforces test coverage thresholds and quality gates in CI/CD pipelines
- [Evolution Analyzer Specialist](@/agents/evolution-analyzer-specialist.md) -- Analyzes test coverage trends and identifies testing gaps
- [Elixir Architect](@/agents/elixir-architect.md) -- Reviews test infrastructure patterns for OTP compliance

## Related Capabilities

- [Quality Gates](@/capabilities/quality-gates.md) -- Test execution integrated into the 13-domain quality gate validation pipeline
- [Regression Tests](@/capabilities/regression-tests.md) -- Mandatory regression test protocol enforced for every bug fix
- [No Mercy](@/capabilities/no-mercy.md) -- Zero-tolerance policy requiring 100% test coverage with no stubs or mocks

## Production Status

**Status**: Production Core
**Total Tests**: 121+ across 3 phases
**Coverage**: 100% on business logic
**Property Tests**: StreamData generators for all core types
**Contract Tests**: Full adapter [protocol](@/glossary/protocol.md) verification
