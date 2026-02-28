# Viral Potential Signal-Based Calibration RFC

**Status**: DESIGN PROPOSAL
**Classification**: INTERNAL ENGINE RFC
**Author**: Systems Engineering Review
**Date**: 2026-01-18
**System**: Prismatic/Sparkline Cognitive Scoring Engine
**Target**: Engineering Review → Production Decision

---

## 1. Current Engine Fit Assessment

### 1.1 Existing Capabilities Supporting Non-Mean Scoring

**The Prismatic engine possesses strong foundations for meaningful separation:**

- **Multi-dimensional signal space**: 4 subscores (content_shareability, emotional_contagion, engagement_triggers, social_amplification) combined with 25 trait activations create high-dimensional scoring space
- **Monte Carlo variance tracking**: Already quantifies confidence and stability per input through deterministic simulations
- **Boolean gate separation**: viral_detection gate correctly separates threshold-crossing from continuous potential measurement
- **Deterministic execution**: Fixed seeds ensure reproducible calibration testing and debugging

**Current observed signal ranges:**
```
content_shareability: 0.457
emotional_contagion: 0.435
engagement_triggers: 0.463
social_amplification: 0.536
final viral_potential: 0.47
```

### 1.2 Collapse Points Identified

**Current implementation suffers mean collapse at these specific points:**

1. **Linear averaging with uniform weights**: `viral_potential = 0.25×cs + 0.35×ec + 0.15×et + 0.25×sa` guarantees central tendency regardless of input variation
2. **Uniform variance treatment**: Monte Carlo analysis treats all inputs as equally uncertain, missing signal stability patterns
3. **Missing cross-subscore coherence**: No measurement of whether subscores activate synergistically or create conflicting signals
4. **Flat variance penalty**: Uncertainty bounds exist but don't differentially suppress noisy vs stable signals

**Critical observation**: Subscores show 0.101 range (0.435-0.536) but linear aggregation compresses this to ~0.47 final score.

---

## 2. Calibration Strategy (ENGINE-SAFE)

### 2.1 Signal Density Approach

**Replace linear averaging with activation density scoring:**

```
viral_potential = signal_density × coherence_factor × confidence_multiplier
```

Where:
- **signal_density = √(Σ(subscore_i²))**: Euclidean norm rewards strong multi-signal activation over weak uniform activation
- **coherence_factor = active_subscores / total_subscores**: Rewards breadth of activation
- **confidence_multiplier = 1 / (1 + variance_penalty)**: Suppresses unstable signals

**This is ENGINE-SAFE because:**
- No format assumptions or content-type preferences
- Only measures signals that ARE activated by existing trait detection
- Variance naturally suppresses unstable/noisy inputs without manual thresholds
- Maintains deterministic behavior with existing Monte Carlo infrastructure

### 2.2 Cross-Subscore Coherence Measurement

**Introduce coherence without content bias:**

```
coherence_score = correlation_coefficient(subscores) × (active_count / total_count)
```

Where:
- **correlation_coefficient**: Measures whether subscores move together (stable signal) or oppose (conflicted signal)
- **active_count / total_count**: Breadth penalty - single activated subscore has lower coherence than multiple

**Example scenarios:**
- High coherence: All subscores >0.7 and positively correlated
- Medium coherence: 2-3 subscores active with some correlation
- Low coherence: Single subscore spike or negative correlation between subscores

### 2.3 Variance-Based Confidence Weighting

**Transform Monte Carlo variance into scoring factor:**

```
confidence_multiplier = 1 / (1 + log(1 + normalized_variance × signal_strength))
```

This creates:
- **High penalty** for single-spike noisy signals (high variance + low signal strength)
- **Low penalty** for stable multi-subscore activation (low variance + high signal strength)
- **Natural separation** between consistent and volatile inputs without manual thresholds

---

## 3. Role of Monte Carlo & Uncertainty

### 3.1 Variance as Natural Signal Suppressor

**Current problem**: Monte Carlo produces confidence intervals but doesn't influence final scoring.

**Proposed solution**: Use variance to naturally suppress unreliable signals:

- **Stable multi-signal content**: Multiple activated subscores → lower relative variance → higher confidence multiplier → score amplification
- **Noisy single-spike content**: Single activated subscore → higher relative variance → lower confidence multiplier → score suppression
- **Consistent trait activation**: Repeated trait patterns → tighter Monte Carlo bounds → higher confidence

### 3.2 Stability Premium Without Format Bias

Stable multi-signal content naturally separates because:
- Multiple activated subscores mathematically reduce overall variance
- Cross-subscore correlation indicates coherent underlying signal
- Consistent trait activation creates tighter uncertainty bounds

**Result**: High-confidence scores rise, noisy scores sink, purely through signal mathematics.

---

## 4. Decision Layer Proposal

### 4.1 Post-Calibration Interpretation

**viral_potential becomes a relative signal strength ranking, NOT a probability:**

| Range | Interpretation | Signal Characteristics |
|-------|----------------|----------------------|
| 80-100 | Exceptional signal strength | Multi-subscore activation + low variance + high coherence |
| 60-80 | Strong activation | Solid activation with moderate stability |
| 40-60 | Mixed signals | Conflicted signals or moderate uncertainty |
| 0-40 | Weak activation | Minimal activation or extreme variance |

### 4.2 Platform-Specific Gate Integration

**Maintain existing boolean gates but adjust thresholds based on signal strength:**

- **Twitter**: `viral_potential > 70 AND viral_detection = true`
- **LinkedIn**: `viral_potential > 60 AND platform_score > threshold`
- **Facebook**: `viral_potential > 65 AND emotional_contagion > threshold`

**Critical**: Platform gates remain primary authority, viral_potential provides additional discrimination.

### 4.3 Explanation Layer

**Never claim causation or prediction:**
- ✅ "Strong signal activation detected across multiple dimensions"
- ✅ "Consistent trait patterns with low uncertainty"
- ❌ "This content will go viral"
- ❌ "Use more numbers for better performance"

---

## 5. Benchmark Design (MANDATORY)

### 5.1 Signal Profile Test Cases

**Define benchmarks as pure signal configurations, not content types:**

**Profile A: Multi-Signal Coherent**
- Configuration: All 4 subscores > 0.7, correlation > 0.6
- Variance: < 0.1 (stable signal)
- Expected: viral_potential > 85
- Reasoning: Strong, coherent, stable signal should rank highest

**Profile B: Single-Signal Spike**
- Configuration: 1 subscore = 0.95, others < 0.3
- Variance: > 0.3 (unstable signal)
- Expected: viral_potential < 50
- Reasoning: Noisy single-dimension signal should be suppressed

**Profile C: Uniform Medium**
- Configuration: All subscores = 0.5, moderate correlation
- Variance: 0.15 (medium stability)
- Expected: viral_potential 55-65
- Reasoning: Consistent but unremarkable activation

**Profile D: Conflicted High**
- Configuration: 2 subscores > 0.8, 2 subscores < 0.2
- Variance: 0.20 (conflicted signal)
- Expected: viral_potential 60-70
- Reasoning: High activation but poor coherence

**Profile E: Anti-Signal (Control)**
- Configuration: Artificially low across all dimensions
- Variance: Very low (consistent weak signal)
- Expected: viral_potential < 30
- Reasoning: Weak but stable signal should rank low but above noise

### 5.2 Validation Criteria

**Calibration PASSES if:**
1. **Separation**: Profile A > Profile B by at least 30 points
2. **Coherence reward**: Profile A > Profile D (coherent beats conflicted)
3. **Stability reward**: Profile C > Profile B (stable beats noisy)
4. **Signal detection**: Profile C > Profile E (medium beats weak)
5. **No format bias**: All separations emerge from signal mathematics alone

### 5.3 Failure Conditions

**Calibration MUST BE REJECTED if:**
- Cannot achieve 30-point separation without format assumptions
- Variance penalty creates inverse rankings (noisy signals score higher than stable)
- Any hardcoded "boost" for specific content patterns required to pass tests
- Subscores prove to be effectively identical (no true dimensionality)

---

## 6. Kill Conditions

**The viral_potential metric should be deprecated entirely if:**

### 6.1 Mathematical Failure
- **Insufficient signal separation**: Cannot achieve meaningful ranking from signal density alone
- **Variance overwhelming signal**: Monte Carlo uncertainty exceeds 40% for majority of production inputs
- **Subscores non-independent**: Factor analysis reveals < 2 true independent dimensions in scoring

### 6.2 Architectural Incompatibility
- **Platform gates sufficient**: Boolean viral_detection alone provides adequate decision support
- **Integration conflicts**: Metric contradicts existing platform-specific decision gates >30% of time
- **Performance degradation**: Calibration requires >100ms additional computation time

### 6.3 Epistemic Corruption Risk
- **Format bias emergence**: Any systematic preference for content formats detected
- **Heuristic pressure**: Team requests to "boost CTA content" or similar non-signal adjustments
- **Prediction conflation**: Users interpreting scores as success probabilities despite documentation

---

## 7. Explicit Non-Claims

### 7.1 What This Engine Intentionally Does NOT Assert

- **NOT a virality predictor**: Does not claim "this will go viral" or provide success probabilities
- **NOT format advice**: Does not imply "use CTAs" or "add numbers" for better scores
- **NOT a success metric**: Score measures signal strength, not guaranteed engagement
- **NOT platform-optimized**: Same engine logic across all platforms, no platform favoritism
- **NOT human intuition**: Will not match "viral gut feeling" (this is by design)

### 7.2 Honest Technical Limitations

**This calibration approach:**
- Only ranks RELATIVE signal strength within comparison sets
- Cannot overcome fundamentally poor input signal quality
- Requires minimum signal variance to produce meaningful rankings
- May produce counter-intuitive results when human "viral intuition" conflicts with measured signals

### 7.3 Epistemic Boundaries

**We explicitly refuse to encode:**
- Marketing "best practices" or content format preferences
- Platform algorithm reverse-engineering attempts
- Human bias about what "should" be viral
- Success guarantees or causal claims about engagement

---

## 8. Implementation Recommendation

### 8.1 Phased Rollout Strategy

**Phase 1: Benchmark Development (Week 1)**
- Implement signal profiles A-E as test cases
- Run calibration mathematics against test cases
- Validate 30+ point separation without content labels

**Phase 2: Production Testing (Week 2)**
- Deploy in shadow mode alongside existing system
- Compare rankings on 1000+ production inputs
- Monitor for format bias or systematic skews

**Phase 3: Decision Integration (Week 3)**
- If benchmarks pass: Deploy with clear non-prediction documentation
- If benchmarks fail: **DEPRECATE** viral_potential rather than add heuristics
- Maintain existing platform gates as primary decision mechanism

### 8.2 Success Criteria for Production

**Deploy if:**
- Benchmark separation achieved without format assumptions
- No systematic bias toward content types detected
- Platform gate integration maintains decision quality
- Engineering team confident in signal mathematics

**Deprecate if:**
- Meaningful separation requires content heuristics
- Variance penalty creates unstable rankings
- Integration degrades existing platform decision quality

---

## 9. Critical Engineering Review

### 9.1 Integrity Verification Checklist

✅ **Uses only existing computed signals** (traits, subscores, Monte Carlo)
✅ **Avoids all format/content assumptions** (no CTA preferences, etc.)
✅ **Lets separation emerge from signal mathematics** (density, coherence, variance)
✅ **Accepts metric deprecation over epistemic corruption** (kill conditions defined)
✅ **Maintains deterministic behavior** (existing Monte Carlo infrastructure)
✅ **Preserves platform gate authority** (viral_potential as enhancement, not replacement)

### 9.2 Skeptical Engineer Questions

**Q: "How do we know this won't just encode new biases?"**
A: Benchmark suite designed around signal profiles, not content types. Any bias must emerge from measurable trait activations.

**Q: "What if separation still fails after calibration?"**
A: Explicit kill conditions defined. We deprecate the metric rather than add heuristics.

**Q: "How is this different from just weighting subscores differently?"**
A: Uses signal density (Euclidean norm) + coherence + variance penalty instead of linear averaging. Mathematics rewards multi-signal stability over single-signal spikes.

**Q: "Won't users still interpret this as a prediction?"**
A: Documentation emphasizes relative ranking, not probabilities. No causal claims. Platform gates remain decision authority.

---

## Final Engineering Verdict

**RECOMMENDATION: PROCEED WITH STRICT MONITORING**

This design maintains engine integrity by:
- Using only existing signal infrastructure
- Refusing content format assumptions
- Accepting metric failure over epistemic corruption
- Preserving deterministic and auditable behavior

**The engine remains a pure signal processor, not a content judge.**

**If signal-based separation fails, we deprecate viral_potential entirely rather than compromise Prismatic's epistemic integrity.**

---

**This RFC serves as binding technical specification for viral_potential calibration. No deviations from signal-based approach will be accepted.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
