+++
title = "Distribution"
weight = 50

[extra]
description = "Statistical description of how values are spread across a dataset, characterized by shape, central tendency, and dispersion, essential for anomaly detection and quality scoring."
category = "data"
related_terms = ["iqr", "f1-score", "data-quality", "dimension", "analytics", "duckdb"]
tags = ["glossary", "distribution", "statistics", "analytics", "anomaly-detection", "data-analysis"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "intermediate"
quality_score = 83
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Understanding data distributions enables the Prismatic Platform to detect anomalies in security ratings, identify outliers in OSINT findings, and validate quality metric distributions across the 115-app umbrella."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Distribution", "statistics", "normal", "anomaly", "glossary", "Prismatic Platform", "analytics"]
image = "/images/sections/glossary.png"
image_alt = "Distribution - Prismatic Platform"
word_count = 830
see_also = ["capabilities", "architecture", "technologies"]
+++

## Definition

A statistical distribution describes how values in a dataset are spread across the possible range, characterized by measures of central tendency (mean, median, mode), dispersion (variance, standard deviation, IQR), and shape (skewness, kurtosis). Understanding distributions is fundamental to data analysis because it determines which analytical methods are valid, how to detect anomalies, and what constitutes "normal" behavior in a system. Common distribution types include normal (Gaussian), uniform, exponential, Poisson, and power law distributions.

In the context of platform monitoring and intelligence analysis, distribution analysis enables anomaly detection (values far from expected distribution), threshold setting (based on percentiles rather than absolute values), and quality assessment (verifying that metrics follow expected patterns).

## Technical Deep Dive

| Distribution | Shape | Use Case in Prismatic | Detection Method |
|-------------|-------|----------------------|-----------------|
| **Normal** | Bell curve | Quality scores, performance metrics | Shapiro-Wilk test |
| **Exponential** | Right-skewed | Time between events, response times | QQ-plot |
| **Power Law** | Heavy tail | OSINT finding frequencies, link counts | Log-log plot |
| **Uniform** | Flat | Random identifiers, hash distributions | Chi-squared test |
| **Bimodal** | Two peaks | Healthy vs unhealthy system states | Kernel density estimation |

## Usage in Prismatic Platform

```elixir
defmodule Prismatic.Analytics.Distribution do
  @moduledoc """
  Statistical distribution analysis for platform metrics,
  supporting anomaly detection, percentile computation,
  and distribution characterization.
  """

  @type stats :: %{
    count: non_neg_integer(),
    mean: float(),
    median: float(),
    std_dev: float(),
    min: number(),
    max: number(),
    p25: float(),
    p75: float(),
    p95: float(),
    p99: float(),
    iqr: float(),
    skewness: float()
  }

  @spec describe(list(number())) :: {:ok, stats()} | {:error, :empty_dataset}
  def describe([]), do: {:error, :empty_dataset}
  def describe(values) do
    sorted = Enum.sort(values)
    n = length(sorted)
    mean = Enum.sum(values) / n

    {:ok, %{
      count: n,
      mean: mean,
      median: percentile(sorted, 0.5),
      std_dev: std_dev(values, mean),
      min: List.first(sorted),
      max: List.last(sorted),
      p25: percentile(sorted, 0.25),
      p75: percentile(sorted, 0.75),
      p95: percentile(sorted, 0.95),
      p99: percentile(sorted, 0.99),
      iqr: percentile(sorted, 0.75) - percentile(sorted, 0.25),
      skewness: skewness(values, mean)
    }}
  end

  @spec detect_anomalies(list(number()), float()) :: list({non_neg_integer(), number()})
  def detect_anomalies(values, z_threshold \\ 3.0) do
    mean = Enum.sum(values) / length(values)
    sd = std_dev(values, mean)

    values
    |> Enum.with_index()
    |> Enum.filter(fn {value, _idx} ->
      z_score = abs(value - mean) / max(sd, 0.0001)
      z_score > z_threshold
    end)
    |> Enum.map(fn {value, idx} -> {idx, value} end)
  end

  defp percentile(sorted, p) do
    k = (length(sorted) - 1) * p
    f = floor(k)
    c = ceil(k)

    if f == c do
      Enum.at(sorted, f)
    else
      Enum.at(sorted, f) * (c - k) + Enum.at(sorted, c) * (k - f)
    end
  end

  defp std_dev(values, mean) do
    variance = Enum.reduce(values, 0.0, fn v, acc -> acc + (v - mean) * (v - mean) end) / length(values)
    :math.sqrt(variance)
  end

  defp skewness(values, mean) do
    n = length(values)
    sd = std_dev(values, mean)
    if sd == 0.0, do: 0.0, else:
      Enum.reduce(values, 0.0, fn v, acc -> acc + :math.pow((v - mean) / sd, 3) end) / n
  end
end
```

## Best Practices

1. **Characterize distributions before applying analytics** -- methods assuming normality produce incorrect results on skewed data.
2. **Use percentiles instead of standard deviations for non-normal data** -- IQR-based thresholds are robust to outliers.
3. **Monitor distribution changes over time** -- distribution drift indicates system behavior changes.
4. **Visualize before automating** -- histogram inspection catches patterns that statistical tests miss.
5. **Use appropriate sample sizes** -- distribution estimation requires sufficient data points for statistical significance.

## Related Terms

- **IQR** -- Interquartile range measuring distribution spread
- **F1 Score** -- Classification metric with known distributions
- [Data Quality](@/glossary/data-quality.md) -- Quality metrics analyzed through distributions
- [Dimension](@/glossary/dimension.md) -- Classification axes producing value distributions

## See Also

- [Capabilities](@/capabilities/_index.md) -- Analytics capabilities
- [Architecture](@/architecture/_index.md) -- Data analysis architecture

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
