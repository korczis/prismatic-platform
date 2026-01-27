# PrismaticDeduction

A pure, deterministic deduction engine for reasoning over claims and relationships within the Prismatic ecosystem.

## Purpose

PrismaticDeduction provides a clean, isolated layer for logical reasoning that integrates seamlessly with the broader Prismatic platform while maintaining strict determinism and immutability principles.

### Key Features

- **Deterministic Logic**: Same input always produces same output
- **Isolation**: No dependencies on Phoenix, LiveView, or Ecto
- **Evolution-Ready**: Built-in hooks for DIL, Lean4, and mycelial patterns
- **Blackboard Integration**: Native support for PrismaticBlackboard knowledge sharing
- **Storage Compatibility**: Direct integration with PrismaticStorageCore traits
- **Performance**: Efficient in-memory graph operations with O(1) lookups
- **100% Test Coverage**: Comprehensive unit and property-based tests

## Core Concepts

### Claims
Atomic assertions about the world in subject-predicate-object form:

```elixir
{:ok, claim} = PrismaticDeduction.Claim.new(%{
  id: "c1",
  subject: :alice,
  predicate: :age,
  object: 25,
  polarity: :pos,           # :pos or :neg
  modality: :asserted,      # :asserted, :assumed, :hypothetical, :counterfactual
  confidence: 0.9,          # 0.0 to 1.0
  scope: :global,           # :global, {:scenario, id}, {:branch, id}
  time: nil,                # timestamp or temporal context
  meta: %{}                 # additional metadata
})
```

### Relations
Directed relationships between claims:

```elixir
{:ok, relation} = PrismaticDeduction.Relation.new(%{
  from_id: "c1",
  to_id: "c2",
  type: :implies,           # :implies, :contradicts, :requires, :supports
  weight: 0.8,              # 0.0 to 1.0 (strength of relationship)
  meta: %{}                 # additional metadata
})
```

### Graph
Container for claims and their relationships:

```elixir
graph = PrismaticDeduction.new_graph()
graph = PrismaticDeduction.add_claim(graph, claim)
{:ok, graph} = PrismaticDeduction.add_relation(graph, relation)
```

### Rules & Findings
Deterministic logic rules that detect patterns and inconsistencies:

- **R1**: Implication Contradiction - A implies B, but ¬B exists
- **R2**: Direct Contradiction - A contradicts B directly
- **R3**: Missing Requirement - A requires B, but B is missing
- **R4**: Implied Missing - A implies B, but B is missing (softer than requires)

```elixir
{graph, findings} = PrismaticDeduction.run(graph,
  min_confidence: 0.8,
  min_weight: 0.5,
  enable_r1: true
)
```

## Basic Usage

```elixir
# 1. Create a deduction graph
graph = PrismaticDeduction.new_graph()

# 2. Add claims
{:ok, claim_alice_adult} = PrismaticDeduction.Claim.new(%{
  id: "alice_adult",
  subject: :alice,
  predicate: :age_category,
  object: :adult,
  confidence: 0.9
})

graph = PrismaticDeduction.add_claim(graph, claim_alice_adult)

# 3. Add relationships
{:ok, requires_age} = PrismaticDeduction.Relation.new(%{
  from_id: "alice_adult",
  to_id: "alice_age_18_plus", # This claim doesn't exist yet
  type: :requires,
  weight: 0.8
})

{:ok, graph} = PrismaticDeduction.add_relation(graph, requires_age)

# 4. Run deduction analysis
{updated_graph, findings} = PrismaticDeduction.run(graph)

# 5. Examine results
IO.inspect(findings.missing_requirements)
# => [%{type: :missing_requirement, source_id: "alice_adult", missing_id: "alice_age_18_plus", ...}]
```

## Evolution Integration

### Blackboard Integration

Convert findings to blackboard memory frames for multi-agent collaboration:

```elixir
frames = PrismaticDeduction.Findings.to_blackboard_frames(findings,
  session_id: "investigation_001"
)

# Frames are automatically tiered by severity:
# - High severity (0.8+) → :hot tier
# - Medium severity (0.5-0.8) → :warm tier
# - Low severity (<0.5) → :cold tier
```

### Storage Integration

Convert findings to storage entities using PrismaticStorageCore patterns:

```elixir
entities = PrismaticDeduction.Findings.to_storage_entities(findings,
  namespace: "deduction_session_001"
)

# Entities include:
# - Deterministic IDs for deduplication
# - Canonical types for storage trait compatibility
# - Evolution hooks for future integration
```

### Adaptation Suggestions

Generate mycelial evolution suggestions:

```elixir
suggestions = PrismaticDeduction.Findings.generate_adaptation_suggestions(findings)

# Returns suggestions for:
# - Conflict resolution mechanisms
# - Knowledge expansion opportunities
# - DIL integration points
# - Lean4 proof obligations
```

## Testing

Run the comprehensive test suite:

```bash
# From the umbrella root
mix test apps/prismatic_deduction

# From within the app
cd apps/prismatic_deduction
mix test

# Run with coverage
mix test --cover
```

## Design Principles

1. **Determinism**: Same input → same output, always
2. **Isolation**: Zero external dependencies beyond stdlib
3. **Immutability**: All data structures are immutable
4. **Performance**: Efficient algorithms and data structures
5. **Testability**: 100% unit test coverage requirement
6. **Evolution-Ready**: Built-in hooks for future integration

---

**Built with precision for the Prismatic ecosystem.**
**Version 0.1.0 | Deterministic Logic Layer**

