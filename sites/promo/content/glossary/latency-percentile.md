+++
title = "Latency Percentile"
weight = 50
[extra]
description = "A latency percentile is a statistical measure indicating the response time below which a given percentage of requests complete, providing a more accurate picture of user experience than averages by capturing tail latency behavior"
category = "data"
related_terms = ["p95", "p99", "mean", "median", "percentile", "page-load", "kpi"]
tags = ["glossary", "latency", "percentile", "performance", "response-time", "tail-latency", "monitoring", "sla"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "11 min"
difficulty = "intermediate"
quality_score = 87
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Latency percentiles reveal tail behavior that averages hide, making P95 and P99 the standard metrics for monitoring real user experience in the Prismatic Platform"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["latency percentile", "P95 latency", "P99 latency", "tail latency", "response time distribution", "performance monitoring", "SLA measurement", "request latency"]
image = "/images/sections/glossary.png"
image_alt = "Latency Percentile - Prismatic Platform"
word_count = 950
see_also = ["capabilities", "architecture", "performance-testing"]
+++

## Definition

A latency percentile is a statistical measure that describes the distribution of response times in a system. The Nth percentile latency is the value below which N% of all observed response times fall. For example, a P95 latency of 120ms means that 95% of requests complete in 120ms or less, while 5% take longer. Latency percentiles are preferred over mean (average) latency for performance monitoring because they expose tail behavior -- the slow requests that disproportionately affect user experience and are hidden by averages.

The distinction matters significantly: a system with mean latency of 50ms might have P99 latency of 2000ms, meaning 1 in 100 users waits 40x longer than "average." Mean latency would report this system as "fast," while percentile analysis reveals a severe tail latency problem. For this reason, industry-standard SLAs and SLOs are defined in terms of percentiles, not averages.

## Technical Deep Dive

Computing latency percentiles requires storing the full distribution of observed values, not just running averages. Common approaches include: sorted arrays (exact but memory-intensive), t-digest (approximate, constant memory, mergeable across nodes), and HDR Histogram (High Dynamic Range, fixed memory, microsecond precision). For distributed systems, t-digest is preferred because digests from multiple nodes can be merged to produce accurate global percentiles -- a property that simple histograms lack.

The BEAM runtime introduces interesting latency characteristics. Process scheduling adds microsecond-level jitter. Garbage collection in individual processes can cause millisecond pauses, but because each Erlang process has its own heap, GC never stops the entire system -- unlike JVM stop-the-world collections. This means BEAM applications typically have tight latency distributions with low P99/P50 ratios (often below 5x), while JVM applications can show 100x or higher ratios during GC pauses.

Coordinated omission is a critical measurement pitfall: if your load generator waits for each response before sending the next request, slow responses reduce the request rate, hiding the true latency impact. Corrected measurements account for the requests that would have been sent during the slow response window.

## Usage in Prismatic Platform

The Prismatic Platform enforces strict latency percentile requirements through the Page Load Performance Standard (P0 policy). All pages must load under 250ms total, with server-side render under 100ms, LiveView mount under 150ms, and event handlers under 50ms. These limits are measured at P95 in production via telemetry, with alerts triggering at P95 > 200ms. The `mix performance.check` task validates these thresholds and returns exit code 1 on violations, blocking merges.

Telemetry events (`:prismatic_web, :request, :stop`) emit timing metadata that feeds into the platform's monitoring stack. ETS-based histograms track per-route latency distributions with 1ms bucket resolution. The OSINT tool execution pipeline tracks per-tool P50, P95, and P99 latencies to identify slow external API integrations and schedule retries appropriately.

## Code Examples

```elixir
defmodule PrismaticWeb.Telemetry.LatencyTracker do
  @moduledoc "Tracks request latency distributions and computes percentiles."

  use GenServer

  @type percentile :: float()
  @type milliseconds :: non_neg_integer()

  @spec record_latency(String.t(), milliseconds()) :: :ok
  def record_latency(route, latency_ms) do
    GenServer.cast(__MODULE__, {:record, route, latency_ms})
  end

  @spec get_percentile(String.t(), percentile()) :: {:ok, milliseconds()} | {:error, :no_data}
  def get_percentile(route, percentile) when percentile > 0 and percentile < 100 do
    GenServer.call(__MODULE__, {:percentile, route, percentile})
  end

  @impl GenServer
  def handle_call({:percentile, route, pct}, _from, state) do
    case Map.get(state.latencies, route) do
      nil ->
        {:reply, {:error, :no_data}, state}

      values ->
        sorted = Enum.sort(values)
        index = ceil(length(sorted) * pct / 100) - 1
        value = Enum.at(sorted, max(index, 0))
        {:reply, {:ok, value}, state}
    end
  end

  @impl GenServer
  def handle_cast({:record, route, latency_ms}, state) do
    updated = Map.update(state.latencies, route, [latency_ms], &[latency_ms | &1])
    {:noreply, %{state | latencies: updated}}
  end
end

# Telemetry handler that feeds latency data
defmodule PrismaticWeb.Telemetry.RequestHandler do
  def handle_event([:prismatic_web, :request, :stop], measurements, metadata, _config) do
    latency_ms = System.convert_time_unit(measurements.duration, :native, :millisecond)
    PrismaticWeb.Telemetry.LatencyTracker.record_latency(metadata.route, latency_ms)
  end
end
```

## Best Practices

Monitor P50, P95, and P99 as standard latency KPIs -- P50 shows typical experience, P95 shows degraded experience, P99 shows worst-case experience. Set SLOs based on P95 or P99, never on mean or P50. Use t-digest or HDR Histogram for memory-efficient percentile computation in production. Account for coordinated omission in load testing by using open-loop (constant-rate) generators. Alert on percentile degradation trends (three consecutive P95 increases) rather than single-point breaches. Store raw latency distributions, not pre-computed percentiles, to enable retrospective analysis at any percentile level.

## Related Terms

- **P95** -- the 95th percentile latency, a standard performance SLO
- **P99** -- the 99th percentile latency, measuring worst-case experience
- [Mean](@/glossary/mean.md) -- arithmetic average that hides tail behavior
- [Median](@/glossary/median.md) -- 50th percentile, the typical experience measure
- **Page Load** -- end-to-end page rendering time measured in percentiles

## See Also

- [Capabilities](/capabilities/) -- performance monitoring capabilities
- [Architecture](/architecture/) -- telemetry and monitoring architecture

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
