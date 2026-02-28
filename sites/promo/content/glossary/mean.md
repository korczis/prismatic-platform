+++
title = "Mean"
weight = 50
[extra]
description = "The arithmetic mean is the sum of all values divided by the count of values, providing a measure of central tendency that is sensitive to outliers and commonly used for normally distributed metrics but misleading for skewed distributions like latency"
category = "data"
related_terms = ["median", "percentile", "p95", "p99", "outlier", "moving-average", "kpi"]
tags = ["glossary", "mean", "average", "statistics", "central-tendency", "metrics", "data-analysis"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "10 min"
difficulty = "beginner"
quality_score = 85
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "While mean provides a useful central tendency measure for normally distributed data, the Prismatic Platform prefers percentiles for latency monitoring because means hide tail behavior"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["mean", "arithmetic mean", "average", "central tendency", "statistical average", "descriptive statistics", "mean calculation"]
image = "/images/sections/glossary.png"
image_alt = "Mean - Prismatic Platform"
word_count = 860
see_also = ["capabilities", "architecture", "performance-testing"]
+++

## Definition

The arithmetic mean (commonly called "average") is the sum of all observed values divided by the number of observations: mean = (sum of xi) / n. As a measure of central tendency, the mean represents the "center of mass" of a distribution -- the value around which data points are balanced. For symmetric, normally distributed data (CPU utilization, throughput rates), the mean accurately summarizes the typical value. For skewed distributions (response latency, file sizes, income), the mean can be misleading because extreme values pull it away from where most observations cluster.

This sensitivity to outliers is the mean's defining characteristic. A single 10-second timeout in 1000 requests with otherwise 50ms latency changes the mean from 50ms to 60ms -- a 20% increase from a single data point affecting 0.1% of users. This is why the software industry has shifted to percentile-based monitoring: the median (P50) and P95/P99 are resistant to outlier distortion.

## Technical Deep Dive

Computing the mean seems trivial, but production implementations face several challenges. Numerical stability: naive summation of floating-point values accumulates rounding errors. Kahan summation or compensated summation algorithms maintain accuracy for large datasets. Streaming computation: for unbounded data streams, a running mean can be maintained with O(1) memory using the Welford online algorithm, which updates the mean incrementally with each new observation without storing all values.

Weighted means assign different importance to observations. Exponentially weighted moving average (EWMA) gives recent observations higher weight than older ones, making it useful for tracking trends in time-series metrics. The BEAM's `:counters` module provides atomic increment operations suitable for maintaining running sums across concurrent processes without locks.

The geometric mean (product of values raised to 1/n) is appropriate for rates and ratios. The harmonic mean (n / sum of reciprocals) is appropriate for averaging rates where the denominator is constant (e.g., averaging speeds for a fixed distance). Using the wrong type of mean produces systematically biased results.

## Usage in Prismatic Platform

The Prismatic Platform uses arithmetic mean selectively: for throughput metrics (requests per second, events processed per minute) and batch operation statistics (average entity count per DD pipeline run). For latency monitoring, the platform explicitly avoids mean in favor of percentiles -- the Page Load Performance Standard defines limits in terms of P95, not average response time.

Quality DNA tracks mean quality scores across domains as a summary statistic, but the Quality Floor Guardian evaluates each domain individually rather than relying on the mean. This prevents a scenario where one domain at 100% compensates for another at 80% -- the mean would show 90% (passing), but the individual floor would correctly flag the 80% domain.

## Code Examples

```elixir
defmodule PrismaticSafety.Statistics do
  @moduledoc "Statistical functions for platform metrics analysis."

  @spec mean(list(number())) :: float() | nil
  def mean([]), do: nil
  def mean(values) do
    Enum.sum(values) / length(values)
  end

  @doc "Welford's online algorithm for streaming mean computation."
  @spec streaming_mean(number(), non_neg_integer(), float()) :: {non_neg_integer(), float()}
  def streaming_mean(new_value, count, current_mean) do
    new_count = count + 1
    delta = new_value - current_mean
    new_mean = current_mean + delta / new_count
    {new_count, new_mean}
  end

  @doc "Exponentially weighted moving average."
  @spec ewma(number(), float(), float()) :: float()
  def ewma(new_value, previous_ewma, alpha \\ 0.1) when alpha > 0 and alpha <= 1 do
    alpha * new_value + (1 - alpha) * previous_ewma
  end

  @doc "Kahan compensated summation for numerical stability."
  @spec kahan_sum(list(float())) :: float()
  def kahan_sum(values) do
    {sum, _compensation} =
      Enum.reduce(values, {0.0, 0.0}, fn value, {sum, comp} ->
        y = value - comp
        t = sum + y
        {t, t - sum - y}
      end)

    sum
  end

  @spec stable_mean(list(float())) :: float() | nil
  def stable_mean([]), do: nil
  def stable_mean(values), do: kahan_sum(values) / length(values)
end
```

## Best Practices

Never use mean alone for latency monitoring -- always pair with median and P95/P99 to capture distribution shape. Use Welford's online algorithm for streaming mean computation to avoid storing all values. Apply Kahan summation when computing means over large floating-point datasets to prevent numerical drift. Report standard deviation alongside mean to indicate spread -- a mean of 100ms with std dev 5ms tells a different story than mean 100ms with std dev 200ms. Use geometric mean for comparing performance ratios across benchmarks (SPECint convention). Clearly label whether you report arithmetic, geometric, or harmonic mean -- the term "average" is ambiguous.

## Related Terms

- [Median](@/glossary/median.md) -- outlier-resistant central tendency measure
- **Percentile** -- distribution description immune to outlier distortion
- **Moving Average** -- time-weighted mean for trend detection
- **Outlier** -- extreme values that distort the mean
- **P95** -- percentile metric preferred over mean for latency

## See Also

- [Capabilities](/capabilities/) -- analytics and monitoring capabilities
- [Architecture](/architecture/) -- metrics and telemetry architecture

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
