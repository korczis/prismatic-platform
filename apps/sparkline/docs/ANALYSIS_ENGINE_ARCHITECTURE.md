# Sparkline Analysis Engine Architecture Documentation

## Executive Summary

The Sparkline Analysis Engine is a deterministic, epistemic-aware content analysis system that provides comprehensive assessment of social media content with quantified confidence levels and actionable recommendations. The engine operates in multiple modes (CORE, PRO) with guaranteed deterministic output for identical inputs.

**Version**: 1.0.0 (API Contract Frozen)
**Contract Frozen Date**: 2024-12-29
**Location**: `/sparkline/lib/sparkline/analysis/`

## Core Architecture Components

### 1. Engine Entry Points

#### Primary Analyzer (`/lib/sparkline/analysis/analyzer.ex`)
- **Purpose**: Main entry point for all analysis requests
- **Modes**:
  - CORE: Deterministic advanced analysis (default)
  - PRO: CORE + AI insights via Claude integration
  - AUTO: Automatic mode selection based on content
- **Key Features**:
  - LITE mode deprecated (internal baseline only)
  - Vision analysis integration (Anthropic Claude Vision ONLY)
  - Content mode classification (text/image/combined)

#### Core Engine (`/lib/sparkline/analysis/core_engine.ex`)
- **Lines**: 1649
- **Purpose**: Implements CORE analysis with deterministic guarantees
- **Key Operations**:
  - Monte Carlo simulations (deterministic seeds)
  - Platform decision gates evaluation
  - Counterfactual scenario generation
  - Audience resonance modeling
  - Epistemic confidence splitting
  - Trait-based virality analysis

### 2. Input/Output Schemas

#### Input Processing (`/lib/sparkline/analysis/input.ex`)
- **Canonical Input Types**:
  - TEXT: Content-only analysis
  - IMAGE: Image-only analysis (vision)
  - COMBINED: Text + Image analysis
- **Platform Normalization**:
  - Canonical platforms: `["x", "linkedin", "instagram", "tiktok", "facebook"]`
  - Aliases handled: `["threads" → "facebook", "twitter" → "x", "fb" → "facebook"]`
- **Required Fields**:
  ```elixir
  %{
    content: String.t(),
    platform: String.t(),
    deterministic_seed: integer()
  }
  ```

#### Core Contract (`/lib/sparkline/analysis/core_contract.ex`)
- **API Version**: 1.0.0 (FROZEN)
- **Schemas**:
  - Input: JSON Schema for request validation
  - Output: JSON Schema for response structure
  - OpenAPI 3.0 specification included
- **Backward Compatibility**: Guaranteed
- **Deterministic Guarantee**: Same input → Same output

### 3. Determinism Guarantees

#### Seed Generation (`/lib/sparkline/core/epistemic_safety.ex`)
- **Method**: `generate_deterministic_seed/2`
- **Implementation**:
  ```elixir
  # Creates reproducible seed from content + metadata
  :erlang.phash2({content, metadata}, 4_294_967_296)
  ```
- **Usage**: All random operations use seeded PRNG
  ```elixir
  :rand.seed(:exsss, {seed, seed, seed})
  ```

### 4. Engine Modes

#### CORE Mode Features
1. **Distribution Simulation** (`/lib/sparkline/core/distribution_simulator.ex`)
   - Monte Carlo simulation (1000 iterations default)
   - Viral probability calculation
   - Engagement distribution (p10, p25, p50, p75, p90)
   - Peak performance window detection

2. **Platform Gates** (`/lib/sparkline/core/platform_gates.ex`)
   - Multi-platform scoring
   - Cross-posting strategy
   - Platform-specific optimizations
   - Optimal posting sequence

3. **Counterfactuals** (`/lib/sparkline/core/counterfactual_engine.ex`)
   - 9 counterfactual types
   - Top 2-3 scenarios prioritized
   - Quantified improvements (10-50% range)
   - Implementation guidance

4. **Audience Resonance** (`/lib/sparkline/core/audience_resonance.ex`)
   - 5 archetype models
   - Cultural signal detection
   - Generational alignment
   - Resonance factor analysis

5. **Epistemic Split** (`/lib/sparkline/core/epistemic_confidence.ex`)
   - Content confidence (quality)
   - Model confidence (reliability)
   - Total confidence calculation
   - Uncertainty quantification

#### PRO Mode Extensions
- CORE features PLUS:
- Claude AI integration for interpretation
- Advanced decision layer
- LLM-based judgment
- Natural language explanations

### 5. Platform Intelligence System

#### Builder (`/lib/sparkline/platform_intelligence/builder.ex`)
- **Purpose**: Extract and normalize platform-specific intelligence
- **Security**: No atom creation from user input
- **Output Structure**:
  ```json
  {
    "platform": "x",
    "optimal_platform": "linkedin",
    "decision_gates": {...},
    "decision_gates_summary": {...},
    "platform_scores": {...},
    "cross_posting_strategy": {...}
  }
  ```

### 6. Confidence & Epistemic Handling

#### Epistemic Framework (`/lib/sparkline/analysis/epistemic_framework.ex`)
- **Evidence Collection**: Platform-specific thresholds
- **Uncertainty Quantification**: Multi-signal aggregation
- **Confidence Calculation**: Weighted evidence scoring
- **16-Level Pipeline**: L0-L13 + Meta + Consciousness processing

#### Epistemic Safety (`/lib/sparkline/core/epistemic_safety.ex`)
- **Insufficient Signal Detection**: Minimum data requirements
- **Assumption Tracking**: Audit trail of decisions
- **Conflict Resolution**: Handling contradictory signals
- **Safety Rules**: Confidence adjustment based on uncertainty

### 7. Response Formatting

#### Response Formatter (`/lib/sparkline/analysis/response_formatter.ex`)
- **Contract Enforcement**: 27 invariant validation
- **Structure**:
  ```elixir
  %{
    meta: %{...},           # Request metadata, warnings
    analysis: %{...},       # Core metrics, decision
    analysis_traits: %{...}, # Trait profile
    interpretation: "...",   # Human-readable insight
    platform_intelligence: %{...}, # Platform-specific data
    counterfactuals: [...],  # Top scenarios
    explanations: %{...},    # Decision reasoning
    extensions: %{...}       # Optional features
  }
  ```

### 8. Contract Enforcement

#### Contract Enforcer (`/lib/sparkline/analysis/contract_enforcer.ex`)
- **27 Invariants**: Type safety, range validation, presence checks
- **Soft Violations**: Warnings for non-critical issues
- **Hard Violations**: Blocking errors for contract breaches
- **JWT Golden Contract**: Reference standard for validation

### 9. Decision System

#### Decision Layer (`/lib/sparkline/analysis/decision_layer_v2.ex`)
- **Canonical Decisions**:
  - "Post now" - High confidence, good timing
  - "Post with changes" - Needs improvements
  - "Revise content" - Quality issues (not safety)
  - "Do not post" - Safety/compliance issues ONLY
  - "Needs more context" - Insufficient data

#### Decision Normalization (`/lib/sparkline/analysis/decision.ex`)
- Maps variations to canonical forms
- Preserves semantic meaning
- Maintains backward compatibility

### 10. Counterfactual System

#### Counterfactual Types
1. **Headline Optimization**: Questions, numbers, power words
2. **Timing Changes**: Peak hours, optimal days
3. **Platform Targeting**: Cross-platform optimization
4. **Hashtag Strategies**: Trending, niche, optimal count
5. **Format Transformations**: Video, carousel, infographics
6. **Tone Adjustments**: Professional, casual, humorous
7. **CTA Improvements**: Clear actions, urgency, benefits
8. **Content Structure**: Bullets, lists, visual breaks
9. **Audience Targeting**: Gen Z, Millennials, Professionals

#### Implementation Details
- **Improvement Range**: 10-50% typical
- **Confidence Levels**: 0.65-0.88 conservative
- **Before/After Examples**: Concrete changes
- **Effort Assessment**: Low/Medium/High
- **Cost Estimates**: Where applicable

### 11. Performance Characteristics

#### Target Latencies
- **CORE Mode**: < 10 seconds (typically 2-5s)
- **PRO Mode**: < 30 seconds (includes LLM calls)
- **Component Budgets**:
  - Distribution Simulation: < 2000ms
  - Platform Gates: < 500ms
  - Counterfactuals: < 200ms
  - Epistemic Split: < 25ms
  - Vision Analysis: < 5000ms

#### Parallelization
- 6 concurrent tasks in CORE analysis
- Task.await_many with 8000ms timeout
- Independent component processing

### 12. Data Flow

```mermaid
graph TD
    A[Input Request] --> B[Input Normalization]
    B --> C{Content Mode?}
    C -->|Text| D[Feature Extraction]
    C -->|Image| E[Vision Analysis]
    C -->|Combined| F[Both Paths]

    D --> G[Weak Signal Detection]
    E --> G
    F --> G

    G --> H[CORE Engine]
    H --> I[Distribution Sim]
    H --> J[Platform Gates]
    H --> K[Counterfactuals]
    H --> L[Audience Model]
    H --> M[Epistemic Split]
    H --> N[Trait Analysis]

    I --> O[Result Aggregation]
    J --> O
    K --> O
    L --> O
    M --> O
    N --> O

    O --> P[Response Formatting]
    P --> Q[Contract Enforcement]
    Q --> R[Final Response]
```

### 13. Testing Infrastructure

#### Test Coverage
- **Unit Tests**: Component-level validation
- **Integration Tests**: End-to-end workflows
- **Contract Tests**: API compliance verification
- **Canonical Tests**: Golden response validation

#### Key Test Files
- `counterfactual_sanitizer_test.exs` - Delta formatting
- `canonical_supremacy_test.exs` - Contract compliance
- `decision_normalization_test.exs` - Decision mapping
- `viral_detection_test.exs` - Threshold validation

### 14. Security Considerations

#### Input Sanitization
- No atom creation from user input
- Platform names as strings only
- Size limits on content (10,000 chars)
- Image URL validation

#### Vision Provider Restrictions
- **ENFORCED**: Anthropic Claude Vision ONLY
- OpenAI explicitly blocked
- Provider whitelist validation
- Security policy compliance

### 15. Quality Assurance

#### Epistemic Honesty
- Explicit uncertainty communication
- "I don't know" as valid response
- Insufficient signal detection
- Confidence vs performance distinction

#### Validation Gates
- Input schema validation
- Feature extraction validation
- Result structure validation
- Contract enforcement (27 invariants)

## System Invariants

1. **Determinism**: Identical inputs produce identical outputs
2. **API Stability**: v1.0.0 contract frozen, backward compatible
3. **Platform Normalization**: All platforms canonicalized
4. **Confidence Bounds**: All confidence scores 0.0-1.0
5. **Decision Consistency**: Canonical decision vocabulary
6. **Error Recovery**: Graceful degradation on component failure
7. **Performance Bounds**: Component timeouts enforced
8. **Audit Trail**: Epistemic chain tracking
9. **Vision Security**: Anthropic-only enforcement
10. **Contract Compliance**: 100% invariant satisfaction

## Known Good System Snapshot

**Date**: 2025-01-21
**Version**: 1.0.0
**Status**: Production Stable
**Contract**: FROZEN
**Test Coverage**: Comprehensive
**Performance**: Within targets
**Security**: Enforced

## File Inventory

### Core Engine Files
- `/lib/sparkline/analysis/analyzer.ex` - Main entry point
- `/lib/sparkline/analysis/core_engine.ex` - CORE mode implementation (1649 lines)
- `/lib/sparkline/analysis/core_contract.ex` - API contract definition (649 lines)
- `/lib/sparkline/analysis/input.ex` - Input normalization
- `/lib/sparkline/analysis/response_formatter.ex` - Output formatting

### Platform Intelligence
- `/lib/sparkline/platform_intelligence/builder.ex` - Intelligence extraction
- `/lib/sparkline/core/platform_gates.ex` - Gate evaluation
- `/lib/sparkline/core/platform_limits.ex` - Platform constraints

### Epistemic System
- `/lib/sparkline/analysis/epistemic_framework.ex` - Evidence aggregation
- `/lib/sparkline/core/epistemic_confidence.ex` - Confidence splitting
- `/lib/sparkline/core/epistemic_safety.ex` - Safety rules

### Counterfactual System
- `/lib/sparkline/core/counterfactual_engine.ex` - Scenario generation
- `/lib/sparkline/analysis/counterfactual_sanitizer.ex` - Delta formatting

### Decision System
- `/lib/sparkline/analysis/decision_layer_v2.ex` - Decision logic
- `/lib/sparkline/analysis/decision.ex` - Normalization
- `/lib/sparkline/analysis/decision_interpreter.ex` - Interpretation

### Contract Enforcement
- `/lib/sparkline/analysis/contract_enforcer.ex` - Validation logic
- `/test/fixtures/jwt_golden_response.json` - Reference standard

## Maintenance Notes

1. **Contract Changes**: Require version bump and migration guide
2. **Platform Additions**: Update canonicalization in PlatformLimits
3. **Confidence Tuning**: Adjust thresholds in EpistemicFramework
4. **Performance Issues**: Check component budgets and parallelization
5. **Test Failures**: Verify golden responses and contract compliance

## Contact

**Owner**: Sparkline Platform Team
**Repository**: `/prismatic-platform/sparkline`
**Documentation**: `/sparkline/docs/`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
