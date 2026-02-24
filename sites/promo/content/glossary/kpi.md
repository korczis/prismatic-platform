+++
title = "KPI"
weight = 50
[extra]
description = "A Key Performance Indicator (KPI) is a quantifiable metric that measures how effectively an organization, team, or system achieves its critical objectives, providing actionable data for decision-making and continuous improvement"
category = "data"
related_terms = ["mean", "median", "percentile", "p95", "p99", "outlier", "quality-floor"]
tags = ["glossary", "kpi", "metrics", "performance", "measurement", "objectives", "data-driven", "analytics"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "11 min"
difficulty = "beginner"
quality_score = 86
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "KPIs provide quantifiable measurements of platform health, quality compliance, and operational effectiveness across all 115 Prismatic umbrella apps"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["KPI", "key performance indicator", "metrics", "measurement", "performance tracking", "objectives", "business metrics", "operational metrics"]
image = "/images/sections/glossary.png"
image_alt = "KPI - Prismatic Platform"
word_count = 910
see_also = ["capabilities", "architecture", "quality-floor"]
+++

## Definition

A Key Performance Indicator (KPI) is a quantifiable measurement that evaluates the success of an organization, project, or system in achieving its strategic and operational objectives. KPIs are distinguished from general metrics by their direct connection to critical goals: while a system may track hundreds of metrics, only those that measure progress toward defined objectives qualify as KPIs. Effective KPIs are specific, measurable, achievable, relevant, and time-bound (SMART), and they provide actionable information that drives decisions rather than merely describing state.

KPIs operate at multiple levels: strategic KPIs measure long-term organizational goals (revenue growth, market position), tactical KPIs measure department or team effectiveness (sprint velocity, bug fix rate), and operational KPIs measure real-time system performance (response latency, error rate, throughput). The distinction matters because different stakeholders need different KPIs, and aggregating operational metrics into strategic indicators requires careful statistical treatment.

## Technical Deep Dive

Designing effective KPIs requires understanding the distinction between leading and lagging indicators. Leading indicators predict future outcomes (code review coverage predicts defect rates), while lagging indicators measure past results (production incident count). A balanced KPI set includes both types. In software platforms, common technical KPIs include: P95 latency, error rate, deployment frequency, mean time to recovery (MTTR), test coverage, mutation score, and quality gate pass rate.

KPI dashboards must guard against vanity metrics -- numbers that look impressive but do not inform decisions. Code coverage of 95% is meaningless if tests make no assertions (hence mutation testing). High deployment frequency is meaningless if deployments cause incidents. Each KPI needs context: baseline values, targets, trend direction, and alerting thresholds. Statistical process control (SPC) techniques -- control charts with upper and lower control limits derived from historical variance -- distinguish normal variation from actionable signals.

Time-series storage is essential for KPI tracking. PostgreSQL with TimescaleDB extension provides hypertable partitioning that maintains query performance as KPI data accumulates over months and years. Retention policies automatically aggregate old data (minute granularity to hourly, hourly to daily) while preserving recent detail.

## Usage in Prismatic Platform

The Prismatic Platform tracks KPIs across every operational dimension. Quality DNA (`.claude/quality-dna/current-state.json`) records 13 quality domain scores as KPIs, with the Quality Floor Guardian monitoring their trend. The platform's current state -- 100/100 quality score, 0 QDP, 0 compilation warnings -- represents KPI targets that have been achieved and must be maintained. The 11-phase pre-commit pipeline measures individual phase durations as operational KPIs, alerting when any phase exceeds its time budget.

Platform-level KPIs include: total umbrella apps (115), agent count (530), OSINT tool count (127), promo site page count (2,381), test count (121+), and generation fitness score (0.9995). These are tracked across sessions through session context files and Quality DNA, enabling trend analysis across the platform's evolution from Gen 1 to Gen 19.

## Code Examples

```elixir
defmodule PrismaticSafety.KPITracker do
  @moduledoc "Tracks and evaluates Key Performance Indicators across platform domains."

  use GenServer

  @type kpi :: %{
    name: String.t(),
    value: number(),
    target: number(),
    direction: :higher_is_better | :lower_is_better,
    category: :quality | :performance | :security | :operational,
    timestamp: DateTime.t()
  }

  @spec record(String.t(), number(), keyword()) :: :ok
  def record(name, value, opts \\ []) do
    GenServer.cast(__MODULE__, {:record, name, value, opts})
  end

  @spec evaluate(String.t()) :: {:ok, :on_target | :warning | :critical} | {:error, :not_found}
  def evaluate(name) do
    GenServer.call(__MODULE__, {:evaluate, name})
  end

  @impl GenServer
  def handle_call({:evaluate, name}, _from, state) do
    case Map.get(state.kpis, name) do
      nil ->
        {:reply, {:error, :not_found}, state}

      %{value: value, target: target, direction: direction} ->
        status = classify_kpi(value, target, direction)
        {:reply, {:ok, status}, state}
    end
  end

  defp classify_kpi(value, target, :lower_is_better) do
    cond do
      value <= target -> :on_target
      value <= target * 1.2 -> :warning
      true -> :critical
    end
  end

  defp classify_kpi(value, target, :higher_is_better) do
    cond do
      value >= target -> :on_target
      value >= target * 0.8 -> :warning
      true -> :critical
    end
  end
end
```

## Best Practices

Define KPIs before building dashboards -- the indicator must be derived from a clear objective. Include both leading and lagging indicators for each domain. Set thresholds based on statistical baselines, not arbitrary round numbers. Review KPI relevance quarterly and retire metrics that no longer drive decisions. Automate KPI collection through telemetry rather than manual reporting to ensure consistency. Alert on trend changes (three consecutive degradations) rather than single-point breaches to reduce false positives. Store KPI history in time-series-optimized storage for long-term trend analysis.

## Related Terms

- [Mean](@/glossary/mean.md) -- arithmetic average used in KPI calculations
- [Median](@/glossary/median.md) -- middle-value statistic resistant to outliers
- **P95** -- 95th percentile latency KPI
- **Quality Floor** -- minimum KPI threshold for quality metrics
- **Percentile** -- statistical measure used in performance KPIs

## See Also

- [Capabilities](/capabilities/) -- platform capabilities measured by KPIs
- [Architecture](/architecture/) -- telemetry architecture for KPI collection

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
