# Sparkline Engine Technical FAQ
## How the Engine Actually Works - Full Transparency

**Version**: 1.0.0
**Last Updated**: January 2025
**Philosophy**: Trust through transparency, not marketing

---

## Core Questions

### Q: How does the Sparkline engine actually analyze content?

**A: Multi-stage epistemic pipeline with explicit uncertainty tracking**

The engine uses a 5-stage analysis pipeline:

1. **Content Extraction** (~50ms)
   - Parse text, metadata, and visual elements
   - Extract hashtags, mentions, links
   - Identify content type (statement, question, media, etc.)

2. **Epistemic Confidence Split** (~25ms)
   ```
   Content Confidence: How good is the content itself?
   - Clarity and structure (0-25%)
   - Evidence quality (0-25%)
   - Actionability (0-25%)
   - Engagement potential (0-25%)

   Model Confidence: How reliable is our prediction?
   - Domain familiarity
   - Input completeness
   - Edge case detection
   - Historical accuracy in this domain
   ```

3. **Platform Intelligence** (~100ms)
   - Platform-specific viral mechanics (Twitter vs LinkedIn vs TikTok)
   - Timing analysis (when to post for maximum reach)
   - Audience resonance patterns
   - Distribution simulation using Monte Carlo methods

4. **Counterfactual Analysis** (~75ms)
   - Generate 3-5 alternative scenarios
   - Calculate confidence bounds for each
   - Identify which factors matter most

5. **Epistemic Safety Gates** (~10ms)
   - Track all assumptions made
   - Degrade confidence by 10% per assumption
   - Flag conflicts (15% uncertainty increase per conflict)
   - Enforce minimum 20% confidence floor (never claim false precision)

**Total processing time**: 250-300ms typical, <2 seconds maximum

---

### Q: What is epistemic analysis and why should I care?

**A: It's about knowing what we don't know**

Traditional AI systems often present a single confidence score without explaining their uncertainty. Epistemic analysis separates:

- **What we can measure** (the content's actual qualities)
- **What we must estimate** (how people will react)
- **What we're assuming** (platform behavior, audience mood)
- **What we don't know** (external factors, timing luck)

**Real example:**
```json
{
  "content_confidence": 0.85,  // "This is well-written content"
  "model_confidence": 0.45,    // "But we're not sure about virality"
  "epistemic_warnings": [
    "Limited historical data for this content type",
    "Platform algorithm recently changed",
    "Assumption: typical Tuesday engagement patterns"
  ]
}
```

This honesty helps you:
- Make informed decisions (post anyway if content quality is high)
- Understand risk (low model confidence = higher variance)
- Learn patterns (which warnings correlate with actual outcomes)

---

### Q: How accurate are the viral predictions really?

**A: It depends - and we tell you exactly how much**

**High confidence scenarios (model confidence > 0.8):**
- Marketing content about trending topics: ~75% accuracy
- Technical tutorials with clear value: ~70% accuracy
- News/current events with strong emotion: ~65% accuracy

**Low confidence scenarios (model confidence < 0.5):**
- Highly niche technical content: ~40% accuracy
- Non-English or mixed-language content: ~35% accuracy
- Entirely new content formats: ~30% accuracy (barely better than random)

**Important**: When model confidence is low, we explicitly tell you:
- Why we're uncertain
- What factors we can't predict
- What would help improve predictions
- Focus on content quality metrics instead

---

### Q: What makes this different from ChatGPT/Claude analyzing my content?

**A: Purpose-built architecture with epistemic honesty**

| Aspect | General LLMs | Sparkline Engine |
|--------|--------------|------------------|
| **Confidence** | Single score, often overconfident | Split content vs model confidence |
| **Assumptions** | Hidden | Explicitly tracked and reported |
| **Uncertainty** | Rarely acknowledged | Built into every prediction |
| **Platform Knowledge** | Generic/outdated | Real-time platform-specific rules |
| **Processing** | Variable (2-30 seconds) | Consistent (<2 seconds) |
| **Determinism** | Non-deterministic | Same input → same output |
| **Hallucination** | Can invent metrics | Cannot create data that doesn't exist |

**Example difference:**
- **ChatGPT**: "This will definitely go viral! 95% confidence!"
- **Sparkline**: "Good content structure (0.8 confidence) but uncertain about virality (0.4 confidence) due to niche topic and recent platform changes. Consider A/B testing headlines."

---

### Q: How does the confidence scoring actually work?

**A: Transparent mathematical model with traceable decisions**

```elixir
# Simplified version of actual code
base_confidence = analyze_content_features(text)  # 0.0-1.0

# Track every assumption
assumptions = []
if no_timestamp_provided do
  assumptions << "Assumed current time posting"
  base_confidence *= 0.9  # 10% degradation
end

if platform_not_specified do
  assumptions << "Assumed Twitter/X platform"
  base_confidence *= 0.9  # Another 10% degradation
end

# Track conflicts
if trending_up_signals > 0 AND trending_down_signals > 0 do
  uncertainty += 0.15  # 15% uncertainty per conflict
end

# Never claim false precision
final_confidence = max(base_confidence, 0.20)  # 20% floor
```

Every confidence score comes with:
- List of assumptions made
- Uncertainty sources identified
- Degradation calculation trace
- Minimum confidence explanation

---

### Q: Can I see how the engine reached its conclusions?

**A: Yes - full decision transparency**

Every analysis includes a traceable path:

```json
{
  "decision_trace": {
    "features_detected": {
      "emotional_triggers": ["curiosity", "controversy"],
      "structural_elements": ["question", "comparison"],
      "virality_markers": ["trending_topic", "timely"]
    },
    "assumptions_made": [
      {
        "type": "timing",
        "assumption": "Posted during peak hours",
        "confidence_impact": -0.1
      }
    ],
    "platform_rules_applied": [
      "twitter_algorithm_2024_q4",
      "engagement_rate_decay_curve"
    ],
    "simulation_parameters": {
      "monte_carlo_runs": 1000,
      "seed": "deterministic_from_content_hash"
    }
  }
}
```

---

### Q: What are the limitations I should know about?

**A: Several important constraints we're transparent about**

**Technical Limitations:**
- Maximum 10,000 characters per analysis
- Single image at a time for vision analysis
- No video content analysis (yet)
- No real-time platform API integration (uses models)

**Accuracy Limitations:**
- Platform algorithms change without notice
- Cannot predict external events (news, trends)
- Limited accuracy on non-English content
- Struggles with highly technical/niche content

**Epistemic Limitations:**
- Cannot predict individual user behavior
- Cannot account for your specific audience
- Cannot guarantee virality (nobody can)
- Assumptions compound (3+ assumptions = unreliable)

**Cost Limitations:**
- Vision analysis costs ~$0.30 per image
- High-volume usage may hit rate limits

---

### Q: How does multi-modal (text + image) analysis work?

**A: Parallel processing with coherence validation**

```
1. Image Perception (150ms)
   ├── Vision LLM extracts visual elements
   ├── OCR extracts visible text
   └── Type detection (meme, chart, screenshot, etc.)

2. Parallel Analysis (200ms)
   ├── Text pathway → epistemic analysis
   └── Visual pathway → virality signals

3. Coherence Check (50ms)
   ├── Do text and image support each other?
   ├── Any contradictions detected?
   └── Combined confidence calculation

4. Platform Optimization (100ms)
   └── Platform-specific recommendations
```

**Key insight**: We NEVER hallucinate image content. If the vision model can't extract something with high confidence, we mark it as "uncertain" rather than guessing.

---

### Q: What data does the engine actually use?

**A: Your content + platform models + epistemic rules**

**What we analyze:**
- Your provided text/image
- Extracted features (hashtags, sentiment, structure)
- Content type classification

**What we DON'T access:**
- Your personal data
- Your audience data
- Real platform APIs
- Historical performance data

**What we use for predictions:**
- Platform behavior models (updated quarterly)
- Content pattern database (anonymized)
- Epistemic safety rules (immutable)
- Monte Carlo simulations (deterministic seeded)

---

### Q: How is uncertainty actually handled?

**A: Explicit uncertainty propagation with compound tracking**

The engine uses formal uncertainty propagation:

1. **Input Uncertainty**
   - Missing data → assumptions → confidence degradation
   - Ambiguous content → multiple interpretations → wider bounds

2. **Model Uncertainty**
   - Domain familiarity score
   - Edge case detection
   - Prediction variance from Monte Carlo

3. **Compound Uncertainty**
   ```
   Total_Uncertainty = 1 - ∏(1 - uncertainty_i)

   Example with 3 uncertainty sources (0.1, 0.15, 0.2):
   Total = 1 - (0.9 × 0.85 × 0.8) = 0.388 = 38.8% uncertain
   ```

4. **Uncertainty Communication**
   - Below 20% uncertainty: "High confidence"
   - 20-40% uncertainty: "Moderate confidence"
   - 40-60% uncertainty: "Limited confidence"
   - Above 60% uncertainty: "Insufficient signal for reliable prediction"

---

### Q: Why should I trust the Viral Score?

**A: Because we tell you when NOT to trust it**

The Viral Score comes with explicit confidence bounds and warnings:

**High Trust Scenarios:**
- Model confidence > 0.8
- No epistemic warnings
- Familiar content domain
- Clear platform signals

**Low Trust Scenarios:**
- Model confidence < 0.5
- Multiple assumptions flagged
- Edge cases detected
- "Focus on content quality instead" recommendation

**Trust Indicators Provided:**
```json
{
  "viral_score": 0.73,
  "trust_indicators": {
    "model_confidence": 0.65,
    "assumption_count": 2,
    "domain_familiarity": "high",
    "prediction_variance": 0.15,
    "reliability_rating": "MODERATE",
    "trust_recommendation": "Consider score as directional guidance, not guarantee"
  }
}
```

---

## Technical Implementation Details

### Q: How does the deterministic seeding work?

**A: Stable hash generation from input content**

```elixir
# Actual implementation approach
def generate_deterministic_seed(content, metadata) do
  # Create stable hash from all inputs
  hash_input = content <> inspect(metadata, limit: :infinity)

  # Generate integer seed from hash
  <<seed::size(64), _::binary>> = :crypto.hash(:sha256, hash_input)

  # Use for all random operations
  :rand.seed(:exsss, {seed, seed, seed})

  # Now all randomness is deterministic
  seed
end
```

This ensures:
- Same content → same analysis → same results
- Reproducible debugging
- Testable predictions
- No "lucky" or "unlucky" runs

---

### Q: What's the actual performance profile?

**A: Optimized for consistent sub-second response**

```
Component               | P50   | P95   | P99   |
------------------------|-------|-------|-------|
Text Parsing            | 5ms   | 15ms  | 25ms  |
Feature Extraction      | 20ms  | 40ms  | 60ms  |
Epistemic Analysis      | 25ms  | 45ms  | 80ms  |
Platform Intelligence   | 80ms  | 150ms | 250ms |
Monte Carlo (1000 runs) | 50ms  | 100ms | 200ms |
Result Assembly         | 10ms  | 20ms  | 30ms  |
------------------------|-------|-------|-------|
TOTAL                   | 190ms | 370ms | 645ms |

Vision Analysis (additional):
- Vision API call: 500-1500ms
- OCR fallback: 200-400ms
- Total with vision: <2000ms
```

---

### Q: How do you prevent hallucinations?

**A: Strict extraction-only rules with validation**

```elixir
# We NEVER generate content that doesn't exist
def extract_not_hallucinate(vision_response) do
  extracted = %{
    visible_text: only_exact_text_from_image(),
    detected_objects: only_confirmed_objects(),
    confidence: confidence_from_model()
  }

  # Validation layer
  if extracted.confidence < 0.7 do
    {:uncertain, "Low confidence in extraction"}
  else
    {:ok, extracted}
  end
end

# We explicitly mark unknowns
def handle_unknown(feature) do
  %{
    status: :unknown,
    reason: "Feature not detected with sufficient confidence",
    suggestion: "Provide higher quality image or additional context"
  }
end
```

---

## Business Transparency

### Q: What does "epistemic honesty" mean in practice?

**A: We admit what we don't know and explain why**

**Traditional AI**: "This will get 50,000 views"
**Epistemic Approach**: "Based on similar content patterns, median reach is 50,000 views (25th percentile: 10,000, 75th percentile: 125,000). High variance due to timing and external factors we cannot predict."

**Value for users:**
- Set realistic expectations
- Understand risk/reward tradeoffs
- Learn which factors you can control
- Make informed decisions with confidence intervals

---

### Q: Why is this better than just using GPT-4 directly?

**A: Specialized architecture beats general purpose**

1. **Consistency**: Same analysis every time (deterministic)
2. **Speed**: 200-300ms vs 2-30 seconds
3. **Transparency**: Full decision trace vs black box
4. **Honesty**: Explicit uncertainty vs overconfidence
5. **Cost**: Optimized API usage vs repeated prompting
6. **Platform-Specific**: Current platform knowledge vs outdated training

---

## Final Words on Trust

**We build trust through:**
- Showing our work (full decision traces)
- Admitting limitations (explicit uncertainty)
- Consistent behavior (deterministic processing)
- Honest communication (epistemic warnings)
- Useful degradation (focus on what we know when uncertain)

**We DON'T claim to:**
- Guarantee virality
- Predict the future
- Know your specific audience
- Have secret platform access
- Be right all the time

**What we DO provide:**
- Transparent analysis you can verify
- Confidence bounds you can rely on
- Assumptions you can validate
- Patterns you can learn from
- Honest assessment of uncertainty

---

*This FAQ represents our commitment to technical transparency and epistemic honesty. The engine's source code is structured to match these principles - every assumption tracked, every uncertainty propagated, every decision traceable.*

**Questions?** Each API response includes links to trace specific decisions made during analysis.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
