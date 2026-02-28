# Algorithm Domain Documentation

**Status**: Complete
**Last Updated**: 2026-01-27
**Coverage**: 10 Domains

---

## Overview

This directory contains comprehensive documentation for each algorithm domain in `prismatic_algorithms`. Each guide provides:

- Mathematical foundations with key formulas
- Algorithm implementations with code examples
- Usage patterns for common scenarios
- Performance characteristics and benchmarks
- Integration patterns with other domains
- Common pitfalls and best practices

---

## Domain Index

| Domain | Module | Description | Key Algorithms |
|--------|--------|-------------|----------------|
| [Calibration](./calibration.md) | `PrismaticAlgorithms.Calibration` | Probability calibration | Platt scaling, Isotonic regression, ECE |
| [Uncertainty](./uncertainty.md) | `PrismaticAlgorithms.Uncertainty` | Uncertainty quantification | Bootstrap, Epistemic/Aleatoric decomposition |
| [Sensitivity](./sensitivity.md) | `PrismaticAlgorithms.Sensitivity` | Local sensitivity analysis | Finite differences |
| [Counterfactual](./counterfactual.md) | `PrismaticAlgorithms.Counterfactual` | Minimal change explanations | Constrained optimization, Diverse CFs |
| [Integrity](./integrity.md) | `PrismaticAlgorithms.Integrity` | Decision stability | Threshold stability, Margin analysis |
| [Aggregation](./aggregation.md) | `PrismaticAlgorithms.Aggregation` | Multi-criteria decisions | Pareto, Veto, OWA, TOPSIS |
| [Drift](./drift.md) | `PrismaticAlgorithms.Drift` | Distribution monitoring | PSI, KL divergence, Time decay |
| [Attribution](./attribution.md) | `PrismaticAlgorithms.Attribution` | Feature importance | LOO, Integrated gradients, SHAP |
| [Preprocessing](./preprocessing.md) | `PrismaticAlgorithms.Preprocessing` | Data preparation | Z-score, Robust scaling, Embeddings |
| [Reduction](./reduction.md) | `PrismaticAlgorithms.Reduction` | Dimensionality reduction | SVD, PCA |

---

## Quick Reference

### Typical ML Pipeline Integration

```
Raw Data
    |
    v
[Preprocessing]  --> normalize, embed
    |
    v
[Reduction]      --> PCA for dimensionality
    |
    v
Model Training   --> (external)
    |
    v
[Calibration]    --> platt_scaling, isotonic
    |
    v
[Uncertainty]    --> bootstrap_variance, decomposition
    |
    v
[Integrity]      --> threshold_stability
    |
    v
[Attribution]    --> explain predictions
    |
    v
Production
    |
    v
[Drift]          --> monitor PSI, KL divergence
```

### Domain Relationships

```
                    +---------------+
                    | Preprocessing |
                    +-------+-------+
                            |
                            v
                    +-------+-------+
                    |   Reduction   |
                    +-------+-------+
                            |
         +------------------+------------------+
         |                                     |
         v                                     v
+--------+--------+                   +--------+--------+
|   Calibration   |                   |   Attribution   |
+--------+--------+                   +--------+--------+
         |                                     |
         v                                     v
+--------+--------+                   +--------+--------+
|   Uncertainty   |<----------------->| Counterfactual  |
+--------+--------+                   +--------+--------+
         |                                     |
         +------------------+------------------+
                            |
                            v
                    +-------+-------+
                    |   Integrity   |
                    +-------+-------+
                            |
                            v
                    +-------+-------+
                    |  Aggregation  |
                    +-------+-------+
                            |
                            v
                    +-------+-------+
                    |     Drift     |
                    +---------------+
```

---

## Common Integration Patterns

### Explainable AI Pipeline

```elixir
defmodule MyApp.ExplainableAI do
  alias PrismaticAlgorithms.{Calibration, Uncertainty, Attribution, Integrity}

  def explain_prediction(model_fn, input, reference_data, labels) do
    # 1. Get raw prediction
    raw_score = model_fn.(input)

    # 2. Calibrate
    {:ok, calibration} = Calibration.platt_scaling(reference_scores, labels)
    calibrated_prob = apply_platt(raw_score, calibration)

    # 3. Quantify uncertainty
    {:ok, uncertainty} = Uncertainty.bootstrap_variance(calibrated_prob)

    # 4. Check stability
    {:ok, stability} = Integrity.analyze_stability(calibrated_prob, 0.5)

    # 5. Compute attribution
    {:ok, attribution} = Attribution.integrated_gradients(model_fn, input, nil)

    %{
      prediction: calibrated_prob,
      uncertainty: uncertainty.variance,
      stability: stability.stability,
      attributions: attribution.attributions,
      confidence: stability.stability * (1 - uncertainty.variance)
    }
  end
end
```

### Production Monitoring Pipeline

```elixir
defmodule MyApp.ProductionMonitor do
  alias PrismaticAlgorithms.{Drift, Calibration, Integrity}

  def monitor_batch(model_fn, reference, current_batch, threshold) do
    # 1. Check distribution drift
    {:ok, drift} = Drift.detect_drift(reference.distribution, current_distribution)

    # 2. Check calibration quality
    {:ok, ece} = Calibration.expected_calibration_error(labels, predictions, 10)

    # 3. Analyze decision stability
    {:ok, stability} = Integrity.batch_stability_analysis(predictions, threshold)

    alerts = []
    alerts = if drift.detected, do: [:distribution_drift | alerts], else: alerts
    alerts = if ece.ece > 0.1, do: [:calibration_degraded | alerts], else: alerts
    alerts = if stability.unstable_fraction > 0.1, do: [:high_instability | alerts], else: alerts

    %{
      drift: drift,
      calibration_quality: ece,
      stability: stability,
      alerts: alerts,
      action_required: length(alerts) > 0
    }
  end
end
```

---

## Best Practices Summary

### Do:
- **Calibrate** before uncertainty quantification
- **Normalize** before dimensionality reduction
- **Fit on training data** only, transform test data
- **Save preprocessing parameters** for inference
- **Use multiple attribution methods** and compare
- **Monitor drift** continuously in production
- **Check stability** before automating decisions

### Don't:
- Fit statistics on test data (data leakage)
- Ignore calibration for probability outputs
- Use arbitrary thresholds without stability analysis
- Assume single attribution method is correct
- Deploy without drift monitoring
- Trust uncertainty without calibration

---

## Performance Guidelines

| Domain | Typical Latency | Suitable for Real-time |
|--------|-----------------|------------------------|
| Preprocessing | < 10ms | Yes |
| Reduction (transform) | < 5ms | Yes |
| Calibration (apply) | < 1ms | Yes |
| Integrity | < 1ms | Yes |
| Drift (PSI) | < 5ms | Yes |
| Attribution (LOO) | ~50ms | Batch |
| Attribution (IG) | ~1s | Batch |
| Uncertainty | ~50ms | Batch |
| Counterfactual | ~100ms | Batch |
| Aggregation | < 20ms | Yes |

---

## Related Documentation

- [CLAUDE.md](../../CLAUDE.md) - Development guidelines
- [README.md](../../README.md) - User-facing documentation
- [ARCHITECTURE.md](../../ARCHITECTURE.md) - System design
- [docs/theory/](../theory/) - Mathematical foundations (if available)
- [docs/examples/](../examples/) - Complete examples (if available)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
