+++
title = "NO MERCY"
weight = 1
[extra]
icon = "x-circle"
color = "red"
description = "Zero tolerance for incomplete implementations, quality violations, and untested code"
+++

## Doctrine Overview

NO MERCY is the enforcement arm of the Prismatic platform doctrine. It establishes absolute, non-negotiable quality standards that apply to every line of code, every agent operation, and every platform decision.

> **NO MERCY**: Complete execution or no delivery. Zero tolerance for compromise.

## The Four Pillars

### 1. Zero Incomplete Implementations

**Principle**: Every feature, fix, or change must be 100% complete before delivery.

| Forbidden | Required |
|-----------|----------|
| Partial implementations | Full feature completion |
| "Phase 1" with missing parts | Complete MVP or nothing |
| "Will fix later" | Fix now or don't ship |
| [Feature flag](@/glossary/feature-flag.md)s hiding incomplete code | Working code only |

**Enforcement**:
```elixir
# Pre-commit check
def validate_completeness(changeset) do
  cond do
    has_todo_comments?(changeset) -> {:error, :incomplete}
    has_stub_functions?(changeset) -> {:error, :incomplete}
    has_placeholder_values?(changeset) -> {:error, :incomplete}
    missing_tests?(changeset) -> {:error, :incomplete}
    true -> :ok
  end
end
```

### 2. Zero Stubs, Mocks, or TODOs

**Principle**: Production code contains only production-ready implementations.

| Violation Type | Status |
|----------------|--------|
| `# TODO: implement later` | BLOCKED |
| `# FIXME: known bug` | BLOCKED |
| `def placeholder_function, do: :not_implemented` | BLOCKED |
| `raise "Not implemented"` | BLOCKED |
| Mock objects in production code | BLOCKED |

**Detection**:
```bash
# Automated scanning in pre-commit
grep -r "TODO\|FIXME\|NotImplemented\|:not_implemented" apps/
# Exit code 1 if any matches = commit blocked
```

### 3. 100% Test Coverage Mandatory

**Principle**: Every line of code must have corresponding test coverage.

| Coverage Type | Target | Enforcement |
|---------------|--------|-------------|
| Line coverage | 100% | HARD |
| Branch coverage | 100% | HARD |
| Function coverage | 100% | HARD |
| [Regression tests](@/capabilities/regression-tests.md) | Every bug fix | HARD |

**Test Requirements**:
```elixir
# Every public function needs:
# 1. Happy path test
# 2. Error case test
# 3. Edge case test (boundaries, nil, empty)
# 4. Property-based test (where applicable)

defmodule PaymentProcessorTest do
  use ExUnit.Case
  use StreamData

  # Happy path
  test "processes valid payment" do
    assert {:ok, _} = PaymentProcessor.process(%{amount: 100})
  end

  # Error case
  test "rejects negative amount" do
    assert {:error, :invalid_amount} = PaymentProcessor.process(%{amount: -1})
  end

  # Edge case
  test "handles zero amount" do
    assert {:error, :zero_amount} = PaymentProcessor.process(%{amount: 0})
  end

  # Property test
  property "never loses money" do
    check all amount <- positive_integer() do
      {:ok, tx} = PaymentProcessor.process(%{amount: amount})
      assert tx.amount == amount
    end
  end
end
```

### 4. Zero Warnings in Production

**Principle**: The codebase compiles and runs with zero warnings.

| Warning Source | Enforcement |
|----------------|-------------|
| Compiler warnings | `--warnings-as-errors` |
| [Dialyzer](@/glossary/dialyzer.md) warnings | Zero tolerance |
| [Credo](@/glossary/credo.md) issues | `--strict` mode |
| Runtime warnings | Logged and fixed |

**Compilation Standard**:
```bash
# Required for every commit
mix compile --warnings-as-errors --force

# Required for every PR
mix dialyzer --format dialyxir

# Required for code style
mix credo --strict
```

## Violation Protocol

### Severity Levels

| Level | Description | Action |
|-------|-------------|--------|
| **L1** | Minor deviation (style, naming) | Warning + immediate correction |
| **L2** | Quality violation (missing test) | Block + required correction |
| **L3** | Incomplete delivery | Rejection + restart |
| **L4** | Repeated violations | Escalation + review |

### Enforcement Flow

```
Code Change → Pre-commit Hooks → Quality Gates → CI Pipeline → Merge
     ↓              ↓                ↓              ↓
  Blocked      Blocked if        Blocked if    Blocked if
  if incomplete violation        CI fails      any gate fails
```

## Integration Points

- **Git Hooks**: Pre-commit quality enforcement
- **CI/CD**: Pipeline gate requirements
- **Agent Operations**: Quality requirements in [AIAD](@/glossary/aiad.md)
- **[Trinity Gate](@/glossary/trinity-gate.md)**: [Formal verification](@/glossary/formal-verification.md) layer

## Commands

| Command | Purpose |
|---------|---------|
| `/quality-gates` | Run all NO MERCY checks |
| `/quality-enforce` | Systematic enforcement |
| `/cascade` | Fix pattern violations |
