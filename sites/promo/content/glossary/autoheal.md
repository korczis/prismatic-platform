+++
title = "AutoHeal"
weight = 59
[extra]
category = "evolution"
description = "Automatic platform self-repair mechanism for quality regression recovery"
related_terms = ["seadf", "autoevolve", "quality-floor-guardian", "quality-gates", "mix-task", "quality-dna", "cascade-pattern"]
+++

## Definition

AutoHeal is the platform's automatic self-repair mechanism that detects and resolves quality regressions, broken dependencies, and configuration drift. It operates in 5 levels of increasing intervention: baseline establishment, targeted repair, pattern-based healing, cross-domain repair, and full platform recovery. AutoHeal runs at session boundaries and on-demand, using circuit breaker patterns to prevent cascading failures from flaky subsystems. Each repair is validated through Quality Gates before being accepted.

## Context in Prismatic

Within the Prismatic Platform, AutoHeal is invoked via `mix autoheal.baseline` at session start and `mix autoheal.cycle` at session end. The SessionLifecycle GenServer (905 lines in `prismatic_claude`) triggers AutoHeal hooks with circuit breaker protection that auto-opens after 3 failures and auto-resets after 60 seconds. AutoHeal detects common regression patterns across the 89 umbrella applications, applies targeted fixes, and validates repairs through Quality Gates. It works in concert with AutoEvolve (proactive improvement) and Quality Floor Guardian (continuous monitoring).

## Key Characteristics

- **5-Level Intervention**: Graduated response from baseline establishment through targeted repair to full platform recovery
- **Circuit Breaker Protection**: Auto-opens after 3 consecutive failures, preventing cascading repair attempts from destabilizing the platform
- **Session Boundary Execution**: Mandatory invocation at session start (baseline) and session end (cycle) per the Universal Autonomous Evolution Protocol
- **Quality Validated**: All repairs pass through Quality Gates before acceptance, ensuring fixes do not introduce new regressions

## Related Terms

- [SEADF](@/glossary/seadf.md) - Parent framework containing AutoHeal as a subsystem
- [AutoEvolve](@/glossary/autoevolve.md) - Complementary proactive improvement system
- [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) - Monitoring system that triggers AutoHeal interventions
- [Quality Gates](@/glossary/quality-gates.md) - Validation pipeline for AutoHeal repairs
- [Quality DNA](@/glossary/quality-dna.md) - Cross-session persistence of repair history
- [CASCADE Pattern](@/glossary/cascade-pattern.md) - Fix patterns applied during healing cycles

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
