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
+++

## Overview

Prismatic Algorithms provides the computational backbone of the platform. It implements graph algorithms, scoring engines, statistical functions, and computation primitives used across security rating, threat analysis, and entity resolution modules.

## Key Features

### Graph Algorithms
- Shortest path (Dijkstra, A*, Bellman-Ford)
- Centrality measures (betweenness, closeness, PageRank)
- Community detection (Louvain, label propagation)
- Cycle detection and topological sorting

### Scoring Engines
- Security rating computation (300-900 scale)
- Risk scoring with confidence intervals
- Reputation scoring with temporal decay
- Composite scoring with weighted factors

### Statistical Functions
- Bayesian inference for probability estimation
- Anomaly detection (z-score, IQR, isolation forest)
- Time series analysis and trend detection
- Distribution fitting and hypothesis testing

## Usage

```elixir
# Security score computation
{:ok, score} = PrismaticAlgorithms.SecurityScore.compute(evidence_list)
# => %{score: 780, grade: :B, confidence: 0.92}

# Graph centrality
{:ok, central} = PrismaticAlgorithms.Graph.betweenness_centrality(graph)

# Anomaly detection
{:ok, anomalies} = PrismaticAlgorithms.Stats.detect_anomalies(time_series)
```

## Integration Points

- Perimeter security rating engine
- OSINT entity resolution scoring
- Knowledge graph analysis
- Threat intelligence scoring
