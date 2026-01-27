# Prismatic Deduction - Logical Claim Reasoning Engine

[![Status](https://img.shields.io/badge/status-MVP-yellow.svg)]()
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)]()
[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

## Navigation

| Link | Description |
|------|-------------|
| [Apps Overview](../README.md) | All applications |
| [Platform Root](../../README.md) | Main documentation |
| [AIAD Standard](../../.aiad/README.md) | AI-Assisted Development |

---

## Overview

**Prismatic Deduction** provides a deterministic rule engine for logical reasoning over claim graphs. It implements pure functions for detecting contradictions, missing requirements, and implied relationships between claims.

## Key Features

| Feature | Description | Status |
|---------|-------------|--------|
| Claim Graph | Typed claims with confidence and scope | Implemented |
| Relation Types | implies, contradicts, requires | Implemented |
| Rule Engine | R1-R4 deterministic rules | Implemented |
| Findings | Categorized rule violations | Implemented |
| DIL Hooks | Decision Integrity Layer integration | Prepared |
| Lean4 Hooks | Formal verification integration | Prepared |

## Architecture

```
lib/prismatic_deduction/
├── claim.ex          # Claim data structure
├── relation.ex       # Relation types and validation
├── graph.ex          # Claim graph operations
├── rules.ex          # Deterministic rule engine
├── findings.ex       # Rule violation results
└── application.ex    # OTP Application
```

## Quick Start

### Building a Claim Graph

```elixir
alias PrismaticDeduction.{Graph, Claim, Relation}

# Create claims
claim_a = Claim.new("A", subject: "user", predicate: "is", object: "admin", confidence: 0.9)
claim_b = Claim.new("B", subject: "admin", predicate: "can", object: "delete", confidence: 0.85)

# Build graph
graph = Graph.new()
|> Graph.add_claim(claim_a)
|> Graph.add_claim(claim_b)
|> Graph.add_relation(Relation.implies("A", "B", weight: 0.8))
```

### Running Deduction Rules

```elixir
alias PrismaticDeduction.Rules

# Run all rules
findings = Rules.run(graph, min_confidence: 0.7, min_weight: 0.5)

# Check for contradictions
if length(findings.contradictions) > 0 do
  IO.puts("Found #{length(findings.contradictions)} contradictions")
end

# Check for missing requirements
for req <- findings.missing_requirements do
  IO.puts("Missing: #{req.missing_id} required by #{req.source_id}")
end
```

## Rule Definitions

| Rule | Name | Description |
|------|------|-------------|
| R1 | Implication Contradiction | A implies B, but ¬B exists |
| R2 | Direct Contradiction | A directly contradicts B |
| R3 | Missing Requirement | A requires B, but B is absent |
| R4 | Implied Missing | A implies B, but B is absent |

## Configuration

```elixir
# Rule options
opts = [
  min_confidence: 0.7,    # Minimum claim confidence
  min_weight: 0.5,        # Minimum relation weight
  scope_strict: false,    # Enforce strict scope compatibility
  enable_r1: true,        # Enable implication contradiction
  enable_r2: true,        # Enable direct contradiction
  enable_r3: true,        # Enable missing requirement
  enable_r4: true         # Enable implied missing
]

findings = Rules.run(graph, opts)
```

## Testing

```bash
# Run all tests
mix test

# Run with coverage
mix test --cover
```

## Dependencies

| Dependency | Purpose |
|------------|---------|
| None | Standalone pure-Elixir implementation |

## Evolution Architecture

This module is designed for future integration with:

- **Decision Integrity Layer (DIL)**: Findings as integrity violations
- **Lean4 Formal Verification**: Contradiction proof generation
- **Mycelial Evolution**: Growth opportunity identification

## AIAD Integration

### Related Agents

| Agent | Domain | Purpose |
|-------|--------|---------|
| [reasoning-specialist](../../.aiad/agents/reasoning-specialist.agent.md) | Logic | Claim reasoning |
| [verification-commander](../../.aiad/agents/verification-commander.agent.md) | Verification | Proof validation |

### Doctrine Compliance

- **NO MERCY, NO DOUBTS** - Deterministic, reproducible results
- **Pure Functions** - No side effects, full referential transparency
- **Evidence-Based** - All findings include severity and metadata

## License

Copyright (c) 2024 Prismatic Platform

---

| Navigation | Link |
|------------|------|
| Platform Documentation | [../../CLAUDE.md](../../CLAUDE.md) |
| Agent Registry | [../../.claude/AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md) |
| Command Registry | [../../.claude/COMMAND_REGISTRY.md](../../.claude/COMMAND_REGISTRY.md) |

---

**Built with Elixir/OTP** | **Pure Functional Logic** | **Deterministic Reasoning**
