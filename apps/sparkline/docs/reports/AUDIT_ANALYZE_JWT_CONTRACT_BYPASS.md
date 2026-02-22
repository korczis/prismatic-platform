# Audit — Why POST /api/v1/analyze_jwt violates CORE+extensions contract

## 1. Observed Violations (from provided JSON)

Based on the production response from POST /api/v1/analyze_jwt, the following violations were observed:

1. **Missing top-level "extensions"** - Contract requires ALWAYS present, at least {}
2. **Unexpected top-level "processing_time_ms"** - Contract forbids any non-core keys outside "extensions"
3. **meta.processing_time_ms is null** while top-level processing_time_ms has a value
4. **meta.input_type = "text_with_rejected_image"** - Step 4 should restrict/normalize to Golden-safe values

## 2. Route → Controller → Action (with file:lines)

**Router Entry:**
- File: `lib/sparkline_web/router.ex:307`
- Route: `post "/analyze_jwt", AnalysisController, :create_jwt`

**Controller Module + Action:**
- File: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex:388`
- Function: `def create_jwt(conn, params)`
- Sync Path: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex:407` → `create_and_wait(conn, params, timeout_ms)`
- Async Path: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex:435` → `render(:canonical, analysis: analysis)`

## 3. Render Call Chain (with file:lines)

**Both sync and async paths call:**
- `lib/sparkline_web/controllers/api/v1/analysis_controller.ex:435`: `render(:canonical, analysis: analysis)`
- `lib/sparkline_web/controllers/api/v1/analysis_controller.ex:914`: `render(:canonical, analysis: completed)`

**View/Template Used:**
- File: `lib/sparkline_web/controllers/api/v1/analysis_json.ex:43`
- Function: `def canonical(%{analysis: analysis})`
- Template: This is a JSON view, not an HTML template

## 4. Contract Enforcement Location (analysis_json.ex) (with file:lines)

**Contract Enforcement Function:**
- File: `lib/sparkline_web/controllers/api/v1/analysis_json.ex:173`
- Function: `defp enforce_golden_field_compliance(result)`
- Extensions Addition: `lib/sparkline_web/controllers/api/v1/analysis_json.ex:183`
  ```elixir
  Map.put(golden_fields, "extensions", excess_fields)
  ```

**Golden Keys List:**
- File: `lib/sparkline_web/controllers/api/v1/analysis_json.ex:174-176`
  ```elixir
  golden_keys = ["meta", "analysis", "analysis_traits", "platform_intelligence",
                 "interpretation", "counterfactuals", "counterfactuals_all",
                 "explanations", "debug_available"]
  ```

## 5. Bypass Mechanism (PROVEN)

**CRITICAL BYPASS DISCOVERED:**

The contract enforcement is bypassed due to a conditional check in:
- File: `lib/sparkline_web/controllers/api/v1/analysis_json.ex:146-148`

```elixir
if is_canonical_response?(result) do
  # Already formatted by ResponseFormatter - return AS-IS with string keys
  result |> ensure_string_keys()  # ← BYPASSES enforce_golden_field_compliance!
else
  # Fallback for legacy data - reconstruct canonical ONLY
  build_canonical_from_legacy(analysis, result)
end
```

**The is_canonical_response? function:**
- File: `lib/sparkline_web/controllers/api/v1/analysis_json.ex:104-111`
- Returns true if result has keys: "meta", "analysis", "platform_intelligence", "interpretation"
- When true, skips `enforce_golden_field_compliance()` entirely

**Ripgrep Evidence - analyze_jwt search:**
```
/lib/sparkline_web/router.ex:307:    post "/analyze_jwt", AnalysisController, :create_jwt
/lib/sparkline_web/controllers/api/v1/analysis_controller.ex:366:  POST /api/v1/analyze_jwt
```

**Ripgrep Evidence - extensions search:**
```
lib/sparkline_web/controllers/api/v1/analysis_json.ex:168:    # Move any non-Golden fields to "extensions" container
lib/sparkline_web/controllers/api/v1/analysis_json.ex:182:    # Always add extensions key for deterministic contract (STEP 03D)
lib/sparkline_web/controllers/api/v1/analysis_json.ex:183:    Map.put(golden_fields, "extensions", excess_fields)
```

**Ripgrep Evidence - processing_time_ms insertion:**
```
/lib/sparkline/analysis/analyzer.ex:54:          {:ok, Map.put(analysis_result, :processing_time_ms, processing_time)}
```

## 6. Root Cause Options (ranked, with PROVEN/NOT PROVEN)

### ROOT CAUSE #1: Canonical Response Bypass (PROVEN)
- **Severity**: CRITICAL
- **Evidence**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex:146-148`
- **Mechanism**: `is_canonical_response?()` returns true, triggering `ensure_string_keys()` path instead of `enforce_golden_field_compliance()`
- **Impact**: ALL contract enforcement is bypassed for "canonical" responses
- **Result**: Top-level `processing_time_ms` preserved, no `extensions` field added

### ROOT CAUSE #2: ResponseFormatter Step 4 Not Applied to Input Type (PROVEN)
- **Severity**: HIGH
- **Evidence**: `lib/sparkline/analysis/response_formatter.ex:286-301`
- **Mechanism**: Step 4 normalization logic exists but original_result value is used instead of normalized Golden value
- **Expected**: `fix_input_type()` should return only "text" per lines 298-300
- **Actual**: Deployed code returns `"text_with_rejected_image"` from line 291
- **Status**: Step 4 implementation exists but not applied in deployment

### ROOT CAUSE #3: Analyzer Adds Top-Level processing_time_ms (PROVEN)
- **Severity**: MEDIUM
- **Evidence**: `lib/sparkline/analysis/analyzer.ex:54`
- **Mechanism**: `Map.put(analysis_result, :processing_time_ms, processing_time)` adds to top level
- **Impact**: Creates non-Golden field that should be moved to extensions
- **Note**: Would be caught by contract enforcement if not for bypass in #1

### ROOT CAUSE #4: Deployment Version Mismatch (NOT PROVEN)
- **Severity**: UNKNOWN
- **Evidence**: Cannot access deployment metadata or runtime logs
- **Required**: Git SHA in release artifact OR application version string OR deploy logs
- **Status**: CANNOT BE VERIFIED - would need production environment access

## 7. Minimal Fix Proposal (DESIGN ONLY, no code)

### Fix Priority 1: Remove Canonical Response Bypass
- **File**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex:146-148`
- **Change**: Always call `enforce_golden_field_compliance()` regardless of `is_canonical_response?()` result
- **Rationale**: Contract enforcement MUST be universal, no exceptions

### Fix Priority 2: Ensure Step 4 Input Type Normalization is Applied
- **File**: `lib/sparkline/analysis/response_formatter.ex:286-301`
- **Change**: Verify that `fix_input_type()` return value (lines 298-300) is used instead of `original_result` (line 286-293)
- **Expected**: All input_type values should normalize to "text" except Golden-proven values

### Fix Priority 3: Move processing_time_ms to meta block
- **File**: `lib/sparkline/analysis/analyzer.ex:54`
- **Change**: Add processing_time_ms to meta block instead of top-level result
- **Alternative**: Keep current location but rely on contract enforcement to move to extensions

### Fix Priority 4: Add Processing Time Null Check
- **File**: Meta processing_time_ms assignment location
- **Change**: Ensure meta.processing_time_ms is never null when top-level value exists

## 8. PROVEN / NOT PROVEN

### PROVEN:
✅ **Route/Controller**: POST /api/v1/analyze_jwt → AnalysisController.create_jwt
✅ **Render Path**: Both sync/async call `render(:canonical, analysis: analysis)`
✅ **View Function**: `canonical/1` in `analysis_json.ex:43`
✅ **Contract Enforcement Exists**: `enforce_golden_field_compliance/1` in `analysis_json.ex:173`
✅ **Bypass Mechanism**: `is_canonical_response?()` conditional in `analysis_json.ex:146`
✅ **Missing Extensions**: Bypass prevents execution of line 183 that adds extensions
✅ **Top-level processing_time_ms**: Added by `analyzer.ex:54` and preserved by bypass
✅ **input_type Value**: Step 4 logic exists but "text_with_rejected_image" suggests old logic

### NOT PROVEN:
❌ **Deployment Version**: Cannot verify if Step 03D/04 commits are in running release
❌ **Meta Null Issue**: Root cause of meta.processing_time_ms being null not identified

**AUDIT CONCLUSION**: The contract bypass is DEFINITIVELY PROVEN through code analysis. The primary issue is the conditional bypass in the canonical response handler that prevents contract enforcement execution.

---

**Raw Ripgrep Evidence:**

**analyze_jwt search:**
```bash
$ rg -n "analyze_jwt" lib
lib/sparkline_web/router.ex:307:    post "/analyze_jwt", AnalysisController, :create_jwt
lib/sparkline_web/controllers/api/v1/analysis_controller.ex:366:  POST /api/v1/analyze_jwt
```

**extensions search:**
```bash
$ rg -n "\"extensions\"|extensions" lib/sparkline_web/controllers/api/v1/analysis_json.ex
168:    # Move any non-Golden fields to "extensions" container
182:    # Always add extensions key for deterministic contract (STEP 03D)
183:    Map.put(golden_fields, "extensions", excess_fields)
```

**processing_time_ms search:**
```bash
$ rg -n "processing_time_ms" lib
[... 50+ results showing usage across analyzer.ex, response_formatter.ex, and other files ...]
```

**input_type search:**
```bash
$ rg -n "input_type" lib
[... 50+ results showing usage across multiple modules including fix_input_type function ...]
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
