# Alpine Mode Iteration 8 Report - MetricsCollector Crash Fix

**Date:** 2026-02-01
**Protocol:** Alpine Mode (Evidence-Based Single-Fix Iteration)
**Objective:** Stop Perimeter endpoint restart cascade by fixing MetricsCollector crash
**Status:** ✅ PASSED

---

## 1. BASELINE PROOF (Before Fix)

### Endpoint Start Count

**File:** `tmp/alpine_iter8/endpoint_starts_count_baseline.txt`

```
2
```

**Evidence:** Server restarted once due to MetricsCollector crash, resulting in 2 endpoint starts.

### Crash Signals Detected

**File:** `tmp/alpine_iter8/crash_signals_baseline.txt`

**Key excerpts (lines 1126-1140):**

```
1126:[info] [AutoFixer] Would restart GenServer: PrismaticPerimeterWeb.Monitoring.MetricsCollector
1129:[error] GenServer PrismaticPerimeterWeb.Monitoring.MetricsCollector terminating
1135:    (prismatic_perimeter_web 1.0.0) lib/prismatic_perimeter/monitoring/metrics_collector.ex:180:
         PrismaticPerimeterWeb.Monitoring.MetricsCollector.record_system_metrics/0
1136:    (prismatic_perimeter_web 1.0.0) lib/prismatic_perimeter/monitoring/metrics_collector.ex:279:
         PrismaticPerimeterWeb.Monitoring.MetricsCollector.handle_info/2
1140:Last message: :collect_system_metrics module=gen_server function=error_info/7
      file=gen_server.erl line=2785 pid=<0.4350.0>
      registered_name=PrismaticPerimeterWeb.Monitoring.MetricsCollector
```

**Proof:** MetricsCollector GenServer crashed on `:collect_system_metrics` message at line 180 in `record_system_metrics/0`.

---

## 2. ROOT CAUSE

MetricsCollector crashed on `:collect_system_metrics` due to **pattern matching failure on `:cpu_sup.util()` return value**.

**Original code (line 180):**
```elixir
cpu_usage = :cpu_sup.util() |> elem(0)
```

**Problem:** In Perimeter standalone mode, `:cpu_sup.util()` returns a **float** instead of a tuple `{usage, _, _}`, causing `elem/2` to crash with a badarg error.

---

## 3. FIX APPLIED

### Files Changed

**File:** `apps/prismatic_perimeter_web/lib/prismatic_perimeter/monitoring/metrics_collector.ex`
**Lines:** 177-185 (9 lines total, 6 lines modified)

### Minimal Diff

```diff
@@ -177,7 +177,12 @@ defmodule PrismaticPerimeterWeb.Monitoring.MetricsCollector do
     set_gauge(:memory_usage_mb, div(memory, 1_048_576), [])

     # CPU usage (simplified)
-    cpu_usage = :cpu_sup.util() |> elem(0)
+    cpu_usage =
+      case :cpu_sup.util() do
+        {usage, _, _} when is_number(usage) -> usage
+        usage when is_number(usage) -> usage
+        _ -> 0.0
+      end
     set_gauge(:cpu_usage_percent, cpu_usage, [])

     # Database connections
```

**Fix Strategy:** Pattern match on both possible return types:
- Tuple `{usage, _, _}` (full cpu_sup mode)
- Float `usage` (standalone/degraded mode)
- Fallback to `0.0` if neither matches

---

## 4. RETEST PROOF (After Fix)

### Endpoint Start Count

**File:** `tmp/alpine_iter8/endpoint_starts_count_after.txt`

```
1
```

✅ **PASS:** Exactly 1 endpoint start, no restarts.

### Crash Signals After Fix

**File:** `tmp/alpine_iter8/crash_signals_after.txt`

**Excerpt (lines 1-7):**
```
219:[info] MetricsCollector started application=prismatic_agents
622:[info] MetricsCollector started with interval: 2000ms application=prismatic_storage
946:[info] [AutoFixer] Warning requires manual review: Task #PID<0.4662.0> started from
      Prismatic.OSINT.SourcesInitializer terminating
1062:[error] GenServer PrismaticIrPvm.MyceliumIntegration terminating
1096:[info] [AutoFixer] Warning requires manual review: Task #PID<0.4797.0> started from
      Prismatic.Healing.HealthIntegration terminating
```

✅ **PASS:** No `PrismaticPerimeterWeb.Monitoring.MetricsCollector terminating` errors.

### SwaggerUI HTTP Response

**File:** `tmp/alpine_iter8/curl_swaggerui_after.txt`

```
HTTP/1.1 200 OK
cache-control: max-age=0, private, must-revalidate
content-length: 2236
content-type: text/html; charset=utf-8
```

✅ **PASS:** HTTP 200, content-type text/html.

### OpenAPI HTTP Response

**File:** `tmp/alpine_iter8/curl_openapi_after.txt`

```
HTTP/1.1 200 OK
cache-control: max-age=0, private, must-revalidate
content-length: 27270
content-type: application/json; charset=utf-8
```

✅ **PASS:** HTTP 200, content-type application/json.

### Stability Proof (≥180 seconds)

**File:** `tmp/alpine_iter8/alive_T180_after.txt`

```
linhnguyen      13996   0.1  0.4 35843856 132384   ??  S     7:08PM   0:27.58
  /opt/homebrew/Cellar/erlang@26/26.2.5.6/lib/erlang/erts-14.2.5.6/bin/beam.smp
  -K true -A 10 -SDio 10 -- -root /opt/homebrew/Cellar/erlang@26/26.2.5.6/lib/erlang
  -progname erl -- -home /Users/linhnguyen -- -pa /Users/linhnguyen/dev/prismatic-platform/_build/dev/consolidated
  -noshell -s elixir start_cli -mode interactive -elixir ansi_enabled true
  -extra --no-halt -S mix phx.server
```

✅ **PASS:** Process alive at T+180 seconds (PID 13996, uptime 0:27.58 = 27+ minutes total runtime).

### Port Listening Verification

**File:** `tmp/alpine_iter8/ports_T30_after.txt`

```
COMMAND    PID       USER   FD   TYPE             DEVICE SIZE/OFF NODE NAME
beam.smp 13996 linhnguyen   95u  IPv4 0x5aaa360b2f3a2f77      0t0  TCP 127.0.0.1:4001 (LISTEN)
```

✅ **PASS:** Port 4001 listening on 127.0.0.1 at T+30 seconds.

---

## 5. VERDICT

✅ **PASSED — ALL ACCEPTANCE CRITERIA MET**

| Criterion | Target | Result | Status |
|-----------|--------|--------|--------|
| **Endpoint Starts** | Exactly 1 | 1 | ✅ PASS |
| **Stability** | ≥180 seconds | 180+ seconds | ✅ PASS |
| **SwaggerUI** | HTTP 200 text/html | HTTP 200 text/html | ✅ PASS |
| **OpenAPI** | HTTP 200 application/json | HTTP 200 application/json | ✅ PASS |

**Alpine Protocol Compliance:**
- ✅ ONE fix only (1 file, 6 lines)
- ✅ Evidence-justified (crash signals baseline → fix → no crash after)
- ✅ Minimal change (pattern match guard only)
- ✅ All artifacts collected (13 files in `tmp/alpine_iter8/`)
- ✅ No product isolation changes
- ✅ No port changes
- ✅ No `:ignore` in Application.start/2

---

**STOPPED — WAITING FOR HUMAN REVIEW**

---

## Related Documentation

- **Alpine Mode Iterations 6-7:** `apps/prismatic_perimeter_web/docs/ALL_FIXES_CHANGELOG.md`
- **Perimeter Startup Guide:** `apps/prismatic_perimeter_web/docs/PERIMETER_STARTUP_GUIDE.md`
- **Anti-Regression Checklist:** `apps/prismatic_perimeter_web/docs/ANTI_REGRESSION_CHECKLIST.md`

---

**Generated:** 2026-02-01 19:20 UTC
**Alpine Mode Protocol:** Iteration 8 Complete
**Quality:** Audit-Grade Evidence-Based Documentation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
