+++
title = "Request Rate"
weight = 50

[extra]
description = "The number of incoming requests per unit time (typically requests per second), a fundamental throughput metric for capacity planning, rate limiting, and performance monitoring."
category = "api"
related_terms = ["throttling", "sla", "throughput", "sliding-window", "status-code", "time-to-first-byte"]
tags = ["request-rate", "throughput", "metrics", "performance", "capacity", "rate-limiting"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "intermediate"
quality_score = 83
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Request rate monitoring enables capacity planning and abuse detection, with Prismatic Platform enforcing rate limits through token bucket and sliding window algorithms."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Request Rate", "throughput", "RPS", "metrics", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Request Rate - Prismatic Platform"
word_count = 850
see_also = ["capabilities", "architecture"]
+++

## Definition

**Request rate** measures the volume of incoming requests per unit of time, typically expressed as requests per second (RPS) or requests per minute (RPM). It is a primary throughput metric that drives capacity planning, auto-scaling decisions, rate limiting policies, and performance monitoring. A sudden spike in request rate may indicate legitimate traffic growth, a viral event, a DDoS attack, or a misconfigured client in a retry loop.

Understanding request rate patterns -- baseline, peak, seasonal, and anomalous -- is essential for operating reliable systems. The Prismatic Platform monitors request rates across all entry points: the Phoenix web application (port 4000), the API gateway (port 4004), and internal GenServer call rates.

## Technical Deep Dive

Request rate measurement uses counters and time windows. The simplest approach counts requests in fixed time buckets (e.g., per-second counters). More sophisticated approaches use sliding windows or exponentially weighted moving averages (EWMA) that provide smoother rate estimates without the edge effects of fixed windows.

Rate limiting enforces maximum request rates to protect system resources. Common algorithms include the token bucket (permits accumulate at a fixed rate, each request consumes one permit), leaky bucket (requests queue and drain at a fixed rate), and sliding window log (tracks individual request timestamps within a window). Each has different burst tolerance and memory characteristics.

The BEAM's process model naturally distributes request handling across scheduler threads, but downstream resources (database connections, external APIs) may not scale as gracefully. Request rate monitoring at these bottleneck points prevents overload.

## Usage in Prismatic Platform

The API gateway monitors request rates per endpoint and per client, enforcing configurable rate limits. OSINT tool execution is rate-limited per tool and per user to prevent abuse of external intelligence APIs. The Perimeter system's asset discovery operations are rate-limited to avoid triggering target organization's security controls.

Telemetry events track request rates across all Phoenix endpoints, with metrics exported for dashboard visualization and alerting.

## Code Examples

```elixir
defmodule PrismaticApi.RateMonitor do
  @moduledoc """
  Monitors and enforces request rate limits using sliding window counters.
  """

  use GenServer

  @window_seconds 60
  @cleanup_interval_ms 10_000

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec record_request(String.t()) :: :ok
  def record_request(client_id) do
    GenServer.cast(__MODULE__, {:record, client_id, System.system_time(:second)})
  end

  @spec current_rate(String.t()) :: non_neg_integer()
  def current_rate(client_id) do
    GenServer.call(__MODULE__, {:rate, client_id})
  end

  @impl true
  def init(_opts) do
    table = :ets.new(:request_rates, [:set, :private])
    schedule_cleanup()
    {:ok, %{table: table}}
  end

  @impl true
  def handle_cast({:record, client_id, timestamp}, %{table: table} = state) do
    existing = case :ets.lookup(table, client_id) do
      [{_, timestamps}] -> timestamps
      [] -> []
    end
    :ets.insert(table, {client_id, [timestamp | existing]})
    {:noreply, state}
  end

  @impl true
  def handle_call({:rate, client_id}, _from, %{table: table} = state) do
    cutoff = System.system_time(:second) - @window_seconds
    count = case :ets.lookup(table, client_id) do
      [{_, timestamps}] -> Enum.count(timestamps, &(&1 >= cutoff))
      [] -> 0
    end
    {:reply, count, state}
  end

  @impl true
  def handle_info(:cleanup, %{table: table} = state) do
    cutoff = System.system_time(:second) - @window_seconds
    :ets.foldl(fn {key, timestamps}, _acc ->
      filtered = Enum.filter(timestamps, &(&1 >= cutoff))
      :ets.insert(table, {key, filtered})
    end, nil, table)
    schedule_cleanup()
    {:noreply, state}
  end

  defp schedule_cleanup, do: Process.send_after(self(), :cleanup, @cleanup_interval_ms)
end
```

## Best Practices

1. **Establish baseline rates** -- know your normal request rates before you can detect anomalies.
2. **Use per-client rate limiting** -- global rate limits penalize well-behaved clients when one client misbehaves.
3. **Return 429 with Retry-After** -- rate-limited responses should include a `Retry-After` header telling clients when to retry.
4. **Monitor rate limit hits** -- frequent rate limiting indicates either insufficient limits or client misconfiguration.
5. **Separate rate limits by endpoint** -- expensive operations (OSINT tool execution) need tighter limits than lightweight reads.

## Related Terms

- **Throttling** -- the enforcement mechanism for request rate limits
- **Sliding Window** -- the time-based window for rate calculation
- **SLA** -- service level agreements that define acceptable request rates
- **Status Code** -- HTTP 429 indicates rate limit exceeded

## See Also

- [API Gateway](/architecture/) -- request rate monitoring and enforcement
- [Performance Standards](/capabilities/) -- platform throughput requirements

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
