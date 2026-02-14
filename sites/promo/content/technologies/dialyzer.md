+++
title = "Dialyzer"
weight = 60
[extra]
category = "testing"
description = "Static analysis tool for finding type discrepancies, dead code, and unreachable code in Erlang and Elixir"
url = "https://www.erlang.org/doc/man/dialyzer.html"
version = "Built-in"
icon = "dialyzer"
color = "red"
+++

## Overview

Dialyzer (DIscrepancy AnaLYZer for ERlang) is the static analysis tool that enforces type safety across the Prismatic Platform's entire codebase. Unlike compile-time type checkers, Dialyzer uses success typing to find guaranteed bugs -- if Dialyzer reports a warning, it has mathematically proven that the code will fail at runtime.

The Prismatic Platform enforces zero Dialyzer warnings as a mandatory quality gate. Every function has a `@spec` type specification, and the CI/CD pipeline blocks any commit that introduces a Dialyzer warning. This level of enforcement has eliminated entire categories of runtime errors from the platform.

Dialyzer's PLT (Persistent Lookup Table) caches analysis results for dependencies, making incremental analysis fast even across the platform's 90-application umbrella. The platform maintains a pre-built PLT for all dependencies that is refreshed during CI builds.

## Key Features

- **Success Typing**: Finds guaranteed runtime failures, no false positives
- **Spec Checking**: Validates `@spec` annotations match actual behavior
- **Dead Code**: Identifies unreachable code paths
- **Race Conditions**: Detects certain classes of concurrency issues
- **PLT Caching**: Persistent analysis cache for fast incremental checks
- **[Pattern Matching](@/glossary/pattern-matching.md)**: Validates pattern match completeness

## Platform Integration

Dialyzer enforces type safety across all platform modules.

```elixir
# dialyxir configuration in mix.exs
defp deps do
  [{:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false}]
end

# Example: Dialyzer catches type mismatches
@spec security_rating(String.t()) :: {:ok, rating()} | {:error, term()}
def security_rating(domain) when is_binary(domain) do
  # Dialyzer verifies this returns the declared types
  case PrismaticPerimeter.assess(domain) do
    {:ok, assessment} -> {:ok, compute_rating(assessment)}
    {:error, _} = error -> error
  end
end
```

## Configuration

```elixir
# mix.exs Dialyzer configuration
def project do
  [
    dialyzer: [
      plt_file: {:no_warn, "priv/plts/dialyzer.plt"},
      plt_add_apps: [:mix, :ex_unit],
      flags: [
        :error_handling,
        :no_opaque,
        :underspecs,
        :unmatched_returns
      ]
    ]
  ]
end
```

## Related Technologies

- [Credo](@/technologies/credo.md) - Code quality analysis complement
- [ExUnit](@/technologies/exunit.md) - Runtime testing complement
- [Lean 4](@/technologies/lean4.md) - [Formal verification](@/glossary/formal-verification.md)

## Related Apps

- All 90 Prismatic Platform applications are Dialyzer-checked
