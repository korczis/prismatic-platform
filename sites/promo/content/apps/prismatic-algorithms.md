+++
title = "Prismatic Algorithms"
weight = 23
[extra]
icon = "calculator"
color = "green"
description = "Algorithm library with graph analysis, scoring engines, and computation primitives"
category = "Foundation"
files = "150"
status = "Production"
author = "Tomas Korcak (korczis)"
reading_time = "6 min"
word_count = 1178
date_created = "2026-02-23"
date_modified = "2026-02-23"
keywords = ["Prismatic", "Algorithms", "Algorithm", "apps", "Foundation", "Prismatic Platform", "PrismaticAlgorithms", "Graph", "Anomaly"]
tags = ["apps", "foundation", "prismatic-algorithms", "prismatic"]
quality_score = 80
see_also = ["technologies", "agents", "glossary"]
image = "/images/sections/apps.png"
image_alt = "Prismatic Algorithms - Prismatic Platform"
+++

## Abstract

Prismatic Algorithms provides the computational foundation of the Prismatic Platform, implementing graph algorithms, scoring engines, statistical functions, and computation primitives used across [security rating](@/glossary/security-rating.md) computation, threat analysis, [entity resolution](@/glossary/entity-resolution.md), and anomaly detection. The library implements four algorithm families: graph algorithms (shortest path, centrality measures, community detection, cycle detection), scoring engines (security rating on a 300-900 scale, risk scoring with confidence intervals, reputation scoring with temporal decay), statistical functions (Bayesian [inference](@/glossary/inference.md), anomaly detection via z-score, IQR, and isolation forest, time series analysis), and computation primitives (set operations, hash computations, similarity [metrics](@/glossary/metrics.md)). All algorithms are implemented as [pure function](@/glossary/pure-function.md)s with explicit type specifications, enabling [property-based testing](@/glossary/property-based-testing.md) and deterministic reproducibility.

## 1. Introduction

### 1.1 Problem Statement

An intelligence platform performing security ratings, threat assessments, entity resolution, and anomaly detection requires a shared computational foundation. Without centralized algorithm implementations, each application would independently implement scoring formulas, graph traversals, and statistical tests, leading to inconsistencies, duplicated code, and divergent behaviors. A security rating computed by the Perimeter module should use the same scoring algorithm available to the Compliance module.

Prismatic Algorithms solves this by providing a single, well-tested library of computational primitives that all platform applications share.

### 1.2 Design Goals

1. **Pure functional implementation** -- all algorithms implemented as pure functions with no side effects, enabling deterministic testing and concurrent use.
2. **Type-specified interfaces** -- every function carries `@spec` annotations for [Dialyzer](@/glossary/dialyzer.md) verification and API documentation.
3. **Algorithm families** -- organized into graph, scoring, statistics, and primitives for clear discoverability.
4. **Performance-optimized** -- critical path algorithms benchmarked and optimized for platform-scale data volumes.
5. **Composability** -- algorithms designed to compose through standard [Elixir](@/glossary/elixir.md) pipeline operators.

### 1.3 Scope

Prismatic Algorithms covers general-purpose computational primitives. Domain-specific logic (what constitutes a security rating dimension, how compliance scores map to grades) resides in consuming applications. The library provides the mathematical machinery; consumers provide the domain semantics.

## 2. Architecture

### 2.1 System Design

```
Application Code
       |
  PrismaticAlgorithms Facade
       |
  +----+----+----+----+
  |    |    |    |    |
  Graph  Scoring  Stats  Primitives
  |    |    |    |    |
  Dijkstra  Security  Bayesian  Set Ops
  PageRank  Risk      Anomaly   Similarity
  Louvain   Reputation TimeSeries  Hash
  Cycle     Composite  HypTest  Pipeline
```

### 2.2 Core Components

| Module | Responsibility |
|--------|----------------|
| `PrismaticAlgorithms.Graph` | Graph algorithms: shortest path (Dijkstra, A*, Bellman-Ford), centrality, community detection, cycle detection |
| `PrismaticAlgorithms.Graph.Centrality` | Betweenness, closeness, and PageRank centrality measures |
| `PrismaticAlgorithms.Graph.Community` | Louvain and label propagation community detection |
| `PrismaticAlgorithms.SecurityScore` | Security rating computation on 300-900 scale with A-F grading |
| `PrismaticAlgorithms.RiskScore` | Risk scoring with confidence intervals and temporal decay |
| `PrismaticAlgorithms.ReputationScore` | Reputation scoring with source weighting and history |
| `PrismaticAlgorithms.Stats` | Statistical functions: Bayesian inference, anomaly detection, distribution fitting |
| `PrismaticAlgorithms.Stats.Anomaly` | Z-score, IQR, and isolation forest anomaly detection |
| `PrismaticAlgorithms.Stats.TimeSeries` | Trend detection, seasonality analysis, forecasting |
| `PrismaticAlgorithms.Primitives` | Set operations, similarity metrics, hash computations |

### 2.3 Process Topology

Prismatic Algorithms is a pure library application with no processes. All functions are stateless and can be called concurrently from any process without coordination. No GenServers, no [ETS](@/glossary/ets.md) tables, no [supervision tree](@/glossary/supervision-tree.md).

### 2.4 Data Flow

Consuming applications pass data structures (graphs, evidence lists, time series) to algorithm functions and receive computed results. All data transformation is explicit through function arguments and return values.

## 3. Implementation

### 3.1 Key Algorithms

**Security Score Computation**. The security score maps 12 assessment dimensions ([TLS](@/glossary/tls.md) configuration, DNS security, email authentication, vulnerability exposure, network hygiene, web application security, patch management, information disclosure, credential exposure, reputation, compliance indicators, and infrastructure resilience) to a 300-900 numeric score. Each dimension contributes a weighted sub-score; the composite is normalized to the 300-900 range and mapped to letter grades (A: 810-900, B: 720-809, C: 630-719, D: 540-629, F: 300-539).

**Community Detection**. The Louvain algorithm identifies communities in entity relationship graphs by optimizing modularity. The implementation uses a two-phase iterative approach: phase one assigns each node to the community that maximizes local modularity gain; phase two constructs a new graph where communities become nodes. Iteration continues until modularity converges.

### 3.2 Data Structures

```elixir
defmodule PrismaticAlgorithms.SecurityScore do
  @type evidence :: %{
    dimension: atom(),
    value: term(),
    weight: float(),
    confidence: float(),
    source: atom(),
    collected_at: DateTime.t()
  }

  @type score_result :: %{
    score: 300..900,
    grade: :A | :B | :C | :D | :F,
    confidence: float(),
    dimensions: %{atom() => dimension_score()},
    industry_percentile: float() | nil
  }
end
```

### 3.3 API Surface

```elixir
# Security score computation
@spec compute(evidence_list :: [evidence()]) :: {:ok, score_result()} | {:error, term()}
PrismaticAlgorithms.SecurityScore.compute(evidence_list)

# Graph centrality
@spec betweenness_centrality(Graph.t()) :: {:ok, %{node() => float()}}
PrismaticAlgorithms.Graph.Centrality.betweenness(graph)

# Anomaly detection
@spec detect_anomalies([number()], keyword()) :: {:ok, [Anomaly.t()]}
PrismaticAlgorithms.Stats.Anomaly.detect(time_series, method: :isolation_forest)

# Similarity computation
@spec jaccard_similarity(MapSet.t(), MapSet.t()) :: float()
PrismaticAlgorithms.Primitives.jaccard_similarity(set_a, set_b)
```

### 3.4 Configuration

```elixir
config :prismatic_algorithms,
  security_score: %{
    scale: {300, 900},
    grade_boundaries: %{A: 810, B: 720, C: 630, D: 540, F: 300},
    dimension_weights: %{
      tls: 0.12, dns: 0.10, email_auth: 0.08, vulnerabilities: 0.15,
      network: 0.10, web_app: 0.10, patching: 0.10,
      disclosure: 0.05, credentials: 0.08, reputation: 0.05,
      compliance: 0.04, infrastructure: 0.03
    }
  },
  anomaly_detection: %{
    z_score_threshold: 3.0,
    iqr_factor: 1.5,
    isolation_forest_trees: 100
  }
```

## 4. Integration

### 4.1 Dependencies

| Application | Relationship |
|-------------|--------------|
| [Prismatic Core](/apps/prismatic-core/) | Base type definitions |

### 4.2 Dependents

| Application | Relationship |
|-------------|--------------|
| [Prismatic Perimeter](/apps/prismatic-perimeter/) | Security rating computation |
| [Prismatic OSINT Core](/apps/prismatic-osint-core/) | Entity resolution scoring |
| [Prismatic Graph](/apps/prismatic-graph/) | Graph analysis algorithms |
| [Prismatic Detection Engine](/apps/prismatic-detection-engine/) | Anomaly detection |
| [Prismatic HAWKEYE](/apps/prismatic-hawkeye/) | Behavioral scoring |

### 4.3 Inter-Process Communication

None. Prismatic Algorithms is a pure library with no processes or [message passing](@/glossary/message-passing.md).

### 4.4 External Integrations

None. All algorithms are implemented natively in Elixir with no external dependencies.

## 5. Performance

### 5.1 Benchmarks

| Operation | Latency | Notes |
|-----------|---------|-------|
| Security score (12 dimensions) | < 5ms | Weighted aggregation |
| Dijkstra shortest path (10K nodes) | 10-50ms | Priority queue implementation |
| PageRank (10K nodes, 10 iterations) | 50-200ms | Sparse matrix operations |
| Louvain community detection (10K nodes) | 100-500ms | Iterative modularity optimization |
| Anomaly detection (1K time points) | 5-20ms | Z-score or IQR method |
| Isolation forest (1K points, 100 trees) | 50-200ms | Ensemble construction |

### 5.2 Scalability

Graph algorithms scale with graph size according to their theoretical complexity (Dijkstra: O(V log V + E), PageRank: O(iterations * (V + E))). Statistical functions scale linearly with data volume. Scoring engines have constant overhead per dimension.

### 5.3 Resource Requirements

| Resource | Minimum | Recommended |
|----------|---------|-------------|
| Memory | 64 MB | 256 MB (for large graphs) |
| CPU | 1 core | 2 cores (for concurrent use) |

## 6. Testing Strategy

### 6.1 Unit Tests

Each algorithm has tests with known inputs and expected outputs derived from reference implementations. Graph algorithm tests use small graphs with manually computed correct answers.

### 6.2 Integration Tests

Security score computation tests verify end-to-end scoring from raw evidence through dimension scoring to final grade assignment, comparing against known rating outcomes.

### 6.3 Property-Based Testing

StreamData generators produce random graphs, score inputs, and time series to verify that algorithms maintain their invariants: scores within defined ranges, centrality values normalized, anomaly detection producing valid boolean classifications.

## 7. Security Considerations

### 7.1 Threat Model

Algorithm manipulation through crafted input data could produce incorrect security ratings or missed anomalies. Mitigations include input validation on all function parameters, [confidence scoring](@/glossary/confidence-scoring.md) that reflects input quality, and mandatory multi-source evidence for security ratings.

### 7.2 Access Control

As a pure library, Prismatic Algorithms has no access control of its own. Access is controlled by the calling application.

## 8. Operational Considerations

### 8.1 Deployment

Deploys as part of the umbrella [release](@/glossary/release.md) with no external dependencies.

### 8.2 Monitoring

Algorithm performance is monitored through [telemetry](@/glossary/telemetry.md) events emitted by consuming applications. The library itself emits no telemetry (pure functions).

### 8.3 Troubleshooting

| Symptom | Likely Cause | Resolution |
|---------|-------------|------------|
| Incorrect security score | Missing or stale evidence | Verify evidence collection completeness |
| Slow graph algorithms | Graph too large | Partition graph or use approximate algorithms |
| Anomaly false positives | Threshold too sensitive | Adjust detection thresholds |

## 9. Future Work

Planned enhancements include NIF-based implementations for performance-critical graph algorithms, streaming anomaly detection for real-time event processing, machine learning model integration for hybrid scoring, and probabilistic graph algorithms for uncertain relationship data.

## References

- [Prismatic Perimeter](/apps/prismatic-perimeter/) -- Primary consumer for security scoring
- [Prismatic Graph](/apps/prismatic-graph/) -- Graph data source
- [Prismatic Detection Engine](/apps/prismatic-detection-engine/) -- Anomaly detection consumer
- [Louvain Algorithm](https://en.wikipedia.org/wiki/Louvain_method) -- Community detection method

## Related Agents

- [Evidence Enforcement Agent](@/agents/evidence-enforcement-agent.md) -- Ensures algorithm outputs carry proper confidence scores and evidence provenance for downstream consumers
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews algorithm library design for composability, performance, and adherence to pure functional principles
- [Cross-Pollination Specialist](@/agents/cross-pollination-specialist.md) -- Identifies opportunities to apply algorithm primitives across platform domains for maximum reuse

## Related Capabilities

- [Quality Gates](@/capabilities/quality-gates.md) -- Validates algorithm correctness through property-based testing and deterministic benchmark verification
- [Trinity Gate](@/capabilities/trinity-gate.md) -- Formal verification of algorithm invariants ensuring scores remain within defined ranges and computations are consistent
- [Multi-Paradigm Solving](@/capabilities/multi-paradigm-solving.md) -- Combines graph theory, Bayesian statistics, and scoring engines into a unified computational foundation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)