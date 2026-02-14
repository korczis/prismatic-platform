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

Prismatic Traits implements a comprehensive behavioral trait system built on [Elixir](@/glossary/elixir.md) [behaviours](@/glossary/behaviour.md) and [protocols](@/glossary/protocol.md). Rather than storing static attributes about entities, Traits computes dynamic behavioral fingerprints from observed data across multiple intelligence dimensions. Each entity receives scores along axes such as security posture, compliance responsiveness, risk appetite, and operational maturity, producing a multi-dimensional vector that enables comparison, clustering, and anomaly detection at scale.

The trait computation pipeline ingests evidence from across the platform -- [OSINT](@/glossary/osint.md) collections, security scans, compliance assessments, and historical observations -- and distills them into normalized trait scores with confidence weights. Traits evolve over time as new evidence arrives, with temporal decay ensuring that recent observations carry more weight than historical data. This evidence-based approach aligns with the platform's [NABLA epistemic framework](@/glossary/nabla-infinity.md), where every trait score maintains full provenance traceability.

The system serves as the foundation for entity intelligence throughout the Prismatic Platform. Downstream consumers such as [Prismatic Detection Engine](@/apps/prismatic-detection-engine.md) use trait vectors to establish behavioral baselines, while [Prismatic Perimeter Core](@/apps/prismatic-perimeter-core.md) leverages trait scores as inputs to [security rating](@/glossary/security-rating.md) algorithms.

## Architecture

```
Evidence Sources → Trait Computation Pipeline → Trait Store (ETS/Ecto)
      ↓                    ↓                          ↓
  OSINT Data         Score Normalization        Query Interface
  Scan Results       Confidence Weighting       Similarity Search
  Compliance Data    Temporal Decay             Clustering Engine
```

The architecture follows [OTP](@/glossary/otp.md) principles with dedicated [GenServer](@/glossary/genserver.md) processes managing trait computation queues and an [ETS](@/glossary/ets.md)-backed cache for high-throughput trait lookups. The computation pipeline uses [GenStage](@/glossary/genstage.md) for [backpressure](@/glossary/backpressure.md)-aware processing of large evidence batches.

## Key Features

### Trait Computation
- Multi-dimensional entity profiling across 12+ trait axes
- Evidence-based trait scoring with confidence weights
- Temporal trait evolution tracking with configurable decay rates
- Confidence-weighted trait assignment following [NABLA axioms](@/capabilities/nabla-axioms.md)

### Trait Catalog
- Security posture traits (patching cadence, configuration hardening, exposure surface)
- Compliance behavior traits (responsiveness, completeness, remediation speed)
- Risk appetite traits (technology choices, exposure tolerance, patch deferral)
- Operational traits (uptime, change frequency, [incident response](@/glossary/incident-response.md) time)

### Analysis Capabilities
- Entity similarity comparison via cosine distance on trait vectors
- Peer group identification and industry benchmarking
- Trait-based anomaly detection for behavioral drift alerts
- Predictive trait trajectory modeling using historical trends

## Usage

```elixir
# Compute entity traits from all available evidence
{:ok, traits} = PrismaticTraits.compute("example.com")
# => %{security_posture: 0.78, compliance: 0.82, risk_appetite: 0.45, ...}

# Compare two entities across all trait dimensions
{:ok, similarity} = PrismaticTraits.compare("entity_a.com", "entity_b.com")
# => %{score: 0.91, divergent_traits: [:risk_appetite], aligned_traits: [...]}

# Find peer entities with similar behavioral profiles
{:ok, peers} = PrismaticTraits.find_peers("example.com", threshold: 0.8)
# => [%{entity: "similar.org", similarity: 0.87}, ...]

# Track trait evolution over time
{:ok, history} = PrismaticTraits.history("example.com", window: :last_90_days)
```

## Integration Points

- **[Prismatic Detection Engine](@/apps/prismatic-detection-engine.md)** -- Trait vectors establish behavioral baselines for anomaly detection
- **[Prismatic Perimeter Core](@/apps/prismatic-perimeter-core.md)** -- Trait scores feed into security rating computation
- **[Prismatic Signals](@/apps/prismatic-signals.md)** -- Trait changes emit signals for down[stream processing](@/glossary/stream-processing.md)
- **[Prismatic Storage Core](@/apps/prismatic-storage-core.md)** -- Trait data persisted through the unified storage adapter protocol

## Related Components

- [Prismatic OSINT Core](@/apps/prismatic-osint-core.md) -- Primary evidence source for trait computation
- [Prismatic Algorithms](@/apps/prismatic-algorithms.md) -- Mathematical foundations for similarity and clustering
- [Prismatic Quality Intelligence](@/apps/prismatic-quality-intelligence.md) -- Applies similar trait-based profiling to code quality

## Related Agents

- [Evolution Analyzer Specialist](@/agents/evolution-analyzer-specialist.md) -- Analyzes trait evolution patterns over time to identify behavioral drift and trend shifts
- [Cross-Pollination Specialist](@/agents/cross-pollination-specialist.md) -- Transfers trait computation techniques across security, compliance, and operational intelligence domains
- [Elixir Architect](@/agents/elixir-architect.md) -- Designs the OTP process topology for GenStage-based trait computation pipelines and ETS-backed caching

## Related Capabilities

- [NABLA Axioms](@/capabilities/nabla-axioms.md) -- Every trait score maintains full provenance traceability with confidence weights per epistemic axioms
- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Multi-dimensional evidence fusion from OSINT, scans, and compliance data into normalized trait vectors
- [Quality Gates](@/capabilities/quality-gates.md) -- Trait computation validation ensuring scores are bounded, confidence-weighted, and temporally decayed
