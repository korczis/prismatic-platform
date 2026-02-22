# Viral Potential Decision Layer - Engineering Specification

**Document Type**: CRITICAL ENGINEERING ARCHITECTURE DECISION
**Date**: 2026-01-18
**Project**: Prismatic/Sparkline Viral Potential Decision Layer
**Authority**: Supreme Command - Systems Engineering
**Status**: PRODUCTION SPECIFICATION

---

## 1. EXECUTIVE SUMMARY

The Prismatic viral potential engine correctly exhibits center clustering (0.47-0.55) due to semantic consistency and linear aggregation mathematics. This is **proper behavior**, not a defect. Users misinterpret ~50% scores as "broken" when they represent population baseline.

**Engineering Solution**: A deterministic Decision Layer that:
- Consumes engine outputs AS-IS (no modification)
- Adds contextual interpretation layer
- Produces actionable guidance without prediction claims
- Maintains complete epistemic integrity

**Key Achievement**: Transform neutral measurement signals into user value WITHOUT corrupting the engine's semantic consistency or introducing heuristics.

**Verdict**: Deploy Decision Layer as production solution. Engine remains pure measurement. Interpretation lives in separate layer.

---

## 2. ARCHITECTURAL DIAGRAM

```
┌─────────────────────────────────────────────────────────────────────┐
│                        USER REQUEST                                  │
└──────────────────────────────┬──────────────────────────────────────┘
                               ▼
┌─────────────────────────────────────────────────────────────────────┐
│                    PRISMATIC ENGINE (v1.3.0)                        │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │  MEASUREMENT LAYER (PURE SIGNAL DETECTION)                  │   │
│  │  • Trait Detection (25 modalities)                          │   │
│  │  • Subscore Calculation (4 dimensions)                      │   │
│  │  • Linear Aggregation → viral_potential                     │   │
│  │  • Monte Carlo Confidence Bounds                            │   │
│  │  • Counterfactual Generation                                │   │
│  └─────────────────────────────────────────────────────────────┘   │
│                                                                      │
│  OUTPUT: {                                                          │
│    viral_potential: 0.482,    // Center clustered                  │
│    confidence: 0.85,          // High confidence                   │
│    subscores: {...},          // Raw signals                       │
│    counterfactuals: [...]     // Improvement opportunities         │
│  }                                                                  │
└──────────────────────────────┬──────────────────────────────────────┘
                               ▼
┌─────────────────────────────────────────────────────────────────────┐
│                     DECISION LAYER (NEW)                            │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │  CONTEXTUAL INTERPRETATION                                  │   │
│  │  • Population Baseline Awareness (0.48 = normal)            │   │
│  │  • Platform-Specific Context                                │   │
│  │  • Counterfactual Prioritization                            │   │
│  │  • Uncertainty Quantification                               │   │
│  │  • Action Recommendation Engine                             │   │
│  └─────────────────────────────────────────────────────────────┘   │
│                                                                      │
│  RULES ENGINE (Deterministic):                                      │
│  - IF viral_potential ∈ [0.45, 0.55] → "Population Baseline"      │
│  - IF counterfactual.delta > 0.20 → "High-Impact Opportunity"      │
│  - IF confidence < 0.70 → "Low Confidence Warning"                 │
│  - IF platform_gate.failed → "Platform-Specific Barrier"           │
└──────────────────────────────┬──────────────────────────────────────┘
                               ▼
┌─────────────────────────────────────────────────────────────────────┐
│                      STRUCTURED OUTPUT                              │
│  1. Content Characterization                                        │
│  2. Baseline Context                                                │
│  3. Platform-Specific Baseline                                      │
│  4. Improvement Opportunities                                       │
│  5. Uncertainty Acknowledgment                                      │
│  6. Single Recommended Action                                       │
└─────────────────────────────────────────────────────────────────────┘
```

---

## 3. RATIONALE (With Document References)

### 3.1 Why Center Clustering is Correct

**Reference**: VIRAL_POTENTIAL_CALIBRATION_MASTER_REPORT.md, Lines 61-70

The engine uses linear weighted averaging:
```
viral_potential = (0.25 × cs) + (0.35 × ec) + (0.15 × et) + (0.25 × sa)
```

With subscores clustering around 0.45-0.55, mathematical regression to mean (~0.48) is **inevitable and correct**. The engine exhibits perfect semantic consistency - identical scores for semantically equivalent content.

**Evidence** (Master Report, Lines 458-491):
- ORIGINAL: 0.482 viral_potential
- VARIANT_A (paraphrase): 0.482 viral_potential
- Divergence: 0.000 (PERFECT stability)

### 3.2 Why V3 Calibration is Infeasible

**Reference**: V3_FEASIBILITY_ANALYSIS.md, Lines 138-142

"If engine produces **identical signals** for semantic equivalents, V3 calibration cannot create separation without introducing **artificial variance** that would compromise semantic consistency."

**Mathematical Impossibility**:
- Zero natural variance between semantic equivalents
- Cannot amplify what doesn't exist
- Any forced separation would break semantic consistency

### 3.3 Why Decision Logic Must Live Outside Engine

**Reference**: VIRAL_POTENTIAL_ENGINE_INTEGRITY_AUDIT.md, Lines 11-17

"The design avoids explicit content-format preferences and maintains engine/decision separation."

**Critical Principle**: The engine measures what IS, not what SHOULD BE. Value judgments, context, and recommendations belong in a separate interpretation layer.

**Reference**: PRISMATIC_ENGINE_SAFE_VIRAL_CALIBRATION.md, Lines 241-244

"Decision gates must remain primary authority with viral potential as enhancement."

### 3.4 Existing Counterfactual Infrastructure

**Reference**: VIRAL_POTENTIAL_CALIBRATION_MASTER_REPORT.md, Lines 514-537

Engine already provides counterfactual suggestions with confidence scores:
```json
{
  "change": "structure_bullet_points",
  "confidence": 0.86,
  "delta": 0.24,
  "explanation": "Convert to scannable bullet points could improve engagement by 24.0%"
}
```

Decision Layer leverages these WITHOUT modifying engine behavior.

---

## 4. DECISION LAYER SPECIFICATION

### 4.1 Input/Output Contract

**INPUT** (From Engine - Unchanged):
```typescript
interface EngineOutput {
  viral_potential: number;        // 0.0-1.0, often ~0.48
  confidence: number;              // 0.0-1.0, typically 0.85
  subscores: {
    content_shareability: number;
    emotional_contagion: number;
    engagement_triggers: number;
    social_amplification: number;
  };
  counterfactuals: Array<{
    change: string;
    confidence: number;
    delta: number;
    explanation: string;
  }>;
  platform_intelligence?: {
    platform: string;
    gates_passed: string[];
    gates_failed: string[];
  };
  warnings?: string[];
}
```

**OUTPUT** (Decision Layer Production):
```typescript
interface DecisionOutput {
  // Mandatory sections (all must be present)
  content_characterization: string;     // What signals were detected
  baseline_context: string;             // Population comparison
  platform_specific_baseline: string;   // Platform norms
  improvement_opportunities: string[];  // Prioritized counterfactuals
  uncertainty_acknowledgment: string;   // Epistemic honesty
  recommended_action: string;           // Single clear next step

  // Metadata for transparency
  _metadata: {
    viral_potential: number;
    interpretation_category: 'low' | 'baseline' | 'above_baseline';
    confidence_level: 'low' | 'moderate' | 'high';
    top_counterfactual?: object;
  };
}
```

### 4.2 Deterministic Rules (NOT LLM Vibes)

**Category Assignment (Deterministic Thresholds)**:
```python
def categorize_viral_potential(score: float) -> str:
    if score < 0.35:
        return "below_baseline"
    elif score < 0.45:
        return "approaching_baseline"
    elif score <= 0.55:
        return "baseline"
    elif score <= 0.65:
        return "slightly_above_baseline"
    else:
        return "above_baseline"
```

**Confidence Interpretation**:
```python
def interpret_confidence(confidence: float) -> str:
    if confidence < 0.70:
        return "low_confidence"
    elif confidence < 0.85:
        return "moderate_confidence"
    else:
        return "high_confidence"
```

**Counterfactual Prioritization**:
```python
def prioritize_counterfactuals(counterfactuals: list) -> list:
    # Sort by (confidence × delta) product
    return sorted(
        counterfactuals,
        key=lambda x: x['confidence'] * x['delta'],
        reverse=True
    )[:3]  # Top 3 only
```

### 4.3 Computed vs Narrated Elements

**COMPUTED** (Deterministic from data):
- Baseline category (thresholds)
- Confidence level (thresholds)
- Counterfactual ranking (confidence × delta)
- Platform gate status (boolean logic)
- Subscore dominance (max/min ratio)

**NARRATED** (Template-based, not computed):
- Content characterization text
- Baseline context explanation
- Platform-specific interpretation
- Uncertainty acknowledgment
- Action recommendation phrasing

**Template Example**:
```python
BASELINE_TEMPLATES = {
    "baseline": "This score sits at the POPULATION BASELINE. Most professional content scores between 45-55%, representing standard engagement patterns.",
    "below_baseline": "This score is BELOW the population baseline of 45-55%. This suggests limited viral characteristics relative to typical content.",
    "above_baseline": "This score is ABOVE the population baseline of 45-55%. This indicates stronger viral characteristics than typical content."
}
```

### 4.4 Confidence Usage

**Confidence affects TWO things only**:
1. **Uncertainty acknowledgment severity**
2. **Counterfactual recommendation strength**

**NOT used for**:
- Modifying viral_potential score
- Changing baseline categories
- Altering platform assessments

**Implementation**:
```python
def format_uncertainty(confidence: float, variance: float) -> str:
    if confidence < 0.70:
        return "HIGH UNCERTAINTY: Results should be considered preliminary. Multiple factors could not be reliably assessed."
    elif confidence < 0.85:
        return "MODERATE CONFIDENCE: Core patterns detected but some uncertainty remains in specific dimensions."
    else:
        return "The engine measures signal presence, not guaranteed outcomes. External factors significantly impact actual engagement."
```

---

## 5. EXAMPLE OUTPUTS

### 5.1 LinkedIn Post at 0.48 viral_potential (BASELINE)

```
CONTENT CHARACTERIZATION:
This content exhibits moderate viral characteristics (48.2%). Signal distribution
is balanced across shareability (50.1%), emotional resonance (44.5%), engagement
triggers (48.2%), and social amplification (51.4%).

BASELINE CONTEXT:
This score sits at the POPULATION BASELINE. Most professional content scores
between 45-55%, representing standard engagement patterns.

PLATFORM-SPECIFIC BASELINE (LinkedIn):
LinkedIn content typically scores 42-58% viral potential. Your 48.2% is TYPICAL
for the platform - not low-performing, but standard professional communication.

IMPROVEMENT OPPORTUNITIES:
• Counterfactual analysis suggests 24% improvement via bullet point structure
• Question-based headlines could lift engagement by 23%
• Power words could provide 27% boost

UNCERTAINTY ACKNOWLEDGMENT:
The engine measures signal presence, not guaranteed outcomes. Viral potential
represents detected characteristics, not predicted performance. External factors
(timing, audience, platform algorithms) significantly impact actual engagement.

RECOMMENDED ACTION:
OPTIMIZE STRUCTURE: Convert to scannable bullet points (highest confidence
improvement path at 24% delta with 86% confidence).
```

### 5.2 High-Scoring Content at 0.62 (ABOVE BASELINE)

```
CONTENT CHARACTERIZATION:
This content demonstrates above-average viral characteristics (62.0%). Strong
activation detected in emotional contagion (68.5%) and social amplification
(71.2%), with moderate shareability (55.3%) and engagement triggers (53.0%).

BASELINE CONTEXT:
This score is ABOVE the population baseline of 45-55%. Content in this range
shows stronger viral characteristics than 75% of analyzed content.

PLATFORM-SPECIFIC BASELINE (Twitter):
Twitter content with 62% viral potential exceeds platform median (48%). Your
content shows characteristics associated with higher engagement probability.

IMPROVEMENT OPPORTUNITIES:
• Hashtag optimization could add 18% reach (confidence: 82%)
• Thread structure might boost by 15% (confidence: 78%)
• Visual attachment could provide 12% lift (confidence: 74%)

UNCERTAINTY ACKNOWLEDGMENT:
Above-baseline scores indicate stronger signals but do not guarantee viral
success. Platform algorithms, timing, and audience receptivity remain critical
uncontrolled variables.

RECOMMENDED ACTION:
CAPITALIZE ON STRENGTH: Your emotional contagion signal is strong. Add 2-3
targeted hashtags to amplify existing momentum (18% improvement opportunity).
```

### 5.3 Below-Baseline Content at 0.38

```
CONTENT CHARACTERIZATION:
This content shows limited viral characteristics (38.0%). Weak signals across
shareability (35.2%), emotional contagion (32.8%), engagement triggers (38.5%),
and social amplification (41.4%).

BASELINE CONTEXT:
This score is BELOW the population baseline of 45-55%. This indicates fewer
viral characteristics than typical content in our analysis set.

PLATFORM-SPECIFIC BASELINE (Facebook):
Facebook content typically ranges 40-60% viral potential. Your 38.0% suggests
optimization opportunities exist for this platform's engagement patterns.

IMPROVEMENT OPPORTUNITIES:
• Emotional hook addition could improve by 35% (confidence: 88%)
• Call-to-action inclusion might add 28% (confidence: 85%)
• Question-based opening could lift by 26% (confidence: 83%)

UNCERTAINTY ACKNOWLEDGMENT:
LOW BASELINE WARNING: While signals are weak, this reflects current content
structure, not inherent value. Content importance and audience fit may override
viral mechanics.

RECOMMENDED ACTION:
STRENGTHEN EMOTIONAL HOOK: Add personal story or relatable scenario to opening
(highest impact opportunity at 35% improvement with 88% confidence).
```

---

## 6. EXPLICIT NO-GO LIST

### 6.1 FORBIDDEN Engine Modifications

❌ **NO rescaling of viral_potential scores**
- Current: 0.482 → Must remain: 0.482
- No exponential transforms, no percentile mapping, no range expansion

❌ **NO reweighting of subscores**
- Current weights: (0.25, 0.35, 0.15, 0.25) → UNCHANGED
- No dynamic weighting, no subscore suppression

❌ **NO heuristic injection**
- No "boost for video content"
- No "penalty for corporate language"
- No format-based adjustments

❌ **NO modification of counterfactuals**
- Engine suggestions used AS-IS
- No artificial inflation of deltas
- No invention of new opportunities

### 6.2 FORBIDDEN Interpretation Claims

❌ **NO prediction claims**
- Cannot say: "This will go viral"
- Cannot say: "Guaranteed to get X engagement"
- Cannot say: "Will definitely perform well"

❌ **NO causal claims**
- Cannot say: "High viral potential causes engagement"
- Cannot say: "Low score means failure"
- Cannot say: "Score determines outcome"

❌ **NO optimization guarantees**
- Cannot say: "Follow this to go viral"
- Cannot say: "Optimization ensures success"
- Cannot say: "Higher score = better content"

❌ **NO value judgments**
- Cannot say: "Your content is bad"
- Cannot say: "This is poorly written"
- Cannot say: "Low quality detected"

### 6.3 FORBIDDEN Implementation Patterns

❌ **NO machine learning in Decision Layer**
- Rules must be deterministic
- No neural networks for interpretation
- No learned parameters

❌ **NO score manufacturing**
- Cannot create new metrics
- Cannot combine scores in new ways
- Cannot generate synthetic signals

❌ **NO hidden logic**
- All rules must be explicit
- All thresholds documented
- All templates visible

---

## 7. VALIDATION FRAMEWORK

### 7.1 Minimal Benchmark Test

**Test Set**: 100 production API calls with known characteristics

**Categories to Validate**:
1. **Below Baseline** (0.30-0.44): 20 samples
2. **Population Baseline** (0.45-0.55): 40 samples
3. **Above Baseline** (0.56-0.70): 20 samples
4. **High Signal** (0.71+): 10 samples
5. **Low Signal** (<0.30): 10 samples

**Pass Criteria**:
- ✅ Category assignment correct for 95%+ samples
- ✅ Baseline context present in 100% of outputs
- ✅ Platform context present when platform data available
- ✅ Counterfactuals properly ranked by confidence × delta
- ✅ Uncertainty acknowledgment in 100% of outputs
- ✅ Single clear action in 100% of outputs

### 7.2 Failure Modes and Kill-Switch Criteria

**Kill Switch Triggers**:

1. **User Confusion Rate > 30%**
   - Metric: Support tickets mentioning "confused by interpretation"
   - Threshold: 30% of Decision Layer users
   - Action: Revert to raw scores only

2. **Interpretation Variance > 15%**
   - Metric: Same input produces different narratives
   - Threshold: 15% interpretation variance
   - Action: Review template logic

3. **Counterfactual Failure > 40%**
   - Metric: Suggested improvements decrease scores
   - Threshold: 40% negative outcomes
   - Action: Disable counterfactual section

4. **Platform Contradiction > 25%**
   - Metric: Platform context contradicts actual performance
   - Threshold: 25% contradiction rate
   - Action: Remove platform-specific sections

### 7.3 Iteration Approach (Without Touching Engine)

**Month 1: Baseline Calibration**
- Collect 10,000 production scores
- Map actual distribution (likely tight cluster)
- Adjust baseline thresholds based on reality
- NO ENGINE CHANGES

**Month 2: Counterfactual Validation**
- A/B test suggested improvements
- Measure actual delta vs predicted
- Adjust confidence scores in interpretation
- NO ENGINE CHANGES

**Month 3: Platform Baseline Mapping**
- Collect platform-specific distributions
- Build platform context database
- Enhance platform interpretation accuracy
- NO ENGINE CHANGES

**Month 6: Template Refinement**
- Analyze user feedback on clarity
- Refine narrative templates
- Improve action specificity
- NO ENGINE CHANGES

---

## 8. FINAL ENGINEERING VERDICT

### 8.1 Technical Assessment

**Engine Integrity**: ✅ PRESERVED
- No modifications to measurement layer
- Semantic consistency maintained
- Mathematical properties unchanged

**Value Creation**: ✅ ACHIEVED
- Users get context instead of confusion
- Baseline awareness prevents misinterpretation
- Counterfactuals provide improvement path

**Implementation Feasibility**: ✅ CONFIRMED
- Existing Decision Layer code (decision_layer.ex) provides foundation
- Deterministic rules straightforward to implement
- No complex ML required

### 8.2 Deployment Recommendation

**VERDICT: PRODUCTION DEPLOYMENT APPROVED**

The Decision Layer provides critical user value while maintaining absolute engine integrity. This architecture correctly separates measurement from interpretation.

### 8.3 Success Metrics

**Primary KPIs**:
- User confusion rate: Target < 10%
- Interpretation consistency: Target > 95%
- Action clarity score: Target > 90%

**Secondary KPIs**:
- Counterfactual validation rate: Target > 60% accuracy
- Platform baseline accuracy: Target > 80%
- User satisfaction: Target > 75%

### 8.4 Long-Term Vision

**Year 1**: Establish baseline understanding, validate counterfactuals
**Year 2**: Expand platform-specific intelligence, refine templates
**Year 3**: Consider auxiliary signals (NOT engine modification)

### 8.5 Philosophical Alignment

This solution exemplifies correct engineering philosophy:
- **Measure what IS** (engine) vs **Interpret what it MEANS** (decision layer)
- **Preserve truth** (semantic consistency) vs **Manufacture convenience** (artificial separation)
- **Acknowledge uncertainty** vs **Claim false precision**

---

## APPENDIX A: Implementation Checklist

### Immediate Actions (Day 1)
- [ ] Update decision_layer.ex with deterministic rules
- [ ] Implement category thresholds (0.35, 0.45, 0.55, 0.65)
- [ ] Create baseline context templates
- [ ] Add counterfactual ranking logic
- [ ] Implement uncertainty statements

### Validation Actions (Week 1)
- [ ] Run 100-sample benchmark test
- [ ] Validate category assignments
- [ ] Check interpretation consistency
- [ ] Verify no engine modifications

### Monitoring Setup (Week 2)
- [ ] Implement kill-switch criteria monitoring
- [ ] Set up user confusion tracking
- [ ] Create interpretation variance alerts
- [ ] Build counterfactual validation pipeline

### Documentation (Week 2)
- [ ] Update API documentation
- [ ] Create user interpretation guide
- [ ] Document all thresholds and rules
- [ ] Publish decision criteria

---

## APPENDIX B: Code Integration Points

### Existing Files to Modify
```
lib/sparkline/analysis/decision_layer.ex          # Core implementation
lib/sparkline/analysis/decision_interpreter.ex    # API integration
test/sparkline/analysis/decision_layer_test.exs   # Test coverage
```

### New Constants Required
```elixir
@baseline_thresholds %{
  below: 0.35,
  approaching: 0.45,
  baseline_max: 0.55,
  above: 0.65
}

@confidence_thresholds %{
  low: 0.70,
  moderate: 0.85
}

@counterfactual_limit 3
```

### API Response Structure
```elixir
%{
  "viral_potential" => 0.482,  # Unchanged from engine
  "decision_layer" => %{       # New addition
    "content_characterization" => "...",
    "baseline_context" => "...",
    "platform_specific_baseline" => "...",
    "improvement_opportunities" => [...],
    "uncertainty_acknowledgment" => "...",
    "recommended_action" => "..."
  }
}
```

---

**Document Status**: COMPLETE
**Engineering Authority**: Supreme Command
**Implementation**: APPROVED FOR PRODUCTION
**Engine Modification**: STRICTLY FORBIDDEN

*"The engine tells truth. The decision layer provides meaning. Never confuse the two."*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
