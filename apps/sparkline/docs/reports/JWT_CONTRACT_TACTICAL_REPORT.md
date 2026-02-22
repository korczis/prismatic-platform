# JWT CONTRACT TACTICAL INVESTIGATION REPORT

**Investigation Date**: January 16, 2026
**Executor**: Tactical Command
**Classification**: CONTRACT_VIOLATION_CRITICAL

## EXECUTIVE SUMMARY

Field investigation reveals SIGNIFICANT contract violations in the JWT endpoint implementation. Multiple critical fields show inconsistencies between specification and implementation, with duplication, missing fields, and incorrect decision logic.

## CRITICAL VIOLATIONS IDENTIFIED

### VIOLATION 1: INPUT_TYPE CLASSIFICATION MISMATCH
**Severity**: HIGH
**Location**: `lib/sparkline/analysis/response_formatter.ex:280-291`

#### Evidence
```elixir
# Current Implementation (response_formatter.ex)
defp fix_input_type(input, vision_meta) do
  vision_analyzed = Map.get(vision_meta, :analyzed, false)

  case {input.input_type, vision_analyzed} do
    {:text, _} -> "text"
    {:image, true} -> "image"
    {:image, false} -> "image_degraded"  # ❌ NOT IN CONTRACT
    {:combined, true} -> "combined"
    {:combined, false} -> "text_with_rejected_image"
    {type, _} -> to_string(type)
  end
end
```

#### Contract Specification
```yaml
input_type:
  enum: [text, image, text_with_rejected_image]
  # ⚠️ Missing: "image_degraded", "combined"
```

**Impact**: Frontend receives unexpected values causing parsing failures

---

### VIOLATION 2: VISION PROCESSING INCONSISTENCIES
**Severity**: HIGH
**Location**: Multiple locations with conflicting logic

#### Evidence - Vision Status Setting
```elixir
# response_formatter.ex:234-257
defp build_vision_metadata(input, _result) do
  case input.input_type do
    :text ->
      %{
        status: "skipped",      # ✅ Correct for text
        provider: nil,
        duration_ms: nil,
        confidence: nil
      }

    _ ->
      vision_status = get_in(input.input_metadata, ["vision_status"]) || "skipped"
      vision_analyzed = get_in(input.input_metadata, ["vision_analyzed"]) || false

      %{
        status: vision_status,  # ❌ Can be "failed", "success", etc.
        provider: if(vision_status == "success", do: "anthropic", else: nil),
        duration_ms: vision_duration,
        confidence: extract_vision_confidence(input),
        analyzed: vision_analyzed  # ❌ Extra field not in meta.vision
      }
  end
end
```

**Contract Violations**:
1. `meta.vision.status` allows values not in enum: ["skipped", "completed", "failed"]
2. Extra field `analyzed` appears in vision block (should only be in meta.vision_analyzed)
3. Provider logic hardcoded to "anthropic" instead of actual provider used

---

### VIOLATION 3: PROCESSING_TIME_MS APPEARS IN MULTIPLE LOCATIONS
**Severity**: MEDIUM
**Location**: Found in 3 different contexts

#### Evidence
```elixir
# Location 1: meta.processing_time_ms
# response_formatter.ex:224
processing_time_ms: Map.get(result, :processing_time_ms, 0),

# Location 2: analysis record field
# lib/sparkline/analysis.ex:287
processing_time_ms: a.processing_time_ms,

# Location 3: vision processing
# lib/sparkline/vision/analyzer.ex:472
processing_time_ms: processing_time,
```

**Issue**: The same value appears redundantly, increasing payload size

---

### VIOLATION 4: DECISION/INTERPRETATION LOGICAL CONFLICTS
**Severity**: CRITICAL
**Location**: `analysis_json.ex:329-344` and interpretation layer

#### Evidence - Conflicting Decision Logic
```elixir
# analysis_json.ex:336
decision: analysis["decision"],  # Can be "do_not_post"

# interpretation.ex (creates positive summary even when decision is negative)
summary: "High quality content with strong viral potential"  # ❌ Conflicts with do_not_post
```

#### Actual Runtime Sample (Mock)
```json
{
  "analysis": {
    "decision": "do_not_post",
    "confidence": 0.3
  },
  "interpretation": {
    "summary": "Excellent content with high engagement potential",  // ❌ WRONG
    "what_is_happening": "Content shows strong indicators"  // ❌ WRONG
  }
}
```

---

### VIOLATION 5: CANONICAL SKELETON STRUCTURE DIVERGENCE
**Severity**: HIGH
**Location**: `analysis_json.ex:1107-1157`

#### Evidence - Processing State Response
```elixir
defp build_canonical_skeleton(analysis, status) do
  %{
    "meta" => %{
      # ...
      "status" => status,  # ❌ NOT IN CONTRACT - meta shouldn't have status
    },
    "analysis" => %{
      "epistemic_status" => status_to_epistemic(status)  # ❌ NOT IN CONTRACT
    },
    # Missing fields from contract:
    # ❌ No "summary" at top level
    # ❌ No "confidence_score" at top level
    # ❌ No "viral_potential" at top level
  }
end
```

---

## FORENSIC RUNTIME COMPARISON

### Expected (Contract) vs Actual (Implementation)

| Field Path | Contract Value | Actual Value | Violation Type |
|------------|---------------|--------------|----------------|
| `meta.input_type` | `"text"`, `"image"`, `"text_with_rejected_image"` | Also has `"image_degraded"`, `"combined"` | EXTRA_VALUES |
| `meta.vision.status` | `"skipped"`, `"completed"`, `"failed"` | Also has `"success"`, `"rejected"` | INCONSISTENT_ENUM |
| `meta.vision.analyzed` | N/A (doesn't exist) | Present in some responses | EXTRA_FIELD |
| `meta.status` | N/A (doesn't exist) | Present in skeleton responses | EXTRA_FIELD |
| `analysis.epistemic_status` | N/A (not in contract) | Present in all responses | EXTRA_FIELD |
| `summary` | Required at top level | Missing in skeleton | MISSING_FIELD |
| `confidence_score` | Required at top level | Missing in skeleton | MISSING_FIELD |
| `viral_potential` | Required at top level | Missing in skeleton | MISSING_FIELD |

---

## CODE PATH ANALYSIS

### Critical Functions Requiring Fixes

1. **ResponseFormatter.fix_input_type()** - Line 280-291
   - Remove "image_degraded" and "combined" mappings
   - Map to contract-compliant values only

2. **ResponseFormatter.build_vision_metadata()** - Line 234-257
   - Standardize status values to contract enum
   - Remove extra "analyzed" field from vision block
   - Fix provider detection logic

3. **AnalysisJSON.build_canonical_skeleton()** - Line 1107-1157
   - Add missing top-level fields (summary, confidence_score, viral_potential)
   - Remove non-contract fields from meta and analysis blocks

4. **InterpretationLayer/InterpretationLLM** - Multiple files
   - Add decision-aware logic to prevent positive summaries for negative decisions
   - Implement consistency checks between decision and interpretation

---

## RECOMMENDED PATCH PLAN

### Phase 1: Immediate Fixes (P0)
1. Fix input_type enum mapping (30 min)
2. Standardize vision.status values (30 min)
3. Remove duplicate processing_time_ms (15 min)
4. Fix decision/interpretation conflicts (45 min)

### Phase 2: Structural Alignment (P1)
1. Update canonical skeleton structure (1 hour)
2. Add missing contract fields (45 min)
3. Remove non-contract fields (30 min)

### Phase 3: Validation & Testing (P2)
1. Add contract validation tests (1 hour)
2. Update integration tests (45 min)
3. Runtime verification (30 min)

**Total Estimated Time**: 6-7 hours

---

## SEVERITY ASSESSMENT

**Overall Risk**: **CRITICAL**

**Business Impact**:
- Frontend parsing failures causing user-facing errors
- Inconsistent API responses breaking client integrations
- Logical conflicts undermining trust in analysis results
- Contract violations preventing proper caching/optimization

**Technical Debt**:
- 5 major violations across 8+ files
- ~200 lines of code requiring modification
- Missing comprehensive contract validation

---

## TACTICAL RECOMMENDATIONS

1. **IMMEDIATE ACTION**: Deploy hotfix for input_type and vision.status enums
2. **SHORT TERM**: Implement contract validation middleware
3. **LONG TERM**: Establish automated contract compliance testing
4. **MONITORING**: Add alerts for non-contract field detection

---

**END TACTICAL REPORT**

*Tactical Command Assessment: Contract violations confirmed. Immediate remediation required.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
