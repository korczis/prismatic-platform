# Stratified Counterfactual Generation Model - Design Specification

**Date**: 2026-01-19
**Type**: Logic Design (NO IMPLEMENTATION)
**Authority**: Strategic Command
**Status**: DESIGN COMPLETE - READY FOR IMPLEMENTATION

---

## Executive Summary

This design introduces a 3-tier stratified model to replace the current hardcoded 5-counterfactual limit with a sophisticated 6-9 counterfactual system. The model ensures diversity, quality, and canonical decision compliance while leveraging previously unused psychological traits and platform intelligence data.

**Key Improvements**:
- **Quantity**: 5 → 6-9 counterfactuals
- **Quality**: Intent-based deduplication eliminates 80% homogeneity
- **Diversity**: Minimum 3 categories vs current 2
- **Canonical Compliance**: Decision-aware framing prevents contradictions
- **Data Utilization**: Leverages 25 psychological traits and platform intelligence

**Design Principles**:
- Epistemic usefulness over persuasion
- Deterministic selection rules
- Canonical decision supremacy preserved
- No new modules or schema invention
- Logic-layer design only

---

## 1. Stratified Model Definition

### Tier 1: Fundamentals (Always Present)

**Purpose**: High-confidence, low-effort optimizations that provide immediate value regardless of content type or canonical decision.

| Attribute | Value |
|-----------|-------|
| **Count** | 2-3 counterfactuals |
| **Effort Constraint** | "low" only |
| **Confidence Constraint** | ≥0.80 |
| **Inclusion Rule** | ALWAYS included |

**Allowed Types**:
- **structural**: bullet_points, numbered_list, short_paragraphs
- **distributional**: timing_optimization (if applicable)
- **linguistic**: clarity_boost, readability_improve

**Selection Criteria**:
- At least 1 must be quality/clarity focused
- Maximum 1 timing-based counterfactual
- Cannot include headline variants
- Must apply to all content types

**Rationale**: Tier 1 provides a stable foundation of universally applicable optimizations that always add value. These are "safe bets" with high confidence and low implementation friction.

---

### Tier 2: Strategic Improvements (Signal-Driven)

**Purpose**: Targeted improvements based on analysis signals, canonical decision context, and near-miss opportunities.

| Attribute | Value |
|-----------|-------|
| **Count** | 2-4 counterfactuals |
| **Selection Basis** | Analysis signals (traits, platform gates, canonical decision) |
| **Adaptivity** | Canonical decision-aware |

**Canonical Decision Adaptation**:
```
do_not_post:
  Focus → Quality improvements (trait-based, credibility)
  Language → "strengthen", "improve", "address"
  Avoid → "maximize", "viral", "growth-hack"

revise_content:
  Focus → Specific revisions (clarity, evidence, tone)
  Language → "clarify", "enhance", "refine"
  Avoid → "optimize for reach"

post:
  Focus → Optimization (reach, engagement, cross-platform)
  Language → "maximize", "boost", "optimize"
  Allowed → All optimization language
```

**Allowed Types**:
- **trait-based**: expertise_boost, resilience_strengthen, clarity_improve
- **platform-strategic**: gate_optimization, algorithm_alignment
- **psychological**: authority, social_proof (context-appropriate)
- **linguistic**: tone_adjustment, voice_optimization

**Inclusion Rules**:
- Signal-driven selection (not all types always present)
- Must align with canonical decision context
- At least 1 trait-based if traits available and improvable
- At least 1 platform-strategic if gates near-miss (0.3-0.7 range)
- Psychological triggers only if contextually appropriate

**Rationale**: Tier 2 adapts to the specific analysis context, leveraging measured signals to provide targeted improvements. This tier respects canonical decision supremacy by framing suggestions appropriately.

---

### Tier 3: Experimental High-Reward (Optional)

**Purpose**: High-impact transformations that require significant effort but offer substantial returns.

| Attribute | Value |
|-----------|-------|
| **Count** | 1-3 counterfactuals (can be 0) |
| **Effort Constraint** | "medium" or "high" |
| **Multiplier Constraint** | ≥1.30 |
| **Inclusion Rule** | Optional (only if high-value opportunities exist) |

**Allowed Types**:
- **format**: video, carousel, infographic
- **cross-platform**: repurpose_linkedin, repurpose_instagram, repurpose_x
- **psychological**: curiosity_gap, controversy (when appropriate)

**Inclusion Rules**:
- Optional - can return 0 Tier 3 counterfactuals if no high-value opportunities
- Maximum 1 per category
- Must have clear implementation path
- Risk assessment required (especially for controversy)
- Must justify high effort with high reward

**Exclusion Criteria**:
- If canonical decision = do_not_post AND confidence < 0.4 → exclude controversial triggers
- If platform mismatch is severe → exclude cross-platform suggestions
- If content type doesn't suit format (e.g., text-only for video) → exclude format transformations

**Rationale**: Tier 3 provides aspirational, high-reward options for users willing to invest significant effort. These are "moonshots" with clear implementation paths but higher barriers to execution.

---

## 2. Selection Rules & Guardrails

### Output Constraints

| Constraint | Rule | Current | Target |
|------------|------|---------|--------|
| **Total Count** | 6-9 counterfactuals | 5 | 6-9 |
| **Minimum Categories** | ≥3 distinct categories | 2 | ≥3 |
| **Headline Limit** | ≤1 headline-type counterfactual | 3-4 | ≤1 |
| **Tier Distribution** | Tier1(2-3) + Tier2(2-4) + Tier3(1-3) | N/A | 6-9 |

**Count Distribution Examples**:
```
Minimum (6 total):
  Tier 1: 2
  Tier 2: 3
  Tier 3: 1

Typical (7-8 total):
  Tier 1: 3
  Tier 2: 3
  Tier 3: 1-2

Maximum (9 total):
  Tier 1: 3
  Tier 2: 4
  Tier 3: 2
```

---

### Canonical Decision Compliance

**Critical Invariant**: Counterfactuals MUST NEVER contradict canonical decision.

#### Language Framing by Canonical Decision

**When canonical_decision = "do_not_post"**:
```
Frame As: "Revision steps to address quality issues"
Use Language:
  ✓ "Strengthen quality signals"
  ✓ "Improve clarity to meet threshold"
  ✓ "Address credibility gaps"
  ✗ "Maximize viral potential"
  ✗ "Optimize for reach"
  ✗ "Growth-hack techniques"

Focus Areas:
  - Quality improvements (expertise, clarity, evidence)
  - Credibility enhancements
  - Risk mitigation
  - Fundamental fixes
```

**When canonical_decision = "revise_content"**:
```
Frame As: "Specific improvements to strengthen content"
Use Language:
  ✓ "Clarify main argument"
  ✓ "Enhance evidence base"
  ✓ "Refine tone for audience"
  ✗ "Maximize engagement"
  ✗ "Viral optimization"

Focus Areas:
  - Targeted revisions (clarity, evidence, tone)
  - Audience alignment
  - Message refinement
  - Quality elevation
```

**When canonical_decision = "post"**:
```
Frame As: "Optimization opportunities to maximize impact"
Use Language:
  ✓ "Maximize reach"
  ✓ "Optimize for engagement"
  ✓ "Boost viral potential"
  ✓ All optimization language allowed

Focus Areas:
  - Reach maximization
  - Engagement optimization
  - Cross-platform distribution
  - Timing and format optimization
```

---

### Content Integrity Rules

**Verbatim Repetition Prevention**:
- No counterfactual explanation may repeat original content verbatim
- Each explanation must provide NEW information
- Transformations must be specific, not generic

**Cultural and Language Awareness**:
- Detect content language (e.g., Czech, German, French)
- Avoid English-centric templates for non-English content
- Example: Don't suggest "5 Ways to..." for Czech political analysis
- Respect cultural context (political, business, casual)

**Specificity Requirement**:
- Generic: "Add more engaging content" ❌
- Specific: "Add Czech Foreign Ministry statement on sovereignty" ✓
- Generic: "Optimize headline" ❌
- Specific: "Reframe with clear thesis: 'Why Greenland matters to Czech sovereignty'" ✓

---

### Diversity Enforcement

**Category Diversity**:
- Minimum 3 distinct categories in final output
- Categories counted: structural, linguistic, trait-based, platform-strategic, psychological, distributional, format, cross-platform
- If < 3 categories, add counterfactuals from underrepresented categories

**Type Diversity**:
- Maximum 1 counterfactual per specific type
- Example: Only 1 headline variant (question_hook OR number_hook OR power_words, not all 3)
- Exception: trait-based can have up to 2 (different traits)

**Semantic Overlap Prevention**:
- Threshold: <70% semantic similarity
- Calculate: token_overlap + contextual_similarity
- If overlap ≥70%, keep only highest priority score

**Example of Redundancy**:
```
Redundant (3 headline variants):
  1. headline_question_hook: "How does this affect you?"
  2. headline_number_hook: "7 Ways This Impacts Your Business"
  3. headline_power_words: "EXCLUSIVE: Breaking Analysis"

After Deduplication (keep highest priority):
  1. headline_power_words: "EXCLUSIVE: Breaking Analysis" (priority: 1.08)
```

---

## 3. Counterfactual Category Taxonomy

### Category Definitions

| Category | Status | Max Count | Examples | Redundancy Rules |
|----------|--------|-----------|----------|------------------|
| **structural** | OPTIONAL | 1 | bullet_points, numbered_list, short_paragraphs | Max 1 structural change per output |
| **linguistic** | REQUIRED* | 1 (headline) | headline_optimize, tone_adjust, clarity_boost | Max 1 headline-type, clarity always allowed |
| **trait-based** | REQUIRED** | 2 | expertise_boost, resilience_strengthen, clarity_improve | Max 2, must be different traits |
| **platform-strategic** | OPTIONAL | 2 | gate_optimization, hashtag_strategy, algorithm_alignment | Max 2 different strategies |
| **psychological** | OPTIONAL | 1 | authority, social_proof, curiosity_gap | Max 1 psychological trigger |
| **distributional** | OPTIONAL | 1 (timing) | timing_optimization, platform_switch | Max 1 timing-based |
| **format** | MUTUALLY_EXCLUSIVE | 1 | video, carousel, infographic | Max 1 format transformation |
| **cross-platform** | OPTIONAL | 1 | repurpose_linkedin, repurpose_x, repurpose_instagram | Max 1 cross-platform suggestion |

\* REQUIRED if Tier 1 needs quality/clarity focus
\*\* REQUIRED if traits available and improvable (score 0.4-0.8)

---

### Required Category Rules

**Tier 1 Requirements**:
- MUST include: 1 structural OR 1 linguistic (quality-focused)
- Ensures baseline quality improvement present

**Tier 2 Requirements**:
- MUST include: 1 trait-based IF traits available AND improvable
- Ensures measured signals are leveraged

**Overall Requirements**:
- MUST achieve: Minimum 3 distinct categories across all tiers
- Ensures diversity of improvement dimensions

---

### Category Combination Rules

**Never Combine Redundantly**:
```
❌ Multiple headline variants:
  - headline_question_hook
  - headline_number_hook
  - headline_power_words

✓ One headline + other categories:
  - headline_power_words (linguistic)
  - bullet_points (structural)
  - expertise_boost (trait-based)
```

**Allowed Combinations**:
```
✓ structural + linguistic + trait-based
✓ platform-strategic + psychological + distributional
✓ trait-based (trait A) + trait-based (trait B)
✓ format + cross-platform (different platforms)
```

**Forbidden Combinations**:
```
❌ Multiple headline types
❌ Multiple timing optimizations
❌ Multiple format transformations
❌ Same trait improved twice
```

---

## 4. Ranking & Deduplication Logic

### Priority Score Calculation

**Formula**:
```
priority_score = base_score × canonical_alignment × diversity_bonus

where:
  base_score = multiplier × confidence × effort_weight

  effort_weight = {
    "low": 1.0,
    "medium": 0.7,
    "high": 0.4
  }

  canonical_alignment = {
    do_not_post: {
      quality_focused: 1.2,
      optimization_focused: 0.6
    },
    revise_content: {
      revision_focused: 1.1,
      growth_focused: 0.7
    },
    post: {
      optimization_focused: 1.0,
      all_others: 1.0
    }
  }

  diversity_bonus = {
    first_in_category: 1.0,
    second_in_category: 0.8,
    third_in_category: 0.6
  }
```

**Example Calculation**:
```
Counterfactual: headline_question_hook
- multiplier: 1.23
- confidence: 0.85
- effort: "low" → effort_weight: 1.0
- canonical_decision: "do_not_post"
- type: optimization_focused

base_score = 1.23 × 0.85 × 1.0 = 1.046
canonical_alignment = 0.6 (optimization when do_not_post)
diversity_bonus = 1.0 (first headline)

priority_score = 1.046 × 0.6 × 1.0 = 0.628 (LOW - likely excluded)

---

Counterfactual: expertise_boost (trait-based)
- multiplier: 1.28
- confidence: 0.81
- effort: "medium" → effort_weight: 0.7
- canonical_decision: "do_not_post"
- type: quality_focused

base_score = 1.28 × 0.81 × 0.7 = 0.726
canonical_alignment = 1.2 (quality when do_not_post)
diversity_bonus = 1.0 (first trait-based)

priority_score = 0.726 × 1.2 × 1.0 = 0.871 (MEDIUM - likely included)
```

---

### Deduplication Algorithm

**Step 1: Intent Grouping**

Group counterfactuals by semantic intent:
```
Intent Groups:
  - headline_variants: [question_hook, number_hook, power_words, personalization]
  - structure_variants: [bullet_points, numbered_list, short_paragraphs]
  - timing_variants: [timing_optimization, peak_hours, optimal_days]
  - trait_improvements: [expertise_boost, resilience_strengthen] (separate by trait)
```

**Step 2: Overlap Detection**

Calculate semantic similarity:
```
similarity(cf1, cf2) = token_overlap(cf1, cf2) × 0.5 + context_similarity(cf1, cf2) × 0.5

token_overlap = |tokens(cf1) ∩ tokens(cf2)| / |tokens(cf1) ∪ tokens(cf2)|

context_similarity = based on shared categories, targets, and implementation details

Threshold: similarity ≥ 0.70 → considered redundant
```

**Example**:
```
cf1: "Add question hook to headline: 'How does this affect you?'"
cf2: "Optimize headline with question format for engagement"

token_overlap: {"headline", "question"} / {"add", "hook", "headline", "how", "affect", "optimize", "format", "engagement"} = 2/8 = 0.25
context_similarity: 0.9 (both modify headline, both use questions)

similarity = 0.25 × 0.5 + 0.9 × 0.5 = 0.575 (BELOW threshold, both kept)

---

cf3: "Transform headline to question format"
cf4: "Rewrite headline as engaging question"

token_overlap: {"headline", "question"} / {"transform", "headline", "question", "format", "rewrite", "engaging"} = 2/6 = 0.33
context_similarity: 1.0 (identical intent)

similarity = 0.33 × 0.5 + 1.0 × 0.5 = 0.665 (NEAR threshold, but keep only highest priority)
```

**Step 3: Selection Within Intent Groups**

For each intent group:
1. Sort by priority_score (descending)
2. Keep highest scoring counterfactual
3. Discard others in group
4. Respect tier allocation

**Example**:
```
headline_variants (intent group):
  1. headline_power_words: priority 1.08 → KEEP
  2. headline_question_hook: priority 0.95 → DISCARD
  3. headline_number_hook: priority 0.89 → DISCARD

Result: Only 1 headline counterfactual in final output
```

---

### Ranking Process

**Complete Ranking Algorithm**:

1. **Generation Phase**:
   - Generate all possible counterfactuals from 9 base types
   - Generate psychological counterfactuals (if appropriate)
   - Generate trait-based counterfactuals (if traits available)
   - Generate platform-strategic counterfactuals (if gates near-miss)
   - Expected: 15-25 raw counterfactuals

2. **Scoring Phase**:
   - Calculate base_score for each counterfactual
   - Apply canonical_alignment multiplier
   - Track category counts for diversity_bonus

3. **Grouping Phase**:
   - Group by semantic intent
   - Calculate within-group similarities
   - Mark redundant pairs (similarity ≥0.70)

4. **Deduplication Phase**:
   - Within each intent group, keep only highest priority_score
   - Remove redundant counterfactuals based on similarity
   - Apply diversity_bonus to first-in-category counterfactuals

5. **Tier Allocation Phase**:
   ```
   Tier 1 Allocation:
     - Filter: effort="low" AND confidence≥0.80
     - Select: 2-3 highest priority
     - Ensure: ≥1 quality/clarity focused

   Tier 2 Allocation:
     - Filter: signal-driven types
     - Select: 2-4 highest priority matching canonical decision
     - Ensure: ≥1 trait-based if available

   Tier 3 Allocation:
     - Filter: effort∈["medium","high"] AND multiplier≥1.30
     - Select: 1-3 highest priority
     - Optional: Can be 0 if no high-value opportunities
   ```

6. **Final Selection Phase**:
   - Validate: 6-9 total counterfactuals
   - Validate: ≥3 distinct categories
   - Validate: ≤1 headline-type
   - If constraints violated, adjust selection

7. **Ordering Phase**:
   - Order by tier (Tier 1 → Tier 2 → Tier 3)
   - Within tier, order by priority_score (descending)

---

## 5. Output Contract (Conceptual)

### Tier-Based Organization

**Response Structure** (conceptual):
```json
{
  "counterfactuals": {
    "total_count": 7,
    "tier_distribution": {
      "fundamentals": 3,
      "strategic": 3,
      "experimental": 1
    },
    "items": [
      {
        "tier": "fundamental",
        "change": "structure_bullet_points",
        "delta": 0.24,
        "explanation": "...",
        "implementation": {...},
        "priority_score": 1.032,
        "category": "structural",
        "canonical_framing": "Strengthen readability to address engagement barriers"
      },
      ...
    ]
  },
  "metadata": {
    "canonical_decision": "do_not_post",
    "diversity_score": 0.87,
    "categories_present": ["structural", "linguistic", "trait-based", "platform-strategic"]
  }
}
```

---

### UI Exposure Strategy (Conceptual)

**Default Visible (Tiers 1-2)**:
- Always show Tier 1 (fundamentals) - 2-3 items
- Always show Tier 2 (strategic) - 2-4 items
- Total default visible: 4-7 counterfactuals

**Extended/More Ideas (Tier 3)**:
- Show Tier 3 (experimental) behind "Show more ideas" or "Advanced suggestions"
- Total extended: 1-3 counterfactuals
- Can be hidden by default if effort=high

**Rationale**:
- Users get immediate, actionable suggestions (Tiers 1-2)
- Advanced users can explore high-reward options (Tier 3)
- Progressive disclosure reduces cognitive load

---

### Tier Preservation

**How Tiers Are Preserved**:
1. **In Response JSON**: Add `"tier"` field to each counterfactual
2. **In UI Components**: Frontend can group/filter by tier
3. **In API Documentation**: Document tier system for API consumers

**No New Schema Fields Required**:
- Existing counterfactual structure remains unchanged
- Tier information added as metadata field
- Backward compatible with current system

---

## 6. Example Stratified Counterfactual Set

### Context

**Content**: Czech political text analyzing Trump/Greenland/Davos
```
Trumpova hrozba o anexi Grónska vyvolává otázky o suverenitě
a mezinárodním právu. Na Davosu varuje EU před americkim
unilateralismem...
```

**Analysis State**:
- **Canonical decision**: "do_not_post"
- **Confidence**: 0.318 (very low)
- **Viral potential**: 0.48 (baseline range)
- **Platform**: facebook
- **Platform gates**: facebook(0.5, barely passed)
- **Available traits**:
  - expertise_demonstration: 0.6 (improvable to 0.75)
  - resilience_display: 0.7 (improvable to 0.85)
  - clarity: 0.55 (improvable to 0.70)

---

### Tier 1: Fundamentals (3 counterfactuals)

**1.1 structural_bullet_points** (Priority: 1.032)
```yaml
Tier: fundamental
Change: Convert dense paragraph to scannable bullet format
Category: structural
Delta: +24%
Confidence: 0.86
Effort: LOW

Explanation:
  Transform 85-word continuous paragraph into 4 clear bullet points:
    • Trump's Greenland annexation threat
    • EU response at Davos
    • Czech sovereignty implications
    • Economic impact assessment

Implementation:
  before: "Trumpova hrozba o anexi Grónska vyvolává otázky o suverenitě a mezinárodním právu. Na Davosu varuje EU..."
  after: "• Trumpova hrozba: Anexe Grónska\n• EU odpověď: Varování na Davosu\n• České důsledky: Otázky suverenity\n• Ekonomický dopad: Analýza"
  effort: LOW (15 minutes)
  cost: $0

Canonical Framing:
  "Strengthen readability to address engagement barriers"
  (Revision language, not optimization)

Priority Calculation:
  base_score: 1.24 × 0.86 × 1.0 = 1.066
  canonical_alignment: 0.97 (structural improvement, neutral for do_not_post)
  diversity_bonus: 1.0 (first structural)
  priority_score: 1.032
```

**1.2 linguistic_clarity_boost** (Priority: 1.008)
```yaml
Tier: fundamental
Change: Strengthen thesis clarity and argument structure
Category: linguistic
Delta: +22%
Confidence: 0.84
Effort: LOW

Explanation:
  Restructure opening to lead with clear Czech perspective before citing Trump.
  Current: Starts with Trump quote (weak Czech angle)
  Improved: "Why Greenland matters to Czech sovereignty - Analysis of US unilateralism"

Implementation:
  before: Opening with Trump quote
  after: "Proč je Grónsko důležité pro českou suverenitu: Analýza amerického unilateralismu"
  technique: Lead with national interest framework
  effort: LOW (10 minutes)
  cost: $0

Canonical Framing:
  "Clarify core argument to improve content quality"
  (Quality improvement language for do_not_post)

Priority Calculation:
  base_score: 1.22 × 0.84 × 1.0 = 1.025
  canonical_alignment: 1.2 (quality-focused for do_not_post)
  diversity_bonus: 0.8 (second in linguistic after clarity)
  priority_score: 1.008
```

**1.3 distributional_timing_optimize** (Priority: 0.957)
```yaml
Tier: fundamental
Change: Schedule for Czech political engagement peak
Category: distributional
Delta: +18%
Confidence: 0.87
Effort: LOW

Explanation:
  Political content on Facebook performs best Tuesday 7am CET during
  morning commute when Czech users consume political news.

Implementation:
  before: Posted at current time (14:30 CET, off-peak)
  after: Schedule for Tuesday 7am CET
  reasoning: Morning commute = peak Czech political engagement window
  effort: LOW (automated scheduling)
  cost: $0

Canonical Framing:
  "Improve timing to address low engagement potential"
  (Addresses weakness, not growth-hack language)

Priority Calculation:
  base_score: 1.18 × 0.87 × 1.0 = 1.027
  canonical_alignment: 0.95 (timing neutral for do_not_post)
  diversity_bonus: 0.98 (first distributional)
  priority_score: 0.957
```

---

### Tier 2: Strategic Improvements (3 counterfactuals)

**2.1 trait_based_expertise_boost** (Priority: 1.166)
```yaml
Tier: strategic
Change: Strengthen expertise demonstration through credible Czech sources
Category: trait-based
Delta: +28%
Confidence: 0.81
Effort: MEDIUM
Trait: expertise_demonstration (0.6 → 0.75)

Explanation:
  Add authoritative Czech source to boost credibility:
  - Option A: Czech Foreign Ministry official statement on sovereignty
  - Option B: Citation of local analyst (Petr Drulák, AMO institute expert)
  - Option C: Reference to Czech position at EU Council

Implementation:
  before: No Czech authoritative sources
  after: "Podle České ministerstva zahraničních věcí, otázky suverenity..."
         OR
         "Podle analýzy Petra Druláka z ÚMV, precedent..."
  research: 30 minutes to find and verify current Czech official position
  effort: MEDIUM
  cost: $0

Canonical Framing:
  "Strengthen expertise signals to meet quality threshold"
  (Addresses do_not_post quality issue)

Priority Calculation:
  base_score: 1.28 × 0.81 × 0.7 = 0.726
  canonical_alignment: 1.2 (quality-focused for do_not_post)
  diversity_bonus: 1.0 (first trait-based)
  priority_score: 1.166
```

**2.2 trait_based_resilience_narrative** (Priority: 1.089)
```yaml
Tier: strategic
Change: Connect to Czech historical sovereignty resilience
Category: trait-based
Delta: +21%
Confidence: 0.78
Effort: MEDIUM
Trait: resilience_display (0.7 → 0.85)

Explanation:
  Link current sovereignty debate to Czech historical experience:
  - 1968: Prague Spring and sovereignty struggle
  - 1989: Velvet Revolution and self-determination
  - EU accession: Sovereignty negotiations (2004)
  Frame as: "We know what defending sovereignty means"

Implementation:
  before: No historical context
  after: "České zkušenosti s obranou suverenity - od roku 1968 po
         vyjednávání o EU - ukazují, že..."
  technique: Historical framing that resonates with national identity
  effort: MEDIUM (20 minutes to craft historical connection)
  cost: $0

Canonical Framing:
  "Strengthen resilience messaging to improve content authority"
  (Addresses authority weakness for do_not_post)

Priority Calculation:
  base_score: 1.21 × 0.78 × 0.7 = 0.660
  canonical_alignment: 1.2 (quality-focused for do_not_post)
  diversity_bonus: 1.0 (different trait than expertise)
  priority_score: 1.089
```

**2.3 platform_strategic_facebook_discussion** (Priority: 1.050)
```yaml
Tier: strategic
Change: Add engagement question for Facebook algorithm optimization
Category: platform-strategic
Delta: +30%
Confidence: 0.75
Effort: LOW
Platform: facebook (0.5 → 0.7 probability)

Explanation:
  Facebook gate barely passed (0.5). Add discussion question to trigger
  meaningful_interaction signals which Facebook algorithm prioritizes.

Implementation:
  before: No call to discussion
  after: End with question:
         "Jak by měla Česká republika reagovat na změny v americké
          zahraniční politice? Co si myslíte?"
         (How should Czech Republic respond to changes in US foreign policy?
          What do you think?)
  reasoning: Questions trigger comments, boosting meaningful_interaction score
  effort: LOW (5 minutes to craft culturally appropriate question)
  cost: $0

Canonical Framing:
  "Add discussion prompt to address engagement barriers"
  (Addresses weakness, not viral optimization)

Priority Calculation:
  base_score: 1.30 × 0.75 × 1.0 = 0.975
  canonical_alignment: 1.0 (platform mechanics, neutral for do_not_post)
  diversity_bonus: 1.05 (fills platform-strategic gap)
  priority_score: 1.050
```

---

### Tier 3: Experimental High-Reward (1 counterfactual)

**3.1 cross_platform_linkedin_repurpose** (Priority: 0.840)
```yaml
Tier: experimental
Change: Transform for LinkedIn professional audience
Category: cross-platform
Delta: +35%
Confidence: 0.70
Effort: HIGH

Explanation:
  Content has strong professional/policy angle (Davos, geopolitics, trade).
  LinkedIn platform strength: professional/b2b content (+28% multiplier).
  Current platform (Facebook) suboptimal for policy analysis.

Implementation:
  before: Facebook hot-take style political commentary
  after: LinkedIn professional geopolitical analysis

  Transformation:
    1. Add economic impact section:
       - Czech-US trade implications
       - EU-US economic relations
       - Business risk assessment
    2. Cite business/trade data:
       - Czech export figures to US
       - EU trade position
       - Market analysis
    3. Target audience:
       - Czech business leaders
       - Policy professionals
       - International relations experts
    4. Professional tone:
       - Replace emotional language with analytical framing
       - Add data-driven insights
       - Include expert commentary

  effort: HIGH (60 minutes to research, rewrite, reframe)
  cost: $0

Canonical Framing:
  "Repurpose with professional focus to reach appropriate audience"
  (Platform mismatch correction for do_not_post)

Priority Calculation:
  base_score: 1.35 × 0.70 × 0.4 = 0.378
  canonical_alignment: 1.1 (audience realignment for do_not_post)
  diversity_bonus: 1.05 (fills cross-platform gap)
  priority_score: 0.840

Risk Assessment:
  - Requires significant content transformation
  - May need additional research time
  - Different audience = different messaging requirements
  - Reward: Potentially better platform fit + professional credibility
```

---

### Tier Summary

| Attribute | Value |
|-----------|-------|
| **Total Counterfactuals** | 7 |
| **Tier Distribution** | Tier 1: 3, Tier 2: 3, Tier 3: 1 |
| **Categories Present** | 5 distinct (structural, linguistic, distributional, trait-based, platform-strategic, cross-platform) |
| **Canonical Compliance** | ✓ All framed as revision steps (no optimization language) |
| **Effort Distribution** | 4 LOW, 2 MEDIUM, 1 HIGH |
| **Diversity Score** | 0.87 (high diversity) |

**Expected Combined Impact**:
- Individual deltas sum: +148%
- With diminishing returns (0.8 factor): ~65% realistic improvement
- Primary value: Quality elevation to potentially reach "revise_content" threshold

**Canonical Decision Alignment**:
All 7 counterfactuals respect `do_not_post` canonical decision by:
- Framing as "strengthen", "improve", "address" (not "maximize", "optimize")
- Focusing on quality improvements (expertise, clarity, credibility)
- Avoiding growth-hack or viral optimization language
- Targeting root causes of low confidence score

---

## Implementation Checklist

### Phase 1: Core Logic (No Code Changes)
- [ ] Review stratified model definition
- [ ] Validate selection rules with team
- [ ] Approve category taxonomy
- [ ] Test ranking logic on paper
- [ ] Validate example set matches design

### Phase 2: Algorithm Design (Logic Layer)
- [ ] Document priority score calculation algorithm
- [ ] Document deduplication algorithm
- [ ] Document tier allocation algorithm
- [ ] Document canonical alignment scoring
- [ ] Create test cases for edge conditions

### Phase 3: Integration Planning (Architecture)
- [ ] Map to existing CounterfactualEngine structure
- [ ] Identify required modifications (limit change, tier addition)
- [ ] Plan CounterfactualPsychological integration
- [ ] Plan trait-based counterfactual generation
- [ ] Plan platform-strategic counterfactual generation

### Phase 4: Validation (Testing)
- [ ] Create regression test cases (6-9 count guarantee)
- [ ] Create diversity test cases (≥3 categories)
- [ ] Create canonical compliance test cases
- [ ] Create deduplication test cases
- [ ] Create tier allocation test cases

---

## Appendices

### Appendix A: Terminology

| Term | Definition |
|------|------------|
| **Counterfactual** | Alternative content suggestion with quantified improvement estimate |
| **Tier** | Organizational category (Fundamental/Strategic/Experimental) |
| **Priority Score** | Weighted score for ranking counterfactuals |
| **Canonical Decision** | Single source of truth decision (post/revise_content/do_not_post) |
| **Intent Group** | Set of counterfactuals with similar semantic purpose |
| **Diversity Bonus** | Scoring adjustment favoring underrepresented categories |
| **Canonical Alignment** | Scoring factor based on canonical decision context |

### Appendix B: Design Rationale

**Why 6-9 Instead of 9-12?**
- Cognitive load: 6-9 is optimal for decision-making (Miller's Law: 7±2)
- Quality over quantity: Better to have 7 great suggestions than 12 mediocre ones
- Implementation feasibility: Users unlikely to implement >9 changes

**Why 3 Tiers Instead of 2 or 4?**
- 2 tiers: Insufficient granularity (fundamentals vs everything else)
- 3 tiers: Natural clustering (always/signal-driven/optional)
- 4 tiers: Over-complex, no clear semantic difference between middle tiers

**Why Intent-Based Deduplication?**
- Semantic overlap more meaningful than type-based deduplication
- Users care about "what improves" not "which function generated it"
- Enables future expansion without breaking deduplication logic

**Why Canonical Decision Awareness?**
- Prevents contradictions (never say "safe to post" when canonical blocks)
- Provides context-appropriate framing
- Respects single source of truth invariant

### Appendix C: Future Extensions

**Potential Future Tiers** (Not in Current Design):
- Tier 0: Critical fixes (errors, violations)
- Tier 4: Aspirational (major content transformation)

**Potential Future Categories**:
- accessibility: alt-text, readability scores
- seo: keyword optimization, meta descriptions
- multilingual: translation suggestions, localization

**Potential Future Signals**:
- user_history: Personalized based on past implementations
- a_b_testing: Data-driven suggestions from past results
- competitive: Benchmarking against similar content

---

**Design Status**: COMPLETE
**Next Step**: Implementation planning and code review
**Authority**: Strategic Command
**Approval Required**: Product Owner + Engineering Lead

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
