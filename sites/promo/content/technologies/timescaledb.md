+++
title = "TimescaleDB"
weight = 35
[extra]
category = "database"
description = "Time-series database extension for PostgreSQL optimized for fast ingest and complex time-based queries"
url = "https://www.timescale.com"
version = "2.14+"
icon = "timescale"
color = "yellow"
+++

## Overview

TimescaleDB is the time-series database extension used in the Prismatic Platform for storing and querying temporal data -- agent performance [metrics](@/glossary/metrics.md), security scan histories, compliance score trends, and system [telemetry](@/glossary/telemetry.md). As a [PostgreSQL](@/glossary/postgresql.md) extension, it integrates seamlessly with [Ecto](@/glossary/ecto.md) and the platform's existing PostgreSQL infrastructure.

The Prismatic Platform generates vast amounts of time-series data: agent activity logs, [security rating](@/glossary/security-rating.md) changes over time, vulnerability discovery timelines, API response latencies, and system resource utilization. TimescaleDB's hypertables automatically partition this data by time, enabling both high-speed ingestion and efficient range queries across months of historical data.

TimescaleDB's continuous aggregates pre-compute common rollups (hourly, daily, weekly averages) that power the platform's trend dashboards without expensive real-time aggregation queries.

## Key Features

- **Hypertables**: Automatic time-based partitioning of data
- **Continuous Aggregates**: Materialized views that update incrementally
- **Compression**: Column-oriented compression for 90%+ storage savings
- **Data Retention**: Automated policies for archiving old data
- **Real-Time Aggregation**: Efficient time-bucket queries with `time_bucket()`
- **Full SQL**: Standard PostgreSQL compatibility with all extensions

## Platform Integration

TimescaleDB stores all time-series metrics and telemetry data.

```elixir
defmodule PrismaticStorage.Metrics.TimeSeriesRepo do
  import Ecto.Query

  def agent_activity_trend(agent_id, period \\ "1 hour") do
    from(m in "agent_metrics",
      where: m.agent_id == ^agent_id,
      where: m.recorded_at > ago(7, "day"),
      select: %{
        bucket: fragment("time_bucket(?, recorded_at)", ^period),
        avg_latency: avg(m.response_time_ms),
        total_requests: count(m.id),
        error_rate: fragment("COUNT(*) FILTER (WHERE status = 'error')::float / COUNT(*)")
      },
      group_by: fragment("time_bucket(?, recorded_at)", ^period),
      order_by: fragment("time_bucket(?, recorded_at)", ^period)
    )
    |> Repo.all()
  end
end
```

## Configuration

```sql
-- TimescaleDB hypertable creation
CREATE TABLE agent_metrics (
    id BIGSERIAL,
    agent_id UUID NOT NULL,
    response_time_ms DOUBLE PRECISION,
    status TEXT,
    recorded_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

SELECT create_hypertable('agent_metrics', 'recorded_at');
SELECT add_retention_policy('agent_metrics', INTERVAL '90 days');
```

## Related Technologies

- [PostgreSQL](@/technologies/postgresql.md) - The base database
- [Ecto](@/technologies/ecto.md) - Query interface
- [Chart.js](@/technologies/chartjs.md) - Time-series visualization

## Related Apps

- [prismatic_storage_ecto](@/apps/prismatic-storage-ecto.md) - TimescaleDB queries via Ecto
