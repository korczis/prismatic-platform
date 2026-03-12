+++
title = "Ensemble"
weight = 50

[extra]
description = "Machine learning technique combining multiple models or classifiers to produce predictions more accurate than any individual model, applicable to threat scoring, classification, and anomaly detection."
category = "data"
related_terms = ["f1-score", "few-shot", "inference", "ai-agent", "distribution", "data-quality"]
tags = ["glossary", "ensemble", "machine-learning", "classification", "voting", "boosting", "bagging"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "advanced"
quality_score = 83
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Ensemble methods in the Prismatic Platform combine multiple OSINT source assessments and model predictions to produce higher-confidence threat scores and security ratings than any single source."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Ensemble", "machine learning", "classification", "voting", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Ensemble - Prismatic Platform"
word_count = 830
see_also = ["capabilities", "architecture", "technologies"]
+++

## Definition

An ensemble is a machine learning technique that combines predictions from multiple models (called base learners or weak learners) to produce a final prediction that is typically more accurate, robust, and reliable than any individual model. Ensemble methods exploit the principle that diverse models make different errors, and by combining their predictions (through voting, averaging, or stacking), the aggregate error is reduced. The three primary ensemble strategies are bagging (training models on random data subsets), boosting (sequentially training models to correct predecessors' errors), and stacking (using a meta-learner to combine base model outputs).

Beyond traditional ML, the ensemble concept applies broadly to any system that combines multiple independent assessments to improve decision quality -- including multi-source intelligence fusion and consensus-based scoring.

## Technical Deep Dive

| Strategy | Diversity Method | Combination | Variance/Bias | Example |
|----------|-----------------|-------------|---------------|---------|
| **Bagging** | Random data subsets | Majority vote / Average | Reduces variance | Random Forest |
| **Boosting** | Sequential error correction | Weighted vote | Reduces bias | XGBoost, AdaBoost |
| **Stacking** | Different model types | Meta-learner | Both | Neural net over RF + SVM |
| **Voting** | Independent models | Majority / Weighted | Reduces variance | Multi-source OSINT |

## Usage in Prismatic Platform

The Prismatic Platform applies ensemble principles in its security rating engine, combining assessments from multiple OSINT sources to produce higher-confidence composite scores.

```elixir
defmodule PrismaticPerimeter.EnsembleScorer do
  @moduledoc """
  Ensemble scoring engine that combines assessments from multiple
  OSINT sources and analysis modules to produce composite security
  ratings with confidence intervals.
  """

  @type assessment :: %{
    source: atom(),
    score: float(),
    confidence: float(),
    timestamp: DateTime.t()
  }

  @type ensemble_result :: %{
    composite_score: float(),
    confidence: float(),
    method: :weighted_average | :majority_vote | :stacking,
    assessments: list(assessment()),
    agreement_ratio: float()
  }

  @spec combine(list(assessment()), atom()) :: {:ok, ensemble_result()}
  def combine(assessments, method \\ :weighted_average) do
    result = case method do
      :weighted_average -> weighted_average(assessments)
      :majority_vote -> majority_vote(assessments)
      :stacking -> stacking(assessments)
    end

    agreement = calculate_agreement(assessments)

    {:ok, %{
      composite_score: result.score,
      confidence: result.confidence * agreement,
      method: method,
      assessments: assessments,
      agreement_ratio: agreement
    }}
  end

  defp weighted_average(assessments) do
    total_weight = Enum.reduce(assessments, 0.0, &(&1.confidence + &2))

    score = Enum.reduce(assessments, 0.0, fn a, acc ->
      acc + a.score * (a.confidence / max(total_weight, 0.001))
    end)

    %{score: score, confidence: total_weight / max(length(assessments), 1)}
  end

  defp majority_vote(assessments) do
    buckets = Enum.group_by(assessments, fn a ->
      cond do
        a.score >= 0.8 -> :high
        a.score >= 0.5 -> :medium
        true -> :low
      end
    end)

    {majority_label, majority_group} = Enum.max_by(buckets, fn {_k, v} -> length(v) end)
    avg_score = Enum.reduce(majority_group, 0.0, &(&1.score + &2)) / length(majority_group)
    confidence = length(majority_group) / length(assessments)

    %{score: avg_score, confidence: confidence}
  end

  defp stacking(assessments), do: weighted_average(assessments)

  defp calculate_agreement(assessments) do
    scores = Enum.map(assessments, & &1.score)
    mean = Enum.sum(scores) / max(length(scores), 1)
    variance = Enum.reduce(scores, 0.0, fn s, acc -> acc + (s - mean) * (s - mean) end) / max(length(scores), 1)
    max(1.0 - :math.sqrt(variance), 0.0)
  end
end
```

## Best Practices

1. **Ensure diversity among base learners** -- ensembles work best when individual models make uncorrelated errors.
2. **Weight by confidence** -- not all sources provide equal quality; weight contributions by historical accuracy.
3. **Track agreement ratio** -- high disagreement among ensemble members signals uncertainty requiring human review.
4. **Apply time decay to assessments** -- older assessments should carry less weight in the ensemble.
5. **Validate ensemble improvement** -- measure ensemble performance against individual model baselines to confirm improvement.

## Related Terms

- **F1 Score** -- Classification metric for evaluating ensemble performance
- [Distribution](@/glossary/distribution.md) -- Statistical properties of ensemble predictions
- **Few-Shot** -- Learning technique that can serve as a base learner in ensembles
- [Data Quality](@/glossary/data-quality.md) -- Input quality affecting ensemble accuracy

## See Also

- [Capabilities](@/capabilities/_index.md) -- Intelligence fusion capabilities
- [Architecture](@/architecture/_index.md) -- Scoring engine architecture

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
