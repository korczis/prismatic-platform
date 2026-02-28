+++
title = "Response Distribution"
weight = 50

[extra]
description = "The statistical distribution of response times across requests, revealing performance characteristics through percentiles (P50, P95, P99) rather than simple averages."
category = "data"
related_terms = ["time-to-first-byte", "standard-deviation", "variance", "statistics", "sla", "threshold"]
tags = ["response-distribution", "latency", "percentiles", "performance", "monitoring", "statistics"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "advanced"
quality_score = 84
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Response distributions reveal tail latency that averages hide -- Prismatic Platform monitors P95 and P99 percentiles to ensure consistent user experience."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Response Distribution", "latency", "percentiles", "P99", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Response Distribution - Prismatic Platform"
word_count = 870
see_also = ["capabilities", "architecture"]
+++

## Definition

**Response distribution** describes the statistical spread of response times across all requests to a system. Rather than summarizing performance with a single average, the distribution reveals the full picture: the median (P50), the typical worst case (P95), and the extreme tail (P99). A system with a 50ms average but a 2-second P99 provides a very different experience than one with a 100ms average and a 150ms P99.

Response time distributions are typically right-skewed (long tail to the right), meaning most requests complete quickly but a minority takes significantly longer. This skew makes averages misleading -- the mean is pulled up by outliers while the majority of users experience much faster responses.

## Technical Deep Dive

Response distributions follow characteristic shapes depending on the system architecture. A healthy web application typically shows a log-normal distribution -- most requests cluster near the mode, with a gradually declining tail. Bimodal distributions (two peaks) indicate two distinct processing paths (e.g., cache hit vs. cache miss). Heavy tails indicate occasional blocking operations (garbage collection, lock contention, slow queries).

Key percentiles and their significance: P50 (median) represents the typical experience. P90 represents the threshold where 10% of users see worse performance. P95 is a common SLA target. P99 represents tail latency that affects 1 in 100 requests. P99.9 matters for high-volume systems where even 0.1% of slow requests affects thousands of users.

Histogram-based measurement (bucketed counters at pre-defined latency boundaries) provides memory-efficient distribution tracking. The HDR Histogram algorithm offers high-precision percentile estimation with fixed memory overhead regardless of sample count.

## Usage in Prismatic Platform

The platform enforces response distribution targets: page loads under 250ms (P95), server-side render under 100ms (P95), LiveView mount under 150ms (P95), and handle_event under 50ms (P95). These are P95 targets, meaning 95% of requests must meet the threshold.

Telemetry events capture response times for every request, and the monitoring system maintains running histograms that can be queried for any percentile at any time.

## Code Examples

```elixir
defmodule PrismaticMonitor.ResponseDistribution do
  @moduledoc """
  Tracks response time distributions with percentile calculation.
  Uses sorted insertion for accurate percentile computation.
  """

  use GenServer

  @max_samples 10_000

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec record(String.t(), non_neg_integer()) :: :ok
  def record(endpoint, duration_us) do
    GenServer.cast(__MODULE__, {:record, endpoint, duration_us})
  end

  @spec percentile(String.t(), float()) :: non_neg_integer()
  def percentile(endpoint, p) when p >= 0 and p <= 1 do
    GenServer.call(__MODULE__, {:percentile, endpoint, p})
  end

  @impl true
  def init(_opts), do: {:ok, %{}}

  @impl true
  def handle_cast({:record, endpoint, duration}, state) do
    samples = Map.get(state, endpoint, [])
    updated = Enum.take([duration | samples], @max_samples)
    {:noreply, Map.put(state, endpoint, updated)}
  end

  @impl true
  def handle_call({:percentile, endpoint, p}, _from, state) do
    samples = Map.get(state, endpoint, [])
    result = calculate_percentile(Enum.sort(samples), p)
    {:reply, result, state}
  end

  defp calculate_percentile([], _p), do: 0
  defp calculate_percentile(sorted, p) do
    index = round(p * (length(sorted) - 1))
    Enum.at(sorted, index, 0)
  end
end
```

## Best Practices

1. **Report percentiles, not averages** -- averages hide tail latency that degrades user experience.
2. **Set SLAs on P95 or P99** -- these capture the realistic worst-case experience for most users.
3. **Track distributions over time** -- shifting distributions indicate performance changes before averages move.
4. **Investigate bimodal distributions** -- two peaks mean two different code paths with different performance characteristics.
5. **Use histograms for memory efficiency** -- storing every sample does not scale; bucket-based histograms provide accurate percentiles with bounded memory.

## Related Terms

- **Time to First Byte** -- a specific latency metric within the response distribution
- **Standard Deviation** -- measures spread around the mean
- **Variance** -- the squared deviation measure underlying distributions
- **SLA** -- service level agreements that define acceptable distribution percentiles
- **Threshold** -- the cutoff values applied to distribution percentiles

## See Also

- [Performance Standards](/capabilities/) -- platform response time requirements
- [Monitoring Architecture](/architecture/) -- telemetry infrastructure for distribution tracking

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
