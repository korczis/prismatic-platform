# STRATIFIED COUNTERFACTUAL MODEL - PART 2: IMPLEMENTATION BRIDGE

**Generated**: 2026-01-19
**Status**: IMPLEMENTATION-READY DESIGN REPORT
**Prerequisite**: Part 1 Verification ✅ APPROVED
**Purpose**: Translate approved stratified design into deterministic implementation logic

---

## 1. Executive Summary (Part 2)

### What This Part Adds Beyond Part 1

Part 1 verified the **conceptual soundness** of the stratified counterfactual model. Part 2 provides the **implementation blueprint** - the deterministic flow, signal wiring, and concrete decision logic needed to build the system.

**Key Additions**:
- **Deterministic Generation Pipeline**: Step-by-step counterfactual creation flow
- **Signal Integration Logic**: How traits and platform gates wire into Tier 2 candidates
- **Conflict Resolution Rules**: What happens when tier constraints compete with signal availability
- **Concrete Ranking Algorithm**: Specific factors, weights, and penalty calculations
- **Testable Acceptance Criteria**: Automated validation conditions for system correctness
- **Graceful Degradation Logic**: Safe fallbacks for missing signals or insufficient candidates

### What Problems This Resolves

1. **Implementation Ambiguity**: Part 1 design contained logical gaps between conceptual tiers and actual generation
2. **Signal Integration Uncertainty**: Unclear how 25 traits and platform gates translate to specific counterfactuals
3. **Conflict Resolution Missing**: No rules for when tier constraints conflict with available signals
4. **Testing Strategy Absent**: No criteria to verify system correctness during implementation

### What Remains Out of Scope

- **Code Implementation**: This remains design/architecture level
- **Performance Optimization**: Specific performance tuning and caching strategies
- **UI Changes**: Response formatting and frontend display considerations
- **Migration Strategy**: How to transition from current hardcoded system

---

## 2. End-to-End Counterfactual Generation Flow

### Complete Pipeline (7 Stages)

#### Stage 1: Candidate Generation Sources

**Primary Sources**:
- **Existing 9 Types** (from `counterfactual_engine.ex:354-368`):
  - headline, timing, platform, hashtag, format, tone, cta, structure, audience
- **Trait-Based Candidates** (from available 25 traits):
  - For each trait with score 0.4-0.8: generate improvement counterfactual
- **Platform-Strategic Candidates** (from platform gates):
  - For each gate with probability 0.3-0.7: generate optimization counterfactual
- **Psychological Triggers** (from `counterfactual_psychological.ex`):
  - FOMO, social_proof, curiosity_gap, authority, urgency, transformation, controversy, nostalgia

**Generation Rules**:
- Generate ALL possible candidates from ALL sources (no filtering yet)
- Each candidate must include: type, description, implementation_details, estimated_impact, confidence, effort_rating
- Total candidate pool: ~15-25 candidates expected per analysis

#### Stage 2: Canonical-Decision Filtering

**Filtering Logic**:
```
FOR each candidate:
  IF canonical_decision == "do_not_post":
    REQUIRE candidate.language ∈ {strengthen, improve, address, enhance, refine}
    REJECT if candidate.language ∈ {maximize, optimize, boost, viral}

  IF canonical_decision == "revise_content":
    REQUIRE candidate.language ∈ {clarify, enhance, refine, adjust, modify}
    REJECT if candidate.language ∈ {maximize engagement, viral optimization}

  IF canonical_decision == "post":
    ALLOW all language types
```

**Expected Filtering Impact**: 10-30% candidate reduction depending on canonical decision severity

#### Stage 3: Tier Assignment

**Tier 1 Assignment Rules**:
- `confidence >= 0.80 AND effort_rating <= 0.3`
- Types allowed: format, structure, tone, timing, hashtag
- Must be universally applicable (not content-specific)
- Target: 4-6 candidates assigned to Tier 1

**Tier 2 Assignment Rules**:
- Signal-driven: trait-based OR platform-strategic OR psychological
- `confidence >= 0.60 AND improvement_potential >= 0.2`
- Must reference specific measured signals (trait scores, gate probabilities, triggers)
- Target: 6-10 candidates assigned to Tier 2

**Tier 3 Assignment Rules**:
- High-risk, high-reward transformational changes
- `estimated_impact >= 1.3 AND (confidence >= 0.50 OR transformational == true)`
- Types: headline variants, audience shifts, major structural changes
- Target: 3-5 candidates assigned to Tier 3

#### Stage 4: Signal Attachment

**For Tier 2 Candidates**:
- **Trait-Based**: Attach trait_name, current_score, target_score, improvement_delta
- **Platform-Strategic**: Attach gate_name, current_probability, target_probability, platform_optimization
- **Psychological**: Attach trigger_name, current_presence, enhancement_method

**Signal Validation**:
- Verify all attached signals exist in analysis data
- Reject candidates with missing signal references
- Calculate signal_strength = (target - current) / current for prioritization

#### Stage 5: Ranking & Diversity Balancing

**Priority Score Calculation** (detailed in Section 4):
```
priority_score = base_score × canonical_alignment × diversity_bonus × signal_strength_multiplier

WHERE:
- base_score = impact × confidence × (1 - effort_penalty)
- canonical_alignment = language_compliance_score (0.6-1.2 range)
- diversity_bonus = category_uniqueness_score (0.6-1.0 range)
- signal_strength_multiplier = (for Tier 2 only) improvement_potential (1.0-1.4 range)
```

**Ranking Order**:
1. Sort all candidates by priority_score (descending)
2. Apply diversity constraints (max 1 per category until minimum categories met)
3. Respect tier minimums: Tier 1 (≥2), Tier 2 (≥2), Tier 3 (≥1)

#### Stage 6: Hard Caps & Truncation

**Selection Constraints**:
- **Total Count**: 6-9 counterfactuals (not negotiable)
- **Category Minimum**: ≥3 distinct categories represented
- **Headline Limit**: ≤1 headline-type counterfactual
- **Tier Distribution**: Respect approved tier allocation (Tier1: 2-3, Tier2: 2-4, Tier3: 1-3)

**Truncation Algorithm**:
1. Select highest priority candidates while respecting constraints
2. If tier minimums not met, force-select lowest-scoring candidates from under-represented tiers
3. If total exceeds 9, remove lowest-priority candidates from over-represented tiers
4. Final validation: ensure 6-9 total, ≥3 categories, ≤1 headline

#### Stage 7: Final Output Sets

**Default Output (6-9 counterfactuals)**:
- Core set optimized for canonical decision and available signals
- Guaranteed to pass all acceptance criteria
- Ready for response formatting

**Extended Output (Internal Only)**:
- Include runner-up candidates for debugging
- Tier assignment reasoning for each candidate
- Signal attachment details for audit trails
- Priority scores and ranking factors for optimization

---

## 3. Signal Wiring Logic

### Trait-Based Signal Wiring

**Trait Identification**:
- Scan 25 available traits for improvable scores (0.4-0.8 range)
- Prioritize traits with highest improvement potential: `(0.8 - current_score)`
- Generate 1 counterfactual per improvable trait (max 5 traits to avoid overload)

**Trait-to-Counterfactual Generation**:
```
FOR each improvable_trait:
  target_score = MIN(current_score + 0.2, 0.85)

  GENERATE counterfactual:
    type: "trait_based_" + trait_name
    description: trait-specific improvement suggestion
    implementation: concrete change examples
    expected_delta: (target_score - current_score) * 100
    signal_reference: {trait: trait_name, current: current_score, target: target_score}
```

**Example Trait Wiring**:
- `expertise_demonstration: 0.6` → Generate counterfactual: "Strengthen expertise signals through authoritative Czech sources"
- `resilience_display: 0.5` → Generate counterfactual: "Enhance resilience framing by addressing potential criticism preemptively"

### Platform Gate Signal Wiring

**Gate Identification**:
- Scan platform gate results for "near-miss" probabilities (0.3-0.7 range)
- Focus on gates where small changes could cross success threshold
- Generate 1 counterfactual per promising gate (max 3 gates)

**Gate-to-Counterfactual Generation**:
```
FOR each near_miss_gate:
  threshold = platform_specific_threshold (typically 0.5-0.6)
  improvement_needed = threshold - current_probability + 0.1  // safety margin

  GENERATE counterfactual:
    type: "platform_strategic_" + gate_name
    description: gate-specific optimization strategy
    implementation: platform-tailored improvements
    expected_probability_increase: improvement_needed
    signal_reference: {gate: gate_name, current: current_probability, target: threshold + 0.1}
```

**Example Gate Wiring**:
- `facebook_engagement_gate: 0.45` (threshold: 0.55) → Generate counterfactual: "Optimize for Facebook by adding question-based engagement hook"
- `linkedin_professional_gate: 0.4` (threshold: 0.6) → Generate counterfactual: "Enhance professional framing with industry-specific insights"

### Conflict Resolution Rules

**Tier Constraint vs Signal Availability**:

**Rule 1**: Tier minimums override signal availability
- If insufficient trait/gate signals for Tier 2 minimum (2 counterfactuals), generate trait-based counterfactuals for highest-scoring improvable traits
- Never leave tier quotas unfulfilled due to missing signals

**Rule 2**: Signal strength determines selection within tiers
- Within Tier 2, prioritize candidates with strongest signal evidence
- `signal_strength = improvement_potential × signal_confidence`

**Rule 3**: Canonical alignment overrides signal strength
- If high-signal candidate violates canonical language rules, reject completely
- No exceptions for canonical decision supremacy

**Trait vs Gate Priority**:
- If both trait-based and gate-based candidates compete for Tier 2 slots:
  - Prioritize trait-based if `current_trait_score < 0.6` (more improvement potential)
  - Prioritize gate-based if `gate_probability < 0.5` (bigger strategic impact)
  - Break ties using `priority_score` calculation

---

## 4. Ranking & Scoring Model (Conceptual)

### Core Ranking Factors

#### Impact Score (0.0-2.0 scale)
- **Low Impact (0.5-0.8)**: Formatting, timing adjustments
- **Medium Impact (0.8-1.2)**: Structural improvements, tone refinements
- **High Impact (1.2-1.6)**: Trait enhancements, platform optimizations
- **Transformational (1.6-2.0)**: Major rewrites, audience pivots

#### Confidence Score (0.0-1.0 scale)
- **High Confidence (0.8-1.0)**: Format/structure changes with proven patterns
- **Medium Confidence (0.6-0.8)**: Trait improvements with clear measurement
- **Low Confidence (0.4-0.6)**: Psychological triggers, experimental approaches
- **Speculative (0.2-0.4)**: Transformational changes, unvalidated approaches

#### Effort Rating (0.0-1.0 scale)
- **Minimal Effort (0.0-0.2)**: Hashtag changes, punctuation adjustments
- **Low Effort (0.2-0.4)**: Structural tweaks, tone modifications
- **Medium Effort (0.4-0.6)**: Content additions, format restructuring
- **High Effort (0.6-1.0)**: Complete rewrites, new content creation

### Canonical Alignment Multiplier

**Language Compliance Scoring**:
```
canonical_alignment = CASE canonical_decision:
  "do_not_post":
    IF uses_quality_language: 1.2
    IF uses_optimization_language: 0.6
    ELSE: 1.0

  "revise_content":
    IF uses_refinement_language: 1.1
    IF uses_growth_language: 0.7
    ELSE: 1.0

  "post":
    1.0  // All language types allowed
```

**Quality Language**: strengthen, improve, address, enhance, refine, clarify
**Optimization Language**: maximize, optimize, boost, viral, growth-hack
**Refinement Language**: clarify, enhance, refine, adjust, modify
**Growth Language**: maximize engagement, viral optimization

### Diversity Bonus System

**Category Uniqueness Scoring**:
- **First in category**: 1.0 (no penalty)
- **Second in category**: 0.8 (20% penalty)
- **Third+ in category**: 0.6 (40% penalty)

**Categories**: structural, linguistic, trait_based, platform_strategic, psychological, distributional, format, cross_platform

**Special Rules**:
- Headlines: Maximum 1 allowed (enforce through hard constraint, not scoring)
- Tier 1 candidates: Category diversity less important (functional over diverse)
- Tier 3 candidates: Higher diversity requirement (exploratory nature)

### Penalty System

**Genericity Penalties**:
- Generic phrases ("5 ways to", "simple trick"): -0.2 priority_score
- Language-inappropriate suggestions (English for Czech content): -0.3 priority_score
- No implementation details provided: -0.1 priority_score

**Redundancy Penalties**:
- Semantic similarity >70% with higher-ranked candidate: automatic rejection
- Intent duplication (two candidates achieving same goal): automatic rejection

**Growth-Hack Language Penalties** (when canonical_decision blocks growth language):
- "Viral", "engagement hack": automatic rejection
- "Maximize reach", "boost performance": automatic rejection
- "Growth strategy", "optimization": automatic rejection

### Priority Score Formula

**Complete Formula**:
```
base_score = impact × confidence × (1 - effort_penalty)

WHERE effort_penalty = effort_rating × 0.3  // 30% max penalty for high effort

priority_score = base_score × canonical_alignment × diversity_bonus × signal_multiplier

WHERE signal_multiplier = (for Tier 2 only):
  trait_based: 1.0 + (improvement_potential × 0.4)  // up to 1.4x for high improvement
  gate_based: 1.0 + ((threshold - current_prob) × 0.5)  // up to 1.3x for near misses
  psychological: 1.0 + (trigger_strength × 0.2)  // up to 1.2x for strong triggers
  other_tiers: 1.0  // no signal multiplier
```

### Failure Mode Prevention

**How This Avoids Previous Problems**:

1. **Headline Redundancy Prevention**:
   - Hard constraint: max 1 headline-type candidate
   - Semantic similarity rejection at 70% threshold
   - Intent deduplication before scoring

2. **Generic Content Prevention**:
   - Specificity requirements in generation phase
   - Genericity penalties in scoring phase
   - Implementation detail validation

3. **Canonical Contradiction Prevention**:
   - Language filtering in Stage 2 (before scoring)
   - Canonical alignment multiplier rewards compliance
   - Automatic rejection for prohibited language

4. **Signal Underutilization Prevention**:
   - Tier 2 minimum quota forces signal usage
   - Signal strength multiplier rewards trait/gate utilization
   - Graceful degradation when signals unavailable

---

## 5. Acceptance Criteria (Test-First)

### Functional Requirements (Automated Test Conditions)

#### Count Constraints
```
ASSERT total_counterfactuals >= 6
ASSERT total_counterfactuals <= 9
ASSERT counterfactuals_by_tier[1] >= 2
ASSERT counterfactuals_by_tier[1] <= 3
ASSERT counterfactuals_by_tier[2] >= 2
ASSERT counterfactuals_by_tier[2] <= 4
ASSERT counterfactuals_by_tier[3] >= 1
ASSERT counterfactuals_by_tier[3] <= 3
```

#### Category Diversity
```
ASSERT unique_categories.length >= 3
ASSERT headline_type_counterfactuals <= 1
ASSERT no_category_has_more_than(3)  // prevent category spam
```

#### Canonical Language Safety
```
FOR each counterfactual:
  IF canonical_decision == "do_not_post":
    ASSERT NOT contains_optimization_language(counterfactual.description)
    ASSERT contains_quality_language(counterfactual.description) OR neutral_language

  IF canonical_decision == "revise_content":
    ASSERT NOT contains_growth_hack_language(counterfactual.description)
    ASSERT contains_refinement_language(counterfactual.description) OR neutral_language
```

#### Signal Integration Validation
```
tier_2_counterfactuals = filter_by_tier(counterfactuals, 2)
signal_attached_count = count_with_signal_references(tier_2_counterfactuals)

ASSERT signal_attached_count >= tier_2_counterfactuals.length * 0.7  // at least 70% have signals
```

#### Content Quality Standards
```
FOR each counterfactual:
  ASSERT counterfactual.description.length >= 20  // no one-word suggestions
  ASSERT counterfactual.description.length <= 200  // prevent explanation leakage
  ASSERT contains_implementation_details(counterfactual)
  ASSERT NOT contains_generic_phrases(counterfactual.description)
```

### Quality Assurance Tests

#### Semantic Uniqueness
```
FOR each pair (counterfactual_a, counterfactual_b):
  similarity = calculate_semantic_similarity(counterfactual_a, counterfactual_b)
  ASSERT similarity < 0.70  // no semantic duplicates
```

#### Priority Score Validation
```
FOR each counterfactual:
  ASSERT counterfactual.priority_score > 0
  ASSERT counterfactual.priority_score <= 2.4  // theoretical maximum

sorted_scores = sort(counterfactuals.map(c => c.priority_score), desc=True)
FOR i in range(len(sorted_scores) - 1):
  ASSERT sorted_scores[i] >= sorted_scores[i+1]  // proper descending order
```

#### Signal Reference Integrity
```
FOR each tier_2_counterfactual:
  IF counterfactual.signal_type == "trait_based":
    ASSERT traits_data.contains(counterfactual.signal_reference.trait_name)
    ASSERT counterfactual.signal_reference.current_score > 0
    ASSERT counterfactual.signal_reference.target_score > counterfactual.signal_reference.current_score

  IF counterfactual.signal_type == "platform_strategic":
    ASSERT gates_data.contains(counterfactual.signal_reference.gate_name)
    ASSERT counterfactual.signal_reference.current_probability < 0.8  // only suggest if room for improvement
```

### Performance & Behavioral Tests

#### Response Time Validation
```
generation_start = timestamp()
counterfactuals = generate_stratified_counterfactuals(input_data)
generation_duration = timestamp() - generation_start

ASSERT generation_duration < 5000  // max 5 seconds (same as current system)
```

#### Determinism Validation
```
result_1 = generate_stratified_counterfactuals(identical_input)
result_2 = generate_stratified_counterfactuals(identical_input)

ASSERT result_1.counterfactuals.length == result_2.counterfactuals.length
ASSERT semantic_equivalence(result_1.counterfactuals, result_2.counterfactuals)
// Note: exact order may vary due to equal priority scores, but content should be equivalent
```

---

## 6. Failure Modes & Safe Degradation

### Signal Availability Degradation

#### Missing Trait Data
**Condition**: Traits analysis unavailable or all traits scored >0.8
**Safe Response**:
1. Generate Tier 2 candidates from psychological triggers instead
2. If psychological module also unavailable, promote highest-scoring Tier 1 candidates to fill Tier 2 quota
3. Maintain tier structure but acknowledge degraded signal intelligence

**Implementation Logic**:
```
IF available_traits.filter(t => t.score < 0.8).length < 2:
  fallback_to_psychological_triggers()
  IF psychological_candidates.length < tier_2_minimum:
    promote_tier_1_to_tier_2(needed_count = tier_2_minimum - psychological_candidates.length)
```

#### Missing Platform Gate Data
**Condition**: Platform gates unavailable or all gates >0.7 probability
**Safe Response**:
1. Generate platform-strategic counterfactuals based on platform defaults instead of measured gates
2. Use generic platform best practices (e.g., "Optimize for platform X engagement patterns")
3. Reduce confidence scores by 0.2 to reflect uncertainty

**Implementation Logic**:
```
IF available_gates.filter(g => g.probability < 0.7).length == 0:
  use_platform_defaults(input.platform)
  apply_confidence_penalty(-0.2)
  mark_as_degraded_mode()
```

#### Missing Psychological Trigger Module
**Condition**: `CounterfactualPsychological` module unavailable or returns no triggers
**Safe Response**:
1. Generate basic psychological counterfactuals using hardcoded patterns
2. Focus on universally applicable triggers (curiosity, social proof)
3. Document degradation in output for debugging

### Insufficient Candidate Generation

#### Too Few Total Candidates (<6 after filtering)
**Condition**: Canonical filtering or quality standards reject too many candidates
**Safe Response**:
1. **Tier 1 Expansion**: Generate additional low-effort candidates (punctuation, formatting)
2. **Constraint Relaxation**: Temporarily reduce confidence threshold from 0.6 to 0.5 for Tier 2
3. **Generic Fallback**: Include 1-2 generic but safe counterfactuals with explicit degradation warning

**Priority Order**:
```
IF total_candidates < 6:
  step1_expand_tier1()  // Add punctuation, spacing, hashtag variants
  IF total_candidates < 6:
    step2_relax_tier2_threshold()  // Lower confidence to 0.5
    IF total_candidates < 6:
      step3_generic_fallback()  // Add generic but safe suggestions
      mark_output_as_degraded()
```

#### Tier Quota Unfulfilled
**Condition**: Cannot meet minimum tier requirements (Tier 1: 2, Tier 2: 2, Tier 3: 1)
**Safe Response**:
1. **Cross-Tier Promotion**: Promote suitable candidates between tiers
2. **Minimum Viable**: Generate minimum required counterfactuals even if quality is compromised
3. **Explicit Communication**: Mark degraded tiers in output

**Tier Balancing Logic**:
```
IF tier_1_candidates.length < 2:
  promote_from_tier_2(confidence_threshold >= 0.8, effort_rating <= 0.3)

IF tier_2_candidates.length < 2:
  promote_from_tier_1(add_signal_attachments = true)
  demote_from_tier_3(reduce_impact_rating = true)

IF tier_3_candidates.length < 1:
  promote_highest_impact_tier_2(impact_threshold = 1.2)
```

### Quality Standard Conflicts

#### Canonical Decision Too Restrictive
**Condition**: Canonical filtering rejects >50% of generated candidates
**Safe Response**:
1. **Language Substitution**: Automatically rewrite rejected candidates using permitted language
2. **Scope Narrowing**: Focus only on technical improvements that don't trigger language restrictions
3. **Graceful Minimum**: Ensure at least 6 counterfactuals even if heavily constrained

**Language Rewriting Example**:
```
IF canonical_decision == "do_not_post" AND candidate.contains("optimize"):
  rewritten_candidate = candidate.replace("optimize", "strengthen")
                                 .replace("maximize", "improve")
                                 .replace("boost", "enhance")
  validate_rewritten_candidate()
```

#### Signal Data Corruption
**Condition**: Trait scores or gate probabilities contain invalid values
**Safe Response**:
1. **Data Sanitization**: Filter out invalid signals (scores <0 or >1)
2. **Conservative Fallback**: Use median values for missing or invalid signals
3. **Degraded Mode**: Continue operation with reduced signal intelligence

### Never Compromise Principles

**Absolute Rules (No Degradation Allowed)**:
1. **Canonical Decision Supremacy**: Never suggest contradictory actions
2. **Count Boundaries**: Always return 6-9 counterfactuals (extend with generic if needed)
3. **Language Safety**: Never allow growth-hack language when canonical decision prohibits
4. **Minimum Quality**: Never return counterfactuals without implementation details

**Graceful Degradation vs Hard Failures**:
- **Graceful**: Signal unavailability, insufficient high-quality candidates, performance constraints
- **Hard Failure**: Canonical contradiction, impossible count requirements, corrupted input data

---

## 7. Open Decisions & Parameters

### Tunable Thresholds (Implementation Decisions Required)

#### Semantic Similarity Threshold
**Current Proposal**: 70%
**Range**: 60-80%
**Impact**: Higher = fewer rejections but more similar counterfactuals, Lower = more rejections but higher diversity
**Recommendation**: Start with 70%, monitor duplication complaints, adjust accordingly

#### Signal Strength Cutoffs
**Trait Improvability Range**: Currently 0.4-0.8
**Alternative Ranges**: 0.3-0.7 (more aggressive) or 0.5-0.85 (more conservative)
**Platform Gate Near-Miss Range**: Currently 0.3-0.7
**Decision Needed**: Validate ranges against real analysis data during implementation

#### Confidence Thresholds by Tier
**Current Proposal**: Tier 1 (≥0.80), Tier 2 (≥0.60), Tier 3 (≥0.50)
**Alternative**: Tier 1 (≥0.75), Tier 2 (≥0.65), Tier 3 (≥0.45) - slightly more permissive
**Decision Needed**: Benchmark against current system output quality

#### Priority Score Coefficient Weights
**Impact Weight**: Currently 1.0 (full weight)
**Confidence Weight**: Currently 1.0 (full weight)
**Effort Penalty**: Currently 0.3 (30% max penalty)
**Signal Multiplier Range**: Currently 1.0-1.4
**Decision Needed**: Tune based on user preference testing

### Default Values (Implementation Constants)

#### Generation Limits
```
MAX_CANDIDATES_PER_SOURCE = 3  // prevent any single source dominating
MAX_TRAIT_CANDIDATES = 5       // avoid trait overload
MAX_GATE_CANDIDATES = 3        // focus on most promising gates
MAX_PSYCHOLOGICAL_CANDIDATES = 4  // balance psychological diversity
```

#### Language Pattern Libraries
**Quality Language Set**: [strengthen, improve, address, enhance, refine, clarify, adjust, modify]
**Prohibited Language Set**: [maximize, optimize, boost, viral, growth-hack, engagement-hack]
**Decision Needed**: Expand sets based on real content analysis

#### Tier Distribution Preferences
**Current**: Tier 1 (2-3), Tier 2 (2-4), Tier 3 (1-3) = 6-9 total
**Alternative Conservative**: Tier 1 (3), Tier 2 (3), Tier 3 (1) = 7 total
**Alternative Aggressive**: Tier 1 (2), Tier 2 (4), Tier 3 (2) = 8 total
**Decision Needed**: User testing to determine optimal balance

### Implementation Architecture Decisions

#### Signal Data Integration Point
**Option A**: Modify `CounterfactualEngine.analyze()` to accept traits/gates as parameters
**Option B**: Create new `StratifiedCounterfactualEngine` as wrapper around existing engine
**Option C**: Replace existing engine entirely with stratified implementation
**Recommendation**: Option B for safer migration path

#### Caching Strategy
**Trait Caching**: Cache improvable traits per analysis to avoid recalculation
**Gate Caching**: Cache near-miss gates per platform/analysis
**Candidate Caching**: Cache generated candidates for identical input
**Decision Needed**: Define cache invalidation rules and storage location

#### Error Handling Philosophy
**Strict Mode**: Reject analysis if any tier quota cannot be filled
**Graceful Mode**: Fill quotas with degraded quality, mark as degraded
**Hybrid Mode**: Strict for critical constraints, graceful for quality preferences
**Recommendation**: Hybrid mode with explicit degradation marking

### Configuration Management

#### Runtime Configuration Options
```yaml
counterfactual_strategy:
  semantic_similarity_threshold: 0.70
  tier_confidence_thresholds:
    tier_1: 0.80
    tier_2: 0.60
    tier_3: 0.50
  trait_improvability_range: [0.4, 0.8]
  gate_near_miss_range: [0.3, 0.7]
  priority_score_weights:
    impact: 1.0
    confidence: 1.0
    effort_penalty: 0.3
    signal_multiplier_max: 1.4
```

**Decision Needed**: Define which parameters should be runtime-configurable vs compile-time constants

---

## 8. Final Recommendation

### Implementation Readiness Assessment

**✅ READY FOR IMPLEMENTATION**

The stratified counterfactual model design is **implementation-ready** with all critical design decisions resolved and deterministic logic specified.

**Evidence of Readiness**:
1. **Complete Pipeline**: 7-stage deterministic flow with explicit decision logic at each stage
2. **Signal Integration**: Clear wiring logic for traits, gates, and psychological triggers with conflict resolution
3. **Quality Assurance**: Comprehensive acceptance criteria translatable to automated tests
4. **Failure Handling**: Graceful degradation logic for all identified failure modes
5. **Parameter Framework**: Tunable thresholds identified with reasonable defaults

### First Coding Step Recommendation

**Start with Option B: Wrapper Approach**

```elixir
# NEW: lib/sparkline/core/stratified_counterfactual_engine.ex
defmodule Sparkline.Core.StratifiedCounterfactualEngine do
  @moduledoc """
  Stratified counterfactual generation with 3-tier architecture
  Wraps existing CounterfactualEngine for backward compatibility
  """

  def analyze(distribution, features, platform, current_time, traits_data, gates_data) do
    # Stage 1: Generate candidates from all sources
    candidates = generate_all_candidates(distribution, features, platform, current_time, traits_data, gates_data)

    # Stage 2-7: Stratified pipeline
    processed_counterfactuals = candidates
    |> filter_by_canonical_decision()
    |> assign_tiers()
    |> attach_signals()
    |> rank_and_balance()
    |> apply_constraints()
    |> format_output()

    %{counterfactuals: processed_counterfactuals, ...}
  end
end
```

**Reasoning**: This approach allows gradual migration, A/B testing, and rollback capability while preserving existing functionality.

### Development Phase Recommendations

#### Phase 1: Core Pipeline (Week 1-2)
1. Implement `StratifiedCounterfactualEngine` wrapper
2. Build 7-stage pipeline with basic logic
3. Integration with existing `core_engine.ex` call site
4. Basic acceptance criteria tests

#### Phase 2: Signal Integration (Week 2-3)
1. Wire trait data from analysis pipeline
2. Wire platform gate data
3. Integrate `CounterfactualPsychological` module
4. Implement signal-to-counterfactual generation logic

#### Phase 3: Quality & Polish (Week 3-4)
1. Implement complete priority scoring algorithm
2. Add semantic similarity deduplication
3. Implement graceful degradation logic
4. Performance optimization and caching

#### Phase 4: Validation & Rollout (Week 4-5)
1. Comprehensive test suite covering all acceptance criteria
2. A/B testing framework for comparing with current system
3. Performance benchmarking (target: <5s generation time)
4. Production rollout with feature flag

### Implementation Cautions

#### Critical Risk Areas
1. **Performance Degradation**: Stratified system generates more candidates initially - monitor generation time
2. **Signal Data Dependencies**: System depends on traits/gates being available - implement robust fallbacks
3. **Backward Compatibility**: Ensure response format changes don't break existing API consumers
4. **Canonical Logic Complexity**: Language filtering requires careful testing across all canonical decisions

#### Success Metrics (Monitor During Implementation)
1. **Quality Improvement**: User satisfaction with counterfactual relevance and diversity
2. **Count Consistency**: ≥98% of responses contain 6-9 counterfactuals
3. **Performance Maintenance**: ≤5 second generation time in 95th percentile
4. **Signal Utilization**: ≥70% of Tier 2 counterfactuals successfully attach signals

#### Rollback Plan
If production issues emerge, implement **circuit breaker pattern**:
- Monitor error rate, response time, user satisfaction
- Automatic fallback to existing `CounterfactualEngine.analyze()` if thresholds exceeded
- Gradual re-enablement with progressive traffic percentage

**Part 2 complete. Ready for implementation planning.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
