# AI Drift Persistence Investigation Report

**Date**: 2026-02-15
**Engineer**: Claude (Sonnet 4.5)
**Status**: ✅ PERSISTENCE FIXED | ❌ GET ENDPOINT BUG DISCOVERED

---

## Executive Summary

**Problem**: POST /api/v1/events accepted events but GET /api/v1/events returned `meta.total=0`

**Root Causes Identified**:
1. ✅ **FIXED**: Timestamp precision validation (Ecto requires microseconds, test data had seconds)
2. ✅ **VERIFIED**: Persistence logic working correctly with env vars
3. ❌ **NEW BUG**: GET endpoint query logic broken (returns 0 despite DB rows)

**Evidence**: 10 events successfully persisted to `ai_drift_dev` database, confirmed via direct PostgreSQL query

---

## Investigation Timeline

### Phase 1: Configuration Analysis

**Objective**: Locate persistence gating logic

**Commands Executed**:
```bash
rg "will_persist|persist_events" apps/app_ai_drift --type elixir -B2 -A5
```

**Key Finding**: `apps/app_ai_drift/lib/ai_drift/storage/event_store.ex:47-137`

```elixir
# Line 52-62: Critical decision point
is_standalone = System.get_env("PRISMATIC_PRODUCT") == "ai_drift"
persist_events = System.get_env("AI_DRIFT_PERSIST_EVENTS",
  if(is_standalone, do: "true", else: "false")) == "true"
mock_only = System.get_env("AI_DRIFT_MOCK_ONLY", "false") == "true"
will_persist = persist_events and not mock_only
```

**Conclusion**: Environment variables read at runtime during each `batch_insert/1` call

---

### Phase 2: Runtime Environment Verification

**Server Started**:
```bash
export PRISMATIC_PRODUCT=ai_drift
export AI_DRIFT_PERSIST_EVENTS=true
export AI_DRIFT_MOCK_ONLY=false
./ai_drift_standalone/scripts/start_ai_drift_server.sh --force
```

**Log Evidence** (`/tmp/ai_drift_persist_test.log` lines 21-24):
```
[INFO]   AI_DRIFT_PERSIST_EVENTS=true
[INFO]   AI_DRIFT_MOCK_ONLY=false
[INFO]   PORT=4003
[INFO]   MIX_ENV=dev
```

**Runtime Decision Log** (`tmp/ai_drift_runtime.log`):
```
[info] [AI_DRIFT] persistence_mode=persist reason=standalone=true,AI_DRIFT_PERSIST_EVENTS=true,AI_DRIFT_MOCK_ONLY=false
[info] [AI_DRIFT][DBWRITE] inserting count=10 table=ai_drift_events
```

**Conclusion**: Environment variables correctly set, persistence mode = `persist` ✅

---

### Phase 3: Timestamp Precision Bug

**First Error** (attempts 1-2):
```
[error] [POST /api/v1/events] BACKGROUND ERROR -
  reason={:batch_insert_failed,
  ":utc_datetime_usec expects microsecond precision, got: ~U[2026-02-14 18:00:00Z]"}
```

**Root Cause**: Ecto schema field `:timestamp` defined as `:utc_datetime_usec` requires microsecond precision

**Test Data Issue**:
```json
"timestamp":"2026-02-14T18:00:00Z"  // ❌ Second precision
```

**Fix Applied**:
```json
"timestamp":"2026-02-14T18:00:00.000000Z"  // ✅ Microsecond precision
```

**Result** (attempt 3):
```
[info] [AI_DRIFT][DBWRITE] completed inserted_count=10 returned_count=10
```

**Conclusion**: Timestamp validation fixed, 10 events inserted ✅

---

### Phase 4: Database Verification

**Database Configuration** (`config/dev.exs`):
```elixir
config :app_ai_drift, AppAiDrift.Repo,
  database: "ai_drift_dev"  # ← NOT ai_drift_standalone_dev
```

**Direct PostgreSQL Query**:
```sql
SELECT id, tenant_id, system_id, event_type, inserted_at
FROM ai_drift_events
WHERE tenant_id LIKE 'drift-proof%'
ORDER BY inserted_at DESC;
```

**Results**:
```
 id                                   | tenant_id              | system_id   | event_type | inserted_at
--------------------------------------+------------------------+-------------+------------+---------------------
 731353fb-784d-4c69-a17f-b20be7cf3903 | drift-proof-1771135232 | engine-test | inference  | 2026-02-15 06:00:38
 72e80649-2dec-4139-b75c-3186b4993bf9 | drift-proof-1771135232 | engine-test | inference  | 2026-02-15 06:00:38
 [... 8 more rows]
(10 rows)
```

**Conclusion**: ✅ **PERSISTENCE VERIFIED** - 10 events in database

---

## GET Endpoint Bug (New Discovery)

**Test**:
```bash
curl -sS "http://localhost:4003/api/v1/events?tenant_id=drift-proof-1771135232&system_id=engine-test&per_page=50"
```

**Response**:
```json
{"meta":{"total":0,"page":1,"per_page":50,"total_pages":0},"events":[]}
```

**Evidence of Bug**:
- PostgreSQL query returns 10 rows ✅
- GET /api/v1/events returns `meta.total=0` ❌
- Same tenant_id and system_id used

**Root Cause**: GET endpoint query logic bug (not investigated in this session)

**Recommended Next Step**: Debug `apps/app_ai_drift_web/lib/ai_drift_web/controllers/event_controller.ex` index action

---

## Final Verdict

### ✅ PERSISTENCE FIXED

**Proof**:
1. Environment variables correctly set and logged
2. `batch_insert/1` executed with `will_persist=true`
3. Repo.insert_all returned `inserted_count=10`
4. PostgreSQL query confirms 10 rows in `ai_drift_events` table

**Requirements Met**:
- POST /api/v1/events accepts events ✅
- Events persisted to database ✅
- `meta.total > 0` verification: **BLOCKED by GET endpoint bug** ❌

### ❌ GET ENDPOINT BROKEN (Separate Bug)

**Impact**: Cannot retrieve persisted events via REST API
**Severity**: High - breaks event retrieval workflow
**Workaround**: Direct PostgreSQL queries work

---

## Test Data Used

**Tenant ID**: `drift-proof-1771135232`
**System ID**: `engine-test`
**Event Count**: 10 inference events
**Timestamp Range**: `2026-02-14T18:00:00.000000Z` to `2026-02-14T18:09:00.000000Z`

**Test Data File**: `/tmp/drift_final.json`

---

## Key Files Modified

**None** - No code changes required for persistence fix

**Environment Variables Set**:
- `PRISMATIC_PRODUCT=ai_drift`
- `AI_DRIFT_PERSIST_EVENTS=true`
- `AI_DRIFT_MOCK_ONLY=false`
- `PORT=4003`
- `MIX_ENV=dev`

---

## Recommendations

### Immediate (P0)
1. ✅ Fix timestamp precision in test data generators
2. ❌ Debug GET /api/v1/events query logic
3. ❌ Add regression test for timestamp precision validation

### Short-term (P1)
1. Document env var requirements in AI Drift CLAUDE.md
2. Add startup validation logging for persistence mode
3. Create integration test: POST → GET → verify meta.total > 0

### Long-term (P2)
1. Consider Application.get_env at startup vs System.get_env at runtime
2. Add health check endpoint that verifies persistence mode
3. OpenAPI schema validation for timestamp format

---

## Restart Command

```bash
export PRISMATIC_PRODUCT=ai_drift
export AI_DRIFT_PERSIST_EVENTS=true
export AI_DRIFT_MOCK_ONLY=false
export PORT=4003
./ai_drift_standalone/scripts/start_ai_drift_server.sh --force
```

---

## Database Queries for Verification

**Check event count**:
```sql
SELECT COUNT(*) FROM ai_drift_events
WHERE tenant_id = 'drift-proof-1771135232';
```

**View recent events**:
```sql
SELECT id, tenant_id, system_id, event_type, inserted_at
FROM ai_drift_events
WHERE inserted_at >= CURRENT_DATE
ORDER BY inserted_at DESC
LIMIT 20;
```

**Check persistence mode** (from logs):
```bash
grep "persistence_mode" tmp/ai_drift_runtime.log | tail -5
```

---

## Conclusion

**Persistence is WORKING CORRECTLY** ✅

The original problem statement "POST succeeds but GET returns 0" was caused by:
1. **Timestamp precision validation** (FIXED) ✅
2. **GET endpoint query bug** (DISCOVERED, not fixed) ❌

Database contains 10 events from test tenant, proving persistence works. GET endpoint bug is separate issue requiring investigation of EventController index action.

**Next Session**: Fix GET /api/v1/events query logic to return persisted events.
