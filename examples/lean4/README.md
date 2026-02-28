# Lean4 Adapter Examples

**Comprehensive examples for the Prismatic Lean4 formal proof validator**

This directory contains 5 progressive examples demonstrating the Lean4 adapter, from basic reflexivity proofs to complete integration workflows.

---

## 📋 Table of Contents

- [Overview](#overview)
- [Prerequisites](#prerequisites)
- [Quick Start](#quick-start)
- [Examples](#examples)
- [Expected Output](#expected-output)
- [Common Patterns](#common-patterns)
- [Troubleshooting](#troubleshooting)
- [Further Documentation](#further-documentation)

---

## Overview

The **Prismatic Lean4 Adapter** is a production-quality formal proof validator that provides deterministic verification of mathematical theorems and proofs using a simplified Lean4-style syntax.

### Key Features

- **Formal Proof Validation**: Verify mathematical theorems with confidence
- **Type Checking**: Ensure all variables are properly defined
- **Multiple Tactics**: Support for refl, intro, simp, apply
- **Axiom Management**: Track and verify axiom usage
- **Performance**: < 10ms typical validation time
- **Production-Ready**: Comprehensive error handling and monitoring

### What is Lean4?

Lean4 is a theorem prover and programming language for formalizing mathematics. This adapter implements a simplified subset of Lean4's proof system suitable for production validation workflows.

---

## Prerequisites

### Required

- **Elixir**: 1.19+ (with OTP 27+)
- **Prismatic Platform**: Clone and set up the Prismatic repository

### Setup

```bash
# Clone the repository
git clone https://github.com/korczis/prismatic-platform.git
cd prismatic-platform

# Install dependencies
mix deps.get

# Compile the project
mix compile
```

---

## Quick Start

Run any example directly from the `examples/lean4/` directory:

```bash
# Navigate to examples directory
cd examples/lean4

# Run an example
elixir 01_basic_reflexivity.exs

# Or run all examples in sequence
for example in *.exs; do
  echo "Running $example..."
  elixir "$example"
  echo ""
done
```

### Expected Runtime

Each example runs in **< 5 seconds** with detailed explanatory output.

---

## Examples

### 01. Basic Reflexivity (`01_basic_reflexivity.exs`)

**Complexity**: ⭐ Beginner
**Duration**: ~2 seconds
**Concepts**: Reflexivity, basic proofs, error handling

#### What You'll Learn

- How to prove `x = x` using the `refl` tactic
- Difference between valid and invalid reflexivity proofs
- Basic adapter API usage
- Error handling for type errors and invalid syntax

#### Key Code

```elixir
# Valid reflexivity proof
input = %{
  "theorem" => "theorem test (x : Nat) : x = x",
  "proof" => "by refl"
}

{:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)
# => result.status == :validated
# => result.confidence == 1.0
```

#### Run It

```bash
elixir 01_basic_reflexivity.exs
```

---

### 02. Axiom-Based Proofs (`02_axiom_based_proof.exs`)

**Complexity**: ⭐⭐ Intermediate
**Duration**: ~3 seconds
**Concepts**: Axioms, `simp` tactic, library theorems

#### What You'll Learn

- How to prove theorems using library axioms
- The `simp` tactic for simplification
- Difference between reflexivity and semantic equality
- Axiom availability checking

#### Key Code

```elixir
# Proof using commutativity axiom
input = %{
  "theorem" => "theorem add_comm (a b : Nat) : a + b = b + a",
  "proof" => "by simp [Nat.add_comm]",
  "axioms" => ["Nat.add_comm"]
}

{:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)
# => result.details.axioms_used == ["Nat.add_comm"]
```

#### Run It

```bash
elixir 02_axiom_based_proof.exs
```

---

### 03. Multi-Argument Theorems (`03_multi_argument_theorem.exs`)

**Complexity**: ⭐⭐ Intermediate
**Duration**: ~3 seconds
**Concepts**: Multiple arguments, type checking, complex expressions

#### What You'll Learn

- Theorems with multiple parameters
- Type checking for multiple variables
- Complex nested expressions
- Argument naming conventions

#### Key Code

```elixir
# Multi-argument theorem
input = %{
  "theorem" => "theorem add_self (a b : Nat) : a + b = a + b",
  "proof" => "by refl"
}

{:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)
# => All variables validated
```

#### Run It

```bash
elixir 03_multi_argument_theorem.exs
```

---

### 04. Proof Strategies (`04_proof_strategies.exs`)

**Complexity**: ⭐⭐⭐ Advanced
**Duration**: ~4 seconds
**Concepts**: All tactics, tactic selection, comparison matrix

#### What You'll Learn

- All supported tactics: `refl`, `intro`, `simp`, `apply`
- When to use each tactic
- Tactic comparison matrix
- Decision tree for tactic selection

#### Key Code

```elixir
# Reflexivity
%{"theorem" => "theorem t1 (x : Nat) : x = x", "proof" => "by refl"}

# Introduction
%{"theorem" => "theorem t2 (x : Nat) : x = x", "proof" => "by intro"}

# Simplification
%{"theorem" => "theorem t3 (a b : Nat) : a + b = b + a",
  "proof" => "by simp [Nat.add_comm]", "axioms" => ["Nat.add_comm"]}

# Application
%{"theorem" => "theorem t4 (x : Nat) : x = x", "proof" => "by apply [rfl]"}
```

#### Run It

```bash
elixir 04_proof_strategies.exs
```

---

### 05. Integration Workflow (`05_integration_workflow.exs`)

**Complexity**: ⭐⭐⭐⭐ Expert
**Duration**: ~5 seconds
**Concepts**: Production patterns, batch processing, monitoring

#### What You'll Learn

- Health checking before operations
- Capability discovery
- Batch validation patterns
- Performance monitoring
- Production-ready validation service
- Error handling strategies
- Best practices for integration

#### Key Code

```elixir
# Health check
{:ok, health} = ReferenceLeanAdapter.health()

# Capability discovery
{:ok, capabilities} = ReferenceLeanAdapter.capabilities()

# Batch validation
results = Enum.map(theorems, fn theorem ->
  ReferenceLeanAdapter.validate(theorem, state)
end)

# Production service pattern
defmodule ValidationService do
  def validate_theorem(service, input) do
    # Comprehensive error handling and monitoring
  end
end
```

#### Run It

```bash
elixir 05_integration_workflow.exs
```

---

## Expected Output

### Successful Validation

```
Result:
  Status: :validated
  Confidence: 1.0
  Proof Valid: true
  Type Correct: true
  Axioms Used: []
  Proof Steps: 1
  Execution Time: 2ms
```

### Failed Validation

```
Result:
  Status: :failed
  Confidence: 0.7
  Proof Valid: false
  Proof Errors: ["refl tactic requires both sides to be identical"]
```

### Validation Error

```
Result: Error (as expected)
  Error Type: :validation_error
  Error Message: "Invalid theorem format: invalid syntax!!!"
```

---

## Common Patterns

### Pattern 1: Simple Reflexivity Check

```elixir
alias Prismatic.Validation.Adapters.ReferenceLeanAdapter

{:ok, state} = ReferenceLeanAdapter.init([])

input = %{
  "theorem" => "theorem eq (x : Nat) : x = x",
  "proof" => "by refl"
}

{:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

if result.status == :validated do
  IO.puts("Proof is valid!")
else
  IO.puts("Proof failed: #{inspect(result.details.proof_errors)}")
end
```

### Pattern 2: Axiom-Based Proof

```elixir
input = %{
  "theorem" => "theorem comm (a b : Nat) : a + b = b + a",
  "proof" => "by simp [Nat.add_comm]",
  "axioms" => ["Nat.add_comm"]
}

case ReferenceLeanAdapter.validate(input, state) do
  {:ok, result, _state} ->
    IO.puts("Axioms used: #{inspect(result.details.axioms_used)}")

  {:error, {:validation_error, msg}} ->
    IO.puts("Error: #{msg}")
end
```

### Pattern 3: Batch Validation

```elixir
theorems = [
  %{"theorem" => "theorem t1 (x : Nat) : x = x", "proof" => "by refl"},
  %{"theorem" => "theorem t2 (a b : Nat) : a + b = b + a",
    "proof" => "by simp [Nat.add_comm]", "axioms" => ["Nat.add_comm"]}
]

results = Enum.map(theorems, fn theorem ->
  ReferenceLeanAdapter.validate(theorem, state)
end)

successful = Enum.count(results, fn
  {:ok, result, _} -> result.status == :validated
  _ -> false
end)

IO.puts("#{successful}/#{length(theorems)} proofs validated")
```

### Pattern 4: Health-Checked Validation

```elixir
with {:ok, health} <- ReferenceLeanAdapter.health(),
     :healthy <- health.status,
     {:ok, state} <- ReferenceLeanAdapter.init([]),
     {:ok, result, _state} <- ReferenceLeanAdapter.validate(input, state) do
  {:ok, result}
else
  {:error, reason} -> {:error, reason}
  status -> {:error, {:unhealthy, status}}
end
```

---

## Troubleshooting

### Error: "theorem is required"

**Cause**: Missing `"theorem"` key in input map

**Solution**:
```elixir
# ❌ Wrong
input = %{"proof" => "by refl"}

# ✅ Correct
input = %{
  "theorem" => "theorem test (x : Nat) : x = x",
  "proof" => "by refl"
}
```

---

### Error: "Missing axioms: Nat.add_comm"

**Cause**: Proof references axiom not in `"axioms"` list

**Solution**:
```elixir
# ❌ Wrong
input = %{
  "theorem" => "theorem t (a b : Nat) : a + b = b + a",
  "proof" => "by simp [Nat.add_comm]",
  "axioms" => []  # Missing!
}

# ✅ Correct
input = %{
  "theorem" => "theorem t (a b : Nat) : a + b = b + a",
  "proof" => "by simp [Nat.add_comm]",
  "axioms" => ["Nat.add_comm"]  # Provided
}
```

---

### Error: "Unbound variable: z"

**Cause**: Variable used in theorem not declared in arguments

**Solution**:
```elixir
# ❌ Wrong
input = %{
  "theorem" => "theorem t (x : Nat) : x = z",  # z not defined
  "proof" => "by refl"
}

# ✅ Correct
input = %{
  "theorem" => "theorem t (x z : Nat) : x = z",  # z declared
  "proof" => "by simp [some_axiom]",
  "axioms" => ["some_axiom"]
}
```

---

### Error: "refl tactic requires both sides to be identical"

**Cause**: Using `refl` on non-identical expressions

**Solution**:
```elixir
# ❌ Wrong
input = %{
  "theorem" => "theorem t (a b : Nat) : a + b = b + a",
  "proof" => "by refl"  # a + b ≠ b + a syntactically
}

# ✅ Correct (use axiom)
input = %{
  "theorem" => "theorem t (a b : Nat) : a + b = b + a",
  "proof" => "by simp [Nat.add_comm]",
  "axioms" => ["Nat.add_comm"]
}
```

---

### Issue: Slow validation (> 10ms)

**Diagnosis**: Check system load and Elixir VM performance

**Solutions**:
1. Run health check: `ReferenceLeanAdapter.health()`
2. Reduce batch size if batch processing
3. Check for memory pressure
4. Profile with `:timer.tc/1`

---

### Issue: Examples not running

**Diagnosis**: Path issues or missing dependencies

**Solution**:
```bash
# Ensure you're in the examples/lean4 directory
cd examples/lean4

# Check paths are correct
ls -la

# Re-compile project
cd ../..
mix deps.get
mix compile

# Try again
cd examples/lean4
elixir 01_basic_reflexivity.exs
```

---

## Further Documentation

### Adapter Documentation

- **Main Adapter**: [`apps/prismatic/lib/prismatic/validation/adapters/reference_lean_adapter.ex`](../../apps/prismatic/lib/prismatic/validation/adapters/reference_lean_adapter.ex)
- **Parser**: [`apps/prismatic/lib/prismatic/validation/adapters/reference_lean_adapter/parser.ex`](../../apps/prismatic/lib/prismatic/validation/adapters/reference_lean_adapter/parser.ex)
- **Type Checker**: [`apps/prismatic/lib/prismatic/validation/adapters/reference_lean_adapter/type_checker.ex`](../../apps/prismatic/lib/prismatic/validation/adapters/reference_lean_adapter/type_checker.ex)
- **Proof Checker**: [`apps/prismatic/lib/prismatic/validation/adapters/reference_lean_adapter/proof_checker.ex`](../../apps/prismatic/lib/prismatic/validation/adapters/reference_lean_adapter/proof_checker.ex)

### Test Suite

- **Adapter Tests**: [`apps/prismatic/test/prismatic/validation/adapters/reference_lean_adapter_test.exs`](../../apps/prismatic/test/prismatic/validation/adapters/reference_lean_adapter_test.exs)
- 350+ lines of comprehensive tests
- All edge cases covered

### Project Documentation

- **Main CLAUDE.md**: [`CLAUDE.md`](../../CLAUDE.md)
- **Prismatic App Guide**: [`apps/prismatic/CLAUDE.md`](../../apps/prismatic/CLAUDE.md)
- **Agent Registry**: [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md)

### Lean4 Resources

- **Official Lean4**: [https://lean-lang.org/](https://lean-lang.org/)
- **Theorem Proving in Lean4**: [https://lean-lang.org/theorem_proving_in_lean4/](https://lean-lang.org/theorem_proving_in_lean4/)
- **Lean4 Standard Library**: [https://github.com/leanprover/lean4/tree/master/src/Init](https://github.com/leanprover/lean4/tree/master/src/Init)

---

## API Reference

### Core Functions

#### `ReferenceLeanAdapter.init/1`

Initialize the adapter with optional configuration.

```elixir
{:ok, state} = ReferenceLeanAdapter.init(
  max_proof_steps: 1000,
  timeout_ms: 5000
)
```

#### `ReferenceLeanAdapter.validate/2`

Validate a theorem and proof.

```elixir
input = %{
  "theorem" => "theorem name (args) : proposition",
  "proof" => "by tactic [...]",
  "axioms" => ["Axiom1", "Axiom2"]  # Optional
}

{:ok, result, new_state} = ReferenceLeanAdapter.validate(input, state)
```

#### `ReferenceLeanAdapter.health/0`

Check adapter health.

```elixir
{:ok, health} = ReferenceLeanAdapter.health()
# => %{status: :healthy, latency_ms: 5, last_check: ~U[...]}
```

#### `ReferenceLeanAdapter.capabilities/0`

Query adapter capabilities.

```elixir
{:ok, capabilities} = ReferenceLeanAdapter.capabilities()
# => %{type: :formal_proof, features: [...], ...}
```

### Validation Result Structure

```elixir
%{
  status: :validated | :failed | :inconclusive,
  confidence: 0.0..1.0,
  execution_time_ms: integer(),
  details: %{
    proof_valid: boolean(),
    type_correct: boolean(),
    axioms_used: [String.t()],
    proof_steps: integer(),
    type_errors: [String.t()],
    proof_errors: [String.t()]
  },
  artifacts: %{
    theorem: String.t(),
    proof: String.t(),
    axioms: [String.t()]
  }
}
```

---

## Contributing

Found an issue or have a suggestion? Please open an issue or submit a pull request!

### Adding New Examples

1. Create `0X_descriptive_name.exs` in this directory
2. Follow the established pattern (see existing examples)
3. Include comprehensive comments
4. Add entry to this README
5. Test thoroughly

---

## License

See main repository LICENSE file.

---

## Acknowledgments

Built with the Prismatic Platform - AI-assisted development for formal verification and beyond.

**Maintained by**: Prismatic Platform Team
**Last Updated**: 2025-11-17
**Version**: 1.0.0

---

**Happy Formal Proving! 🎉**

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
