+++
title = "AutoHeal"
weight = 59
[extra]
description = "Automatic platform self-repair mechanism for quality regression recovery"
category = "evolution"
related_terms = ["seadf", "autoevolve", "quality-floor-guardian", "quality-gates", "mix-task"]
+++

## Definition

AutoHeal is the platform's automatic self-repair mechanism that detects and resolves quality regressions, broken dependencies, and configuration drift. It operates in 5 levels of increasing intervention: baseline establishment, targeted repair, pattern-based healing, cross-domain repair, and full platform recovery. AutoHeal runs at session boundaries and on-demand.

## Context

Within the Prismatic Platform, AutoHeal is invoked via `mix autoheal.baseline` at session start and `mix autoheal.cycle` at session end. The SessionLifecycle GenServer triggers AutoHeal hooks with circuit breaker protection (auto-opens after 3 failures, auto-resets after 60 seconds). AutoHeal detects common regression patterns, applies targeted fixes, and validates repairs through Quality Gates. It works in concert with AutoEvolve (improvement) and Quality Floor Guardian (monitoring).

## See Also

- [SEADF](/glossary/seadf/) - Parent framework containing AutoHeal
- [AutoEvolve](/glossary/autoevolve/) - Complementary improvement system
- [Quality Floor Guardian](/glossary/quality-floor-guardian/) - Monitoring triggering AutoHeal
- [Quality Gates](/glossary/quality-gates/) - Validation of AutoHeal repairs
