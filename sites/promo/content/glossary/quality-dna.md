+++
title = "Quality DNA"
weight = 52
[extra]
description = "Cross-session quality state persistence for continuous improvement tracking"
category = "quality"
related_terms = ["quality-floor-guardian", "quality-gates", "quality-debt", "autoevolve"]
+++

## Definition

Quality DNA is a persistence mechanism that maintains the platform's quality state across sessions, enabling continuous tracking of improvement trends, regression patterns, and quality domain health over time. Stored in `.claude/quality-dna/current-state.json`, it records quality scores, domain statuses, elimination history, and evolution metadata.

## Context

Within the Prismatic Platform, Quality DNA ensures that quality improvements are never lost between development sessions. Each session loads the previous quality state, applies changes, and persists the updated state. This enables trend analysis (tracking the path from initial quality to 100/100), regression detection (identifying domains that previously failed), and strategic prioritization (focusing on domains closest to failure thresholds). Quality DNA works in concert with Quality Floor Guardian for monitoring and AutoEvolve for improvement.

## See Also

- [Quality Floor Guardian](/glossary/quality-floor-guardian/) - Real-time monitoring using DNA data
- [Quality Gates](/glossary/quality-gates/) - Enforcement pipeline producing DNA updates
- [AutoEvolve](/glossary/autoevolve/) - Autonomous improvement consuming DNA trends
- [Quality Debt](/glossary/quality-debt/) - Tracked and eliminated via DNA history
