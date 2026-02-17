# ITERATION 8 REPORT - ALPINE PROTOCOL

## 1) Baseline Proof

**Endpoint starts count**: `tmp/alpine_iter8/endpoint_starts_count_baseline.txt`
```
2
```

**Crash signals**: `tmp/alpine_iter8/crash_signals_baseline.txt`
```
1129:[error] GenServer PrismaticPerimeterWeb.Monitoring.MetricsCollector terminating
1135:    (prismatic_perimeter_web 1.0.0) lib/prismatic_perimeter/monitoring/metrics_collector.ex:180
1136:    (prismatic_perimeter_web 1.0.0) lib/prismatic_perimeter/monitoring/metrics_collector.ex:279
1140:Last message: :collect_system_metrics
```

**Context excerpt showing crash details**:
```
1130:** (ArgumentError) errors were found at the given arguments:
1132:  * 2nd argument: not a tuple
1134:    (erts 16.1.1) :erlang.element(1, 15.100497595453296)
```

## 2) Root Cause

MetricsCollector crashed on :collect_system_metrics due to `:cpu_sup.util()` returning a float instead of a tuple in perimeter mode.

## 3) Fix Applied

**File changed**: `apps/prismatic_perimeter_web/lib/prismatic_perimeter/monitoring/metrics_collector.ex:180-186`

**Diff**:
```elixir
-    cpu_usage = :cpu_sup.util() |> elem(0)
-    set_gauge(:cpu_usage_percent, cpu_usage, [])
+    cpu_usage =
+      case :cpu_sup.util() do
+        {usage, _, _} when is_number(usage) -> usage
+        usage when is_number(usage) -> usage
+        _ -> 0.0
+      end
+    set_gauge(:cpu_usage_percent, cpu_usage, [])
```

## 4) Retest Proof

**Endpoint starts count**: `tmp/alpine_iter8/endpoint_starts_count_after.txt`
```
1
```

**SwaggerUI**: `tmp/alpine_iter8/curl_swaggerui_after.txt`
```
HTTP/1.1 200 OK
content-type: text/html; charset=utf-8
```

**OpenAPI**: `tmp/alpine_iter8/curl_openapi_after.txt`
```
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
```

**Alive at T+180**: `tmp/alpine_iter8/alive_T180_after.txt`
```
PID 34157 still listening on port 4001 after 180 seconds
beam.smp 34157 linhnguyen   93u  IPv4 0xd29fa8bc46901e5c      0t0  TCP 127.0.0.1:4001 (LISTEN)
```

## 5) Verdict

✅ **PASSED** — endpoint starts once, stable, swagger/openapi OK

STOPPED — WAITING FOR HUMAN REVIEW

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
