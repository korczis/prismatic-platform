+++
title = "Reality-Modeling Substrate"
description = "A system designed to represent contested, incomplete, and changing ground-truth — not a database of facts, but a medium for reasoning about which facts are supported by which evidence under which conditions."
date = "2026-05-14"
updated = "2026-05-14"
weight = 33
template = "page.html"

[extra]
concept_family = "infrastructure"
canonical_term = "reality-modeling substrate"
short_definition = "Infrastructure for reasoning about contested ground-truth — storing claims with provenance, not facts."
author = "Tomáš Korcak (korczis)"
date_modified = "2026-05-14"
quality_score = 93
academic_tier = "primary"
image = "/images/concepts/reality-modeling-substrate.png"
image_alt = "Reality-modeling substrate — contested ground-truth representation"
keywords = [
  "reality modeling", "contested truth", "incomplete information", "ground-truth",
  "provenance", "claim representation", "evidence storage", "conflicting sources",
  "temporal truth", "temporal reasoning"
]
related_terms = [
  "epistemic-systems", "cognitive-operating-systems", "graph-native-cognition",
  "propagation-analysis", "cognitive-cartography"
]
tags = ["concept", "pillar", "substrate", "reality"]
see_also = ["glossary/reality-modeling-substrate"]

search_engine_answer = "Reality-modeling substrate is the architectural layer designed to represent contested, incomplete, and time-varying ground-truth — not a database of facts, but a medium for storing alternative claims with sources, confidence, provenance, and contradiction-links. It enables reasoning about which claims are true under which conditions, not asserting absolute truth. Ground-truth is context-dependent and temporal: Company X is owned by Y in 2024 but false after 2025 acquisition; substrate captures both with evidence. Three design properties: claims are stored as typed edges with provenance (source, timestamp, confidence distribution), contradictions are explicit first-class nodes (never resolved by averaging or voting), and temporal reasoning tracks when claims were true, when they became false, and what evidence supports transitions. In Prismatic, implemented across prismatic_knowledge (graph substrate with temporal edges and provenance), prismatic_epistemics (confidence tracking and source aggregation), and prismatic_inference (temporal projection and context-dependent reasoning). Used for due diligence (company ownership evolves, sources conflict), sanctions compliance (status changes, appeals reverse designations), beneficial-ownership discovery (structure evolves across jurisdictions and time), and intelligence operations where ground-truth is legitimately contested and temporal."

key_facts = [
  "Reality-modeling substrate stores claims as typed edges with provenance, not asserted facts — every claim carries its source, timestamp, and confidence distribution.",
  "Contradictions are explicit first-class nodes in the graph, not resolved by averaging or voting — operators see conflicting evidence.",
  "Temporal reasoning tracks when claims were true and when they became false — company ownership structure evolves, sanctions status changes, designations are appealed.",
  "Ground-truth is context-dependent: 'Company X is owned by Y' is true in 2024 but false in 2025 after acquisition; substrate captures both with evidence.",
  "In Prismatic, implemented across prismatic_knowledge (graph substrate with temporal edges), prismatic_epistemics (confidence tracking), and prismatic_inference (temporal projection).",
  "Reality-modeling substrate is foundational to epistemic systems, graph-native cognition, and propagation analysis — it enables all downstream reasoning disciplines."
]

takeaways = [
  "Build ground-truth representation as claims with provenance, not as asserted facts — make uncertainty and contradiction visible from the substrate up.",
  "Add temporal dimension to your claims — track when they were true, when they stopped being true, and what evidence supports transitions.",
  "Store contradictions explicitly in the substrate, never resolved by consensus — let operators see conflicting evidence and make informed decisions.",
  "For due diligence, compliance, and intelligence work, reality-modeling substrate is the architectural pattern that prevents false certainty from contaminating downstream reasoning."
]

search_keywords = [
  "reality-modeling substrate", "contested truth", "ground-truth representation",
  "claim provenance", "evidence storage", "conflicting sources",
  "temporal reasoning", "knowledge representation", "incomplete information",
  "time-varying truth", "provenance tracking"
]
+++

## Definition

**Reality-modeling substrate** is the architectural layer designed to represent contested, incomplete, and time-varying ground-truth. It is not a database of facts. It is a medium for storing alternative claims with their sources, confidence, provenance, and contradiction-links. The substrate enables reasoning about which claims are true under which conditions, not asserting absolute truth.

## How it works

A reality-modeling substrate has three observable properties:

1. **Claims are entities, not facts.** Instead of storing "Entity X is beneficial owner of Company Y" as a fact in a table, the substrate stores: "Claim C123 (source: corporate registry, date: 2026-05-10, confidence: 0.95) states that Entity X is beneficial owner of Company Y." If a different source claims Entity X is not the beneficial owner, both claims are stored with metadata.

2. **Contradiction is visible, not hidden.** When two claims contradict, the substrate creates a contradiction-node linking them. The contradiction is a first-class entity that can be queried, analyzed, and resolved. Resolution is not deletion of one claim; it is marking one as obsolete (newer evidence superseded it) or both as unresolved (contradiction persists).

3. **Reasoning happens in the query layer, not the storage layer.** The substrate does not decide which contradictory claim is "true." Queries apply domain logic: "For sanctions screening, prefer official lists over news; for beneficial ownership, prefer registries over self-report." Different queries may reach different conclusions from the same claims.

In Prismatic, the reality-modeling substrate is `apps/prismatic_knowledge/` (graph store), `apps/prismatic_inference/` (query layer), and `apps/prismatic_nabla/` (confidence framework).

## Why it matters

Three operational advantages distinguish reality-modeling substrates from traditional databases:

- **Auditability under challenge.** If a finding is challenged, a traditional database can only show a fact. A reality-modeling substrate can show: "Finding was based on claims from sources A, B, C. Source A is official registry (false-positive rate 0.001). Source B is news article (false-positive rate 0.15). Source C is OSINT (false-positive rate 0.30). Aggregation logic weighted A 40%, B 35%, C 25%. Result: 87% confidence." The auditor can interrogate every piece.

- **Graceful handling of incomplete data.** If a key source is unavailable (website down, API timeout), a traditional system breaks or returns stale data. A reality-modeling substrate returns findings based on available sources: "Confidence is 61% because we have sources B and C but not A. Recommend review once A is available."

- **Automatic revalidation on retraction or update.** When source A retracts a claim or updates it, the substrate propagates: "One source changed. Aggregate confidence changed from 87% to 71%. Recommendation may change from 'High Risk' to 'Moderate Risk.' Automatically notified."

## Examples

**Example 1 — Beneficial ownership with temporal contradictions.** Entity X acquired Company Y on 2026-02-01 (per acquisition agreement). On 2026-03-15, corporate registry updated to show Entity X as owner. On 2026-04-20, Entity X divested Company Y. The registry has not updated yet. Reality-modeling substrate stores all three claims with dates. A query as of today returns: "Currently registered owner is Entity X (as of 2026-03-15), but divested entity was removed from ownership on 2026-04-20 per divestment agreement." Timestamp-aware, contradiction-visible.

**Example 2 — Sanctions with jurisdictional variation.** Entity X is on EU sanctions list but not on US sanctions list. Traditional database must choose one (duplicate entity, use date field, etc.). Reality-modeling substrate stores: "Claim A: Entity X is sanctioned (source: EU list, jurisdiction: EU, date: 2026-05-01). Claim B: Entity X is not sanctioned (source: US list, jurisdiction: US, date: 2026-05-01)." Query "is Entity X sanctioned?" returns "Jurisdiction-dependent: EU yes, US no."

**Example 3 — In Prismatic.** An M&A case uses 40 sources. Source 10 is OSINT adapter reporting beneficial owner X. Later, Source 20 (corporate registry update) shows beneficial owner X was removed. Substrate marks Source 10 claim as superseded. Findings depending on Source 10 are invalidated. Analyst is notified: "1 beneficial owner finding invalidated due to source update. Case confidence changes from 92% to 88%."

## Failure modes

Reality-modeling substrates can explode in complexity and create decision paralysis.

- **Contradiction-overwhelming.** If every claim and its contradiction is equally visible, the analyst sees 1000 contradictions and cannot decide. Substrate must aggregate contradictions and apply domain logic to reduce noise. Prismatic applies [epistemic systems](@/concepts/epistemic-systems.md) logic to weight contradictions by source type.

- **Temporal explosion.** Tracking claims at every timestamp creates massive history. Queries become slow. Prismatic mitigates with temporal windows (only recent sources matter) and snapshot aggregation (compute aggregate at decision-time, archive historical snapshots).

- **Analysis paralysis.** "We don't have enough evidence to decide" can lead to indefinite delay. Reality-modeling substrates must pair with decision gates that set confidence thresholds and require action even under uncertainty.

## Differences from related ideas

- **vs. Traditional databases** — traditional databases store facts. Reality-modeling substrates store claims with provenance.
- **vs. Version control systems** — version control tracks code/file changes. Substrates track claim and evidence changes.
- **vs. Blockchain/immutable logs** — blockchains are immutable. Substrates allow marking claims as superseded or retracted.

## Related concepts

- [Epistemic Systems](@/concepts/epistemic-systems.md) — the confidence framework for claims.
- [Cognitive Operating Systems](@/concepts/cognitive-operating-systems.md) — the platform built on top.
- [Propagation Analysis](@/concepts/propagation-analysis.md) — how claim changes propagate.

## Where this lives in the Prismatic codebase

- `apps/prismatic_knowledge/` — claim storage and contradiction tracking.
- `apps/prismatic_inference/` — query layer and reasoning.
- `apps/prismatic_nabla/` — confidence aggregation.

## Further reading

- [Graph-Native Cognition concept](@/concepts/graph-native-cognition.md) — the storage layer.
- [Epistemic Systems concept](@/concepts/epistemic-systems.md) — confidence framework.
