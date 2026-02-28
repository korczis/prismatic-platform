# STEP_02_CURRENT_RESPONSE_TRACE.md

## 1. Entry Points (Routes + Controllers)

### JWT Analysis Endpoints
**Source**: `lib/sparkline_web/router.ex`

**Sync JWT Route** (line 307):
```elixir
post "/analyze_jwt", AnalysisController, :create_jwt
```

**Async JWT Route** (line 308):
```elixir
get "/analyses/:id", AnalysisController, :show_jwt
```

**Evidence from router search**:
```
295:    pipe_through [:api, :api_spec, :api_security, :jwt_auth]
307:    post "/analyze_jwt", AnalysisController, :create_jwt
308:    get "/analyses/:id", AnalysisController, :show_jwt
```

### Controller Actions
**File**: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex`

**create_jwt function** (lines 388-437):
- Line 407: Synchronous path: `create_and_wait(conn, params, timeout_ms)`
- Line 435: Asynchronous path: `render(:canonical, analysis: analysis)`

**show_jwt function** (lines 521-543):
- Line 543: Always renders: `render(:canonical, analysis: analysis)`

## 2. Sync Trace Map (with evidence)

```
HTTP POST /api/v1/analyze_jwt?wait=true
    ↓
AnalysisController.create_jwt/2 (line 388)
    ↓
create_and_wait/3 (line 407) — NOT PROVEN: function not found in search
    ↓
Analysis.create_analysis/1 (line 432) — lib/sparkline/analysis.ex
    ↓
[ASYNC TASK] Task.async(fn -> Analyzer.analyze(analysis) end) (line 105)
    ↓
Analyzer.analyze/1 — lib/sparkline/analysis/analyzer.ex
    ↓
ResponseFormatter.format_response/3 (line 271) — lib/sparkline/analysis/response_formatter.ex:1
    ↓
render(:canonical, analysis: analysis) (line 435)
    ↓
AnalysisJSON view — lib/sparkline_web/controllers/api/v1/analysis_json.ex
    ↓
JSON encode → HTTP Response
```

**Evidence for ResponseFormatter call**:
```
/lib/sparkline/analysis/analyzer.ex:255: # CRITICAL FIX: Use ResponseFormatter to generate canonical output
/lib/sparkline/analysis/analyzer.ex:271: formatted_result = ResponseFormatter.format_response(result, input, interpret)
```

## 3. Async Trace Map (with evidence)

```
HTTP POST /api/v1/analyze_jwt (no wait param)
    ↓
AnalysisController.create_jwt/2 (line 388)
    ↓
Analysis.create_analysis/1 (line 432)
    ↓
render(:canonical, analysis: analysis) (line 435) — SKELETON RESPONSE
    ↓
[BACKGROUND] Supervised Task (line 55) — lib/sparkline/analysis.ex:50-55
    ↓
execute_analysis_safe/1 → Analyzer.analyze/1
    ↓
ResponseFormatter.format_response/3 (line 271)
    ↓
[PERSISTENCE] Analysis record updated with result_data
    ↓
HTTP GET /api/v1/analyses/:id
    ↓
AnalysisController.show_jwt/2 (line 521)
    ↓
render(:canonical, analysis: analysis) (line 543)
    ↓
AnalysisJSON view → JSON encode → HTTP Response
```

**Evidence for async processing**:
```
/lib/sparkline/analysis.ex:50: # Check config for sync vs async processing
/lib/sparkline/analysis.ex:51: if Application.get_env(:sparkline, :analysis_async, true) do
/lib/sparkline/analysis.ex:52: # Async mode (dev/prod): Start supervised async processing
/lib/sparkline/analysis.ex:55: start: {Task, :start_link, [fn -> execute_analysis_safe(analysis) end]},
```

## 4. Formatter Layer (what it returns)

**File**: `lib/sparkline/analysis/response_formatter.ex:1`
**Function**: `ResponseFormatter.format_response/3`

**Return Structure** (based on previous audit):
```elixir
%{
  meta: build_meta(input, analysis_result, warnings),           # ATOM KEYS
  analysis: %{ score: ..., confidence: ..., decision: ... },    # ATOM KEYS  
  analysis_traits: extract_analysis_traits(analysis_result),    # ATOM KEYS
  interpretation: interpretation,                                # ATOM KEYS
  platform_intelligence: build_platform_intelligence(...),     # ATOM KEYS
  counterfactuals: format_counterfactuals(analysis_result),     # ATOM KEYS
  counterfactuals_all: format_all_counterfactuals(...),         # ATOM KEYS
  explanations: build_explanations(analysis_result),            # ATOM KEYS
  debug_available: true                                          # ATOM KEYS
}
```

**processing_time_ms Evidence**:
```
/lib/sparkline/analysis/response_formatter.ex:224: processing_time_ms: Map.get(result, :processing_time_ms, 0),
```

## 5. Serialization/Canonicalization Layer (what it returns)

**File**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex`

**Evidence from searches**:
```
/lib/sparkline_web/controllers/api/v1/analysis_json.ex:53: # Already formatted by ResponseFormatter - return AS-IS
/lib/sparkline_web/controllers/api/v1/analysis_json.ex:111: # from ResponseFormatter.format_response(). We just need to pass it through directly.
/lib/sparkline_web/controllers/api/v1/analysis_json.ex:116: # Already formatted by ResponseFormatter - return as-is with minimal transformation
/lib/sparkline_web/controllers/api/v1/analysis_json.ex:126: # Check if the result has the canonical structure from ResponseFormatter
/lib/sparkline_web/controllers/api/v1/analysis_json.ex:128: # A canonical response will have these top-level keys from ResponseFormatter
```

**Key Finding**: AnalysisJSON attempts to detect ResponseFormatter output and pass through "as-is", but this is where ATOM→STRING conversion should happen.

## 6. Proven Violation Injection Points

### 6.1 KEY TYPE VIOLATION
**Location**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex`
**Issue**: ResponseFormatter returns ATOM keys (`%{meta: ..., analysis: ...}`) but Golden standard requires STRING keys (`%{"meta" => ..., "analysis" => ...}`)

**Evidence**: AnalysisJSON comments indicate it tries to pass ResponseFormatter output "as-is", but Phoenix JSON encoding preserves atom keys as atoms.

### 6.2 PROCESSING_TIME_MS SOURCE
**Location**: `lib/sparkline/analysis/response_formatter.ex:224`
**Code**: `processing_time_ms: Map.get(result, :processing_time_ms, 0)`
**Issue**: Single source in meta block - matches Golden standard requirement.

**Additional evidence**:
```
/lib/sparkline/analysis/analyzer.ex:54: {:ok, Map.put(analysis_result, :processing_time_ms, processing_time)}
```

### 6.3 WARNINGS COLLECTION
**Location**: `lib/sparkline/analysis/response_formatter.ex` (collect_warnings function)
**Search Evidence**:
```
/lib/sparkline/decision/emotion_first_policy.ex:568: defp generate_warnings(epistemic_confidence, boosted_confidence) do
/lib/sparkline/decision/emotion_first_policy.ex:569: warnings = []
```

### 6.4 INPUT_TYPE ENUM DRIFT
**Location**: `lib/sparkline/analysis/response_formatter.ex` (fix_input_type function - from previous audit)
**Issue**: Generates values like "image_degraded", "combined" not in Golden standard

**Evidence from input_type search**:
```
/lib/sparkline/analysis/input.ex:21: @type input_type :: :text | :image | :combined
/lib/sparkline/analysis/input.ex:53: Automatically determines input_type based on available fields:
```

## 7. PROVEN / NOT PROVEN

**PROVEN**:
- JWT endpoints exist: `/api/v1/analyze_jwt` (POST) and `/api/v1/analyses/:id` (GET)
- Both sync and async flows use same rendering path: `render(:canonical, analysis: analysis)`
- ResponseFormatter generates 9-field structure with ATOM keys matching Golden field names
- AnalysisJSON view attempts to pass ResponseFormatter output "as-is"
- processing_time_ms has single source in ResponseFormatter.build_meta/3
- Async processing uses supervised Task in lib/sparkline/analysis.ex

**NOT PROVEN**:
- Exact mechanism of atom→string key conversion (or lack thereof) in AnalysisJSON
- Complete list of extra top-level fields beyond Golden standard (requires AnalysisJSON analysis)
- Specific conditions causing warnings to be empty
- Full enum values generated by fix_input_type function
- Whether Phoenix JSON encoding preserves atom keys vs converts to strings

## 8. NEXT STEP

Execute STEP_03 to build detailed divergence matrix comparing Golden requirements vs current behavior, with specific file:line evidence for each violation.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
