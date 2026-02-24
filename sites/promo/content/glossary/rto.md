+++
title = "RTO"
weight = 50

[extra]
description = "Recovery Time Objective -- the maximum acceptable duration of downtime after a failure, defining how quickly a system must be restored to operational status."
category = "architecture"
related_terms = ["rpo", "replication", "rollback", "uptime", "sla"]
tags = ["rto", "disaster-recovery", "availability", "downtime", "business-continuity", "sla"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "intermediate"
quality_score = 83
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "RTO defines maximum acceptable downtime -- Prismatic Platform targets sub-minute RTO through BEAM's self-healing supervision trees and Fly.io automatic failover."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["RTO", "Recovery Time Objective", "disaster recovery", "downtime", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "RTO - Prismatic Platform"
word_count = 850
see_also = ["architecture", "capabilities"]
+++

## Definition

**RTO (Recovery Time Objective)** defines the maximum acceptable duration between a failure event and the restoration of service. An RTO of 5 minutes means the system must be back online within 5 minutes of any failure. An RTO of zero (continuous availability) requires hot standby systems that can take over instantly.

RTO drives infrastructure investment decisions. A 4-hour RTO can be met with manual failover procedures and backup restoration. A 1-minute RTO requires automated failover with pre-provisioned standby systems. Zero RTO requires active-active multi-region deployment with automatic traffic rerouting.

## Technical Deep Dive

RTO encompasses several recovery phases: detection (recognizing the failure), diagnosis (understanding what failed), decision (choosing the recovery strategy), execution (performing the recovery), and verification (confirming service restoration). Each phase contributes to total recovery time.

Automated health checks reduce detection time from minutes to seconds. Pre-planned runbooks reduce diagnosis and decision time. Automated failover eliminates human execution delay. Automated smoke tests accelerate verification. The BEAM virtual machine's supervision tree provides process-level RTO measured in microseconds -- when a process crashes, its supervisor restarts it almost instantly.

For application-level RTO, Fly.io provides automatic health checks and container restart. If a container becomes unhealthy, Fly.io routes traffic to healthy instances and starts a replacement. For database-level RTO, Fly.io's managed PostgreSQL supports automatic failover to a standby replica.

## Usage in Prismatic Platform

The platform achieves process-level near-zero RTO through OTP supervision. When a GenServer crashes (ToolRegistry, TopicRegistry, SourceRegistry), its supervisor restarts it within milliseconds. The supervisor's restart intensity configuration ensures rapid recovery while preventing crash loops.

Application-level RTO on Fly.io is typically under 30 seconds: health check failure detection (10s), container restart (15s), and readiness verification (5s). Database failover RTO is under 60 seconds with managed PostgreSQL.

## Code Examples

```elixir
defmodule PrismaticInfra.RecoveryMonitor do
  @moduledoc """
  Monitors recovery time metrics for RTO compliance verification.
  """

  use GenServer
  require Logger

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec record_failure(String.t()) :: :ok
  def record_failure(component) do
    GenServer.cast(__MODULE__, {:failure, component, System.monotonic_time(:millisecond)})
  end

  @spec record_recovery(String.t()) :: :ok
  def record_recovery(component) do
    GenServer.cast(__MODULE__, {:recovery, component, System.monotonic_time(:millisecond)})
  end

  @impl true
  def init(_opts), do: {:ok, %{failures: %{}, recovery_times: []}}

  @impl true
  def handle_cast({:failure, component, time}, state) do
    {:noreply, put_in(state, [:failures, component], time)}
  end

  @impl true
  def handle_cast({:recovery, component, time}, state) do
    case Map.get(state.failures, component) do
      nil -> {:noreply, state}
      failure_time ->
        rto_ms = time - failure_time
        Logger.info("Recovery complete: #{component} in #{rto_ms}ms")
        failures = Map.delete(state.failures, component)
        recovery_times = [{component, rto_ms, DateTime.utc_now()} | state.recovery_times]
        {:noreply, %{state | failures: failures, recovery_times: Enum.take(recovery_times, 1000)}}
    end
  end
end
```

## Best Practices

1. **Define RTO per service tier** -- critical user-facing services need tighter RTO than batch processing systems.
2. **Automate failover** -- manual failover adds minutes to recovery time; automate detection and switchover.
3. **Practice recovery regularly** -- untested recovery procedures fail under pressure; run chaos engineering exercises.
4. **Measure actual recovery time** -- track real incidents and compare against RTO targets to identify gaps.
5. **Include verification in RTO** -- the system is not recovered until it is verified healthy, not just running.

## Related Terms

- [RPO](@/glossary/rpo.md) -- recovery point objective, the data loss companion to RTO
- **Uptime** -- the availability metric that RTO directly impacts
- **SLA** -- service level agreements that specify RTO commitments
- [Replication](@/glossary/replication.md) -- the infrastructure that enables rapid recovery

## See Also

- [Disaster Recovery](/architecture/) -- comprehensive recovery planning
- [Supervision Trees](/capabilities/) -- BEAM's process-level recovery mechanism

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
