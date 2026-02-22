# Stratified Counterfactual Generation Model - Logic Design

**Version**: 1.0
**Date**: 2026-01-19
**Type**: LOGIC DESIGN SPECIFICATION (NOT IMPLEMENTATION)
**Authority**: Evidence-based technical design from audit analysis

---

## Executive Summary

This document designs a 3-tier stratified counterfactual generation model to replace the current homogeneous 5-counterfactual system. The new model will generate 6-9 high-quality, non-redundant counterfactuals organized into semantic tiers based on purpose and impact. Each tier serves distinct strategic objectives while preserving canonical decision supremacy and ensuring diversity across multiple improvement dimensions.

Key improvements:
- **Output range**: 6-9 counterfactuals (vs current fixed 5)
- **Category diversity**: Minimum 3 distinct types (vs current 2)
- **Tier organization**: Fundamentals → Strategic → Experimental
- **Canonical awareness**: Never contradict canonical decision logic
- **Quality assurance**: Intent-based deduplication prevents redundancy

---

## Stratified Model Definition

### Tier 1: Fundamentals (Always Present)
**Purpose**: Core optimizations that provide reliable improvement with minimal effort
**Count**: 2-3 counterfactuals
**Selection Criteria**:
- `multiplier >= 1.20 AND confidence >= 0.80 AND effort = "low"`
- Must include at least one quality/clarity improvement
- Must include structural OR distributional optimization
- Cannot include more than 1 headline-type modification

**Allowed Types**:
- `structure_*` (bullet_points, numbered_list, short_paragraphs)
- `clarity_*` (thesis_strengthen, argument_flow, conclusion_clarity)
- `timing_optimization` (peak hour scheduling)
- `headline_*` (maximum ONE variant selected by highest priority_score)

**Rationale**: These provide immediate value with high confidence and low implementation cost. They form the foundation that any content improvement strategy should include.

### Tier 2: Strategic Improvements (Signal-Driven)
**Purpose**: Targeted optimizations based on analysis signals and canonical decision
**Count**: 2-4 counterfactuals
**Selection Criteria**:
- Selection rules vary by canonical_decision:
  - `do_not_post`: Focus on quality signals to reach revision threshold
  - `revise_content`: Focus on specific weaknesses identified
  - `post`: Focus on reach maximization and platform optimization
- Must reference specific measured traits or platform metrics
- Confidence >= 0.75

**Allowed Types**:
- `trait_*` (expertise_boost, resilience_strengthen, clarity_improve)
- `platform_*` (gate_optimization, algorithm_alignment, engagement_hook)
- `psychological_*` (authority, social_proof, selected based on content type)
- `audience_*` (targeting refinement based on demographic analysis)

**Rationale**: These leverage the rich analysis data (25 psychological traits, platform intelligence) to provide context-specific improvements that address identified weaknesses.

### Tier 3: Experiments (Optional High-Reward)
**Purpose**: Higher-effort transformative changes with significant potential impact
**Count**: 1-3 counterfactuals
**Selection Criteria**:
- `multiplier >= 1.35 AND effort IN ["medium", "high"]`
- Only included when confidence >= 0.70
- Must not duplicate intent of Tier 1 or Tier 2 selections
- Excluded if total counterfactuals already >= 7

**Allowed Types**:
- `format_*` (video, carousel, infographic, poll)
- `cross_platform_*` (repurpose for different platform)
- `psychological_advanced_*` (curiosity_gap, transformation, controversy)
- `tone_shift_*` (major voice/style changes)

**Rationale**: These offer breakthrough potential but require more investment. Including 1-2 provides optionality for users willing to invest more effort.

---

## Selection Rules & Guardrails

### Output Constraints
1. **Total Output Range**: 6-9 counterfactuals
   - Minimum 6 ensures sufficient options
   - Maximum 9 prevents overwhelming users

2. **Category Diversity Requirements**:
   - Minimum 3 distinct category types per result
   - Maximum 2 counterfactuals from same category
   - Exception: trait-based can have up to 3 if confidence > 0.8

3. **Headline Constraint**:
   - Maximum 1 headline-type counterfactual in final output
   - Selection: highest priority_score among all headline variants
   - Rationale: Prevents redundant "make headline better" suggestions

4. **Canonical Decision Alignment**:
   ```
   IF canonical_decision = "do_not_post" THEN
     - Frame as "improvements needed to reach posting threshold"
     - Never suggest "safe to post with these changes"
     - Focus on quality/credibility/expertise improvements

   IF canonical_decision = "revise_content" THEN
     - Frame as "specific revisions to address identified issues"
     - Target the exact weaknesses flagged in analysis

   IF canonical_decision = "post" THEN
     - Frame as "optimizations to maximize reach"
     - Focus on distribution and platform-specific enhancements
   ```

5. **Content Repetition Prevention**:
   - No counterfactual can suggest verbatim content already present
   - Each must propose distinct, measurable change
   - Implementation details must be specific to analyzed content

### Deterministic Selection Algorithm
```
FUNCTION select_stratified_counterfactuals(all_generated, canonical_decision):
  tier1_pool = filter(all_generated, tier1_criteria)
  tier1_selected = select_tier1_fundamentals(tier1_pool, limit=3)

  tier2_pool = filter(all_generated, tier2_criteria)
  tier2_pool = exclude_intent_overlap(tier2_pool, tier1_selected)
  tier2_selected = select_tier2_strategic(tier2_pool, canonical_decision, limit=4)

  current_count = len(tier1_selected) + len(tier2_selected)

  IF current_count < 7 AND include_experimental_decision():
    tier3_pool = filter(all_generated, tier3_criteria)
    tier3_pool = exclude_intent_overlap(tier3_pool, tier1_selected + tier2_selected)
    tier3_selected = select_tier3_experimental(tier3_pool, limit=min(2, 9-current_count))
  ELSE:
    tier3_selected = []

  final = tier1_selected + tier2_selected + tier3_selected
  RETURN enforce_constraints(final, min=6, max=9)
```

---

## Category Taxonomy

### Primary Categories (8 Types)

| Category | Status | Description | Max Count |
|----------|--------|-------------|-----------|
| **structural** | REQUIRED | Content organization (bullets, lists, paragraphs) | 2 |
| **linguistic** | OPTIONAL | Language modifications (headlines, tone, voice) | 2 |
| **trait-based** | REQUIRED | Psychological trait improvements | 3 |
| **platform-strategic** | REQUIRED | Platform-specific optimizations | 2 |
| **psychological** | OPTIONAL | Cognitive triggers (FOMO, authority, etc.) | 2 |
| **distributional** | OPTIONAL | Timing and reach optimization | 1 |
| **format** | OPTIONAL | Media format changes (video, carousel) | 1 |
| **cross-platform** | MUTUALLY_EXCLUSIVE with platform-strategic | Repurposing for different platform | 1 |

### Redundancy Prevention Rules

1. **Intent Groups** (only one per group):
   - Headline improvements: `headline_question`, `headline_number`, `headline_power_words`
   - Structure changes: `bullet_points`, `numbered_list`, `short_paragraphs`
   - Authority signals: `authority_citation`, `expert_quote`, `research_reference`

2. **Mutual Exclusions**:
   - Cannot have both `cross_platform_*` and `platform_strategic_*`
   - Cannot have both `tone_casual` and `tone_professional`
   - Cannot have both `format_video` and `format_carousel`

3. **Dependency Requirements**:
   - `hashtag_*` requires `platform_strategic_*` for same platform
   - `audience_*` requires either `platform_*` or `cross_platform_*`

---

## Ranking & Deduplication Logic

### Priority Scoring Algorithm
```
priority_score = base_score × canonical_alignment_factor × diversity_bonus

WHERE:
  base_score = multiplier × confidence × effort_weight

  canonical_alignment_factor = {
    1.2 if aligns_with_canonical_recommendation
    1.0 if neutral
    0.8 if orthogonal_to_canonical_concern
  }

  diversity_bonus = {
    1.1 if adds_new_category_to_selection
    1.0 if category_already_represented
    0.9 if third_instance_of_same_category
  }

  effort_weight = {
    "low": 1.0,
    "medium": 0.7,
    "high": 0.4
  }
```

### Intent-Based Deduplication
```
FUNCTION deduplicate_by_intent(counterfactuals):
  intent_groups = {}

  FOR each cf in counterfactuals:
    intent = extract_semantic_intent(cf)

    IF intent not in intent_groups:
      intent_groups[intent] = []

    intent_groups[intent].append(cf)

  deduplicated = []

  FOR intent, group in intent_groups:
    IF len(group) == 1:
      deduplicated.append(group[0])
    ELSE:
      # Keep highest priority within intent group
      best = max(group, key=lambda x: x.priority_score)
      deduplicated.append(best)

      # Log deduplication for transparency
      log("Deduped: kept {} from {} variants".format(best.id, len(group)))

  RETURN deduplicated
```

### Semantic Overlap Filtering
```
FUNCTION calculate_semantic_overlap(cf1, cf2):
  # Compare change descriptions
  text_similarity = jaccard_similarity(cf1.change_tokens, cf2.change_tokens)

  # Compare affected content areas
  area_overlap = len(cf1.affects & cf2.affects) / len(cf1.affects | cf2.affects)

  # Compare expected outcomes
  outcome_similarity = cosine_similarity(cf1.outcome_vector, cf2.outcome_vector)

  overlap_score = (text_similarity * 0.4 +
                   area_overlap * 0.3 +
                   outcome_similarity * 0.3)

  RETURN overlap_score

THRESHOLD = 0.7  # Consider redundant if overlap > 70%
```

---

## Output Organization

### Tier Preservation Structure
```json
{
  "counterfactuals": [
    {
      "tier": 1,
      "category": "structural",
      "id": "structure_bullet_points",
      "change": "Convert dense paragraph to 4 scannable bullet points",
      "priority_score": 1.046,
      "multiplier": 1.24,
      "confidence": 0.86,
      "effort": "low",
      "specific_implementation": "Break into: claim → response → position → implications"
    },
    // ... 5-8 more counterfactuals with tier markers
  ],
  "counterfactuals_by_tier": {
    "fundamentals": [...],  // Tier 1
    "strategic": [...],      // Tier 2
    "experimental": [...]    // Tier 3
  },
  "default_visible": [...],  // Tiers 1-2 (typically 4-7 items)
  "extended_options": [...]   // Tier 3 (typically 1-2 items)
}
```

### Conceptual Organization Rules
- Default view shows Tiers 1-2 (fundamentals + strategic)
- Extended/advanced view includes Tier 3 (experimental)
- Each counterfactual retains tier membership for filtering
- UI can group by tier OR by expected impact OR by effort
- Preserve all scoring metadata for transparency

---

## Concrete Example

### Context (from audit evidence)
- **Content**: Czech political text about Trump/Greenland/Davos
- **Canonical Decision**: `do_not_post`
- **Confidence**: 0.318 (very low, needs quality improvements)
- **Viral Potential**: 0.476 (baseline)
- **Platform**: facebook (probability: 0.5, barely passing)
- **Key Traits**: expertise_demonstration: 0.6, resilience_display: 0.7

### Generated Stratified Counterfactuals (7 items)

#### Tier 1: Fundamentals (3 items)

```json
{
  "tier": 1,
  "id": "clarity_thesis_strengthen",
  "category": "structural",
  "change": "Lead with clear position statement instead of Trump quote",
  "specific": "Open with: 'Czech sovereignty lessons from Greenland debate' as thesis",
  "multiplier": 1.28,
  "confidence": 0.84,
  "effort": "low",
  "priority_score": 1.075,
  "canonical_alignment": "Directly addresses low clarity contributing to do_not_post"
}
```

```json
{
  "tier": 1,
  "id": "structure_bullet_points",
  "category": "structural",
  "change": "Convert 85-word paragraph to 4 scannable points",
  "specific": "Structure as: 1) Trump claim 2) EU response 3) Czech position 4) Economic impact",
  "multiplier": 1.24,
  "confidence": 0.86,
  "effort": "low",
  "priority_score": 1.066
}
```

```json
{
  "tier": 1,
  "id": "timing_peak_czech",
  "category": "distributional",
  "change": "Schedule for Tuesday 7am CET peak political engagement",
  "specific": "Post at 07:00 CET Tuesday (Czech commute time, +18% reach)",
  "multiplier": 1.18,
  "confidence": 0.87,
  "effort": "low",
  "priority_score": 1.026
}
```

#### Tier 2: Strategic Improvements (3 items)

```json
{
  "tier": 2,
  "id": "trait_expertise_boost",
  "category": "trait-based",
  "change": "Increase expertise_demonstration from 0.6 to 0.75",
  "specific": "Add citation: 'Per Czech Foreign Ministry analysis on Arctic sovereignty'",
  "multiplier": 1.25,
  "confidence": 0.81,
  "effort": "medium",
  "priority_score": 0.709,
  "canonical_alignment": "Addresses expertise deficit causing low confidence"
}
```

```json
{
  "tier": 2,
  "id": "trait_resilience_narrative",
  "category": "trait-based",
  "change": "Strengthen resilience_display from 0.7 to 0.85",
  "specific": "Connect to Czech history: 'Like 1968/1989, we understand sovereignty defense'",
  "multiplier": 1.21,
  "confidence": 0.78,
  "effort": "medium",
  "priority_score": 0.660
}
```

```json
{
  "tier": 2,
  "id": "platform_facebook_engagement",
  "category": "platform-strategic",
  "change": "Boost facebook meaningful_interaction signal",
  "specific": "End with question: 'Jak by měla ČR reagovat na změny v US politice?'",
  "multiplier": 1.40,
  "confidence": 0.75,
  "effort": "low",
  "priority_score": 1.050,
  "canonical_alignment": "Improves engagement to support revision path"
}
```

#### Tier 3: Experimental (1 item)

```json
{
  "tier": 3,
  "id": "psychological_authority",
  "category": "psychological",
  "change": "Add authority trigger for credibility",
  "specific": "Open with: 'Podle Institutu mezinárodních vztahů...' (+20% authority effect)",
  "multiplier": 1.20,
  "confidence": 0.83,
  "effort": "medium",
  "priority_score": 0.696
}
```

### Summary Statistics
- **Total Counterfactuals**: 7 (within 6-9 range)
- **Category Diversity**: 5 distinct (structural, distributional, trait-based, platform-strategic, psychological)
- **Tier Distribution**: 3 fundamental + 3 strategic + 1 experimental
- **Canonical Alignment**: All focus on quality improvements for revision (never suggest "safe to post")
- **No Redundancy**: Each targets different improvement dimension
- **Specificity**: All include concrete, content-specific implementation details

---

**END OF LOGIC DESIGN DOCUMENT**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
