# Viral Potential Score Calibration Strategy

**Version**: 1.0.0
**Date**: 2026-01-18
**Status**: Strategy Document
**Platform**: Sparkline Staging (api.viral.expert)

---

## Executive Summary

This document outlines the calibration strategy for addressing center-clustered viral_potential scores in the Sparkline content analysis engine. Current observations show most content scoring between 0.40-0.55, limiting the discriminative power of the metric.

---

## 1. Diagnosis: Center Clustering Problem

### Current State
- **Observed Range**: 0.40-0.55 (most content)
- **Theoretical Range**: 0.0-1.0
- **Problem**: Insufficient variance to distinguish content quality
- **Impact**: Low-performing and high-performing content receive similar scores

### Root Causes
1. **Linear Aggregation**: Weighted average of subscores naturally regresses to mean
2. **Conservative Trait Scoring**: Trait detectors favor middle values (0.4-0.6)
3. **Missing Extreme Examples**: Training data lacks clear viral/non-viral poles
4. **Symmetrical Weights**: Equal treatment of all subscores regardless of variance

### Evidence
```json
{
  "viral_potential": 0.47,
  "subscores": {
    "content_shareability": 0.457,
    "emotional_contagion": 0.435,
    "engagement_triggers": 0.463,
    "social_amplification": 0.536
  },
  "weights_applied": {
    "content_shareability": 0.25,
    "emotional_contagion": 0.35,
    "engagement_triggers": 0.15,
    "social_amplification": 0.25
  }
}
```

---

## 2. Calibration Strategies

### Strategy A: Power Law Stretching
**Mechanism**: Nonlinear transformation to expand variance

```elixir
def power_law_stretch(score, exponent \\ 1.5) do
  :math.pow(score, exponent)
end
```

**Effects**:
- Scores above 0.5 → Higher (expansion)
- Scores below 0.5 → Lower (compression)
- Preserves 0.0 and 1.0 anchors

**Example**:
- 0.47 → 0.32 (compressed downward)
- 0.65 → 0.53 (less compression)
- 0.85 → 0.77 (expansion)

**Trade-offs**:
- ✅ Simple to implement
- ✅ Reversible transformation
- ❌ Arbitrary exponent selection
- ❌ May over-penalize borderline content

---

### Strategy B: Percentile Normalization
**Mechanism**: Distribution-based calibration using historical data

```elixir
def percentile_normalize(score, historical_scores) do
  percentile = Enum.count(historical_scores, fn s -> s <= score end) / length(historical_scores)
  percentile
end
```

**Effects**:
- Maps scores to their position in distribution
- Forces uniform distribution across 0.0-1.0
- Adapts to actual content patterns

**Requirements**:
- Minimum 1,000 historical scores
- Representative sample of content types
- Periodic recalibration (weekly/monthly)

**Trade-offs**:
- ✅ Data-driven approach
- ✅ Adapts to content evolution
- ❌ Requires historical data
- ❌ Scores become relative, not absolute

---

### Strategy C: Archetype Separation
**Mechanism**: Force minimum separation between content archetypes

```elixir
def archetype_calibrate(score, archetype) do
  base_adjustment = case archetype do
    :viral_confirmed -> 0.25    # Boost known viral content
    :engagement_high -> 0.10     # Moderate boost
    :standard -> 0.0             # No adjustment
    :low_engagement -> -0.15     # Penalty
    :non_viable -> -0.30         # Strong penalty
  end

  min(1.0, max(0.0, score + base_adjustment))
end
```

**Effects**:
- Known viral content → 0.70+ range
- Standard content → 0.40-0.60 range
- Low engagement → 0.20-0.40 range

**Requirements**:
- Labeled training data
- Archetype classification system
- Validation against real-world performance

**Trade-offs**:
- ✅ Guarantees separation
- ✅ Aligns with business needs
- ❌ Requires labeled data
- ❌ Risk of self-fulfilling prophecy

---

### Strategy D: Variance Amplification
**Mechanism**: Amplify differences from population mean

```elixir
def variance_amplify(score, mean, std_dev, amplification_factor \\ 2.0) do
  deviation = (score - mean) / std_dev
  amplified_deviation = deviation * amplification_factor
  amplified_score = mean + (amplified_deviation * std_dev)

  min(1.0, max(0.0, amplified_score))
end
```

**Effects**:
- Spreads distribution while maintaining mean
- Amplifies natural variance
- Preserves relative ordering

**Trade-offs**:
- ✅ Statistically principled
- ✅ Preserves ordering
- ❌ Can create outliers
- ❌ Requires stable population statistics

---

### Strategy E: Hybrid Multi-Stage Calibration
**Mechanism**: Combine multiple strategies in sequence

```elixir
def hybrid_calibrate(score, context) do
  score
  |> power_law_stretch(1.3)                          # Stage 1: Expand variance
  |> percentile_normalize(context.historical_scores) # Stage 2: Normalize distribution
  |> archetype_calibrate(context.archetype)          # Stage 3: Enforce separation
  |> clamp(0.0, 1.0)
end
```

**Effects**:
- Leverages strengths of multiple approaches
- More robust to edge cases
- Tunable via stage ordering and parameters

**Trade-offs**:
- ✅ Flexible and powerful
- ✅ Can be tuned per use case
- ❌ Complex to maintain
- ❌ Harder to explain to users

---

## 3. Label-Score Contract

### Semantic Mapping
| viral_potential Range | Decision Label | User Expectation |
|----------------------|----------------|------------------|
| 0.85 - 1.00 | publish_immediately | Very high confidence viral |
| 0.70 - 0.84 | publish_now | Strong viral signals |
| 0.55 - 0.69 | optimize_first | Moderate potential, needs work |
| 0.40 - 0.54 | revise_content | Low potential, significant revision |
| 0.25 - 0.39 | rethink_approach | Very low potential |
| 0.00 - 0.24 | do_not_publish | No viral characteristics |

### Current Problem
**Clustering at 0.40-0.55** means most content falls into "revise_content" or "optimize_first" categories, reducing decision utility.

### Post-Calibration Goals
- **Viral Content**: ≥70% should score 0.70+
- **Standard Content**: ≥60% should score 0.40-0.60
- **Low-Quality Content**: ≥70% should score <0.40

---

## 4. Separation Requirements

### Content Archetype Definitions

#### Archetype 1: Known Viral
**Examples**: Tesla announcements, breaking news, celebrity content
**Minimum Score**: 0.75
**Key Traits**: High influence_tactics, resilience_display, storytelling

#### Archetype 2: High Engagement
**Examples**: How-to guides, industry insights, thought leadership
**Minimum Score**: 0.60
**Key Traits**: Moderate expertise_demonstration, teaching_approach

#### Archetype 3: Standard Professional
**Examples**: Company updates, product features, technical posts
**Target Range**: 0.40-0.60
**Key Traits**: Balanced trait profile

#### Archetype 4: Low Engagement
**Examples**: Generic promotional content, jargon-heavy posts
**Maximum Score**: 0.40
**Key Traits**: Low emotional_contagion, low storytelling

#### Archetype 5: Non-Viable
**Examples**: Spam, pure sales pitches, off-topic content
**Maximum Score**: 0.25
**Key Traits**: Minimal trait activation

### Separation Enforcement
**Minimum Gap**: 0.15 between adjacent archetype ranges
**Validation**: Cross-archetype confusion matrix <5%

---

## 5. Benchmark-Driven Validation

### Benchmark Dataset Requirements
1. **Viral Confirmed** (n=100): Content with >10K engagements
2. **High Performers** (n=200): Content with >1K engagements
3. **Standard** (n=500): Content with 100-1K engagements
4. **Low Performers** (n=200): Content with <100 engagements
5. **Failed** (n=100): Content with <10 engagements

### Validation Metrics
```elixir
defmodule CalibrationValidator do
  def validate_calibration(benchmark_data, calibration_fn) do
    scored_data = Enum.map(benchmark_data, fn item ->
      calibrated_score = calibration_fn.(item.raw_score)
      {item.archetype, item.actual_engagement, calibrated_score}
    end)

    %{
      archetype_separation: calculate_separation(scored_data),
      prediction_accuracy: calculate_accuracy(scored_data),
      distribution_spread: calculate_variance(scored_data),
      false_positive_rate: calculate_fpr(scored_data),
      false_negative_rate: calculate_fnr(scored_data)
    }
  end
end
```

### Success Criteria
- **Archetype Separation**: ≥0.15 between all adjacent archetypes
- **Prediction Accuracy**: ≥75% correct label assignment
- **Distribution Spread**: σ ≥ 0.20 (standard deviation)
- **False Positive Rate**: ≤10% (labeling non-viral as viral)
- **False Negative Rate**: ≤15% (labeling viral as non-viral)

---

## 6. Risks and Trade-offs

### Risk 1: Overfitting to Training Data
**Mitigation**:
- Use cross-validation (80/20 split)
- Test on out-of-distribution content
- Monitor performance drift over time

### Risk 2: Inflation of Mediocre Content
**Mitigation**:
- Establish absolute minimum thresholds
- Require minimum trait activation count
- Validate against real-world engagement

### Risk 3: User Expectation Mismatch
**Problem**: Users may expect calibrated scores to directly predict engagement
**Mitigation**:
- Clear documentation of score semantics
- Transparency about calibration methodology
- Provide confidence intervals

### Risk 4: Temporal Instability
**Problem**: Calibration parameters may drift as content trends evolve
**Mitigation**:
- Quarterly recalibration cycles
- Monitor score distribution statistics
- A/B test calibration changes

### Risk 5: Platform-Specific Bias
**Problem**: Calibration may favor certain platforms
**Mitigation**:
- Platform-stratified validation
- Per-platform calibration adjustments
- Explicit platform disclaimers

---

## 7. Implementation Roadmap

### Phase 1: Data Collection (Week 1-2)
- [ ] Compile benchmark dataset (1,100 samples)
- [ ] Label archetypes manually
- [ ] Extract current raw scores
- [ ] Calculate distribution statistics

### Phase 2: Strategy Selection (Week 3)
- [ ] Implement all 5 strategies in test environment
- [ ] Run validation metrics on each
- [ ] Compare against success criteria
- [ ] Select optimal strategy (or hybrid)

### Phase 3: Calibration Deployment (Week 4)
- [ ] Implement chosen calibration in production
- [ ] Add calibration metadata to responses
- [ ] Update documentation
- [ ] Monitor initial results

### Phase 4: Validation and Tuning (Week 5-6)
- [ ] Collect real-world performance data
- [ ] Compare predicted vs actual engagement
- [ ] Tune calibration parameters
- [ ] Establish monitoring dashboards

### Phase 5: Continuous Improvement (Ongoing)
- [ ] Quarterly recalibration cycles
- [ ] Expand benchmark dataset
- [ ] Refine archetype definitions
- [ ] Adapt to platform algorithm changes

---

## 8. Recommended Approach

**Primary Strategy**: Hybrid Multi-Stage Calibration (Strategy E)

**Configuration**:
1. **Stage 1**: Power Law Stretching (exponent = 1.3)
2. **Stage 2**: Percentile Normalization (monthly recalibration)
3. **Stage 3**: Archetype Separation (±0.10 adjustment)

**Rationale**:
- Combines statistical rigor (percentile normalization)
- Preserves explainability (power law is reversible)
- Enforces business requirements (archetype separation)
- Adaptable to content evolution (monthly recalibration)

**Initial Parameters**:
```elixir
config :sparkline, :viral_calibration,
  power_law_exponent: 1.3,
  percentile_window_days: 30,
  archetype_adjustments: %{
    viral_confirmed: 0.10,
    engagement_high: 0.05,
    standard: 0.0,
    low_engagement: -0.08,
    non_viable: -0.15
  },
  recalibration_schedule: :monthly
```

---

## 9. Success Metrics

### Short-Term (1 Month)
- **Distribution Variance**: Increase σ from 0.08 to 0.18+
- **User Satisfaction**: Collect feedback on score usefulness
- **Decision Diversity**: <40% of content in single decision category

### Medium-Term (3 Months)
- **Prediction Accuracy**: ≥70% correlation with actual engagement
- **Archetype Separation**: ≥0.15 gap maintained
- **False Positives**: ≤10% rate

### Long-Term (6 Months)
- **Platform Adoption**: Users trust scores for decisions
- **Content Quality**: Measurable improvement in published content engagement
- **System Stability**: <5% drift in calibration parameters

---

## 10. Appendix: Current System Behavior

### Example Output (Pre-Calibration)
```json
{
  "analysis_traits": {
    "virality_scores": {
      "viral_potential": 0.47,
      "subscores": {
        "content_shareability": 0.457,
        "emotional_contagion": 0.435,
        "engagement_triggers": 0.463,
        "social_amplification": 0.536
      }
    }
  },
  "analysis": {
    "decision": "revise_content",
    "score": 0.32
  }
}
```

### Observation
- viral_potential = 0.47 (center-clustered)
- Decision = "revise_content" (most common label)
- All subscores within 0.435-0.536 range (low variance)

---

**Document Status**: Draft for Review
**Next Steps**: Implement Phase 1 (Data Collection)
**Owner**: Sparkline Engine Team
**Review Cycle**: Quarterly

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
