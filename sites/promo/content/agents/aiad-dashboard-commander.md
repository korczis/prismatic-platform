+++
title = "aiad-dashboard-commander"
weight = 23
[extra]
domain = "domain"
level = "L3"
description = "Visual monitoring and real-time dashboard management for the AIAD agent ecosystem"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "no-mercy", "no-doubts", "otp", "hot-code-reload", "telemetry"]
domain_normalized = "general"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 400
quality_score = 62
+++

## Overview

The [AIAD](@/glossary/aiad.md) Dashboard Commander operates as an L3 [strategic command](@/glossary/strategic-command.md) agent providing visual monitoring and operational oversight for the entire AIAD agent ecosystem within the Prismatic Platform. This agent manages real-time dashboards that display agent health status, execution [metrics](@/glossary/metrics.md), quality gate compliance, and inter-agent communication patterns. Operators use these dashboards to maintain situational awareness across 400+ autonomous agents operating simultaneously.

Effective monitoring of an autonomous agent ecosystem requires more than simple uptime checks. The AIAD Dashboard Commander aggregates [telemetry](@/glossary/telemetry.md) data from every active agent, correlates execution patterns across domains, and surfaces anomalies that indicate emerging issues before they escalate into failures. The dashboards render through [Phoenix LiveView](@/glossary/phoenix-liveview.md), providing real-time updates without page refreshes, and support drill-down navigation from ecosystem-wide overviews to individual agent execution traces.

## Operational Domain

The Dashboard Commander operates across all AIAD domains, serving as the primary [observability](@/glossary/observability.md) interface for the agent ecosystem. It collects metrics from agent registries, execution pipelines, [quality gates](@/glossary/quality-gates.md), and the [mycelial network](@/glossary/mycelial-network.md) to present a unified operational picture. This cross-cutting visibility makes it essential for both routine monitoring and [incident response](@/glossary/incident-response.md) coordination.

## Key Capabilities

- **Real-time agent health monitoring** displaying status, uptime, and execution metrics for all registered agents with automatic anomaly highlighting when agents deviate from baseline performance
- **Cross-domain correlation views** that map relationships between agent executions, showing how triggers in one domain propagate effects through the mycelial network to other domains
- **Quality gate compliance dashboards** tracking compilation warnings, test coverage, [Credo](@/glossary/credo.md) violations, and [Dialyzer](@/glossary/dialyzer.md) results across all platform applications in real-time
- **Historical trend analysis** with configurable time windows that reveal performance degradation patterns, quality drift, and resource utilization trends across evolution generations
- **Incident response coordination** providing focused views during crisis situations that filter noise and highlight only the agents and metrics relevant to the current incident

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [aiad-hot-reload-coordinator](@/agents/aiad-hot-reload-coordinator.md) | Reload Monitor | Displays hot reload events and validates post-reload agent health |
| [alert-management-specialist](@/agents/alert-management-specialist.md) | Alert Visualizer | Renders alert timelines and escalation status on monitoring dashboards |
| [aiad-verification-engine](@/agents/aiad-verification-engine.md) | Verification Display | Shows verification results and specification compliance status |

## Enforcement

All dashboard operations are governed by the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Dashboard data must reflect actual system state with no smoothing or averaging that could mask problems. Stale data indicators activate automatically when telemetry feeds lag beyond acceptable thresholds. No dashboard view may suppress error states, and all critical metric breaches trigger visual alerts that persist until the underlying condition is acknowledged and resolved.
