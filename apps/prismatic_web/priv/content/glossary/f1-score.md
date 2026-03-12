+++
title = "F1 Score"
description = "The harmonic mean of precision and recall in machine learning classification, providing a single metric that balances false positive and false negative rates for model evaluation."
weight = 50

[extra]
category = "ai-ml"
tags = ["f1-score", "machine-learning", "precision", "recall", "classification", "evaluation", "metrics", "confusion-matrix", "binary-classification", "harmonic-mean"]
date_created = "2026-02-23"
date_updated = "2026-02-23"
difficulty = "intermediate"
audience = ["data-scientists", "ml-engineers", "developers", "analysts"]
related_terms = ["precision", "recall", "accuracy", "confusion-matrix", "roc-auc", "classification", "machine-learning"]
key_concepts = ["harmonic-mean", "precision-recall-tradeoff", "class-imbalance", "micro-macro-averaging", "threshold-tuning"]
platforms = ["prismatic-platform", "python", "beam"]
prerequisites = ["classification-basics", "evaluation-metrics", "probability"]
use_cases = ["model-evaluation", "threat-detection", "spam-filtering", "entity-resolution", "anomaly-detection"]
complexity = "medium"
stability = "mature"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
word_count = 1050
date_modified = "2026-02-23"
keywords = ["F1 Score", "precision", "recall", "machine learning", "glossary", "Prismatic Platform"]
quality_score = 80
see_also = ["capabilities", "architecture"]
image = "/images/sections/glossary.png"
image_alt = "F1 Score - Prismatic Platform"
+++

## Definition and Overview

The F1 score is a machine learning evaluation metric that computes the harmonic mean of precision and recall, producing a single number between 0 and 1 that reflects a model's balance between identifying true positives without generating excessive false positives or missing true positives. The formula is F1 = 2 * (precision * recall) / (precision + recall), where precision is the ratio of true positives to all predicted positives (TP / (TP + FP)) and recall is the ratio of true positives to all actual positives (TP / (TP + FN)).

The choice of harmonic mean rather than arithmetic mean is deliberate and significant. The harmonic mean penalizes extreme imbalances between precision and recall. A model that achieves 100% precision but only 1% recall (finding very few positives but being right about those it finds) would have an arithmetic mean of 50.5% but an F1 score of only 1.98%. This punishment for imbalanced performance makes the F1 score particularly valuable for evaluating models where both false positives and false negatives have meaningful costs.

The F1 score is most useful for binary classification tasks with imbalanced class distributions, where accuracy alone is misleading. In a dataset with 99% negative samples and 1% positive samples, a model that predicts "negative" for every input achieves 99% accuracy but 0% recall and 0% F1 score. This makes the F1 score essential for tasks like threat detection, fraud identification, entity resolution, and anomaly detection where the positive class (threats, fraud, matches, anomalies) is rare but critically important to identify.

## Technical Deep Dive

### Component Metrics

| Metric | Formula | Interpretation | Failure Mode |
|--------|---------|---------------|-------------|
| **Precision** | TP / (TP + FP) | "Of predicted positives, how many are correct?" | High FP = low precision |
| **Recall** | TP / (TP + FN) | "Of actual positives, how many did we find?" | High FN = low recall |
| **F1 Score** | 2 * P * R / (P + R) | "Balanced measure of P and R" | Low if either P or R is low |
| **F-beta** | (1+B^2) * P * R / (B^2*P + R) | "Weighted P-R balance (B>1 favors recall)" | Application-dependent |

### Confusion Matrix Foundation

```
                    Predicted
                 Positive  Negative
Actual Positive    TP        FN
Actual Negative    FP        TN

Precision = TP / (TP + FP)
Recall    = TP / (TP + FN)
F1        = 2TP / (2TP + FP + FN)
```

### Multi-Class F1 Variants

| Variant | Computation | Best For |
|---------|------------|----------|
| **Micro F1** | Global TP, FP, FN aggregation | Imbalanced multi-class, overall performance |
| **Macro F1** | Average of per-class F1 scores | Equal importance to all classes |
| **Weighted F1** | Per-class F1 weighted by support | Accounting for class size differences |
| **Sample F1** | Per-sample F1 in multilabel | Multi-label classification |

### F1 Score Interpretation Guide

| F1 Range | Quality | Interpretation |
|----------|---------|---------------|
| 0.95-1.00 | Excellent | Near-perfect balance of precision and recall |
| 0.85-0.95 | Very Good | Strong performance, minor improvements possible |
| 0.70-0.85 | Good | Acceptable for most applications |
| 0.50-0.70 | Moderate | Significant room for improvement |
| 0.30-0.50 | Poor | Model provides limited value |
| 0.00-0.30 | Very Poor | Model likely worse than random for imbalanced data |

## Architecture and Implementation

F1 score computation in production systems requires careful handling of edge cases: division by zero when both precision and recall are zero (no true positives), streaming computation for large-scale evaluations, and threshold selection for probabilistic classifiers. The computation itself is straightforward, but the surrounding architecture for model evaluation includes data splitting, cross-validation, confidence interval estimation, and statistical significance testing.

For probabilistic classifiers that output confidence scores rather than binary predictions, the F1 score depends on the classification threshold. A precision-recall curve plots F1 scores across all possible thresholds, enabling selection of the threshold that optimizes for the specific application's precision-recall trade-off. Applications where false negatives are costly (medical diagnosis, threat detection) favor lower thresholds (higher recall, lower precision), while applications where false positives are costly (spam filtering, automated blocking) favor higher thresholds.

The F-beta score generalizes the F1 score by introducing a parameter beta that controls the relative importance of precision versus recall. F2 weights recall twice as much as precision (beta=2), useful for threat detection where missing a real threat is more costly than investigating a false alarm. F0.5 weights precision twice as much as recall (beta=0.5), useful for content recommendation where irrelevant suggestions are more annoying than missed recommendations.

## Usage in Prismatic Platform

The Prismatic Platform uses F1 scores for evaluating entity resolution in the DD pipeline, threat detection accuracy in the OSINT toolbox, and classification performance in the AI agent system.

```elixir
defmodule Prismatic.ML.Metrics do
  @moduledoc """
  Machine learning evaluation metrics for classification
  models used in entity resolution, threat detection,
  and intelligence analysis.
  """

  @type confusion :: %{tp: non_neg_integer(), fp: non_neg_integer(),
                       fn: non_neg_integer(), tn: non_neg_integer()}

  @spec f1_score(confusion()) :: float()
  def f1_score(%{tp: tp, fp: fp, fn: fn_count}) do
    precision = safe_divide(tp, tp + fp)
    recall = safe_divide(tp, tp + fn_count)
    safe_divide(2.0 * precision * recall, precision + recall)
  end

  @spec f_beta_score(confusion(), float()) :: float()
  def f_beta_score(%{tp: tp, fp: fp, fn: fn_count}, beta) do
    precision = safe_divide(tp, tp + fp)
    recall = safe_divide(tp, tp + fn_count)
    beta_sq = beta * beta

    safe_divide(
      (1.0 + beta_sq) * precision * recall,
      beta_sq * precision + recall
    )
  end

  @spec from_predictions(list({term(), term()})) :: confusion()
  def from_predictions(actual_predicted_pairs) do
    Enum.reduce(actual_predicted_pairs, %{tp: 0, fp: 0, fn: 0, tn: 0},
      fn
        {true, true}, acc -> %{acc | tp: acc.tp + 1}
        {false, true}, acc -> %{acc | fp: acc.fp + 1}
        {true, false}, acc -> %{acc | fn: acc.fn + 1}
        {false, false}, acc -> %{acc | tn: acc.tn + 1}
      end
    )
  end

  @spec evaluate_threshold(list({boolean(), float()}), float()) :: %{f1: float(), precision: float(), recall: float()}
  def evaluate_threshold(actual_score_pairs, threshold) do
    predictions =
      Enum.map(actual_score_pairs, fn {actual, score} ->
        {actual, score >= threshold}
      end)

    confusion = from_predictions(predictions)

    %{
      f1: f1_score(confusion),
      precision: safe_divide(confusion.tp, confusion.tp + confusion.fp),
      recall: safe_divide(confusion.tp, confusion.tp + confusion.fn)
    }
  end

  defp safe_divide(_num, 0), do: 0.0
  defp safe_divide(_num, 0.0), do: 0.0
  defp safe_divide(num, denom), do: num / denom
end
```

## Cross-References

- [Accuracy](@/glossary/accuracy.md) -- Simpler but often misleading classification metric
- [Machine Learning](@/glossary/machine-learning.md) -- Broader ML context
- **Classification** -- Task type F1 evaluates
- **Few-Shot** -- Prompting technique for classification tasks
- **Livebooks**: `data_analysis/` notebooks include ML evaluation with F1 scoring
- **Academy**: Topics on AI/ML evaluation reference F1 score methodology

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
