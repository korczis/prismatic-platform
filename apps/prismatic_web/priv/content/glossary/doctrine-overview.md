+++
title = "Doctrine Overview"
weight = 50
[extra]
category = "methodology"
description = "Bridge entry to the Prismatic Platform 19-pillar doctrine framework — see FAQ and policy files for full treatment."
related_terms = [
  "nwb",
  "seal",
  "three-nested-loops",
  "no-mercy-no-doubts",
  "zero-warning-policy"
]
author = "Tomas Korcak (korczis)"
date_created = "2026-05-03"
date_modified = "2026-05-03"
tags = ["glossary", "methodology", "doctrine", "stub"]
quality_score = 65
status = "stub"
+++

## Definition

**Doctrine Overview** is the umbrella term for the Prismatic Platform's 19-pillar enforcement doctrine, codified across pre-commit hooks, CI gates, and policy files. The pillars span architecture (3NL), evidence (NMND, NCLB, NWB), code quality (TACH, ZERO, PERF), security ([SEAL](@/glossary/seal.md), DEPS), documentation (DOCS, RDME, NLLB), observability (OTEL, KNOW), governance (GITL, FLLM, M5M, HYGIENE), and language ([CZE](@/glossary/cze.md)).

Each pillar has a corresponding `.aiad/policies/<pillar>.policy.md` file specifying scope, enforcement level (BLOCK | WARN | ADVISORY), and exception markers. Pillars combine to form an integrated quality envelope where contributions are validated at multiple layers (compile, pre-commit, CI, runtime).

For the canonical enumeration of all pillars and their enforcement surfaces, see the [FAQ doctrine overview](@/faq/_index.md#q-doctrine-overview) and the platform [/about/architecture](@/about/architecture.md) page's doctrine-tier section.

## See Also

- [Glossary index](@/glossary/_index.md)
- [No Mercy, No Doubts](@/glossary/no-mercy-no-doubts.md)
- [Zero-Warning Policy](@/glossary/zero-warning-policy.md)
- [NWB — No Way Back](@/glossary/nwb.md)
- [SEAL pillar](@/glossary/seal.md)
- [3NL — Three-Nested-Loops](@/glossary/three-nested-loops.md)

---

> **Stub status**: Bridge entry created during 2026-05-03 NLLB Phase 9
> sweep — referenced as related-term by nwb.md, seal.md, and
> three-nested-loops.md stubs. Full enumeration of all 19 pillars with
> inline tables is in [FAQ §6 Doctrine Pillars](@/faq/_index.md#q-doctrine-overview).

<!-- NLLB:PLANNED_OK -->
