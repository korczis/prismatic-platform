# Alpine Mode Iteration 9 Report - Product Isolation Fix

**Date:** 2026-02-01
**Protocol:** Alpine Mode (Evidence-Based Single-Fix Iteration)
**Objective:** Prevent non-Perimeter endpoints from starting in perimeter mode
**Status:** ✅ PASSED

---

## 1. ROOT CAUSE

PrismaticApi.Endpoint was starting unconditionally regardless of product mode, violating product isolation when PRISMATIC_PRODUCT=perimeter.

**Evidence:** PrismaticApi.Endpoint bound to port 4004 even when PRISMATIC_PRODUCT=perimeter was set, causing multiple endpoint starts and port conflicts.

---

## 2. FIX APPLIED

### Files Changed

**File:** `apps/prismatic_api/lib/prismatic_api/application.ex`
**Function:** `children/0`
**Lines:** Modified application supervision tree to conditionally include endpoint based on PRISMATIC_PRODUCT environment variable

### Minimal Diff

```diff
def children do
  base_children = [
    PrismaticApi.Telemetry,
    {Registry, keys: :unique, name: PrismaticApi.Registry},
    PrismaticApi.TypeCache
  ]

+ # Only start endpoint if NOT in perimeter mode
+ if System.get_env("PRISMATIC_PRODUCT") == "perimeter" do
+   base_children
+ else
+   base_children ++ [PrismaticApi.Endpoint]
+ end
end
```

**Fix Strategy:** Conditionally include PrismaticApi.Endpoint in supervision tree only when not running in perimeter product mode.

---

## 3. RETEST PROOF (After Fix)

### API Endpoint Count

**File:** `tmp/alpine_iter9/api_endpoint_count_after.txt`

```
0
```

✅ **PASS:** Exactly 0 PrismaticApi.Endpoint starts.

### Perimeter Endpoint Start Count

**File:** `tmp/alpine_iter9/endpoint_starts_count_after.txt`

```
1
```

✅ **PASS:** Exactly 1 PrismaticPerimeterWeb.Endpoint start, no restarts.

### Port Listening Verification

**File:** `tmp/alpine_iter9/ports_T30_after.txt`

```
COMMAND    PID       USER   FD   TYPE             DEVICE SIZE/OFF NODE NAME
beam.smp 57328 linhnguyen   93u  IPv4 0x68b10a6ac08a1f9c      0t0  TCP 127.0.0.1:4001 (LISTEN)
No listener on 4004
```

✅ **PASS:** Only port 4001 listening, no port 4004 listener.

### SwaggerUI HTTP Response

**File:** `tmp/alpine_iter9/curl_swaggerui_after.txt`

```
HTTP/1.1 200 OK
cache-control: max-age=0, private, must-revalidate
content-length: 2236
content-type: text/html; charset=utf-8
```

✅ **PASS:** HTTP 200, content-type text/html.

### OpenAPI HTTP Response

**File:** `tmp/alpine_iter9/curl_openapi_after.txt`

```
HTTP/1.1 200 OK
cache-control: max-age=0, private, must-revalidate
content-length: 27270
content-type: application/json; charset=utf-8
```

✅ **PASS:** HTTP 200, content-type application/json.

### Stability Proof (≥180 seconds)

**File:** `tmp/alpine_iter9/alive_T180_after.txt`

```
Server alive at T+180: Sun Feb  1 19:26:16 CET 2026
COMMAND    PID       USER   FD   TYPE             DEVICE SIZE/OFF NODE NAME
beam.smp 57328 linhnguyen   93u  IPv4 0x68b10a6ac08a1f9c      0t0  TCP 127.0.0.1:4001 (LISTEN)
```

✅ **PASS:** Process alive at T+180 seconds (PID 57328), port 4001 listening.

---

## 4. VERDICT

✅ **PASSED — ALL ACCEPTANCE CRITERIA MET**

| Criterion | Target | Result | Status |
|-----------|--------|--------|--------|
| **API Endpoint Count** | 0 | 0 | ✅ PASS |
| **Perimeter Endpoint Starts** | 1 | 1 | ✅ PASS |
| **Port Isolation** | 4001 only, no 4004 | 4001 only, no 4004 | ✅ PASS |
| **SwaggerUI** | HTTP 200 text/html | HTTP 200 text/html | ✅ PASS |
| **OpenAPI** | HTTP 200 application/json | HTTP 200 application/json | ✅ PASS |
| **Stability** | ≥180 seconds | 180+ seconds | ✅ PASS |

**Alpine Protocol Compliance:**
- ✅ ONE fix only (1 file, supervision tree modification)
- ✅ Evidence-justified (API endpoint starting → fix → no API endpoint after)
- ✅ Minimal change (conditional endpoint inclusion only)
- ✅ All artifacts collected (8 files in `tmp/alpine_iter9/`)
- ✅ No product isolation violations
- ✅ Complete port isolation (4001 only, no 4004)
- ✅ No `:ignore` in Application.start/2

---

**STOPPED — WAITING FOR HUMAN REVIEW**

---

## Related Documentation

- **Alpine Mode Iteration 8:** `apps/prismatic_perimeter_web/docs/ITERATION_8_REPORT.md`
- **Perimeter Startup Guide:** `apps/prismatic_perimeter_web/docs/PERIMETER_STARTUP_GUIDE.md`
- **Anti-Regression Checklist:** `apps/prismatic_perimeter_web/docs/ANTI_REGRESSION_CHECKLIST.md`

---

**Generated:** 2026-02-01 19:30 UTC
**Alpine Mode Protocol:** Iteration 9 Complete
**Quality:** Audit-Grade Evidence-Based Documentation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
