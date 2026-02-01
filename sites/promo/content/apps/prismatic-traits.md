+++
title = "Prismatic Traits"
weight = 52
[extra]
icon = "finger-print"
color = "indigo"
description = "Behavioral trait system for entity profiling and pattern recognition"
category = "Intelligence"
files = "130"
status = "Production"
+++

## Overview

Prismatic Traits implements a behavioral trait system that profiles entities based on observed characteristics and patterns. It assigns trait scores across multiple dimensions (security posture, compliance behavior, risk appetite, etc.) to create behavioral fingerprints used for entity comparison, clustering, and anomaly detection.

## Key Features

### Trait Computation
- Multi-dimensional entity profiling
- Evidence-based trait scoring
- Temporal trait evolution tracking
- Confidence-weighted trait assignment

### Trait Catalog
- Security posture traits (patching, configuration, exposure)
- Compliance behavior traits (responsiveness, completeness)
- Risk appetite traits (technology choices, exposure tolerance)
- Operational traits (uptime, change frequency, response time)

### Analysis
- Entity similarity comparison via trait vectors
- Peer group identification and benchmarking
- Trait-based anomaly detection
- Predictive trait trajectory modeling

## Usage

```elixir
# Compute entity traits
{:ok, traits} = PrismaticTraits.compute("example.com")
# => %{security_posture: 0.78, compliance: 0.82, risk_appetite: 0.45}

# Compare entities
{:ok, similarity} = PrismaticTraits.compare("entity_a.com", "entity_b.com")

# Find similar entities
{:ok, peers} = PrismaticTraits.find_peers("example.com", threshold: 0.8)
```
