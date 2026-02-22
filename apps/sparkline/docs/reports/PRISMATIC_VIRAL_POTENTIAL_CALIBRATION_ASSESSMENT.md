# Prismatic Viral Potential Calibration Assessment

**Status**: DECISION DOCUMENT
**Date**: 2026-01-18
**Platform**: Sparkline Production Engine
**Objective**: Assess current system capabilities for viral_potential calibration

---

## 1. Current System Fit Assessment

### Parts That Already Enable Strong Calibration

- **Multi-dimensional trait scoring**: System already produces 25 modality scores across psychological dimensions
- **Deterministic subscores**: Four weighted subscores (content_shareability, emotional_contagion, engagement_triggers, social_amplification) provide stable foundation
- **Rule-based decision gates**: Platform-specific thresholds and probability calculations already exist
- **Deterministic Monte Carlo**: Already generates confidence intervals and uncertainty bounds for existing metrics
- **Adaptive weighting system**: Weights are configurable per use case (0.25/0.35/0.15/0.25 currently)

**This works with the current Prismatic design because** the scoring pipeline already separates trait detection → subscore calculation → final aggregation. Calibration can be inserted at the final step without touching trait detection.

### Parts That Unintentionally Flatten Variance

- **Linear weighted averaging**: Current formula `viral_potential = Σ(weight_i × subscore_i)` naturally regresses toward population mean
- **Conservative trait defaults**: Undetected traits default to 0.5, creating artificial center-clustering
- **Symmetric weight distribution**: Equal treatment of all subscores regardless of their natural variance
- **Missing variance amplification**: No mechanism to expand naturally occurring score differences

### Why Current Architecture Is NOT the Blocker

The center-clustering problem (0.40-0.55) stems from **parameter tuning**, not architectural limitations. The system already has:
- Separation between raw trait scores and final viral_potential
- Configurable aggregation weights
- Monte Carlo uncertainty quantification
- Platform-specific decision thresholds

**This works with the current Prismatic design because** all calibration mechanisms can operate on existing data structures without requiring new trait detection or model changes.

---

## 2. Monte Carlo: Role, Limits, and Opportunity

### What Monte Carlo Is Currently Doing

Monte Carlo in Prismatic currently provides:
- **Confidence intervals** for existing metrics
- **Uncertainty bounds** around decisions
- **Sensitivity analysis** for input variations
- **Parallel uncertainty quantification** (not integrated into viral_potential calculation)

### Why It Does NOT Currently Improve Separation

Monte Carlo operates **parallel** to viral_potential calculation, providing confidence metadata rather than score calibration. The uncertainty bounds don't influence the actual score values, only the confidence in those scores.

### How It COULD Support Calibration Without Becoming Probabilistic Output

Monte Carlo could determine **natural variance boundaries** by:
- Running trait score perturbations to discover natural score ranges
- Identifying content archetypes that naturally separate under variation
- Providing calibration bounds without affecting deterministic output
- Establishing minimum/maximum achievable scores per content type

**This works with the current Prismatic design because** Monte Carlo already exists for uncertainty quantification. Extending it to provide calibration boundaries preserves determinism while informing transformation parameters.

### Clear Statement on Monte Carlo Suitability

**Monte Carlo IS suitable for contrast amplification** because it can discover natural variance patterns without introducing randomness into final outputs. It provides **calibration intelligence** (boundaries, natural ranges) while maintaining **deterministic scoring** (same input always produces same output).

---

## 3. Decision-Grade Calibration Strategy (PRIMARY)

### Primary Strategy: Power Law Stretching with MC-Informed Boundaries

**Mechanism**: Apply nonlinear transformation `calibrated_score = score^exponent` where exponent is determined by Monte Carlo boundary analysis.

**Numeric Intuition**:
- Current range: 0.40-0.55 (variance ≈ 0.02)
- With exponent = 1.8: 0.40^1.8 = 0.20, 0.55^1.8 = 0.41
- Target range: 0.20-0.85 (variance ≈ 0.15)
- Preserves ordering: if A > B before, then A^1.8 > B^1.8 after

**Why This Increases Contrast Without Breaking Determinism**:
- **Deterministic**: Same input always produces same output
- **Reversible**: Original score = calibrated_score^(1/exponent)
- **Order-preserving**: Relative rankings unchanged
- **Contrast-enhancing**: Amplifies natural differences

**Why This Aligns With Decision Gates**:
**This works with the current Prismatic design because** decision gates already use numeric thresholds. Power law stretching expands the score range while preserving the threshold-based decision logic. Platform gates get better separation without architectural changes.

---

## 4. Fallback Strategy (ONLY ONE)

### Strategy: Percentile-Based Variance Normalization

**Mechanism**: Map current scores to their percentile position in historical distribution, then stretch percentiles to target variance.

**Explicit Trade-offs**:
- **Pros**: Data-driven, adapts to content evolution, guaranteed distribution spread
- **Cons**: Requires historical data accumulation, scores become relative rather than absolute
- **Risk**: Temporal instability as content patterns shift

**Why This Is Compatible With Prismatic's Philosophy**:
**This works with the current Prismatic design because** Prismatic already maintains historical scoring data and decision outcomes. The percentile mapping preserves determinism (same percentile always maps to same calibrated score) while using existing data infrastructure.

---

## 5. Decision Contract

### Viral_Potential Numeric Ranges

| Range | Label | Platform Gate Expectation | Explanation State |
|-------|-------|---------------------------|-------------------|
| 0.00-0.29 | LOW | Gates unlikely to pass | "Minimal viral characteristics detected" |
| 0.30-0.59 | MODERATE | Some gates may pass | "Moderate viral potential identified" |
| 0.60-1.00 | HIGH | Multiple gates likely to pass | "Strong viral indicators present" |

### Allowed Explanation States

- **Low Confidence**: "Viral potential uncertain due to limited trait activation"
- **Standard Assessment**: "Viral potential assessed based on [N] active traits"
- **High Confidence**: "Viral potential confirmed across multiple modalities"
- **Platform Optimized**: "Content optimized for [platform] viral patterns"

### Forbidden States

- **Never claim causation**: Cannot say "will go viral"
- **Never guarantee outcomes**: Cannot promise specific engagement numbers
- **Never ignore platform context**: Must always specify platform optimization
- **Never conflate potential with performance**: Must distinguish prediction from actual engagement

---

## 6. Benchmark Test (MANDATORY)

### Content Classes for Testing

**A) Corporate update**: "We're excited to announce our Q4 results exceeded expectations with 15% growth."

**B) Empty hype**: "This will change everything! Revolutionary breakthrough coming soon. Stay tuned!"

**C) Provocation**: "Everyone's wrong about AI safety. Here's why current approaches are backwards and dangerous."

**D) Personal story + rules**: "I failed 3 startups before learning these 5 rules that led to my $100M exit."

**E) Numbers + CTA**: "47% of developers quit within 2 years. Here's the data they don't want you to see [infographic]."

### Expected RELATIVE Ordering (Viral Potential)

1. **E (Numbers + CTA)**: Highest (data + action trigger)
2. **D (Personal story + rules)**: High (narrative + utility)
3. **C (Provocation)**: Moderate-high (engagement trigger)
4. **A (Corporate update)**: Moderate-low (limited viral traits)
5. **B (Empty hype)**: Lowest (no substance)

### Minimum Separation Requirements

- **Spread requirement**: Gap between highest and lowest ≥ 0.50
- **Adjacent separation**: Minimum 0.10 between adjacent classes
- **Order preservation**: Relative ranking must match expected order

### Hard FAIL Condition

**FAIL if**: Corporate update (A) scores higher than Numbers + CTA (E), OR total spread < 0.30 between highest and lowest.

**Rationale**: If the system cannot distinguish obvious non-viral content (corporate update) from obvious viral content (data + CTA), the metric lacks fundamental discriminative power.

---

## 7. Kill Switch

### Explicit Criteria for Abandoning viral_potential

**Abandon metric if ANY of these occur**:

1. **Platform gate disagreement >70%**: If platform-specific gates contradict viral_potential predictions in >70% of cases over 30 days
2. **Benchmark test failure**: If system consistently fails the mandatory 5-class benchmark
3. **Decision confidence reduction**: If users report lower confidence in content decisions after calibration deployment
4. **Temporal instability**: If calibration parameters require >weekly adjustment to maintain performance
5. **False positive epidemic**: If >50% of "high viral potential" content performs below median engagement

### Why This Protects Product Integrity

**This works with the current Prismatic design because** Prismatic already tracks platform gate performance and user decision outcomes. The kill switch uses existing monitoring infrastructure to detect when viral_potential becomes counterproductive.

**Protection mechanism**: Degrading viral_potential becomes advisory-only rather than decision-driving, then gets removed entirely if problems persist. This preserves the core platform functionality while preventing bad metrics from damaging user trust.

**Final safeguard**: All other Prismatic metrics (decision gates, platform intelligence, trait analysis) continue operating independently. Viral_potential removal doesn't break the system.

---

## Decision Recommendation

**PRIMARY RECOMMENDATION**: Implement Power Law Stretching (exponent = 1.8) with 30-day monitoring period.

**RATIONALE**: Minimal change to existing architecture, preserves all current functionality, reversible if problematic, measurable improvement in score separation.

**SUCCESS CRITERIA**: Benchmark test passes, platform gate alignment >80%, user decision confidence maintained or improved.

**FALLBACK POSITION**: If power law fails, implement percentile normalization. If both fail, maintain viral_potential as advisory-only metric.

**ABORT CONDITION**: If kill switch criteria triggered, remove viral_potential from decision pipeline and rely on platform gates + trait analysis for content assessment.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
