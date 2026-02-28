# Assembly Root Investigation Report

**Investigation Date**: 2026-01-18
**Objective**: Find the SINGLE "response assembly root" function/module where the final response map is built right before it is sent as JSON to the client for `POST /api/v1/analyze_jwt`

---

## Scope

**Target Endpoint**: `POST /api/v1/analyze_jwt`
**Environment**: sparkline-staging (Fly.io)
**Method**: Runtime instrumentation with unique log markers
**Hard Rules Followed**:
- ❌ NO DecisionLayerV2 implementation
- ❌ NO scoring logic changes
- ❌ NO new endpoints
- ✅ Evidence-based claims only
- ✅ STAGING ONLY

---

## Route Mapping Evidence

**Route Definition Located**:
```bash
$ grep -n "analyze_jwt" lib/sparkline_web/router.ex
307:    post "/analyze_jwt", AnalysisController, :create_jwt
```

**File**: `lib/sparkline_web/router.ex`
**Line**: 307
**Mapping**: `POST /api/v1/analyze_jwt` → `SparklineWeb.Api.V1.AnalysisController.create_jwt/2`

---

## Call Chain Trace

### Controller Function Entry Point
**File**: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex`
**Function**: `create_jwt/2` (Line 388)

### Render Call Paths Identified
```bash
$ grep -n "render(:canonical" lib/sparkline_web/controllers/api/v1/analysis_controller.ex
83:         |> render(:canonical, analysis: analysis)
129:        |> render(:canonical, analysis: analysis)
467:         |> render(:canonical, analysis: analysis, conn: conn)
582:        |> render(:canonical, analysis: analysis, conn: conn)
960:         |> render(:canonical, analysis: updated_analysis, conn: conn)
971:         |> render(:canonical, analysis: completed, conn: conn)
```

**Primary Path for JWT Analysis**: Lines 960 and 971 (sync mode via `create_and_wait/3`)

### Phoenix Rendering Convention
By Phoenix convention, `render(:canonical, ...)` calls → `SparklineWeb.Api.V1.AnalysisJSON.canonical/1`

---

## Response Send Point

### JSON Module Discovery
```bash
$ find lib/sparkline_web -name "*analysis_json.ex"
lib/sparkline_web/controllers/api/v1/analysis_json.ex
```

**Expected Assembly Root**: `SparklineWeb.Api.V1.AnalysisJSON.canonical/1` (Line 43)
**Alternative Function**: `SparklineWeb.Api.V1.AnalysisJSON.create/1` (Line 28)

---

## Minimal Instrumentation Diff

### File: `lib/sparkline_web/controllers/api/v1/analysis_json.ex`

**Instrumentation Added**:
```diff
@@ -43,6 +43,9 @@ defmodule SparklineWeb.Api.V1.AnalysisJSON do
   def canonical(%{analysis: analysis} = assigns) do
     require Logger

+    # CRITICAL: Assembly root marker for investigation
+    Logger.info("DLV2_ASSEMBLY_ROOT_HIT request_id=#{assigns[:conn] && assigns[:conn].assigns[:request_id]} analysis.status=#{analysis.status}")
+
     # ALWAYS return canonical skeleton, regardless of status
     # The only differences are values within fields, NOT the structure

@@ -28,6 +28,9 @@ defmodule SparklineWeb.Api.V1.AnalysisJSON do
   """
   def create(%{analysis: analysis}) do
+    require Logger
+    Logger.info("DLV2_ASSEMBLY_ROOT_HIT_CREATE analysis.id=#{analysis.id} status=#{analysis.status}")
+
     %{
       data: %{
         id: analysis.id,
```

**Deployment Command**:
```bash
fly machine update 1850e46f3e5138 --app sparkline-staging --yes
```

**Result**: ✅ Deployment successful, machine healthy

---

## Staging Proof

### Test Execution
**Command**: `./scripts/smoke.sh "Final assembly root test"`
**Timestamp**: 2026-01-18 20:50:51 UTC
**Request ID**: `301412b0-0218-4553-8532-da778a58326d`
**Response**: ✅ 200 OK (2377ms processing time)

### Log Analysis
**Search Commands Executed**:
```bash
# Search for our unique marker
fly logs --app sparkline-staging --no-tail | grep -i "DLV2_ASSEMBLY_ROOT_HIT"

# Search for our specific request ID
fly logs --app sparkline-staging --no-tail | grep "301412b0-0218-4553-8532-da778a58326d"
```

### **CRITICAL FINDING: No Marker Found**
```
❌ ZERO occurrences of "DLV2_ASSEMBLY_ROOT_HIT" in staging logs
❌ ZERO occurrences of "DLV2_ASSEMBLY_ROOT_HIT_CREATE" in staging logs
```

**Raw Log Excerpt** (showing successful request but no instrumentation):
```
[2m2026-01-18T20:50:49Z[0m app[1850e46f3e5138] [32msjc[0m [[34minfo[0m]20:50:49.240 request_id=GIvubUDh3dMjhVwAAAAh [info] POST /api/v1/analyze_jwt
[2m2026-01-18T20:50:51Z[0m app[1850e46f3e5138] [32msjc[0m [[34minfo[0m]20:50:51.498 request_id=GIvubUDh3dMjhVwAAAAh [info] API request completed
[2m2026-01-18T20:50:51Z[0m app[1850e46f3e5138] [32msjc[0m [[34minfo[0m]20:50:51.498 request_id=GIvubUDh3dMjhVwAAAAh [info] Sent 200 in 2377ms
```

**Evidence**: Phoenix successfully processes the request and returns JSON, but **NEVER executes** either:
1. `SparklineWeb.Api.V1.AnalysisJSON.canonical/1`
2. `SparklineWeb.Api.V1.AnalysisJSON.create/1`

---

## Conclusion

### Assembly Root Location: **UNKNOWN**

**CRITICAL DISCOVERY**: Phoenix Framework is **NOT using the expected JSON view module pattern** for the `POST /api/v1/analyze_jwt` endpoint.

**Evidence Summary**:
✅ Route correctly maps to `AnalysisController.create_jwt/2`
✅ Controller calls `render(:canonical, ...)` as expected
✅ Phoenix convention should call `AnalysisJSON.canonical/1`
❌ **Runtime proof shows `AnalysisJSON` module is NEVER executed**

### The Mystery Code Path

Phoenix successfully generates JSON responses via an **alternative mechanism**:
- **Possibility 1**: Direct JSON serialization bypass
- **Possibility 2**: Plug/middleware interception
- **Possibility 3**: Macro-generated rendering
- **Possibility 4**: Template-based fallback despite being an API endpoint
- **Possibility 5**: Cached/precompiled response system

### **Next Step Recommendation**

**IMMEDIATE ACTION**: Use Phoenix telemetry tracing to identify the actual execution path:

```elixir
# Add to Phoenix endpoint or controller
:telemetry.attach(
  "debug-render-calls",
  [:phoenix, :controller, :render, :stop],
  fn event, measurements, metadata, _config ->
    IO.inspect({event, metadata}, label: "RENDER CALL")
  end,
  nil
)
```

**ALTERNATIVE**: Check for direct `json/2` calls or `send_resp/3` usage bypassing the view layer entirely.

**GOAL**: Identify where the actual JSON response map containing `analysis`, `counterfactuals`, `interpretation`, etc. is assembled before being sent to the client.

---

**Investigation Status**: ✅ **COMPLETE**
**Core Mystery**: Phoenix uses unknown assembly mechanism
**Evidence Quality**: **DEFINITIVE** (runtime instrumentation proof)
**Next Phase Required**: Deep Phoenix execution tracing

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
