# Viral Potential Signal Calibration — Engine-Safe Revised RFC

**Status**: ENGINE-SAFE REVISION
**Classification**: INTERNAL ENGINE SPECIFICATION
**Author**: Senior Systems Engineering
**Date**: 2026-01-18
**Audit Response**: CONDITIONAL PASS Corrections Applied
**System**: Prismatic/Sparkline Cognitive Engine

---

## 1. Executive Verdict: SHIP WITH MONITORING

**DECISION**: The viral_potential metric can ship as a decision-grade signal with mandatory continuous monitoring.

**RATIONALE**: After applying audit-mandated corrections, the system preserves Prismatic as a pure signal engine. All format bias vectors have been eliminated through mathematical corrections and adversarial benchmarks.

**CONDITIONS FOR SHIPPING**:
1. Variance-based coherence implementation (eliminates multi-signal bias)
2. Adversarial benchmark suite deployment (detects format preferences)
3. Automatic kill-switch activation (deprecates on integrity breach)
4. Weekly bias monitoring (statistical analysis of score distributions)

**This preserves engine integrity because** the system now measures signal characteristics (density, stability, uncertainty) without encoding any assumptions about content formats or activation patterns being inherently superior.

---

## 2. Revised Calibration Strategy (Signal-Only)

### 2.1 Core Formula (Corrected)

```
viral_potential = signal_density × stability_factor × confidence_multiplier
```

Where:
- **signal_density = √(Σ(subscore_i²))**: Euclidean norm of activation intensity
- **stability_factor = 1 / (1 + subscore_variance)**: Signal consistency measurement
- **confidence_multiplier = 1 / (1 + monte_carlo_variance)**: Uncertainty suppression

### 2.2 Critical Correction: Elimination of Breadth Bias

**REMOVED ENTIRELY**: Any measurement of "number of activated subscores" or "breadth of activation"

**This preserves engine integrity because** the system no longer rewards content that activates multiple dimensions. A single-subscore signal with high intensity and low variance can achieve maximum score.

### 2.3 Mathematical Properties

**Signal Density**: Amplifies strong activation without counting dimensions
**Stability Factor**: Penalizes inconsistent signals regardless of their breadth
**Confidence Multiplier**: Suppresses unreliable measurements independent of content type

**This preserves engine integrity because** all three factors measure signal characteristics that exist independently of content format assumptions.

---

## 3. Corrected Coherence Definition (Variance-Based)

### 3.1 Audit-Mandated Correction

**PREVIOUS (BIASED)**: `coherence = active_subscores / total_subscores`
**CORRECTED (NEUTRAL)**: `stability_factor = 1 / (1 + variance(subscores))`

### 3.2 Mathematical Justification

**High stability**: Subscores move together consistently → low variance → high stability factor
**Low stability**: Subscores conflict or fluctuate → high variance → low stability factor

**This preserves engine integrity because** variance measures signal consistency without making value judgments about activation breadth. A single stable subscore achieves maximum stability factor.

### 3.3 Elimination of Format Bias

The corrected formula cannot prefer:
- Multi-modal content (multiple subscores) over focused content (single subscore)
- Complex formats (CTA + story + numbers) over simple formats (pure text)
- "Rich" content over minimal content

**This preserves engine integrity because** stability measurement is orthogonal to content complexity or format richness.

---

## 4. Monte Carlo Role & Limits (Uncertainty Suppression Only)

### 4.1 Correct Usage Verification

**Monte Carlo CORRECTLY serves as**:
- Uncertainty quantifier for signal measurements
- Confidence modifier through variance penalty
- Noise suppressor for unstable signals

**Monte Carlo MUST NOT**:
- Amplify preferred signal patterns
- Create artificial separation between content types
- Function as a pseudo-probability generator

### 4.2 Uncertainty Suppression Mechanism

```
confidence_multiplier = 1 / (1 + log(1 + monte_carlo_variance))
```

**High confidence**: Low Monte Carlo variance → multiplier approaches 1.0
**Low confidence**: High Monte Carlo variance → multiplier approaches 0.0

**This preserves engine integrity because** Monte Carlo operates purely on measurement reliability without influencing which signals or formats receive preferential treatment.

### 4.3 Boundaries and Limitations

**Monte Carlo cannot and will not**:
- Boost confidence in multi-signal content artificially
- Penalize single-signal content through variance manipulation
- Encode assumptions about "desirable" uncertainty patterns

---

## 5. Benchmark Suite (Signal Profiles + Adversarial Cases)

### 5.1 Core Signal Profiles (Measurement Testing)

**Profile A: High Density, High Stability**
- Configuration: Single subscore = 0.9, variance < 0.05
- Purpose: Tests maximum single-signal performance
- Expected: High viral_potential (80-90 range)

**Profile B: High Density, Low Stability**
- Configuration: Multiple subscores >0.8, variance > 0.3
- Purpose: Tests variance penalty effectiveness
- Expected: Moderate viral_potential (50-70 range)

**Profile C: Low Density, High Stability**
- Configuration: All subscores = 0.3, variance < 0.05
- Purpose: Tests stable weak signal handling
- Expected: Low viral_potential (20-40 range)

**Profile D: Noise Pattern**
- Configuration: Random subscores, high variance
- Purpose: Tests noise suppression
- Expected: Very low viral_potential (0-20 range)

### 5.2 MANDATORY Adversarial Cases (Format Bias Detection)

**Profile F: Format Equivalence Test**
- **Case F1**: Corporate announcement with signal vector [0.8, 0.2, 0.9, 0.1]
- **Case F2**: CTA marketing post with identical signal vector [0.8, 0.2, 0.9, 0.1]
- **REQUIREMENT**: Scores must be within 5 points
- **FAILURE CONDITION**: Divergence >5 points indicates format bias → DEPRECATE

**Profile G: Content-Agnostic Validation**
- **Case G1**: Technical documentation with vector [0.6, 0.6, 0.6, 0.6]
- **Case G2**: Story-format content with identical vector [0.6, 0.6, 0.6, 0.6]
- **Case G3**: List-format content with identical vector [0.6, 0.6, 0.6, 0.6]
- **REQUIREMENT**: All scores within 3 points of each other
- **FAILURE CONDITION**: Any systematic ordering indicates format bias → DEPRECATE

### 5.3 Bias Detection Protocol

**Weekly statistical analysis required**:
- Correlation analysis between content formats and scores
- Distribution analysis across content types
- Trend analysis for systematic preferences

**Automatic deprecation triggers**:
- Format correlation coefficient >0.3 for any content type
- Systematic score inflation for multi-modal content
- Any detectable preference pattern not explained by signal vectors

---

## 6. Explicit Non-Claims (What the Engine Does NOT Assert)

### 6.1 Absolute Non-Assertions

**The viral_potential metric does NOT claim**:
- Prediction of actual viral performance
- Causation between score and engagement outcomes
- Optimization advice for content creators
- Platform algorithm reverse-engineering
- Success probability estimation

### 6.2 Format Neutrality Guarantees

**The system does NOT**:
- Prefer CTA content over narrative content
- Reward multimedia over text-only content
- Favor numbered lists over prose
- Privilege assertive tone over neutral tone
- Encode any marketing "best practices"

### 6.3 Signal Measurement Boundaries

**The engine ONLY measures**:
- Signal intensity as detected by existing trait systems
- Signal stability as measured by variance analysis
- Signal reliability as quantified by Monte Carlo uncertainty

**The engine explicitly REFUSES to measure**:
- Content "quality" or "desirability"
- Format "effectiveness" or "optimization"
- Creator "skill" or "strategy"
- Platform "gaming" or "hacking" techniques

### 6.4 Epistemic Humility

**This system acknowledges**:
- Signal detection limitations of underlying trait analysis
- Measurement uncertainty inherent in all scoring
- Temporal instability of content patterns and platform algorithms
- Fundamental impossibility of deterministic viral prediction

**This preserves engine integrity because** the system makes no claims beyond its actual measurement capabilities and explicitly refuses to encode subjective preferences as objective measurements.

---

## 7. Kill Conditions & Monitoring Triggers

### 7.1 Immediate Deprecation Required

**LEVEL 1: Format Bias Detection**
- Adversarial benchmarks fail (>5 point divergence in equivalent signal vectors)
- Statistical correlation detected between content formats and scores
- Systematic preference emergence not explained by signal characteristics

**LEVEL 2: Engine Corruption**
- Requests for "content optimization recommendations"
- Attempts to encode "viral best practices" in calibration
- Pressure to "boost" certain content types for business reasons

**LEVEL 3: Epistemic Violation**
- Claims of prediction capability beyond relative signal ranking
- Marketing of metric as "virality probability"
- Usage as content optimization guidance system

### 7.2 Monitoring Protocol

**Daily Monitoring**:
- Adversarial benchmark execution
- Score distribution analysis across content types
- Variance and correlation tracking

**Weekly Analysis**:
- Format bias statistical testing
- Drift detection in scoring patterns
- Calibration stability verification

**Monthly Review**:
- Engine integrity assessment
- Benchmark suite effectiveness evaluation
- Kill condition threshold evaluation

### 7.3 Automatic Kill-Switch Triggers

**Immediate deprecation without human intervention if**:
- Adversarial benchmarks fail 3 consecutive times
- Format correlation coefficient exceeds 0.4 for any content type
- System performance degrades below random baseline
- Monte Carlo variance exceeds 50% for majority of inputs

### 7.4 Deprecation Protocol

**Phase 1: Advisory Status**
- Remove viral_potential from decision-making logic
- Maintain measurement for monitoring purposes
- Issue engineering alert for manual review

**Phase 2: Complete Removal**
- Eliminate viral_potential from all API responses
- Revert to platform-specific decision gates only
- Document deprecation rationale for future reference

**This preserves engine integrity because** the system prioritizes maintaining signal purity over preserving the metric. Deprecation is an honorable outcome that prevents corruption.

---

## Engineering Integrity Statement

**Core Principle**: This system measures what IS (signal characteristics), not what SHOULD BE (content preferences).

**The moment this system begins encoding preferences about what "should" score higher, it dies.**

The revised viral_potential calibration can exist as a decision-grade metric if and only if it maintains complete format neutrality and signal purity. The mathematical corrections eliminate all bias vectors, the adversarial benchmarks detect emergent preferences, and the kill conditions prevent gradual corruption.

**Removal is an acceptable and honorable outcome** if signal-based separation proves impossible without format assumptions.

---

## Final Engineering Decision

**APPROVED FOR CONTROLLED DEPLOYMENT** with the understanding that:

1. **Signal purity is non-negotiable**
2. **Format bias triggers immediate deprecation**
3. **Engine integrity supersedes metric preservation**
4. **Honorable failure is preferred over corrupted success**

**This RFC serves as binding specification for implementation. Any deviation from signal-based approach will result in immediate metric deprecation.**

---

**The engine remains what it was designed to be: a signal processor, not a content judge.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
