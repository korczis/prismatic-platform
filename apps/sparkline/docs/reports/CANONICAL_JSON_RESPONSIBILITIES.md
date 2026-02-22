# CANONICAL JSON CONTRACT RESPONSIBILITIES - POST /api/v1/analyze_jwt

**Version**: 1.0.0
**Date**: 2026-01-17
**Authority**: SUPREME CONTRACT ARBITER
**Status**: DEFINITIVE

## EXECUTIVE SUMMARY

This document establishes the single source of truth for the JSON response contract of POST `/api/v1/analyze_jwt`, eliminating all ambiguity through precise responsibility mapping.

## TOP-LEVEL SECTIONS (GOLDEN 9 + EXTENSIONS)

The contract defines 9 Golden Core fields plus 1 Extensions field for overflow:

### 1. `meta` - Request & Processing Metadata
**Responsibility**: Metadata about the request execution and processing state
**NEVER contains**: Analysis results, decisions, or content insights
**KEY FIELDS**:
- `engine_version`: Analysis engine version identifier
- `request_id`: Unique request UUID
- `timestamp`: ISO8601 request timestamp
- `processing_time_ms`: Processing duration in milliseconds
- `deterministic`: Whether analysis was deterministic
- `deterministic_seed`: Seed for deterministic runs
- `input_type`: Input content type enum (text/image/combined)
- `vision_analyzed`: Whether vision analysis occurred
- `vision`: Vision processing metadata object
- `warnings`: Array of processing warnings/issues
- `counterfactuals_total`: Total count of counterfactual scenarios
- `status`: Processing status (for non-completed states)

**VIOLATIONS FOUND**:
- None currently - properly scoped

### 2. `analysis` - Core Decision & Metrics
**Responsibility**: The posting decision and its confidence metrics
**NEVER contains**: Trait scores, platform data, or explanatory text
**KEY FIELDS**:
- `score`: Engagement prediction score (0.0-1.0)
- `confidence`: Decision confidence (0.0-1.0)
- `decision_confidence`: Semantic alias for confidence
- `uncertainty`: Epistemic uncertainty (0.0-1.0)
- `decision`: Canonical decision enum (post/revise_content/do_not_post)
- `decision_label`: Human-readable decision label
- `epistemic_status`: Epistemic confidence level

**VIOLATIONS FOUND**:
- `decision_confidence` duplicates `confidence` (semantic clarity attempt)

### 3. `analysis_traits` - Behavioral & Viral Trait Analysis
**Responsibility**: All trait-based analysis including virality and personality traits
**NEVER contains**: Platform-specific data or decision logic
**KEY FIELDS**:
- `virality_scores`: Complete virality analysis object
  - `viral_potential`: Overall viral probability
  - `subscores`: Breakdown by viral factors
  - `modality_scores`: 25+ content modality scores
  - `confidence`: Trait detection confidence
- `virality_score`: Backward compatibility alias for viral_potential
- `personality_traits`: Big Five personality scores
- `communication_traits`: Communication style scores
- `cognitive_traits`: Cognitive style scores
- `social_traits`: Social behavior scores
- `dominant_traits`: Top 3 strongest traits
- `trait_confidence`: Trait measurement reliability (NOT decision confidence)
- `trait_detection_reliability`: Semantic alias for trait_confidence

**VIOLATIONS FOUND**:
- `virality_score` duplicates `virality_scores.viral_potential`
- `trait_detection_reliability` duplicates `trait_confidence`

### 4. `platform_intelligence` - Platform Optimization & Gates
**Responsibility**: All platform-specific analysis and recommendations
**NEVER contains**: General traits or non-platform decisions
**KEY FIELDS**:
- `platform`: Requested/current platform
- `optimal_platform`: Best platform recommendation
- `decision_gates`: Per-platform gate evaluations
- `decision_gates_summary`: Gate analysis summary
- `decision_gates_available`: Whether gates were evaluated
- `platform_gates_mode`: Mode of gate evaluation
- `platform_scores`: Platform suitability scores
- `cross_posting_strategy`: Multi-platform posting strategy
- `gates_passed`: Platforms passing thresholds
- `rules_applied`: Platform-specific rules used
- `platform_specific_edits`: Platform-specific content modifications

**VIOLATIONS FOUND**:
- Platform recommendation scattered (optimal_platform vs decision_gates_summary.best_platform)

### 5. `interpretation` - Human-Readable Insights
**Responsibility**: Natural language interpretation of the analysis
**NEVER contains**: Raw metrics, scores, or structured data
**KEY FIELDS**:
- `summary`: Brief analysis summary
- `headline`: One-line headline
- `what_is_happening`: Current state explanation
- `why_this_limits`: Limitation factors
- `context`: Additional context
- `recommendations`: Action recommendations array

**VIOLATIONS FOUND**:
- Overlaps with `explanations` section in purpose

### 6. `counterfactuals` - Primary Improvement Scenarios
**Responsibility**: Top 3 counterfactual scenarios for improvement
**NEVER contains**: Full scenario list or non-improvements
**STRUCTURE**: Array of objects with:
- `change`: Change description
- `delta`: Improvement amount (0.0-1.0)
- `explanation`: Human-readable explanation
- `confidence`: Scenario confidence

**VIOLATIONS FOUND**:
- None - properly scoped

### 7. `counterfactuals_all` - Complete Scenario List
**Responsibility**: Full list of all counterfactual scenarios analyzed
**NEVER contains**: Filtered or limited data
**STRUCTURE**: Same as `counterfactuals` but complete list

**VIOLATIONS FOUND**:
- Redundant with `counterfactuals` (could be consolidated)

### 8. `explanations` - Structured Reasoning Arrays
**Responsibility**: Structured lists of reasoning components
**NEVER contains**: Natural language paragraphs or scores
**KEY FIELDS**:
- `why`: Array of why explanations
- `assumptions`: Array of analysis assumptions
- `limits`: Array of epistemic limitations

**VIOLATIONS FOUND**:
- Overlaps with `interpretation` section in purpose

### 9. `debug_available` - Debug Flag
**Responsibility**: Simple boolean indicating debug info availability
**NEVER contains**: Actual debug data
**TYPE**: Boolean only

**VIOLATIONS FOUND**:
- None - properly scoped

### 10. `extensions` - Overflow Container
**Responsibility**: Any fields not in Golden Core 9
**NEVER contains**: Fields that belong in core sections
**PURPOSE**: Ensures deterministic 10-field contract while allowing flexibility

**VIOLATIONS FOUND**:
- Not consistently enforced (some responses omit when empty)

## CRITICAL SINGLE SOURCE OF TRUTH VIOLATIONS

### 1. POSTING DECISION (Multiple Locations)
**PROBLEM**: Decision information scattered across sections
**LOCATIONS**:
- `analysis.decision`: Canonical enum
- `analysis.decision_label`: Human label
- `platform_intelligence.optimal_platform`: Platform-specific decision
- `interpretation.summary`: Natural language decision

**SOLUTION**:
- `analysis.decision` is the SINGLE canonical source
- All other locations must derive from or reference this

### 2. CONFIDENCE METRICS (Ambiguous Semantics)
**PROBLEM**: Multiple confidence values with unclear relationships
**LOCATIONS**:
- `analysis.confidence`: Decision confidence
- `analysis.decision_confidence`: Duplicate of above
- `analysis_traits.trait_confidence`: Trait measurement reliability
- `analysis_traits.virality_scores.confidence`: Virality detection confidence

**SOLUTION**:
- `analysis.confidence`: ONLY for posting decision confidence
- `analysis_traits.trait_confidence`: ONLY for trait detection reliability
- Remove duplicates (decision_confidence, trait_detection_reliability)

### 3. VIRAL PROBABILITY (Multiple Representations)
**PROBLEM**: Viral potential in multiple locations/formats
**LOCATIONS**:
- `analysis_traits.virality_scores.viral_potential`: Canonical location
- `analysis_traits.virality_score`: Legacy duplicate
- `platform_intelligence.decision_gates_summary.viral_potential_detected`: Boolean flag

**SOLUTION**:
- `analysis_traits.virality_scores.viral_potential` is canonical
- Remove `virality_score` duplicate
- Boolean flag is derived, not source

### 4. PLATFORM RECOMMENDATION (Scattered Logic)
**PROBLEM**: Platform recommendations in multiple places
**LOCATIONS**:
- `platform_intelligence.optimal_platform`: Simple string
- `platform_intelligence.decision_gates_summary.best_platform`: From gates
- `platform_intelligence.cross_posting_strategy.primary_platform`: Strategy primary

**SOLUTION**:
- `platform_intelligence.optimal_platform` is canonical
- Others are derived views or strategy components

## CANONICAL OWNERSHIP MATRIX

| Concept | Canonical Location | Type | Range/Values |
|---------|-------------------|------|--------------|
| Posting Decision | `analysis.decision` | String Enum | post/revise_content/do_not_post |
| Decision Confidence | `analysis.confidence` | Float | 0.0-1.0 |
| Engagement Score | `analysis.score` | Float | 0.0-1.0 |
| Epistemic Status | `analysis.epistemic_status` | String | various levels |
| Viral Potential | `analysis_traits.virality_scores.viral_potential` | Float | 0.0-1.0 |
| Trait Reliability | `analysis_traits.trait_confidence` | Float | 0.0-1.0 |
| Best Platform | `platform_intelligence.optimal_platform` | String | platform names |
| Gate Results | `platform_intelligence.decision_gates` | Object | per-platform gates |
| Processing Time | `meta.processing_time_ms` | Integer | milliseconds |
| Vision Status | `meta.vision.status` | String | success/failed/skipped |
| Warnings | `meta.warnings` | Array | warning objects |
| Counterfactual Count | `meta.counterfactuals_total` | Integer | count |

## ENFORCEMENT RULES

### Rule 1: No Duplicate Concepts
Each concept appears in EXACTLY ONE canonical location. Aliases or derived values must be clearly marked.

### Rule 2: Section Boundaries Are Absolute
Data MUST NOT leak between sections. Platform data stays in platform_intelligence, traits stay in analysis_traits.

### Rule 3: Consistent Presence
All 10 top-level keys MUST be present in every response, even if values are null/empty.

### Rule 4: Type Stability
Field types are immutable. Numbers stay numbers, strings stay strings, no type switching based on state.

### Rule 5: Enum Enforcement
All enums have fixed allowed values. New values require contract version bump.

## IMPLEMENTATION CHECKPOINTS

### Checkpoint 1: ResponseFormatter.format_response/3
- MUST generate all 10 fields
- MUST NOT create duplicate concepts
- MUST respect section boundaries

### Checkpoint 2: AnalysisJSON.canonical/1
- MUST enforce Golden compliance
- MUST normalize all atom keys to strings
- MUST include extensions field always

### Checkpoint 3: AnalysisJSON.ensure_string_keys/1
- MUST recursively convert ALL atoms to strings
- MUST handle nested structures completely

### Checkpoint 4: PlatformIntelligenceBuilder.build/2
- MUST populate platform_intelligence ONLY
- MUST NOT leak into other sections
- MUST provide all subsections

## MIGRATION PATH

### Phase 1: Add Missing Fields (Non-Breaking)
- Add `extensions` to all responses
- Ensure all 10 top-level keys present

### Phase 2: Remove Duplicates (Breaking)
- Remove `decision_confidence` (use `confidence`)
- Remove `virality_score` (use `virality_scores.viral_potential`)
- Remove `trait_detection_reliability` (use `trait_confidence`)

### Phase 3: Consolidate Overlaps
- Merge counterfactuals and counterfactuals_all
- Clarify interpretation vs explanations roles

## VERSION HISTORY

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2026-01-17 | Initial canonical responsibilities definition |

## APPENDIX: GOLDEN CONTRACT REFERENCE

Per STEP_01_GOLDEN_CORE_SPEC.md, the 9 Golden fields are:
1. meta
2. analysis
3. analysis_traits
4. platform_intelligence
5. interpretation
6. counterfactuals
7. counterfactuals_all
8. explanations
9. debug_available

The 10th field `extensions` ensures deterministic field count while allowing evolution.

---
*This document is the authoritative source for JSON contract responsibilities. Any code not conforming to these specifications is considered non-compliant and must be corrected.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
