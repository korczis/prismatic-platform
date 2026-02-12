+++
title = "Quality DNA"
weight = 52
[extra]
description = "Cross-session quality state persistence for continuous improvement tracking"
category = "quality"
related_terms = ["quality-floor-guardian", "quality-gates", "quality-debt", "autoevolve", "seadf"]
+++

## Definition

Quality DNA is a persistence mechanism that maintains the platform's quality state across sessions, enabling continuous tracking of improvement trends, regression patterns, and quality domain health over time. Stored in `.claude/quality-dna/current-state.json`, it records quality scores, domain statuses, elimination history, and evolution metadata for every application in the umbrella.

## Context in Prismatic

Within the Prismatic Platform, Quality DNA ensures that quality improvements are never lost between development sessions. Each session loads the previous quality state, applies changes, and persists the updated state. This enables trend analysis (tracking the path from initial quality to 100/100), regression detection (identifying domains that previously failed), and strategic prioritization (focusing on domains closest to failure thresholds). All 99 umbrella apps have Quality DNA records.

## Key Characteristics

- **Cross-Session Persistence**: Quality state survives session boundaries through JSON-based storage
- **Trend Analysis**: Tracks quality improvement trajectories and regression patterns over time
- **Per-App Tracking**: Each of the 99 umbrella applications maintains its own quality DNA record
- **Evolution Integration**: Works with AutoEvolve and SEADF for data-driven improvement prioritization

## Related Terms

- [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) - Real-time monitoring consuming DNA data
- [Quality Gates](@/glossary/quality-gates.md) - Enforcement pipeline producing DNA state updates
- [Quality Debt](@/glossary/quality-debt.md) - Tracked and eliminated via DNA history
- [SEADF](@/glossary/seadf.md) - Evolution framework using DNA for improvement decisions
- [Mycelial Network](@/glossary/mycelial-network.md) - Pattern propagation guided by DNA insights

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
