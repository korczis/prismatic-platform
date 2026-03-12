+++
title = "Retention"
weight = 50

[extra]
description = "The policy and mechanisms governing how long data is stored before archival or deletion, balancing storage costs, compliance requirements, and analytical value."
category = "architecture"
related_terms = ["ttl", "vacuum", "replication", "storage-adapter", "compliance"]
tags = ["retention", "data-lifecycle", "compliance", "storage", "archival", "gdpr", "policy"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "intermediate"
quality_score = 83
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Data retention policies in Prismatic Platform balance compliance requirements (GDPR, NIS2) with operational needs, using TTL-based expiration and scheduled cleanup jobs."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Retention", "data lifecycle", "compliance", "GDPR", "storage", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Retention - Prismatic Platform"
word_count = 850
see_also = ["capabilities", "architecture"]
+++

## Definition

**Retention** defines the duration for which data is stored in a system and the rules governing its lifecycle after that period expires. Retention policies specify different durations for different data categories -- security audit logs may be retained for 7 years, OSINT search results for 90 days, user sessions for 24 hours, and temporary processing data for minutes.

Retention is driven by competing concerns: compliance mandates (GDPR requires data minimization, meaning data should not be kept longer than necessary), legal holds (litigation may require preserving data beyond normal retention), operational needs (historical data enables trend analysis), and cost (storage grows linearly with retention duration).

## Technical Deep Dive

Retention implementation involves several mechanisms. TTL (Time-To-Live) attributes on records enable automatic expiration. Scheduled cleanup jobs scan for and remove expired records. Partitioned tables in PostgreSQL allow efficient deletion of entire time-based partitions. ETS tables can implement TTL through periodic scans that remove entries older than a threshold.

For TimescaleDB hypertables (time-series data), retention policies are built-in: `add_retention_policy('metrics', INTERVAL '30 days')` automatically drops chunks older than the specified interval. This is dramatically more efficient than row-level deletion because entire chunks (physical files) are simply removed.

GDPR's "right to be forgotten" adds complexity to retention: individual records may need deletion on demand, independent of the general retention schedule. This requires either soft deletion (marking records as deleted) or physical deletion with verification.

## Usage in Prismatic Platform

The DD pipeline implements retention policies for fetch records (`dd_fetch_records`) and load runs (`dd_load_runs`). Raw fetched data is retained for 30 days for debugging, while processed entities in `dd_entities` are retained indefinitely (or until the source is decommissioned). OSINT tool execution history uses a 90-day default retention with configurable per-tool overrides.

ETS-based registries do not implement retention because their data is derived from compiled BEAM modules -- it is regenerated on every application start.

## Code Examples

```elixir
defmodule PrismaticStorage.RetentionPolicy do
  @moduledoc """
  Implements data retention policies with scheduled cleanup.
  """

  use GenServer

  @check_interval_ms :timer.hours(1)

  @policies %{
    dd_fetch_records: {30, :days},
    osint_executions: {90, :days},
    session_logs: {7, :days},
    audit_trail: {2555, :days}
  }

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    schedule_cleanup()
    {:ok, %{last_run: nil}}
  end

  @impl true
  def handle_info(:cleanup, state) do
    Enum.each(@policies, fn {table, {duration, unit}} ->
      cutoff = compute_cutoff(duration, unit)
      cleanup_table(table, cutoff)
    end)

    schedule_cleanup()
    {:noreply, %{state | last_run: DateTime.utc_now()}}
  end

  defp compute_cutoff(duration, :days) do
    DateTime.utc_now() |> DateTime.add(-duration * 86_400, :second)
  end

  defp cleanup_table(table, cutoff) do
    {count, _} = PrismaticDd.Repo.delete_all(
      from(r in table_schema(table),
        where: r.inserted_at < ^cutoff
      )
    )

    if count > 0 do
      require Logger
      Logger.info("Retention cleanup: removed #{count} records from #{table}")
    end
  end

  defp table_schema(:dd_fetch_records), do: PrismaticDd.Schemas.FetchRecord
  defp table_schema(:osint_executions), do: PrismaticOsintCore.ExecutionRecord
  defp table_schema(_), do: raise("Unknown retention table")

  defp schedule_cleanup, do: Process.send_after(self(), :cleanup, @check_interval_ms)
end
```

## Best Practices

1. **Document retention policies explicitly** -- every data category should have a defined retention period with justification.
2. **Use partition-based deletion for time-series** -- dropping partitions is orders of magnitude faster than row-level DELETE operations.
3. **Implement retention as code, not manual processes** -- scheduled jobs ensure consistent enforcement without human intervention.
4. **Separate retention from backup** -- backups may retain data beyond the active retention period for disaster recovery.
5. **Audit retention compliance** -- regularly verify that expired data is actually being removed according to policy.

## Related Terms

- **TTL** -- time-to-live attribute that implements per-record retention
- **Vacuum** -- PostgreSQL maintenance that reclaims space after retention cleanup
- **Storage Adapter** -- abstraction layer that encapsulates retention logic

## See Also

- [Compliance](/capabilities/) -- retention requirements from GDPR, NIS2, ZKB
- [Data Architecture](/architecture/) -- storage lifecycle management

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
