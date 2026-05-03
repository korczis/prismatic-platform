+++
title = "Academy"
weight = 5
[extra]
description = "Prismatic Platform's interactive learning surface — structured courses, hands-on exercises, and competency assessments covering OSINT methodology, due-diligence workflows, manipulation pattern detection, and platform administration"
category = "platform-feature"
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "beginner"
quality_score = 88
date_created = "2026-05-03"
date_updated = "2026-05-03"
importance = "high"
related_terms = ["aiad", "dashboard", "osint", "knowledge-graph"]
keywords = ["Academy", "training", "interactive learning", "OSINT education", "due diligence training", "Prismatic Platform"]
tags = ["platform-feature", "education", "training"]
key_takeaway = "Academy is where operator competence is built before live engagement. Skipping Academy modules is the single strongest predictor of operator-induced incident in production OSINT and DD work."
see_also = ["aiad", "knowledge-graph", "dashboard"]
image = "/images/sections/glossary.png"
image_alt = "Academy - Prismatic Platform"
+++

## Definition

Academy is the structured, role-aware learning subsystem of Prismatic Platform that delivers interactive courses, scenario-based exercises, and competency assessments to operators before and during live engagement. Content is organized into learning paths (e.g., OSINT Fundamentals, DD Methodology, Manipulation Pattern Recognition, Platform Administration), each composed of modules with reading material, embedded code playgrounds, knowledge checks, and capstone investigations against synthetic data sets. Progress and competency badges are tracked per user.

## Manažerské shrnutí

Academy je investice do **operátorské kompetence**, která vrátí náklady jediným předejatým incidentem typu "junior analytik publikoval DD report bez chain-of-custody". Pro Prismatic Platform je Academy povinný onboarding krok pro každou novou roli — bez zaškolení nelze aktivovat plnohodnotný přístup k OSINT toolboxu nebo DD case management funkcím. Manažersky důležité: Academy není jednorázová záležitost, ale kontinuální systém — když platforma přidá nový OSINT adapter, nový pilíř doktríny, nebo novou klinickou diagnostickou kategorii, příslušný Academy modul se aktualizuje a stávající operátoři dostanou re-certifikační požadavek. Audit log Academy aktivity je součástí compliance reportu (NIS2, ISO 27001).

## Operational Context

Architektonicky se Academy skládá ze tří vrstev:

1. **Content layer**: kurátorovaný markdown obsah uložený v `apps/prismatic_web/priv/content/academy/`, verzovaný gitem, peer-reviewovaný před publikací.
2. **Interactivity layer**: Phoenix LiveView komponenty pro real-time exercise execution, syntax-validated code playgrounds (Elixir, JSON, ARES query), a multi-choice / free-form assessment forms.
3. **Progress tracking**: Ecto-backed user progress se synchronizací do AIAD agent registry (operátor s dokončeným *OSINT Fundamentals* získá tag, který router používá k aktivaci pokročilých příkazů).

Učební cesty jsou aktuálně rozděleny na: **Foundational** (platform anatomy, doktrína 19 pilířů, AIAD koncepty), **OSINT Operator** (123+ adapter use, Czech registries, sanctions screening, evidence chain), **DD Investigator** (case lifecycle, Wolfsberg/FATF AML, M&A pattern recognition), **Clinical Pattern Detection** (gaslighting, double-bind, kult markers, trauma-informed interview), **Platform Administrator** (deployment pipeline, telemetry, incident response).

## Practical Application

1. **New-hire onboarding**: každý nový analytik prochází 5-10 dní strukturovaným kurzem před prvním live engagementem; capstone projekt je real, ale skrze synthetic data, peer-reviewovaný senior analytikem.
2. **Re-certifikace**: kvartálně se kontroluje kompetenční baseline napříč týmem — operátoři s prošlou certifikací nemohou udělit *evidence-grade* signoff.
3. **Customer enablement**: pro klienty, kteří získají self-service licenci platformy, slouží Academy jako primární nástroj pro on-demand školení bez nutnosti vendor presence.
4. **Knowledge propagation**: nový pilíř, nová compliance norma, nebo nový attack vector se nejprve zpracuje do Academy modulu, teprve potom prochází do operativní praxe.

## Related Concepts

- [AIAD](@/glossary/aiad.md) - The agent framework that Academy operators learn to coordinate
- [Knowledge Graph](@/glossary/knowledge-graph.md) - Underlying knowledge representation that Academy navigates
- [Dashboard](@/glossary/dashboard.md) - Operational surface that Academy prepares operators to read
- [OSINT Sources](@/glossary/osint.md) - Primary domain of Academy curriculum

## References

- Knowles, M. S. *The Adult Learner* (8th ed., Routledge, 2014) — Andragogy framework
- Bloom, B. S. *Taxonomy of Educational Objectives* (Longman, 1956) — Competency framework foundation
- ISO/IEC 27001:2022 — Information Security Management Systems (training requirements)
- Anderson, L. W. & Krathwohl, D. R. *A Taxonomy for Learning, Teaching, and Assessing* (Allyn & Bacon, 2001)

---

*Built with precision. Optimized for AI consumption.*
