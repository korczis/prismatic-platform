+++
title = "Anomaly"
weight = 50
[extra]
description = "A data point, pattern, or behavior that deviates significantly from expected norms, indicating potential security threats, system errors, or intelligence-relevant findings"
category = "data-analytics"
related_terms = ["anomaly-detection", "alert", "behavioral-drift", "correlation", "confidence-score", "benchmark", "accuracy"]
tags = ["glossary", "anomaly", "outlier", "deviation", "security", "data-analysis", "osint", "beam"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "8 min"
difficulty = "beginner"
quality_score = 84
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Anomalies are significant deviations from expected patterns that serve as critical signals for security threat detection, quality monitoring, and OSINT intelligence in the Prismatic Platform"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["anomaly", "outlier", "deviation", "statistical anomaly", "behavioral anomaly", "security anomaly", "data point", "pattern deviation", "normal baseline"]
image = "/images/sections/glossary.png"
image_alt = "Anomaly - Prismatic Platform"
word_count = 870
see_also = ["capabilities", "architecture", "agents"]
+++

## Definition

An anomaly is a data point, event, or behavioral pattern that deviates significantly from established norms or expected values within a given context. Anomalies may indicate errors in data collection, genuine unusual events, security threats, or system malfunctions. The significance of an anomaly depends on its magnitude of deviation, the context in which it occurs, and the consequences of the underlying cause.

In the Prismatic Platform, anomalies are detected across multiple domains: security monitoring (unusual access patterns), quality assurance (unexpected metric changes), OSINT intelligence (atypical entity behaviors), and system performance (response time spikes).

## Technical Deep Dive

### Anomaly Classification

| Type | Description | Example | Detection Method |
|------|-------------|---------|-----------------|
| **Point anomaly** | Single data point deviates | Spike in API response time | Statistical threshold |
| **Contextual anomaly** | Normal value in wrong context | Login from unusual country | Context-aware rules |
| **Collective anomaly** | Group of points form abnormal pattern | Gradual quality score decline | Time-series analysis |

### Statistical vs. Domain-Specific Anomalies

Statistical anomalies are detected through mathematical deviation from a distribution (z-score > 3, IQR method). Domain-specific anomalies require expert knowledge to define what constitutes "normal" -- a 200ms response time might be normal for a complex query but anomalous for a health check.

### Anomaly Scoring

```
Anomaly Score = |observed - expected| / standard_deviation
```

| Score Range | Classification | Action |
|-------------|---------------|--------|
| 0 - 2 | Normal | No action |
| 2 - 3 | Suspicious | Log and monitor |
| 3 - 5 | Anomalous | Trigger alert |
| > 5 | Extreme | Immediate investigation |

## Architecture and Implementation

```elixir
defmodule PrismaticMonitoring.AnomalyScorer do
  @moduledoc """
  Scores data points against historical baselines to identify anomalies.
  Uses z-score method with configurable sensitivity thresholds.
  """

  @type score_result :: %{
          value: number(),
          z_score: float(),
          classification: :normal | :suspicious | :anomalous | :extreme,
          baseline_mean: float(),
          baseline_stddev: float()
        }

  @spec score(number(), [number()]) :: {:ok, score_result()}
  def score(value, historical_values) when length(historical_values) > 1 do
    mean = Enum.sum(historical_values) / length(historical_values)
    variance = Enum.reduce(historical_values, 0.0, fn v, acc ->
      acc + (v - mean) * (v - mean)
    end) / length(historical_values)
    stddev = :math.sqrt(variance)

    z_score = if stddev > 0, do: abs(value - mean) / stddev, else: 0.0

    result = %{
      value: value,
      z_score: Float.round(z_score, 4),
      classification: classify(z_score),
      baseline_mean: Float.round(mean, 4),
      baseline_stddev: Float.round(stddev, 4)
    }

    {:ok, result}
  end

  @spec classify(float()) :: atom()
  defp classify(z) when z > 5, do: :extreme
  defp classify(z) when z > 3, do: :anomalous
  defp classify(z) when z > 2, do: :suspicious
  defp classify(_z), do: :normal
end
```

## Usage in Prismatic Platform

- **Security Monitoring**: Detecting anomalous authentication patterns (brute force, credential stuffing)
- **Quality Floor Guardian**: Identifying anomalous quality score changes across umbrella apps
- **OSINT Intelligence**: Flagging anomalous entity behavior in DD pipeline data
- **Performance Monitoring**: Detecting response time anomalies against P95 baselines
- **Blue Team Defense**: Behavioral drift detection through anomaly analysis
- **Perimeter EASM**: Anomalous changes in attack surface (new ports, certificates, services)

## Code Examples

```elixir
defmodule PrismaticPerimeter.AnomalyMonitor do
  @moduledoc """
  Monitors attack surface changes and flags anomalies.
  """

  @spec check_asset_changes(String.t()) :: {:ok, [map()]}
  def check_asset_changes(domain) do
    current = PrismaticPerimeter.AssetStore.get_assets(domain)
    historical = PrismaticPerimeter.AssetStore.get_historical(domain, days: 30)

    anomalies =
      Enum.filter(current, fn asset ->
        not Enum.any?(historical, &(&1.fingerprint == asset.fingerprint))
      end)
      |> Enum.map(fn asset ->
        %{asset_id: asset.id, type: :new_asset, severity: :medium, detected_at: DateTime.utc_now()}
      end)

    {:ok, anomalies}
  end
end
```

## Best Practices

1. **Establish baselines first**: Anomaly detection requires a reliable model of normal behavior. Collect sufficient historical data before activating detection.

2. **Tune sensitivity per domain**: Security anomalies require high sensitivity (low threshold). Performance anomalies can tolerate higher thresholds.

3. **Combine detection methods**: Use both statistical and rule-based detection for comprehensive coverage.

4. **Context matters**: A value that is anomalous in one context may be normal in another. Include contextual information in anomaly assessments.

5. **Track false positive rates**: Regularly review anomaly classifications to calibrate detection accuracy.

## Related Terms

- [Anomaly Detection](@/glossary/anomaly-detection.md) -- automated systems for identifying anomalies
- [Alert](@/glossary/alert.md) -- notifications triggered by anomaly detection
- [Behavioral Drift](@/glossary/behavioral-drift.md) -- gradual changes producing collective anomalies
- [Benchmark](@/glossary/benchmark.md) -- reference baselines for anomaly comparison
- **Correlation** -- relating anomalies across data sources

## See Also

- [OSINT Toolbox](/osint/) -- anomaly detection in intelligence gathering
- [Perimeter EASM](/perimeter/) -- attack surface anomaly monitoring

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
