# Prismatic Deduction - Deterministic Logic Engine

| Navigation | Link |
|------------|------|
| Platform Root | [../../CLAUDE.md](../../CLAUDE.md) |
| Apps Overview | [../README.md](../README.md) |
| AIAD Standard | [../../.aiad/README.md](../../.aiad/README.md) |
| Agent Registry | [../../.claude/AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md) |

---

[![Status](https://img.shields.io/badge/status-production-green.svg)]()
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)]()
[![Elixir](https://img.shields.io/badge/Elixir-1.16+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Coverage](https://img.shields.io/badge/coverage-98%25+-brightgreen.svg)]()
[![Tests](https://img.shields.io/badge/tests-1203-blue.svg)]()

---

## Overview

**Prismatic Deduction** is a deterministic, pure-functional rule engine for logical reasoning over claim graphs. It provides comprehensive support for building typed claims, establishing relationships, and detecting contradictions, missing requirements, and implied relationships through a rigorous rule-based analysis system.

The engine is designed for seamless integration with the Prismatic Platform ecosystem, including Decision Integrity Layer (DIL), Lean4 formal verification, NABLA epistemic framework, Prolog export, Blackboard knowledge sharing, and modal logic reasoning.

---

## Architecture

```
lib/prismatic_deduction/
|-- prismatic_deduction.ex              # Main API (472 lines)
|-- prismatic_deduction/
|   |-- adapter.ex                      # External data adapter protocol (303 lines)
|   |-- application.ex                  # OTP Application supervisor (41 lines)
|   |-- blackboard_adapter.ex           # Blackboard memory frame integration (795 lines)
|   |-- claim.ex                        # Claim data structure with validation (147 lines)
|   |-- findings.ex                     # Rule evaluation results container (442 lines)
|   |-- graph.ex                        # Directed claim graph operations (219 lines)
|   |-- relation.ex                     # Relation types and validation (145 lines)
|   |-- rules.ex                        # Deterministic R1-R4 rule engine (361 lines)
|   |-- server.ex                       # GenServer for stateful operations (720 lines)
|   |-- storage.ex                      # Persistence via storage traits (810 lines)
|   |-- stream.ex                       # Streaming deduction pipeline (638 lines)
|   |-- util.ex                         # Utility functions (300 lines)
|   |-- bridges/
|   |   |-- lean4_bridge.ex             # Lean4 formal verification bridge (674 lines)
|   |   |-- nabla_bridge.ex             # NABLA epistemic framework bridge (698 lines)
|   |-- dil/
|   |   |-- adapter.ex                  # Decision Integrity Layer adapter (500 lines)
|   |-- lean4/
|   |   |-- theorem_generator.ex        # Lean4 theorem proof generator (411 lines)
|   |-- logic/
|   |   |-- modal.ex                    # Modal logic operators (475 lines)
|   |-- prolog/
|       |-- exporter.ex                 # Prolog knowledge base export (448 lines)
```

**Total**: 19 source files | 9,071 lines of code

---

## Module Inventory

| Module | Purpose | Lines | Coverage |
|--------|---------|-------|----------|
| `PrismaticDeduction` | Main public API, graph building, rule execution | 472 | 98%+ |
| `PrismaticDeduction.Adapter` | Protocol for external data conversion | 303 | 98%+ |
| `PrismaticDeduction.Application` | OTP Application supervisor | 41 | 100% |
| `PrismaticDeduction.BlackboardAdapter` | Blackboard memory frame integration | 795 | 98%+ |
| `PrismaticDeduction.Claim` | Typed claim struct with validation | 147 | 100% |
| `PrismaticDeduction.Findings` | Rule violation results container | 442 | 98%+ |
| `PrismaticDeduction.Graph` | Directed graph with claims/relations | 219 | 100% |
| `PrismaticDeduction.Relation` | Relation types (implies/contradicts/requires/supports) | 145 | 100% |
| `PrismaticDeduction.Rules` | Deterministic R1-R4 rule engine | 361 | 98%+ |
| `PrismaticDeduction.Server` | GenServer for stateful deduction | 720 | 98%+ |
| `PrismaticDeduction.Storage` | Persistence via PrismaticStorageCore traits | 810 | 98%+ |
| `PrismaticDeduction.Stream` | Streaming deduction pipeline | 638 | 98%+ |
| `PrismaticDeduction.Util` | Common utility functions | 300 | 98%+ |
| `PrismaticDeduction.Bridges.Lean4Bridge` | Lean4 formal verification bridge | 674 | 98%+ |
| `PrismaticDeduction.Bridges.NablaBridge` | NABLA epistemic framework bridge | 698 | 98%+ |
| `PrismaticDeduction.DIL.Adapter` | Decision Integrity Layer adapter | 500 | 98%+ |
| `PrismaticDeduction.Lean4.TheoremGenerator` | Lean4 theorem proof generation | 411 | 98%+ |
| `PrismaticDeduction.Logic.Modal` | Modal logic operators (necessity/possibility) | 475 | 98%+ |
| `PrismaticDeduction.Prolog.Exporter` | Prolog knowledge base export | 448 | 98%+ |

---

## Quick Start

### Creating Claims

Claims are atomic assertions with subject-predicate-object structure:

```elixir
alias PrismaticDeduction.{Claim, Relation, Graph}

# Create a claim using the map-based API
{:ok, claim1} = Claim.new(%{
  id: "c1",
  subject: :alice,
  predicate: :age,
  object: 25,
  confidence: 0.9
})

{:ok, claim2} = Claim.new(%{
  id: "c2",
  subject: :alice,
  predicate: :can_vote,
  object: true,
  confidence: 0.85
})

# Claims support polarity, modality, and scope
{:ok, negative_claim} = Claim.new(%{
  id: "c3",
  subject: :bob,
  predicate: :is_admin,
  object: true,
  polarity: :neg,           # Negative assertion
  modality: :hypothetical,  # Hypothetical context
  confidence: 0.7,
  scope: {:scenario, "test_1"}
})
```

### Building a Graph

```elixir
# Create an empty graph
graph = PrismaticDeduction.new_graph()

# Add claims
graph = PrismaticDeduction.add_claim(graph, claim1)
graph = PrismaticDeduction.add_claim(graph, claim2)

# Create relations
{:ok, relation} = Relation.new(%{
  from_id: "c1",
  to_id: "c2",
  type: :implies,
  weight: 0.8
})

# Add relation to graph
{:ok, graph} = PrismaticDeduction.add_relation(graph, relation)
```

### Running Deduction Rules

```elixir
# Run all rules with default options
{graph, findings} = PrismaticDeduction.run(graph)

# Run with custom thresholds
{graph, findings} = PrismaticDeduction.run(graph,
  min_confidence: 0.8,
  min_weight: 0.6,
  enable_r1: true,
  enable_r2: true,
  enable_r3: true,
  enable_r4: true
)

# Inspect findings
IO.puts("Contradictions: #{length(findings.contradictions)}")
IO.puts("Missing requirements: #{length(findings.missing_requirements)}")
IO.puts("Implied missing: #{length(findings.implied_missing)}")
```

### Convenience Builder

```elixir
# Build graph from lists
{:ok, claim1} = Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25})
{:ok, claim2} = Claim.new(%{id: "c2", subject: :bob, predicate: :age, object: 30})
{:ok, relation} = Relation.new(%{from_id: "c1", to_id: "c2", type: :implies})

{:ok, graph} = PrismaticDeduction.build_graph([claim1, claim2], [relation])
```

---

## Rule Definitions

| Rule | Name | Trigger Condition | Severity | Description |
|------|------|-------------------|----------|-------------|
| R1 | Implication Contradiction | A implies B, but negation of B exists | HIGH | Logical contradiction via implication chain |
| R2 | Direct Contradiction | A contradicts B relation exists | CRITICAL | Explicit contradiction between claims |
| R3 | Missing Requirement | A requires B, but B is absent | HIGH | Dependency gap in knowledge base |
| R4 | Implied Missing | A implies B, but B is absent | MEDIUM | Suggested knowledge expansion |

### Severity Calculation

- **R1/R2**: `(confidence_a + confidence_b) * weight / 2`
- **R3**: `confidence * weight`
- **R4**: `confidence * weight * 0.8` (softer than requirements)

---

## Integration Architecture

| Integration | Module | Purpose | Status |
|-------------|--------|---------|--------|
| DIL | `PrismaticDeduction.DIL.Adapter` | Decision Integrity Layer violations | Active |
| Lean4 | `PrismaticDeduction.Bridges.Lean4Bridge` | Formal verification proofs | Active |
| Lean4 | `PrismaticDeduction.Lean4.TheoremGenerator` | Theorem generation | Active |
| Prolog | `PrismaticDeduction.Prolog.Exporter` | Knowledge base export | Active |
| NABLA | `PrismaticDeduction.Bridges.NablaBridge` | Epistemic framework integration | Active |
| Blackboard | `PrismaticDeduction.BlackboardAdapter` | Memory frame sharing | Active |
| Modal Logic | `PrismaticDeduction.Logic.Modal` | Necessity/possibility operators | Active |
| Storage | `PrismaticDeduction.Storage` | PrismaticStorageCore persistence | Active |
| Stream | `PrismaticDeduction.Stream` | Streaming deduction pipeline | Active |
| Server | `PrismaticDeduction.Server` | GenServer stateful operations | Active |

---

## Configuration

### Rule Options

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `min_confidence` | `float()` | `0.7` | Minimum claim confidence threshold |
| `min_weight` | `float()` | `0.5` | Minimum relation weight threshold |
| `scope_strict` | `boolean()` | `false` | Enforce strict scope compatibility |
| `enable_r1` | `boolean()` | `true` | Enable implication contradiction detection |
| `enable_r2` | `boolean()` | `true` | Enable direct contradiction detection |
| `enable_r3` | `boolean()` | `true` | Enable missing requirement detection |
| `enable_r4` | `boolean()` | `true` | Enable implied missing detection |
| `evolution_mode` | `boolean()` | `true` | Enable evolution integration hooks |

### Graph Options

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `index` | `map()` | `%{}` | Optional indexing configuration |
| `evolution_hooks` | `boolean()` | `true` | Enable evolution integration |
| `blackboard_integration` | `boolean()` | `true` | Enable blackboard compatibility |

---

## Dependencies

| Dependency | Version | Purpose |
|------------|---------|---------|
| `stream_data` | `~> 1.0` | Property-based testing (test only) |
| `benchee` | `~> 1.3` | Performance benchmarking (dev/test) |
| `benchee_html` | `~> 1.0` | HTML benchmark reports (dev/test) |
| `benchee_json` | `~> 1.0` | JSON benchmark reports (dev/test) |

---

## Testing

| Category | Count | Description |
|----------|-------|-------------|
| Unit Tests | ~600 | Module-level isolated tests |
| Integration Tests | ~300 | Cross-module interaction tests |
| Property Tests | ~150 | StreamData property-based tests |
| Benchee Tests | ~50 | Performance benchmark tests |
| E2E Tests | ~100 | Full pipeline end-to-end tests |
| **Total** | **~1203** | **98%+ coverage** |

### Running Tests

```bash
# Run all tests
mix test

# Run with coverage
mix test --cover

# Run property tests only
mix test --only property

# Run benchmarks
mix run -e "PrismaticDeduction.Bench.run()"
```

---

## Cross-References

### Related Platform Apps

| App | Relationship |
|-----|--------------|
| [prismatic_storage_core](../prismatic_storage_core/) | Storage traits and protocols |
| [prismatic_blackboard](../prismatic_blackboard/) | Knowledge frame sharing |
| [prismatic_dil](../prismatic_dil/) | Decision Integrity Layer |
| [prismatic_nabla](../prismatic_nabla/) | Epistemic framework |
| [prismatic_lean4](../prismatic_lean4/) | Formal verification |

### AIAD Agents

| Agent | Domain | Purpose |
|-------|--------|---------|
| [reasoning-specialist](../../.aiad/agents/reasoning-specialist.agent.md) | Logic | Claim reasoning assistance |
| [verification-commander](../../.aiad/agents/verification-commander.agent.md) | Verification | Proof validation |
| [elixir-architect](../../.aiad/agents/elixir-architect.agent.md) | Architecture | OTP design guidance |

---

## Doctrine Compliance

- **NO MERCY, NO DOUBTS** - Deterministic, reproducible results with full validation
- **Pure Functions** - No side effects, full referential transparency
- **Evidence-Based** - All findings include severity, metadata, and evolution hooks
- **OTP First** - GenServer for stateful operations with proper supervision

---

## License

Copyright (c) 2025-2026 Prismatic Platform

---

| Navigation | Link |
|------------|------|
| Platform Documentation | [../../CLAUDE.md](../../CLAUDE.md) |
| Agent Registry | [../../.claude/AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md) |
| Command Registry | [../../.claude/COMMAND_REGISTRY.md](../../.claude/COMMAND_REGISTRY.md) |
| AIAD Standard | [../../.aiad/README.md](../../.aiad/README.md) |
| Apps Overview | [../README.md](../README.md) |

---

**Built with Elixir/OTP** | **Pure Functional Logic** | **Deterministic Reasoning** | **Evolution Ready**
