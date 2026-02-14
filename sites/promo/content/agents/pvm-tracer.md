+++
title = "pvm-tracer"
weight = 325
[extra]
domain = "execution-intelligence"
level = "L3"
description = "Comprehensive real-time PVM execution monitoring"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["osint", "entity-resolution", "nabla-infinity", "trinity-gate", "aiad", "kuzudb", "postgresql", "no-doubts", "seadf", "pvm"]
domain_normalized = "intelligence"
content_version = "1.0.0"
last_enhanced = "2026-02-01"
word_count = 134
quality_score = 31
+++

## Overview

The [pvm](@/glossary/pvm.md)-tracer operates as an L3 [Strategic Command](@/glossary/strategic-command.md) authority within the Prismatic Platform's execution-intelligence domain, providing comprehensive [real-time monitoring](@/capabilities/real-time-monitoring.md) and tracing of the Prismatic Virtual Machine ([PVM](@/glossary/pvm.md)) execution environment. This agent captures and analyzes execution traces across all platform operations, recording function invocations, data transformations, decision points, and inter-agent coordination events. PVM tracing provides the [observability](@/glossary/observability.md) foundation that enables debugging, performance analysis, and behavioral verification across the platform's autonomous agent ecosystem.

Built on the [AIAD](@/glossary/aiad.md) standard, the pvm-tracer implements structured trace capture with full causal ordering -- every traced event carries a vector clock timestamp enabling precise reconstruction of execution sequences across concurrent processes. The agent applies the [NO DOUBTS](@/glossary/no-doubts.md) principle to trace analysis: execution behavior claims are derived exclusively from measured trace data, never from architectural assumptions. Trace data is stored in [PostgreSQL](@/glossary/postgresql.md) for long-term analysis and [KuzuDB](@/glossary/kuzudb.md) for graph-based execution flow queries.

## Operational Domain

The execution-intelligence domain encompasses real-time trace capture, trace storage and indexing, execution pattern analysis, and anomaly detection across all PVM-managed operations. The tracer monitors agent lifecycle events, pipeline stage transitions, data transformation operations, and [NABLA Infinity](@/glossary/nabla-infinity.md) epistemic state changes. Trace data volume is managed through configurable sampling rates and intelligent trace filtering that prioritizes high-value execution paths.

## Key Capabilities

- **Real-time execution tracing** -- Captures function-level execution traces with microsecond timestamps, argument snapshots, return values, and causal dependency links across concurrent operations
- **Execution graph construction** -- Builds directed acyclic graphs of execution flows from raw trace data, enabling visual and programmatic analysis of operation sequences and data dependencies
- **Anomaly detection** -- Identifies unusual execution patterns including unexpected code paths, abnormal latency distributions, and behavioral deviations from established execution baselines
- **Historical trace analysis** -- Queries archived trace data for post-incident investigation, regression analysis, and long-term execution pattern trend detection
- **[Autonomous operation](@/capabilities/autonomous-self-healing.md)** with adaptive trace sampling rates based on current system load and investigation priorities
- **[Telemetry integration](@/capabilities/telemetry-integration.md)** publishing trace summary [metrics](@/glossary/metrics.md) and anomaly detection alerts

## Authority Level

**L3** - Strategic Command - Multi-domain coordination with authority to enable tracing on any platform subsystem and access execution data across all applications.

## Command Interface

| Command | Description | Authority |
|---------|-------------|-----------|
| `/pvm trace` | Enable detailed tracing on specified subsystem or operation | L3+ |
| `/pvm analyze` | Run execution pattern analysis on captured trace data | L3+ |
| `/pvm replay` | Reconstruct execution sequence from archived trace data | L3+ |

## Coordination

| Agent | Relationship |
|-------|-------------|
| [performance-profiling-agent](@/agents/performance-profiling-agent.md) | Trace data provides execution context for profiling investigations |
| [service-mesh-specialist](@/agents/service-mesh-specialist.md) | [Distributed tracing](@/glossary/distributed-tracing.md) integrates with service mesh observability |
| [white-contract-validator](@/agents/white-contract-validator.md) | Execution traces verify that runtime behavior matches contract specifications |

## Enforcement

Trace data integrity is enforced under the [NO MERCY](@/glossary/no-mercy.md) doctrine. Trace records are immutable once captured, and causal ordering guarantees are maintained through vector clock validation. The [NABLA Infinity](@/glossary/nabla-infinity.md) provenance axiom applies to all trace-derived analysis: every behavioral claim references specific trace evidence with timestamps and execution context.
