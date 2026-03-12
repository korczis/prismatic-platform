+++
title = "Execution Time"
description = "The elapsed duration of a query, function call, or operation from invocation to completion, measured in microseconds to milliseconds for performance monitoring and optimization."
weight = 50

[extra]
category = "performance"
tags = ["execution-time", "performance", "latency", "profiling", "telemetry", "benchee", "timing", "optimization", "p95", "p99"]
date_created = "2026-02-23"
date_updated = "2026-02-23"
difficulty = "intermediate"
audience = ["developers", "sre", "performance-engineers", "architects"]
related_terms = ["latency", "throughput", "profiling", "telemetry", "benchee", "flame-graph", "percentile"]
key_concepts = ["wall-clock-time", "cpu-time", "percentile-reporting", "tail-latency", "instrumentation"]
platforms = ["beam", "elixir", "telemetry", "benchee"]
prerequisites = ["performance-basics", "telemetry-fundamentals", "statistics"]
use_cases = ["performance-monitoring", "sla-compliance", "bottleneck-detection", "regression-testing", "capacity-planning"]
complexity = "medium"
stability = "mature"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
word_count = 1000
date_modified = "2026-02-23"
keywords = ["Execution Time", "performance", "latency", "glossary", "Prismatic Platform"]
quality_score = 78
see_also = ["capabilities", "architecture"]
image = "/images/sections/glossary.png"
image_alt = "Execution Time - Prismatic Platform"
+++

## Definition and Overview

Execution time is the measured duration between the start and completion of a computational operation, encompassing all processing, I/O waits, and scheduling delays experienced by the operation. In performance engineering, execution time is the primary metric for understanding system responsiveness and identifying optimization opportunities. It is typically measured in microseconds (for in-memory operations) to milliseconds (for I/O-bound operations) and reported as distributions rather than single values to capture the full range of performance behavior.

The distinction between wall-clock time and CPU time is critical for accurate performance analysis. Wall-clock time measures the total elapsed duration including time the process spent waiting (for I/O, locks, scheduling, or network responses). CPU time measures only the time the CPU was actively executing instructions for the operation. A database query might have 2ms of CPU time but 50ms of wall-clock time if it spent 48ms waiting for disk I/O. Understanding which type of execution time is being measured determines the appropriate optimization strategy.

Execution time measurements are inherently statistical. A single measurement is unreliable due to system noise (garbage collection, scheduling jitter, cache effects, background load). Production performance monitoring uses percentile distributions -- P50 (median), P95 (95th percentile), P99 (99th percentile), and P99.9 -- to characterize both typical and tail-end performance. Optimizing the median improves the common case, while optimizing tail latency (P99, P99.9) improves worst-case user experience.

## Technical Deep Dive

### Measurement Methods

| Method | Precision | Overhead | Use Case |
|--------|-----------|----------|----------|
| `:timer.tc/1` | Microseconds | Very low | Function-level timing |
| `System.monotonic_time/1` | Nanoseconds | Minimal | High-precision intervals |
| `:telemetry.span/3` | Configurable | Low | Structured instrumentation |
| Benchee | Statistical | High (benchmark mode) | Micro-benchmarks |
| `:fprof` / `:eprof` | Call-level | High | Profiling investigations |

### Percentile Reporting

| Percentile | Meaning | Typical SLA |
|-----------|---------|-------------|
| **P50** (Median) | Half of requests faster | Informational |
| **P90** | 90% of requests faster | Warning threshold |
| **P95** | 95% of requests faster | Alerting threshold |
| **P99** | 99% of requests faster | SLA boundary |
| **P99.9** | 99.9% of requests faster | Critical alert |

### Common Execution Time Budgets

| Operation | Target | Hard Limit | Category |
|-----------|--------|-----------|----------|
| ETS lookup | < 1 us | < 10 us | In-memory |
| GenServer call (local) | < 100 us | < 1 ms | Inter-process |
| PostgreSQL simple query | < 5 ms | < 50 ms | Database |
| Meilisearch search | < 10 ms | < 100 ms | Search |
| HTTP API response | < 50 ms | < 250 ms | Network |
| LiveView mount | < 100 ms | < 150 ms | UI |
| Page render (full) | < 150 ms | < 250 ms | UI |
| OSINT tool execution | < 5s | < 30s | External API |

## Architecture and Implementation

Execution time monitoring in production systems follows a layered architecture. The instrumentation layer embeds timing measurements at strategic points in the code. The collection layer aggregates raw measurements into statistical summaries using reservoir sampling or histogram data structures. The reporting layer publishes metrics to monitoring dashboards and triggers alerts when thresholds are exceeded.

The instrumentation strategy must balance comprehensiveness against overhead. Instrumenting every function call would provide complete visibility but introduce unacceptable overhead. The recommended approach is to instrument at service boundaries (API endpoints, database queries, external HTTP calls, GenServer calls) where execution time directly impacts user experience, and use profiling tools for deeper investigation when monitoring identifies hotspots.

BEAM's built-in Telemetry library provides the standard instrumentation mechanism for Elixir applications. Telemetry uses a publish-subscribe model where instrumented code emits events with timing measurements, and handlers aggregate and report these measurements without coupling the instrumented code to specific monitoring tools.

## Usage in Prismatic Platform

The Prismatic Platform instruments all critical code paths with Telemetry-based execution time tracking, enforcing hard limits defined in the page load performance policy.

```elixir
defmodule Prismatic.Performance.ExecutionTimer do
  @moduledoc """
  Execution time measurement and reporting utilities.
  Integrates with Telemetry for structured monitoring
  and enforces platform performance standards.
  """

  @spec measure(atom(), (-> result)) :: {non_neg_integer(), result} when result: var
  def measure(operation_name, fun) do
    start = System.monotonic_time(:microsecond)
    result = fun.()
    elapsed = System.monotonic_time(:microsecond) - start

    :telemetry.execute(
      [:prismatic, :execution_time],
      %{duration_us: elapsed},
      %{operation: operation_name}
    )

    {elapsed, result}
  end

  @spec timed_query(Ecto.Queryable.t(), keyword()) :: {non_neg_integer(), list()}
  def timed_query(query, opts \\ []) do
    repo = Keyword.get(opts, :repo, Prismatic.Repo)
    label = Keyword.get(opts, :label, :unnamed_query)

    measure(label, fn -> repo.all(query) end)
  end

  @spec within_budget?(non_neg_integer(), atom()) :: boolean()
  def within_budget?(duration_us, :ets_lookup), do: duration_us < 10
  def within_budget?(duration_us, :genserver_call), do: duration_us < 1_000
  def within_budget?(duration_us, :db_query), do: duration_us < 50_000
  def within_budget?(duration_us, :page_render), do: duration_us < 250_000
  def within_budget?(duration_us, :liveview_mount), do: duration_us < 150_000
  def within_budget?(duration_us, :api_response), do: duration_us < 250_000
  def within_budget?(duration_us, :health_check), do: duration_us < 10_000
  def within_budget?(_duration_us, _operation), do: true
end
```

The platform's pre-commit quality gates include performance regression tests using Benchee. Every new LiveView page must include a benchmark demonstrating that mount time and initial render time fall within the P0 performance standard (< 150ms mount, < 250ms total load). The telemetry pipeline captures execution times for all OSINT tool runs, DD pipeline phases, and API endpoint responses, publishing them to monitoring dashboards for real-time visibility.

## Cross-References

- [Latency](@/glossary/latency.md) -- End-to-end delay measurement
- [Telemetry](@/glossary/telemetry.md) -- Metric collection framework
- [Profiling](@/glossary/profiling.md) -- Detailed execution analysis
- **Health Check** -- Service health with timing verification
- **Livebooks**: `performance_monitoring/` notebooks include profiling and timing analysis
- **Academy**: Performance-related topics reference execution time standards

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
