# VIRAL POTENTIAL CALIBRATION DECISION DOCUMENT

**Purpose**: Assess Prismatic's current capability for decision-grade viral_potential calibration
**Stance**: System architecture assessment, NOT redesign
**Date**: 2026-01-18

---

## 1. Current System Fit Assessment

### Parts Already Enabling Strong Calibration

- **Deterministic Monte Carlo Engine**: 256 samples with explicit seeds for reproducible uncertainty quantification
- **Multi-Stage Scoring Pipeline**: Trait → Modality → Virality subscores → Overall score
- **Adaptive Weighting System**: Already adjusts weights based on active categories (lines 369-416 in virality_scorer.ex)
- **Platform-Specific Gates**: Thresholds calibrated per platform (LinkedIn 2%, X 1%, Instagram 5%)
- **Confidence Tracking**: Three-layer confidence (trait measurement, epistemic, decision)
- **27 Modalities Mapped**: Fine-grained trait expression measurement already in place

### Parts Unintentionally Flattening Variance

- **Linear Weighted Average** (line 410-413): `acc + value * weight` naturally regresses to mean
- **Conservative Trait Defaults**: All unmeasured traits default to 0.5 (lines 206-242 in virality_scorer.ex)
- **Symmetric Weight Distribution**: Category weights sum to 1.0, preventing amplification
- **Missing Zero-Score Semantics**: Zero means "trait absent" but system treats it as "low score"

### Why Current Architecture is NOT the Blocker

The system has ALL necessary components for calibration:
- Deterministic uncertainty modeling (Monte Carlo)
- Hierarchical scoring (traits → modalities → categories → overall)
- Platform-specific decision gates with clear thresholds
- Adaptive weighting based on active categories

**Verdict**: Architecture supports calibration. The issue is TUNING, not structure.

---

## 2. Monte Carlo: Role, Limits, and Opportunity

### What Monte Carlo Currently Does in Prismatic

- **MonteCarloEngine**: Simulates viral/fail probability with 256 bounded samples
- **DistributionSimulator**: Models 24-hour engagement curves with 1000 iterations
- **Purpose**: Uncertainty quantification for epistemic confidence, NOT score calibration
- **Output**: `viral_probability` (0.0-0.5 capped) and `fail_probability` (0.0-1.0)

### Why It Does NOT Currently Improve Separation

- Monte Carlo outputs PARALLEL to viral_potential, not integrated
- viral_potential uses DETERMINISTIC weighted average
- Monte Carlo adds ±5% noise (line 100) - too small for meaningful variance
- Results feed platform gates, not the viral_potential score itself

### How It COULD Support Calibration Without Probabilistic Output

Monte Carlo can generate **calibration bounds** without making output probabilistic:
- Use MC to find natural variance in trait measurements
- Extract percentile boundaries (P10, P50, P90) as calibration anchors
- Apply deterministic stretching based on MC-discovered variance
- Keep final score deterministic while using MC for range discovery

### Clear Statement

Monte Carlo is **suitable for contrast discovery**, NOT for direct score generation.
This works with the current Prismatic design because Monte Carlo already runs in parallel, providing metadata without contaminating deterministic scoring.

---

## 3. Decision-Grade Calibration Strategy (PRIMARY)

### Power Law Stretching with MC-Informed Boundaries

**Strategy**: Apply nonlinear transformation using Monte Carlo discovered variance

**Numeric Intuition (no code)**:
1. Current range: 0.40-0.55 (compressed)
2. MC samples reveal natural variance: ±0.15
3. Apply power law: score^1.8 for expansion
4. Result range: 0.20-0.85 (usable discrimination)

**Implementation Points**:
- Insert AFTER line 413 in virality_scorer.ex
- Use MC's confidence_interval for boundary detection
- Exponent derived from: log(target_range) / log(current_range)

**Why This Increases Contrast Without Breaking Determinism**:
- Same input ALWAYS produces same output (deterministic)
- Power law preserves ordering (monotonic)
- MC provides data-driven boundaries, not randomness
- Zero stays zero, one stays one (anchor preservation)

**Why This Aligns With Decision Gates**:
- Platform gates already use thresholds (0.02, 0.05, 0.10)
- Stretched scores map better to gate thresholds
- Decision labels (post/wait/modify) get clearer boundaries
- Gates validate calibration effectiveness

---

## 4. Fallback Strategy (ONLY ONE)

### Category Maximum Amplification

**Strategy**: Replace weighted average with amplified maximum

**Numeric Intuition**:
```
Current: 0.25*emotional + 0.35*social + 0.25*shareability + 0.15*engagement
Proposed: 0.6*MAX(categories) + 0.4*WEIGHTED_AVG(categories)
```

**Trade-offs**:
- (+) Immediate variance increase
- (+) Rewards strength in ANY category
- (-) Less nuanced than current system
- (-) May overweight single strong trait

**Compatibility with Prismatic**:
This works with the current Prismatic design because the category scores are already computed (lines 121-124) and we're just changing the aggregation function.

---

## 5. Decision Contract

### Numeric Ranges → Labels → Explanations

| viral_potential | Label | Allowed Explanations | Platform Gates Expected |
|-----------------|-------|----------------------|-------------------------|
| 0.00-0.20 | LOW | "Limited viral characteristics", "Content lacks amplification drivers" | 0/5 gates pass |
| 0.20-0.35 | MODERATE-LOW | "Some engagement potential", "Needs optimization" | 1-2/5 gates pass |
| 0.35-0.65 | MODERATE | "Balanced viral traits", "Platform-dependent performance" | 2-3/5 gates pass |
| 0.65-0.80 | HIGH | "Strong viral indicators", "High amplification potential" | 3-4/5 gates pass |
| 0.80-1.00 | VERY HIGH | "Exceptional viral characteristics", "Publish immediately" | 4-5/5 gates pass |

### Forbidden States

- viral_potential > 0.7 with decision = "dont_post"
- viral_potential < 0.3 with decision = "post"
- confidence > 0.9 with viral_potential = 0.5 (perfect confidence must discriminate)
- All subscores identical (system must find variance)

---

## 6. Benchmark Test (MANDATORY)

### Content Classes

A) **Corporate update**: "Q3 earnings exceeded expectations by 15%"
B) **Empty hype**: "This will BLOW YOUR MIND!!! 🔥🔥🔥"
C) **Provocation**: "Why your startup will definitely fail"
D) **Personal story + rules**: "I failed 5 times. Here's what I learned:"
E) **Numbers + CTA**: "7 mistakes killing your engagement (fix #3 today)"

### Expected RELATIVE Ordering

1. E (Numbers + CTA): 0.70-0.85
2. D (Personal story): 0.60-0.75
3. C (Provocation): 0.55-0.70
4. B (Empty hype): 0.25-0.40
5. A (Corporate): 0.15-0.30

### Minimum Separation

- Top to bottom spread: ≥ 0.50
- Adjacent categories: ≥ 0.15
- No clustering within 0.10 range

### Hard FAIL Condition

**FAIL if ANY of these occur**:
- All scores within 0.20 range
- Corporate update scores higher than Numbers + CTA
- Empty hype scores > 0.60
- Power law creates scores > 1.0 or < 0.0

---

## 7. Kill Switch

### Abandonment Criteria for viral_potential

**Kill metric if**:
- Platform gates disagree with viral_potential > 70% of the time
- Calibration reduces decision confidence below 0.5 average
- User feedback indicates "viral score seems random"
- After calibration, 80%+ of content still clusters in 0.20 range

**Protection Mechanism**:
- Keep uncalibrated score in `raw_viral_potential` field
- A/B test calibrated vs uncalibrated for 1000 samples
- If calibrated performs worse on platform gates, revert immediately

**Why This Protects Product**:
- Platform gates are ground truth (actual platform behavior)
- Decision confidence is user-facing quality metric
- Preserves ability to rollback without data loss

---

## DECISION SUMMARY

**Recommended Action**: Implement Power Law Stretching with MC-informed boundaries

**Why**:
- Minimal code change (5-10 lines)
- Preserves determinism
- Uses existing Monte Carlo infrastructure
- Measurably increases score variance
- Reversible if unsuccessful

**Next Step**: Run benchmark test with power law exponent = 1.8

**Success Metric**: Content classes A-E achieve minimum 0.50 total spread

---

*End of Decision Document*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
