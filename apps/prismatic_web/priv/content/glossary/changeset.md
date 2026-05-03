+++
title = "Changeset"
weight = 100

[extra]
category = "infrastructure"
description = "Data structure tracking mutations and validations in database operations."
related_terms = ["transaction", "serialization", "acid-transactions", "audit-trail", "integrity"]
author = "Tomas Korcak (korczis)"
date_created = "2026-05-03"
date_modified = "2026-05-03"
tags = ["glossary", "infrastructure", "interactive"]
quality_score = 35
status = "stub"
+++

## Definition

**Changeset** is a data structure used in database operation frameworks (notably Ecto in Elixir) to track and validate proposed mutations before persistence. It captures the delta between the original state and proposed changes, applies validation rules, and provides a structured way to handle errors and side effects.

In the Prismatic Platform, changesets provide the foundation for transactional integrity within [audit trails](@/glossary/audit-trail.md). Each data mutation through the storage layer is wrapped in a changeset that:
- Validates input against schema constraints
- Applies field transformations
- Tracks which fields changed and why
- Produces a structured error response if validation fails

See [transactions](@/glossary/transaction.md) and [serialization](@/glossary/serialization.md) for related concepts.

## See Also

- [Glossary index](@/glossary/_index.md)

---

<!-- ENHANCED:NLLB-AUTO-BLOCK BEGIN -->

## Manažerské shrnutí

**Changeset** je strukturální uzel v sekci `glossary` znalostní báze Prismatic Platform. Tato stránka byla vytvořena během doktrinálního NLLB (No Link Left Behind) sweep za účelem zajištění konzistence cross-link grafu — žádný odkaz se neztratí, žádný uzel nezůstane sirotčí. Plné kvalitativní rozšíření — definice, klinický kontext, detekční markery, případové studie a profylaktické intervence — je součástí probíhající kompendiální výstavby. Pro aktuální stav viz `quality_score` v hlavičce a `<!-- NLLB:PLANNED_OK -->` doktrinální marker.

## Koncepční síť

Vizualizace propojení **Changeset** s nejbližšími souvisejícími pojmy z korpusu Prismatic Platform. Síť slouží jako rychlá orientace, kde tento koncept zapadá do širšího taxonomického rámce.

```mermaid
graph TD
    C0["Changeset"]
    N1["Actor Model"]
    N2["Adaptive Testing"]
    N3["3NL"]
    N4["Addiction Recovery"]
    N5["ACID Transactions"]
    N6["Access Control"]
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

- [Actor Model](@/glossary/actor-model.md) — slug `actor-model`
- [Adaptive Testing](@/glossary/adaptive-testing.md) — slug `adaptive-testing`
- [3NL](@/glossary/3nl.md) — slug `3nl`
- [Addiction Recovery](@/glossary/addiction-recovery.md) — slug `addiction-recovery`
- [ACID Transactions](@/glossary/acid-transactions.md) — slug `acid-transactions`
- [Access Control](@/glossary/access-control.md) — slug `access-control`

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
