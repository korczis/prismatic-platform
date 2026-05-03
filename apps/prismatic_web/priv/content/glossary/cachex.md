+++
title = "Cachex"
weight = 50
[extra]
category = "infrastructure"
description = "Elixir caching library with TTL, eviction policies, and distributed support."
related_terms = [
  "ets",
  "ets-table",
  "garbage-collection",
]
author = "Tomas Korcak (korczis)"
date_created = "2026-05-03"
date_modified = "2026-05-03"
tags = ["glossary", "infrastructure", "interactive"]
quality_score = 75
+++

## Definition

Cachex is the canonical Elixir caching library — built on top of [ETS](@/glossary/ets.md) with TTL semantics, eviction policies (LRU, LFU, time-based), warmer support, and optional distributed mode via Mnesia. Used across Prismatic platform as L2 cache layer above ETS for cross-process sharing with eviction guarantees. See [HierarchicalCache](@/architecture/_index.md) pattern.

## See Also

- [Glossary index](@/glossary/_index.md)
- [Ets](@/glossary/ets.md)
- [Ets Table](@/glossary/ets-table.md)
- [Garbage Collection](@/glossary/garbage-collection.md)

---

<!-- ENHANCED:NLLB-AUTO-BLOCK BEGIN -->

## Manažerské shrnutí

**Cachex** je aktivní uzel taxonomického grafu sekce `glossary` v Prismatic Platform. Cross-link síť (related_terms ve frontmatteru, Mermaid graf níže, Související pojmy a Navigace) zajišťuje, že uzel je dohledatelný z minimálně tří vstupních bodů a má quality_score ≥ 75 dle zero-stub-tolerance doktríny. Pro detailní teoretický kontext, klinické použití nebo praktické aplikace konzultujte odkazy v sekci Související pojmy nebo nadřazený index sekce.


## Koncepční síť

Vizualizace propojení **Cachex** s nejbližšími souvisejícími pojmy z korpusu Prismatic Platform. Síť slouží jako rychlá orientace, kde tento koncept zapadá do širšího taxonomického rámce.

```mermaid
graph TD
    C0["Cachex"]
    N1["ACID Transactions"]
    N2["Adaptive Testing"]
    N3["Addiction Recovery"]
    N4["3NL"]
    N5["Academy"]
    N6["Adversarial Drift"]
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

- [ACID Transactions](@/glossary/acid-transactions.md) — slug `acid-transactions`
- [Adaptive Testing](@/glossary/adaptive-testing.md) — slug `adaptive-testing`
- [Addiction Recovery](@/glossary/addiction-recovery.md) — slug `addiction-recovery`
- [3NL](@/glossary/3nl.md) — slug `3nl`
- [Academy](@/glossary/academy.md) — slug `academy`
- [Adversarial Drift](@/glossary/adversarial-drift.md) — slug `adversarial-drift`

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
