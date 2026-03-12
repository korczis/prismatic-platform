+++
title = "Benchmark"
weight = 50
[extra]
description = "A standardized test or measurement used to evaluate and compare the performance, quality, or correctness of a system against a known reference point"
category = "quality"
related_terms = ["accuracy", "assertion", "artifact", "completeness", "complexity", "behavioral-drift"]
tags = ["glossary", "benchmark", "performance", "benchee", "testing", "metrics", "quality", "beam"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "9 min"
difficulty = "intermediate"
quality_score = 85
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Benchmarks provide quantitative baselines for performance validation, ensuring the Prismatic Platform meets its sub-250ms page load and sub-100ms server render requirements"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["benchmark", "performance testing", "Benchee", "baseline", "regression", "throughput", "latency", "measurement", "comparison", "profiling"]
image = "/images/sections/glossary.png"
image_alt = "Benchmark - Prismatic Platform"
word_count = 920
see_also = ["capabilities", "architecture", "agents"]
+++

## Definition

A benchmark is a standardized test, measurement, or reference point used to evaluate and compare the performance, quality, or correctness of a system or component. Benchmarks establish quantitative baselines against which future measurements can be compared, enabling detection of performance regressions, validation of optimizations, and objective comparison between alternative implementations. Good benchmarks are reproducible, representative of real workloads, and measured under controlled conditions.

In the Prismatic Platform, benchmarks enforce the P0 performance standards: sub-250ms total page load, sub-100ms server-side render, sub-150ms LiveView mount, and sub-50ms LiveView handle_event.

## Technical Deep Dive

### Benchmark Types

| Type | Purpose | Tool | Prismatic Usage |
|------|---------|------|-----------------|
| **Microbenchmark** | Function-level timing | Benchee | ETS lookup, GenServer call latency |
| **Macrobenchmark** | End-to-end timing | Custom + Benchee | Page load, API response |
| **Load benchmark** | Concurrency stress | Benchee + custom | Connection pool, PubSub throughput |
| **Comparison** | A vs B implementation | Benchee | Algorithm selection |

### Benchee Framework

```elixir
Benchee.run(
  %{
    "ETS lookup" => fn -> :ets.lookup(:cache, "key") end,
    "GenServer call" => fn -> GenServer.call(Cache, {:get, "key"}) end
  },
  time: 10,
  memory_time: 2,
  warmup: 2,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.HTML, file: "benchmarks/cache_lookup.html"}
  ]
)
```

## Architecture and Implementation

```elixir
defmodule PrismaticPerformance.BenchmarkRunner do
  @moduledoc """
  Automated benchmark runner that validates platform performance
  against P0 hard limits. Failures block deployment.
  """

  @hard_limits %{
    page_load_ms: 250,
    server_render_ms: 100,
    liveview_mount_ms: 150,
    liveview_event_ms: 50,
    health_check_ms: 10
  }

  @type benchmark_result :: %{
          metric: atom(),
          p50: float(),
          p95: float(),
          p99: float(),
          max: float(),
          passes: boolean()
        }

  @spec run_all() :: {:ok, [benchmark_result()]} | {:error, :performance_violation}
  def run_all do
    results = Enum.map(@hard_limits, fn {metric, limit} ->
      measurements = collect_measurements(metric, 100)
      sorted = Enum.sort(measurements)

      result = %{
        metric: metric,
        p50: percentile(sorted, 50),
        p95: percentile(sorted, 95),
        p99: percentile(sorted, 99),
        max: List.last(sorted),
        passes: percentile(sorted, 95) < limit
      }

      :telemetry.execute([:prismatic, :benchmark, :result], %{p95: result.p95}, %{metric: metric})
      result
    end)

    if Enum.all?(results, & &1.passes) do
      {:ok, results}
    else
      {:error, :performance_violation}
    end
  end

  @spec percentile([number()], number()) :: float()
  defp percentile(sorted, p) do
    index = trunc(length(sorted) * p / 100)
    Enum.at(sorted, min(index, length(sorted) - 1))
  end
end
```

## Usage in Prismatic Platform

- **Performance Gates**: P0 hard limits enforced via benchmarks before deployment
- **O(1) Pattern Detection**: 90-250x speedup validated through comparative benchmarks
- **Git Tree Optimization**: ~100x faster file operations benchmarked against `find`/`ls -R`
- **ETS vs. GenServer**: Sub-millisecond access patterns benchmarked for optimal data access strategy
- **Quality Gate Pipeline**: `mix performance.check` runs benchmark suite as CI gate

## Best Practices

1. **Warm up before measuring**: JIT compilation and cache warming affect initial measurements. Always include a warmup phase.
2. **Use statistical analysis**: Report P50, P95, P99 percentiles, not just averages. Averages hide tail latency.
3. **Control the environment**: Benchmark results are meaningless if the environment varies between runs.
4. **Benchmark realistic workloads**: Microbenchmarks of isolated functions do not predict system-level performance.
5. **Track benchmarks over time**: Store benchmark results as artifacts for regression detection across releases.

## Related Terms

- [Accuracy](@/glossary/accuracy.md) -- correctness benchmarks for data quality
- [Assertion](@/glossary/assertion.md) -- programmatic verification of benchmark results
- [Artifact](@/glossary/artifact.md) -- benchmark reports as evidence artifacts
- [Behavioral Drift](@/glossary/behavioral-drift.md) -- drift detected via benchmark regression
- **Complexity** -- algorithmic complexity affecting benchmark results

## See Also

- [Benchee Documentation](https://hexdocs.pm/benchee/) -- Elixir benchmarking library
- [Performance Testing](@/glossary/performance-testing.md) -- comprehensive performance validation

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
