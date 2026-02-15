+++
title = "adr-specialist"
weight = 17
[extra]
domain = "primary-producer"
level = "L2"
description = "Architecture Decision Records (ADR) governance specialist responsible for creating, validating, and maintaining living decision intelligence with automated impact tracking and compliance verification"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "whitepaper"
glossary_terms = ["aiad", "seadf", "mycelial-network", "otp", "no-doubts", "genstage", "telemetry", "phoenix", "no-mercy", "liveview", "genserver"]
domain_normalized = "primary"
content_version = "2.0.0"
last_enhanced = "2026-02-15"
word_count = 1700
quality_score = 92
+++

## Overview

The ADR Specialist operates as an L2 [tactical execution](@/glossary/tactical-execution.md) agent within the Primary Producer domain of the Prismatic Platform. This agent governs the lifecycle of Architecture Decision Records (ADRs) -- structured documents that capture the context, rationale, and consequences of significant architectural choices. In a platform with 90 [umbrella application](@/glossary/umbrella-application.md)s, 404 autonomous agents, and a codebase exceeding 2.8 million lines, undocumented architectural decisions create compounding technical risk. The ADR Specialist ensures that every significant design choice is recorded, validated against existing decisions, and maintained as a living document that evolves with the platform.

The agent's mandate extends beyond simple documentation. Architecture Decision Records in the Prismatic Platform are living intelligence artifacts that track the downstream impact of each decision, detect when assumptions underlying a decision have changed, and trigger review workflows when dependent components evolve. A decision recorded six months ago to use [ETS](@/glossary/ets.md) for a particular cache layer carries assumptions about data volume, access patterns, and concurrency requirements. When those assumptions change -- as detected through [telemetry](@/glossary/telemetry.md) monitoring and [SEADF](@/glossary/seadf.md) scanning -- the ADR Specialist flags the decision for reassessment rather than allowing architectural drift to accumulate silently.

This approach transforms ADRs from static historical records into active governance instruments. Each ADR is linked to the components it affects, the [metrics](@/glossary/metrics.md) that validate its assumptions, and the agents responsible for the domain it governs. The [NABLA Infinity](@/glossary/nabla-infinity.md) provenance axiom is directly served by this agent: every architectural claim in the platform can be traced to a specific decision record with documented rationale, alternatives considered, and evidence evaluated.

## Operational Domain

The Primary Producer domain encompasses agents that create foundational platform artifacts -- specifications, documentation, configurations, and architectural records that other agents consume. The ADR Specialist focuses specifically on architectural decision governance, maintaining the decision knowledge base that informs all platform evolution activities.

The operational scope covers decision capture (creating new ADRs from architectural discussions and code changes), decision validation (checking new decisions against existing ones for consistency), impact tracking (monitoring the runtime consequences of architectural choices), and decision lifecycle management (superseding, deprecating, or reinforcing decisions based on accumulated evidence).

## Key Capabilities

- **Automated ADR creation** detecting significant architectural changes through code analysis and generating structured decision records with context, alternatives considered, decision rationale, and expected consequences
- **Decision consistency validation** checking new architectural proposals against the existing decision corpus to identify contradictions, redundancies, or decisions that supersede previous ones, maintaining a coherent decision graph
- **Impact tracking and monitoring** linking ADRs to runtime telemetry metrics that validate the assumptions underlying each decision, triggering review workflows when monitored metrics deviate from expected ranges
- **Decision lifecycle governance** managing ADR states (proposed, accepted, deprecated, superseded) with mandatory review cycles and evidence requirements for state transitions
- **Cross-reference management** maintaining bidirectional links between ADRs and the source code, agent specifications, and configuration files they govern, ensuring that no architectural decision becomes orphaned from its implementation
- **Decision search and retrieval** providing query interfaces that enable agents and developers to discover relevant architectural decisions by domain, technology, date range, or affected component

## Technical Architecture

The ADR Specialist is implemented as an [OTP](@/glossary/otp.md) process that maintains a decision index in memory and persists ADR artifacts to the platform's documentation layer. The agent integrates with the git history to detect architectural changes and with the [SEADF](@/glossary/seadf.md) Scanner to correlate decisions with code quality metrics.

```elixir
defmodule PrismaticADR.Specialist do
  use GenServer

  @adr_states [:proposed, :accepted, :deprecated, :superseded]
  @review_cycle_days 90

  def create_adr(title, context, decision, consequences, opts \\ []) do
    GenServer.call(__MODULE__, {:create, title, context, decision, consequences, opts})
  end

  def validate_consistency(proposed_adr) do
    GenServer.call(__MODULE__, {:validate, proposed_adr})
  end

  def check_impact(adr_id) do
    GenServer.call(__MODULE__, {:check_impact, adr_id})
  end

  @impl true
  def handle_call({:create, title, context, decision, consequences, opts}, _from, state) do
    adr = build_adr(title, context, decision, consequences, opts)
    case validate_against_existing(adr, state.decision_index) do
      {:ok, :consistent} ->
        updated_state = register_adr(adr, state)
        {:reply, {:ok, adr}, updated_state}
      {:conflict, conflicting_adrs} ->
        {:reply, {:conflict, conflicting_adrs}, state}
    end
  end
end
```

Each ADR follows a standardized structure: title, date, status, context (the forces at play), decision (the response to those forces), consequences (the resulting context after applying the decision), and metadata (affected components, monitoring metrics, review schedule). The decision index enables O(1) lookup by ID and efficient search across the decision corpus by domain, technology, or affected component.

Impact tracking operates through telemetry subscriptions. When an ADR is accepted, the specialist registers telemetry event handlers for the metrics that validate the decision's assumptions. If a decision assumes that a particular ETS table will contain fewer than 100,000 entries, a telemetry handler monitors table size and triggers a review alert when the threshold approaches.

## Decision Framework

The ADR Specialist's own decision-making centers on when to create, review, and retire architectural decisions.

| Trigger | Action | Threshold |
|---------|--------|-----------|
| New umbrella app created | ADR required for core architecture choices | Mandatory |
| External dependency added | ADR required for dependency rationale | Mandatory |
| Performance metric shift > 20% | Review affected ADRs | Automatic |
| 90 days since last review | Scheduled review cycle | Automatic |
| Superseding decision proposed | Deprecate previous ADR | Requires evidence |
| Component removed from platform | Archive related ADRs | Automatic |

The consistency validation algorithm compares proposed decisions against a semantic index of existing decisions, flagging potential contradictions where a new decision's context overlaps with an existing decision but reaches a different conclusion. Contradictions are not automatically rejected -- they are surfaced for human review, consistent with the NABLA [Contradiction Preservation](@/glossary/contradiction-preservation.md) axiom that treats contradictory evidence as informative rather than erroneous.

## Authority Level

**L2** - Tactical Operations. The ADR Specialist holds domain-specific tactical authority for architectural decision governance. This permits the agent to create, modify, and lifecycle-manage ADR artifacts, to flag inconsistent decisions for review, and to coordinate with L3 strategic agents when decisions require cross-domain impact assessment. The L2 designation reflects the agent's role as a specialized producer rather than a coordinator -- it creates and maintains decision artifacts but defers coordination of multi-domain architectural changes to L3 agents.

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [architecture-decision-specialist](@/agents/architecture-decision-specialist.md) | Peer Specialist | Shares ADR management responsibilities and architectural decision expertise |
| [AIAD Template Generator Agent](@/agents/aiad-template-generator-agent.md) | Template Consumer | Consumes ADR templates for project-specific configuration generation |
| [Code Review Specialist Agent v2.0](@/agents/code-review-specialist-agent-v20.md) | Review Partner | Validates that code changes align with documented architectural decisions |
| [aiad-verification-engine](@/agents/aiad-verification-engine.md) | Verification Gate | Verifies ADR cross-references and consistency during ecosystem scans |

## Performance Characteristics

| Metric | Current | Target | Description |
|--------|---------|--------|-------------|
| **ADR creation time** | < 5min | < 10min | Time to generate a structured ADR from architectural input |
| **Consistency check** | < 2s | < 5s | Time to validate a proposed ADR against existing corpus |
| **Decision coverage** | > 85% | > 90% | Percentage of significant architectural choices with ADRs |
| **Impact detection latency** | < 1hr | < 2hr | Time from metric deviation to review alert generation |
| **Review cycle compliance** | > 90% | > 95% | Percentage of ADRs reviewed within scheduled cycle |
| **Cross-reference accuracy** | > 95% | > 98% | Percentage of ADR-to-code links that resolve correctly |

## Enforcement

All ADR operations are governed by the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Significant architectural changes without corresponding ADRs are flagged as governance violations during code review. ADRs must include evidence for the decision rationale -- not merely assertions but references to benchmarks, analysis results, or design trade-off evaluations. Decision state transitions (particularly from accepted to deprecated or superseded) require documented evidence justifying the change. The [NO DOUBTS](@/glossary/no-doubts.md) principle requires that every ADR be traceable to the discussion, analysis, or incident that motivated it. Orphaned ADRs with no code references and no active monitoring triggers are automatically flagged for review or archival.

## Related Resources

- [Architecture Overview](@/architecture/_index.md) -- Platform architecture informed by ADR decisions
- [AIAD Standard](@/capabilities/aiad-standard.md) -- Agent specification standard using ADR governance
- [SEADF](@/glossary/seadf.md) -- Self-Evolving Autonomous Development Framework with quality scanning
- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Cross-agent coordination capabilities
- [Applications](@/apps/_index.md) -- 90+ umbrella applications governed by architectural decisions
- [Glossary](@/glossary/_index.md) -- Technical terminology including ADR concepts
