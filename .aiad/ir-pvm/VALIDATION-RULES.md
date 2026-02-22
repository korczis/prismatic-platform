# IR Validation Rules Documentation

**Version**: 1.0.0
**Date**: 2025-11-14
**Status**: Complete for Step 2

---

## Overview

The IR Validator provides comprehensive validation of IR cases to ensure correctness, consistency, and executability before compilation to PVM. This document describes all validation rules, error messages, and usage examples.

---

## Validation Functions

### 1. `validate/1` - Basic Structural Validation

Validates the fundamental structure of an IR case.

**Checks**:
- ✅ All node IDs are unique
- ✅ All edges reference existing nodes
- ✅ All outputs reference existing artifacts
- ✅ All input artifacts are produced by upstream nodes
- ✅ Constraint bounds are reasonable

**Usage**:
```elixir
case IR.Validator.validate(ir_case) do
  :ok -> # IR is structurally valid
  {:error, errors} -> # List of validation errors
end
```

**Error Messages**:
- `"Duplicate node IDs found: [...]"` - Two or more nodes share the same ID
- `"Invalid edge references: [...]"` - Edge references non-existent nodes
- `"Invalid output references: [...]"` - Output references non-existent node or artifact
- `"Invalid artifact flow: [...]"` - Node input references non-existent artifact
- `"Invalid constraints in nodes: [...]"` - Constraint values out of bounds

---

### 2. `validate_acyclic/1` - Graph Acyclicity Check

Ensures the IR graph is acyclic (DAG property).

**Algorithm**: Depth-First Search (DFS) with recursion stack tracking

**Checks**:
- ✅ No cycles in the dependency graph
- ✅ Execution order can be determined

**Usage**:
```elixir
case IR.Validator.validate_acyclic(ir_case) do
  :ok -> # Graph is acyclic
  {:error, [cycle_info]} -> # Cycle detected
end
```

**Error Messages**:
- `"Cycle detected: [node1, node2]"` - Circular dependency detected between nodes

**Time Complexity**: O(V + E) where V = nodes, E = edges

**Note**: A cycle indicates impossible execution order and must be fixed before compilation.

---

### 3. `validate_reachability/1` - Graph Reachability Analysis

Validates that all nodes contribute to outputs and all outputs are reachable.

**Algorithms**:
- **Backward reachability** (from outputs to sources) - Detects dead nodes
- **Forward reachability** (from sources to outputs) - Detects unreachable outputs

**Checks**:
- ✅ No dead nodes (nodes that don't contribute to any output)
- ✅ All outputs are reachable from source nodes

**Usage**:
```elixir
case IR.Validator.validate_reachability(ir_case) do
  :ok -> # All nodes contribute to outputs
  {:error, errors} -> # Dead nodes or unreachable outputs found
end
```

**Error Messages**:
- `"Dead nodes detected (not contributing to any output): [...]"` - Nodes that have no path to outputs
- `"Unreachable outputs detected: [...]"` - Outputs that have no path from source nodes

**Time Complexity**: O(V + E) for both forward and backward BFS

**Example Dead Node**:
```
n1 (source) → n2 → n3 (output)
            → n4 (dead - not connected to output)
```

**Example Unreachable Output**:
```
n1 (source) → n2 → n3
n4 (orphaned) → n5 (output - unreachable from n1)
```

---

### 4. `validate_type_consistency/1` - Type Consistency Validation

Validates that artifacts flowing through edges are properly declared in consumer inputs.

**Checks**:
- ✅ Edge artifacts are declared in consumer node's inputs
- ✅ No undeclared artifact flow

**Usage**:
```elixir
case IR.Validator.validate_type_consistency(ir_case) do
  :ok -> # Type flow is consistent
  {:error, errors} -> # Type inconsistencies found
end
```

**Error Messages**:
- `"Edge n1->n2 flows artifact 'out1' but consumer doesn't declare it as input"` - Artifact flows through edge but consumer node doesn't expect it

**Future Enhancement**: Strict type checking with artifact types (text, json, id, score, etc.)

**Example Violation**:
```elixir
# Producer
%Node{
  id: "n1",
  outputs: [%{artifact: "email_data", type: :json}]
}

# Consumer
%Node{
  id: "n2",
  inputs: []  # ❌ Doesn't declare email_data as input
}

# Edge
%Edge{
  from: "n1",
  to: "n2",
  artifacts: ["email_data"]  # ❌ Violation: consumer doesn't expect this
}
```

---

### 5. `validate_guards/1` - Guard Condition Validation

Validates guard conditions and failure actions in nodes.

**Checks**:
- ✅ Guard conditions are non-empty strings
- ✅ Guard failure actions are valid

**Valid Failure Actions**:
- `"skip_node"` - Skip this node if condition fails
- `"fail_case"` - Fail entire case if condition fails
- `"fallback_node:<id>"` - Use fallback node if condition fails

**Usage**:
```elixir
case IR.Validator.validate_guards(ir_case) do
  :ok -> # All guards are valid
  {:error, errors} -> # Invalid guards found
end
```

**Error Messages**:
- `"Node n1: Guard has empty condition"` - Guard condition is nil or empty string
- `"Node n1: Guard has empty on_fail action"` - Guard on_fail is nil or empty string
- `"Node n1: Guard has invalid on_fail action: custom_action"` - on_fail action not recognized

**Example Valid Guards**:
```elixir
# Skip node if condition not met
guards: [
  %{condition: "identifier_type == 'ico'", on_fail: "skip_node"}
]

# Fail entire case if critical condition fails
guards: [
  %{condition: "risk_score < 0.9", on_fail: "fail_case"}
]

# Use fallback node if primary fails
guards: [
  %{condition: "data_available", on_fail: "fallback_node:n_backup"}
]
```

**Future Enhancement**: Parse and validate condition expression syntax

---

### 6. `validate_comprehensive/1` - All Validations Combined

Runs all validation checks in sequence and combines errors.

**Validations Performed**:
1. Basic structural validation (`validate/1`)
2. Acyclicity check (`validate_acyclic/1`)
3. Reachability analysis (`validate_reachability/1`)
4. Type consistency (`validate_type_consistency/1`)
5. Guard validation (`validate_guards/1`)

**Usage**:
```elixir
case IR.Validator.validate_comprehensive(ir_case) do
  :ok -> # All validations passed
  {:error, all_errors} -> # Combined list of all errors
end
```

**Recommendation**: Use this function before IR → PVM compilation to catch all issues.

---

## Helper Functions

### `source_nodes/1`

Returns all source nodes (nodes with no dependencies).

**Definition**: A node is a source if all its inputs are from `"external"`.

**Usage**:
```elixir
source_nodes = IR.Validator.source_nodes(ir_case)
```

**Example**:
```elixir
%Node{
  id: "n1_fetch_case",
  inputs: [],  # No inputs = source node
  ...
}
```

---

### `sink_nodes/1`

Returns all sink nodes (nodes with no downstream consumers).

**Definition**: A node is a sink if it has no outgoing edges.

**Usage**:
```elixir
sink_nodes = IR.Validator.sink_nodes(ir_case)
```

**Example**:
```elixir
%Node{
  id: "n9_export_markdown",
  ...
}
# No edges with from: "n9_export_markdown" = sink node
```

---

## Constraint Validation Rules

### Timeout Bounds

**Rule**: `1000 ms ≤ timeout_ms ≤ 600,000 ms` (1 second to 10 minutes)

**Rationale**:
- Minimum: 1 second prevents unrealistic timeouts
- Maximum: 10 minutes prevents runaway operations

**Example Violations**:
```elixir
# ❌ Too short
constraints: %{timeout_ms: 500}

# ❌ Too long
constraints: %{timeout_ms: 900_000}

# ✅ Valid
constraints: %{timeout_ms: 30_000}  # 30 seconds
```

---

### Retry Bounds

**Rule**: `0 ≤ max_retries ≤ 10`

**Rationale**:
- Minimum: 0 retries allowed (fail fast)
- Maximum: 10 retries prevents infinite retry loops

**Example Violations**:
```elixir
# ❌ Too many retries
constraints: %{max_retries: 100}

# ✅ Valid
constraints: %{max_retries: 2}
```

---

### Required Flag

**Rule**: `required: boolean()`

**Behavior**:
- `required: true` - Node must succeed for case to succeed
- `required: false` - Node failure is tolerated

---

### Idempotency Flag

**Rule**: `idempotent: boolean() | nil`

**Behavior**:
- `idempotent: true` - Safe to retry without side effects
- `idempotent: false` - Retry may cause duplicate side effects
- `nil` - Idempotency unknown (default)

---

## Error Severity Levels

### Critical Errors (Prevent Compilation)

- Duplicate node IDs
- Invalid edge references
- Cycles in graph
- Invalid constraint bounds

### Warning Errors (Should Fix)

- Dead nodes (execution waste)
- Type inconsistencies
- Empty guard conditions

### Informational (Optional)

- Non-idempotent operations
- High retry counts

---

## Validation Workflow

### Development Workflow

```elixir
# 1. Build IR case
{:ok, ir_case} = IR.Examples.E2EOSINT.build()

# 2. Basic validation
:ok = IR.Validator.validate(ir_case)

# 3. Comprehensive validation (before compilation)
:ok = IR.Validator.validate_comprehensive(ir_case)

# 4. Proceed to PVM compilation
{:ok, pvm_program} = IR.Compiler.compile(ir_case)
```

### Error Handling Workflow

```elixir
case IR.Validator.validate_comprehensive(ir_case) do
  :ok ->
    # Proceed to compilation
    IR.Compiler.compile(ir_case)

  {:error, errors} ->
    # Log all errors
    Enum.each(errors, fn error ->
      Logger.error("IR Validation Error: #{error}")
    end)

    # Return user-friendly error
    {:error, "IR validation failed. See logs for details."}
end
```

---

## Performance Characteristics

### Time Complexity

| Function | Complexity | Notes |
|----------|------------|-------|
| `validate/1` | O(V + E) | Linear scan of nodes and edges |
| `validate_acyclic/1` | O(V + E) | DFS cycle detection |
| `validate_reachability/1` | O(V + E) | Forward + backward BFS |
| `validate_type_consistency/1` | O(E × avg_inputs) | Edge artifact checks |
| `validate_guards/1` | O(G) | G = total guard count |
| `validate_comprehensive/1` | O(V + E) | All checks combined |

### Space Complexity

| Function | Complexity | Notes |
|----------|------------|-------|
| `validate_acyclic/1` | O(V) | Visited set + recursion stack |
| `validate_reachability/1` | O(V) | Reachable set + BFS queue |
| Other functions | O(1) | Constant space |

---

## Future Enhancements

### 1. Strict Type Checking

Add explicit type declarations for node inputs:

```elixir
%Node{
  inputs: [
    %{from: "n1", artifact: "email_data", type: :json}
  ]
}
```

Validate that producer type matches consumer type.

### 2. Guard Condition Parser

Parse and validate condition expressions:

```elixir
# Parse boolean expressions
"risk_score > 0.7 AND confidence >= 0.8"

# Validate artifact references
"email_breaches.length > 0"

# Type-check conditions
"identifier_type == 'ico'"  # String comparison
```

### 3. Performance Optimization

For large graphs (1000+ nodes):
- Cache validation results
- Incremental validation on IR edits
- Parallel validation of independent checks

### 4. Custom Validation Rules

Allow users to define custom validation rules:

```elixir
defmodule MyValidationRules do
  def validate_osint_nodes(ir_case) do
    # Custom validation logic
  end
end

IR.Validator.validate_comprehensive(ir_case, custom: [MyValidationRules])
```

---

## Testing

### Test Coverage

- ✅ 20 unit tests (100% coverage)
- ✅ All validation functions tested
- ✅ All error conditions tested
- ✅ Edge cases and boundary conditions tested

### Running Tests

```bash
cd apps/prismatic_ir_pvm
mix test
```

**Expected Output**:
```
....................
Finished in 0.05 seconds (0.05s async, 0.00s sync)
20 tests, 0 failures
```

---

## Examples

### Example 1: Valid IR Case

```elixir
{:ok, ir_case} = IR.Examples.E2EOSINT.build()
:ok = IR.Validator.validate_comprehensive(ir_case)
```

### Example 2: Detecting Dead Nodes

```elixir
ir_case = %Case{
  nodes: [n1, n2_dead, n3],
  edges: [
    %Edge{from: "n1", to: "n3", artifacts: ["data"]}
  ],
  outputs: [%{from: "n3", artifact: "result"}]
}

{:error, ["Dead nodes detected: [\"n2_dead\"]"]} =
  IR.Validator.validate_reachability(ir_case)
```

### Example 3: Detecting Cycles

```elixir
ir_case = %Case{
  nodes: [n1, n2],
  edges: [
    %Edge{from: "n1", to: "n2"},
    %Edge{from: "n2", to: "n1"}  # Cycle!
  ]
}

{:error, ["Cycle detected: [\"n1\", \"n2\"]"]} =
  IR.Validator.validate_acyclic(ir_case)
```

---

## Summary

The IR Validator provides comprehensive validation with:
- **6 validation functions** covering all aspects of IR correctness
- **5 error categories** (structural, graph, type, guard, constraint)
- **O(V + E) performance** suitable for graphs with 1000s of nodes
- **20 unit tests** ensuring reliability
- **Clear error messages** for easy debugging

All validation rules are designed to catch errors **before compilation**, ensuring only valid IR cases reach the PVM layer.

---

**Document Version**: 1.0.0
**Last Updated**: 2025-11-14
**Status**: Complete for Step 2
**Next**: Step 3 - IR → PVM Compiler

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
