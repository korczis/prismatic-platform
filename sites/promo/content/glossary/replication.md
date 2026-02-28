+++
title = "Replication"
weight = 50

[extra]
description = "The process of copying and maintaining data across multiple nodes or storage systems to ensure availability, fault tolerance, and read scalability."
category = "architecture"
related_terms = ["wal", "rollback", "rpo", "rto", "storage-adapter", "retention"]
tags = ["replication", "database", "availability", "fault-tolerance", "postgresql", "distributed"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "6 min"
difficulty = "advanced"
quality_score = 85
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Replication ensures data survives node failures and enables read scaling, with PostgreSQL streaming replication providing the foundation for Prismatic Platform's data durability."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Replication", "database", "availability", "PostgreSQL", "distributed", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Replication - Prismatic Platform"
word_count = 920
see_also = ["architecture", "capabilities"]
+++

## Definition

**Replication** is the process of maintaining identical copies of data across multiple storage locations, servers, or data centers. Its primary purposes are fault tolerance (data survives hardware failures), availability (read traffic can be distributed across replicas), and disaster recovery (a replica in a different region can become the primary if the original is destroyed).

Replication strategies fall into two categories: synchronous (the primary waits for replicas to acknowledge writes before confirming to the client) and asynchronous (the primary confirms immediately and replicas catch up later). Synchronous replication provides stronger consistency guarantees but introduces write latency; asynchronous replication offers better write performance but risks data loss if the primary fails before replicas catch up.

## Technical Deep Dive

PostgreSQL supports several replication mechanisms. **Streaming replication** sends WAL (Write-Ahead Log) records from the primary to standbys in near-real-time. Standbys can be synchronous (primary waits for confirmation) or asynchronous (fire-and-forget). **Logical replication** publishes specific tables or operations, allowing selective replication and schema differences between publisher and subscriber.

The replication lag -- the delay between a write on the primary and its availability on replicas -- is a critical metric. For Prismatic Platform's Fly.io deployment, replication lag determines whether read replicas serve stale data. The platform monitors replication lag and routes read queries to replicas only when lag is below an acceptable threshold.

ETS tables are not automatically replicated across BEAM nodes. For distributed deployments, the platform uses either Mnesia (BEAM's distributed database with configurable replication) or Horde (distributed process registry) to maintain consistent state across cluster nodes. The storage adapter pattern abstracts replication concerns behind a uniform interface.

## Usage in Prismatic Platform

The platform's PostgreSQL database uses streaming replication for high availability on Fly.io. The primary database runs in the closest region, with read replicas in additional regions. Ecto's `Repo.replica()` directs read-only queries to replicas, reducing load on the primary.

ETS-based registries (ToolRegistry, TopicRegistry, SourceRegistry) are node-local by design. In multi-node deployments, each node builds its own registry from compiled BEAM modules at startup. This provides eventual consistency -- a newly deployed module is available on each node after its next restart or hot code reload.

## Code Examples

```elixir
defmodule PrismaticStorage.ReplicationMonitor do
  @moduledoc """
  Monitors PostgreSQL replication lag and routes queries accordingly.
  """

  use GenServer

  @check_interval_ms 5_000
  @max_acceptable_lag_ms 1_000

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec replica_healthy?() :: boolean()
  def replica_healthy? do
    GenServer.call(__MODULE__, :replica_healthy?)
  end

  @impl true
  def init(_opts) do
    schedule_check()
    {:ok, %{lag_ms: 0, healthy: true}}
  end

  @impl true
  def handle_call(:replica_healthy?, _from, state) do
    {:reply, state.healthy, state}
  end

  @impl true
  def handle_info(:check_lag, state) do
    lag_ms = measure_replication_lag()
    healthy = lag_ms < @max_acceptable_lag_ms
    schedule_check()
    {:noreply, %{state | lag_ms: lag_ms, healthy: healthy}}
  end

  defp measure_replication_lag do
    case Ecto.Adapters.SQL.query(PrismaticDd.Repo, "SELECT extract(epoch from now() - pg_last_xact_replay_timestamp()) * 1000 AS lag_ms", []) do
      {:ok, %{rows: [[lag]]}} when not is_nil(lag) -> round(lag)
      _ -> 0
    end
  end

  defp schedule_check, do: Process.send_after(self(), :check_lag, @check_interval_ms)
end
```

## Best Practices

1. **Monitor replication lag continuously** -- stale reads from lagging replicas cause subtle bugs that are hard to diagnose.
2. **Use synchronous replication for critical writes** -- financial transactions, security events, and compliance records must not risk data loss.
3. **Route reads intentionally** -- use `Repo.replica()` for queries that tolerate slight staleness, never for read-after-write patterns.
4. **Test failover regularly** -- replication only provides availability if the failover process actually works under pressure.
5. **Set RPO/RTO targets explicitly** -- replication strategy must align with the organization's recovery point and recovery time objectives.

## Related Terms

- **WAL** -- the write-ahead log that streaming replication transmits
- [RPO](@/glossary/rpo.md) -- recovery point objective that replication strategy determines
- [RTO](@/glossary/rto.md) -- recovery time objective affected by failover mechanisms
- [Rollback](@/glossary/rollback.md) -- reverting to a known good state when replication diverges
- **Storage Adapter** -- abstraction layer that encapsulates replication details

## See Also

- [PostgreSQL Replication](https://www.postgresql.org/docs/current/high-availability.html)
- [Platform Architecture](/architecture/)

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
