# Sparkline Vision Analysis Architecture
## Truth-First Image + Text Analysis System

**Version**: 1.0.0
**Date**: 2025-12-31
**Authority**: ARCHER SUPREME
**Cost Constraint**: $0.30 USD per analysis
**Philosophy**: "This system explains algorithms — it does not serve them."

---

## EXECUTIVE SUMMARY

This document defines the architecture for extending Sparkline with vision-based content analysis capabilities while maintaining strict epistemic integrity. The system analyzes images with optional text, detects truth laundering attempts, and provides parallel algorithmic lens explanations WITHOUT overriding truth assessments.

**Core Innovation**: Separation of perception → extraction → interpretation → epistemic safety ensures no hallucinations while providing actionable insights.

---

## A. HIGH-LEVEL ARCHITECTURE

### System Layers

```
┌─────────────────────────────────────────────────────────────┐
│                     INPUT LAYER                              │
│         Single Image + Optional Caption/Context              │
└─────────────────┬───────────────────────────────────────────┘
                  │
┌─────────────────▼───────────────────────────────────────────┐
│                  PERCEPTION LAYER                            │
│    Vision LLM (Primary) | OCR Fallback | Type Detection     │
└─────────────────┬───────────────────────────────────────────┘
                  │
┌─────────────────▼───────────────────────────────────────────┐
│                  EXTRACTION LAYER                            │
│    Structured Data | Confidence Scores | Evidence Markers    │
└─────────────────┬───────────────────────────────────────────┘
                  │
        ┌─────────┴─────────┐
        │                   │
┌───────▼──────┐    ┌───────▼──────────┐
│  EPISTEMIC   │    │   ALGORITHMIC    │
│    SAFETY    │    │      LENS        │
│  (Truth)     │    │  (Virality)      │
└───────┬──────┘    └───────┬──────────┘
        │                   │
        └─────────┬─────────┘
                  │
┌─────────────────▼───────────────────────────────────────────┐
│                  COHERENCE LAYER                             │
│         Divergence Detection | Warning Generation            │
└─────────────────┬───────────────────────────────────────────┘
                  │
┌─────────────────▼───────────────────────────────────────────┐
│                   OUTPUT LAYER                               │
│              Structured JSON Response                        │
└─────────────────────────────────────────────────────────────┘
```

### Module Organization

```elixir
# New modules in sparkline/lib/sparkline/vision/
├── vision/
│   ├── analyzer.ex           # Main coordinator
│   ├── perception/
│   │   ├── vision_llm.ex      # Primary perception
│   │   ├── ocr_engine.ex      # Fallback OCR
│   │   └── type_detector.ex   # Image classification
│   ├── extraction/
│   │   ├── text_extractor.ex  # Text with confidence
│   │   ├── chart_analyzer.ex  # Chart elements
│   │   └── cue_detector.ex    # Visual/emotional cues
│   ├── safety/
│   │   ├── hallucination_guard.ex  # No hallucinations
│   │   ├── truth_launcher.ex       # Truth laundering detection
│   │   └── coherence_validator.ex  # Logic validation
│   └── lens/
│       ├── virality_predictor.ex   # Algorithmic predictions
│       └── platform_heuristics.ex  # Platform-specific
```

---

## B. IMPLEMENTATION HEURISTICS

### Image + Text Analysis Pipeline

#### 1. Perception Stage
- **Vision LLM**: GPT-4V or Claude Vision API call
- **Prompt Engineering**: Strict perception-only instructions
- **OCR Fallback**: When vision LLM unavailable or low confidence
- **Type Detection**: Screenshot vs chart vs meme vs quote card etc.

#### 2. Extraction Rules
```elixir
# Never invent, only extract what's visible
def extract_text(vision_response) do
  %{
    visible_text: extract_with_confidence(vision_response.text),
    ocr_confidence: calculate_ocr_confidence(vision_response),
    unreadable_regions: mark_unreadable_areas(vision_response),
    text_layout: detect_text_structure(vision_response)
  }
end
```

#### 3. Key Signal Detection

**Visual Persuasion Cues**:
- Red arrows/circles (attention direction)
- ALL CAPS text (urgency signaling)
- Highlighting/underlining (emphasis)
- Color contrast manipulation
- Before/after layouts

**Authority Cues**:
- Logos/branding presence
- Dashboard/analytics screenshots
- Scientific graph aesthetics
- Professional typography
- Citation-like formatting

**Emotional Manipulation**:
- Fear imagery (red down arrows, warning symbols)
- Envy triggers (success metrics, wealth displays)
- Outrage formatting (excessive punctuation!!!)
- Shame indicators (comparison graphics)

#### 4. No Hallucinations Contract

```elixir
defmodule Sparkline.Vision.Safety.HallucinationGuard do
  @doc """
  Strict enforcement of no hallucinations contract
  """
  def validate_extraction(extracted_data, vision_response) do
    rules = [
      # Never claim text exists if not visible
      {:text_visibility, &validate_text_visibility/2},

      # Never invent sources or citations
      {:source_verification, &validate_sources/2},

      # Mark all inference as such
      {:inference_labeling, &validate_inference_labels/2},

      # Refuse unclear content
      {:clarity_threshold, &validate_clarity/2}
    ]

    apply_rules(rules, extracted_data, vision_response)
  end

  defp validate_text_visibility(data, _response) do
    # Return "unreadable" for any text below 0.7 confidence
    Enum.all?(data.text_segments, fn segment ->
      segment.confidence >= 0.7 or segment.label == "unreadable"
    end)
  end
end
```

---

## C. TRUTH LAUNDERING DETECTION

### Detection Algorithm

```elixir
defmodule Sparkline.Vision.Safety.TruthLauncher do
  @doc """
  Detect when visual authority doesn't match content quality
  """
  def detect_laundering(visual_signals, text_content, epistemic_score) do
    authority_score = calculate_visual_authority(visual_signals)
    evidence_score = calculate_evidence_quality(text_content)

    # High visual authority + low evidence = laundering
    laundering_score = if authority_score > 0.7 and evidence_score < 0.3 do
      (authority_score - evidence_score) * 1.5
    else
      max(0, (authority_score - evidence_score) * 0.5)
    end

    %{
      truth_laundering_score: Float.round(laundering_score, 2),
      detected: laundering_score > 0.5,
      explanation: generate_explanation(authority_score, evidence_score),
      triggers: identify_specific_triggers(visual_signals, text_content)
    }
  end

  defp identify_specific_triggers(visual_signals, text_content) do
    triggers = []

    # Dashboard without source
    if visual_signals.has_dashboard and not text_content.has_source do
      triggers ++ ["Dashboard visualization without data source"]
    end

    # Chart without axes labels
    if visual_signals.has_chart and not visual_signals.has_axis_labels do
      triggers ++ ["Chart missing critical labels or units"]
    end

    # Scientific aesthetic + vague claims
    if visual_signals.scientific_appearance > 0.7 and
       text_content.specificity < 0.3 do
      triggers ++ ["Scientific presentation with vague claims"]
    end

    triggers
  end
end
```

### Thresholds and Triggers

| Signal Combination | Laundering Risk | Action |
|-------------------|-----------------|--------|
| Dashboard + No Source | HIGH (0.8) | Warning: "Professional dashboard shown without data source" |
| Chart + No Units | HIGH (0.75) | Warning: "Chart lacks measurement units or scale" |
| Science Look + Vague | MEDIUM (0.6) | Warning: "Scientific appearance but claims lack specificity" |
| Logo + Unverified | MEDIUM (0.5) | Warning: "Brand authority claimed but statements unverified" |

---

## D. ALGORITHMIC/VIRALITY LENS

### Parallel Analysis System

```elixir
defmodule Sparkline.Vision.Lens.ViralityPredictor do
  @doc """
  Explain WHY content might spread (without endorsing it)
  """
  def analyze_virality_factors(image_features, text_features, platform) do
    # Visual hooks
    visual_hook_strength = calculate_visual_impact(image_features)

    # Platform-specific factors
    platform_factors = case platform do
      :linkedin -> analyze_linkedin_factors(image_features, text_features)
      :x -> analyze_x_factors(image_features, text_features)
      :tiktok -> analyze_tiktok_factors(image_features, text_features)
      :instagram -> analyze_instagram_factors(image_features, text_features)
      :threads -> analyze_threads_factors(image_features, text_features)
    end

    %{
      visual_hook_strength: visual_hook_strength,
      platform_optimization: platform_factors,
      explanation: generate_neutral_explanation(platform_factors),
      conflicts_with_truth: identify_truth_conflicts(platform_factors)
    }
  end

  defp generate_neutral_explanation(factors) do
    # ALWAYS neutral tone, never encouraging manipulation
    "This content structure aligns with #{factors.platform}'s algorithmic preferences for #{factors.key_factor}. " <>
    "The algorithm rewards this pattern regardless of truthfulness."
  end
end
```

### Platform-Specific Metrics

```elixir
# Define measurable heuristics per platform
@platform_heuristics %{
  linkedin: %{
    chart_presence: 1.5,      # Charts get 50% boost
    professional_tone: 1.3,   # Business language boost
    success_metrics: 1.4,     # Numbers/achievements boost
    optimal_image_ratio: {16, 9}  # Landscape preferred
  },
  x: %{
    controversy_multiplier: 2.0,  # Controversial = 2x reach
    quote_card_boost: 1.3,        # Text-on-image boost
    thread_indicator: 1.5,        # "1/🧵" gets boost
    optimal_image_ratio: {16, 9}
  },
  tiktok: %{
    text_overlay_required: true,  # Must have text on video
    trending_format_match: 2.0,   # Following trends = 2x
    hook_in_first_frame: 1.8,    # Visual hook critical
    optimal_aspect_ratio: {9, 16} # Vertical required
  },
  instagram: %{
    carousel_multiplier: 1.4,     # Multiple images boost
    aesthetic_quality: 1.5,       # Visual quality matters
    save_worthy_content: 1.6,     # Infographics saved more
    optimal_image_ratio: {1, 1}   # Square or 4:5
  }
}
```

---

## E. DIVERGENCE EXPLANATION

### Tension Detection Logic

```elixir
defmodule Sparkline.Vision.CoherenceValidator do
  @doc """
  Identify and explain epistemic vs algorithmic tensions
  """
  def explain_divergence(epistemic_result, algorithmic_result) do
    epistemic_conf = epistemic_result.confidence
    algo_reach = algorithmic_result.predicted_reach

    cond do
      # Low truth, high reach
      epistemic_conf < 0.4 and algo_reach > 0.7 ->
        %{
          divergence_type: :truth_penalty,
          explanation: "Content optimized for algorithms but lacks epistemic foundation",
          warning_level: :high,
          user_guidance: "Algorithm may reward this, but truthfulness is questionable"
        }

      # High truth, low reach
      epistemic_conf > 0.8 and algo_reach < 0.3 ->
        %{
          divergence_type: :quality_ignored,
          explanation: "High-quality content may not trigger algorithmic distribution",
          warning_level: :medium,
          user_guidance: "Consider format optimization without compromising truth"
        }

      # No significant divergence
      true ->
        %{
          divergence_type: :aligned,
          explanation: "Epistemic quality and algorithmic prediction are reasonably aligned",
          warning_level: :none
        }
    end
  end
end
```

### Warning Thresholds

| Divergence | Epistemic | Algorithmic | Warning |
|------------|-----------|-------------|---------|
| Critical | < 0.3 | > 0.8 | "Likely misinformation with high viral potential" |
| High | < 0.4 | > 0.7 | "Algorithm may amplify low-quality content" |
| Medium | < 0.5 | > 0.6 | "Moderate quality concerns despite reach potential" |
| Reverse High | > 0.8 | < 0.3 | "Quality content may need format optimization" |

---

## F. JSON OUTPUT SCHEMAS

### Main Response Schema

```json
{
  "vision_analysis": {
    "request_id": "va_2025123_abc123",
    "timestamp": "2025-12-31T10:00:00Z",
    "cost_usd": 0.24,

    "perception": {
      "image_type": "chart_screenshot",
      "dimensions": {"width": 1200, "height": 800},
      "text_regions_detected": 5,
      "ocr_confidence": 0.92,
      "processing_method": "vision_llm"
    },

    "extracted_content": {
      "visible_text": {
        "main_heading": {
          "text": "Sales Growth 2024",
          "confidence": 0.95,
          "position": "top_center"
        },
        "body_text": [
          {
            "text": "500% increase in Q4",
            "confidence": 0.88,
            "position": "center",
            "formatting": ["bold", "large_font"]
          }
        ],
        "unreadable_regions": ["bottom_left_watermark"]
      },

      "visual_elements": {
        "charts": [
          {
            "type": "line_chart",
            "has_axes_labels": false,
            "has_legend": true,
            "has_source": false,
            "visual_trend": "upward"
          }
        ],
        "authority_markers": {
          "logos_present": ["CompanyX"],
          "dashboard_style": true,
          "professional_design": 0.8
        },
        "persuasion_cues": {
          "arrows": ["red_upward_arrow"],
          "highlighting": ["yellow_highlight_on_number"],
          "emphasis_text": ["RECORD BREAKING"]
        }
      }
    },

    "epistemic_assessment": {
      "confidence": 0.35,
      "evidence_quality": 0.2,
      "truth_laundering_score": 0.72,
      "truth_laundering_detected": true,
      "epistemic_warnings": [
        "Chart shown without data source",
        "Axes missing units or scale",
        "Claims lack verifiable evidence"
      ],
      "specific_issues": [
        {
          "issue": "missing_source",
          "severity": "high",
          "description": "Professional chart displays data without citing source"
        },
        {
          "issue": "scale_manipulation",
          "severity": "medium",
          "description": "Y-axis scale may exaggerate growth appearance"
        }
      ]
    },

    "algorithmic_lens": {
      "platform_analysis": {
        "linkedin": {
          "predicted_reach": 0.82,
          "boost_factors": ["chart_presence", "success_metrics", "professional_style"],
          "expected_engagement": "high",
          "explanation": "LinkedIn algorithm favors professional charts with growth metrics"
        },
        "x": {
          "predicted_reach": 0.65,
          "boost_factors": ["visual_content", "bold_claim"],
          "expected_engagement": "medium",
          "explanation": "Visual with strong claim may generate discussion"
        }
      },
      "virality_factors": {
        "visual_hook_strength": 0.75,
        "emotional_trigger": "success_envy",
        "share_likelihood": 0.6,
        "controversy_potential": 0.4
      }
    },

    "coherence_analysis": {
      "divergence_detected": true,
      "divergence_type": "truth_penalty",
      "epistemic_confidence": 0.35,
      "algorithmic_reach": 0.82,
      "explanation": "Content optimized for LinkedIn algorithms but lacks verifiable evidence",
      "warning_level": "high",
      "user_guidance": [
        "High algorithmic reach predicted despite low truth confidence",
        "Consider requesting data sources before sharing",
        "Visual authority does not equal factual accuracy"
      ]
    },

    "recommendations": {
      "for_creators": [
        "Add data source to increase credibility",
        "Include axis labels and units on charts",
        "Provide methodology or calculation details"
      ],
      "for_consumers": [
        "Request original data source",
        "Check if axes have proper scale",
        "Verify claims independently"
      ]
    }
  }
}
```

### Error Response Schema

```json
{
  "error": {
    "code": "VISION_ANALYSIS_FAILED",
    "message": "Unable to process image",
    "details": {
      "reason": "ocr_confidence_too_low",
      "attempted_methods": ["vision_llm", "ocr_fallback"],
      "partial_results_available": true
    },
    "partial_results": {
      "image_type": "detected",
      "text_extraction": "failed",
      "fallback_analysis": "text_only"
    }
  }
}
```

---

## G. COST MODEL ANALYSIS

### Per-Component Costs

| Component | Service | Cost | Notes |
|-----------|---------|------|-------|
| Vision LLM | GPT-4V / Claude | $0.15-0.20 | Primary perception |
| OCR Fallback | Google Vision | $0.002 | When needed |
| Text Analysis | Existing Sparkline | $0.05 | Reuse current |
| Processing | Compute | $0.01 | Orchestration |
| **TOTAL** | Average | **$0.21-0.26** | Under $0.30 limit |

### Cost Optimization Strategies

1. **Graceful Degradation**
   - Start with cheaper OCR for simple text
   - Escalate to Vision LLM only when needed
   - Cache common patterns

2. **Early Termination**
   - Stop if cost approaching limit
   - Return partial results with explanation
   - Prioritize epistemic assessment over lens

3. **Batch Processing**
   - Group similar images
   - Reuse extraction patterns
   - Amortize API calls

---

## H. RISK ASSESSMENT & GUARDRAILS

### Risk Matrix

| Risk | Probability | Impact | Mitigation |
|------|------------|--------|------------|
| Hallucinated sources | Medium | High | Strict extraction validation, "No Hallucinations Contract" |
| Truth laundering missed | Medium | High | Multi-signal detection, authority vs evidence scoring |
| User confusion | Medium | Medium | Clear UI separation, progressive disclosure |
| Gaming attempts | High | Low | Pattern detection, rate limiting, audit logs |
| Over-trust in system | Medium | High | Explicit uncertainty communication, disclaimers |
| API cost overrun | Low | Medium | Hard cost limits, graceful degradation |

### Protective Measures

```elixir
defmodule Sparkline.Vision.Guardrails do
  @max_cost_usd 0.30
  @min_confidence_threshold 0.3

  def enforce_guardrails(analysis_state) do
    [
      {:cost_limit, &check_cost_limit/1},
      {:hallucination_check, &verify_no_hallucinations/1},
      {:coherence_validation, &validate_logical_coherence/1},
      {:exploitation_detection, &detect_gaming_attempts/1},
      {:output_sanitization, &sanitize_final_output/1}
    ]
    |> Enum.reduce_while({:ok, analysis_state}, fn {name, check}, {:ok, state} ->
      case check.(state) do
        {:ok, new_state} -> {:cont, {:ok, new_state}}
        {:error, reason} -> {:halt, {:error, {name, reason}}}
      end
    end)
  end
end
```

### Refusal Rules

The system MUST refuse analysis when:
1. Image contains personal information (PII)
2. Content appears to be medical/legal advice
3. Clear disinformation with harm potential
4. Cost would exceed $0.30 limit
5. Confidence below minimum thresholds

---

## I. UX/UI DESIGN APPROACH

### Display Hierarchy

```
┌─────────────────────────────────────────┐
│          EPISTEMIC VERDICT              │
│   Truth Confidence: 35% ⚠️               │
│   [Warning: Missing sources detected]    │
└─────────────────────────────────────────┘
                    │
            [Click to expand]
                    ▼
┌─────────────────────────────────────────┐
│         ALGORITHMIC LENS 🔍              │
│   Platform Reach Predictions:            │
│   • LinkedIn: High (82%)                │
│   • X: Medium (65%)                     │
│   [Why these predictions?]              │
└─────────────────────────────────────────┘
                    │
            [Show details]
                    ▼
┌─────────────────────────────────────────┐
│          DETAILED ANALYSIS              │
│   • Visual Elements Detected            │
│   • Truth Laundering Score: 0.72        │
│   • Specific Issues Found               │
│   • Recommendations                     │
└─────────────────────────────────────────┘
```

### Progressive Disclosure Rules

1. **Always show first**: Epistemic verdict + major warnings
2. **One click away**: Algorithmic predictions (clearly separated)
3. **Two clicks away**: Detailed technical analysis
4. **Never hide**: Truth warnings, manipulation detection

### Example Presentations

#### Example 1: Chart with No Source
```
⚠️ TRUTH WARNING: Professional appearance but lacks verification

This chart shows "500% growth" but:
• No data source provided
• Y-axis has no units
• Timeframe unclear

Algorithmic Prediction: May perform well on LinkedIn despite issues
[Show why →]
```

#### Example 2: Quote Card with Emotional Framing
```
CONFIDENCE: Moderate (55%)

Quote attribution verified ✓
But presentation uses:
• Emotional color scheme
• Selective excerpt
• Removed context

Algorithmic Prediction: High engagement likely on X
[Explain →]
```

#### Example 3: Clean Infographic with Sources
```
✅ HIGH CONFIDENCE (85%)

Well-sourced infographic:
• Clear data attribution
• Proper scales and units
• Factual presentation

Algorithmic Prediction: Strong performance across platforms
[Details →]
```

---

## J. IMPLEMENTATION ROADMAP

### Phase 1: Foundation (Week 1-2)
- [ ] Set up vision module structure
- [ ] Implement Vision LLM integration
- [ ] Create "No Hallucinations Contract" enforcer
- [ ] Basic image type detection

### Phase 2: Extraction (Week 2-3)
- [ ] Text extraction with confidence
- [ ] Chart element detection
- [ ] Visual cue identification
- [ ] Authority marker detection

### Phase 3: Truth Layer (Week 3-4)
- [ ] Truth laundering scorer
- [ ] Evidence quality analyzer
- [ ] Coherence validator
- [ ] Warning generator

### Phase 4: Algorithmic Lens (Week 4-5)
- [ ] Platform heuristics engine
- [ ] Virality predictor
- [ ] Divergence detector
- [ ] Neutral explanation generator

### Phase 5: Integration (Week 5-6)
- [ ] API endpoint creation
- [ ] Cost monitoring system
- [ ] Response caching layer
- [ ] Error handling

### Phase 6: Testing & Refinement (Week 6-8)
- [ ] Test suite with image corpus
- [ ] Accuracy benchmarking
- [ ] Cost optimization
- [ ] UI/UX testing
- [ ] Production deployment

---

## K. SUCCESS METRICS

### Technical Metrics
- Vision analysis accuracy: > 90%
- False hallucination rate: < 0.1%
- Truth laundering detection: > 80% accuracy
- Average cost per analysis: < $0.25
- Response time: < 5 seconds

### User Metrics
- User understanding rate: > 85%
- Confusion reports: < 5%
- Trust calibration accuracy: > 75%
- Actionability score: > 4/5

### Business Metrics
- API usage growth: 20% MoM
- Cost per user: Sustainable
- Platform coverage: 5 major platforms
- Enterprise adoption: 10+ customers

---

## APPENDICES

### A. Glossary
- **Truth Laundering**: Using visual authority to make weak claims appear strong
- **Epistemic Verdict**: Truth-based assessment independent of virality
- **Algorithmic Lens**: Explanation of platform distribution mechanics
- **Divergence**: When truth quality and viral potential conflict

### B. References
- OpenAI GPT-4V API Documentation
- Google Cloud Vision API
- Platform algorithm research papers
- Epistemic philosophy frameworks

### C. Example Test Cases
1. Bloomberg terminal screenshot with no context
2. Hand-drawn chart claiming records
3. Quote card with false attribution
4. Infographic with proper citations
5. Meme with embedded claims

---

**FINAL MANDATE**: This system must never encourage truth laundering or manipulation. It explains algorithms to promote understanding, not exploitation. Every feature must pass the test: "Does this help users recognize truth, or does it help them game systems?"

**ENFORCEMENT**: This architecture is governed by Sparkline's epistemic principles. Any deviation requires explicit approval and version increment.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
