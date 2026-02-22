# STEP_04_ROOT_CAUSE_MINIMIZATION.md

## 1. Primary Root Cause

### **Smoking Gun #1: Missing Final Authority for Canonical JSON Output**

**Question**: Is there a single missing "final authority" for canonical JSON output?  
**Answer**: YES. There is NO single, authoritative point that enforces Golden JSON compliance.

**Where should canonical enforcement logically happen?**  
The final JSON rendering step in `AnalysisJSON.canonical/1` should be the single authority that GUARANTEES Golden compliance regardless of input data state.

**Where does it actually happen today?**  
**NOWHERE consistently**. The enforcement is **fragmented** across:

1. **Conditional Path 1**: `ensure_string_keys()` - only when canonical detection succeeds
2. **Conditional Path 2**: `build_canonical_from_legacy()` - only when canonical detection fails  
3. **Conditional Path 3**: `build_canonical_skeleton()` - only for non-completed states

**Evidence**:
```elixir
# lib/sparkline_web/controllers/api/v1/analysis_json.ex:52-58
if is_canonical_response?(result) do
  # Already formatted by ResponseFormatter - return AS-IS  
  result |> ensure_string_keys()  # ← PATH 1: relies on ensure_string_keys()
else
  # Fallback for legacy data - reconstruct canonical
  build_canonical_from_legacy(analysis, result)  # ← PATH 2: different logic
end
```

**Root Cause**: No single function has the **responsibility and authority** to guarantee Golden compliance. Three different code paths with different guarantees.

### **Fatal Architectural Flaw**: Conditional Authority

**Problem**: Canonical enforcement depends on `is_canonical_response?()` heuristic (lines 127-134), which creates **conditional authority**:

- **If heuristic passes**: `ensure_string_keys()` handles conversion
- **If heuristic fails**: `build_canonical_from_legacy()` reconstructs from scratch

**This violates the "single source of truth" principle**: Different code paths = different compliance guarantees.

**Evidence of Heuristic Fragility**:
```elixir
# lib/sparkline_web/controllers/api/v1/analysis_json.ex:127-134
defp is_canonical_response?(result) when is_map(result) do
  # Only checks 4 keys, ignores structure compliance
  (Map.has_key?(result, "meta") or Map.has_key?(result, :meta)) and
  (Map.has_key?(result, "analysis") or Map.has_key?(result, :analysis)) and
  (Map.has_key?(result, "platform_intelligence") or Map.has_key?(result, :platform_intelligence)) and
  (Map.has_key?(result, "interpretation") or Map.has_key?(result, :interpretation))
end
```

**Flaw**: This heuristic only checks **presence** of 4 keys, not **Golden compliance**. A map with these 4 keys + 20 extra fields would pass the test.

## 2. Secondary Root Causes

### **Smoking Gun #2: ensure_string_keys() Insufficient for Golden Compliance**

**Violation Caused**: P0 - Key Type Mismatch + Structural Contamination  
**Location**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex:138-149`

**Problem**: `ensure_string_keys()` only handles atom→string conversion but does NOT enforce Golden structure.

**Evidence**:
```elixir
# Lines 138-149
defp ensure_string_keys(map) when is_map(map) do
  map
  |> Enum.map(fn {k, v} ->
    key = if is_atom(k) and k != nil, do: Atom.to_string(k), else: k
    {key, ensure_string_keys(v)}  # ← RECURSIVE CONVERSION ONLY
  end)
  |> Map.new()
end
```

**Critical Gap**: This function converts ALL keys to strings but does NOT:
- Remove extra/invalid fields
- Validate Golden 9-key structure  
- Enforce Golden field requirements

**Result**: A map with 25 top-level fields gets ALL keys converted to strings, producing a 25-field response instead of Golden's 9 fields.

### **Smoking Gun #3: Legacy Path Actively Violates Golden Structure**

**Violation Caused**: P0 - Legacy Path Contamination (16+ extra top-level fields)  
**Location**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex:155-215`

**Problem**: When canonical detection fails, `render_legacy_result()` creates a response with 16+ extra top-level fields that directly violate Golden's 9-key requirement.

**Evidence** (partial from Step 03):
```elixir
# Lines 155-215 in render_legacy_result()
base_result = %{
  summary: analysis.result_summary,                    # ← EXTRA (not in Golden)
  confidence_score: analysis.confidence_score,        # ← EXTRA (duplicate)
  viral_potential: result["viral_potential"],         # ← EXTRA (duplicate)
  epistemic: render_epistemic(result["epistemic"]),   # ← EXTRA (internal state)
  categories: analysis.result_categories,             # ← EXTRA (legacy)
  entities: analysis.result_entities,                 # ← EXTRA (legacy)
  keywords: analysis.result_keywords,                 # ← EXTRA (legacy)
  # ... 9+ more extra fields
  meta: render_meta(result["meta"], result),          # ← Golden field buried in noise
  analysis: render_analysis(result["analysis"])       # ← Golden field buried in noise
}
```

**Result**: When canonical detection fails, response has 25+ top-level fields instead of Golden's 9.

### **Smoking Gun #4: Input Type Enum Expansion Without Contract Update**

**Violation Caused**: P1 - Input Type Enum Drift  
**Location**: `lib/sparkline/analysis/response_formatter.ex:284-290`

**Problem**: `fix_input_type()` generates enum values not proven in Golden standard.

**Evidence**:
```elixir
# Lines 284-290
defp fix_input_type(input, vision_meta) do
  case {input.input_type, vision_analyzed} do
    {:text, _} -> "text"                           # ✅ Golden proven
    {:image, true} -> "image"                      # ❓ Not proven in Golden
    {:image, false} -> "image_degraded"            # ❌ NOT in Golden
    {:combined, true} -> "combined"                # ❌ NOT in Golden  
    {:combined, false} -> "text_with_rejected_image" # ❓ May be Golden
  end
end
```

**Contract Violation**: Function produces values beyond proven Golden enum, breaking client enum parsers.

## 3. Violation → Cause Mapping

| P0/P1 Violation | Primary Root Cause | Secondary Root Cause(s) | Code Location(s) |
|-----------------|-------------------|-------------------------|------------------|
| **P0: Key Type Mismatch** | Missing Final Authority | `ensure_string_keys()` insufficient | `analysis_json.ex:52-58, 138-149` |
| **P0: Legacy Path Contamination** | Missing Final Authority | Legacy path actively violates structure | `analysis_json.ex:55-57, 155-215` |
| **P1: Input Type Enum Drift** | Missing Contract Governance | Enum expansion without validation | `response_formatter.ex:284-290` |

### **Multiple Contributing Causes**

**P0: Key Type Mismatch** has BOTH causes:
1. **Primary**: No final authority means different paths handle conversion differently
2. **Secondary**: `ensure_string_keys()` assumes input is already structurally Golden-compliant

**P0: Legacy Path Contamination** has BOTH causes:
1. **Primary**: No final authority means legacy path can inject arbitrary fields
2. **Secondary**: Legacy path reconstruction logic fundamentally violates Golden 9-key structure

## 4. Non-Causes (Explicitly Excluded)

### **ResponseFormatter Structure - NOT a Root Cause**
**Why it looks suspicious**: Generates ATOM keys instead of STRING keys  
**Why it's NOT a root cause**: ResponseFormatter correctly generates the right 9-field structure with correct nesting. Key type conversion should happen downstream.  
**Evidence**: `response_formatter.ex:44-65` produces exactly the right structure, just with atom keys.

### **Engine/Analysis Logic - NOT a Root Cause**  
**Why it looks suspicious**: Complex analysis logic might generate wrong data  
**Why it's NOT a root cause**: The analysis engine produces rich, correct data. The problem is in JSON rendering/serialization, not data generation.  
**Evidence**: Step 03 showed all Golden invariants are maintained in the engine layer.

### **Phoenix JSON Encoding - NOT a Root Cause**
**Why it looks suspicious**: Phoenix might mishandle atom→string conversion  
**Why it's NOT a root cause**: Phoenix's JSON encoding is standard and well-tested. The problem is in the view layer before JSON encoding.  
**Evidence**: `ensure_string_keys()` explicitly handles conversion, indicating view-layer responsibility.

### **Async Processing - NOT a Root Cause**
**Why it looks suspicious**: Async/sync paths might diverge  
**Why it's NOT a root cause**: Step 02 proved both paths converge at the same rendering function (`render(:canonical, analysis: analysis)`).  
**Evidence**: Both paths use identical AnalysisJSON view logic.

### **Database Storage - NOT a Root Cause**
**Why it looks suspicious**: JSONB storage might corrupt structure  
**Why it's NOT a root cause**: The problem exists regardless of storage format. The issue is in the view rendering logic that processes the stored data.

## 5. PROVEN / NOT PROVEN

### **PROVEN Root Causes**
1. **Missing Final Authority**: No single function guarantees Golden compliance (proven by 3 different code paths with different logic)
2. **ensure_string_keys() Insufficient**: Only converts keys, doesn't enforce structure (proven by function implementation)
3. **Legacy Path Contamination**: Actively generates 16+ extra fields (proven by code analysis)
4. **Enum Expansion**: Input type enum includes non-Golden values (proven by function implementation)

### **NOT PROVEN**
- Whether the canonical detection heuristic fails frequently in production
- Whether Phoenix JSON encoding preserves the string key conversion correctly
- Complete impact assessment of enum drift on client applications
- Performance impact of each code path

## 6. NEXT STEP

Execute STEP_05 to create a minimal, dependency-aware fix plan that:

1. **Establishes single final authority** for Golden compliance in AnalysisJSON.canonical/1
2. **Eliminates conditional authority** by removing fragile canonical detection heuristic
3. **Creates strict Golden enforcement** that strips extra fields and validates structure
4. **Fixes enum drift** by restricting to proven Golden values

Focus on **minimal changes** that provide **maximum compliance restoration** without breaking existing functionality.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
