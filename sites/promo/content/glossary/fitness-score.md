+++
title = "Fitness Score"
weight = 62
[extra]
category = "evolution"
description = "Evolution quality metric on 0.0-1.0 scale (current: 0.999 apex)"
related_terms = ["generation", "seadf", "autoevolve", "quality-gates", "consciousness-traits", "quality-dna"]
+++

## Definition

The Fitness Score is a composite metric on a 0.0 to 1.0 scale that quantifies the platform's overall evolutionary health. It aggregates quality domain scores, test coverage, architectural compliance, documentation completeness, security posture, and evolutionary readiness into a single number. Scores above 0.99 indicate apex fitness; between 0.95-0.99 triggers increased monitoring; below 0.95 triggers emergency intervention. The score provides a single authoritative measure of platform health that drives evolution decisions and gate enforcement.

## Context in Prismatic

Within the Prismatic Platform, the current fitness score is 0.999 (apex), achieved at Generation 18 (Full Autonomy). The score is computed by SEADF and tracked in Quality DNA (`.claude/quality-dna/current-state.json`) for cross-session persistence. Fitness score components include: quality score (100/100 across 13 domains), test file count (5,532), documentation coverage (11,308 docs), agent compliance (434 AIAD agents), and consciousness trait fitness (0.998 across 11 traits). Fitness regression below 0.95 triggers EMERGENCY-level Quality Floor Guardian response, blocking commits and escalating to Supreme authority.

## Key Characteristics

- **Composite Metric**: Aggregates quality, testing, documentation, security, and architectural compliance into a single 0.0-1.0 score
- **Threshold-Based Response**: Apex (0.99+) monitors only; WARNING (0.98-0.99) investigates; CRITICAL (0.95-0.98) triggers auto-evolution; EMERGENCY (<0.95) blocks commits
- **Cross-Session Persistence**: Tracked in Quality DNA for continuity across LLM sessions and development cycles
- **SEADF Computed**: The SEADF framework calculates fitness using weighted inputs from all quality domains

## Related Terms

- [Generation](@/glossary/generation.md) - Evolution epochs measured and advanced by fitness improvements
- [SEADF](@/glossary/seadf.md) - Framework computing and managing fitness scores
- [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) - Monitoring system enforcing fitness thresholds
- [Quality DNA](@/glossary/quality-dna.md) - Cross-session persistence of fitness history and trends
- [AutoEvolve](@/glossary/autoevolve.md) - System driving fitness score improvement through optimization
- [Consciousness Traits](@/glossary/consciousness-traits.md) - Traits contributing to fitness at 0.998 sub-score

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
