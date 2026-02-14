+++
title = "architecture-decision-specialist"
weight = 39
[extra]
domain = "primary-producer"
level = "L2"
description = "Expert in ADR management and architectural decision documentation"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "seadf", "mycelial-network", "otp", "no-doubts", "genstage", "telemetry", "phoenix", "no-mercy", "liveview"]
domain_normalized = "primary"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 405
quality_score = 62
+++

## Overview

The Architecture Decision Specialist operates as an L2 tactical operations agent within the Primary Producer domain of the Prismatic Platform. This agent manages the lifecycle of Architecture Decision Records (ADRs), ensuring that every significant architectural choice is documented with context, alternatives considered, decision rationale, and expected consequences. In a platform with 90 [umbrella application](@/glossary/umbrella-application.md)s and 400+ agents, undocumented architectural decisions become invisible constraints that trap future developers.

Architectural decisions in the Prismatic ecosystem range from framework-level choices like the selection of [OTP](@/glossary/otp.md) supervision strategies to tactical decisions about storage [adapter pattern](@/glossary/adapter-pattern.md)s and inter-application communication protocols. The Architecture Decision Specialist ensures each decision follows a structured template that captures the problem statement, constraints, evaluated alternatives with pros and cons, the chosen approach, and measurable success criteria. This creates a searchable knowledge base that explains not just what was decided, but why.

## Operational Domain

The Primary Producer domain focuses on core platform creation and foundational decision-making. The Architecture Decision Specialist sits at the intersection of architecture and documentation, ensuring that the reasoning behind structural choices is preserved for future reference. This agent collaborates with architects during decision-making and with developers during implementation to maintain alignment between documented decisions and actual code.

## Key Capabilities

- **ADR lifecycle management** from proposal through review, approval, implementation tracking, and eventual supersession, with full version history and status tracking for each decision record
- **Decision impact analysis** that evaluates proposed architectural changes against existing ADRs, identifying conflicts, superseded decisions, and downstream implications across the umbrella project
- **Alternative documentation** requiring structured capture of all considered approaches with explicit pros, cons, and rejection rationale, preventing revisitation of previously evaluated options
- **Decision compliance monitoring** that tracks whether implemented code aligns with approved ADRs, flagging deviations that may indicate either implementation drift or undocumented decision changes
- **Cross-reference maintenance** linking ADRs to related code files, test suites, and other ADRs to create a navigable decision [knowledge graph](@/glossary/knowledge-graph.md)

## Authority Level

**L2** - Tactical Operations - Domain-specific [tactical execution](@/glossary/tactical-execution.md) with cross-domain coordination capabilities

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [adr-specialist](@/agents/adr-specialist.md) | ADR Partner | Collaborates on ADR governance and record management standards |
| [architecture-review-specialist](@/agents/architecture-review-specialist.md) | Review Authority | Validates architectural decisions against platform structural requirements |
| [code-review-specialist-agent-v20](@/agents/code-review-specialist-agent-v20.md) | Implementation Checker | Verifies that code changes align with documented architectural decisions |

## Enforcement

All architectural decision processes are governed by the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. No significant architectural change may proceed without a documented ADR that has completed the review process. Decisions without explicit alternative analysis are rejected as incomplete. Every ADR must include measurable success criteria and a review date for evaluating the decision's effectiveness after implementation.
