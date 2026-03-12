+++
title = "Median"
weight = 50
[extra]
description = "The median is the middle value in a sorted dataset, dividing the distribution into two equal halves, providing an outlier-resistant measure of central tendency that accurately represents typical experience in skewed distributions like response latency"
category = "data"
related_terms = ["mean", "percentile", "p95", "p99", "outlier", "kpi", "latency-percentile"]
tags = ["glossary", "median", "statistics", "central-tendency", "robust-statistics", "percentile-50", "data-analysis"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "10 min"
difficulty = "beginner"
quality_score = 84
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "The median (P50) provides the most accurate single-number summary of typical user experience because it is immune to the outlier distortion that makes mean latency misleading"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["median", "middle value", "P50", "central tendency", "robust statistic", "outlier resistant", "descriptive statistics"]
image = "/images/sections/glossary.png"
image_alt = "Median - Prismatic Platform"
word_count = 870
see_also = ["capabilities", "architecture", "performance-testing"]
+++

## Definition

The median is the value separating the higher half from the lower half of a dataset when arranged in ascending order. For an odd number of observations, the median is the middle value. For an even number, it is the average of the two middle values. Equivalently, the median is the 50th percentile (P50) -- the value below which 50% of observations fall.

The median's fundamental property is robustness to outliers. Unlike the mean, which is pulled toward extreme values, the median remains stable regardless of how extreme the endpoints become. Replacing the largest value in a dataset with infinity changes the mean dramatically but leaves the median unchanged. This robustness makes the median the preferred single-number summary for skewed distributions such as response latency, income, file sizes, and session durations.

## Technical Deep Dive

Computing the exact median requires sorting, which is O(n log n). The selection problem (finding the kth smallest element) can be solved in O(n) time using Quickselect or the median-of-medians algorithm, but the constant factors make these algorithms practical only for very large datasets. For streaming data, exact median computation requires storing all values (or a sorted subset), which is impractical for high-volume metrics.

Approximate streaming median algorithms trade accuracy for bounded memory. The t-digest algorithm maintains a compressed representation of the distribution that provides accurate percentile estimates (including median) with constant memory and O(1) amortized insertion. The P-square algorithm estimates specific percentiles using five markers updated with each observation, requiring only O(1) memory. The GK algorithm (Greenwald-Khanna) provides epsilon-approximate quantiles with O(1/epsilon * log(epsilon * n)) memory.

In the BEAM ecosystem, the `:timer.tc/1` function returns execution time in microseconds, and collecting these into sorted lists or t-digest structures enables efficient median computation for performance monitoring. ETS ordered sets maintain insertion-order sortedness, enabling O(log n) median lookups on pre-sorted data.

## Usage in Prismatic Platform

The Prismatic Platform uses median as the primary "typical experience" metric. While the Page Load Performance Standard sets hard limits at P95, the median provides the baseline comparison point: if P50 is 40ms and P95 is 200ms, the 5x ratio indicates moderate tail latency. If P50 is 40ms and P95 is 2000ms, the 50x ratio signals a severe bimodal distribution requiring investigation.

Quality DNA reports include median quality scores across app groups, providing a robust summary unaffected by outlier apps that may temporarily score exceptionally high or low. OSINT tool execution time monitoring uses median response times per tool to establish baselines for rate limiting and timeout configuration.

## Code Examples

```elixir
defmodule PrismaticSafety.Statistics.Median do
  @moduledoc "Median computation with exact and approximate methods."

  @spec exact(list(number())) :: number() | nil
  def exact([]), do: nil
  def exact(values) do
    sorted = Enum.sort(values)
    count = length(sorted)
    mid = div(count, 2)

    if rem(count, 2) == 0 do
      (Enum.at(sorted, mid - 1) + Enum.at(sorted, mid)) / 2
    else
      Enum.at(sorted, mid)
    end
  end

  @doc "Quickselect for O(n) average-case median finding."
  @spec quickselect(list(number())) :: number() | nil
  def quickselect([]), do: nil
  def quickselect(values) do
    k = div(length(values), 2)
    select_kth(values, k)
  end

  defp select_kth([pivot], _k), do: pivot
  defp select_kth(values, k) do
    pivot = Enum.random(values)
    {lower, equal, upper} = partition(values, pivot)

    cond do
      k < length(lower) -> select_kth(lower, k)
      k < length(lower) + length(equal) -> pivot
      true -> select_kth(upper, k - length(lower) - length(equal))
    end
  end

  defp partition(values, pivot) do
    Enum.reduce(values, {[], [], []}, fn v, {lo, eq, hi} ->
      cond do
        v < pivot -> {[v | lo], eq, hi}
        v == pivot -> {lo, [v | eq], hi}
        true -> {lo, eq, [v | hi]}
      end
    end)
  end
end
```

## Best Practices

Report median alongside mean to reveal distribution skewness -- when median and mean diverge significantly, the distribution is skewed and mean is unreliable. Use streaming approximate algorithms (t-digest) for high-volume real-time median computation rather than sorting all values. Set alerting thresholds on median changes rather than absolute values to detect relative degradation. Use median absolute deviation (MAD) as a robust spread measure alongside the median, replacing mean and standard deviation for skewed data. When comparing two systems, compare median and P95 separately -- a system with better median but worse P95 serves most users better but penalizes its worst-case users more.

## Related Terms

- [Mean](@/glossary/mean.md) -- outlier-sensitive central tendency measure
- **Percentile** -- generalized quantile including median as P50
- **P95** -- 95th percentile complementing median for tail analysis
- **Outlier** -- extreme values that median resists
- [Latency Percentile](@/glossary/latency-percentile.md) -- percentile-based latency monitoring

## See Also

- [Capabilities](/capabilities/) -- statistical analysis capabilities
- [Architecture](/architecture/) -- metrics and monitoring architecture

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
