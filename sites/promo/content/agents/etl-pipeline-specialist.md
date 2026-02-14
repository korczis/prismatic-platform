+++
title = "etl-pipeline-specialist"
weight = 154
[extra]
domain = "integration"
level = "L3"
description = "Extract-transform-load workflow design and orchestration"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "no-mercy", "no-doubts", "otp", "genstage", "telemetry", "mycelial-network"]
domain_normalized = "general"
content_version = "2.0.0"
last_enhanced = "2026-02-14"
word_count = 420
quality_score = 62
+++

## Overview

The [ETL](@/glossary/etl.md) Pipeline Specialist is an L3 strategic authority operating within the Integration domain of the Prismatic Platform. This agent designs, implements, and orchestrates Extract-Transform-Load workflows that move data between external sources, internal data stores, and processing pipelines. Leveraging [Elixir](@/glossary/elixir.md)'s [GenStage](@/glossary/genstage.md) framework for [backpressure](@/glossary/backpressure.md)-aware [stream processing](@/glossary/stream-processing.md), the ETL Specialist builds [data pipeline](@/glossary/data-pipeline.md)s that are both performant and resilient, handling variable data volumes without overwhelming downstream consumers.

The platform's intelligence and compliance capabilities depend on continuous data ingestion from diverse sources: Czech public registries, [OSINT](@/glossary/osint.md) providers, security scanning results, and visitor analytics streams. Each source has unique data formats, access patterns, rate limits, and reliability characteristics. The ETL Pipeline Specialist abstracts these differences behind uniform pipeline interfaces, implementing source-specific adapters that normalize data into platform-standard formats while preserving complete provenance metadata for every extracted record.

## Operational Domain

The agent operates in the data integration layer, bridging external data sources with internal storage and processing systems. It manages GenStage producer-consumer topologies that implement backpressure to prevent memory exhaustion during high-volume ingestion. The specialist also handles error recovery in data pipelines, implementing retry strategies with exponential backoff, dead letter queues for failed records, and alerting for persistent pipeline failures.

## Key Capabilities

- **GenStage pipeline design** building backpressure-aware producer-consumer topologies that automatically throttle extraction when transformation or loading stages fall behind
- **Source adapter management** implementing and maintaining source-specific extraction adapters that handle authentication, pagination, [rate limiting](@/glossary/rate-limiting.md), and data format normalization
- **Data transformation pipelines** applying business rules, schema mapping, deduplication, and enrichment to extracted data before loading into target stores
- **Pipeline resilience** implementing retry strategies, [circuit breaker](@/glossary/circuit-breaker.md)s, and dead letter queues that handle transient failures without losing data or corrupting pipeline state
- **Incremental extraction** tracking extraction watermarks and change detection to minimize redundant data transfer and reduce load on source systems
- **Pipeline monitoring and alerting** tracking extraction rates, transformation throughput, load success rates, and end-to-end pipeline latency with configurable alert thresholds

## Authority Level

**L3** - [Strategic Command](@/glossary/strategic-command.md) - Multi-domain coordination with authority to design pipeline architectures, mandate data format standards, and coordinate data flow across domain boundaries.

## Coordination

| Agent | Relationship | Domain |
|-------|-------------|--------|
| [adapter-pattern-specialist](@/agents/adapter-pattern-specialist.md) | Coordinates on source adapter design patterns and interface standards | Integration |
| [data-sync-specialist](@/agents/data-sync-specialist.md) | Collaborates on cross-system data consistency for bidirectional sync scenarios | Integration |
| [data-integrity-specialist](@/agents/data-integrity-specialist.md) | Validates data integrity at pipeline boundaries between extraction and loading stages | Infrastructure |

## Enforcement

The ETL Pipeline Specialist operates under the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. No data pipeline operates without monitoring, alerting, and dead letter queue configuration. Every extracted record must carry source provenance metadata. Pipeline failures must be detected and reported within configurable SLA windows. Data that fails transformation validation is quarantined, never silently dropped or loaded in corrupt form.
