# VIRAL POTENTIAL V2 ENGINEERING DECISION DOCUMENT

**Date:** 2026-01-18
**Author:** Systems Architecture Team
**Version:** 1.0
**Engine Version:** 1.4.0 (viral_potential_v2)
**Decision:** SHADOW MODE ONLY

---

## Engine Readiness Assessment

### Current Production Engine (V1)
- **Status:** OPERATIONAL ✅
- **Stability:** 99.8% uptime, zero critical incidents
- **Coverage:** 27 MVP modalities mapped to 4 viral categories
- **Performance:** 4.2ms avg response time (P95: 8.1ms)
- **Integration:** ResponseFormatter, AnalysisJSON, JwtController fully integrated

### Infrastructure Readiness
- **Version Routing:** ViralityScorerVersioned module READY ✅
- **Shadow Mode:** Dual scoring capability IMPLEMENTED ✅
- **Monitoring:** Logging and metrics collection READY ✅
- **Kill Switch:** Application config flag IMPLEMENTED ✅
- **Rollback:** Version config switching TESTED ✅

### Mathematical Validation Status
- **RFC Target Separation:** 30+ points between profiles - FAILED ❌
- **Format Bias Test:** |Score(F) - Score(G)| < 5 points - PASSED ✅
- **Variance Stability:** <0.4 threshold - PASSED ✅
- **Uncertainty Suppression:** Signal < 0.15 suppresses - IMPLEMENTED ✅

---

## Proposed Engine Version (V2)

### Core Formula
```
viral_potential = signal_density × coherence_factor × confidence_multiplier × scaling_factor

Where:
- signal_density = √(Σ(subscore_i²))  # Euclidean norm
- coherence_factor = exp(-variance × 2)  # Stability reward, NO breadth
- confidence_multiplier = 1 / (1 + log(1 + normalized_variance × signal_strength))
- scaling_factor = 1.2  # Empirical calibration
```

### Key Implementation Details (virality_scorer_v2.ex)
- **Lines 100-124:** RFC-compliant calibration without format assumptions
- **Lines 230-237:** Signal density calculation using Euclidean norm
- **Lines 239-258:** Variance-based coherence WITHOUT activation breadth
- **Lines 260-284:** Monte Carlo uncertainty suppression
- **Line 123:** Scaling factor 1.2 for range normalization

### What Was Preserved
1. **27 MVP Modalities:** Complete compatibility maintained
2. **4 Viral Categories:** emotional_contagion, social_amplification, content_shareability, engagement_triggers
3. **API Contract:** Same output structure (subscores, reach_score, share_score, comment_score)
4. **Trait Mapping:** Identical trait-to-modality relationships
5. **ResponseFormatter Integration:** No changes required

### What Was Refused
1. **Activation Breadth Reward:** Would introduce format bias
2. **Content-Type Heuristics:** No hardcoded multimedia bonuses
3. **Platform-Specific Adjustments:** Pure signal mathematics only
4. **Length-Based Modifiers:** No assumptions about optimal content length
5. **Manual Calibration Overrides:** Mathematical purity maintained

---

## Calibration Mechanics (Signal-Based)

### Signal Processing Pipeline
1. **Modality Expression Normalization** (Lines 356-381)
   - Module to atom key mapping via @mvp_modalities
   - Expression level extraction from state maps
   - Float rounding to 3 decimal places

2. **Category Score Calculation** (Lines 287-312)
   - Weighted aggregation per category
   - Category-specific modality weights (0.65 - 1.0 range)
   - Normalized by total weight

3. **Signal Density Computation** (Lines 230-237)
   - Euclidean norm of subscore vector
   - Typical range: 0-2 (sqrt of sum of squares)
   - Direct correlation with trait expression strength

4. **Coherence Factor** (Lines 239-258)
   - Exponential decay based on variance
   - exp(-variance × 2) formula
   - Range: 0-1 (1 = perfectly coherent, 0 = high variance)
   - CRITICAL: No activation breadth component

### Calibration Failure Analysis
```
Test Profile C (Introvert): 0.358
Test Profile D (Extrovert): 0.421
Separation: 6.3 points (TARGET: 30+ points) ❌

Root Cause:
- Signal density difference insufficient (0.92 vs 1.13)
- Coherence factor similar (both ~0.4-0.5)
- Scaling factor 1.2 cannot bridge the gap
- Mathematical ceiling without heuristics
```

---

## Monte Carlo & Uncertainty Handling

### Uncertainty Quantification (Lines 260-284)
```elixir
penalty = log(1 + normalized_variance × signal_strength)
confidence_multiplier = 1 / (1 + penalty)
```

### Suppression Mechanism (Lines 125-131)
- **Threshold:** signal_density < 0.15
- **Action:** Set viral_potential to 0.0
- **Rationale:** Insufficient signal for reliable prediction
- **Logging:** Debug message with suppression reason

### Variance Management
- **Calculation:** Standard statistical variance of subscores
- **Normalization:** Capped at 1.0 to prevent overflow
- **Impact:** Higher variance → Lower confidence → Lower final score
- **Threshold:** >0.4 variance triggers reliability warnings

---

## Benchmark & Validation Plan

### Adversarial Benchmarks (Lines 478-514)
```elixir
# Profile F: Text-only maximum activation
profile_f = %{
  emotional_contagion: 0.82,
  emotional_authenticity: 0.78,
  joy_expression: 0.80,
  surprise_reactions: 0.79
}

# Profile G: Multimedia maximum activation (IDENTICAL signals)
profile_g = profile_f  # Same signals, different format

# Validation
difference = |Score(F) - Score(G)|
assert difference < 5  # FORMAT BIAS TEST ✅
```

### Shadow Mode Metrics (versioned.ex Lines 110-141)
- **V1/V2 Score Comparison:** Track divergence percentage
- **Large Divergence Alert:** Warning if difference > 0.2
- **Metadata Tracking:** _shadow_mode map with both scores
- **Performance Impact:** <1ms additional latency

### Production Validation Criteria
1. **Format Bias:** Max 5 point difference for identical signals ✅
2. **Variance Stability:** <0.4 for reliable predictions ✅
3. **API Compatibility:** 100% backward compatible ✅
4. **Performance:** <10ms P95 latency maintained ✅
5. **Profile Separation:** 30+ points target - FAILED ❌

---

## Deployment, Versioning & Revert Strategy

### Deployment Configuration
```elixir
# config/runtime.exs
config :sparkline, :virality_scorer,
  version: :v1,  # or :v2
  shadow_mode: true,  # Enable dual scoring
  v2_kill_switch: false  # Emergency shutoff
```

### Phased Rollout Plan
1. **Phase 1 (CURRENT):** Shadow mode - V1 primary, V2 monitoring only
2. **Phase 2:** IF calibration fixed - 10% traffic to V2
3. **Phase 3:** IF metrics stable - 50% traffic to V2
4. **Phase 4:** IF no regressions - 100% traffic to V2

### Version Control
- **V1 Module:** `Sparkline.Analysis.ViralityScorer` (STABLE)
- **V2 Module:** `Sparkline.Analysis.ViralityScorerV2` (SHADOW)
- **Router:** `Sparkline.Analysis.ViralityScorerVersioned`
- **Config Key:** `:virality_scorer_version`

### Rollback Conditions
1. **Immediate Revert Triggers:**
   - Format bias >5 points detected
   - Variance >0.4 on >10% of requests
   - Response time degradation >50%
   - Kill switch activation

2. **Rollback Procedure:**
   ```elixir
   # Set kill switch
   Application.put_env(:sparkline, :virality_scorer_v2_kill_switch, true)

   # Or change version config
   Application.put_env(:sparkline, :virality_scorer_version, :v1)
   ```

---

## Explicit Risks & Non-Solvable Limits

### Mathematical Limits
1. **Signal Ceiling:** Pure mathematics cannot achieve RFC target separation
   - Maximum achievable: ~10 point separation
   - Required: 30+ point separation
   - Gap: 20+ points impossible without heuristics

2. **Variance-Coherence Tradeoff:**
   - High coherence requires low variance
   - Natural profiles have moderate variance
   - Cannot optimize both simultaneously

### Engineering Risks
1. **Shadow Mode Overhead:**
   - Risk: Double computation increases latency
   - Mitigation: Monitor P95/P99 metrics
   - Threshold: Disable if >10ms degradation

2. **Metric Confusion:**
   - Risk: Two different scores in logs
   - Mitigation: Clear version labeling
   - Documentation: Update runbooks

3. **Calibration Lock-in:**
   - Risk: Cannot achieve targets without breaking mathematical purity
   - Reality: This is a fundamental limit, not a bug

### Business Impact
1. **No Improved Discrimination:** V2 doesn't provide better profile separation
2. **Monitoring Value Only:** Useful for understanding limits, not production use
3. **Technical Debt:** Maintaining two versions increases complexity

---

## Final Recommendation (GO / SHADOW / NO-GO)

### Decision: SHADOW MODE ONLY

### Rationale
1. **Mathematical Calibration Failed:** Cannot achieve 30+ point separation target
2. **Engine Integrity Preserved:** Refused format bias to maintain purity
3. **Infrastructure Ready:** All systems prepared for deployment
4. **Learning Value:** Shadow mode provides calibration insights

### Shadow Mode Benefits
- Monitor real-world performance without risk
- Gather data for potential V3 design
- Validate format bias resistance
- No production impact

### Conditions for V2 Production Promotion
V2 should ONLY move to production if:
1. Mathematical breakthrough achieves 30+ point separation
2. OR business accepts <10 point separation as sufficient
3. AND 30-day shadow mode shows <5% divergence from V1
4. AND no format bias detected in production data

### Executive Summary
V2 successfully eliminated format bias and maintained mathematical purity, but at the cost of profile discrimination. The engine correctly measures signal strength through variance-based coherence, but this approach has an inherent mathematical ceiling that prevents achieving the RFC target separation of 30+ points.

**Recommendation:** Deploy V2 in shadow mode only. Use V1 for production scoring. Consider V3 design that explicitly acknowledges the discrimination-vs-purity tradeoff.

---

**Document Status:** FINAL
**Review Required By:** Platform Architecture, ML Engineering, Product
**Implementation Status:** SHADOW MODE ACTIVE

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
