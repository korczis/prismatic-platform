+++
title = "ETL"
weight = 38
[extra]
category = "architecture"
description = "Extract-Transform-Load pattern for moving data between systems with transformation"
related_terms = ["data-pipeline", "stream-processing", "broadway", "ecto", "postgresql"]
+++

## Definition

ETL (Extract-Transform-Load) is a data integration pattern that extracts data from source systems, transforms it (cleaning, enriching, restructuring), and loads it into a destination system. ETL pipelines are fundamental to data warehousing, analytics, and system integration. Modern variants include ELT (load first, transform in place) and streaming ETL (continuous micro-batch processing).

## Context in Prismatic

The Prismatic Platform implements ETL patterns for OSINT data ingestion, where intelligence from external providers (Shodan, Censys, GreyNoise) is extracted via API calls, transformed into normalized internal representations, and loaded into PostgreSQL and Meilisearch. The Prismatic Perimeter's asset discovery pipeline is an ETL workflow: extract DNS records and certificate data, transform into unified asset models, and load into the security rating engine.

## Key Characteristics

- **Source Agnostic**: Extraction adapters handle diverse source formats and protocols uniformly
- **Transformation Pipeline**: Data cleaning, normalization, and enrichment occur as composable stages
- **Idempotent Loading**: Load operations are designed to be safely re-executed without data duplication

## Related Terms

- [Data Pipeline](@/glossary/data-pipeline.md) - General pipeline pattern encompassing ETL workflows
- [Stream Processing](@/glossary/stream-processing.md) - Real-time alternative to batch ETL
- [Broadway](@/glossary/broadway.md) - Concurrent pipeline library implementing streaming ETL
- [PostgreSQL](@/glossary/postgresql.md) - Primary destination for ETL-loaded data

## See Also

- [Architecture](@/architecture/_index.md) - Data integration architecture
- [Technologies](@/technologies/_index.md) - ETL implementation stack
