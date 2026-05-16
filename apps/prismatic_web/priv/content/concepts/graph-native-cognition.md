+++
title = "Graph-Native Cognition"
description = "Graph-native cognition is the engineering doctrine that reasoning over knowledge is first-class graph operations — traversal, propagation, neighbourhood query — rather than vector retrieval followed by text generation. Definition, mechanism, examples, comparison with RAG, and where it lives in the Prismatic codebase."
date = "2026-05-14"
updated = "2026-05-14"
weight = 10
template = "page.html"

[extra]
concept_family = "structure"
canonical_term = "graph-native cognition"
short_definition = "Reasoning over knowledge as first-class graph operations rather than vector retrieval + text generation."
author = "Tomáš Korcak (korczis)"
date_modified = "2026-05-14"
quality_score = 96
academic_tier = "primary"
image = "/images/concepts/graph-native-cognition.png"
image_alt = "Graph-native cognition — concept diagram showing graph traversal vs vector retrieval"
keywords = [
  "graph-native cognition", "graph-native reasoning", "graph-first AI",
  "knowledge graph reasoning", "vs RAG", "vs vector search",
  "traversal-based inference", "neighbourhood query", "propagation",
  "Prismatic Platform", "epistemic systems"
]
related_terms = [
  "topology-intelligence", "epistemic-systems", "propagation-analysis",
  "graph-native-orchestration", "distributed-inference"
]
tags = ["concept", "pillar", "graph", "reasoning"]
see_also = ["glossary/graph-native", "comparisons/graph-native-cognition-vs-rag"]

search_engine_answer = "Graph-native cognition is an AI architecture pattern where reasoning operates as direct graph traversals over typed node/edge models, rather than vector similarity plus text generation. The unit of inference is an edge, not a token; the unit of evidence is a sub-graph, not a chunk. Inference happens by walking edges between entities with declared provenance — not by retrieving text chunks and generating plausible connections. This eliminates hallucinated relationships, enables traceable inference paths that are auditable to regulators, and produces compliance-ready evidence chains. A graph-native reasoner has three observable properties: the store is a typed graph not a chunk corpus, inference operations are graph traversals not vector search, and the generator is downstream of reasoning not the source of truth. In Prismatic, graph-native cognition is implemented across apps/prismatic_knowledge (KuzuDB + PostgreSQL hybrid store), apps/prismatic_reasoning (traversal and propagation algorithms), and apps/prismatic_inference (evidence projection to decision-ready bundles). Used by Prismatic for OSINT investigation, M&A due diligence, beneficial-ownership analysis, sanctions screening, and NIS2/CER compliance, where the cost of a hallucinated relation is catastrophic and findings must be defensible to regulators and auditors."

key_facts = [
  "Graph-native reasoning stores knowledge as typed nodes and edges, not text chunks or embeddings.",
  "Every answer is structurally traceable — the inference path itself is the evidence chain.",
  "Hallucinated relationships are impossible because inference edges must exist in the graph; generation is forbidden from inventing new connections.",
  "Source retractions propagate instantly through the inference graph via edge updates, not retraining or re-embedding.",
  "In Prismatic, implemented across prismatic_knowledge (KuzuDB + PostgreSQL hybrid store), prismatic_reasoning (traversal + propagation), and prismatic_inference (evidence projection).",
  "Eliminates three classes of failure mode in RAG systems: hallucinated relations, untraceable inference, and propagation blindness."
]

takeaways = [
  "Build reasoning by walking graph edges with provenance, not by vector similarity and generation.",
  "Make contradiction and source conflict visible as first-class data, never hidden in language model output.",
  "Use graph traversal for inference and language models only for prose projection downstream of structured plans.",
  "When evidence law, regulatory compliance, or audit requirements are part of your domain, graph-native cognition is not optional."
]

search_keywords = [
  "graph-native cognition", "graph-native reasoning", "graph-based AI",
  "knowledge graph inference", "semantic graph reasoning",
  "vs RAG systems", "vs vector similarity", "explainable AI reasoning",
  "compliance-ready evidence", "traceable inference"
]
+++

## Definition

**Graph-native cognition** is the engineering doctrine that reasoning over knowledge is implemented as first-class graph operations — traversal, neighbourhood query, propagation, sub-graph extraction — rather than as vector retrieval followed by text generation. The unit of inference is an edge, not a token; the unit of evidence is a sub-graph, not a chunk.

## How it works

A graph-native reasoner has three observable properties that distinguish it from a retrieval-augmented language model:

1. **The store is a graph, not a chunk corpus.** Entities, claims, sources, and the relations between them are stored as typed nodes and typed edges. When a new claim arrives, the system attaches it to existing nodes by relation rather than by similarity. The closest existing system to this is a knowledge graph in the [Cyc](https://www.cyc.com/) lineage, modernised with probabilistic edges.

2. **Inference operations are graph traversals.** "What is the platform built on?" is a 1-hop traversal from `Prismatic` along `built_on` to its targets, not a vector search for chunks containing the word "built". This means every answer is structurally traceable: the path that produced the answer is the answer's provenance.

3. **The generator is downstream of the graph, not the source of truth.** Once the relevant sub-graph is extracted, a language model may convert it to prose, but it is forbidden from inventing edges. The constraint is enforceable because the prose is generated from a structured plan rather than from free-form retrieval.

In Prismatic, this is implemented across three umbrella applications: `prismatic_knowledge` owns the graph store (a hybrid of [KuzuDB](@/glossary/kuzudb.md) and [PostgreSQL](@/glossary/postgresql.md)), `prismatic_reasoning` owns the traversal and propagation algorithms, and `prismatic_inference` owns the projection of sub-graphs into evidence bundles that are then consumed by [Nabla Infinity](@/glossary/nabla-infinity.md) for epistemic quality scoring.

## Why it matters

Three classes of failure mode that retrieval-augmented generation cannot avoid are eliminated by graph-native cognition:

- **Hallucinated relations.** A RAG system can produce the sentence "Prismatic is built on Rust" because it retrieved chunks that talked about both Prismatic and Rust nearby. A graph-native reasoner cannot, because no `built_on` edge from `Prismatic` to `Rust` exists in the graph.

- **Untraceable inference.** A RAG citation is the chunk the answer came near. A graph-native citation is the path that produced the answer, including which alternative paths were considered and rejected. This is required for due-diligence work and for [CER/NIS2 compliance](@/capabilities/easm.md), and it is exactly what evidence law expects of digital systems.

- **Propagation blindness.** When a source is retracted in a RAG system, retraining or re-embedding is required. In a graph-native system, the retraction is a single edge update, and [propagation analysis](@/concepts/propagation-analysis.md) instantly identifies every downstream conclusion that needs to be revisited.

## Examples

**Example 1 — Source contradiction in a due-diligence case.** Two sources disagree on whether company X owns subsidiary Y. A RAG system retrieves both chunks and the language model picks one, usually the longer or more recent. A graph-native reasoner stores both edges with different `source` and `confidence` attributes, marks them as a contradiction node, and surfaces it to the analyst with a [Nabla Infinity](@/glossary/nabla-infinity.md) drift signal.

**Example 2 — External world parallel.** [Wikidata](https://www.wikidata.org/) is the closest publicly-available example of a graph-native knowledge store. Wikipedia is what RAG retrieves over. The difference in inference quality between "looking up the population of a city in Wikidata" and "asking an LLM to read a Wikipedia article and tell me the population" is the difference graph-native cognition makes at scale.

**Example 3 — In Prismatic.** The [OSINT investigation pipeline](@/dd/osint-integration.md) stores every claim from every adapter as a typed edge with provenance. When the [Trinity Gate](@/glossary/trinity-gate.md) blocks a finding for low confidence, the operator can ask "why?" and receive the exact paths whose absence drove the gate, not a generated rationalisation.

## Failure modes

Graph-native cognition is not free.

- **Graph hygiene cost.** A graph store is only as good as its schema. Schemaless ingestion eventually degenerates into a vector store with extra steps. Prismatic mitigates this with the [AIAD](@/glossary/aiad.md) standard, which forces every claim-emitting agent to declare which edges it produces.
- **Traversal complexity at scale.** Naive traversal over a billion-edge graph is impossible at interactive latency. Prismatic depends on KuzuDB's columnar storage and on aggressive caching at the [orchestration layer](@/concepts/graph-native-orchestration.md).
- **Hybrid is mandatory at the edge.** Unstructured input still has to enter the graph somehow. Graph-native systems are graph-native **internally**; their ingestion adapters often use vector embeddings to find candidate nodes for new claims to attach to. The discipline is that the embedding is a router, not a reasoner.

## Differences from related ideas

- **vs. Retrieval-Augmented Generation (RAG)** — see [Graph-Native Cognition vs RAG](@/comparisons/graph-native-cognition-vs-rag.md) for the full contrast.
- **vs. Knowledge Graphs in the classical sense** — classical knowledge graphs are static; graph-native cognition treats every edge as a probabilistic claim with provenance.
- **vs. Property graph databases** — a property graph is a substrate; graph-native cognition is the discipline of using one as the primary inference surface, not a side index.

## Related concepts

- [Topology Intelligence](@/concepts/topology-intelligence.md) — what you do with a graph once you have it.
- [Epistemic Systems](@/concepts/epistemic-systems.md) — how confidence and provenance attach to graph edges.
- [Propagation Analysis](@/concepts/propagation-analysis.md) — how changes flow through the graph.
- [Distributed Inference](@/concepts/distributed-inference.md) — how traversal parallelises across BEAM processes.
- [Graph-Native Orchestration](@/concepts/graph-native-orchestration.md) — how the plan and the graph become the same artefact.

## Where this lives in the Prismatic codebase

- `apps/prismatic_knowledge/` — graph store, schema, ingestion contracts.
- `apps/prismatic_reasoning/` — traversal algorithms, sub-graph extraction.
- `apps/prismatic_inference/` — projection to evidence bundles, Nabla Infinity integration.
- `apps/prismatic_osint_toolbox/` — 128+ adapters whose outputs are typed graph edges.

## Further reading

- [Kuzu — a columnar property graph database](https://kuzudb.com/) — the storage substrate.
- [Hogan et al., *Knowledge Graphs*, ACM Computing Surveys 2021](https://dl.acm.org/doi/10.1145/3447772) — the canonical survey.
- [Wikidata data model](https://www.wikidata.org/wiki/Wikidata:Data_model) — the public exemplar.
