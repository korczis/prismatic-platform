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

Deduction is built around three inference engines sharing a common knowledge base. The **Forward Chainer** is an event-driven [GenServer](@/glossary/genserver.md) that reacts to new facts arriving in the knowledge base, applying matching rules and asserting derived conclusions. The **Backward Chainer** accepts goal queries and searches the rule space using depth-first search with configurable depth limits and cycle detection. The **Abductive Reasoner** inverts the rule set, taking an observation and searching for fact combinations that would explain it via the existing rules.

The knowledge base is stored in [ETS](@/glossary/ets.md) for fast [pattern matching](@/glossary/pattern-matching.md), with persistent snapshots to [PostgreSQL](@/glossary/postgresql.md) for durability. Rule definitions use an [Elixir](@/glossary/elixir.md) DSL that compiles to an internal representation compatible with the [Prismatic Logic Prolog](@/apps/prismatic-logic-prolog.md) engine for complex queries.

## Key Features

### Inference Engines
- Forward chaining for proactive conclusion generation triggered by new fact arrival
- Backward chaining for goal-directed reasoning with depth-limited search and cycle detection
- Abductive reasoning for hypothesis generation ranked by explanation simplicity and evidence support
- Temporal logic for time-aware inference respecting fact validity windows and temporal ordering

### Knowledge Rules
- Declarative rule definitions in an Elixir DSL with compile-time validation
- Rule priority and conflict resolution using specificity ordering and explicit priority annotations
- Explanation generation producing human-readable derivation chains for every conclusion
- Rule provenance tracking linking each rule to its author, version, and domain context

### Integration
- [NABLA](@/glossary/nabla-infinity.md) axiom-compliant inference enforcing [signal plurality](@/glossary/signal-plurality.md) and provenance on all conclusions
- [Knowledge graph](@/glossary/knowledge-graph.md) traversal for premises using [KuzuDB](@/glossary/kuzudb.md) entity relationships as facts
- Confidence propagation through deduction chains with configurable attenuation per inference step
- Prolog-compatible rule import from [Prismatic Logic Prolog](@/apps/prismatic-logic-prolog.md) knowledge bases

## Usage

```elixir
# Define rules using the Elixir DSL
PrismaticDeduction.define_rules(:risk_assessment, [
  rule(:high_risk_entity,
    when: [sanctions_match(:entity, _), active_insolvency(:entity)],
    then: high_risk(:entity),
    confidence: 0.95),

  rule(:shell_company_indicator,
    when: [registered_address_shared(:entity, :other, _count),
           _count > 10,
           recent_registration(:entity)],
    then: shell_company_suspect(:entity),
    confidence: 0.80)
])

# Forward chaining from known facts
{:ok, conclusions} = PrismaticDeduction.forward_chain(
  facts: known_facts,
  rules: :risk_assessment,
  max_depth: 5)
# => [%Conclusion{claim: {:high_risk, "entity_123"}, confidence: 0.95, chain: [...]}, ...]

# Generate hypotheses for an anomaly
{:ok, hypotheses} = PrismaticDeduction.abduce(
  observation: {:unusual_transfer, "entity_456", amount: 5_000_000},
  knowledge_base: :financial_rules,
  max_hypotheses: 5)

# Get human-readable explanation for a conclusion
{:ok, explanation} = PrismaticDeduction.explain(conclusion)
# => "entity_123 is high_risk because:
#      1. sanctions_match(entity_123, OFAC_list) [source: perimeter_scan_2026-01-15]
#      2. active_insolvency(entity_123) [source: czech_registry_2026-01-20]
#      3. Rule :high_risk_entity applied (confidence: 0.95)"
```

## Integration Points

Deduction serves as the central reasoning engine for the platform. It consumes facts from [Prismatic Perimeter](@/apps/prismatic-perimeter.md) security findings, [Prismatic Property Intelligence](@/apps/prismatic-property-intelligence.md) ownership data, and [Prismatic Influence](@/apps/prismatic-influence.md) credibility assessments. Conclusions feed into [Prismatic Narrative](@/apps/prismatic-narrative.md) for report generation and [Prismatic CER](@/apps/prismatic-cer.md) as compliance evidence. The [Prismatic Logic Prolog](@/apps/prismatic-logic-prolog.md) engine provides the underlying logic programming capability for complex rule evaluation.

## Related Components

- [Prismatic Logic Prolog](@/apps/prismatic-logic-prolog.md) -- Logic programming backend for complex rule evaluation
- [Prismatic Narrative](@/apps/prismatic-narrative.md) -- Renders deduction explanations as human-readable reports
- [Prismatic CER](@/apps/prismatic-cer.md) -- Stores deduction conclusions as compliance evidence
- [Prismatic Perimeter](@/apps/prismatic-perimeter.md) -- Security findings consumed as facts for inference

## Related Agents

- [Evidence Enforcement Agent](@/agents/evidence-enforcement-agent.md) -- Ensures deduction conclusions carry complete explanation chains
- [Evolution Orchestrator Supreme](@/agents/evolution-orchestrator-supreme.md) -- Drives evolution of deduction rule sets based on accuracy metrics
- [Cross-Pollination Specialist](@/agents/cross-pollination-specialist.md) -- Transfers reasoning patterns across intelligence domains

## Related Capabilities

- [NABLA Axioms](@/capabilities/nabla-axioms.md) -- Provenance mandatory axiom enforced on all deduction conclusions
- [Trinity Gate](@/capabilities/trinity-gate.md) -- Formal verification of logical consistency in deduction chains
- [Multi-Paradigm Solving](@/capabilities/multi-paradigm-solving.md) -- Forward, backward, and abductive reasoning paradigms unified
