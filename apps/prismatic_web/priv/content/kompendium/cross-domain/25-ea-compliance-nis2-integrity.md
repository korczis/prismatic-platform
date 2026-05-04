+++
title = "EA × Compliance: NIS2 — Information Integrity Pillar"
description = "NIS2 directive a EA — informační integrita jako compliance kategorie"
weight = 250
[taxonomies]
tags = ["kompendium", "cross-domain", "compliance"]
categories = ["academic", "platform-integration"]
[extra]
related_terms = ["23-ea-security-attribution-bias", "24-ea-security-threat-intelligence-validation", "26-ea-compliance-zkb-epistemic-integrity", "27-ea-compliance-gdpr-narrative-protection"]
parent = "kompendium-cross-domain"
toc = true
+++

# EA × Compliance: NIS2 — Information Integrity Pillar

> **Cross-domain bridge** mezi Epistemic Attacks (EA) frameworkem a doménou **Compliance**.

## Doména

**Compliance** v kontextu Prismatic Platform pokrývá: investigativní operace, due-diligence pipeline, security operations, regulatory compliance. Tato doména se v posledních letech transformovala — z procedurální kontroly na **adversarial intelligence operation**, kde každý zdroj informace je potenciálně manipulovaný a každé rozhodnutí je výsledkem narrative warfare.

Klasické nástroje této domény (rule-based monitoring, document verification, technical IOCs) byly designovány pro epistemic-stable prostředí. Současná realita — AI-generovaný obsah, koordinované disinformační kampaně, sophisticated obfuscation — vyžaduje **EA-augmented** přístup.

## EA Relevance

NIS2 (Article 21) explicitly requires 'integrity of information processed by network and information systems'. EA framework provides technical implementation pro integrity attestation.

EA framework přináší do compliance domény tři kritické dimenze:

1. **Narrative integrity** — informace není jen fact, ale součást příběhu. Manipulátor pracuje s celým narrativem, ne s izolovanými fakty.
2. **Source provenance** — proveniencia každé informace musí být sledovatelná až k root-source, ne jen k poslednímu publisher.
3. **Adversarial assumption** — předpokládáme, že někdo se aktivně snaží manipulovat naše rozhodování. Bez této assumption padáme do confirmation bias a source-laundering pastí.

Bez EA-augmentace produkuje compliance pipeline **plausible-but-wrong** závěry s vysokou confidence — což je horší než žádný závěr, protože vede k akcím založeným na falešné jistotě.

## Detekční metody

- Cryptographic provenance pro all critical data (hash chains, blockchain anchoring)
- Audit-trail immutability (write-once log storage)
- Data-flow mapping (where does information come from, where does it go)
- Integrity-monitoring alerts (any data change without authorization → SIEM)

Tyto metody jsou implementovány v Prismatic Platform jako kombinace deterministických engine (PrismaticDd, PrismaticOsintCore) a EA-validation layeru (PrismaticDecision).

## Obranné mechanismy

- NIS2-compliant integrity controls (Article 21.2.h)
- Annual integrity audit (auditor verifies cryptographic chains)
- Incident reporting protocol (integrity violations → CSIRT within 24h)
- Vendor-integrity attestation (suppliers must prove integrity controls)

Obranné mechanismy nejsou jen reaktivní — proaktivně **změny architekturu rozhodování** tak, aby manipulace byla detekovatelná **před** tím, než ovlivní akci. Cílem není blokovat všechny manipulace (nemožné), ale **redukovat blast radius** úspěšné manipulace pod akceptovatelný práh.

## Případové scénáře

### Scénář 1

CER (Critical Entity Resilience) audit: 14 of 47 monitored data flows lacked integrity proofs → remediated with hash-chain anchoring

### Scénář 2

NIS2 incident: data tampering detected via integrity monitoring → reported to NÚKIB within 18h, deal saved


Tyto scénáře nejsou hypotetické — odpovídají skutečným patternům, které platforma detekovala v produkčních deploymentech. Detaily jsou redacted/composited pro privacy a security reasons.

## Cross-linky

- [Kompendium — Úvod](@/kompendium/02-uvod/_index.md)
- [Základní kategorie EA](@/kompendium/03-zakladni-kategorie/_index.md)
- [Terminální protokoly](@/kompendium/04-terminalni-protokoly/_index.md)
- [Klinické aplikace](@/kompendium/06-klinicke-aplikace/_index.md)
- [Detection signatures](@/kompendium/detection-signatures/_index.md)
- [Recovery protocols](@/kompendium/recovery-protocols/_index.md)
- [Glossary bridges](@/kompendium/glossary-bridges/_index.md)
- [Educational scenarios](@/kompendium/educational-scenarios/_index.md)
- [Case studies](@/kompendium/case-studies/_index.md)
- [Quick reference](@/kompendium/quick-reference/_index.md)


## Connect

- **Komentáře a otázky**: [GitHub Discussions](https://github.com/korczis/prismatic-platform/discussions)
- **Bug reporty**: [GitLab Issues](https://gitlab.com/korczis/prismatic-platform/-/issues)
- **Email**: [tomas.korcak@REDACTED](mailto:tomas.korcak@REDACTED)
- **LinkedIn**: [korczis](https://linkedin.com/in/korczis)

---

*Built with precision. Optimized for adversarial intelligence operations.*
*Část série: Cross-Domain Bridges | EA × Compliance*
