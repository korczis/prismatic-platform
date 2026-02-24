+++
title = "RPO"
weight = 50

[extra]
description = "Recovery Point Objective -- the maximum acceptable amount of data loss measured in time, defining how far back in time recovery must restore data after a failure."
category = "architecture"
related_terms = ["rto", "replication", "wal", "rollback", "retention"]
tags = ["rpo", "disaster-recovery", "backup", "data-loss", "availability", "business-continuity"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "intermediate"
quality_score = 83
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "RPO defines the maximum tolerable data loss window -- Prismatic Platform targets near-zero RPO through PostgreSQL streaming replication and WAL archiving."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["RPO", "Recovery Point Objective", "disaster recovery", "data loss", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "RPO - Prismatic Platform"
word_count = 850
see_also = ["architecture", "capabilities"]
+++

## Definition

**RPO (Recovery Point Objective)** defines the maximum acceptable amount of data loss in the event of a disaster, measured as a time duration. An RPO of 1 hour means the organization can tolerate losing up to 1 hour of data. An RPO of zero means no data loss is acceptable under any circumstances.

RPO directly drives the choice of backup and replication strategy. Zero RPO requires synchronous replication to a standby (every transaction confirmed on both primary and replica before acknowledging to the client). A 1-hour RPO can be satisfied by hourly WAL archive shipping. A 24-hour RPO can be met with daily full backups.

## Technical Deep Dive

RPO exists on a cost-performance spectrum. Lower RPO (less data loss tolerance) requires more expensive infrastructure: synchronous replicas, continuous WAL archiving, and multi-region replication. Higher RPO tolerates less expensive strategies: periodic backups, asynchronous replication, and single-region deployment.

PostgreSQL provides several mechanisms that map to different RPOs. Synchronous streaming replication (RPO = 0) ensures every committed transaction exists on at least one replica. Asynchronous streaming replication (RPO = replication lag, typically seconds) provides near-zero RPO at better write performance. Continuous WAL archiving (RPO = archive interval, typically minutes) ships completed WAL segments to object storage. Periodic pg_dump backups (RPO = backup interval, typically hours to days) provide the cheapest but highest-RPO option.

The actual RPO achieved may differ from the target during failures. Network partitions, replica lag spikes, and archive shipping delays can cause temporary RPO violations. Monitoring replication lag and archive status is essential for maintaining the target RPO.

## Usage in Prismatic Platform

The platform targets near-zero RPO for its PostgreSQL database through Fly.io's managed PostgreSQL with streaming replication. WAL segments are continuously archived to provide point-in-time recovery capability. The DD pipeline's entity data and OSINT execution history are covered by the same RPO target.

ETS data (registry contents) has an effectively infinite RPO because it is regenerated from compiled BEAM modules at startup -- no backup is needed.

## Code Examples

```elixir
defmodule PrismaticInfra.RPOMonitor do
  @moduledoc """
  Monitors replication lag to verify RPO compliance.
  Alerts when replication lag exceeds RPO threshold.
  """

  use GenServer
  require Logger

  @check_interval_ms :timer.seconds(30)
  @rpo_threshold_ms 5_000

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    schedule_check()
    {:ok, %{compliant: true, last_lag_ms: 0}}
  end

  @impl true
  def handle_info(:check, state) do
    lag_ms = measure_replication_lag()
    compliant = lag_ms <= @rpo_threshold_ms

    if not compliant do
      Logger.warning("RPO violation: replication lag #{lag_ms}ms exceeds threshold #{@rpo_threshold_ms}ms")
    end

    schedule_check()
    {:noreply, %{state | compliant: compliant, last_lag_ms: lag_ms}}
  end

  defp measure_replication_lag do
    case Ecto.Adapters.SQL.query(PrismaticDd.Repo,
      "SELECT COALESCE(extract(epoch from now() - pg_last_xact_replay_timestamp()) * 1000, 0)::integer", []) do
      {:ok, %{rows: [[lag]]}} -> lag
      _ -> 0
    end
  end

  defp schedule_check, do: Process.send_after(self(), :check, @check_interval_ms)
end
```

## Best Practices

1. **Define RPO per data category** -- not all data has the same criticality; financial records may need RPO=0 while cache data needs no RPO.
2. **Monitor actual RPO continuously** -- configured replication does not guarantee RPO; measure replication lag as a proxy.
3. **Test recovery to verify RPO** -- periodically restore from backups to verify that the actual data loss matches the target RPO.
4. **Document RPO decisions** -- record why each data category has its assigned RPO, linking to business impact analysis.
5. **Alert on RPO violations** -- replication lag exceeding the RPO threshold should trigger immediate investigation.

## Related Terms

- [RTO](@/glossary/rto.md) -- recovery time objective, the companion metric to RPO
- [Replication](@/glossary/replication.md) -- the mechanism that achieves RPO targets
- **WAL** -- write-ahead log used for point-in-time recovery
- [Rollback](@/glossary/rollback.md) -- recovery mechanism that operates within the RPO window

## See Also

- [Disaster Recovery](/architecture/) -- comprehensive recovery planning
- [Infrastructure](/capabilities/) -- deployment and replication infrastructure

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
