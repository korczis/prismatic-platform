+++
title = "TimescaleDB"
weight = 12
[extra]
category = "infrastructure"
description = "PostgreSQL extension optimized for time-series data with automatic partitioning, compression, and continuous aggregates."
related_terms = ["postgresql", "telemetry", "easm"]
+++

## Definition

TimescaleDB is an open-source PostgreSQL extension that transforms PostgreSQL into a high-performance time-series database. It automatically partitions data by time into "hypertables," provides native compression (90%+ space savings), continuous aggregates (materialized views that auto-refresh), and specialized time-series functions. Because it is a PostgreSQL extension, it supports full SQL, joins with regular tables, and all PostgreSQL features.

TimescaleDB excels at high-ingest-rate workloads and time-range queries that would degrade on standard PostgreSQL tables.

## Context in Prismatic

The Prismatic Platform uses TimescaleDB for time-series data: security scan results over time, quality metric trends, telemetry event streams, and asset discovery timelines. The Perimeter module stores historical security ratings and compliance assessment snapshots as time-series data, enabling trend analysis and regression detection. TimescaleDB's continuous aggregates power the dashboard's real-time metric visualizations.

## Key Characteristics

- **Hypertables**: Automatic time-based partitioning transparent to queries
- **Compression**: 90%+ space savings with native columnar compression
- **Continuous Aggregates**: Auto-refreshing materialized views for fast dashboards
- **Full SQL**: Complete PostgreSQL compatibility -- joins, CTEs, window functions

## Related Terms

- [PostgreSQL](@/glossary/postgresql.md) - Foundation database TimescaleDB extends
- [Telemetry](@/glossary/telemetry.md) - Event data stored in TimescaleDB
- [EASM](@/glossary/easm.md) - Security data with time-series storage needs

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
- [Technologies](@/technologies/_index.md) - Technology stack
