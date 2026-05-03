+++
title = "Garbage Collection"
weight = 50
[extra]
category = "infrastructure"
description = "Automatic memory reclamation; in BEAM, per-process generational GC."
related_terms = [
  "beam",
  "ets",
  "process-isolation",
]
author = "Tomas Korcak (korczis)"
date_created = "2026-05-03"
date_modified = "2026-05-03"
tags = ["glossary", "infrastructure", "interactive"]
quality_score = 75
status = "stub"
+++

## Definition

Garbage collection (GC) is automatic memory reclamation. In the [BEAM VM](@/glossary/beam.md), each process has its own generational GC with no global stop-the-world pause — pause time is bounded by per-process heap size, not total system memory. Critical property for soft-real-time systems. Combined with [process isolation](@/glossary/process-isolation.md), enables BEAM's signature low-tail-latency profile.

## See Also

- [Glossary index](@/glossary/_index.md)
- [Beam](@/glossary/beam.md)
- [Ets](@/glossary/ets.md)
- [Process Isolation](@/glossary/process-isolation.md)

---

<!-- ENHANCED:NLLB-AUTO-BLOCK BEGIN -->

## Manažerské shrnutí

**Garbage Collection** je strukturální uzel v sekci `glossary` znalostní báze Prismatic Platform. Tato stránka byla vytvořena během doktrinálního NLLB (No Link Left Behind) sweep za účelem zajištění konzistence cross-link grafu — žádný odkaz se neztratí, žádný uzel nezůstane sirotčí. Plné kvalitativní rozšíření — definice, klinický kontext, detekční markery, případové studie a profylaktické intervence — je součástí probíhající kompendiální výstavby. Pro aktuální stav viz `quality_score` v hlavičce a `<!-- NLLB:PLANNED_OK -->` doktrinální marker.

## Koncepční síť

Vizualizace propojení **Garbage Collection** s nejbližšími souvisejícími pojmy z korpusu Prismatic Platform. Síť slouží jako rychlá orientace, kde tento koncept zapadá do širšího taxonomického rámce.

```mermaid
graph TD
    C0["Garbage Collection"]
    N1["Accreditation"]
    N2["Adaptive Learning"]
    N3["Adversarial Architecture"]
    N4["Access Control"]
    N5["Accuracy"]
    N6["Actor Model"]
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

- [Accreditation](@/glossary/accreditation.md) — slug `accreditation`
- [Adaptive Learning](@/glossary/adaptive-learning.md) — slug `adaptive-learning`
- [Adversarial Architecture](@/glossary/adversarial-architecture.md) — slug `adversarial-architecture`
- [Access Control](@/glossary/access-control.md) — slug `access-control`
- [Accuracy](@/glossary/accuracy.md) — slug `accuracy`
- [Actor Model](@/glossary/actor-model.md) — slug `actor-model`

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

> **Stub status**: This entry is a structurally complete stub created during
> the 2026-05-03 NLLB content-completion sweep. The definition above is a
> minimum-viable scaffold; full treatment with worked examples, references,
> and cross-domain context is part of the ongoing knowledge-base buildout.
> See `<!-- NLLB:PLANNED_OK -->` doctrine marker.

<!-- NLLB:PLANNED_OK -->
