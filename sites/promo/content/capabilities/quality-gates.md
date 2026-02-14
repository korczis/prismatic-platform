+++
title = "Quality Gates"
weight = 5
[extra]
icon = "fire"
color = "orange"
description = "Automated enforcement at every commit: compile, test, lint, and static analysis"
+++

## Overview

Quality Gates are automated checkpoints that block any code change that doesn't meet Prismatic standards. Every commit, every PR, every merge must pass all gates.

## Gate Pipeline

```
Code Change
    │
    ├─→ Pre-Commit Hooks
    │       ├─ Format check
    │       ├─ Compile (--warnings-as-errors)
    │       ├─ Credo --strict
    │       └─ Quick tests
    │
    ├─→ CI Pipeline
    │       ├─ Full compilation
    │       ├─ Dialyzer
    │       ├─ Full test suite
    │       ├─ Coverage check
    │       └─ Security scan
    │
    └─→ Merge Gate
            ├─ All CI green
            ├─ Code review
            └─ Quality score ≥ threshold
```

## Gate Requirements

### Pre-Commit (Local)

| Check | Command | Threshold |
|-------|---------|-----------|
| Format | `mix format --check-formatted` | 100% |
| Compile | `mix compile --warnings-as-errors` | 0 warnings |
| [Credo](@/glossary/credo.md) | `mix credo --strict` | 0 issues |
| Quick Test | `mix test --only quick` | 100% pass |

### CI Pipeline (Remote)

| Check | Command | Threshold |
|-------|---------|-----------|
| Full Compile | `mix compile --force --warnings-as-errors` | 0 warnings |
| [Dialyzer](@/glossary/dialyzer.md) | `mix dialyzer` | 0 errors |
| Tests | `mix test --cover` | 100% pass |
| Coverage | ExCoveralls | ≥ 80% |
| Security | mix_audit | 0 vulnerabilities |

## Enforcement

### Automatic Blocking

```elixir
# Pre-commit hook blocks on:
# - Any compilation warning
# - Any Credo issue
# - Any test failure
# - TODO/FIXME comments

defmodule QualityGate do
  def check(changeset) do
    with :ok <- compile_check(),
         :ok <- credo_check(),
         :ok <- test_check(),
         :ok <- todo_check() do
      {:ok, :gate_passed}
    else
      {:error, gate, reason} ->
        {:blocked, gate, reason}
    end
  end
end
```

### Quality Score

```
Score = Compilation (25%) + Tests (25%) + Coverage (25%) + Static Analysis (25%)

100/100 = PERFECT
95-99   = OPTIMAL
90-94   = ACCEPTABLE
< 90    = BLOCKED
```

## Commands

| Command | Purpose |
|---------|---------|
| `/quality-gates` | Run all gates |
| `/quality-gates.check` | Quick check |
| `/quality-gates.full` | Full pipeline |
