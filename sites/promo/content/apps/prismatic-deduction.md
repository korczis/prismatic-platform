+++
title = "Prismatic Deduction"
weight = 50
[extra]
icon = "light-bulb"
color = "yellow"
description = "Logical deduction engine for automated reasoning and inference"
category = "Intelligence"
files = "140"
status = "Development"
+++

## Overview

Prismatic Deduction provides automated logical reasoning capabilities for deriving new conclusions from existing knowledge. It implements forward and backward chaining [inference](@/glossary/inference.md), rule-based deduction, and abductive reasoning to discover hidden relationships and generate hypotheses from [OSINT](@/glossary/osint.md) data. In intelligence analysis, the most valuable insights are often not directly observed but rather deduced from the intersection of multiple data points -- Deduction automates this process at scale.

The module operates on a knowledge base of facts (observed data) and rules (domain expertise encoded as logical implications). Forward chaining proactively applies rules to known facts to discover everything that can be concluded, surfacing connections that analysts might miss. Backward chaining works in reverse, starting from a hypothesis and searching for supporting evidence. Abductive reasoning generates the most likely explanations for observed anomalies, producing ranked hypotheses that guide further investigation.

Every conclusion produced by Deduction carries a full explanation chain -- the sequence of rules and facts that led to it. This is not merely a debugging convenience; it is a [NABLA](@/glossary/nabla-infinity.md) framework requirement. The provenance axiom mandates that all beliefs in the platform be traceable to their origins. Deduction enforces this by construction: no conclusion exists without a derivation path.

## Architecture

Deduction is built around three inference engines sharing a common knowledge base.

```
Facts (ETS) + Rules (DSL) --> Forward Chainer (event-driven)
                          --> Backward Chainer (goal-directed)
                          --> Abductive Reasoner (hypothesis generation)
                                    |
                          Explanation Chain Generator
                                    |
                          Confidence Propagation (NABLA)
                                    |
                          Structured Conclusions
```

The Forward Chainer is an event-driven [GenServer](@/glossary/genserver.md) that reacts to new facts arriving in the knowledge base, applying matching rules and asserting derived conclusions. The Backward Chainer accepts goal queries and searches the rule space using depth-first search with configurable depth limits and cycle detection. The Abductive Reasoner inverts the rule set, taking an observation and searching for fact combinations that would explain it.

The knowledge base is stored in [ETS](@/glossary/ets.md) for fast [pattern matching](@/glossary/pattern-matching.md), with persistent snapshots to [PostgreSQL](@/glossary/postgresql.md) for durability. Rule definitions use an [Elixir](@/glossary/elixir.md) DSL that compiles to an internal representation compatible with the [Prismatic Logic Prolog](/apps/prismatic-logic-prolog/) engine.

## Key Modules

| Module | Responsibility |
|--------|----------------|
| `PrismaticDeduction` | Public facade: `forward_chain/1`, `backward_chain/1`, `abduce/1`, `explain/1` |
| `PrismaticDeduction.Application` | OTP application entry point |
| `PrismaticDeduction.Server` | GenServer managing knowledge base state and inference coordination |
| `PrismaticDeduction.Rules` | Rule definition DSL with compile-time validation |
| `PrismaticDeduction.Claim` | Claim data structure with confidence and explanation chain |
| `PrismaticDeduction.Findings` | Finding aggregation and deduplication |
| `PrismaticDeduction.Graph` | Graph-based knowledge representation for rule traversal |
| `PrismaticDeduction.Storage` | Knowledge base persistence to PostgreSQL |
| `PrismaticDeduction.Stream` | Stream-based fact processing for large knowledge bases |
| `PrismaticDeduction.Adapter` | Adapter interface for external knowledge sources |
| `PrismaticDeduction.BlackboardAdapter` | Integration with Prismatic Blackboard for multi-agent reasoning |
| `PrismaticDeduction.Logic` | Core logic engine implementation |
| `PrismaticDeduction.Prolog` | Prolog-compatible rule import and execution |
| `PrismaticDeduction.Lean4` | Lean4 formal verification of deduction chains |
| `PrismaticDeduction.Dil` | Deduction Intermediate Language for rule compilation |

## Configuration

```elixir
config :prismatic_deduction,
  knowledge_base_backend: :ets,
  persistence_backend: :postgresql,
  max_forward_chain_depth: 10,
  max_backward_chain_depth: 20,
  confidence_attenuation: 0.95,
  cycle_detection: true,
  explanation_generation: true,
  prolog_compatibility: true
```

Configuration controls the maximum depth for forward and backward chaining to prevent infinite loops, confidence attenuation factor per inference step (each hop reduces confidence by the configured factor), cycle detection to prevent circular reasoning, and whether full explanation chains are generated for every conclusion.

## API Reference

```elixir
# Define rules using the Elixir DSL
PrismaticDeduction.define_rules(:risk_assessment, [
  rule(:high_risk_entity,
    when: [sanctions_match(:entity, _), active_insolvency(:entity)],
    then: high_risk(:entity),
    confidence: 0.95),

  rule(:shell_company_indicator,
    when: [registered_address_shared(:entity, :other, _count),
           _count > 10, recent_registration(:entity)],
    then: shell_company_suspect(:entity),
    confidence: 0.80)
])

# Forward chaining from known facts
{:ok, conclusions} = PrismaticDeduction.forward_chain(
  facts: known_facts, rules: :risk_assessment, max_depth: 5)

# Generate hypotheses for an anomaly
{:ok, hypotheses} = PrismaticDeduction.abduce(
  observation: {:unusual_transfer, "entity_456", amount: 5_000_000},
  knowledge_base: :financial_rules, max_hypotheses: 5)

# Get human-readable explanation for a conclusion
{:ok, explanation} = PrismaticDeduction.explain(conclusion)
```

## Testing

Forward chaining tests verify correct conclusion derivation from known fact/rule combinations. Backward chaining tests verify goal-directed search with cycle detection. Abductive reasoning tests verify hypothesis ranking by simplicity and evidence support.

Property-based tests generate random rule sets and fact bases to verify that the inference engines terminate, produce consistent results, and that confidence attenuation is monotonically decreasing through deduction chains. Explanation chain tests verify that every conclusion is traceable to its premises.

## Integration Points

| Application | Relationship |
|-------------|--------------|
| [Prismatic Perimeter](/apps/prismatic-perimeter/) | Security findings consumed as facts for inference |
| [Prismatic Property Intelligence](/apps/prismatic-property-intelligence/) | Ownership data as inference premises |
| [Prismatic Influence](/apps/prismatic-influence/) | Credibility assessments as fact inputs |
| [Prismatic Narrative](/apps/prismatic-narrative/) | Report generation from deduction explanations |
| [Prismatic CER](/apps/prismatic-cer/) | Deduction conclusions as compliance evidence |
| [Prismatic Logic Prolog](/apps/prismatic-logic-prolog/) | Logic programming backend for complex rule evaluation |
| [Prismatic Blackboard](/apps/prismatic-blackboard/) | Multi-agent collaborative reasoning integration |

## NABLA Compliance

Deduction is one of the most NABLA-critical modules in the platform, as it generates derived beliefs that must carry full provenance.

| NABLA Axiom | Deduction Enforcement | Implementation |
|-------------|---------------------|----------------|
| Provenance Mandatory | Every conclusion carries a complete explanation chain | Derivation path from premises through rules to conclusion |
| Signal Plurality | Multiple independent rules must converge for high confidence | Multi-rule corroboration required for critical conclusions |
| Contradiction Preservation | Conflicting conclusions preserved with both derivation chains | Contradiction detection triggers investigation rather than resolution |
| Time Decay | Fact validity windows respected in temporal reasoning | Temporal logic operators enforce fact freshness |
| Unknown Valid | Insufficient evidence produces explicit "unknown" state | Backward chaining terminates with uncertainty when evidence is missing |

## Performance

| Operation | Latency | Notes |
|-----------|---------|-------|
| Forward chain (100 facts, 50 rules) | 10-50ms | Depends on rule matching complexity |
| Backward chain (single goal) | 5-100ms | Depends on search depth |
| Abductive reasoning | 50-500ms | Depends on hypothesis space size |
| Explanation generation | < 5ms | Chain traversal after conclusion |

[Telemetry](@/glossary/telemetry.md) events: `[:prismatic, :deduction, :forward_chain]`, `[:prismatic, :deduction, :conclusion_derived]`.

## Related Resources

- [Prismatic Logic Prolog](/apps/prismatic-logic-prolog/) -- Logic programming backend
- [Prismatic Narrative](/apps/prismatic-narrative/) -- Human-readable report generation
- [Prismatic CER](/apps/prismatic-cer/) -- Compliance evidence storage
- [Evidence Enforcement Agent](@/agents/evidence-enforcement-agent.md) -- Ensures complete explanation chains
- [Evolution Orchestrator Supreme](@/agents/evolution-orchestrator-supreme.md) -- Drives rule set evolution
- [Cross-Pollination Specialist](@/agents/cross-pollination-specialist.md) -- Transfers reasoning patterns across domains
- [NABLA Axioms](@/capabilities/nabla-axioms.md) -- Provenance mandatory axiom on all conclusions
- [Trinity Gate](@/capabilities/trinity-gate.md) -- Formal verification of logical consistency
- [Multi-Paradigm Solving](@/capabilities/multi-paradigm-solving.md) -- Forward, backward, and abductive reasoning unified
