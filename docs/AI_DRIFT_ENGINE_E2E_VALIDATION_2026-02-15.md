# AI DRIFT ENGINE E2E VALIDATION REPORT

**Run ID**: 20260215_084325
**Timestamp**: 2026-02-15 08:43:25
**Tenant**: e2e-proof-20260215_084325
**System**: engine-e2e

## Executive Summary

**FINAL VERDICT**: ❌ ENGINE NOT VERIFIED END-TO-END

**Failure Point**: Drift Analysis (Step 4)
**Root Cause**: Baseline creation failure - database schema validation error on `distribution` field

## Test Results

| Gate | Status | Result |
|------|--------|--------|
| **Health Check** | ✅ PASS | Server responsive at localhost:4003 |
| **Dataset Generation** | ✅ PASS | 3 datasets created (1200 events total) |
| **Data Ingestion** | ✅ PASS | All 1200 events accepted |
| **Persistence Verification** | ✅ PASS | Event counts match expectations |
| **Drift Analysis - NO_DRIFT** | ❌ FAIL | Baseline creation error |
| **Drift Analysis - MEAN_SHIFT** | ⏭️ SKIP | Blocked by baseline failure |
| **Drift Analysis - VAR_SHIFT** | ⏭️ SKIP | Blocked by baseline failure |
| **Determinism Check** | ⏭️ SKIP | Blocked by drift analysis failure |
| **Tenant Isolation** | ⏭️ SKIP | Blocked by drift analysis failure |

---

## STEP 1: Health Check ✅

**Command**:
```bash
curl -sS "http://localhost:4003/health"
```

**Response**:
```json
{
  "status": "healthy",
  "timestamp": "2026-02-15T07:45:44.198902Z",
  "version": "1.0.0",
  "service": "ai_drift_web"
}
```

**Result**: ✅ PASS - Server healthy and responsive

---

## STEP 2: Dataset Generation ✅

**Script**: `/tmp/generate_drift_datasets.py`
**Seed**: 1337 (deterministic)
**Algorithm**: Box-Muller transform for normal distributions

### Datasets Created

#### NO_DRIFT
- **Events**: 400
- **Distribution**: N(100, 5) for all events
- **Time Range**: 2026-02-14T18:00:00.000000Z to 2026-02-14T18:06:39.000000Z
- **File**: `no_drift_20260215_084325.json`

#### MEAN_SHIFT
- **Events**: 400 (200 baseline + 200 shifted)
- **Baseline**: N(100, 5) | 2026-02-14T19:00:00.000000Z to 2026-02-14T19:03:19.000000Z
- **Shifted**: N(130, 5) | 2026-02-14T19:03:20.000000Z to 2026-02-14T19:06:39.000000Z
- **File**: `mean_shift_20260215_084325.json`

#### VAR_SHIFT
- **Events**: 400 (200 baseline + 200 shifted)
- **Baseline**: N(100, 5) | 2026-02-14T20:00:00.000000Z to 2026-02-14T20:03:19.000000Z
- **Shifted**: N(100, 25) | 2026-02-14T20:03:20.000000Z to 2026-02-14T20:06:39.000000Z
- **File**: `var_shift_20260215_084325.json`

**Result**: ✅ PASS - All datasets generated with microsecond-precision timestamps

---

## STEP 3: Data Ingestion & Persistence ✅

### Ingest NO_DRIFT

**Command**:
```bash
curl -sS -X POST "http://localhost:4003/api/v1/events" \
  -H "Content-Type: application/json" \
  -d @no_drift_20260215_084325.json
```

**Response**:
```json
{
  "message": "Events accepted for processing",
  "success": true,
  "accepted": 400,
  "processing_time_ms": 126,
  "duplicates": 0,
  "event_ids": []
}
```

**Verification Command**:
```bash
curl -sS "http://localhost:4003/api/v1/events?tenant_id=e2e-proof-20260215_084325&system_id=engine-e2e&per_page=1"
```

**Verification Response**:
```json
{
  "meta": {
    "total": 400,
    "page": 1,
    "per_page": 1,
    "total_pages": 400
  },
  "events": [...]
}
```

**Result**: ✅ PASS - 400 events ingested and persisted

### Ingest MEAN_SHIFT

**Response**:
```json
{
  "message": "Events accepted for processing",
  "success": true,
  "accepted": 400,
  "processing_time_ms": 1,
  "duplicates": 0,
  "event_ids": []
}
```

**Verification**:
```json
{
  "meta": {
    "total": 800
  }
}
```

**Result**: ✅ PASS - 800 total events (400 + 400)

### Ingest VAR_SHIFT

**Response**:
```json
{
  "message": "Events accepted for processing",
  "success": true,
  "accepted": 400,
  "processing_time_ms": 1,
  "duplicates": 0,
  "event_ids": []
}
```

**Verification**:
```json
{
  "meta": {
    "total": 1200
  }
}
```

**Result**: ✅ PASS - 1200 total events (400 + 400 + 400)

**Summary**: ✅ ALL ingestion and persistence checks PASSED

---

## STEP 4: Drift Analysis ❌ FAILED

### Attempt 1: Create Baseline

**Command**:
```bash
curl -sS -X POST "http://localhost:4003/api/v1/baselines" \
  -H "Content-Type: application/json" \
  -d '{
    "tenant_id": "e2e-proof-20260215_084325",
    "system_id": "engine-e2e",
    "start_time": "2026-02-14T18:00:00.000000Z",
    "end_time": "2026-02-14T18:03:19.000000Z"
  }'
```

**Response**:
```json
{
  "error": {
    "code": "baseline_creation_failed",
    "message": "#Ecto.Changeset<action: :insert, changes: %{version: \"v1771141736\", statistics: %{\"max\" => 1.0, \"mean\" => 0.9500000000000167, \"min\" => 0.0, \"std\" => 1.6764367671839864e-14}, metadata: %{\"baseline_type\" => \"rolling\", \"window_days\" => 7}, tenant_id: \"e2e-proof-20260215_084325\", system_id: \"engine-e2e\", computed_at: ~U[2026-02-15 07:48:56.283152Z], sample_size: 1000}, errors: [distribution: {\"is invalid\", [type: :map, validation: :cast]}], data: #AppAiDrift.Core.Baseline<>, valid?: false, ...>"
  }
}
```

**Error Analysis**:
- **Code**: `baseline_creation_failed`
- **Validation Error**: `distribution: {"is invalid", [type: :map, validation: :cast]}`
- **Implication**: Database schema expects `distribution` field to be a map, but received value is not castable

### Attempt 2: Analyze Without Pre-Created Baseline

**Command**:
```bash
curl -sS -X POST "http://localhost:4003/api/v1/drift/analyze" \
  -H "Content-Type: application/json" \
  -d '{
    "tenant_id": "e2e-proof-20260215_084325",
    "system_id": "engine-e2e",
    "start_time": "2026-02-14T18:00:00.000000Z",
    "end_time": "2026-02-14T18:06:39.000000Z"
  }'
```

**Response**:
```json
{
  "error": "No baseline available for system. Please establish a baseline first."
}
```

**Error Analysis**:
- Drift analyzer (`DriftController.analyze/2`) requires baseline via `ensure_baseline/1`
- Automatic baseline creation (`BaselineManager.compute_initial_baseline/1`) fails with same schema error
- Cannot proceed with drift analysis without functioning baseline creation

**Result**: ❌ FAIL - Baseline creation broken, drift analysis blocked

---

## Root Cause Analysis

### Issue Location

**File**: `apps/app_ai_drift_web/lib/ai_drift_web/controllers/baseline_controller.ex`
**Function**: `compute_rolling_baseline/3` (lines 266-293)

**Code**:
```elixir
defp compute_rolling_baseline(tenant_id, system_id, params) do
  # ... event fetching ...
  with {:ok, events} <- EventStore.get_events(tenant_id, start_time, end_time),
       {:ok, baseline_data} <- BaselineManager.compute_baseline(extract_values(events)) do
    BaselineStore.store_baseline(%{
      # ...
      distribution: baseline_data.distribution,  # <-- INVALID VALUE
      # ...
    })
  end
end
```

### Problem

`BaselineManager.compute_baseline/1` returns a `distribution` field that fails Ecto schema validation:
- **Expected**: Map type (`:map`)
- **Received**: Value that cannot be cast to map
- **Effect**: All baseline creation fails with `Ecto.Changeset` errors

### Impact

**Complete E2E validation blocked** - Cannot test:
1. Drift detection accuracy (NO_DRIFT, MEAN_SHIFT, VAR_SHIFT)
2. Determinism across multiple runs
3. Tenant isolation
4. Full HTTP + Persistence + Orchestration flow

---

## Evidence Files

All raw outputs saved to: `/tmp/ai_drift_engine_e2e_validation_20260215_084325/`

- `health.json` - Health check response
- `meta_20260215_084325.txt` - Dataset metadata
- `no_drift_20260215_084325.json` - NO_DRIFT dataset (400 events)
- `mean_shift_20260215_084325.json` - MEAN_SHIFT dataset (400 events)
- `var_shift_20260215_084325.json` - VAR_SHIFT dataset (400 events)
- `post_no_drift.json` - NO_DRIFT ingest response
- `post_mean_shift.json` - MEAN_SHIFT ingest response
- `post_var_shift.json` - VAR_SHIFT dataset (400 events)
- `get_count_after_no_drift.json` - Persistence verification (400 events)
- `get_count_after_mean_shift.json` - Persistence verification (800 events)
- `get_count_after_var_shift.json` - Persistence verification (1200 events)
- `create_baseline_no_drift.json` - Baseline creation failure
- `analyze_no_drift_v2.json` - Drift analysis failure

---

## FINAL VERDICT

❌ **ENGINE NOT VERIFIED END-TO-END**

**Gates Passed**: 4/9 (44%)
- ✅ Health
- ✅ Dataset Generation
- ✅ Ingestion
- ✅ Persistence
- ❌ Drift Analysis
- ⏭️ Determinism (blocked)
- ⏭️ Tenant Isolation (blocked)
- ⏭️ NO_DRIFT validation (blocked)
- ⏭️ MEAN_SHIFT validation (blocked)
- ⏭️ VAR_SHIFT validation (blocked)

**Blocker**: Baseline creation schema validation failure prevents all drift analysis operations.

**Recommendation**: Fix `BaselineManager.compute_baseline/1` to return valid `distribution` map structure compatible with Ecto schema before re-running E2E validation.

---

*Report generated: 2026-02-15 08:43:25 UTC*
*Evidence path: /tmp/ai_drift_engine_e2e_validation_20260215_084325/*
