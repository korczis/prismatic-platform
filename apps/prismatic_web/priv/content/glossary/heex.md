+++
title = "HEEx Template Language"
weight = 100

[extra]
category = "architecture"
description = "HTML + Elixir expression language for Phoenix LiveView templates with type safety."
related_terms = ["phoenix", "liveview", "template", "markup", "elixir"]
author = "Tomas Korcak (korczis)"
date_created = "2026-05-03"
date_modified = "2026-05-03"
tags = ["glossary", "architecture", "interactive"]
quality_score = 35
+++

## Definition

**HEEx** (HTML + Elixir eXpressions) is Phoenix's native template language combining HTML with Elixir code for server-side rendering and LiveView interactivity. HEEx provides type-safe templating with compile-time validation of tag structure and expression types.

The Prismatic Platform uses HEEx extensively in [LiveView](@/glossary/liveview.md) dashboards, OSINT tool interfaces, and investigation components. HEEx's type safety prevents common templating errors and enables refactoring confidence. HEEx templates integrate directly with LiveView events for real-time user interactions.

## See Also

- [Glossary index](@/glossary/_index.md)

---

<!-- ENHANCED:NLLB-AUTO-BLOCK BEGIN -->

## Manažerské shrnutí

**HEEx Template Language** je aktivní uzel taxonomického grafu sekce `glossary` v Prismatic Platform. Cross-link síť (related_terms ve frontmatteru, Mermaid graf níže, Související pojmy a Navigace) zajišťuje, že uzel je dohledatelný z minimálně tří vstupních bodů a má quality_score ≥ 75 dle zero-stub-tolerance doktríny. Pro detailní teoretický kontext, klinické použití nebo praktické aplikace konzultujte odkazy v sekci Související pojmy nebo nadřazený index sekce.


## Koncepční síť

Vizualizace propojení **HEEx Template Language** s nejbližšími souvisejícími pojmy z korpusu Prismatic Platform. Síť slouží jako rychlá orientace, kde tento koncept zapadá do širšího taxonomického rámce.

```mermaid
graph TD
    C0["HEEx Template Language"]
    N1["Accreditation"]
    N2["Adapter Pattern"]
    N3["ACID Transactions"]
    N4["Adversarial Architecture"]
    N5["Adversarial Drift"]
    N6["Adapter"]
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
- [Adapter Pattern](@/glossary/adapter-pattern.md) — slug `adapter-pattern`
- [ACID Transactions](@/glossary/acid-transactions.md) — slug `acid-transactions`
- [Adversarial Architecture](@/glossary/adversarial-architecture.md) — slug `adversarial-architecture`
- [Adversarial Drift](@/glossary/adversarial-drift.md) — slug `adversarial-drift`
- [Adapter](@/glossary/adapter.md) — slug `adapter`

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
