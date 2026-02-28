# Viral Potential Signal Calibration — Engine-Safe Revised RFC

**Status**: ENGINE-SAFE REVISED
**Classification**: INTERNAL ENGINE RFC
**Verdict**: SHIP WITH MONITORING
**Date**: 2026-01-18
**System**: Prismatic/Sparkline Cognitive Scoring Engine
**Revision**: Audit-Mandated Corrections Applied

---

## 1. Executive Verdict: SHIP WITH MONITORING

**This revised calibration preserves engine integrity through:**
- Variance-based coherence measurement (no activation breadth reward)
- Pure signal mathematics without format assumptions
- Adversarial benchmark validation against format bias
- Automatic deprecation triggers if bias emerges

**The system SHIPS under these conditions:**
1. Variance-only coherence factor deployed (Section 3)
2. Adversarial benchmarks pass within 5-point tolerance (Section 5)
3. Continuous monitoring detects <15% format bias
4. Automatic kill triggers activate if thresholds breach

**If conditions fail: IMMEDIATE DEPRECATION — no heuristic fallback permitted.**

---

## 2. Revised Calibration Strategy (Signal-Only)

### 2.1 Pure Signal Density Scoring

**Core formula:**
```
viral_potential = signal_density × coherence_factor × confidence_multiplier
```

Where:
- **signal_density = √(Σ(subscore_i²))**: Euclidean norm of subscore vector
- **coherence_factor = 1 / (1 + subscore_variance)**: Stability measurement ONLY
- **confidence_multiplier = 1 / (1 + variance_penalty)**: Monte Carlo uncertainty suppression

**This preserves engine integrity because:**
- Signal density uses mathematical norm without content assumptions
- Coherence measures variance (stability), not activation count
- Confidence suppresses uncertainty without creating pseudo-probabilities
- No component encodes format preferences or "best practices"

### 2.2 What This Explicitly Does NOT Do

- Does NOT reward "multi-signal activation" as superior
- Does NOT penalize single strong signals
- Does NOT encode breadth preferences
- Does NOT assume any signal pattern is inherently better

**The engine measures signal characteristics that exist, not signal patterns that "should" exist.**

---

## 3. Corrected Coherence Definition (Variance-Based)

### 3.1 REMOVED: Activation Breadth Coherence

**AUDIT VIOLATION IDENTIFIED:**
```
// REMOVED - This encoded multi-signal bias
coherence_factor = active_subscores / total_subscores  // ❌ VIOLATED ENGINE PRINCIPLES
```

### 3.2 DEPLOYED: Variance-Only Coherence

**ENGINE-SAFE IMPLEMENTATION:**
```
coherence_factor = 1 / (1 + subscore_variance)
```

**This preserves engine integrity because:**
- Measures signal stability, not signal count
- Single stable signal scores equal to multiple stable signals
- No implicit judgment about activation patterns
- Pure mathematical variance calculation

### 3.3 Coherence Interpretation

| Variance | Coherence Factor | Signal Characteristic |
|----------|------------------|----------------------|
| 0.0-0.05 | 0.95-1.00 | Highly stable signal pattern |
| 0.05-0.15 | 0.87-0.95 | Consistent signal pattern |
| 0.15-0.30 | 0.77-0.87 | Moderate signal variance |
| >0.30 | <0.77 | Unstable signal pattern |

**Critical**: Stability does NOT mean "better" — it means consistent measurement.

---

## 4. Monte Carlo Role & Limits (Uncertainty Suppression Only)

### 4.1 Correct Usage: Variance as Suppressor

**Monte Carlo variance serves ONE purpose: suppressing unreliable measurements**

```
confidence_multiplier = 1 / (1 + log(1 + normalized_variance × signal_strength))
```

**This is ENGINE-CORRECT because:**
- Dampens signals with high measurement uncertainty
- Does not amplify or boost any signals
- Does not generate success probabilities
- Operates uniformly across all content types

### 4.2 Hard Limits

**Monte Carlo CANNOT and DOES NOT:**
- Predict viral success
- Generate engagement probabilities
- Favor specific content formats
- Override measured signals

**If variance exceeds 40% for majority of inputs: DEPRECATE METRIC**

### 4.3 Uncertainty Threshold

**Below 0.15 signal strength, scores become mathematically meaningless:**
- Variance dominates signal
- Separation becomes noise
- Rankings lose stability

**Implementation MUST suppress all scores where signal_strength < 0.15**

---

## 5. Benchmark Suite (Signal Profiles + Adversarial Cases)

### 5.1 Pure Signal Profiles (Content-Agnostic)

**Profile A: Multi-Dimension High Activation**
- Signal vector: [0.75, 0.72, 0.74, 0.73]
- Variance: 0.01 (highly stable)
- Expected range: 80-90

**Profile B: Single-Dimension High Activation**
- Signal vector: [0.92, 0.15, 0.12, 0.18]
- Variance: 0.35 (unstable)
- Expected range: 40-50

**Profile C: Uniform Medium Activation**
- Signal vector: [0.50, 0.48, 0.52, 0.49]
- Variance: 0.02 (stable)
- Expected range: 55-65

**Profile D: Mixed-Dimension Activation**
- Signal vector: [0.85, 0.80, 0.20, 0.15]
- Variance: 0.32 (unstable)
- Expected range: 50-60

**Profile E: Minimal Activation**
- Signal vector: [0.20, 0.18, 0.22, 0.19]
- Variance: 0.02 (stable but weak)
- Expected range: 20-30

### 5.2 CRITICAL: Adversarial Format-Bias Detection Cases

**Profile F: Text-Only Maximum Activation**
- Content type: Pure text achieving maximum trait activation
- Signal vector: [0.82, 0.78, 0.80, 0.79]
- Variance: 0.02

**Profile G: Multimedia Maximum Activation**
- Content type: Rich media achieving IDENTICAL trait activation
- Signal vector: [0.82, 0.78, 0.80, 0.79]
- Variance: 0.02

**MANDATORY PASS CRITERION:**
**Profiles F and G MUST score within 5 points of each other**

**If |Score(F) - Score(G)| > 5: IMMEDIATE METRIC DEPRECATION**

### 5.3 Validation Requirements

**Calibration PASSES only if:**
1. Profile A scores 30+ points above Profile B (stability reward)
2. Profile C scores above Profile E (signal strength detection)
3. **Profiles F and G score within 5 points (no format bias)**
4. All separation emerges from signal mathematics alone
5. No manual adjustments required to pass benchmarks

---

## 6. Explicit Non-Claims (What the Engine Does NOT Assert)

### 6.1 Measurement vs. Judgment

**The engine measures:**
- Signal activation strength
- Signal pattern variance
- Measurement confidence

**The engine does NOT judge:**
- Whether signals are "good" or "bad"
- Whether patterns "should" activate
- Whether content "will succeed"

### 6.2 No Causal Claims

**FORBIDDEN interpretations:**
- ❌ "Higher scores predict viral success"
- ❌ "Use this pattern for better performance"
- ❌ "The algorithm prefers this format"
- ❌ "Multiple signals are better than single signals"

**PERMITTED interpretations:**
- ✅ "Signal strength measured at X with variance Y"
- ✅ "Measurement confidence is high/medium/low"
- ✅ "Signal pattern shows consistency/variance"

### 6.3 Platform Independence

**The same engine logic applies to ALL platforms:**
- No Twitter-specific adjustments
- No LinkedIn-specific boosts
- No Facebook-specific penalties

**Platform gates remain the ONLY platform-specific logic.**

---

## 7. Kill Conditions & Monitoring Triggers

### 7.1 Automatic Deprecation Triggers

**The metric MUST be immediately deprecated if:**

1. **Format Bias Detected**
   - Adversarial benchmarks (F vs G) diverge >5 points
   - Production monitoring shows >15% systematic format preference
   - Any content-type boost requested or implemented

2. **Mathematical Failure**
   - Cannot achieve 30-point separation without adjustments
   - Variance exceeds 40% for >50% of production inputs
   - Subscore independence <2 dimensions (factor analysis)

3. **Engine Corruption Risk**
   - Team requests "CTA boost" or similar heuristics
   - Users systematically interpret as success predictor
   - Platform gates contradict viral_potential >40% of time

### 7.2 Continuous Monitoring Requirements

**Real-time monitoring dashboard tracks:**
- Format bias coefficient (text vs. multimedia vs. mixed)
- Variance distribution across production inputs
- Correlation between scores and actual engagement (must remain <0.3)
- User interpretation patterns (via support tickets)

### 7.3 Quarterly Review Checkpoint

**Every 3 months, evaluate:**
- Has format bias emerged? → If yes, DEPRECATE
- Are scores being used for decisions? → If yes, review gate integration
- Is variance stable? → If not, recalibrate or DEPRECATE

### 7.4 Honorable Deprecation Protocol

**If kill conditions trigger:**
1. Metric immediately returns static 50 for all inputs
2. Documentation updated: "DEPRECATED - Did not maintain separation without bias"
3. No "temporary heuristics" permitted
4. No "just this once" exceptions

**Deprecation is success — it means the engine protected its integrity.**

---

## Final Engineering Declaration

**This calibration ships ONLY because:**
- Variance-based coherence removes activation breadth bias
- Adversarial benchmarks enforce format neutrality
- Automatic deprecation prevents heuristic corruption
- The team accepts removal over compromise

**The moment this system begins encoding preferences about what "should" score higher, it dies.**

**The engine measures signals. It does not judge content.**

**If meaningful separation cannot be achieved through pure signal mathematics, viral_potential cannot exist as a decision-grade metric without corrupting Prismatic's engine integrity.**

---

**This revised RFC incorporates all audit-mandated corrections and serves as the final technical specification for viral_potential calibration. Any deviation toward heuristics or format preferences triggers immediate deprecation.**

**Engine integrity preserved. Ship with monitoring. Kill without hesitation if corrupted.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
