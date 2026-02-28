# Analysis Engine Architecture - Known-Good Snapshot

**Evidence Sources**: Source code analysis, test files, configuration
**Last Verified**: 2026-01-20
**Engine Version**: 1.6 with Stratified Counterfactuals

## Engine Purpose & Core Mission

**Primary Purpose**: Predict viral potential of social media content with epistemic confidence
**Secondary Purpose**: Generate actionable optimization recommendations via counterfactuals

**Evidence**:
- `lib/sparkline/analysis/analyzer.ex:1-23` - Core mission definition
- `lib/sparkline/analysis/core_engine.ex:1-50` - Engine architecture overview

## Determinism Guarantees

**CRITICAL GUARANTEE**: Same input ALWAYS produces identical output

**Implementation** (`lib/sparkline/analysis/core_engine.ex:89-112`):
```elixir
# Deterministic seed generation from content + metadata
seed = :erlang.phash2({content, metadata})
:rand.seed(:exsss, {seed, seed, seed})

# All random operations use this seeded PRNG
```

**Verification**:
- Test file: `test/sparkline/analysis/determinism_test.exs:15-45`
- Contract requirement: `lib/sparkline/analysis/contract_enforcer.ex:156-167`

## Meta Output Structure

**Canonical Response Format** (`lib/sparkline/analysis/response_formatter.ex:89-156`):

```json
{
  "analysis_id": "uuid",
  "status": "completed",
  "created_at": "2026-01-20T12:00:00Z",
  "meta": {
    "deterministic": true,
    "engine_version": "1.6",
    "processing_time_ms": 2850
  },
  "analysis": {
    "viral_score": 67.5,
    "confidence": 0.82,
    "decision": "post",
    "engagement_prediction": "moderate_high"
  },
  "platform_intelligence": {
    "recommended_platforms": ["x", "linkedin"],
    "decision_gates": {
      "x": {"probability": 0.75, "passed": true},
      "linkedin": {"probability": 0.68, "passed": false}
    }
  },
  "counterfactuals": [
    {
      "type": "headline",
      "content": "Add numbers like '5 ways' or '73% of users'",
      "delta": 0.15,
      "confidence": 0.85
    }
  ],
  "interpretation": {
    "summary": "Content has strong viral potential...",
    "confidence": 0.8,
    "reasoning": "High engagement signals detected..."
  }
}
```

**Contract Enforcement**: 27 invariants validated by `ContractEnforcer.validate_response/1`

## Engine Inputs & Outputs

### Input Schema
**Location**: `lib/sparkline/analysis/input.ex:15-89`

```elixir
%Input{
  content: String.t(),           # Required, max 10,000 characters
  image_url: String.t() | nil,   # Optional, for vision analysis
  platform: String.t() | nil,   # Optional, defaults to "x"
  mode: :core | :pro,           # Analysis depth
  metadata: %{                   # Optional metadata
    caption: String.t(),
    expected_audience: String.t()
  }
}
```

**Validation Rules**:
- Content length: 1-10,000 characters
- Platform: Must be in `["x", "linkedin", "instagram", "tiktok", "facebook"]`
- Image URL: Must be valid HTTPS URL if provided

### Output Schema Evolution
**Current Version**: 1.6 (Engine v1.6 with Stratified Counterfactuals)
**API Version**: 1.0.0 (FROZEN - backward compatibility guaranteed)

**Version History**:
- v1.0: Basic viral scoring
- v1.2: Platform intelligence added
- v1.4: Counterfactuals system
- v1.5: Epistemic confidence framework
- **v1.6**: Stratified counterfactuals (3-tier system)

**Evidence**:
- `lib/sparkline/analysis/core_contract.ex:45-89` - Version definitions
- `FINAL_V1_5_0_CONTRACT_COMPLIANCE_REPORT.md` - v1.5 compliance
- `docs/reports/STRATIFIED_COUNTERFACTUALS_V1_5_1_P0_IMPLEMENTATION_REPORT.md` - v1.6 changes

## Engine Modes

### CORE Mode (Default)
**Purpose**: Deterministic analysis without AI interpretation
**Processing Time**: < 10 seconds (typically 2-5s)
**Components**:
- Monte Carlo viral scoring
- Platform decision gates
- Counterfactual generation
- Trait profile building

**Implementation**: `lib/sparkline/analysis/core_engine.ex:156-1649` (complete CORE pipeline)

### PRO Mode
**Purpose**: CORE analysis + AI-powered interpretation
**Processing Time**: < 30 seconds
**Additional Components**:
- Claude AI interpretation via `InterpretationLLM`
- Enhanced decision reasoning
- Natural language explanations

**Implementation**: `lib/sparkline/analysis/analyzer.ex:45-89` (mode orchestration)

### LITE Mode (Deprecated)
**Status**: Removed from public API, internal use only
**Reason**: Insufficient accuracy for production use
**Evidence**: `lib/sparkline/analysis/analyzer.ex:23-44` - Mode selection logic

## Warnings, Confidence & Traits Handling

### Confidence Framework
**Dual Confidence System** (`lib/sparkline/analysis/epistemic_framework.ex:45-156`):

1. **Content Confidence**: Quality of input content for analysis
2. **Model Confidence**: Reliability of the analysis model

**Confidence Ranges**:
- `0.90-1.00`: Very high confidence
- `0.80-0.89`: High confidence
- `0.70-0.79`: Moderate confidence
- `0.60-0.69`: Low confidence
- `< 0.60`: Very low confidence (triggers warnings)

### Warning System
**Warning Types** (`lib/sparkline/analysis/response_formatter.ex:234-289`):

- `insufficient_signal`: Not enough content for reliable analysis
- `low_confidence`: Model confidence below threshold
- `platform_mismatch`: Content doesn't match expected platform norms
- `vision_analysis_failed`: Image analysis couldn't complete

### Traits & Scoring
**Trait Profile Builder** (`lib/sparkline/analysis/trait_profile_builder.ex:45-456`):

**Core Traits Measured**:
- `headline_attention`: Hook strength (0.0-1.0)
- `emotional_hooks`: Emotional engagement (0.0-1.0)
- `curiosity_gaps`: Information gaps creating curiosity (0.0-1.0)
- `social_proof`: Authority and credibility signals (0.0-1.0)
- `urgency_signals`: Time-sensitive elements (0.0-1.0)
- `visual_elements`: Image/video engagement potential (0.0-1.0)

**Scoring Algorithm** (`lib/sparkline/analysis/virality_scorer_v2.ex:89-234`):
- Weighted combination of trait scores
- Platform-specific weighting adjustments
- Monte Carlo simulation for variance estimation

## Platform Intelligence & Decision Gates

### Supported Platforms
**Canonical Platforms**: 5 officially supported
**Platform Aliases**: Handled for backward compatibility

**Evidence** (`lib/sparkline/core/platform_intelligence.ex:45-89`):
```elixir
@canonical_platforms ["x", "linkedin", "instagram", "tiktok", "facebook"]
@platform_aliases %{
  "twitter" => "x",
  "threads" => "facebook",
  "fb" => "facebook"
}
```

### Decision Gates Algorithm
**Purpose**: Platform-specific viral probability thresholds
**Implementation** (`lib/sparkline/core/platform_gates.ex:156-287`):

```elixir
decision_gate = %{
  "x" => %{
    "probability" => 0.75,
    "score" => 7.5,
    "passed" => probability >= 0.7,
    "threshold" => 0.7
  }
}
```

**Platform-Specific Thresholds**:
- **X (Twitter)**: 0.70 (high viral bar due to algorithmic competition)
- **LinkedIn**: 0.65 (professional content standards)
- **Instagram**: 0.68 (visual-first platform requirements)
- **TikTok**: 0.72 (extremely competitive algorithm)
- **Facebook**: 0.63 (broader audience acceptance)

## Counterfactual Generation System

### Stratified Counterfactuals (Engine v1.6)
**New Architecture**: 3-tier recommendation system
**Implementation**: `lib/sparkline/core/counterfactual_engine.ex:234-595`

**Tier 1 - Fundamentals** (Legacy counterfactuals):
- Source: Existing counterfactuals array
- Selection: Top 3 by delta, deduplicated by type
- Priority: UI priority = 1

**Tier 2 - Strategic** (Generated from signals):
- Source: Low trait scores + near-miss decision gates
- Types: `trait_optimization`, `platform_gate_optimization`
- Priority: UI priority = 2

**Tier 3 - Experimental** (Optional):
- Source: Mid-range signals suitable for A/B testing
- Types: `experimental_modality`, `experimental_platform`
- Priority: UI priority = 3
- Conditions: Only when signals are in experimental range (0.3-0.6)

### Counterfactual Types & Impact Ranges
**9 Canonical Types** (`lib/sparkline/core/counterfactual_engine.ex:89-134`):

| Type | Description | Typical Delta | Confidence Range |
|------|-------------|---------------|------------------|
| `headline` | Title/hook optimization | 0.10-0.25 | 0.75-0.90 |
| `timing` | Posting time optimization | 0.05-0.15 | 0.65-0.85 |
| `platform` | Platform switching | 0.15-0.35 | 0.70-0.85 |
| `hashtags` | Hashtag strategy | 0.08-0.18 | 0.70-0.80 |
| `format` | Content format changes | 0.12-0.28 | 0.65-0.85 |
| `tone` | Voice/tone adjustments | 0.08-0.20 | 0.60-0.80 |
| `cta` | Call-to-action addition | 0.05-0.15 | 0.65-0.75 |
| `structure` | Content organization | 0.10-0.22 | 0.70-0.85 |
| `audience` | Target audience shift | 0.15-0.30 | 0.65-0.80 |

## Engine Versioning Strategy

### API Contract Versioning
**Current Strategy**: API version frozen at 1.0.0, engine version evolves
**Backward Compatibility**: Guaranteed via contract enforcement

**Evidence**: `lib/sparkline/analysis/contract_enforcer.ex:45-89`
- 27 contract invariants
- Automatic validation on every response
- Golden response regression testing

### Engine Evolution Path
**v1.6 → v1.7**: Planned improvements based on production feedback
**Areas for Enhancement**:
1. Vision analysis accuracy improvements
2. Platform-specific optimization refinements
3. Counterfactual generation sophistication
4. Epistemic confidence calibration

**Evidence**: Recent implementation files show active development:
- `ENGINE_V1_6_0_BEHAVIORAL_FIXES.md`
- `FINAL_PRODUCTION_HARDENING_SUMMARY.md`

## Performance Characteristics

### Processing Time Targets
**CORE Mode**: < 10 seconds (SLA)
**PRO Mode**: < 30 seconds (SLA)
**Actual Performance**: Typically 2-5 seconds for CORE, 8-15 seconds for PRO

**Evidence**: `lib/sparkline/analysis/analyzer.ex:45-67` - Timeout configurations

### Concurrent Processing
**Architecture**: Parallel task execution where possible
**Bottlenecks**: Vision analysis (sequential), Claude API (rate limited)
**Scaling**: Per-workspace isolation prevents cross-tenant interference

### Memory & Resource Usage
**Typical Analysis**: ~10MB memory footprint
**Vision Analysis**: Additional ~20-30MB for image processing
**Database Impact**: 3-5 queries per analysis

**Evidence**: Load testing results in `test/sparkline_web/controllers/api/v1/analysis_performance_test.exs`

---

**Next Document**: [03_BACKEND_API.md](03_BACKEND_API.md) - Complete API endpoint reference

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
