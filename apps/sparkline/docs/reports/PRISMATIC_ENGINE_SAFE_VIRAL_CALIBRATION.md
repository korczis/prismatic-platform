# Prismatic Engine-Safe Viral Potential Calibration Decision

**Status**: CRITICAL DECISION DOCUMENT
**Date**: 2026-01-18
**Platform**: Sparkline Production Engine
**Scope**: Viral Potential Metric Survival Assessment

---

## 1. Current Engine Fit Assessment

### Engine Capabilities That Enable Contrast

**The current Prismatic engine CAN produce meaningful contrast through signal-level calibration.**

**Evidence:**
- Engine computes independent subscores: content_shareability (0.457), emotional_contagion (0.435), engagement_triggers (0.463), social_amplification (0.536)
- Subscores show variation (0.101 range) but linear aggregation compresses to narrow band (0.47 final score)
- 25 modality scores exist with different activation patterns
- Decision gates already demonstrate threshold-based differentiation

**This works with Prismatic because** the trait detection layer produces varied signals — the problem is aggregation math, not signal quality.

### Root Cause of Center Clustering

**Linear weighted averaging without normalization causes dominant subscores to mask variation.**

Current formula: `viral_potential = 0.25×cs + 0.35×ec + 0.15×et + 0.25×sa`

Problem: All subscores operate in similar absolute ranges (0.4-0.6), so weighted averaging naturally regresses to population mean.

**This works with Prismatic because** the engine already separates trait detection → subscore calculation → aggregation. Calibration can be inserted at aggregation step without touching trait detection.

---

## 2. Monte Carlo: Role, Limits, and Correct Use

### Current State: Correctly Isolated

**What Monte Carlo Currently Does:**
- Runs deterministic simulations varying trait activation thresholds
- Produces uncertainty bounds (confidence intervals)
- Operates parallel to scoring pipeline
- Does NOT influence final viral_potential calculation

### Why It Doesn't Increase Separation

**Monte Carlo is correctly implemented as uncertainty quantifier, not score modifier.** It reveals confidence intervals around existing scores but doesn't change the mean values that suffer from center clustering.

### Correct Use for Calibration (WITHOUT Score Corruption)

**Monte Carlo should inform CONFIDENCE GATES, not scores.**

**This works with Prismatic because** decision gates already exist. Monte Carlo can trigger additional scrutiny when uncertainty exceeds thresholds without corrupting deterministic scoring.

**Implementation Path:**
- High uncertainty (>0.3) → Require multiple decision gate confirmations
- Low uncertainty (<0.1) → Allow single gate confirmation
- Preserve deterministic score while enhancing decision confidence

---

## 3. Primary Calibration Strategy (Engine-Safe)

### Dynamic Range Normalization with Subscore Weighting

**Mechanism:**
1. Map each subscore to empirical percentile rank (0-100) from historical distribution
2. Apply calibrated weights reflecting subscore reliability and variance
3. Use sigmoid transformation to expand final range utilization

**Mathematical Intuition:**
- Current: All subscores ~0.4-0.6 → Linear average ~0.5
- Post-normalization: Percentiles 20-80 → Weighted combination → Sigmoid → 0.2-0.8

**This works with Prismatic because:**
- Preserves all existing subscore calculations unchanged
- Maintains determinism (percentile tables are static lookups)
- Amplifies existing signal variation without introducing new signals
- Decision gates continue operating on same underlying subscores
- No format assumptions or content-type preferences

**Key Insight:** Subsccore ranges (0.435-0.536) suggest all operate in similar absolute scales. Percentile normalization reveals which inputs are actual outliers in specific dimensions.

---

## 4. Fallback Strategy (If Primary Fails)

### Selective Subscore Activation

**Mechanism:**
Only include subscores exceeding activation thresholds in final calculation.

Example: Only aggregate subscores >0.6, set others to zero in weighted sum.

**This works with Prismatic because** decision gates already implement threshold logic. Applying same pattern to aggregation is architecturally consistent.

**Explicit Trade-offs:**
- **PRO**: Forces clear differentiation (scores become 0 when no subscores activate strongly)
- **PRO**: Eliminates false precision from weak signals
- **CON**: Creates discontinuities that may not reflect gradual virality transitions
- **CON**: May produce many zero scores if thresholds miscalibrated
- **CON**: Reduces granularity in decision-making

**When to Use:** If percentile normalization fails to achieve >0.3 separation between clearly different signal profiles.

---

## 5. Decision Contract (Score ↔ Label ↔ Explanation)

### Numeric Ranges (Post-Calibration)

| viral_potential | Label | Confidence Requirement | Platform Gate Expectation |
|----------------|-------|------------------------|---------------------------|
| 0.00 - 0.30 | LOW | Standard | Most gates unlikely to pass |
| 0.31 - 0.65 | MODERATE | Enhanced if MC uncertainty >0.2 | Some gates may pass |
| 0.66 - 1.00 | HIGH | Enhanced if MC uncertainty >0.3 | Multiple gates likely to pass |

### Allowed Explanation States

**LOW Range:**
- "Minimal trait activation detected across measured dimensions"
- "Insufficient signal strength for viral propagation patterns"
- "Below platform-specific engagement thresholds"

**MODERATE Range:**
- "Multiple traits active but not at peak activation levels"
- "Partial activation detected in [N] of [total] measured subscores"
- "Platform-dependent performance expected based on threshold analysis"

**HIGH Range:**
- "Strong multi-dimensional activation detected across trait spectrum"
- "Peak activation confirmed in [list specific active subscores]"
- "Cross-platform propagation signals present in analysis"

### FORBIDDEN Explanation States

- **Any reference to content format**: Cannot mention "story", "CTA", "numbers", "corporate update"
- **Any performance guarantees**: Cannot promise "will go viral" or specific engagement numbers
- **Any causation claims**: Cannot claim viral potential "causes" engagement
- **Any platform bias**: Cannot favor or penalize specific platforms without signal justification

---

## 6. Benchmark Design (Signal-Profile Based)

### Benchmark Categories by Signal Profile

**Profile A: Sparse Activation**
- Definition: 1-2 subscores >0.6, others <0.3
- Signal pattern: Strong signal in narrow dimension
- Expected range: 0.15-0.35 (LOW category)
- Test: Does engine recognize focused but limited activation?

**Profile B: Uniform Moderate**
- Definition: All subscores 0.4-0.6, low variance
- Signal pattern: Consistent but unremarkable across dimensions
- Expected range: 0.40-0.60 (MODERATE category)
- Test: Does engine distinguish baseline from peaks?

**Profile C: Multi-Peak**
- Definition: 2-3 subscores >0.8, others variable
- Signal pattern: Strong activation across multiple dimensions
- Expected range: 0.65-0.85 (HIGH category)
- Test: Does engine reward multi-dimensional strength?

**Profile D: Single Spike**
- Definition: One subscore >0.9, all others <0.2
- Signal pattern: Maximum activation in single dimension only
- Expected range: 0.25-0.45 (LOW-MODERATE category)
- Test: Does engine avoid false peaks from isolated signals?

**Profile E: Inverted (Control)**
- Definition: Artificially constructed "anti-viral" signal pattern
- Signal pattern: All subscores inverted from typical viral content
- Expected range: 0.05-0.20 (LOW category)
- Test: Does engine correctly identify signal absence?

### Success Criteria

**Minimum Separation Requirements:**
- Profiles A and C must separate by ≥0.30 points
- Within-profile variance must be <0.10
- No overlap between LOW and HIGH category profiles
- Profile ordering must be stable across repeated measurements

**Failure Conditions:**
- If 80% of test inputs cluster within 0.20-point range
- If profiles collapse into overlapping distributions
- If ordering reverses under identical inputs

**This works with Prismatic because** we're testing whether the engine can distinguish activation patterns that already exist in the trait detection system, not imposing external content preferences.

---

## 7. Kill Switch Criteria

### Immediate Deprecation Required If:

**1. Separation Failure**
- After calibration implementation, 80% of production inputs still fall within 0.45-0.55 range
- Signal profiles fail to separate by minimum thresholds

**2. Ordering Instability**
- Identical inputs produce >0.10 variance in viral_potential across runs
- Determinism violation indicates fundamental calculation error

**3. Profile Collapse**
- Signal profiles A (sparse) and C (multi-peak) produce overlapping ranges
- Engine cannot distinguish obviously different activation patterns

**4. Decision Gate Contradiction**
- Viral potential contradicts platform-specific decision gates in >20% of cases
- Metric becomes counterproductive to existing decision infrastructure

**5. Monte Carlo Corruption**
- Uncertainty bounds exceed 0.30 for >50% of inputs
- Confidence measurement becomes unreliable

**6. Format Bias Detection**
- Analysis reveals systematic preference for specific content formats
- Engine behaves as heuristic system rather than signal processor

### Deprecation Protocol

**Phase 1: Advisory Status**
- Viral potential removed from primary decision logic
- Reported as supplementary metric only
- Decision gates become sole decision mechanism

**Phase 2: Complete Removal**
- Viral potential eliminated from API responses
- Subscores reported individually without aggregation
- Platform-specific thresholds drive all content decisions

**Measurement Window:** 100 production inputs across diverse content types within 7 days post-calibration deployment.

---

## Critical Decision Summary

**FINDING: The current Prismatic engine IS capable of meaningful calibration without architectural changes.**

**PRIMARY RECOMMENDATION:** Implement Dynamic Range Normalization as it preserves all existing computations while amplifying natural signal variation.

**SURVIVAL CONDITIONS:**
- Calibration must produce signal-based separation without format bias
- Engine must maintain deterministic behavior
- Decision gates must remain primary authority with viral potential as enhancement

**REJECTION CONDITIONS:**
- If calibration fails to achieve meaningful separation, viral potential should be deprecated to advisory status rather than implementing format-based heuristics that would corrupt Prismatic's signal-processing design.

**FINAL VERDICT:** The metric survives if and only if it demonstrates true signal-based separation. No compromises on engine integrity will be accepted to preserve viral_potential as a decision metric.

---

**This document serves as binding criteria for viral_potential's continued existence as a first-class decision signal in the Prismatic platform.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
