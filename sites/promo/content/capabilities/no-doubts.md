+++
title = "NO DOUBTS"
weight = 2
[extra]
icon = "check-circle"
color = "blue"
description = "Full investigation before action, decisive execution with absolute confidence"
+++

## Doctrine Overview

NO DOUBTS is the epistemic foundation of Prismatic operations. It demands complete understanding before action and unwavering commitment during execution.

> **NO DOUBTS**: Understand completely, then execute decisively. No half-measures.

## The Four Pillars

### 1. Full Investigation Before Action

**Principle**: Every decision must be preceded by complete information gathering.

| Required | Prohibited |
|----------|------------|
| Read relevant files before editing | "I assume this is how it works" |
| Understand context before changes | Making changes based on file names |
| Check existing patterns | Reinventing existing solutions |
| Verify assumptions with tests | "This should work" |

**Investigation [Protocol](@/glossary/protocol.md)**:
```elixir
defmodule Prismatic.Investigation do
  @doc """
  Before any code change, complete this checklist.
  """
  def investigate(target) do
    with {:ok, _} <- read_target_file(target),
         {:ok, _} <- understand_context(target),
         {:ok, _} <- identify_patterns(target),
         {:ok, _} <- check_dependencies(target),
         {:ok, _} <- verify_test_coverage(target) do
      {:ok, :ready_for_action}
    else
      {:error, reason} -> {:error, :investigation_incomplete, reason}
    end
  end
end
```

**Exploration Tools**:
```bash
# MANDATORY: Use git trees for codebase exploration
mix git_trees list apps/prismatic_api/
mix git_trees find "*.ex" --type=elixir

# MANDATORY: Read files before editing
# Never assume file contents
```

### 2. Decisive Execution with Commitment

**Principle**: Once a decision is made, execute with full commitment.

| Decisive | Indecisive |
|----------|------------|
| Complete the feature end-to-end | "Let's try this and see" |
| Single coherent approach | Mixed approaches in same code |
| Clear ownership of changes | Unclear responsibilities |
| Atomic commits with purpose | Scattered, unrelated changes |

**Execution Standard**:
```elixir
# Good: Decisive, complete
def refactor_authentication do
  # Clear plan, full execution
  migrate_to_new_schema()
  update_all_consumers()
  remove_old_implementation()
  verify_all_tests_pass()
  :done
end

# Bad: Indecisive, incomplete
def refactor_authentication do
  migrate_to_new_schema()
  # TODO: update consumers later
  # Old implementation left in place "just in case"
end
```

### 3. Evidence-Backed Claims Only

**Principle**: Every assertion must be supported by verifiable evidence.

| Valid Evidence | Invalid Evidence |
|----------------|------------------|
| Passing test suite | "I tested it manually" |
| Benchmark results | "It should be faster" |
| [Dialyzer](@/glossary/dialyzer.md) analysis | "The types look right" |
| [Code coverage](@/glossary/code-coverage.md) report | "I think I covered everything" |

**Evidence Requirements**:
```elixir
# Every claim must be verifiable

# CLAIM: "This function handles all edge cases"
# EVIDENCE:
defmodule EdgeCaseTest do
  test "handles nil input" do
    assert {:error, :nil_input} = MyModule.process(nil)
  end

  test "handles empty string" do
    assert {:error, :empty_string} = MyModule.process("")
  end

  test "handles maximum length" do
    input = String.duplicate("a", 10_000)
    assert {:ok, _} = MyModule.process(input)
  end
end

# CLAIM: "Performance improved 50%"
# EVIDENCE:
# Benchee results showing:
# Before: 1000 ops/sec
# After: 1500 ops/sec (50% improvement)
```

### 4. Verified Results, No Assumptions

**Principle**: Always verify outcomes rather than assuming success.

| Verified | Assumed |
|----------|---------|
| Run tests after changes | "Tests should still pass" |
| Check compilation | "It compiled before" |
| Verify in staging | "Works on my machine" |
| Monitor after deploy | "Deploy succeeded" |

**Verification Protocol**:
```bash
# After EVERY change
mix compile --warnings-as-errors
mix test
mix credo --strict
mix dialyzer

# Verification script
./scripts/verify-all.sh
```

## NABLA Integration

NO DOUBTS aligns with [NABLA Infinity](@/glossary/nabla-infinity.md) axioms:

| NO DOUBTS Pillar | NABLA Axiom |
|------------------|-------------|
| Full investigation | [Signal Plurality](@/glossary/signal-plurality.md) (min 2 sources) |
| Evidence-backed | [Provenance Mandatory](@/glossary/provenance-mandatory.md) |
| Verified results | Contradiction Evidence (preserve both) |
| No assumptions | Unknown Valid ("I don't know" is OK) |

### Confidence Thresholds

| Context | Required Confidence |
|---------|---------------------|
| Critical decisions | 0.95 |
| Standard operations | 0.80 |
| Exploratory analysis | 0.60 |
| Research queries | 0.50 |

## Violation Protocol

### Types of Doubt

| Violation | Example | Action |
|-----------|---------|--------|
| Premature action | Editing without reading | Block + investigate |
| Unverified claim | "Should work" without tests | Block + verify |
| Assumption-based | "I think the API is..." | Block + confirm |
| Incomplete execution | Half-finished refactor | Block + complete |

### Resolution Flow

```
Doubt Detected → Investigation Required → Evidence Gathered → Action Authorized
       ↓                  ↓                      ↓                   ↓
  Operation          Read/Analyze           Tests/Proofs         Execute
   Paused            Understand              Verify             Decisively
```

## Integration Points

- **NABLA Infinity**: Epistemic framework alignment
- **[Trinity Gate](@/glossary/trinity-gate.md)**: 3-layer verification requirement
- **Agent Operations**: Investigation before agent action
- **[Quality Gates](@/glossary/quality-gates.md)**: Evidence requirements

## Commands

| Command | Purpose |
|---------|---------|
| `/investigate` | Complete information gathering |
| `/verify` | Verify claims with evidence |
| `/explain` | Understand before changing |
