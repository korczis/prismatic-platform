# IR Type Specification

**Version**: 1.0.0 (Production Ready)
**Date**: 2025-11-17
**Status**: LOCKED DOWN - Foundation Complete

---

## Overview

This document formally specifies the complete type system for the Intermediate Representation (IR) used in Prismatic's workflow execution engine. The IR is a declarative, graph-based representation of investigation workflows that separates **what** should happen from **how** it executes.

## Table of Contents

1. [Core Philosophy](#core-philosophy)
2. [Type Hierarchy](#type-hierarchy)
3. [IR.Node Specification](#irnode-specification)
4. [IR.Edge Specification](#iredge-specification)
5. [IR.Case Specification](#ircase-specification)
6. [Type Guards](#type-guards)
7. [Edge Invariants](#edge-invariants)
8. [Field Validators](#field-validators)
9. [Validation Layers](#validation-layers)
10. [Design Rationale](#design-rationale)

---

## Core Philosophy

The IR type system is designed with the following principles:

### 1. Declarative Over Imperative
IR describes **what** to execute, not **how** to execute it. Execution semantics are handled by PVM (Prismatic Virtual Machine).

### 2. Formal Type Safety
Every field has an explicit `@type` specification with documented constraints. Runtime validation enforces type contracts.

### 3. Graph Correctness
The IR enforces **5 fundamental edge invariants** (see [Edge Invariants](#edge-invariants)) to guarantee graph correctness.

### 4. Layered Validation
Validation occurs at multiple levels:
- **Compile-time**: Dialyzer checks type specifications
- **Type guards**: Fast boolean runtime checks
- **Field validators**: Detailed error messages for individual fields
- **Comprehensive validators**: Full graph validation with edge invariants

### 5. Zero Ambiguity
All ambivalence eliminated. Every constraint, invariant, and type boundary is explicitly documented.

---

## Type Hierarchy

```
IR.Case
├── case_id: String.t()
├── version: String.t() (semver)
├── pilot_scenario: String.t()
├── metadata: map()
├── nodes: [IR.Node.t()]
│   ├── id: node_id() (format: "n<number>_<name>")
│   ├── kind: :input | :transform | :side_effect | :decision | :aggregate | :mcp_call
│   ├── name: String.t() (non-empty)
│   ├── op: String.t() (operation name)
│   ├── params: map()
│   ├── inputs: [input_ref()]
│   ├── outputs: [output_spec()]
│   ├── constraints: constraints()
│   ├── guards: [guard()] | nil
│   └── tags: [String.t()]
├── edges: [IR.Edge.t()]
│   ├── from: node_id()
│   ├── to: node_id() (from != to)
│   ├── artifacts: [String.t()]
│   ├── kind: :data | :control
│   └── conditions: [String.t()] | nil
└── outputs: [output_ref()]
```

---

## IR.Node Specification

### Core Fields

#### `id: node_id()`
- **Type**: `String.t()`
- **Format**: `^n[0-9]+_[a-z_]+$`
- **Examples**: `"n1_fetch_case"`, `"n42_email_intelligence"`
- **Constraints**:
  - Must be unique within case
  - Must match regex pattern
  - Must be non-empty
- **Rationale**: Structured IDs enable deterministic ordering, easy debugging, and human readability

#### `kind: kind()`
- **Type**: `:input | :transform | :side_effect | :decision | :aggregate | :mcp_call`
- **Semantics**:
  - `:input` - Fetch external data or initial case information
  - `:transform` - Pure data processing (no side effects)
  - `:side_effect` - Persist data or trigger external actions
  - `:decision` - Conditional branching based on predicates
  - `:aggregate` - Combine multiple inputs into unified output
  - `:mcp_call` - Invoke MCP server tool (requires MCP tags)
- **Rationale**: Explicit kind enables execution engine optimizations (e.g., parallelization of pure transforms)

#### `name: node_name()`
- **Type**: `String.t()` (non-empty)
- **Constraints**:
  - Minimum 1 character
  - Recommended 10-100 characters
  - Human-readable description
- **Usage**: Display, logging, debugging
- **Example**: `"Email intelligence (breaches, reputation, WHOIS)"`

#### `op: operation()`
- **Type**: `String.t()` (non-empty)
- **Constraints**:
  - Must reference registered operation (validated at runtime)
  - Typically snake_case
- **Examples**: `"osint_email_intelligence"`, `"risk_scoring"`, `"save_report"`
- **Rationale**: Symbolic operation names enable late binding and hot code swapping

#### `params: params()`
- **Type**: `%{optional(atom() | String.t()) => term()}`
- **Constraints**:
  - Must be JSON-compatible types (for serialization)
  - Keys typically atoms or strings
- **Usage**: Operation-specific configuration
- **Example**: `%{check_breaches: true, check_reputation: true, timeout_sec: 30}`

#### `inputs: [input_ref()]`
- **Type**: List of `%{from: String.t(), artifact: artifact_name()}`
- **Constraints**:
  - `from` must reference existing node or be `"external"`
  - `artifact` must exist in source node's outputs (validated at compile time)
- **Rationale**: Explicit input declaration enables static dependency analysis

#### `outputs: [output_spec()]`
- **Type**: List of `%{artifact: artifact_name(), type: artifact_type(), schema: json_schema_uri() | nil}`
- **Constraints**:
  - `artifact` must be unique within node's outputs
  - `type` must be valid artifact_type
  - `schema` must be URI if provided
- **Rationale**: Output specification enables type checking and schema validation

#### `constraints: constraints()`
- **Type**: `%{required: boolean(), max_retries: 0..10, timeout_ms: 1_000..600_000, idempotent: boolean() | nil}`
- **Constraints**:
  - `timeout_ms` range: 1 second to 10 minutes
  - `max_retries` range: 0 to 10
  - `idempotent` can be nil (unknown)
- **Rationale**: Execution constraints enable robust failure handling

#### `guards: [guard()] | nil`
- **Type**: List of `%{condition: String.t(), on_fail: guard_action()}` or nil
- **Guard Actions**:
  - `"skip_node"` - Skip node, continue case
  - `"fail_case"` - Immediately fail entire case
  - `"fallback_node:<node_id>"` - Execute fallback node instead
- **Rationale**: Guards enable conditional execution and graceful degradation

#### `tags: [node_tag()]`
- **Type**: List of `String.t()` (non-empty strings)
- **Format**: Recommended `"<category>:<value>"`
- **Examples**: `"agent:email-intelligence-specialist"`, `"mcp:haveibeenpwned"`, `"capability:osint"`
- **Rationale**: Tags enable runtime binding, capability discovery, and MCP server selection

---

## IR.Edge Specification

### Core Fields

#### `from: from_node_id()`
- **Type**: `String.t()` (valid node_id format)
- **Constraints**:
  - Must reference existing node in case
  - Must not equal `to` (no self-loops)
- **Rationale**: Source of data flow

#### `to: to_node_id()`
- **Type**: `String.t()` (valid node_id format)
- **Constraints**:
  - Must reference existing node in case
  - Must not equal `from` (no self-loops)
- **Rationale**: Destination of data flow

#### `artifacts: artifact_list()`
- **Type**: `[String.t()]`
- **Constraints**:
  - For `:data` edges, must be non-empty
  - For `:control` edges, may be empty
  - All artifacts must exist in source node's outputs
  - All artifacts must be declared in destination node's inputs
- **Rationale**: Explicit artifact flow enables static analysis and optimization

#### `kind: edge_kind()`
- **Type**: `:data | :control`
- **Semantics**:
  - `:data` - Dataflow edge (artifacts flow from source to destination)
  - `:control` - Control-flow edge (sequencing only, no artifacts)
- **Rationale**: Separation of data and control flow enables parallel execution

#### `conditions: condition_list()`
- **Type**: `[String.t()] | nil`
- **Constraints**:
  - Each condition is a boolean expression string
  - If nil or empty, edge is unconditional
  - All conditions must evaluate to true for edge activation
- **Rationale**: Conditional edges enable dynamic graph execution

---

## IR.Case Specification

### Core Fields

#### `case_id: case_id()`
- **Type**: `String.t()` (non-empty)
- **Format**: Recommended `"ir-case-YYYY-MM-DD-<sequence>"`
- **Examples**: `"ir-case-2025-11-14-0001"`, `"ir-case-2025-11-15-0042"`
- **Constraints**: Must be unique across all cases
- **Rationale**: Unique identifiers enable traceability and audit trails

#### `version: version()`
- **Type**: `String.t()` (semver format)
- **Format**: `"<major>.<minor>.<patch>"`
- **Examples**: `"1.0.0"`, `"2.1.3"`
- **Rationale**: Semantic versioning enables schema evolution and compatibility tracking

#### `pilot_scenario: pilot_scenario()`
- **Type**: `String.t()` (non-empty)
- **Examples**: `"e2e_osint_investigation_v1"`, `"email_breach_analysis"`
- **Rationale**: Scenario identifier enables grouping and analytics

#### `metadata: metadata()`
- **Type**: `%{author: :llm | :human, source: String.t(), tags: [String.t()]}`
- **Rationale**: Provenance tracking and categorization

#### `nodes: [IR.Node.t()]`
- **Type**: List of IR.Node structs
- **Constraints**: All node IDs must be unique
- **Rationale**: DAG vertices

#### `edges: [IR.Edge.t()]`
- **Type**: List of IR.Edge structs
- **Constraints**: Must satisfy 5 edge invariants
- **Rationale**: DAG edges with data flow

#### `outputs: [output_ref()]`
- **Type**: List of `%{from: String.t(), artifact: String.t(), as: String.t()}`
- **Constraints**:
  - `from` must reference existing node
  - `artifact` must exist in source node's outputs
  - `as` must be unique across case outputs
- **Rationale**: Expose internal artifacts to external consumers

---

## Type Guards

**Module**: `IR.TypeGuards`

Type guards are **fast, pure boolean functions** for runtime type checking:

```elixir
IR.TypeGuards.valid_node?(node)           # true/false
IR.TypeGuards.valid_edge?(edge)           # true/false
IR.TypeGuards.valid_case?(ir_case)        # true/false
IR.TypeGuards.valid_node_id?("n1_test")   # true/false
IR.TypeGuards.valid_version?("1.0.0")     # true/false
```

**Properties**:
- **Fast**: O(1) or O(n) checks only
- **Pure**: No side effects, deterministic
- **Boolean**: Always returns true/false
- **Non-raising**: Never raises exceptions

**Use Cases**:
- Guard clauses in functions
- Precondition checks
- Fast validation in hot paths

---

## Edge Invariants

**Module**: `IR.EdgeInvariants`

The IR enforces **5 fundamental edge invariants** to guarantee graph correctness:

### Invariant 1: No Self-Loops
**Rule**: `edge.from != edge.to`

**Rationale**: Self-loops create ambiguous execution semantics and can cause infinite loops.

**Validation**:
```elixir
IR.EdgeInvariants.validate_no_self_loops(ir_case)
# :ok | {:error, [%Violation{}]}
```

### Invariant 2: Valid Endpoints
**Rule**: `edge.from ∈ case.nodes AND edge.to ∈ case.nodes`

**Rationale**: Dangling edges make the graph unexecutable.

**Validation**:
```elixir
IR.EdgeInvariants.validate_valid_endpoints(ir_case)
# :ok | {:error, [%Violation{}]}
```

### Invariant 3: Artifact Existence
**Rule**: `∀ artifact ∈ edge.artifacts: artifact ∈ source_node.outputs`

**Rationale**: Edges represent data flow. If artifact doesn't exist in source, there's no data to flow.

**Validation**:
```elixir
IR.EdgeInvariants.validate_artifact_existence(ir_case)
# :ok | {:error, [%Violation{}]}
```

### Invariant 4: Type Compatibility
**Rule**: `type(source.output) == type(destination.input)` for each artifact

**Rationale**: Type mismatches cause runtime errors. Static type checking prevents failures.

**Validation**:
```elixir
IR.EdgeInvariants.validate_type_compatibility(ir_case)
# :ok | {:error, [%Violation{}]}
```

### Invariant 5: Acyclic Constraint
**Rule**: No cycles exist in graph's transitive closure (DAG property)

**Rationale**: Cycles create ambiguous execution order and prevent topological sorting.

**Validation**:
```elixir
IR.EdgeInvariants.validate_acyclic(ir_case)
# :ok | {:error, [%Violation{}]}
```

### Comprehensive Validation

```elixir
# Validate ALL invariants at once
IR.EdgeInvariants.validate_all(ir_case)
# :ok | {:error, [%Violation{}, ...]}
```

---

## Field Validators

**Module**: `IR.FieldValidators`

Field validators provide **granular validation with detailed error messages**:

```elixir
# Returns :ok or {:error, message}
IR.FieldValidators.validate_node_id("n1_test")
# :ok

IR.FieldValidators.validate_node_id("invalid")
# {:error, "Node ID must match pattern: n<number>_<name> (got: 'invalid')"}

# Returns :ok or {:error, [messages]}
IR.FieldValidators.validate_constraints(%{required: true, max_retries: 2, timeout_ms: 30_000})
# :ok

IR.FieldValidators.validate_constraints(%{required: true, max_retries: 99, timeout_ms: 500})
# {:error, [
#   "max_retries must be between 0 and 10 (got: 99)",
#   "timeout_ms must be between 1,000 and 600,000 milliseconds (got: 500)"
# ]}
```

**Properties**:
- **Granular**: One validator per field or field type
- **Detailed**: Rich error messages with context
- **Composable**: Can be combined for complex validation
- **Actionable**: Error messages guide fixes

**Available Validators**:
- `validate_node_id/1`
- `validate_artifact_name/1`
- `validate_constraints/1`
- `validate_operation/1`
- `validate_version/1`
- `validate_case_id/1`
- `validate_pilot_scenario/1`
- `validate_node_kind/1`
- `validate_edge_kind/1`
- `validate_artifact_type/1`
- `validate_guard_action/1`
- `validate_tag/1`
- `validate_artifact_list/1`
- `validate_tag_list/1`

---

## Validation Layers

The IR type system uses **4 layers of validation**:

### Layer 1: Compile-Time (Dialyzer)
**When**: During `mix dialyzer`

**What**: Type spec compliance, function signatures, return types

**Example**:
```elixir
@spec new(keyword()) :: t()
def new(attrs) do
  # Dialyzer ensures return type is IR.Node.t()
end
```

### Layer 2: Type Guards (Runtime Fast Path)
**When**: Hot path, guard clauses, preconditions

**What**: Fast boolean checks (O(1) or O(n))

**Example**:
```elixir
def process_node(node) when IR.TypeGuards.valid_node?(node) do
  # Process node
end
```

### Layer 3: Field Validators (Detailed Errors)
**When**: Incremental validation during IR construction

**What**: Granular field validation with actionable errors

**Example**:
```elixir
case IR.FieldValidators.validate_node_id(id) do
  :ok -> build_node(id)
  {:error, msg} -> {:error, "Invalid node ID: #{msg}"}
end
```

### Layer 4: Comprehensive Validation (Full Graph)
**When**: Before compilation, before execution

**What**: Full graph validation including edge invariants

**Example**:
```elixir
case IR.Validator.validate_comprehensive(ir_case) do
  :ok ->
    # IR is valid, compile to PVM
  {:error, errors} ->
    # Report errors to user
end
```

---

## Design Rationale

### Why Formal Type Specifications?

1. **Static Analysis**: Dialyzer can catch type errors at compile time
2. **Documentation**: Types serve as machine-readable documentation
3. **IDE Support**: Better autocomplete and inline documentation
4. **Refactoring Safety**: Type changes propagate through codebase

### Why 5 Edge Invariants?

The 5 invariants represent the **minimal set** required for:
- **Graph Executability**: No dangling edges, no cycles
- **Data Flow Correctness**: Artifacts exist and types match
- **Execution Safety**: No self-loops or ambiguous semantics

These invariants are **necessary and sufficient** for IR correctness.

### Why Layered Validation?

Different validation needs require different trade-offs:
- **Compile-time**: Catch errors early, no runtime cost
- **Type guards**: Fast checks for hot paths
- **Field validators**: Detailed errors for user feedback
- **Comprehensive**: Full graph validation before execution

Layering enables **pay-as-you-go** validation - use the right tool for the job.

### Why No Magic?

IR is **deliberately explicit** - no implicit conversions, no automatic corrections, no "smart" defaults that hide problems. This creates:
- **Predictability**: IR behavior is deterministic
- **Debuggability**: Easy to trace issues
- **Maintainability**: Clear contracts between components

---

## Migration Guide

For existing IR code, follow this upgrade path:

### Step 1: Add Type Specs
```elixir
# Before
def create_node(attrs) do
  %IR.Node{...}
end

# After
@spec create_node(keyword()) :: IR.Node.t()
def create_node(attrs) do
  %IR.Node{...}
end
```

### Step 2: Add Type Guards
```elixir
# Before
def process(node) do
  # Assumes node is valid
end

# After
def process(node) when IR.TypeGuards.valid_node?(node) do
  # Type guard ensures validity
end
```

### Step 3: Add Field Validation
```elixir
# Before
%IR.Node{id: user_input, ...}

# After
case IR.FieldValidators.validate_node_id(user_input) do
  :ok -> %IR.Node{id: user_input, ...}
  {:error, msg} -> {:error, msg}
end
```

### Step 4: Add Comprehensive Validation
```elixir
# Before
IR.Compiler.compile(ir_case)

# After
case IR.Validator.validate_comprehensive(ir_case) do
  :ok -> IR.Compiler.compile(ir_case)
  {:error, errors} -> {:error, errors}
end
```

---

## Testing Strategy

### Unit Tests (Type Guards)
```elixir
test "valid_node_id? accepts valid IDs" do
  assert IR.TypeGuards.valid_node_id?("n1_fetch_case")
  assert IR.TypeGuards.valid_node_id?("n42_email_intel")
  refute IR.TypeGuards.valid_node_id?("invalid")
end
```

### Property Tests (Field Validators)
```elixir
property "validate_node_id rejects invalid patterns" do
  check all id <- string(:alphanumeric),
            not Regex.match?(~r/^n[0-9]+_[a-z_]+$/, id) do
    assert {:error, _} = IR.FieldValidators.validate_node_id(id)
  end
end
```

### Integration Tests (Comprehensive Validation)
```elixir
test "validate_comprehensive catches all invariant violations" do
  ir_case = build_invalid_case_with_cycle()
  assert {:error, violations} = IR.Validator.validate_comprehensive(ir_case)
  assert Enum.any?(violations, &(&1.invariant == :acyclic))
end
```

---

## Appendix A: Complete Type Reference

See individual module documentation:
- `IR.Node` - [apps/prismatic_ir_pvm/lib/ir/node.ex](../lib/ir/node.ex)
- `IR.Edge` - [apps/prismatic_ir_pvm/lib/ir/edge.ex](../lib/ir/edge.ex)
- `IR.Case` - [apps/prismatic_ir_pvm/lib/ir/case.ex](../lib/ir/case.ex)
- `IR.TypeGuards` - [apps/prismatic_ir_pvm/lib/ir/type_guards.ex](../lib/ir/type_guards.ex)
- `IR.EdgeInvariants` - [apps/prismatic_ir_pvm/lib/ir/edge_invariants.ex](../lib/ir/edge_invariants.ex)
- `IR.FieldValidators` - [apps/prismatic_ir_pvm/lib/ir/field_validators.ex](../lib/ir/field_validators.ex)

## Appendix B: Change Log

### Version 1.0.0 (2025-11-17)
- **FOUNDATION COMPLETE**: Initial formal type specification
- Added comprehensive `@typedoc` annotations to all types
- Created `IR.TypeGuards` module with runtime type checking
- Created `IR.EdgeInvariants` module with 5 formal invariants
- Created `IR.FieldValidators` module with detailed field validation
- Documented 4-layer validation strategy
- Established formal type contracts for Node, Edge, and Case

---

**Document Status**: LOCKED DOWN - Production Ready
**Last Updated**: 2025-11-17
**Maintained By**: ALPHA Squad (database-core-specialist)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
