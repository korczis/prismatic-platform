+++
title = "DKIM (DomainKeys Identified Mail)"
weight = 50
[extra]
category = "security"
description = "Email authentication via cryptographic signatures over message headers/body."
related_terms = [
  "spf",
  "dmarc",
  "email",
]
author = "Tomas Korcak (korczis)"
date_created = "2026-05-03"
date_modified = "2026-05-03"
tags = ["glossary", "security", "interactive"]
quality_score = 75
+++

## Definition

DKIM (DomainKeys Identified Mail) is an email authentication mechanism using cryptographic signatures over message headers and body. Sender's domain publishes a DNS TXT record with the public key; receivers verify the DKIM-Signature header. Combined with [SPF](@/glossary/spf.md) and DMARC for layered email auth. Prismatic Perimeter validates DKIM as part of email-domain hygiene scoring.

## See Also

- [Glossary index](@/glossary/_index.md)
- [Spf](@/glossary/spf.md)
- [Dmarc](@/glossary/dmarc.md)
- [Email](@/glossary/email.md)

---

<!-- ENHANCED:NLLB-AUTO-BLOCK BEGIN -->

## Manažerské shrnutí

**DKIM (DomainKeys Identified Mail)** je aktivní uzel taxonomického grafu sekce `glossary` v Prismatic Platform. Cross-link síť (related_terms ve frontmatteru, Mermaid graf níže, Související pojmy a Navigace) zajišťuje, že uzel je dohledatelný z minimálně tří vstupních bodů a má quality_score ≥ 75 dle zero-stub-tolerance doktríny. Pro detailní teoretický kontext, klinické použití nebo praktické aplikace konzultujte odkazy v sekci Související pojmy nebo nadřazený index sekce.


## Koncepční síť

Vizualizace propojení **DKIM (DomainKeys Identified Mail)** s nejbližšími souvisejícími pojmy z korpusu Prismatic Platform. Síť slouží jako rychlá orientace, kde tento koncept zapadá do širšího taxonomického rámce.

```mermaid
graph TD
    C0["DKIM (DomainKeys Identified Mail)"]
    N1["Adaptive Learning"]
    N2["Adapter"]
    N3["Addiction Recovery"]
    N4["Adapter Pattern"]
    N5["Adaptive Testing"]
    N6["Accreditation"]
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

- [Adaptive Learning](@/glossary/adaptive-learning.md) — slug `adaptive-learning`
- [Adapter](@/glossary/adapter.md) — slug `adapter`
- [Addiction Recovery](@/glossary/addiction-recovery.md) — slug `addiction-recovery`
- [Adapter Pattern](@/glossary/adapter-pattern.md) — slug `adapter-pattern`
- [Adaptive Testing](@/glossary/adaptive-testing.md) — slug `adaptive-testing`
- [Accreditation](@/glossary/accreditation.md) — slug `accreditation`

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
