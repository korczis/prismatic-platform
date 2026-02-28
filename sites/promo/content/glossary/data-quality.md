+++
title = "Data Quality"
weight = 50

[extra]
description = "Measure of data fitness for its intended purpose across dimensions of accuracy, completeness, consistency, timeliness, validity, and uniqueness, enforced through automated validation pipelines."
category = "data"
related_terms = ["data-pipeline", "data-migration", "etl", "data-provenance", "quality-gate", "validation", "ecto"]
tags = ["glossary", "data-quality", "validation", "accuracy", "completeness", "data-pipeline"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "6 min"
difficulty = "intermediate"
quality_score = 85
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Data quality in the Prismatic Platform is enforced through multi-dimensional validation pipelines that check accuracy, completeness, consistency, and timeliness at every stage of the DD and OSINT collection pipelines."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Data Quality", "validation", "accuracy", "completeness", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Data Quality - Prismatic Platform"
word_count = 900
see_also = ["capabilities", "architecture", "apps"]
+++

## Definition

Data quality refers to the degree to which data meets the requirements of its intended use, measured across multiple dimensions including accuracy (correctness relative to real-world truth), completeness (absence of missing values), consistency (absence of contradictions across datasets), timeliness (currency and availability when needed), validity (conformance to defined formats and constraints), and uniqueness (absence of duplicates). High data quality is not an absolute property but is contextual -- data that is sufficient quality for one purpose may be inadequate for another.

In intelligence and OSINT contexts, data quality directly impacts analytical confidence. Low-quality input data propagates errors through analysis pipelines, producing unreliable conclusions that can lead to incorrect decisions.

## Technical Deep Dive

Data quality is typically assessed across six standardized dimensions.

| Dimension | Definition | Metric Example | Prismatic Enforcement |
|-----------|-----------|----------------|----------------------|
| **Accuracy** | Correctness relative to truth | Error rate < 1% | Cross-source validation |
| **Completeness** | Required fields present | Null rate < 5% | Schema validation |
| **Consistency** | No contradictions | Conflict rate = 0% | Content hash dedup |
| **Timeliness** | Data is current | Staleness < 24h | Time decay scoring |
| **Validity** | Conforms to format rules | Format error rate = 0% | Ecto changesets |
| **Uniqueness** | No unintended duplicates | Duplicate rate < 0.1% | Unique constraints |

## Usage in Prismatic Platform

The DD pipeline enforces data quality at both the Client (fetch) and Loader (persist) phases, with content hashing for deduplication and changeset validation for structural integrity.

```elixir
defmodule PrismaticDd.DataQuality do
  @moduledoc """
  Data quality validation module for the DD pipeline.
  Validates entities against quality dimensions before
  persistence, tracking quality metrics per source.
  """

  @type quality_report :: %{
    accuracy: float(),
    completeness: float(),
    consistency: float(),
    timeliness: float(),
    validity: float(),
    uniqueness: float(),
    overall: float(),
    violations: list(map())
  }

  @required_fields [:name, :entity_type, :external_id, :source_slug]

  @spec validate_entity(map()) :: {:ok, quality_report()} | {:error, quality_report()}
  def validate_entity(entity) do
    report = %{
      accuracy: check_accuracy(entity),
      completeness: check_completeness(entity),
      consistency: check_consistency(entity),
      timeliness: check_timeliness(entity),
      validity: check_validity(entity),
      uniqueness: 1.0,
      violations: [],
      overall: 0.0
    }

    report = %{report | overall: calculate_overall(report)}

    if report.overall >= 0.8 do
      {:ok, report}
    else
      {:error, %{report | violations: collect_violations(report)}}
    end
  end

  defp check_completeness(entity) do
    present = Enum.count(@required_fields, &Map.has_key?(entity, &1))
    present / length(@required_fields)
  end

  defp check_timeliness(%{fetched_at: fetched_at}) do
    age_hours = DateTime.diff(DateTime.utc_now(), fetched_at, :hour)
    max(1.0 - age_hours / 168.0, 0.0)
  end

  defp check_timeliness(_), do: 0.5

  defp check_accuracy(%{attributes: attrs}) when map_size(attrs) > 0, do: 1.0
  defp check_accuracy(_), do: 0.5

  defp check_consistency(%{content_hash: hash}) when is_binary(hash), do: 1.0
  defp check_consistency(_), do: 0.5

  defp check_validity(%{entity_type: type}) when type in ~w(person company organization), do: 1.0
  defp check_validity(_), do: 0.7

  defp calculate_overall(report) do
    weights = %{accuracy: 0.25, completeness: 0.25, consistency: 0.2, timeliness: 0.15, validity: 0.15}
    Enum.reduce(weights, 0.0, fn {dim, weight}, acc -> acc + Map.get(report, dim) * weight end)
  end

  defp collect_violations(report) do
    Enum.flat_map([:accuracy, :completeness, :consistency, :timeliness, :validity], fn dim ->
      if Map.get(report, dim) < 0.8 do
        [%{dimension: dim, score: Map.get(report, dim), threshold: 0.8}]
      else
        []
      end
    end)
  end
end
```

## Best Practices

1. **Validate at ingestion, not consumption** -- catching quality issues early prevents error propagation through analysis pipelines.
2. **Define quality thresholds per data source** -- different sources have different reliability profiles; adjust expectations accordingly.
3. **Track quality metrics over time** -- quality degradation often indicates source changes or collection failures.
4. **Implement automated quality gates** -- block low-quality data from entering production datasets.
5. **Use content hashing for deduplication** -- deterministic hash comparison is more reliable than fuzzy matching for exact duplicate detection.
6. **Report quality metrics alongside data** -- consumers need quality context to assess analytical confidence.

## Related Terms

- [Data Pipeline](@/glossary/data-pipeline.md) -- Automated processing workflows where quality validation is embedded
- [Data Migration](@/glossary/data-migration.md) -- Transfer processes requiring quality preservation validation
- [ETL](@/glossary/etl.md) -- Extract-Transform-Load pattern with quality checks at each stage
- [Data Provenance](@/glossary/data-provenance.md) -- Traceability enabling quality root cause analysis
- [Ecto](@/glossary/ecto.md) -- Database wrapper providing changeset validation for data quality

## See Also

- [Capabilities](@/capabilities/_index.md) -- Platform data quality capabilities
- [Architecture](@/architecture/_index.md) -- Data pipeline architecture with quality gates

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
