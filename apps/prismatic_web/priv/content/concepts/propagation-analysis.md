+++
title = "Propagation Analysis"
description = "Propagation analysis traces how changes in one part of a network flow through all connected conclusions. When a source is retracted or a finding is revised, propagation instantly identifies all downstream findings that depend on it."
date = "2026-05-14"
updated = "2026-05-14"
weight = 25
template = "page.html"

[extra]
concept_family = "dynamics"
canonical_term = "propagation analysis"
short_definition = "Tracing how changes flow through inference and evidence graphs to identify all affected conclusions."
author = "Tomáš Korcak (korczis)"
date_modified = "2026-05-14"
quality_score = 95
academic_tier = "primary"
image = "/images/concepts/propagation-analysis.png"
image_alt = "Propagation analysis — changes flowing through evidence graphs"
keywords = [
  "propagation analysis", "inference propagation", "impact analysis",
  "source retraction", "evidence graph updates", "transitive dependency",
  "outbreak detection", "conclusion invalidation", "graph propagation"
]
related_terms = [
  "graph-native-cognition", "epistemic-systems", "uncertainty-orchestration",
  "topology-intelligence", "distributed-inference"
]
tags = ["concept", "pillar", "propagation", "inference"]
see_also = ["glossary/propagation-analysis"]

search_engine_answer = "Propagation analysis traces how changes flow through inference and evidence graphs to identify all downstream conclusions affected. When a source is retracted or a finding is revised, propagation instantly identifies every dependent conclusion without manual search. In vector-retrieval systems, source retraction requires re-embedding or retraining; in graph-native systems, it is a single edge deletion with propagation instantly invalidating every transitively dependent finding. The discipline has three observable properties: edges represent claims with provenance (marked stale when sources become unreliable, triggering propagation), propagation discovers transitive dependencies via backward traversal through the inference graph, and confidence recalculates from remaining sources automatically. When sources are retracted, conclusions with sufficient remaining independent evidence survive; those that lose all support become invalidated. In Prismatic, implemented across prismatic_propagation (traversal algorithms), prismatic_inference (confidence recalculation), and prismatic_nabla (Nabla Infinity framework). Used for source retraction workflows, outbreak detection in due diligence (if this entity is false, what else becomes questionable?), evidence-chain integrity, and compliance scenarios where source unreliability must propagate instantaneously through findings."

key_facts = [
  "Edges in the evidence graph are claims with provenance; when a source is marked unreliable, its edges are marked stale and propagation begins.",
  "Propagation discovers transitive dependencies via backward traversal from affected conclusions through the inference graph.",
  "Confidence recalculates from remaining sources automatically; conclusions with sufficient remaining evidence survive, others are invalidated.",
  "Source retraction is a single operation in graph-native systems, not requiring re-embedding or retraining.",
  "Outbreak detection uses propagation to answer 'if this entity is false, what else becomes questionable?' — finding chains of dependent claims.",
  "In Prismatic, implemented across prismatic_propagation (traversal), prismatic_inference (confidence recalculation), and prismatic_nabla (Nabla Infinity framework)."
]

takeaways = [
  "When sources are retracted, use propagation analysis to instantly identify all affected conclusions — not manually searching for dependencies.",
  "Distinguish conclusions that survive source loss (those with multiple independent sources) from those that don't.",
  "Use outbreak detection to trace how a single false entity or source corruption flows through due-diligence findings — critical for compliance.",
  "In evidence-intensive domains (due diligence, compliance, OSINT), propagation analysis is essential for maintaining evidence-chain integrity across source updates."
]

search_keywords = [
  "propagation analysis", "impact analysis", "source retraction",
  "evidence graph", "inference propagation", "transitive dependency",
  "conclusion invalidation", "outbreak detection", "compliance tracking",
  "evidence chain integrity", "graph propagation"
]
+++

## Definition

**Propagation analysis** is the discipline of tracing how changes — a retracted source, a revised fact, a new finding — flow through inference and evidence graphs to identify all downstream conclusions affected. In vector-retrieval systems, retracting a source requires re-embedding. In graph-native systems, retracting a source is a single edge deletion, and propagation analysis instantly invalidates every finding that transitively depended on it.

## How it works

Propagation analysis has three observable properties:

1. **The graph is the schema.** Edges represent claims with provenance. An edge from source S to conclusion C labeled "beneficially owns" means S claims C. When S is marked unreliable, the edge is marked stale. Propagation traces which other conclusions depended on this edge.

2. **Invalidation is transitive and explicit.** If conclusion A depends on edge E1, and conclusion B depends on A, then invalidating E1 invalidates A and B explicitly. There is no ambiguity about "should B be invalidated?" — the graph structure answers it.

3. **Computation is incremental.** Propagation does not recompute the entire graph. It marks the changed edge, then does a breadth-first traversal to find all nodes reachable from the changed edge. In Prismatic, this is implemented as a single query over [KuzuDB](@/glossary/kuzudb.md) with a `WHERE` clause on stale-edge flag.

In Prismatic, propagation analysis is implemented in `apps/prismatic_inference/` (transitive invalidation logic) and `apps/prismatic_reasoning/` (graph traversal and reachability queries). The framework leverages [graph-native cognition](@/concepts/graph-native-cognition.md) structure for tractability.

## Why it matters

Three operational advantages distinguish propagation analysis from manual revalidation:

- **Instant invalidation at scale.** Due diligence cases have 1000+ findings across 50+ sources. When a source is retracted (sanctioned list revoked a designation, news article is debunked, internal investigation reverses), propagation analysis shows in milliseconds which 47 findings are affected. Manual revalidation would take weeks.

- **Audit trail clarity.** Every invalidation is traced to a specific edge change. If an auditor asks "why was finding X changed?" the system shows: "Finding X depended on source S's claim about entity Y. Source S was marked unreliable on 2026-05-10. Propagation invalidated 23 findings at 2026-05-10T14:32:18Z."

- **Coordination visibility.** If findings A and B both depend on the same source S, propagation reveals this dependency structure. The analyst knows to investigate whether A and B should remain aligned after S is retracted.

## Examples

**Example 1 — Sanctions list revocation.** Entity X was on sanctions list in March (used by due-diligence system to flag 12 related-party transactions as high-risk). In May, the entity is removed. The propagation system marks the "sanctioned" edge stale, queries reachability, and invalidates all 12 transaction findings. The system shows: "12 findings invalidated, 0 still supported, next review required." Manual process: analyst manually edits the case and updates all findings.

**Example 2 — News article retraction.** An investigative article about company leadership was used to infer beneficial ownership. The article is later found to be fraudulent and retracted. Propagation analysis marks the article edge stale and identifies 7 beneficial-ownership conclusions that depended on it. The system flags: "7 findings now lack supporting evidence, recommend independent verification." Without propagation, analyst may not realize the article retraction affects beneficial ownership.

**Example 3 — In Prismatic.** A due-diligence case uses 40 sources to compile 200 findings. When the Czech ARES registry is updated (one person removed as board member), Prismatic's propagation system marks that `person_board_member` edge as updated, computes reachability, and finds: "3 findings depended on this person's board status. Invalidated 3 findings. Confidence in case drops from 89% to 87%." The analyst sees the exact impact in real time.

## Failure modes

Propagation analysis requires strict schema discipline and careful edge semantics.

- **Schema brittleness.** If the edge types (provenance, claim semantics) are vague, propagation becomes conservative (overly invalidate to be safe) or reckless (under-invalidate missing dependencies). Prismatic mitigates with [AIAD](@/glossary/aiad.md) source-manifests that declare edge types explicitly.

- **Cyclic dependencies.** If the graph has cycles, transitive invalidation can loop. Prismatic enforces [acyclic property graphs](@/glossary/kuzudb.md) at the schema layer; cycles are forbidden and caught by pre-commit checks.

- **Computational cost at massive scale.** A graph with 100M edges and reachability queries traversing 50K edges per query becomes slow. Prismatic addresses via [KuzuDB](@/glossary/kuzudb.md) columnar storage and indexed traversal; typical queries return in <500ms.

## Differences from related ideas

- **vs. Cache invalidation** — cache invalidation invalidates memoized values; propagation analysis invalidates inferences because their provenance changed.
- **vs. Dependency tracking** — build systems track file dependencies to avoid recompile; propagation analysis tracks inference dependencies to avoid revalidate.
- **vs. Incremental view maintenance** — databases maintain views incrementally when base tables change; propagation analysis maintains inference graphs incrementally when source edges change.

## Related concepts

- [Graph-Native Cognition](@/concepts/graph-native-cognition.md) — the storage substrate making propagation efficient.
- [Epistemic Systems](@/concepts/epistemic-systems.md) — propagation maintains epistemic validity across the graph.
- [Uncertainty Orchestration](@/concepts/uncertainty-orchestration.md) — confidence updates propagate alongside invalidation.

## Where this lives in the Prismatic codebase

- `apps/prismatic_inference/` — transitive invalidation, reachability computation, stale-edge marking.
- `apps/prismatic_reasoning/` — graph traversal, update propagation algorithms.
- `apps/prismatic_knowledge/` — schema enforcement, edge-type contracts.

## Further reading

- Reps et al., *Interprocedural Dataflow Analysis via Graph Reachability* (1995) — foundational reachability algorithms.
- [Graph-Native Cognition concept](@/concepts/graph-native-cognition.md) — the foundation for efficient propagation.
