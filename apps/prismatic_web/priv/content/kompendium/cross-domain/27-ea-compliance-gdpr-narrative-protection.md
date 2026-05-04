+++
title = "EA × Compliance: GDPR & Personal Narrative Rights"
description = "GDPR a 'right to narrative' — beyond data protection k narrative protection"
weight = 270
[taxonomies]
tags = ["kompendium", "cross-domain", "compliance"]
categories = ["academic", "platform-integration"]
[extra]
related_terms = ["25-ea-compliance-nis2-integrity", "26-ea-compliance-zkb-epistemic-integrity", "28-ea-compliance-aml-pattern-recognition", "29-ea-compliance-kyc-narrative-validation"]
parent = "kompendium-cross-domain"
toc = true
+++

# EA × Compliance: GDPR & Personal Narrative Rights

> **Cross-domain bridge** mezi Epistemic Attacks (EA) frameworkem a doménou **Compliance**.

## Doména

**Compliance** v kontextu Prismatic Platform pokrývá: investigativní operace, due-diligence pipeline, security operations, regulatory compliance. Tato doména se v posledních letech transformovala — z procedurální kontroly na **adversarial intelligence operation**, kde každý zdroj informace je potenciálně manipulovaný a každé rozhodnutí je výsledkem narrative warfare.

Klasické nástroje této domény (rule-based monitoring, document verification, technical IOCs) byly designovány pro epistemic-stable prostředí. Současná realita — AI-generovaný obsah, koordinované disinformační kampaně, sophisticated obfuscation — vyžaduje **EA-augmented** přístup.

## EA Relevance

GDPR Article 17 (right to erasure) a Article 22 (automated decisions) implicitly protect personal narrative. EA-GDPR extends to active narrative correction obligations.

EA framework přináší do compliance domény tři kritické dimenze:

1. **Narrative integrity** — informace není jen fact, ale součást příběhu. Manipulátor pracuje s celým narrativem, ne s izolovanými fakty.
2. **Source provenance** — proveniencia každé informace musí být sledovatelná až k root-source, ne jen k poslednímu publisher.
3. **Adversarial assumption** — předpokládáme, že někdo se aktivně snaží manipulovat naše rozhodování. Bez této assumption padáme do confirmation bias a source-laundering pastí.

Bez EA-augmentace produkuje compliance pipeline **plausible-but-wrong** závěry s vysokou confidence — což je horší než žádný závěr, protože vede k akcím založeným na falešné jistotě.

## Detekční metody

- Narrative-tracking per data subject (what story does our data tell about this person?)
- Narrative-correction protocol (subject requests correction of false narrative — not just data)
- Algorithmic-narrative audit (automated decisions create narratives — are they accurate?)
- Cross-controller narrative consistency (data shared with processors must maintain narrative integrity)

Tyto metody jsou implementovány v Prismatic Platform jako kombinace deterministických engine (PrismaticDd, PrismaticOsintCore) a EA-validation layeru (PrismaticDecision).

## Obranné mechanismy

- Subject-narrative dashboard (subject can see complete narrative our systems hold)
- Narrative-correction workflow (right to correct narrative, not just facts)
- Algorithmic explainability (every automated decision → human-readable narrative)
- DPO oversight pro narrative-related complaints

Obranné mechanismy nejsou jen reaktivní — proaktivně **změny architekturu rozhodování** tak, aby manipulace byla detekovatelná **před** tím, než ovlivní akci. Cílem není blokovat všechny manipulace (nemožné), ale **redukovat blast radius** úspěšné manipulace pod akceptovatelný práh.

## Případové scénáře

### Scénář 1

Subject access request: customer asked for 'complete profile' — system delivered raw data, ale missed automated risk-narrative built from purchase patterns → remediated

### Scénář 2

Erasure request: subject requested deletion, system deleted PII but left narrative artifacts (anonymous risk score derived from deleted data) → escalated, remediated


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
