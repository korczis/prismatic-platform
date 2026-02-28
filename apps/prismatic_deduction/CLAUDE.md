# CLAUDE.md - Prismatic Deduction

| Metadata | Value |
|----------|-------|
| App Name | prismatic_deduction |
| Version | 0.1.0 |
| Status | Production |
| Coverage | 98%+ |
| Tests | ~1203 |
| Source Files | 19 |
| Lines of Code | 9,071 |

---

## Overview

**Prismatic Deduction** is a deterministic, pure-functional rule engine for logical reasoning over claim graphs. This document provides development guidance for working with the deduction engine, including architecture details, integration points, testing strategies, and quality metrics.

The engine implements a subject-predicate-object claim model with typed relations (implies, contradicts, requires, supports), confidence levels, polarity, modality, and scope handling. Four deterministic rules (R1-R4) analyze claim graphs to detect contradictions and knowledge gaps.

---

## Architecture

| Module | Responsibility | Lines |
|--------|---------------|-------|
| `PrismaticDeduction` | Main public API for graph creation, claim/relation management, rule execution | 472 |
| `PrismaticDeduction.Adapter` | Protocol and behavior for external data conversion | 303 |
| `PrismaticDeduction.Application` | OTP Application supervisor startup | 41 |
| `PrismaticDeduction.BlackboardAdapter` | Blackboard memory frame integration for knowledge sharing | 795 |
| `PrismaticDeduction.Claim` | Typed claim struct with validation (id, subject, predicate, object, polarity, modality, confidence, scope) | 147 |
| `PrismaticDeduction.Findings` | Container for rule evaluation results (contradictions, missing_requirements, implied_missing) | 442 |
| `PrismaticDeduction.Graph` | Directed graph with claims as nodes and relations as edges, with inbound/outbound edge tracking | 219 |
| `PrismaticDeduction.Relation` | Relation struct with types (implies, contradicts, requires, supports) and weight | 145 |
| `PrismaticDeduction.Rules` | Deterministic R1-R4 rule engine with configurable thresholds | 361 |
| `PrismaticDeduction.Server` | GenServer for stateful deduction operations | 720 |
| `PrismaticDeduction.Storage` | Persistence via PrismaticStorageCore traits | 810 |
| `PrismaticDeduction.Stream` | Streaming deduction pipeline for large-scale processing | 638 |
| `PrismaticDeduction.Util` | Common utility functions | 300 |
| `PrismaticDeduction.Bridges.Lean4Bridge` | Bridge to Lean4 formal verification system | 674 |
| `PrismaticDeduction.Bridges.NablaBridge` | Bridge to NABLA epistemic framework | 698 |
| `PrismaticDeduction.DIL.Adapter` | Decision Integrity Layer adapter for integrity violations | 500 |
| `PrismaticDeduction.Lean4.TheoremGenerator` | Generates Lean4 theorem proofs from findings | 411 |
| `PrismaticDeduction.Logic.Modal` | Modal logic operators (necessity, possibility, contingency) | 475 |
| `PrismaticDeduction.Prolog.Exporter` | Exports claim graphs to Prolog knowledge base format | 448 |

---

## Development Guide

### Adding New Rules

1. Define rule function in `lib/prismatic_deduction/rules.ex`:

```elixir
@doc """
Rule R5: Custom Rule Description
"""
@spec rule_custom(Graph.t(), rule_options(), Findings.t()) :: Findings.t()
def rule_custom(%Graph{} = graph, opts, %Findings{} = findings) do
  # Implementation following existing R1-R4 pattern
  # 1. Filter relevant relations
  # 2. Apply threshold checks (min_confidence, min_weight)
  # 3. Build finding maps with type, source_id, reason, severity, rule, meta
  # 4. Return updated findings struct
end
```

2. Add enable option to `normalize_options/1`:

```elixir
defp normalize_options(opts) do
  Keyword.merge([
    # ... existing options ...
    enable_r5: true
  ], opts)
end
```

3. Wire rule into `run/2`:

```elixir
findings
|> maybe_apply_rule(graph, opts, :enable_r1, &rule_implication_contradiction/3)
# ... existing rules ...
|> maybe_apply_rule(graph, opts, :enable_r5, &rule_custom/3)
```

4. Add tests in `test/prismatic_deduction/rules_test.exs`

### Creating Adapters

Implement the `PrismaticDeduction.Adapter` behavior:

```elixir
defmodule MyAdapter do
  @behaviour PrismaticDeduction.Adapter

  @impl true
  def convert(data, graph) do
    # Convert external data to claims and relations
    # Return {:ok, {updated_graph, new_relations}} or {:error, reason}
  end

  @impl true
  def batch_convert(data_list, graph) do
    # Batch processing for efficiency
  end
end
```

### Extending Bridges

For new integration bridges (e.g., new formal verification system):

1. Create module in `lib/prismatic_deduction/bridges/`
2. Implement conversion functions for findings/claims
3. Add integration hooks in `Rules` module meta fields
4. Register in main API if needed

---

## Integration Points

| Integration | Module | Entry Point | Direction |
|-------------|--------|-------------|-----------|
| DIL | `DIL.Adapter` | `to_dil_violations/1` | Outbound |
| Lean4 | `Bridges.Lean4Bridge` | `generate_proofs/1` | Outbound |
| Lean4 | `Lean4.TheoremGenerator` | `generate_theorem/1` | Outbound |
| Prolog | `Prolog.Exporter` | `export_kb/1` | Outbound |
| NABLA | `Bridges.NablaBridge` | `to_epistemic_state/1` | Bidirectional |
| Blackboard | `BlackboardAdapter` | `to_frames/1`, `from_frames/1` | Bidirectional |
| Storage | `Storage` | `persist/2`, `load/1` | Bidirectional |

### Integration Patterns

```elixir
# DIL Integration
findings = Rules.run(graph)
dil_violations = PrismaticDeduction.DIL.Adapter.to_dil_violations(findings)

# Lean4 Proof Generation
proofs = PrismaticDeduction.Bridges.Lean4Bridge.generate_proofs(findings)

# Blackboard Frame Export
frames = PrismaticDeduction.BlackboardAdapter.to_frames(findings, session_id: "session_1")

# Prolog Export
prolog_kb = PrismaticDeduction.Prolog.Exporter.export_kb(graph)
```

---

## Testing Strategy

| Category | Count | Location | Description |
|----------|-------|----------|-------------|
| Unit | ~600 | `test/prismatic_deduction/*_test.exs` | Isolated module tests |
| Integration | ~300 | `test/prismatic_deduction/integration/*` | Cross-module interaction |
| Property | ~150 | `test/prismatic_deduction/property/*` | StreamData generators |
| E2E | ~100 | `test/prismatic_deduction/e2e/*` | Full pipeline tests |
| Benchee | ~50 | `test/prismatic_deduction/bench/*` | Performance benchmarks |

### Test Patterns

```elixir
# Unit test pattern
describe "Claim.new/1" do
  test "creates valid claim with required fields" do
    {:ok, claim} = Claim.new(%{
      id: "test",
      subject: :alice,
      predicate: :age,
      object: 25
    })
    assert claim.id == "test"
    assert claim.confidence == 1.0  # Default
  end

  test "rejects invalid confidence" do
    assert {:error, :invalid_confidence} = Claim.new(%{
      id: "test",
      subject: :alice,
      predicate: :age,
      object: 25,
      confidence: 1.5
    })
  end
end

# Property test pattern
property "claim confidence always in [0, 1]" do
  check all confidence <- float(min: 0.0, max: 1.0) do
    {:ok, claim} = Claim.new(%{
      id: "test",
      subject: :test,
      predicate: :test,
      object: :test,
      confidence: confidence
    })
    assert claim.confidence >= 0.0 and claim.confidence <= 1.0
  end
end
```

### Running Tests

```bash
# All tests
mix test

# With coverage
mix test --cover

# Specific category
mix test test/prismatic_deduction/rules_test.exs

# Property tests only
mix test --only property

# Integration tests
mix test test/prismatic_deduction/integration/
```

---

## Quality Metrics

| Metric | Target | Current | Status |
|--------|--------|---------|--------|
| Test Coverage | 95%+ | 98%+ | PASS |
| Dialyzer | 0 warnings | 0 | PASS |
| Credo | 0 issues | 0 | PASS |
| Compilation | 0 warnings | 0 | PASS |
| Typespec Coverage | 100% | 100% | PASS |

### Per-Module Coverage

| Module | Coverage |
|--------|----------|
| `PrismaticDeduction` | 98% |
| `Claim` | 100% |
| `Relation` | 100% |
| `Graph` | 100% |
| `Rules` | 98% |
| `Findings` | 98% |
| `Server` | 98% |
| `Storage` | 98% |
| `Stream` | 98% |
| `Bridges.*` | 98% |
| `DIL.Adapter` | 98% |
| `Logic.Modal` | 98% |
| `Prolog.Exporter` | 98% |

---

## Commands

| Command | Purpose |
|---------|---------|
| `/orchestrate` | Full development workflow orchestration |
| `/test` | Run test suite with coverage |
| `/fix` | Auto-fix quality issues |
| `/analyze` | Static analysis and quality check |
| `/refactor` | Guided refactoring assistance |

### Development Commands

```bash
# Compile with warnings as errors
mix compile --warnings-as-errors

# Run Dialyzer
mix dialyzer

# Run Credo
mix credo --strict

# Quality gates
mix quality.gates

# Format check
mix format --check-formatted
```

---

## Cross-References

### Related Apps

| App | Relationship |
|-----|--------------|
| `prismatic_storage_core` | Storage traits and protocols for persistence |
| `prismatic_blackboard` | Knowledge frame sharing and memory |
| `prismatic_dil` | Decision Integrity Layer for validation |
| `prismatic_nabla` | NABLA epistemic framework integration |
| `prismatic_lean4` | Lean4 formal verification system |

### AIAD Components

| Component | Path | Purpose |
|-----------|------|---------|
| reasoning-specialist | `.aiad/agents/reasoning-specialist.agent.md` | Claim reasoning |
| verification-commander | `.aiad/agents/verification-commander.agent.md` | Proof validation |
| elixir-architect | `.aiad/agents/elixir-architect.agent.md` | OTP design |

---

## Key Design Decisions

1. **Pure Functions**: All core logic is pure and deterministic for testability
2. **Immutable Data**: All data structures are immutable
3. **OTP Integration**: GenServer for stateful operations with proper supervision
4. **Configurable Rules**: All rules can be individually enabled/disabled
5. **Evolution Hooks**: Meta fields prepared for DIL, Lean4, and mycelial patterns
6. **Scope Isolation**: Claims respect scope boundaries for scenario isolation

---

## Common Pitfalls

1. **Claim IDs must be unique** - Duplicate IDs will overwrite existing claims
2. **Relations require existing claims** - Both from_id and to_id must exist in graph
3. **Self-referential relations rejected** - from_id cannot equal to_id
4. **Confidence range is [0.0, 1.0]** - Values outside this range are rejected
5. **Weight range is [0.0, 1.0]** - Relation weights must be in valid range

---

| Navigation | Link |
|------------|------|
| Platform Root | [../../CLAUDE.md](../../CLAUDE.md) |
| README | [README.md](README.md) |
| Agent Registry | [../../.claude/AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md) |
| Command Registry | [../../.claude/COMMAND_REGISTRY.md](../../.claude/COMMAND_REGISTRY.md) |
| AIAD Standard | [../../.aiad/README.md](../../.aiad/README.md) |

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
