+++
title = "architecture-review-specialist"
weight = 40
[extra]
domain = "quality-assurance"
level = "L3"
description = "Deep structural analysis of platform architecture"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["qdp", "cascade", "no-mercy", "no-doubts", "trinity-gate", "aiad", "property-based-testing", "telemetry", "otp", "ets"]
domain_normalized = "quality"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 410
quality_score = 62
+++

## Overview

The Architecture Review Specialist operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Quality Assurance domain of the Prismatic Platform. This agent performs deep structural analysis of the platform's architecture, evaluating module dependencies, [supervision tree](@/glossary/supervision-tree.md) topology, process communication patterns, and domain boundary integrity. Every architectural change that affects the platform's structural properties passes through this agent's review pipeline before reaching production.

Architectural quality in a 90-application umbrella project demands continuous structural vigilance. The Architecture Review Specialist identifies anti-patterns such as circular dependencies between [umbrella application](@/glossary/umbrella-application.md)s, improper process topology that bypasses supervision trees, direct [ETS](@/glossary/ets.md) access from modules that should use storage adapters, and domain boundary violations where business logic leaks across application boundaries. This analysis goes beyond static code review to evaluate the runtime characteristics of the architecture under load.

## Operational Domain

The Quality Assurance domain ensures that all platform components meet the Prismatic Platform's quality standards across compilation, static analysis, test coverage, and architectural integrity. The Architecture Review Specialist focuses specifically on structural quality, ensuring that the platform's modular architecture remains clean, maintainable, and aligned with [OTP](@/glossary/otp.md) best practices as the codebase grows.

## Key Capabilities

- **Dependency graph analysis** that maps inter-application dependencies across the umbrella project, detecting circular references, unnecessary couplings, and opportunities for module extraction
- **Supervision tree topology review** ensuring every stateful process has proper supervision, restart strategies are correctly configured, and process hierarchies follow OTP conventions
- **Domain boundary validation** that verifies business logic stays within its designated umbrella application, identifying cross-domain leakage and suggesting proper API boundary placement
- **Pattern compliance checking** against established platform patterns including [CASCADE pattern](@/glossary/cascade-pattern.md)s, storage adapter contracts, and [GenServer](@/glossary/genserver.md) implementation standards
- **Architectural debt quantification** that measures structural quality [metrics](@/glossary/metrics.md) and tracks improvement trends across platform evolution generations

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [architecture-decision-specialist](@/agents/architecture-decision-specialist.md) | Decision Authority | Receives architectural decisions and validates structural impact |
| [code-review-specialist-agent-v20](@/agents/code-review-specialist-agent-v20.md) | Review Partner | Coordinates code-level review with architectural-level analysis |
| [cross-domain-quality-propagator](@/agents/cross-domain-quality-propagator.md) | Quality Propagator | Ensures architectural standards propagate across all domains |

## Enforcement

All architectural reviews are governed by the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Architectural anti-patterns identified during review must be resolved before merge. No circular dependency may be introduced between umbrella applications. Every new application must have a documented supervision tree and clearly defined domain boundaries. Architectural changes that degrade structural quality metrics are blocked at the quality gate with zero exceptions.
