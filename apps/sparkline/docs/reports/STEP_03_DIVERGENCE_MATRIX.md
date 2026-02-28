# STEP_03_DIVERGENCE_MATRIX.md

## 1. CURRENT Final Top-Level Keys (Proven)

### ResponseFormatter Output Structure
**File**: `lib/sparkline/analysis/response_formatter.ex` (lines 44-65)

**CURRENT_TOP_LEVEL_KEYS (from ResponseFormatter)**:
1. `:meta` (line 45)
2. `:analysis` (lines 46-53)  
3. `:analysis_traits` (line 54)
4. `:interpretation` (line 55)
5. `:platform_intelligence` (line 56)
6. `:counterfactuals` (line 57)
7. `:counterfactuals_all` (line 58)
8. `:explanations` (line 59)
9. `:debug_available` (line 60)

**Evidence**: ResponseFormatter.format_response/3 returns map with exactly 9 ATOM keys, matching Golden field names.

**Additional Meta Field** (line 65):
- `:counterfactuals_total` added to meta block via `put_in(response, [:meta, :counterfactuals_total], length(scenarios))`

### Legacy Path Extra Fields
**File**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex` (lines 155-215)

**EXTRA LEGACY FIELDS (when canonical detection fails)**:
- `:summary` (line 157)
- `:confidence_score` (line 158)
- `:mode` (line 159)
- `:viral_potential` (line 162)
- `:top_signals` (line 165)
- `:recommendations` (line 166)
- `:epistemic` (line 169)
- `:epistemic_split` (line 170)
- `:platform_optimization` (line 173)
- `:categories` (line 176)
- `:entities` (line 177)
- `:keywords` (line 178)
- `:language` (line 179)
- `:emoji_signal` (line 182)
- `:decision_brief` (line 183)
- `:distribution_simulation` (line 198)
- `:audience_resonance` (line 199)
- `:vision_analysis` (conditional, line 219)

**Total**: Up to 25+ top-level keys in legacy path vs 9 in Golden standard.

## 2. Golden CORE vs Current — Divergence Matrix

| Golden Field / Section | Golden Requirement | Current Behavior | Evidence | Status | Severity | Notes |
|------------------------|-------------------|------------------|----------|---------|----------|-------|
| **Top-level structure** | Exactly 9 string keys | 9 ATOM keys (canonical) OR 25+ mixed keys (legacy) | `response_formatter.ex:44-65`, `analysis_json.ex:155-215` | DEGRADED | P0 | Key type mismatch + legacy contamination |
| **Key type invariant** | All keys must be strings | ATOM keys from ResponseFormatter | `response_formatter.ex:44-65` | DEGRADED | P0 | `ensure_string_keys()` called but atoms in source |
| **meta.processing_time_ms** | Integer milliseconds | Integer from `Map.get(result, :processing_time_ms, 0)` | `response_formatter.ex:224` | MATCH | P2 | Correct type and source |
| **meta.warnings** | Array of warning objects | Built by `collect_warnings()` function | `response_formatter.ex:293-326` | MATCH | P2 | Correct structure |
| **meta.input_type** | Golden enum: "text" | Current enum includes "image_degraded", "combined" | `response_formatter.ex:284-290` | DEGRADED | P1 | Extra enum values not in Golden |
| **meta.vision** | Always present object | Built by `build_vision_metadata()` | `response_formatter.ex:234-257` | MATCH | P2 | Always present as required |
| **analysis block** | 6 required subkeys | 6 subkeys: score, confidence, uncertainty, decision, decision_label, epistemic_status | `response_formatter.ex:46-53` | MATCH | P2 | Correct structure |
| **analysis_traits.trait_profile** | Object with trait data | Built by `extract_analysis_traits()` | `response_formatter.ex:328-396` | NOT PROVEN | P1 | Function exists but internal structure not verified |
| **analysis_traits.virality_scores** | Complex virality object | Built by `extract_analysis_traits()` | `response_formatter.ex:335-352` | NOT PROVEN | P1 | Function exists but structure not verified |
| **platform_intelligence.decision_gates** | Platform-specific gates | Built by `build_platform_intelligence()` | `response_formatter.ex:489-496` | NOT PROVEN | P1 | Function exists but structure not verified |
| **counterfactuals** | Array with specific structure | Built by `format_counterfactuals()`, top 3 items | `response_formatter.ex:498-518` | MATCH | P2 | Correct as primary array |
| **counterfactuals_all** | Complete counterfactuals array | Built by `format_all_counterfactuals()` | `response_formatter.ex:520-532` | MATCH | P2 | Correct as complete array |
| **debug_available** | Boolean | Hard-coded `true` | `response_formatter.ex:60` | MATCH | P2 | Correct type and value |

## 3. Extra / Contaminating Fields

### 3.1 Legacy Path Contamination
**File**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex` (lines 155-215)

| Field | Source Line | Contamination Type | Impact |
|-------|------------|-------------------|---------|
| `:summary` | 157 | Legacy field | Breaks Golden structure |
| `:confidence_score` | 158 | Duplicate of analysis.confidence | Redundant data |
| `:viral_potential` | 162 | Duplicate of analysis_traits | Data duplication |
| `:epistemic` | 169 | Debug/internal state | Potential information leak |
| `:categories` | 176 | Legacy metadata | Client confusion |
| `:entities` | 177 | Legacy metadata | Client confusion |
| `:keywords` | 178 | Legacy metadata | Client confusion |
| `:emoji_signal` | 182 | UI enhancement field | Harmless but non-Golden |
| `:decision_brief` | 183 | UI enhancement field | Harmless but non-Golden |

**Total Impact**: Up to 16 extra top-level fields contaminate Golden structure when canonical detection fails.

### 3.2 Meta Block Contamination
**Evidence**: `put_in(response, [:meta, :counterfactuals_total], length(scenarios))` (line 65)
- **Field**: `meta.counterfactuals_total`
- **Status**: Actually REQUIRED by Golden standard
- **Impact**: POSITIVE (restores Golden compliance)

## 4. Enum Drift Analysis

| Field | Golden Values | Current Values | Evidence | Drift Severity | Notes |
|-------|---------------|----------------|----------|----------------|-------|
| **meta.input_type** | "text" (proven from Golden) | "text", "image", "image_degraded", "combined", "text_with_rejected_image" | `response_formatter.ex:284-290` | P1 | 2 extra values not in Golden |
| **meta.vision.status** | "skipped" (proven from Golden) | NOT PROVEN | NOT PROVEN | NOT PROVEN | Need vision status enum investigation |
| **analysis.decision** | "do_not_post" (proven from Golden) | NOT PROVEN | NOT PROVEN | NOT PROVEN | Need decision enum investigation |
| **analysis.epistemic_status** | "moderate_confidence" (proven from Golden) | Set by `get_epistemic_status()` | `response_formatter.ex:131-142` | NOT PROVEN | Function exists but enum values not verified |

**Evidence for input_type enum drift**:
```elixir
# Lines 284-290 in response_formatter.ex
{:text, _} -> "text"                           # ✅ Golden
{:image, true} -> "image"                      # ❓ Not proven in Golden
{:image, false} -> "image_degraded"            # ❌ NOT in Golden
{:combined, true} -> "combined"                # ❌ NOT in Golden  
{:combined, false} -> "text_with_rejected_image" # ❓ May be Golden
```

## 5. Invariant Compliance Check

### 5.1 Processing Time Invariant
**Golden Requirement**: `processing_time_ms` must be integer
**Current Behavior**: `Map.get(result, :processing_time_ms, 0)` returns integer
**Evidence**: `response_formatter.ex:224`
**Status**: ✅ PASS

### 5.2 Counterfactuals Total Invariant
**Golden Requirement**: `meta.counterfactuals_total` must equal length of counterfactuals_all
**Current Behavior**: `length(scenarios)` where scenarios feeds both arrays
**Evidence**: `response_formatter.ex:64-65, 499, 521`
**Status**: ✅ PASS

### 5.3 Vision Block Always Present
**Golden Requirement**: Vision block always present even for text-only
**Current Behavior**: `build_vision_metadata()` always returns vision object
**Evidence**: `response_formatter.ex:234-257`, handles `:text` case with "skipped" status
**Status**: ✅ PASS

### 5.4 Warnings Structure Invariant
**Golden Requirement**: Warnings array with code/message/details structure
**Current Behavior**: `collect_warnings()` builds structured objects
**Evidence**: `response_formatter.ex:293-326`, returns objects with code/message/details
**Status**: ✅ PASS

## 6. Summary of P0 / P1 / P2 Violations

### P0 Violations (Contract Breaking)
1. **Key Type Mismatch**: ResponseFormatter returns ATOM keys, Golden requires STRING keys
   - **Location**: `response_formatter.ex:44-65`
   - **Impact**: 100% structural incompatibility
   
2. **Legacy Path Contamination**: Up to 25+ extra top-level keys when canonical detection fails
   - **Location**: `analysis_json.ex:155-215` 
   - **Impact**: Completely breaks Golden 9-key structure

### P1 Violations (Degradation)
1. **Input Type Enum Drift**: Extra values "image_degraded", "combined" not in Golden
   - **Location**: `response_formatter.ex:286-287`
   - **Impact**: Client enum parsing may fail

### P2 Violations (Extensions/Compliant)
1. **Core Structure Match**: 9 fields with correct names and nesting
2. **Meta Block Compliance**: All required fields present
3. **Analysis Block Compliance**: All 6 required subkeys present
4. **Invariant Compliance**: All Golden invariants maintained

## 7. PROVEN / NOT PROVEN

### PROVEN
- ResponseFormatter generates 9 top-level ATOM keys matching Golden field names
- Key type conversion happens in `ensure_string_keys()` function (lines 138-149)
- Legacy path can inject 16+ extra top-level fields breaking Golden structure
- Input type enum includes 2 values not proven in Golden standard
- All Golden invariants (processing_time_ms, counterfactuals_total, vision always present, warnings structure) are maintained
- Canonical detection uses 4-key check (meta, analysis, platform_intelligence, interpretation)

### NOT PROVEN
- Complete enum values for vision.status, analysis.decision, analysis.epistemic_status
- Internal structure of analysis_traits.trait_profile and virality_scores objects
- Internal structure of platform_intelligence.decision_gates object
- Whether Phoenix JSON encoding preserves atom→string conversion correctly
- Frequency of canonical vs legacy path execution in production
- Complete list of all possible legacy fields (depends on analysis_result content)

## 8. NEXT STEP

Execute STEP_04 to identify the minimal set of "smoking gun" code points causing the largest drift from Golden standard, focusing on:

1. **Primary Smoking Gun**: Key type conversion mechanism (atom→string)
2. **Secondary Smoking Gun**: Canonical detection reliability 
3. **Tertiary Smoking Gun**: Input type enum expansion beyond Golden values

These three points cause the majority of Golden contract violations and should be the focus of root cause analysis.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
