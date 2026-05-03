+++
title = "MCP Service"
weight = 100

[extra]
category = "infrastructure"
description = "Model Context Protocol service enabling AI model integration with external tools and data."
related_terms = ["model-context-protocol", "api-key", "integration", "claude", "llm-integration"]
author = "Tomas Korcak (korczis)"
date_created = "2026-05-03"
date_modified = "2026-05-03"
tags = ["glossary", "infrastructure", "interactive"]
quality_score = 35
status = "stub"
+++

## Definition

**MCP Service** refers to services exposing the Model Context Protocol (MCP) specification, enabling LLMs and AI assistants to interact with external tools, databases, and systems in a standardized way. MCP services abstract away protocol details and provide a common interface for tool discovery, execution, and result handling.

The Prismatic Platform exposes multiple MCP services to the [Claude](@/glossary/claude.md) integration layer, allowing AI-augmented agents to access glossary, adapter, and intelligence data programmatically. MCP services in Prismatic follow a self-registering pattern where tools declare their inputs, outputs, and authentication requirements at startup.

## See Also

- [Glossary index](@/glossary/_index.md)

---

<!-- ENHANCED:NLLB-AUTO-BLOCK BEGIN -->

## Manažerské shrnutí

**MCP Service** je strukturální uzel v sekci `glossary` znalostní báze Prismatic Platform. Tato stránka byla vytvořena během doktrinálního NLLB (No Link Left Behind) sweep za účelem zajištění konzistence cross-link grafu — žádný odkaz se neztratí, žádný uzel nezůstane sirotčí. Plné kvalitativní rozšíření — definice, klinický kontext, detekční markery, případové studie a profylaktické intervence — je součástí probíhající kompendiální výstavby. Pro aktuální stav viz `quality_score` v hlavičce a `<!-- NLLB:PLANNED_OK -->` doktrinální marker.

## Koncepční síť

Vizualizace propojení **MCP Service** s nejbližšími souvisejícími pojmy z korpusu Prismatic Platform. Síť slouží jako rychlá orientace, kde tento koncept zapadá do širšího taxonomického rámce.

```mermaid
graph TD
    C0["MCP Service"]
    N1["Adaptive Testing"]
    N2["Adversarial Drift"]
    N3["Adapter Pattern"]
    N4["Accreditation"]
    N5["Academy"]
    N6["3NL"]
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

- [Adaptive Testing](@/glossary/adaptive-testing.md) — slug `adaptive-testing`
- [Adversarial Drift](@/glossary/adversarial-drift.md) — slug `adversarial-drift`
- [Adapter Pattern](@/glossary/adapter-pattern.md) — slug `adapter-pattern`
- [Accreditation](@/glossary/accreditation.md) — slug `accreditation`
- [Academy](@/glossary/academy.md) — slug `academy`
- [3NL](@/glossary/3nl.md) — slug `3nl`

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
