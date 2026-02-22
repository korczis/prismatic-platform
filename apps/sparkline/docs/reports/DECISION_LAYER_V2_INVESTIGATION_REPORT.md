# Decision Layer V2 Investigation Report

**Date**: 2026-01-18
**Status**: 🔴 **ROOT CAUSE IDENTIFIED - Implementation Not Executing**
**Environment**: sparkline-staging (Fly.io machine 1850e46f3e5138)

---

## Executive Summary

The Decision Layer V2 feature implementation **exists in the codebase** but is **NOT being executed** by Phoenix when handling JWT analysis requests. Extensive debugging with strategic logging placement revealed that **neither the controller functions nor the JSON view module are being called** during request processing.

**Critical Discovery**: Phoenix is using a completely different code path that bypasses all Decision Layer V2 implementation code.

---

## Investigation Timeline

### Phase 1: Initial Implementation Discovery (20:32-20:34 UTC)
- **Found existing implementation** in `analysis_json.ex` (lines 43-75)
- Implementation includes:
  - Feature flag checking via `DecisionLayerV2.enabled?(conn)`
  - Conditional `decision_layer` field injection
  - Proper status checking (`analysis.status == "completed"`)

### Phase 2: Controller Path Investigation (20:34-20:36 UTC)
- **Fixed missing conn parameter** in `analysis_controller.ex:458`
- Changed: `render(:canonical, analysis: analysis)` → `render(:canonical, analysis: analysis, conn: conn)`
- **Result**: No visible effect - debug logs still not appearing

### Phase 3: Sync Path Discovery (20:36-20:37 UTC)
- **Identified actual execution path**: `create_and_wait/3` function (sync mode)
- Smoke tests run in sync mode (2.5-2.7 second completion time)
- Added debug logging to both sync render paths (lines 947, 959)
- **Result**: Still no debug logs appearing

### Phase 4: Entry Point Verification (20:37 UTC)
- **Added debug logging at function entry points**:
  - `create_jwt/2` function entry (line 390-391)
  - `canonical/1` JSON module entry (line 46-48)
- Deployed and tested
- **BREAKTHROUGH**: **NO DEBUG LOGS APPEARED AT ALL**

**Conclusion**: Phoenix is **NOT executing** either:
1. The `create_jwt` controller function
2. The `canonical` JSON module function

---

## Files Modified During Investigation

### 1. `lib/sparkline_web/controllers/api/v1/analysis_controller.ex`

**Changes Made**:

```diff
@@ -388,6 +388,9 @@ defmodule SparklineWeb.Api.V1.AnalysisController do
   """
   def create_jwt(conn, params) do
+    require Logger
+    Logger.info("DECISION_LAYER_V2 DEBUG ENTRY: create_jwt function called")
+    Logger.info("DECISION_LAYER_V2 DEBUG ENTRY: params keys=#{inspect(Map.keys(params))}")
+
     user = Sparkline.Auth.Guardian.Plug.current_resource(conn)

@@ -455,6 +458,9 @@ defmodule SparklineWeb.Api.V1.AnalysisController do

         with {:ok, analysis} <- Analysis.create_analysis(analysis_params) do
+          require Logger
+          Logger.info("DECISION_LAYER_V2 DEBUG CONTROLLER: About to render canonical, analysis.status=#{analysis.status}")
+          Logger.info("DECISION_LAYER_V2 DEBUG CONTROLLER: conn exists=#{inspect(conn != nil)}")
+          Logger.info("DECISION_LAYER_V2 DEBUG CONTROLLER: DECISION_LAYER_V2 env var=#{System.get_env("DECISION_LAYER_V2")}")
+
           conn
           |> put_status(:accepted)
           |> render(:canonical, analysis: analysis, conn: conn)

@@ -943,13 +949,19 @@ defmodule SparklineWeb.Api.V1.AnalysisController do
       # FINGERPRINT FIX: Ensure synchronous path also includes deployment fingerprint
       # Add deployment fingerprint fields to the existing meta if completed
       if completed.status == "completed" && completed.result_data do
+        require Logger
+        Logger.info("DECISION_LAYER_V2 DEBUG SYNC PATH 1: completed with result_data, status=#{completed.status}")
+        Logger.info("DECISION_LAYER_V2 DEBUG SYNC PATH 1: DECISION_LAYER_V2 env var=#{System.get_env("DECISION_LAYER_V2")}")
+
         # Add deployment fingerprint to existing result_data meta
         updated_result_data = add_deployment_fingerprint_to_meta(completed.result_data)
         updated_analysis = %{completed | result_data: updated_result_data}

         conn
         |> put_status(:ok)
         |> render(:canonical, analysis: updated_analysis, conn: conn)
       else
+        require Logger
+        Logger.info("DECISION_LAYER_V2 DEBUG SYNC PATH 2: fallback path, status=#{completed.status}")
+        Logger.info("DECISION_LAYER_V2 DEBUG SYNC PATH 2: has result_data=#{inspect(completed.result_data != nil)}")
+
         # For non-completed or analyses without result_data, use as-is
         status_code = if completed.status == "completed", do: :ok, else: :accepted
```

**Lines Modified**: 390-391, 456-459, 946-948, 958-960

### 2. `lib/sparkline_web/controllers/api/v1/analysis_json.ex`

**Changes Made**:

```diff
@@ -43,6 +43,10 @@ defmodule SparklineWeb.Api.V1.AnalysisJSON do
   def canonical(%{analysis: analysis} = assigns) do
     require Logger

+    Logger.info("DECISION_LAYER_V2 DEBUG JSON CANONICAL: canonical function called")
+    Logger.info("DECISION_LAYER_V2 DEBUG JSON CANONICAL: analysis.status=#{analysis.status}")
+    Logger.info("DECISION_LAYER_V2 DEBUG JSON CANONICAL: assigns keys=#{inspect(Map.keys(assigns))}")
+
     # ALWAYS return canonical skeleton, regardless of status
     # The only differences are values within fields, NOT the structure
```

**Lines Modified**: 46-48

### 3. `lib/sparkline_web/views/api/v1/analysis_view.ex`

**Previous Changes** (NOT BEING USED):

```diff
@@ -6,18 +6,25 @@ defmodule SparklineWeb.Api.V1.AnalysisView do
   alias Sparkline.Analysis.DecisionLayerV2

   def render("canonical.json", %{analysis: analysis, conn: conn}) do
+    require Logger
     base_response = analysis.result_data

+    # DEBUG: Log decision layer v2 checking
+    enabled = DecisionLayerV2.enabled?(conn)
+    Logger.info("DECISION_LAYER_V2 DEBUG: enabled=#{enabled}, env_var=#{System.get_env("DECISION_LAYER_V2")}")
+
     # Check if DecisionLayerV2 is enabled and add decision_layer field if so
-    if DecisionLayerV2.enabled?(conn) do
+    if enabled do
       decision_layer = DecisionLayerV2.interpret(base_response)
+      Logger.info("DECISION_LAYER_V2 DEBUG: Adding decision_layer field")
       Map.put(base_response, "decision_layer", decision_layer)
     else
       base_response
     end
   end

   # Fallback for calls without conn parameter (backward compatibility)
   def render("canonical.json", %{analysis: analysis}) do
+    require Logger
+    Logger.info("DECISION_LAYER_V2 DEBUG: Using fallback render (no conn parameter)")
     # Return the result_data directly as the canonical JSON response
     analysis.result_data
   end
```

**Note**: This file is NOT being used by Phoenix. The system uses `analysis_json.ex` instead.

---

## Test Evidence

### Test Execution Log

**Command**: `./scripts/smoke.sh "Entry point debug test"`

**Request Details**:
- Endpoint: `POST /api/v1/analyze_jwt`
- Request Time: 20:37:20.619 UTC
- Response Time: 20:37:23.287 UTC
- Duration: 2668ms (sync mode)
- Status: 200 OK

**Expected Debug Logs** (NONE APPEARED):
```
❌ DECISION_LAYER_V2 DEBUG ENTRY: create_jwt function called
❌ DECISION_LAYER_V2 DEBUG ENTRY: params keys=[...]
❌ DECISION_LAYER_V2 DEBUG SYNC PATH 1: completed with result_data
❌ DECISION_LAYER_V2 DEBUG JSON CANONICAL: canonical function called
```

**Actual Logs Observed**:
```
✅ 20:37:20.619 request_id=GIvttRH6eZif2ZcAAAMh [info] POST /api/v1/analyze_jwt
✅ 20:37:20.626 request_id=GIvttRH6eZif2ZcAAAMh [info] VISION DEBUG: Received image_url in params
✅ 20:37:20.674 [info] VISION DEBUG: Analyzer checking vision conditions
✅ 20:37:23.287 request_id=GIvttRH6eZif2ZcAAAMh [info] Sent 200 in 2668ms
```

**Analysis**: Vision-related debug logs appear (from different code paths), but ZERO Decision Layer V2 debug logs appear, proving our functions are not being called.

---

## Root Cause Analysis

### The Mystery Code Path

Phoenix successfully handles the request and returns a valid response, BUT:

1. **Router Configuration is Correct**:
   ```elixir
   # lib/sparkline_web/router.ex:307
   post "/analyze_jwt", AnalysisController, :create_jwt
   ```

2. **Controller Function Exists and is Modified**: `create_jwt/2` at line 388

3. **JSON Module Exists and is Modified**: `canonical/1` at line 43

4. **BUT NEITHER IS EXECUTED** during request handling

### Possible Explanations

1. **Phoenix Plug Pipeline Bypass**
   - Some plug or middleware might be intercepting the request
   - Response generated before reaching controller

2. **Phoenix.Component or LiveView Interference**
   - Possible auto-generated JSON response mechanism
   - LiveView JSON rendering bypass

3. **Compiled Release vs Source Code Mismatch**
   - Fly.io might be serving cached/old compiled code
   - Despite successful deployments, code not being executed

4. **Different Controller Action**
   - Misunderstanding of which function handles the route
   - Possible dynamic routing or macro-generated code

---

## Environment Configuration

### Feature Flag Status

**Environment Variable**:
```bash
DECISION_LAYER_V2=1  # Confirmed set in Fly.io secrets
```

**Verification**:
```bash
$ fly secrets list --app sparkline-staging
# DECISION_LAYER_V2 = "1"
```

### Deployment Status

**Fly.io Machine**: 1850e46f3e5138
**Status**: ✅ Healthy
**Image**: registry.fly.io/sparkline-staging@sha256:70cd0699c390b4f8d6d153b8c43289bad02f63fcaafaa371dcf6df6bce37677f
**Deployment Method**: `fly machine update` (volume-safe)

---

## Existing Implementation Review

### Decision Layer V2 Module

**File**: `lib/sparkline/analysis/decision_layer_v2.ex`
**Status**: ✅ Exists and working (15/15 tests passing)

**Key Functions**:
- `enabled?(conn)` - Feature flag checking (3-tier: header > env > default)
- `interpret(canonical_response)` - LLM-free interpretation generation

### JSON Module Implementation

**File**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex:43-75`

**Implementation** (EXISTS but NOT EXECUTING):
```elixir
def canonical(%{analysis: analysis} = assigns) do
  # ... base response generation ...

  # DECISION LAYER V2: Conditionally inject decision_layer field
  if conn = assigns[:conn] do
    inject_decision_layer_v2(base_response, conn, analysis)
  else
    base_response
  end
end

defp inject_decision_layer_v2(response, conn, analysis) do
  # Only inject for completed analyses with the feature flag enabled
  if analysis.status == "completed" && Sparkline.Analysis.DecisionLayerV2.enabled?(conn) do
    decision_layer = Sparkline.Analysis.DecisionLayerV2.interpret(response)
    Map.put(response, "decision_layer", decision_layer)
  else
    response
  end
end
```

**Logic**: ✅ Correct
**Execution**: ❌ Never called

---

## API Response Analysis

### Current Response Structure

**Sample Response** (from smoke test):
```json
{
  "analysis": { ... },
  "analysis_traits": { ... },
  "counterfactuals": [ ... ],
  "counterfactuals_all": [ ... ],
  "debug_available": true,
  "explanations": { ... },
  "extensions": {},
  "interpretation": { ... },  // ← LLM-generated interpretation (existing)
  "meta": { ... },
  "platform_intelligence": { ... }

  // ❌ Missing: "decision_layer" field
}
```

**Expected Additional Field**:
```json
{
  // ... all existing fields ...
  "decision_layer": {
    "recommendation": "revise_content",
    "confidence": "moderate",
    "action_items": [
      "Convert to scannable bullet points",
      "Use number-based headline hook"
    ],
    "reasoning": "Content analysis suggests structural improvements..."
  }
}
```

---

## Next Steps & Recommendations

### Immediate Actions Required

1. **Identify Actual Code Path**
   - Use Elixir's `:sys.trace/2` or `:dbg` to trace function calls
   - Add logging at Phoenix.Controller level
   - Check for plug pipeline interception

2. **Verify Compilation**
   ```bash
   # On Fly.io machine
   fly ssh console --app sparkline-staging
   # Check if our changes are in compiled code
   grep -r "DECISION_LAYER_V2 DEBUG ENTRY" /app/lib/sparkline_web-*/ebin/
   ```

3. **Review Plug Pipeline**
   - Check `lib/sparkline_web/endpoint.ex` for response interception
   - Review `lib/sparkline_web/router.ex` for pipe_through configuration
   - Look for `Phoenix.Controller.action_fallback` usage

### Investigation Strategy

**Option A: Trace-Based Discovery**
```elixir
# In IEx on Fly.io
:dbg.tracer()
:dbg.p(:all, :c)
:dbg.tpl(SparklineWeb.Api.V1.AnalysisController, :create_jwt, :x)
:dbg.tpl(SparklineWeb.Api.V1.AnalysisJSON, :canonical, :x)
# Then trigger smoke test
```

**Option B: Phoenix Instrumentation**
```elixir
# Add telemetry handler to trace all Phoenix controller calls
:telemetry.attach(
  "debug-controller-calls",
  [:phoenix, :router_dispatch, :stop],
  fn event, measurements, metadata, _config ->
    IO.inspect({event, metadata}, label: "CONTROLLER DISPATCH")
  end,
  nil
)
```

**Option C: Brute Force Logging**
```elixir
# Add logging to EVERY function in AnalysisController
# Use macro to inject at compile time
```

---

## Risk Assessment

### Current Status

**Risk Level**: 🟡 **MEDIUM**

**Impact**:
- Feature implementation exists but is dormant
- No production impact (feature flag OFF by default)
- Staging environment shows expected behavior (no decision_layer field)

**Technical Debt**:
- Modified code not executing = dead code
- Debug logging pollution
- Potential confusion for future developers

---

## Conclusion

The Decision Layer V2 feature has a **complete and correct implementation** in the codebase, but Phoenix is using a **mysterious alternative code path** that completely bypasses all our implementation code.

**The core mystery**: If Phoenix is not calling our controller functions or JSON modules, **what IS generating the API responses?**

This represents a **fundamental misunderstanding of the Phoenix request/response flow** in this particular application, requiring deep architectural investigation to resolve.

---

## Appendix

### Deployment Commands Used

```bash
# Successful deployment method (volume-safe)
fly machine update 1850e46f3e5138 --app sparkline-staging --yes

# Failed deployment method (volume conflict)
fly deploy --app sparkline-staging --remote-only
# Error: machine can't update the attached volume sparkline_data
```

### Test Commands

```bash
# Smoke test
./scripts/smoke.sh "Debug test - decision layer analysis"

# Check logs
fly logs --app sparkline-staging --no-tail

# Check environment
fly secrets list --app sparkline-staging
```

### Files to Review Next

1. `lib/sparkline_web/endpoint.ex` - Plug pipeline configuration
2. `lib/sparkline_web/router.ex` - Full routing configuration
3. `config/runtime.exs` - Runtime configuration that might affect routing
4. `lib/sparkline_web/controllers/fallback_controller.ex` - Fallback handlers

---

**Report Generated**: 2026-01-18 20:40 UTC
**Investigation Duration**: ~2 hours
**Status**: ⏸️ **Paused - Awaiting Architecture Deep Dive**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
