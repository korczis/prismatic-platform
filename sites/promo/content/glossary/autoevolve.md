+++
title = "AutoEvolve"
weight = 60
[extra]
category = "evolution"
description = "Autonomous platform improvement system for continuous quality advancement"
related_terms = ["seadf", "autoheal", "generation", "fitness-score", "ollama", "cascade-pattern", "mix-task", "mycelial-network", "quality-dna"]
+++

## Definition

AutoEvolve is the autonomous improvement system that continuously scans for optimization opportunities, applies improvements, and validates results. Unlike AutoHeal (which repairs regressions), AutoEvolve proactively enhances the platform by identifying anti-patterns, suggesting refactorings, optimizing performance, and advancing the platform through evolution generations. It operates through pattern detection, opportunity scoring, and validated application of improvements with automatic rollback capability if quality gates fail.

## Context in Prismatic

Within the Prismatic Platform, AutoEvolve is invoked via `mix autoevolve status` for assessment, `mix autoevolve.scan --quick` for opportunity detection, and `mix autoevolve.mega` for full evolution cycles at session end. The Universal Autonomous Evolution Protocol mandates AutoEvolve execution in every LLM session. AutoEvolve has driven the platform from Gen 1 to Gen 18 with 0.999 fitness score, eliminating 905 QDP through systematic CASCADE pattern application. Results are persisted in Quality DNA (`.claude/quality-dna/current-state.json`) for cross-session continuity across the 89 umbrella applications.

## Key Characteristics

- **Proactive Improvement**: Scans for optimization opportunities rather than waiting for failures, identifying anti-patterns and performance bottlenecks
- **CASCADE Integration**: Applies the five CASCADE fix patterns (Type Mismatch, Dead Code, Empty Check, Timer Replacement, Nuclear Cache) automatically
- **Session Mandatory**: The Universal Autonomous Evolution Protocol requires AutoEvolve execution at every session start and end
- **Quality Validated**: All improvements must pass Quality Gates before being accepted, with automatic rollback on failure

## Related Terms

- [SEADF](@/glossary/seadf.md) - Parent framework containing AutoEvolve as a subsystem
- [AutoHeal](@/glossary/autoheal.md) - Complementary self-repair system for regression recovery
- [Generation](@/glossary/generation.md) - Evolution epochs advanced by AutoEvolve improvements
- [CASCADE Pattern](@/glossary/cascade-pattern.md) - Quality fix patterns applied by AutoEvolve
- [Fitness Score](@/glossary/fitness-score.md) - Metric tracking AutoEvolve-driven improvement
- [Quality DNA](@/glossary/quality-dna.md) - Cross-session persistence of AutoEvolve results

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
