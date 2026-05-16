+++
title = "Topology Intelligence vs Traditional Business Intelligence"
description = "Why averages, ranks and dashboards miss the questions that matter for due diligence, attack-surface management, and propaganda analysis — and what changes when analysis is done over the structure of connections rather than the values of nodes."
date = "2026-05-14"
updated = "2026-05-14"
weight = 20
template = "page.html"

[extra]
comparison_type = "analytics-paradigm"
left = "Topology Intelligence"
right = "Traditional Business Intelligence"
author = "Tomáš Korcak (korczis)"
date_modified = "2026-05-14"
quality_score = 95
academic_tier = "primary"
image = "/images/comparisons/topology-vs-bi.png"
image_alt = "Side-by-side comparison of topology intelligence and traditional business intelligence"
keywords = [
  "topology intelligence vs BI", "graph analytics vs business intelligence",
  "network analytics", "centrality vs ranking", "due diligence analytics",
  "BI limitations", "alternatives to dashboards"
]
related_terms = ["topology-intelligence", "graph-native-cognition", "explainable-topology-intelligence"]
tags = ["comparison", "analytics", "BI", "graph"]
see_also = ["concepts/topology-intelligence", "concepts/graph-native-cognition"]

search_engine_answer = "Traditional business intelligence and topology intelligence answer different questions. BI computes aggregates over tabular data and presents dashboards: revenue trending, cohort retention, funnel analysis. BI excels when data is naturally tabular (independent rows) and questions are numerical ('what is the average?'). Topology intelligence analyzes systems by the shape of connections, answering structural questions: Who is the real power broker? (betweenness centrality), What single point of failure exists? (articulation points), Which communities will be affected? (community detection). BI's primitive is aggregate-summarize-rank. Topology intelligence's primitive is traversal-measure-interpret. BI stores in columnar warehouses. Topology intelligence stores in property graphs. BI is correct for revenue, customer, transaction analysis. Topology intelligence is correct for ownership chains, supply-chain resilience, attack-surface prioritization."

key_facts = [
  "BI's primary data unit is a row in fact table with dimensions; topology intelligence's unit is an edge between typed entities.",
  "BI answers 'What is X for population P over time T?'; topology intelligence answers 'What changes if I remove this node from network N?'",
  "BI storage is columnar warehouses (Snowflake, BigQuery); topology intelligence storage is property graphs (KuzuDB, Neo4j).",
  "BI's primary deliverable is a dashboard with charts; topology intelligence's deliverable is phase diagram plus annotated graph.",
  "BI uses hierarchical dimensions (date, region, product); topology intelligence uses topological dimensions (centrality, community, articulation).",
  "When the question is structural (organization bottlenecks, supply-chain risks), BI misses the answer but topology intelligence finds it."
]

takeaways = [
  "Use BI for revenue, customer, and transaction analysis where entities are independent and questions are numerical.",
  "Use topology intelligence for structural questions where entities are inter-dependent and the answer is a role, path, or community.",
  "Realistic deployment coexists: revenue KPIs run on BI, due-diligence entity graphs run on topology intelligence stack.",
  "The biggest hidden risk is asking a topology question with a BI tool and getting a plausible but wrong answer."
]

search_keywords = [
  "topology intelligence vs business intelligence", "graph analytics", "network analysis",
  "when to use topology", "BI limitations", "centrality analysis", "structural analysis"
]
+++

## The other thing

**Traditional business intelligence (BI)** is the discipline of computing aggregates over tabular data and presenting them in dashboards. The canonical operations are *filter, group, aggregate, rank*. The canonical tools are SQL warehouses (Snowflake, BigQuery, Redshift), semantic layers (dbt, Looker, Cube), and dashboard front-ends (Tableau, Power BI, Metabase, Superset). BI has been the dominant pattern for analytical work for forty years and is the right tool for the problems it was designed for: revenue trending, cohort retention, funnel analysis, operational reporting against a known data model.

### Where BI is the right answer

BI is the correct paradigm when:
- The data is naturally **tabular** and the entities are independent rows.
- The questions are about **values**, **totals**, **ranks**, and **trends**, not about **structure**.
- The relationships between rows are **few and explicit** (foreign keys to dimension tables).
- The audience expects a **dashboard**, not an explanation.

These describe the vast majority of operational analytical work. BI is not going anywhere; nor should it.

## The Prismatic concept

**Topology intelligence** is the analysis of a system by the **shape** of its connections — its centralities, cycles, bridges, communities, and reachability — rather than by the values of the individual nodes. Where BI asks *what is this row worth?*, topology intelligence asks *what does removing this row break?*

See [the full concept page](@/concepts/topology-intelligence.md) for mechanism, examples, and code references.

## Side-by-side

| Axis | Traditional BI | Topology Intelligence |
|------|----------------|------------------------|
| **Primary data unit** | Row in a fact table | Edge between typed entities |
| **Primary operation** | Filter, group, aggregate | Traversal, centrality, community detection |
| **Primary deliverable** | Dashboard with charts | Phase diagram + annotated graph |
| **Question shape** | "What is X for population P over time T?" | "What changes if I remove this node from network N?" |
| **Latency model** | Pre-aggregated cubes; sub-second query | Pre-computed invariants; sub-second query for indexed measures |
| **Schema evolution** | Star/snowflake; expensive to restructure | Add edge type; cheap incremental |
| **Causal interpretability** | Correlations only | Reachability and structural causation |
| **Dimensions** | Hierarchical (date, region, product) | Topological (centrality, community membership, articulation status) |
| **Anomaly definition** | Outlier on a metric | Outlier on a structural role |
| **Counterfactual** | "What if revenue grew 10%?" | "What if supplier X is removed?" |
| **Storage substrate** | Columnar warehouse | Property-graph store ([Kuzu](@/glossary/kuzudb.md), [Neo4j](https://neo4j.com/)) |
| **Audience** | Operations, finance | Investigators, security teams, M&A analysts |

## Where each one wins

**BI wins** when:
- The answer to the question is a **number** or a **ranked list**.
- The entities are **independent in the relevant sense** (customers, transactions, line items).
- The question is **operational rather than structural**: "how are sales doing this quarter?".
- The reader is a **non-analytical stakeholder** who needs a dashboard.

**Topology intelligence wins** when:
- The answer to the question is a **role**, a **structure**, or a **path**.
- The entities are **inter-dependent** in a way that matters (suppliers, accounts, sanctioned-list adjacencies, attack-surface assets).
- The question is **structural**: "what is our single point of failure?", "who is the structural broker between these communities?", "which subsidiary's removal would disconnect 30% of the corporate group?".
- The reader is an **investigator** who needs the *why* alongside the *what*.

## What this comparison is *not* claiming

- It is not claiming that BI is dying. The vast majority of analytical work is and will remain BI work.
- It is not claiming that BI cannot be made to do some topology work via SQL recursion. It can, badly. The point is that the operational vocabulary, the storage substrate, and the visualisation idioms of BI are wrong for topology work, not that the math is impossible.
- It is not claiming that topology intelligence is universally applicable. Topology over a poorly-connected entity set is useless. The discipline includes knowing when the question is genuinely topological.

## Realistic deployment

In Prismatic, BI and topology intelligence coexist by domain. Revenue trending against KPIs runs on a BI stack. [OSINT investigation](@/dd/osint-integration.md), [due-diligence entity exploration](@/dd/methodology.md), [Perimeter EASM asset graphs](@/glossary/easm.md), and [propagation analysis](@/concepts/propagation-analysis.md) run on the topology-intelligence stack. The two share authentication, governance, and observability infrastructure but maintain distinct query languages and visualisation idioms because the audiences ask different shapes of question.

## Further reading

- Newman, *Networks: An Introduction* (Oxford, 2018) — the foundational network-science text.
- Kimball & Ross, *The Data Warehouse Toolkit* (Wiley, 2013) — the canonical BI text.
- [Topology Intelligence concept page](@/concepts/topology-intelligence.md) — the full Prismatic-side definition.
- [Perimeter EASM capability](@/capabilities/easm.md) — the most-developed topology-intelligence deployment in Prismatic.
