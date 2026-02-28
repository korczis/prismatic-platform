+++
title = "Dimension"
weight = 50

[extra]
description = "An independent axis of measurement or classification within a data model, enabling multi-dimensional analysis through faceted filtering, aggregation, and cross-tabulation."
category = "data"
related_terms = ["faceted-search", "data-quality", "data-pipeline", "analytics", "duckdb", "distribution"]
tags = ["glossary", "dimension", "analytics", "data-model", "faceted", "classification"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "intermediate"
quality_score = 82
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Dimensions in the Prismatic Platform provide classification axes for OSINT findings, security ratings, and quality metrics, enabling multi-dimensional analysis through faceted search and aggregation."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Dimension", "analytics", "data model", "faceted", "glossary", "Prismatic Platform", "classification"]
image = "/images/sections/glossary.png"
image_alt = "Dimension - Prismatic Platform"
word_count = 830
see_also = ["capabilities", "architecture", "technologies"]
+++

## Definition

In data modeling and analytics, a dimension is an independent axis of measurement or classification that provides context for quantitative facts. Dimensions answer the "who, what, where, when, why" questions about data, enabling multi-dimensional analysis through slicing (selecting a single dimension value), dicing (selecting multiple dimension values), drilling down (moving to finer granularity), and rolling up (aggregating to coarser granularity). In star schema design, dimension tables surround a central fact table, providing the descriptive attributes that make raw measures meaningful.

Beyond traditional data warehousing, the concept of dimensionality applies to any system where data must be classified, filtered, or aggregated along multiple independent axes -- including OSINT intelligence analysis, security rating assessment, and quality metric tracking.

## Technical Deep Dive

| Dimension Type | Characteristics | Example in Prismatic |
|---------------|----------------|---------------------|
| **Categorical** | Discrete, finite values | Tool category (Czech, Global, Sanctions) |
| **Temporal** | Time-based hierarchy | Discovery date (year/month/day/hour) |
| **Geographic** | Location-based | IP geolocation (country/region/city) |
| **Severity** | Ordered scale | Risk level (Critical/High/Medium/Low) |
| **Hierarchical** | Parent-child relationships | Organization > Department > Team |
| **Degenerate** | Fact-embedded dimension | Transaction ID, finding hash |

## Usage in Prismatic Platform

The Prismatic Platform's OSINT and Perimeter modules use dimensional analysis for multi-faceted intelligence classification and security rating decomposition.

```elixir
defmodule Prismatic.Analytics.DimensionEngine do
  @moduledoc """
  Multi-dimensional analysis engine for OSINT findings,
  security ratings, and quality metrics. Supports slicing,
  dicing, and aggregation across arbitrary dimension combinations.
  """

  @type dimension :: :category | :severity | :source | :time | :geography | :asset_type
  @type measure :: :count | :avg_score | :max_severity | :sum_risk

  @type query :: %{
    dimensions: list(dimension()),
    measures: list(measure()),
    filters: map(),
    time_range: {DateTime.t(), DateTime.t()} | nil
  }

  @spec analyze(list(map()), query()) :: {:ok, list(map())}
  def analyze(findings, query) do
    results =
      findings
      |> apply_filters(query.filters)
      |> apply_time_range(query.time_range)
      |> group_by_dimensions(query.dimensions)
      |> compute_measures(query.measures)

    {:ok, results}
  end

  defp apply_filters(findings, filters) when map_size(filters) == 0, do: findings
  defp apply_filters(findings, filters) do
    Enum.filter(findings, fn finding ->
      Enum.all?(filters, fn {dim, value} ->
        Map.get(finding, dim) == value
      end)
    end)
  end

  defp apply_time_range(findings, nil), do: findings
  defp apply_time_range(findings, {from, to}) do
    Enum.filter(findings, fn f ->
      DateTime.compare(f.discovered_at, from) != :lt and
      DateTime.compare(f.discovered_at, to) != :gt
    end)
  end

  defp group_by_dimensions(findings, dimensions) do
    Enum.group_by(findings, fn finding ->
      Enum.map(dimensions, &Map.get(finding, &1))
    end)
  end

  defp compute_measures(grouped, measures) do
    Enum.map(grouped, fn {key, items} ->
      computed = Enum.map(measures, fn
        :count -> {:count, length(items)}
        :avg_score -> {:avg_score, avg(items, :score)}
        :max_severity -> {:max_severity, max_val(items, :severity)}
        :sum_risk -> {:sum_risk, sum(items, :risk_score)}
      end)
      %{dimensions: key, measures: Map.new(computed)}
    end)
  end

  defp avg(items, field) do
    values = Enum.map(items, &Map.get(&1, field, 0))
    Enum.sum(values) / max(length(values), 1)
  end

  defp max_val(items, field), do: items |> Enum.map(&Map.get(&1, field, 0)) |> Enum.max(fn -> 0 end)
  defp sum(items, field), do: items |> Enum.map(&Map.get(&1, field, 0)) |> Enum.sum()
end
```

## Best Practices

1. **Define dimensions based on analytical questions** -- dimensions should reflect how users need to slice and explore data.
2. **Use enumerated types for categorical dimensions** -- atoms or constrained strings prevent dimension value drift.
3. **Implement hierarchical dimensions for drill-down** -- geography and time dimensions benefit from parent-child hierarchies.
4. **Index dimension columns** -- faceted filtering requires efficient dimension value lookups.
5. **Pre-aggregate common dimension combinations** -- materialized views or ETS caches eliminate repeated computation.

## Related Terms

- **Faceted Search** -- Search refinement using dimensional filters
- [Distribution](@/glossary/distribution.md) -- Statistical distribution of values within a dimension
- [Data Quality](@/glossary/data-quality.md) -- Dimensional analysis of quality metrics
- [DuckDB](@/glossary/duckdb.md) -- Analytical database for multi-dimensional queries

## See Also

- [Capabilities](@/capabilities/_index.md) -- Analytics and intelligence capabilities
- [Architecture](@/architecture/_index.md) -- Data model architecture

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
