+++
title = "Recall"
weight = 50

[extra]
description = "A classification metric measuring the proportion of actual positive instances correctly identified by a model, critical for evaluating search completeness and threat detection sensitivity."
category = "data"
related_terms = ["r-squared", "statistics", "statistical-detection", "threshold", "signal"]
tags = ["recall", "metrics", "classification", "search", "sensitivity", "machine-learning", "detection"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "intermediate"
quality_score = 84
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Recall measures detection completeness -- in OSINT and security contexts, high recall ensures threats are not missed, even at the cost of some false positives."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Recall", "sensitivity", "classification", "detection", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Recall - Prismatic Platform"
word_count = 860
see_also = ["capabilities", "architecture"]
+++

## Definition

**Recall** (also called sensitivity or true positive rate) is the fraction of relevant instances that are successfully retrieved. Mathematically, recall = TP / (TP + FN), where TP is the number of true positives and FN is the number of false negatives. A recall of 1.0 means every positive instance was found; a recall of 0.0 means none were found.

In security and intelligence contexts, recall is often prioritized over precision. Missing a genuine threat (false negative) is typically more costly than investigating a false alarm (false positive). For the Prismatic Platform's OSINT tools and Perimeter security rating system, high recall in threat detection means fewer missed vulnerabilities and sanctions matches.

## Technical Deep Dive

Recall exists in tension with precision (the fraction of retrieved instances that are relevant). Increasing recall typically decreases precision and vice versa -- this tradeoff is captured by the F1 score (harmonic mean of precision and recall) and the precision-recall curve.

The choice of classification threshold directly affects recall. Lowering the threshold (accepting weaker signals as positive) increases recall but may flood analysts with false positives. The optimal threshold depends on the cost asymmetry between false negatives and false positives in the specific domain.

For search systems like Meilisearch, recall measures completeness: of all documents that should match a query, how many were actually returned? Typo tolerance, stemming, and synonym expansion all improve search recall at the potential cost of returning less relevant results.

In multi-class settings, recall is computed per class and can be micro-averaged (global TP/FN counts) or macro-averaged (mean of per-class recalls). Macro-averaging gives equal weight to rare classes, which matters for imbalanced datasets common in security detection.

## Usage in Prismatic Platform

The sanctions screening system prioritizes recall -- missing a sanctioned entity in due diligence has severe regulatory consequences. The SDN list matcher uses fuzzy matching with a low threshold to maximize recall, then ranks results by confidence for human review.

The Perimeter EASM system optimizes for recall in asset discovery: finding all exposed assets is more important than perfect classification of each asset's risk level. The statistical detection system reports recall alongside precision for each anomaly detector.

## Code Examples

```elixir
defmodule PrismaticStats.Recall do
  @moduledoc """
  Calculates recall and related classification metrics.
  Used in OSINT detection and sanctions screening evaluation.
  """

  @type confusion :: %{
    true_positives: non_neg_integer(),
    false_positives: non_neg_integer(),
    true_negatives: non_neg_integer(),
    false_negatives: non_neg_integer()
  }

  @spec calculate(confusion()) :: float()
  def calculate(%{true_positives: tp, false_negatives: fn_count}) do
    denominator = tp + fn_count
    if denominator == 0, do: 0.0, else: tp / denominator
  end

  @spec f1_score(confusion()) :: float()
  def f1_score(%{true_positives: tp, false_positives: fp, false_negatives: fn_count} = _cm) do
    precision = if tp + fp == 0, do: 0.0, else: tp / (tp + fp)
    recall = if tp + fn_count == 0, do: 0.0, else: tp / (tp + fn_count)

    if precision + recall == 0, do: 0.0, else: 2 * precision * recall / (precision + recall)
  end

  @spec evaluate_at_threshold(list({float(), boolean()}), float()) :: confusion()
  def evaluate_at_threshold(scored_items, threshold) do
    Enum.reduce(scored_items, %{true_positives: 0, false_positives: 0, true_negatives: 0, false_negatives: 0}, fn
      {score, true}, acc when score >= threshold -> %{acc | true_positives: acc.true_positives + 1}
      {score, false}, acc when score >= threshold -> %{acc | false_positives: acc.false_positives + 1}
      {score, true}, acc when score < threshold -> %{acc | false_negatives: acc.false_negatives + 1}
      {score, false}, acc when score < threshold -> %{acc | true_negatives: acc.true_negatives + 1}
    end)
  end
end
```

## Best Practices

1. **Prioritize recall for security-critical detection** -- missing threats is worse than investigating false alarms.
2. **Report recall alongside precision** -- recall alone is meaningless (classifying everything as positive gives perfect recall).
3. **Use threshold tuning** -- adjust classification thresholds based on the specific cost asymmetry of false negatives vs. false positives.
4. **Measure per-class recall** -- aggregate recall can mask poor detection of rare but important classes.
5. **Track recall over time** -- model drift causes recall degradation that must be detected through continuous evaluation.

## Related Terms

- **Statistical Detection** -- anomaly detection systems where recall is critical
- **Threshold** -- the decision boundary that controls recall-precision tradeoff
- **Signal** -- the raw intelligence data recall measures detection completeness for
- [R-squared](@/glossary/r-squared.md) -- model quality metric complementary to recall

## See Also

- [OSINT Tools](/osint/) -- intelligence tools where recall drives detection quality
- [Perimeter Security](/capabilities/) -- asset discovery optimized for recall

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
