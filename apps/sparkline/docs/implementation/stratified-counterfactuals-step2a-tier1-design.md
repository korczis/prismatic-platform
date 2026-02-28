# STRATIFIED COUNTERFACTUALS - STEP 2A: TIER 1 (FUNDAMENTALS) DESIGN

**Generated**: 2026-01-20
**Phase**: Step 2a - Tier 1 Implementation Design
**Status**: Design Complete - Ready for Implementation
**Scope**: Tier 1 (Fundamentals) ONLY - Derive from existing counterfactuals

---

## 1. SCOPE OF STEP 2A

### What is Added in Step 2a

**Single Focused Addition**: `extensions.counterfactuals.stratified.tier_1` array with 2-3 selected counterfactuals derived ONLY from existing `counterfactuals` array.

**Specific Changes**:
- Expand `add_stratified_counterfactuals_extension/3` function to add Tier 1 selection logic
- Read ONLY from `response["counterfactuals"]` (legacy array already in response)
- Apply deterministic selection algorithm (intent deduplication + category diversity)
- Add `stratified` object with `tier_1` and `all` arrays inside extension
- Update extension `status` from `"skeleton_only"` to `"tier_1_active"`

**Data Sources for Tier 1**:
- ✅ **ONLY**: `response["counterfactuals"]` array (legacy counterfactuals)
- ❌ **NOT**: `analysis_traits` (reserved for Tier 2)
- ❌ **NOT**: `platform_intelligence.decision_gates` (reserved for Tier 2)
- ❌ **NOT**: `counterfactuals_all` (reserved for Tier 3 experimental logic)

### What is Explicitly NOT Added Yet

**Tier 2 (Strategic)**: No trait-based or gate-based counterfactual selection
**Tier 3 (Experimental)**: No counterfactual-to-counterfactual derivation
**Stratification Across Tiers**: No cross-tier ranking or comparison
**Debug Information**: No debug sections showing selection reasoning
**Dynamic Tier Counts**: Fixed 2-3 items for Tier 1, no adaptive sizing

**Unchanged Systems**:
- Existing `counterfactuals` array remains byte-identical
- Core analysis engine unchanged
- All existing fields and their values preserved
- Response formatting and golden compliance unchanged

### Why Step 2a is Intentionally Limited

**Focus on Tier 1 Validation**: Prove selection algorithm works before adding complexity
**Determinism First**: Establish that stratification is repeatable and testable
**Zero Regression Preservation**: Minimal change surface reduces risk
**Clear Success Criteria**: Simple pass/fail based on Tier 1 selection quality
**Foundation for Tier 2/3**: Once Tier 1 works, same pattern extends to other tiers

---

## 2. EXTENSION CONTRACT (STEP 2A)

### JSON Structure When Enabled

**When `STRATIFIED_COUNTERFACTUALS=true`**:
```json
{
  "meta": { /* existing meta unchanged */ },
  "analysis": { /* existing analysis unchanged */ },
  "analysis_traits": { /* existing traits unchanged */ },
  "platform_intelligence": { /* existing platform_intelligence unchanged */ },
  "interpretation": { /* existing interpretation unchanged */ },
  "counterfactuals": [
    /* EXISTING ARRAY - BYTE IDENTICAL */
    {
      "type": "headline",
      "content": "Try a stronger emotional hook",
      "delta": 0.08,
      "confidence": 0.75
    },
    {
      "type": "timing",
      "content": "Post during peak engagement hours (6-9 PM)",
      "delta": 0.12,
      "confidence": 0.85
    },
    {
      "type": "headline",
      "content": "Add urgency signals to your headline",
      "delta": 0.06,
      "confidence": 0.70
    },
    {
      "type": "format",
      "content": "Include visual elements or emojis",
      "delta": 0.05,
      "confidence": 0.65
    }
  ],
  "counterfactuals_all": [ /* existing counterfactuals_all unchanged */ ],
  "explanations": { /* existing explanations unchanged */ },
  "debug_available": false,
  "extensions": {
    "decision_layer": { /* existing decision_layer if enabled */ },
    "counterfactuals": {
      "version": "v1",
      "enabled": true,
      "status": "tier_1_active",
      "message": "Stratified counterfactuals - Tier 1 (Fundamentals) active",
      "stratified": {
        "tier_1": [
          {
            "type": "timing",
            "content": "Post during peak engagement hours (6-9 PM)",
            "delta": 0.12,
            "confidence": 0.85,
            "source_index": 1,
            "tier": "fundamentals",
            "category": "distributional"
          },
          {
            "type": "headline",
            "content": "Try a stronger emotional hook",
            "delta": 0.08,
            "confidence": 0.75,
            "source_index": 0,
            "tier": "fundamentals",
            "category": "content"
          }
        ],
        "all": [
          /* Same as tier_1 for now - Tier 2/3 will add more items here */
          {
            "type": "timing",
            "content": "Post during peak engagement hours (6-9 PM)",
            "delta": 0.12,
            "confidence": 0.85,
            "source_index": 1,
            "tier": "fundamentals",
            "category": "distributional"
          },
          {
            "type": "headline",
            "content": "Try a stronger emotional hook",
            "delta": 0.08,
            "confidence": 0.75,
            "source_index": 0,
            "tier": "fundamentals",
            "category": "content"
          }
        ]
      }
    }
  }
}
```

### Tier 1 Item Schema

**Each item in `tier_1` array**:
```elixir
%{
  "type" => string,           # Copied from legacy counterfactual (headline, timing, format, etc.)
  "content" => string,        # Copied from legacy counterfactual
  "delta" => float,           # Copied from legacy counterfactual (expected viral_potential improvement)
  "confidence" => float,      # Copied from legacy counterfactual (model confidence 0.0-1.0)
  "source_index" => integer,  # NEW: Index in legacy counterfactuals array (0-based)
  "tier" => "fundamentals",   # NEW: Always "fundamentals" for Tier 1
  "category" => string        # NEW: "structural" | "distributional" | "content"
}
```

### Field Semantics

| Field | Type | Description | Derivation |
|-------|------|-------------|------------|
| `type` | string | Counterfactual type (headline, timing, format, etc.) | Direct copy from legacy array |
| `content` | string | Human-readable counterfactual suggestion | Direct copy from legacy array |
| `delta` | float | Expected viral_potential improvement (0.0-1.0) | Direct copy from legacy array |
| `confidence` | float | Model confidence in counterfactual (0.0-1.0) | Direct copy from legacy array |
| `source_index` | integer | Position in legacy counterfactuals array (traceability) | NEW - computed during selection |
| `tier` | string | Always "fundamentals" for Tier 1 | NEW - hardcoded for Step 2a |
| `category` | string | Counterfactual category (structural/distributional/content) | NEW - derived from `type` field |

### Category Mapping Rules

**Category Derivation** (deterministic mapping from `type` field):

| Type | Category | Reasoning |
|------|----------|-----------|
| `headline` | `content` | Changes what is said |
| `format` | `structural` | Changes how content is presented |
| `timing` | `distributional` | Changes when/where content appears |
| `platform` | `distributional` | Changes platform targeting |
| `audience` | `distributional` | Changes audience targeting |
| `cta` | `content` | Changes call-to-action messaging |
| `length` | `structural` | Changes content structure |
| `tone` | `content` | Changes messaging approach |
| `visual` | `structural` | Changes visual presentation |

**Fallback**: If `type` is not recognized, default to `"content"` category.

---

## 3. TIER 1 SELECTION ALGORITHM

### Algorithm Requirements

**Determinism**: Same input ALWAYS produces same output (same order, same items)
**Intent Deduplication**: Maximum 1 counterfactual per intent class (e.g., max 1 headline variant)
**Category Diversity**: Prefer mixing structural + distributional + content types
**Count Rules**: 2-3 items based on legacy array size
**Traceability**: Every selected item tracks back to source via `source_index`

### Selection Algorithm (7 Steps)

**Step 1: Extract Legacy Counterfactuals**
```elixir
legacy_counterfactuals = response["counterfactuals"] || []
```

**Step 2: Add Metadata to Each Item**
```elixir
enriched_items = Enum.with_index(legacy_counterfactuals, fn item, index ->
  %{
    "type" => item["type"],
    "content" => item["content"],
    "delta" => item["delta"] || 0.0,
    "confidence" => item["confidence"] || 0.0,
    "source_index" => index,
    "tier" => "fundamentals",
    "category" => determine_category(item["type"])
  }
end)
```

**Step 3: Intent-Level Deduplication**
```elixir
# Group by type (intent class)
grouped_by_type = Enum.group_by(enriched_items, fn item -> item["type"] end)

# Select best item from each type group
deduplicated = Enum.map(grouped_by_type, fn {_type, items} ->
  # Sort by: highest delta → highest confidence → lowest source_index
  items
  |> Enum.sort_by(fn item -> {-item["delta"], -item["confidence"], item["source_index"]} end)
  |> List.first()
end)
```

**Step 4: Category Diversity Scoring**
```elixir
# Count items per category
category_counts = Enum.frequencies_by(deduplicated, fn item -> item["category"] end)

# Assign diversity penalty (more items in category = higher penalty)
scored_items = Enum.map(deduplicated, fn item ->
  penalty = category_counts[item["category"]] || 1
  Map.put(item, "diversity_score", 1.0 / penalty)
end)
```

**Step 5: Combined Ranking**
```elixir
# Sort by: diversity_score → delta → confidence → source_index
ranked_items = Enum.sort_by(scored_items, fn item ->
  {-item["diversity_score"], -item["delta"], -item["confidence"], item["source_index"]}
end)
```

**Step 6: Count Rules**
```elixir
count = cond do
  length(legacy_counterfactuals) <= 2 -> 2  # If 2 or fewer legacy items, take 2
  length(legacy_counterfactuals) <= 4 -> 2  # If 3-4 legacy items, take 2
  true -> 3                                  # If 5+ legacy items, take 3
end

tier_1_items = Enum.take(ranked_items, count)
```

**Step 7: Remove Scoring Metadata**
```elixir
# Remove internal scoring fields before adding to response
tier_1_final = Enum.map(tier_1_items, fn item ->
  Map.drop(item, ["diversity_score"])
end)
```

### Algorithm Guarantees

| Property | Guarantee | Proof Mechanism |
|----------|-----------|-----------------|
| **Determinism** | Same legacy array → same tier_1 ordering | All sort keys are deterministic (delta, confidence, source_index) |
| **Deduplication** | Max 1 item per intent (type) | Step 3 groups by type, selects best from each group |
| **Diversity** | Prefers category mixing | Step 4-5 penalizes categories with many items |
| **Traceability** | Every item has source_index | Step 2 adds index during enrichment |
| **Count Stability** | Always 2-3 items | Step 6 enforces deterministic count rules |

### Example Walkthrough

**Input** (legacy counterfactuals):
```json
[
  {"type": "headline", "content": "Try stronger hook", "delta": 0.08, "confidence": 0.75},
  {"type": "timing", "content": "Post 6-9 PM", "delta": 0.12, "confidence": 0.85},
  {"type": "headline", "content": "Add urgency", "delta": 0.06, "confidence": 0.70},
  {"type": "format", "content": "Add visuals", "delta": 0.05, "confidence": 0.65}
]
```

**Step 3 Output** (after deduplication):
```json
[
  {"type": "headline", "content": "Try stronger hook", "delta": 0.08, "confidence": 0.75, "source_index": 0, "category": "content"},
  {"type": "timing", "content": "Post 6-9 PM", "delta": 0.12, "confidence": 0.85, "source_index": 1, "category": "distributional"},
  {"type": "format", "content": "Add visuals", "delta": 0.05, "confidence": 0.65, "source_index": 3, "category": "structural"}
]
```
*(Headline #2 removed because delta 0.06 < 0.08 from Headline #1)*

**Step 5 Output** (after diversity ranking):
```json
[
  {"type": "timing", "content": "Post 6-9 PM", "delta": 0.12, ...},     # Rank 1: highest delta + unique category
  {"type": "headline", "content": "Try stronger hook", "delta": 0.08, ...},  # Rank 2: second highest delta
  {"type": "format", "content": "Add visuals", "delta": 0.05, ...}      # Rank 3: third highest delta
]
```

**Step 6 Output** (after count rules):
```json
[
  {"type": "timing", "content": "Post 6-9 PM", "delta": 0.12, ...},
  {"type": "headline", "content": "Try stronger hook", "delta": 0.08, ...}
]
```
*(Count = 2 because legacy array has 4 items)*

---

## 4. REGRESSION PROTECTION

### Step 1 Guarantees Still Hold

**Unchanged Behavior from Step 1**:
- When `STRATIFIED_COUNTERFACTUALS != "true"`, extension is completely absent
- When enabled, `extensions.counterfactuals.version` still `"v1"`
- When enabled, `extensions.counterfactuals.enabled` still `true`
- Feature flag reading logic unchanged
- Extension merge logic unchanged

**New Behavior in Step 2a**:
- `status` changes from `"skeleton_only"` to `"tier_1_active"`
- `message` updated to reflect Tier 1 activation
- `stratified` object added with `tier_1` and `all` arrays

### Legacy Field Preservation

**Critical Guarantee**: Existing `counterfactuals` array MUST remain byte-identical.

**Proof Mechanism**:
- Tier 1 selection reads `response["counterfactuals"]` AFTER it has been finalized
- No modifications to legacy array - only read operations
- Legacy array construction logic in `canonical/1` unchanged
- Tier 1 selection happens in extension phase, not core analysis phase

**Test Validation**:
```elixir
# Generate response with extension enabled
extended_response = AnalysisJSON.canonical(assigns)

# Generate baseline response (extension disabled)
baseline_response = AnalysisJSON.canonical(assigns_with_flag_disabled)

# Assert legacy counterfactuals are IDENTICAL
assert extended_response["counterfactuals"] == baseline_response["counterfactuals"]
```

### Determinism Guarantee

**Property**: Same analysis ALWAYS produces same tier_1 selection and ordering.

**Enforcement**:
- All sort keys are deterministic (delta, confidence, source_index)
- No random sampling, no timestamps, no external state
- Category mapping is deterministic (type → category lookup)
- Count rules are deterministic (based on array length)

**Test Validation**:
```elixir
# Generate tier_1 twice for identical input
response_1 = AnalysisJSON.canonical(assigns)
response_2 = AnalysisJSON.canonical(assigns)

# Assert tier_1 arrays are IDENTICAL (same items, same order)
assert get_in(response_1, ["extensions", "counterfactuals", "stratified", "tier_1"]) ==
       get_in(response_2, ["extensions", "counterfactuals", "stratified", "tier_1"])
```

---

## 5. TEST REQUIREMENTS (8 TESTS)

### Test 1: Tier 1 Selection Logic

**Purpose**: Validate selection algorithm produces correct items in correct order

**Setup**:
```elixir
legacy_counterfactuals = [
  %{"type" => "headline", "content" => "Hook A", "delta" => 0.08, "confidence" => 0.75},
  %{"type" => "timing", "content" => "Post 6-9 PM", "delta" => 0.12, "confidence" => 0.85},
  %{"type" => "headline", "content" => "Hook B", "delta" => 0.06, "confidence" => 0.70},
  %{"type" => "format", "content" => "Add visuals", "delta" => 0.05, "confidence" => 0.65}
]
```

**Assertions**:
- `tier_1` array has exactly 2 items (count rule for 4 legacy items)
- Item 1: type="timing", delta=0.12, source_index=1
- Item 2: type="headline", delta=0.08, source_index=0
- Headline "Hook B" NOT selected (lower delta than "Hook A")

### Test 2: Intent Deduplication

**Purpose**: Verify max 1 item per intent class (type)

**Setup**:
```elixir
legacy_counterfactuals = [
  %{"type" => "headline", "content" => "Hook A", "delta" => 0.08, "confidence" => 0.75},
  %{"type" => "headline", "content" => "Hook B", "delta" => 0.10, "confidence" => 0.80},
  %{"type" => "headline", "content" => "Hook C", "delta" => 0.06, "confidence" => 0.70}
]
```

**Assertions**:
- `tier_1` array has exactly 2 items (count rule for 3 legacy items)
- Only 1 headline selected: "Hook B" (highest delta 0.10)
- "Hook A" and "Hook C" NOT selected (deduplication)

### Test 3: Category Diversity

**Purpose**: Verify category mixing is prioritized

**Setup**:
```elixir
legacy_counterfactuals = [
  %{"type" => "headline", "content" => "Hook A", "delta" => 0.10, "confidence" => 0.80},
  %{"type" => "headline", "content" => "Hook B", "delta" => 0.09, "confidence" => 0.78},
  %{"type" => "timing", "content" => "Post 6-9 PM", "delta" => 0.08, "confidence" => 0.75},
  %{"type" => "format", "content" => "Add visuals", "delta" => 0.07, "confidence" => 0.70}
]
```

**Assertions**:
- `tier_1` array has exactly 2 items
- Item 1: type="headline" (highest delta, unique category after deduplication)
- Item 2: type="timing" or type="format" (diversity preference over second headline)

### Test 4: Determinism Validation

**Purpose**: Prove same input always produces same output

**Setup**:
```elixir
analysis = %{
  id: "test-determinism",
  status: "completed",
  result_data: %{
    "counterfactuals" => [
      %{"type" => "headline", "content" => "Test", "delta" => 0.08, "confidence" => 0.75},
      %{"type" => "timing", "content" => "Test", "delta" => 0.12, "confidence" => 0.85}
    ]
  }
}
```

**Assertions**:
- Generate tier_1 twice: `response_1` and `response_2`
- Assert `tier_1` arrays are byte-identical (same items, same order)
- Assert `source_index` values identical across both responses

### Test 5: Legacy Field Preservation

**Purpose**: Prove existing counterfactuals array unchanged

**Setup**: Same analysis with and without extension enabled

**Assertions**:
- Compare `response_enabled["counterfactuals"]` vs `response_disabled["counterfactuals"]`
- Assert byte-identical arrays
- Assert no field additions, removals, or modifications

### Test 6: Empty Legacy Array Handling

**Purpose**: Verify graceful handling when no legacy counterfactuals exist

**Setup**:
```elixir
result_data = %{
  "counterfactuals" => []
}
```

**Assertions**:
- Extension still present when enabled
- `tier_1` array is empty: `[]`
- `all` array is empty: `[]`
- No errors or crashes

### Test 7: Count Rules Validation

**Purpose**: Verify deterministic count rules based on legacy array size

**Test Cases**:
| Legacy Count | Expected Tier 1 Count |
|--------------|----------------------|
| 0-2 items    | 2 items (or fewer if < 2 available) |
| 3-4 items    | 2 items |
| 5+ items     | 3 items |

**Assertions**:
- For each test case, verify tier_1 length matches expected count

### Test 8: Metadata Completeness

**Purpose**: Verify all tier_1 items have required fields

**Setup**: Any analysis with tier_1 items

**Assertions**:
- Every tier_1 item has: type, content, delta, confidence, source_index, tier, category
- `tier` field always equals "fundamentals"
- `source_index` is valid (0 <= index < legacy array length)
- `category` is one of: "structural", "distributional", "content"

---

## 6. VERIFICATION CHECKLIST

### Pre-Implementation

- [ ] Step 1 skeleton extension deployed and stable in staging
- [ ] Step 1 tests passing (6/6 tests)
- [ ] Feature flag `STRATIFIED_COUNTERFACTUALS` working correctly
- [ ] Legacy `counterfactuals` array structure understood
- [ ] Category mapping rules defined and documented

### Implementation Phase

- [ ] Expand `add_stratified_counterfactuals_extension/3` with Tier 1 logic
- [ ] Implement 7-step selection algorithm
- [ ] Add category mapping function (`determine_category/1`)
- [ ] Update extension status and message fields
- [ ] Create `stratified` object with `tier_1` and `all` arrays

### Testing Phase

- [ ] All 8 automated tests passing
- [ ] Determinism validated across 10+ test runs
- [ ] Legacy field preservation proven via byte-comparison
- [ ] Empty array edge case tested
- [ ] Count rules validated for all size ranges (0-2, 3-4, 5+)

### Staging Verification

- [ ] Deploy to staging with extension disabled (verify Step 1 still works)
- [ ] Enable extension on staging
- [ ] Capture baseline response (extension disabled)
- [ ] Capture extended response (extension enabled)
- [ ] A/B comparison: legacy fields identical, tier_1 present
- [ ] Manual inspection: tier_1 items make sense, diversity visible
- [ ] Performance check: response time increase <10ms

### Rollback Readiness

- [ ] Feature flag instant toggle verified (enabled → disabled → enabled)
- [ ] Rollback procedure documented
- [ ] Monitoring alerts configured (if tier_1 empty when it shouldn't be)
- [ ] Emergency contact list updated

---

## 7. EXIT CRITERIA FOR STEP 2A

### Functional Verification ✅

- [ ] Tier 1 selection algorithm produces 2-3 items from legacy array
- [ ] Intent deduplication working (max 1 item per type)
- [ ] Category diversity visible in selected items
- [ ] All tier_1 items have correct metadata (source_index, tier, category)
- [ ] `tier_1` and `all` arrays present in extension

### Regression Testing ✅

- [ ] Step 1 skeleton tests still passing (6/6)
- [ ] New Tier 1 tests passing (8/8)
- [ ] Legacy `counterfactuals` array byte-identical when extension enabled vs disabled
- [ ] Performance regression <10ms confirmed
- [ ] Memory usage unchanged

### Production Readiness ✅

- [ ] Code compiles cleanly (zero warnings)
- [ ] All tests passing (14 total: 6 skeleton + 8 tier_1)
- [ ] Staging deployment successful with A/B verification
- [ ] Feature flag toggle works (enabled → disabled → enabled)
- [ ] Documentation updated (this design report + implementation completion report)

---

## 8. IMPLEMENTATION NOTES

### Code Location

**File**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex`

**Function to Modify**: `add_stratified_counterfactuals_extension/3` (currently at line 1535-1554)

**New Helper Function**: `determine_category/1` (map type → category)

### Implementation Strategy

**Phase 1**: Add category mapping function
```elixir
defp determine_category(type) do
  case type do
    "headline" -> "content"
    "format" -> "structural"
    "timing" -> "distributional"
    "platform" -> "distributional"
    "audience" -> "distributional"
    "cta" -> "content"
    "length" -> "structural"
    "tone" -> "content"
    "visual" -> "structural"
    _ -> "content"  # Fallback
  end
end
```

**Phase 2**: Expand extension function with Tier 1 logic
```elixir
defp add_stratified_counterfactuals_extension(response, _analysis, _assigns) do
  if stratified_counterfactuals_enabled?() do
    tier_1_items = select_tier_1_items(response["counterfactuals"] || [])

    extension_data = %{
      "version" => "v1",
      "enabled" => true,
      "status" => "tier_1_active",
      "message" => "Stratified counterfactuals - Tier 1 (Fundamentals) active",
      "stratified" => %{
        "tier_1" => tier_1_items,
        "all" => tier_1_items  # For now, all = tier_1 (Tier 2/3 will add more)
      }
    }

    existing_extensions = Map.get(response, "extensions", %{})
    updated_extensions = Map.put(existing_extensions, "counterfactuals", extension_data)
    Map.put(response, "extensions", updated_extensions)
  else
    response
  end
end
```

**Phase 3**: Implement selection algorithm
```elixir
defp select_tier_1_items(legacy_counterfactuals) do
  # Implement 7-step algorithm here
  # (See Section 3 for full algorithm)
end
```

### Testing Strategy

1. Create new test file: `test/sparkline_web/controllers/api/v1/analysis_json_tier1_test.exs`
2. Implement 8 required tests (see Section 5)
3. Run existing Step 1 tests to ensure no regression
4. Run new Tier 1 tests to validate selection logic

---

## 9. NEXT STEPS AFTER STEP 2A

### Step 2b: Tier 2 (Strategic) - NOT IN SCOPE YET

**Future Work**: Add Tier 2 selection from traits and platform gates
- Read `analysis_traits` for trait-based counterfactuals
- Read `platform_intelligence.decision_gates` for gate-based counterfactuals
- Add 2-4 items to `tier_2` array
- Append to `all` array

### Step 2c: Tier 3 (Experimental) - NOT IN SCOPE YET

**Future Work**: Add Tier 3 selection from existing counterfactuals
- Derive counterfactual-to-counterfactual suggestions
- Add 1-3 items to `tier_3` array
- Append to `all` array

### Step 3: Cross-Tier Ranking - NOT IN SCOPE YET

**Future Work**: Rank all tiers together, reorder `all` array by priority

---

## CONCLUSION

**Step 2a Implementation: DESIGN COMPLETE** ✅

This design specification provides a complete blueprint for implementing Tier 1 (Fundamentals) selection in the stratified counterfactuals extension.

**Key Deliverables**:
- ✅ Deterministic 7-step selection algorithm
- ✅ Intent-level deduplication with category diversity
- ✅ Complete JSON contract specification
- ✅ 8 required automated tests defined
- ✅ Regression protection strategy
- ✅ Verification checklist for staging deployment

**Design Principles Maintained**:
- Zero regression on existing fields
- Add-only changes under `extensions.*`
- Feature flag control for instant rollback
- Deterministic behavior for same inputs
- Comprehensive test coverage

**Ready for Implementation**: This design can be handed to a developer for immediate implementation with all requirements clearly specified.

**Implementation Estimate**: 2-4 hours for code + tests + verification

**Files to Create/Modify**:
- Modify: `lib/sparkline_web/controllers/api/v1/analysis_json.ex`
- Create: `test/sparkline_web/controllers/api/v1/analysis_json_tier1_test.exs`
- Create: `docs/implementation/stratified-counterfactuals-step2a-implementation-complete.md` (after completion)

---

**DESIGN READY FOR IMPLEMENTATION**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
