+++
title = "Announcing: Kompendium epistemické a kognitivní anihilace"
date = 2026-04-25
description = "We're publishing a Czech-language taxonomic system for phenomena of epistemic and cognitive annihilation — a defensive reference for psychiatrists, psychologists, philosophers, and epistemic-security researchers. Here's what's in it, why it exists, and how it integrates with the Prismatic platform."

[extra]
author = "Tomáš Korcak (korczis)"
category = "announcement"
tags = ["kompendium", "epistemic-security", "taxonomy", "manipulation", "philosophy", "platform"]
reading_time = "9 min"
keywords = ["kompendium epistemicke anihilace", "epistemic annihilation taxonomy", "epistemic security", "kompendium announcement", "manipulation taxonomy", "intellectual sovereignty"]
image = "/images/blog/kompendium.png"
featured = true
word_count = 1700
date_created = "2026-04-25"
date_modified = "2026-04-25"
quality_score = 90
see_also = ["epistemicka-anihilace", "kognitivni-anihilace", "taxonomie-ea", "nabla-infinity", "epistemic-pipeline"]
image_alt = "Announcing the Kompendium epistemické a kognitivní anihilace"

[taxonomies]
tags = ["kompendium", "epistemic-security", "taxonomy", "manipulation", "philosophy"]
categories = ["announcement"]
+++

> *Note: This post announces a Czech-language reference work intended for qualified specialists. It does not provide instructions for misuse — only a structured framework for **identifying, preventing, and intervening in** systematic epistemic damage. The work is published as part of the Prismatic Platform's epistemic-security stack.*

We've started shipping the first sections of the **Kompendium epistemické a kognitivní anihilace** — a Czech-language taxonomic system for phenomena that destroy the capacity to know. The kompendium has lived as private notes for a long time. Now it gets a permanent home at [/kompendium/](@/kompendium/_index.md), wired into the platform's glossary and integrated with the {{ cross_link(path="/hub/dd/decisions/", text="Decision Engine") }} calibration logic.

This post explains **what it is**, **why it exists**, and **how we're shipping it incrementally**.

## What the kompendium is

A taxonomy. Specifically, a **structured taxonomy of techniques and processes** that systematically destroy a subject's capacity to acquire, evaluate, integrate, and revise information.

It's not a self-help book. It's not a manifesto. It's a reference work in the same lineage as forensic taxonomies, threat catalogs in cybersecurity, or differential-diagnosis manuals in clinical medicine — except that the threat surface is the human cognitive apparatus and the failure modes are at the epistemic rather than algorithmic level.

The structure is hierarchical. Eight primary sections, ranging from definitions and historical context through detailed technique inventories to clinical applications and theoretical reflections. Each technique gets a stable identifier in the form **`EA-X.Y.Z-α`** (for example, `EA-1.1.1` is "Selektivní expozice" — Selective Exposure, the first technique in the first subcategory of the first primary category).

The notation matters because **stability matters**. URLs change. Titles get rewritten. But `EA-1.1.1` will refer to the same phenomenon ten years from now. That stability lets the kompendium serve as a long-term cross-reference for clinical literature, forensic case work, and platform-level threat modeling.

## Why it exists

The honest answer: because nothing comparable exists in Czech, and most adjacent literature in English is either scattered across disciplines (Kahneman's biases, Lifton's thought reform, Fricker's epistemic injustices, Pariser's filter bubbles) or too narrowly focused on specific domains (cult psychology, propaganda studies, gaslighting in interpersonal contexts).

What's missing is the **integrative taxonomic layer** — the cross-disciplinary classification scheme that lets a clinician, a journalist, a researcher, and a security analyst use the same vocabulary when they encounter different surface presentations of the same underlying mechanism.

A clinician treating a patient who has spent fifteen years in a cult community and a security analyst studying a state-sponsored disinformation operation are looking at instances of the same family of phenomena. The kompendium tries to make that family explicit.

The Czech-language emphasis is deliberate. There is **no comparable structured Czech-language reference** for these phenomena — and Czech academic discourse around epistemic manipulation tends to draw on translated English-language fragments rather than on a coherent native taxonomy. The kompendium fills that gap directly.

## What's in it

The eight sections, in order:

1. **Předmluva** — purpose, intended audience, ethical framework, methodology of use. Already shipped.
2. **Úvod do epistemické anihilace** — definitions, historical context (from Sokrates through Lifton to filter bubbles), theoretical foundations, methodological notes. Already shipped.
3. **Základní kategorie epistemických manipulací** — fundamental taxonomic units. The most important section for everyday use. Three chapters: academic intellectual manipulation techniques (13 techniques, the focus of our incremental publication), epistemic delegitimization scenarios, and advanced educational implementation. Already shipped, with per-technique deep-dives in progress.
4. **Terminální protokoly** — complex sequences leading to systematic epistemic destruction. High-risk material. Currently in preparation; access will be tiered.
5. **Ultramární techniky fundamentální dekonstrukce** — 150 techniques planned. Highest-risk material. Restricted-access publication only after IRB framework is finalized.
6. **Klinické aplikace a diagnostika** — diagnostic indicators, therapeutic approaches, prevention strategies. In preparation.
7. **Teoretické a metakonceptuální reflexe** — philosophical implications and interdisciplinary perspectives. In preparation.
8. **Přílohy** — master technique index, anonymized case studies, training methodology, glossary cross-references. In preparation.

The first three sections are public from day one. The remaining five are gated by access tier and will be published incrementally as ethical review and editorial work complete.

## The eight glossary entries

The kompendium is supported by eight new glossary entries shipped today as part of the platform's main [glossary](@/glossary/_index.md):

- [Epistemická anihilace](@/glossary/epistemicka-anihilace.md) — the central concept
- [Kognitivní anihilace](@/glossary/kognitivni-anihilace.md) — its cognitive sibling
- [Taxonomie EA](@/glossary/taxonomie-ea.md) — the classification system itself
- [Anankastický režim](@/glossary/anankasticky-rezim.md) — terminal cognitive rigidity state
- [Kognitivní anti-rekurzivita](@/glossary/kognitivni-anti-rekurzivita.md) — failure of meta-cognitive recursion
- [Epistemická alienace](@/glossary/epistemicka-alienace.md) — alienation from one's own cognition
- [Ontologická anihilace](@/glossary/ontologicka-anihilace.md) — destruction of basic categories of being
- [Metakognitivní destrukce](@/glossary/metakognitivni-destrukce.md) — impairment of self-reflective capacity

These are written in English with Czech terminology preserved, since the glossary is the platform's bilingual interface layer. The kompendium articles themselves are in Czech.

## Per-technique deep-dives

Beyond the section-level chapters, each documented technique gets a **standalone deep-dive article** at [/kompendium/techniques/](@/kompendium/techniques/_index.md). These articles follow a uniform template:

- **Identification** — EA code, category, access level
- **Definition** — concise framing
- **Operational mode** — mechanism by which the technique works
- **Phenomenological signs** — what the subject experiences
- **Detection markers** — what an outside observer can recognize
- **Risk contexts** — where the technique typically appears
- **Neutralization strategies** — individual and institutional defenses
- **Case studies** — anonymized examples
- **Relationship to other techniques** — conjunctions, escalation chains, alternatives
- **Reference into the kompendium** — cross-link to the parent chapter

The first deep-dive — [EA-1.1.1 Selektivní expozice](@/kompendium/techniques/ea-1-1-1-selektivni-expozice.md) — ships today as the **template** for the remaining twelve in Chapter 1, then for the rest of the taxonomy.

## How it integrates with the platform

The kompendium isn't an isolated artifact. It connects to the rest of Prismatic in three concrete ways.

**Decision Engine calibration.** The {{ cross_link(path="/hub/dd/decisions/", text="Decision Engine") }} explicitly treats indicators of epistemic manipulation as **negative confidence signals** during calibration. When a source displays markers consistent with kompendium-classified manipulation patterns, its evidential weight is reduced, regardless of its formal credentials. This is technically minor — a few additional features in the calibration model — but conceptually significant: it means the kompendium directly affects how the platform reasons about source quality.

**Color Team adversarial simulation.** The [Color Teams](@/glossary/color-teams.md) framework, particularly the Red Team adversarial simulation roles, draws scenarios from the kompendium taxonomy. When we test the platform's resilience to epistemic adversarial inputs, we use the kompendium as the threat catalog.

**NABLA Infinity defensive correspondences.** The [NABLA Infinity](@/glossary/nabla-infinity.md) epistemic pipeline implements structural defenses corresponding to specific kompendium neutralization strategies. Source diversity checks correspond to defenses against EA-1.1.1 selective exposure. Explicit falsifiability tracking corresponds to defenses against EA-1.3.1 immunization. Provenance auditing corresponds to defenses against EA-1.3.3 thematic diversion.

This isn't decoration. The kompendium **shapes the architecture** of the platform's epistemic operations.

## What we're not doing

A few things this announcement is **not**:

- **It's not a how-to.** The kompendium describes mechanisms for the purpose of detection and intervention. It does not provide operational guidance for inducing epistemic damage. Sections that contain higher-risk material are gated and will be published only with adequate ethical oversight.
- **It's not a moral panic.** The kompendium treats epistemic damage as a **structural risk** to be analyzed and mitigated, not as a sensational threat to be feared. The tone is forensic, not alarmist.
- **It's not finished.** Two sections out of eight are public. Three more are in active drafting. Two more await ethical review. The kompendium will be incomplete for years. That's intentional — taxonomies in this space should grow with the field, not freeze prematurely.

## Reading order

If you're new to the material, the recommended order is:

1. Start at [the kompendium hub](@/kompendium/_index.md) for orientation.
2. Read [01 Předmluva — Účel kompendia](@/kompendium/01-predmluva/ucel-kompendia.md) for context, then [Etické aspekty](@/kompendium/01-predmluva/eticke-aspekty.md) before going further.
3. Move to [02 Úvod — Definice](@/kompendium/02-uvod/definice.md) for foundational concepts. The [historical context](@/kompendium/02-uvod/historicky-kontext.md) is optional but contextualizes the project significantly.
4. Read [03.1 Akademické techniky](@/kompendium/03-zakladni-kategorie/kapitola-1.md) for the taxonomic core.
5. Browse [techniques/](@/kompendium/techniques/_index.md) for per-technique deep-dives as they're published.

If you're a clinician encountering a specific case, jump directly to [03.1](@/kompendium/03-zakladni-kategorie/kapitola-1.md) and use the EA codes to locate relevant per-technique articles.

If you're a researcher building on this work, [02.4 Metodologické poznámky](@/kompendium/02-uvod/metodologicke-poznamky.md) is the entry point — it explicitly exposes our classification criteria, validation principles, and known limitations.

## What ships next

The next twelve per-technique articles complete Chapter 1 — the academic intellectual manipulation techniques (EA-1.1.2 through EA-1.5.2). After that, we begin Chapter 2 (delegitimization scenarios) and the diagnostic indicators in Section 06.

The roadmap is at the [techniques index](@/kompendium/techniques/_index.md) and updates with each new publication.

If you're a qualified specialist who wants to contribute case studies, methodological refinements, or translation review, get in touch via the contact links at the bottom of any kompendium page.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Kompendium](@/kompendium/_index.md) | [Glossary](@/glossary/_index.md) | [Philosophy](@/philosophy/_index.md) | [Developer Portal](@/developers/_index.md)
