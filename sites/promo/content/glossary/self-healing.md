+++
title = "Self-Healing"
weight = 8
[extra]
category = "architecture"
description = "Autonomous fault recovery system that detects, diagnoses, and corrects system issues without human intervention."
related_terms = ["seadf", "cascade", "quality-floor-guardian", "supervision-tree", "chaos-engineering"]
+++

## Definition

Self-Healing in the Prismatic Platform refers to autonomous systems that detect degradation or failure, diagnose root causes, and apply corrective actions without human intervention. This extends beyond OTP's basic supervisor restart strategy to include application-level healing: automatic quality debt elimination, configuration drift correction, dependency update resolution, and performance optimization.

Self-healing operates at multiple levels: process-level (OTP restarts), application-level (auto-evolution), and platform-level (ecosystem healing).

## Context in Prismatic

Self-healing is implemented through the SEADF Enhanced Healing subsystem, which defines 5 healing levels from simple process restarts to full ecosystem-wide correction. The `mix autoheal.cycle` command triggers a healing cycle that scans for quality regressions, applies CASCADE patterns, and validates the result. The Quality Floor Guardian monitors health continuously and triggers healing at CRITICAL and EMERGENCY thresholds, maintaining the platform's zero-QDP state autonomously.

## Key Characteristics

- **5 Healing Levels**: From process restart to ecosystem-wide correction
- **Autonomous Operation**: Detects and corrects issues without human intervention
- **Quality Integration**: Automatically eliminates QDP using CASCADE patterns
- **Continuous Monitoring**: Quality Floor Guardian triggers healing proactively

## Related Terms

- [SEADF](@/glossary/seadf.md) - Framework containing the healing subsystem
- [CASCADE](@/glossary/cascade.md) - Patterns applied during healing cycles
- [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) - Monitor triggering healing
- [Supervision Tree](@/glossary/supervision-tree.md) - OTP-level fault recovery

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
