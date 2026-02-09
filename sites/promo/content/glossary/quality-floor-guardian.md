+++
title = "Quality Floor Guardian"
weight = 51
[extra]
description = "Autonomous quality monitoring system preventing score regression"
category = "quality"
related_app = "prismatic-safety"
related_terms = ["quality-gates", "quality-dna", "quality-debt", "telemetry", "autoheal", "self-healing"]
+++

## Definition

The Quality Floor Guardian is an autonomous monitoring system that continuously tracks the platform's quality score and prevents regression below defined thresholds. It operates at four enforcement levels: OPTIMAL (100-99%, monitor only), WARNING (98-99%, alert and investigate), CRITICAL (95-98%, auto-evolution trigger), and EMERGENCY (below 95%, block commits and escalate).

## Context

Within the Prismatic Platform, the Quality Floor Guardian runs as part of `prismatic_safety` and monitors all quality domains via Telemetry events. It detects risk patterns including `length() > 0` anti-patterns, new `Process.sleep` calls, missing `@spec` annotations, and unsafe map access. The Guardian works alongside Quality DNA for cross-session continuity and the Predictive Pre-Commit system for regression prevention. Current platform quality score: 100/100 (OPTIMAL).

## See Also

- [Quality Gates](/glossary/quality-gates/) - Enforcement pipeline monitored by Guardian
- [Quality DNA](/glossary/quality-dna/) - Cross-session quality state persistence
- [Quality Debt](/glossary/quality-debt/) - Tracked and eliminated debt points
- [Telemetry](/glossary/telemetry/) - Event system powering Guardian monitoring
