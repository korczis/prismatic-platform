+++
title = "Topology Intelligence"
description = "Topology intelligence is the analysis of systems by the shape of their connections rather than by the value of individual nodes — the discipline that lets us reason about networks of belief, infrastructure, and influence with the same vocabulary. Definition, mechanism, comparison with traditional BI, examples, and code references."
date = "2026-05-14"
updated = "2026-05-14"
weight = 20
template = "page.html"

[extra]
concept_family = "structure"
canonical_term = "topology intelligence"
short_definition = "Analysis of systems by the shape of their connections rather than by node values."
author = "Tomáš Korcak (korczis)"
date_modified = "2026-05-14"
quality_score = 96
academic_tier = "primary"
image = "/images/concepts/topology-intelligence.png"
image_alt = "Topology intelligence — concept diagram showing topological invariants of a decision graph"
keywords = [
  "topology intelligence", "explainable topology intelligence",
  "topological invariants", "centrality intelligence", "graph topology",
  "systems analysis", "vs business intelligence", "vs traditional BI",
  "OSINT topology", "due diligence topology", "Prismatic Platform"
]
related_terms = [
  "graph-native-cognition", "propagation-analysis", "bifurcation-intelligence",
  "systems-cartography", "explainable-topology-intelligence"
]
tags = ["concept", "pillar", "topology", "analysis"]
see_also = ["glossary/topology", "comparisons/topology-intelligence-vs-traditional-bi"]

search_engine_answer = "Topology intelligence is the analysis of systems by the shape of their connections rather than by the value of individual nodes — asking which removal breaks the network, not which node is worth the most. It measures topological invariants like betweenness centrality (who is structurally indispensable?), articulation points (whose removal disconnects clusters?), k-core decomposition (where is the densest co-influence?), and strongly connected components (which subsystems are mutually dependent?). Topology intelligence has three operational layers: structural extraction (project a domain onto a typed graph with provenance), topological measurement (compute invariants via algorithms from dynamical systems theory), and interpretation (translate invariants into operational language via domain agents). In Prismatic, topology intelligence is implemented across prismatic_topology_intelligence umbrella with adapters into OSINT data, due diligence entity graphs, and the Perimeter EASM attack-surface graph. Used for supply-chain risk identification, influence network analysis, sanctions-pathway tracing, critical-infrastructure resilience assessment, organizational power-broker detection, and any domain where network structure determines operational risk more than node values."

key_facts = [
  "Topology intelligence answers structural questions: who is indispensable, what single removal breaks the system, where are the cycle-load-bearing members.",
  "Betweenness centrality identifies the real power brokers in influence networks, regardless of token counts or follower metrics.",
  "Articulation-point analysis reveals single points of failure in supply chains, dependencies, and organizational structures.",
  "Community detection plus propagation analysis predicts where misinformation or adversarial influence will concentrate in networks.",
  "In Prismatic, implemented across prismatic_topology_intelligence with graph traversal algorithms, centrality computation, and domain-aware interpretation layers.",
  "The cost of ignoring topology intelligence is invisible until supply-chain disruption, sanctions violations through structural brokers, or policy failures from ignoring load-bearing members."
]

takeaways = [
  "Analyze systems by connection shape, not node values — understand the structure before the content.",
  "Use centrality metrics, articulation-point analysis, and community detection to find hidden power brokers and single points of failure.",
  "Topology intelligence reveals risks invisible to traditional business intelligence — the structural fragility that balance sheets cannot show.",
  "When dealing with networks of influence, supply chains, compliance pathways, or organizational structures, topological invariants drive decision-readiness."
]

search_keywords = [
  "topology intelligence", "network topology analysis", "graph topology",
  "centrality analysis", "betweenness centrality", "articulation points",
  "network resilience", "single point of failure", "supply chain topology",
  "organizational structure analysis", "influence network"
]
+++

## Definition

**Topology intelligence** is the analysis of a system by the **shape** of its connections — its centralities, cycles, bridges, communities, and reachability — rather than by the values of the individual nodes. Where business intelligence asks *what is this row worth?*, topology intelligence asks *what does removing this row break?*

## How it works

Topology intelligence has three operational layers in Prismatic.

1. **Structural extraction.** A subject domain — a corporate ownership chain, a software dependency tree, a propaganda network, an attack surface — is projected onto a typed graph with provenance on every edge. This is the [graph-native cognition](@/concepts/graph-native-cognition.md) substrate.

2. **Topological measurement.** Algorithms over the graph compute invariants: betweenness centrality (who is structurally indispensable?), articulation points (whose removal disconnects the network?), k-core decomposition (where is the densest co-influence cluster?), strongly connected components (which subsystems are mutually dependent?), spectral gap (how robust is consensus likely to be?).

3. **Interpretation.** Invariants are translated into operational language: "this account is the structural broker between cluster A and cluster B", "this supplier is an articulation point — losing them disconnects 32% of the operation", "the consensus dynamics on this debate graph are bistable, expect polarisation". The interpretation step is owned by domain agents under the [AIAD](@/glossary/aiad.md) standard so the topology metric is never reported alone.

The platform implements topology intelligence in the `prismatic_topology_intelligence` umbrella application, with adapters into [OSINT](@/glossary/osint.md) data, [due diligence](@/glossary/due-diligence.md) entity graphs, and the [Perimeter EASM](@/glossary/easm.md) attack-surface graph.

## Why it matters

Three classes of question collapse to the same machinery once you have topology intelligence:

- **"Who is the real power broker?"** — answered by betweenness centrality over an influence graph, not by counting Twitter followers.
- **"What single point of failure does our supply chain have?"** — answered by articulation-point analysis over the supplier dependency graph, not by sorting suppliers by spend.
- **"Where will a misinformation campaign land?"** — answered by community detection plus propagation analysis over a sharing graph, not by sentiment polling.

The cost of *not* doing topology intelligence is invisible until it isn't: the cleanup after a supply-chain disruption, after a sanctions violation that travelled through a topologically central intermediate, after a policy decision that ignored which node was the cycle's load-bearing member.

## Examples

**Example 1 — Czech sanctions screening.** A target entity has clean direct ownership, but topology intelligence over the [ARES registry](@/dd/czech-registries.md) reveals that two seemingly unrelated co-owners both sit on the boards of a third sanctioned entity. The traditional check ("does the entity appear on the sanctions list?") returns clean. The topological check ("does the entity sit within two hops of any sanctioned entity?") returns red.

**Example 2 — Attack surface management.** The [Perimeter EASM](@/glossary/easm.md) module computes betweenness over the asset graph: which subdomain, if compromised, would give an attacker pivot routes to the most other assets? The answer is rarely the obvious one; it is rarely the production database. It is usually a staging environment whose `.env` file leaks credentials shared across services.

**Example 3 — Academic parallel.** [Eigenvector centrality on Twitter](https://en.wikipedia.org/wiki/Eigenvector_centrality) and [Borgatti's network-centrality survey](https://www.sciencedirect.com/science/article/abs/pii/S0378873305000262) established the vocabulary; topology intelligence is the engineering discipline of putting that vocabulary into routine operational use rather than leaving it in academic papers.

## Failure modes

- **Garbage-in invariance.** A topology measure on a poorly-curated graph is worse than no measure at all, because it produces a number that *looks* objective. Prismatic enforces edge-level provenance and [Trinity Gate](@/glossary/trinity-gate.md) quality scoring before any topology invariant is reported.
- **Single-snapshot bias.** Topology invariants over a static snapshot can be misleading; the *change* in invariants over time often matters more. The [bifurcation intelligence](@/concepts/bifurcation-intelligence.md) layer addresses this.
- **Computation cost.** Betweenness on a 10M-edge graph is not interactive. Prismatic uses approximate algorithms ([Brandes' approximation](https://link.springer.com/article/10.1007/s10115-006-0026-0)) and pre-computes node-level invariants in a [supervised refresh loop](@/architecture/supervision-trees.md).

## Differences from related ideas

- **vs. Traditional business intelligence** — see [Topology Intelligence vs Traditional BI](@/comparisons/topology-intelligence-vs-traditional-bi.md) for the full contrast.
- **vs. Network science as a discipline** — network science is a research field; topology intelligence is the operational discipline of using its results in routine decision-making.
- **vs. Social network analysis** — SNA is a special case of topology intelligence restricted to social networks; topology intelligence is domain-agnostic.

## Related concepts

- [Graph-Native Cognition](@/concepts/graph-native-cognition.md) — the substrate topology intelligence runs on.
- [Propagation Analysis](@/concepts/propagation-analysis.md) — what flows over the topology.
- [Bifurcation Intelligence](@/concepts/bifurcation-intelligence.md) — when the topology itself changes character.
- [Explainable Topology Intelligence](@/concepts/explainable-topology-intelligence.md) — the discipline of always returning the path, not just the number.
- [Systems Cartography](@/concepts/systems-cartography.md) — how to render topology intelligence to a human.

## Where this lives in the Prismatic codebase

- `apps/prismatic_topology_intelligence/` — centrality algorithms, community detection, articulation points.
- `apps/prismatic_dd/` — uses topology over corporate entity graphs.
- `apps/prismatic_perimeter/` — uses topology over attack-surface graphs.
- `apps/prismatic_osint_toolbox/` — emits the typed edges that topology intelligence operates on.

## Further reading

- Borgatti, *Centrality and network flow*, Social Networks 27 (2005) 55–71.
- Brandes, *A faster algorithm for betweenness centrality*, J. Mathematical Sociology 25 (2001).
- Newman, *Networks: An Introduction* (Oxford, 2018).
