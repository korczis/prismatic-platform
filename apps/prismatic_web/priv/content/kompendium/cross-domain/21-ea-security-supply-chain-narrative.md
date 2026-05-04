+++
title = "EA × Security: Supply Chain Narrative Attacks"
description = "Supply chain attacks zahrnují narrative manipulation — ne just code injection"
weight = 210
[taxonomies]
tags = ["kompendium", "cross-domain", "security"]
categories = ["academic", "platform-integration"]
[extra]
related_terms = ["2-ea-osint-czech-ares-validation", "20-ea-security-insider-threat", "22-ea-security-incident-response-narrative", "23-ea-security-attribution-bias"]
parent = "kompendium-cross-domain"
toc = true
+++

# EA × Security: Supply Chain Narrative Attacks

> **Cross-domain bridge** mezi Epistemic Attacks (EA) frameworkem a doménou **Security**.

## Doména

**Security** v kontextu Prismatic Platform pokrývá: investigativní operace, due-diligence pipeline, security operations, regulatory compliance. Tato doména se v posledních letech transformovala — z procedurální kontroly na **adversarial intelligence operation**, kde každý zdroj informace je potenciálně manipulovaný a každé rozhodnutí je výsledkem narrative warfare.

Klasické nástroje této domény (rule-based monitoring, document verification, technical IOCs) byly designovány pro epistemic-stable prostředí. Současná realita — AI-generovaný obsah, koordinované disinformační kampaně, sophisticated obfuscation — vyžaduje **EA-augmented** přístup.

## EA Relevance

SolarWinds, Log4j, xz-utils — supply chain attacks combine technical exploitation s narrative engineering (legitimate maintainer trust, urgency framing). EA-Security audits supplier narratives.

EA framework přináší do security domény tři kritické dimenze:

1. **Narrative integrity** — informace není jen fact, ale součást příběhu. Manipulátor pracuje s celým narrativem, ne s izolovanými fakty.
2. **Source provenance** — proveniencia každé informace musí být sledovatelná až k root-source, ne jen k poslednímu publisher.
3. **Adversarial assumption** — předpokládáme, že někdo se aktivně snaží manipulovat naše rozhodování. Bez této assumption padáme do confirmation bias a source-laundering pastí.

Bez EA-augmentace produkuje security pipeline **plausible-but-wrong** závěry s vysokou confidence — což je horší než žádný závěr, protože vede k akcím založeným na falešné jistotě.

## Detekční metody

- Maintainer-history forensics (kdo přidal kritický commit, kdy, jaký pattern)
- Trust-graph analysis (supplier's suppliers — depth ≥3)
- Narrative-consistency check (supplier's public statements vs. actions)
- Anomaly-in-trust-velocity (sudden privilege escalation in repo)

Tyto metody jsou implementovány v Prismatic Platform jako kombinace deterministických engine (PrismaticDd, PrismaticOsintCore) a EA-validation layeru (PrismaticDecision).

## Obranné mechanismy

- SBOM (Software Bill of Materials) mandatory pro all critical dependencies
- Supplier-risk score with narrative dimension (technical + behavioral + reputational)
- Quarterly supplier-trust review
- Air-gapped staging environment pro critical-dependency updates (72h soak)

Obranné mechanismy nejsou jen reaktivní — proaktivně **změny architekturu rozhodování** tak, aby manipulace byla detekovatelná **před** tím, než ovlivní akci. Cílem není blokovat všechny manipulace (nemožné), ale **redukovat blast radius** úspěšné manipulace pod akceptovatelný práh.

## Případové scénáře

### Scénář 1

xz-utils backdoor: maintainer 'Jia Tan' built trust over 2 years — narrative-velocity analysis would have flagged sudden 10× commit volume v posledních 6 měsících

### Scénář 2

Supply chain audit: 4 of 12 critical libraries had maintainers with anomalous commit patterns (timezone shifts, weekend bursts) → escalated for review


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
*Část série: Cross-Domain Bridges | EA × Security*
