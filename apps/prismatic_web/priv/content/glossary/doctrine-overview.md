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
tags = ["glossary", "methodology", "doctrine", "stub", "interactive"]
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

<!-- ENHANCED:NLLB-AUTO-BLOCK BEGIN -->

## Manažerské shrnutí

**Doctrine Overview** je strukturální uzel v sekci `glossary` znalostní báze Prismatic Platform. Tato stránka byla vytvořena během doktrinálního NLLB (No Link Left Behind) sweep za účelem zajištění konzistence cross-link grafu — žádný odkaz se neztratí, žádný uzel nezůstane sirotčí. Plné kvalitativní rozšíření — definice, klinický kontext, detekční markery, případové studie a profylaktické intervence — je součástí probíhající kompendiální výstavby. Pro aktuální stav viz `quality_score` v hlavičce a `<!-- NLLB:PLANNED_OK -->` doktrinální marker.

## Koncepční síť

Vizualizace propojení **Doctrine Overview** s nejbližšími souvisejícími pojmy z korpusu Prismatic Platform. Síť slouží jako rychlá orientace, kde tento koncept zapadá do širšího taxonomického rámce.

```mermaid
graph TD
    C0["Doctrine Overview"]
    N1["Adversarial Conditions"]
    N2["Academy"]
    N3["Adaptive Testing"]
    N4["Adapter Pattern"]
    N5["Adapter"]
    N6["Addiction Recovery"]
    C0 --> N1
    C0 --> N2
    C0 --> N3
    C0 --> N4
    C0 --> N5
    C0 --> N6
    classDef center fill:#4f46e5,stroke:#312e81,color:#fff,stroke-width:2px
    classDef related fill:#1e293b,stroke:#475569,color:#cbd5e1
    class C0 center
    class N1,N2,N3,N4,N5,N6 related
```

## Související pojmy

- [Adversarial Conditions](@/glossary/adversarial-conditions.md) — slug `adversarial-conditions`
- [Academy](@/glossary/academy.md) — slug `academy`
- [Adaptive Testing](@/glossary/adaptive-testing.md) — slug `adaptive-testing`
- [Adapter Pattern](@/glossary/adapter-pattern.md) — slug `adapter-pattern`
- [Adapter](@/glossary/adapter.md) — slug `adapter`
- [Addiction Recovery](@/glossary/addiction-recovery.md) — slug `addiction-recovery`

## Navigace

- **Nadřazená sekce**: [glossary](@/glossary/_index.md)
- **Hlavní glosář**: [@/glossary/_index.md](@/glossary/_index.md)
- **Kompendium index**: [@/kompendium/_index.md](@/kompendium/_index.md)
- **Sourozenci v sekci**:
  - [3NL](@/glossary/3nl.md)
  - [Academy](@/glossary/academy.md)
  - [Access Control](@/glossary/access-control.md)
  - [Accreditation](@/glossary/accreditation.md)
  - [Accuracy](@/glossary/accuracy.md)
<!-- ENHANCED:NLLB-AUTO-BLOCK END -->

> **Stub status**: Bridge entry created during 2026-05-03 NLLB Phase 9
> sweep — referenced as related-term by nwb.md, seal.md, and
> three-nested-loops.md stubs. Full enumeration of all 19 pillars with
> inline tables is in [FAQ §6 Doctrine Pillars](@/faq/_index.md#q-doctrine-overview).

<!-- NLLB:PLANNED_OK -->
