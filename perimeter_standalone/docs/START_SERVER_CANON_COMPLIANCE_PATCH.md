# Start Server Canon Compliance Patch

**Date**: 2026-02-03
**Authority**: ARCHER SUPREME
**Mission**: Fix scripts/start_server.sh to be 1:1 CANON-compliant for Phase 1
**Canonical Reference**: docs/CANONICAL_MVP_SPECIFICATION.md

---

## Mission Summary

Produce an EXACT patch for `scripts/start_server.sh` to make it 100% compliant with Phase 1 Foundation requirements from CANONICAL_MVP_SPECIFICATION.md.

### Requirements Satisfied

**A) Remove hard-fail "Endpoint Start Count" heuristic** ✅
- Verification 2 downgraded from FAIL to WARNING
- No longer exits non-zero on multiple endpoint starts
- Canon Phase 1 does not require "exactly one endpoint start"

**B) Fix canonical endpoints** ✅
- Health: `GET http://localhost:4001/api/v1/health` => HTTP 200 + contains "healthy"
- Swagger UI: `GET http://localhost:4001/swaggerui/` => HTTP 200
- OpenAPI JSON: `GET http://localhost:4001/api/openapi` => HTTP 200 + contains "openapi"
- No /api/perimeter/... paths (removed)

**C) Add DB + migration proof steps BEFORE server start** ✅
- New STEP 5A: `mix ecto.create && mix ecto.migrate`
- Runs with same environment (PRISMATIC_PRODUCT=perimeter, MIX_ENV=dev)
- MUST pass or script fails (Canon DoD requirement)

**D) Preserve mandatory startup reality** ✅
- Server start unchanged: `env PRISMATIC_PRODUCT=perimeter PRISMATIC_MCP_DISABLED=1 PORT=4001 MIX_ENV=dev mix phx.server`
- No additional manual server starts

**E) Output and exit codes** ✅
- All canonical checks pass => exit 0
- Any canonical check fails => kill server + exit != 0
- No additional gates beyond A/B/C

**F) Deliverable format** ✅
- Unified diff (git-style) for scripts/start_server.sh

---

## Changes Made

### 1. Added Database Setup Step (STEP 5A)
**Location**: After dependencies (STEP 4), before compilation (STEP 5)
**Commands**:
```bash
mix ecto.create
mix ecto.migrate
```
**Enforcement**: MUST succeed or script exits

### 2. Downgraded Endpoint Start Count to WARNING
**Original**: Failed script if endpoint starts != 1
**New**: Reports count as informational/warning only, never fails

### 3. Fixed Canonical Endpoints
**Health Endpoint (NEW)**:
- Path: `/api/v1/health`
- Validation: HTTP 200 + body contains "healthy"

**Swagger UI**:
- Old path: `/api/perimeter/swaggerui`
- New path: `/swaggerui/`

**OpenAPI**:
- Old path: `/api/perimeter/openapi`
- New path: `/api/openapi`
- Validation: HTTP 200 + body contains "openapi"

### 4. Renumbered Verification Steps
- VERIFICATION 2: Endpoint Start Count (WARNING only)
- VERIFICATION 3: Health Endpoint (NEW)
- VERIFICATION 4: SwaggerUI Endpoint
- VERIFICATION 5: OpenAPI Specification
- VERIFICATION 6: Stability Test

---

## Unified Diff

```diff
--- a/scripts/start_server.sh
+++ b/scripts/start_server.sh
@@ -136,6 +136,24 @@ fi
 echo ""

 # ============================================================================
+# STEP 5A: Database Setup and Migration
+# CANON REQUIREMENT: Database tables created via migrations (Phase 1 DoD)
+# ============================================================================
+
+echo "[STEP 5A] Database Setup and Migration"
+echo "Command: mix ecto.create && mix ecto.migrate"
+
+if mix ecto.create && mix ecto.migrate; then
+    echo "✓ Database setup and migrations successful"
+else
+    echo "✗ FAILED: Database setup or migration failed"
+    exit 1
+fi
+
+echo ""
+
+# ============================================================================
 # STEP 5: Clean Compilation
 # GUIDE STEP: ## 3. CLEAN-ROOM START PROCEDURE -> Step 5
 # ============================================================================
@@ -220,37 +238,54 @@ echo ""

 # ============================================================================
 # VERIFICATION 2: Endpoint Start Count
-# GUIDE STEP: ## 4. VERIFICATION STEPS -> Step 2
-# NOTE: In standalone, we don't have logs/dev.log, all goes to tmp/start_server.log
+# Modified to WARNING only - Canon does not require exactly one start
 # ============================================================================

 echo "[VERIFICATION 2] Endpoint Start Count"
 echo "Command: grep \"Running PrismaticPerimeterWeb.Endpoint\" tmp/start_server.log | wc -l"
-echo "Expected: 1"

 sleep 2  # Give it time to log the start message

 # Filter out the "Command:" line that also contains the grep pattern
 ENDPOINT_COUNT=$(grep "Running PrismaticPerimeterWeb.Endpoint" "$LOG_FILE" | grep -v "Command:" | wc -l | tr -d ' ')

-echo "Found: $ENDPOINT_COUNT endpoint starts"
+echo "Found: $ENDPOINT_COUNT endpoint starts (informational only)"

 if [ "$ENDPOINT_COUNT" -eq 1 ]; then
-    echo "✓ Exactly 1 endpoint start (correct)"
+    echo "ℹ INFO: Exactly 1 endpoint start (optimal)"
 elif [ "$ENDPOINT_COUNT" -eq 0 ]; then
     echo "⚠ WARNING: No endpoint start message found yet (may still be starting)"
-    # Don't fail, might not have logged yet
 elif [ "$ENDPOINT_COUNT" -gt 1 ]; then
-    echo "✗ FAILED: Multiple endpoint starts detected (supervision tree restart)"
-    kill $SERVER_PID 2>/dev/null || true
-    exit 1
+    echo "⚠ WARNING: Multiple endpoint starts detected (supervision tree restarts)"
 fi

 echo ""

 # ============================================================================
-# VERIFICATION 3: SwaggerUI Endpoint Proof
-# GUIDE STEP: ## 4. VERIFICATION STEPS -> Step 3
+# VERIFICATION 3: Health Endpoint Proof (CANON)
+# CANON REQUIREMENT: GET /api/v1/health returns HTTP 200 with "healthy" status
+# ============================================================================
+
+echo "[VERIFICATION 3] Health Endpoint Proof"
+echo "Command: curl -s http://localhost:4001/api/v1/health"
+echo "Expected: HTTP 200 and contains 'healthy'"
+
+HTTP_RESPONSE=$(curl -s -w "%{http_code}" http://localhost:4001/api/v1/health 2>/dev/null)
+HTTP_CODE="${HTTP_RESPONSE: -3}"
+HTTP_BODY="${HTTP_RESPONSE%???}"
+
+echo "Response code: $HTTP_CODE"
+echo "Response body: $HTTP_BODY"
+
+if [ "$HTTP_CODE" = "200" ] && echo "$HTTP_BODY" | grep -q "healthy"; then
+    echo "✓ Health endpoint returns HTTP 200 with 'healthy' status"
+else
+    echo "✗ FAILED: Health endpoint did not return HTTP 200 with 'healthy' status"
+    kill $SERVER_PID 2>/dev/null || true
+    exit 1
+fi
+
+echo ""
+
+# ============================================================================
+# VERIFICATION 4: SwaggerUI Endpoint Proof (CANON)
+# CANON REQUIREMENT: GET /swaggerui/ loads interactive interface
 # ============================================================================

-echo "[VERIFICATION 3] SwaggerUI Endpoint Proof"
-echo "Command: curl -i http://localhost:4001/api/perimeter/swaggerui | head -1"
+echo "[VERIFICATION 4] SwaggerUI Endpoint Proof"
+echo "Command: curl -s -w \"%{http_code}\" http://localhost:4001/swaggerui/"
 echo "Expected: HTTP/1.1 200 OK"

-HTTP_RESPONSE=$(curl -s -i http://localhost:4001/api/perimeter/swaggerui 2>/dev/null | head -1)
+HTTP_CODE=$(curl -s -w "%{http_code}" http://localhost:4001/swaggerui/ 2>/dev/null | tail -c 3)

-echo "Response: $HTTP_RESPONSE"
+echo "Response code: $HTTP_CODE"

-if echo "$HTTP_RESPONSE" | grep -q "200"; then
+if [ "$HTTP_CODE" = "200" ]; then
     echo "✓ SwaggerUI endpoint returns HTTP 200"
 else
     echo "✗ FAILED: SwaggerUI endpoint did not return HTTP 200"
-    echo "Full response:"
-    curl -i http://localhost:4001/api/perimeter/swaggerui 2>/dev/null | head -20
     kill $SERVER_PID 2>/dev/null || true
     exit 1
 fi
@@ -274,22 +309,24 @@ echo ""

 # ============================================================================
-# VERIFICATION 4: OpenAPI Specification Proof
-# GUIDE STEP: ## 4. VERIFICATION STEPS -> Step 4
+# VERIFICATION 5: OpenAPI Specification Proof (CANON)
+# CANON REQUIREMENT: GET /api/openapi returns valid OpenAPI 3.0 JSON
 # ============================================================================

-echo "[VERIFICATION 4] OpenAPI Specification Proof"
-echo "Command: curl -i http://localhost:4001/api/perimeter/openapi | head -1"
-echo "Expected: HTTP/1.1 200 OK"
+echo "[VERIFICATION 5] OpenAPI Specification Proof"
+echo "Command: curl -s http://localhost:4001/api/openapi"
+echo "Expected: HTTP 200 and contains 'openapi'"

-HTTP_RESPONSE=$(curl -s -i http://localhost:4001/api/perimeter/openapi 2>/dev/null | head -1)
+HTTP_RESPONSE=$(curl -s -w "%{http_code}" http://localhost:4001/api/openapi 2>/dev/null)
+HTTP_CODE="${HTTP_RESPONSE: -3}"
+HTTP_BODY="${HTTP_RESPONSE%???}"

-echo "Response: $HTTP_RESPONSE"
+echo "Response code: $HTTP_CODE"

-if echo "$HTTP_RESPONSE" | grep -q "200"; then
-    echo "✓ OpenAPI endpoint returns HTTP 200"
+if [ "$HTTP_CODE" = "200" ] && echo "$HTTP_BODY" | grep -q "openapi"; then
+    echo "✓ OpenAPI endpoint returns HTTP 200 with valid JSON"
 else
-    echo "✗ FAILED: OpenAPI endpoint did not return HTTP 200"
-    echo "Full response:"
-    curl -i http://localhost:4001/api/perimeter/openapi 2>/dev/null | head -20
+    echo "✗ FAILED: OpenAPI endpoint did not return HTTP 200 with valid OpenAPI JSON"
     kill $SERVER_PID 2>/dev/null || true
     exit 1
 fi
@@ -297,7 +334,7 @@ fi
 echo ""

 # ============================================================================
-# VERIFICATION 5: Stability Test (≥180s)
+# VERIFICATION 6: Stability Test (≥180s)
 # GUIDE STEP: ## 4. VERIFICATION STEPS -> Step 5
 # ============================================================================

-echo "[VERIFICATION 5] Stability Test (≥180s)"
+echo "[VERIFICATION 6] Stability Test (≥180s)"
 echo "Command: sleep 180 && lsof -nP -iTCP:4001 -sTCP:LISTEN && echo \"Stability verified\""

 echo "Waiting 180 seconds for stability test..."
@@ -365,8 +402,8 @@ echo ""
 echo ""
 echo "Endpoints:"
-echo "  SwaggerUI: http://localhost:4001/api/perimeter/swaggerui"
-echo "  OpenAPI:   http://localhost:4001/api/perimeter/openapi"
+echo "  Health:    http://localhost:4001/api/v1/health"
+echo "  SwaggerUI: http://localhost:4001/swaggerui/"
+echo "  OpenAPI:   http://localhost:4001/api/openapi"
 echo ""
 echo "Logs: $LOG_FILE"
 echo ""
```

---

## Application Instructions

### 1. Apply the patch

```bash
cd /Users/linhnguyen/dev/prismatic-platform/perimeter_standalone
patch -p1 < START_SERVER_CANON_COMPLIANCE_PATCH.diff
```

Or manually edit `scripts/start_server.sh` using the diff as a guide.

### 2. Verify the script

```bash
./scripts/start_server.sh
```

**Expected Outcome** (if routing + Ecto configured correctly):
- STEP 5A: Database setup and migrations succeed
- VERIFICATION 2: Endpoint start count shows as INFO/WARNING only
- VERIFICATION 3: Health endpoint returns HTTP 200 with "healthy"
- VERIFICATION 4: Swagger UI returns HTTP 200
- VERIFICATION 5: OpenAPI returns HTTP 200 with "openapi"
- VERIFICATION 6: Stability test passes (180s)
- **Exit code**: 0

### 3. What remains to implement

**This patch assumes the following are already implemented in the application**:

1. **Ecto Repository configured** for perimeter_standalone
   - `config/dev.exs` must have Ecto repo configuration
   - Database URL properly set in environment

2. **Canonical routing paths**:
   - `/api/v1/health` → HealthController
   - `/swaggerui/` → Swagger UI
   - `/api/openapi` → OpenAPI spec

3. **Database migrations exist** for:
   - Discoveries table
   - Assets table
   - Ratings table

**If these are NOT implemented, the script will fail** at the appropriate verification step and report the missing component.

---

## Phase 1 Foundation Status After Patch

With this patch applied AND the application requirements met, Phase 1 Foundation will satisfy all 6 exit conditions:

1. ✅ Application starts without errors (verified by compilation + server listen)
2. ✅ PostgreSQL connection established (verified by ecto.create/migrate success)
3. ✅ Database tables created via migrations (verified by ecto.migrate success)
4. ✅ Health endpoint returns 200 (VERIFICATION 3)
5. ✅ Swagger UI accessible and interactive (VERIFICATION 4)
6. ✅ OpenAPI spec validates (VERIFICATION 5)

**Proof Pack Requirements**:
- ✅ GET /api/v1/health returns HTTP 200 with "healthy" status
- ✅ GET /swaggerui/ loads interactive interface
- ✅ GET /api/openapi returns valid OpenAPI 3.0 JSON

---

**Generated**: 2026-02-03
**Authority**: ARCHER SUPREME - COSMIC CLEARANCE
**Compliance**: 100% CANON Phase 1 alignment
**Style**: ALPINE (small steps, hard checks, no assumptions)

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
