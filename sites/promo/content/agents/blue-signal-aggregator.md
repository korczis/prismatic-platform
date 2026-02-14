+++
title = "blue-signal-aggregator"
weight = 58
[extra]
domain = "epistemic-defense"
level = "L2"
description = "All 28 signal types from 8 Blue Team categories"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["nabla-infinity", "trinity-gate", "3nl", "aiad", "color-teams", "lean4", "property-based-testing", "no-doubts", "telemetry", "no-mercy"]
domain_normalized = "epistemic"
content_version = "2.0.0"
last_enhanced = "2026-02-14"
word_count = 425
quality_score = 62
+++

## Overview

The Blue Signal Aggregator is an L2 tactical operations agent within the Epistemic Defense domain of the Prismatic Platform. This agent collects, correlates, and synthesizes all 28 signal types from 8 [Blue Team](@/glossary/blue-team.md) categories into unified defensive intelligence feeds. As the Blue Team's primary signal processing engine, it ensures that no individual signal is evaluated in isolation -- every defensive observation is contextualized against the full signal landscape to detect patterns invisible to single-signal analysis.

Signal aggregation in epistemic defense is fundamentally different from traditional security information and event management ([SIEM](@/glossary/siem.md)). The Blue Signal Aggregator operates under [NABLA Infinity](@/glossary/nabla-infinity.md) axioms, enforcing [Signal Plurality](@/glossary/signal-plurality.md) (minimum two independent signals for any belief), [Contradiction Preservation](@/glossary/contradiction-preservation.md) (conflicting signals are preserved for analysis, not discarded), and Source Independence (independently sourced signals carry higher weight). This epistemic rigor prevents false confidence in defensive posture and ensures that contradictory evidence receives proper investigation rather than suppression.

## Operational Domain

The agent operates within the Blue Team's signal processing pipeline, receiving raw signals from authentication monitoring, drift detection, configuration validation, and behavioral analysis subsystems. It performs cross-domain correlation to identify signal patterns that span multiple categories, detecting coordinated anomalies that individual category monitors would miss. Aggregated signals are forwarded to the Blue Commander for strategic defensive assessment.

## Key Capabilities

- **28-signal-type aggregation** processing authentication signals, behavioral signals, configuration signals, dependency signals, performance signals, and access pattern signals into correlated intelligence feeds
- **Cross-category correlation** detecting patterns that span multiple signal categories, identifying coordinated anomalies that single-category analysis would miss
- **NABLA plurality enforcement** ensuring that every defensive conclusion is supported by minimum two independent signal sources, blocking single-signal assertions
- **Contradiction detection and preservation** identifying conflicting signals across categories and preserving both sides for investigation rather than resolving prematurely
- **Temporal signal analysis** tracking signal patterns over time to detect slow-moving threats, gradual drift, and sub-threshold anomalies that evade point-in-time detection
- **Signal [confidence scoring](@/glossary/confidence-scoring.md)** assigning evidence-weighted confidence levels to aggregated findings based on source independence, signal strength, and corroboration depth

## Authority Level

**L2** - Tactical Operations - Signal processing and correlation with authority to flag anomalies, request investigation, and escalate contradictory signals to Blue Commander for strategic assessment.

## Coordination

| Agent | Relationship | Domain |
|-------|-------------|--------|
| [blue-commander](@/agents/blue-commander.md) | Reports aggregated signal intelligence for strategic defensive assessment | Epistemic Defense |
| [blue-auth-sentinel](@/agents/blue-auth-sentinel.md) | Receives authentication boundary signals for cross-category correlation | Epistemic Defense |
| [blue-drift-detector](@/agents/blue-drift-detector.md) | Receives drift detection signals for temporal pattern analysis | Epistemic Defense |

## Enforcement

The Blue Signal Aggregator operates under the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine with strict NABLA axiom compliance. No aggregated finding is reported without plurality verification from independent signal sources. Contradictions between signal categories are preserved with full provenance, never suppressed or averaged away. Signal processing pipelines are audited for completeness to ensure no signal type is silently dropped.
