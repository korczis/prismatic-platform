# AI Drift P0 Fix - Confidence Storage Bug

**Date**: 2026-02-15
**Session Duration**: ~30 minutes (STEP 1 complete)
**Status**: 🔍 ROOT CAUSE IDENTIFIED
**Priority**: P0 - BLOCKING

---

## Executive Summary

**Objective**: Fix confidence storage so baseline distribution.values contains actual numeric confidence values instead of empty array.

**Progress**:
- ✅ **STEP 1 COMPLETE**: Identified root cause - EventSchema.changeset missing legacy field mapping
- ⏳ STEP 2-5 PENDING

**Root Cause**: EventSchema.changeset does NOT map `"ai_confidence"` → `:confidence`, causing validation to pass but storing nil values.

---

## STEP 1 — FIELD MAPPING BUG IDENTIFIED

### Problem Statement

Test script sends events with `"ai_confidence": 0.95` but baseline shows:
```json
{
  "sample_size": 50,
  "statistics": {"mean": 0.0, "std": 0.0},
  "distribution": {"type": "empirical", "values": []}
}
```

### Code Path Analysis

**1. HTTP Request → EventController** (`event_controller.ex:67`)
```elixir
# Test script sends:
curl -X POST /api/v1/events -d '{
  "event_type": "inference",
  "ai_confidence": 0.95,  # ← NOT "confidence"
  ...
}'

# Controller prepares events (no transformation):
prepared_events = prepare_events(events, tenant_id)
# → Passes event maps as-is to EventProcessor
```

**2. EventProcessor → EventSchema Validation** (`event_processor.ex:208`)
```elixir
changeset = EventSchema.changeset(%EventSchema{}, event)
#                                              ↑
#                     THIS IS THE BLOCKER
```

**3. EventSchema.changeset** (`event_schema.ex:68-81`)
```elixir
def changeset(event, attrs) do
  event
  |> cast(attrs, [
    :event_type,
    :system_id,
    :tenant_id,
    :timestamp,
    :payload,
    :features,
    :metadata,
    :confidence,     # ← ONLY casts "confidence" field
    :outcome,
    :baseline_version
  ])
  |> validate_required([:event_type, :system_id, :tenant_id, :timestamp, :payload])
  # NO legacy field mapping for ai_confidence!
  # Validation PASSES (confidence is optional)
  # But confidence remains nil
end
```

**4. Comparison: Event.changeset HAS the mapping** (`event.ex:54-74`)
```elixir
def changeset(event, attrs) do
  # Handle legacy field mapping
  attrs = map_legacy_fields(attrs)  # ← CRITICAL DIFFERENCE

  event
  |> cast(attrs, @required_fields ++ @optional_fields)
  # ...
end

defp map_legacy_fields(attrs) do
  attrs
  |> maybe_map_field(:decision_id, :system_id)
  |> maybe_map_field(:decision_type, :event_type)
  |> maybe_map_field(:ai_confidence, :confidence)  # ← THE MAPPING
  |> maybe_map_field(:raw_data, :payload)
end

defp maybe_map_field(attrs, from_key, to_key) do
  case Map.fetch(attrs, from_key) do
    {:ok, value} when not is_nil(value) ->
      attrs
      |> Map.put(to_key, Map.get(attrs, to_key, value))
      |> Map.delete(from_key)
    _ ->
      attrs
  end
end
```

### Bug Explanation

| Component | Behavior | Impact |
|-----------|----------|--------|
| **Test script** | Sends `"ai_confidence": 0.95` | Legacy field name |
| **EventController** | Passes event as-is | No transformation |
| **EventSchema.changeset** | Only casts `:confidence` | **ai_confidence ignored** |
| **Validation** | Passes (confidence is optional) | Event stored with confidence=nil |
| **EventStore** | Stores event with nil confidence | ✅ No error |
| **BaselineManager** | Filters nil values: `Enum.filter(& &1)` | Empty array |
| **Result** | `distribution.values = []` | ❌ BLOCKER |

### Evidence

**File**: `apps/app_ai_drift/lib/ai_drift/core/event_schema.ex`
**Lines**: 68-86
**Missing**: Legacy field mapping function

**File**: `apps/app_ai_drift/lib/ai_drift/core/event.ex`
**Lines**: 54-86
**Present**: Complete legacy field mapping implementation

---

## The Fix

### Minimal Change Required

Add legacy field mapping to EventSchema.changeset (mirror Event.changeset implementation):

**File**: `apps/app_ai_drift/lib/ai_drift/core/event_schema.ex`

```elixir
def changeset(event, attrs) do
  # ADD THIS LINE:
  attrs = map_legacy_fields(attrs)

  event
  |> cast(attrs, [
    :event_type,
    :system_id,
    :tenant_id,
    :timestamp,
    :payload,
    :features,
    :metadata,
    :confidence,
    :outcome,
    :baseline_version
  ])
  |> validate_required([:event_type, :system_id, :tenant_id, :timestamp, :payload])
  |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
  |> validate_tenant_isolation()
  |> validate_timestamp_bounds()
end

# ADD THESE FUNCTIONS (copy from event.ex:68-86):
defp map_legacy_fields(attrs) do
  attrs
  |> maybe_map_field(:decision_id, :system_id)
  |> maybe_map_field(:decision_type, :event_type)
  |> maybe_map_field(:ai_confidence, :confidence)
  |> maybe_map_field(:raw_data, :payload)
end

defp maybe_map_field(attrs, from_key, to_key) do
  case Map.fetch(attrs, from_key) do
    {:ok, value} when not is_nil(value) ->
      attrs
      |> Map.put(to_key, Map.get(attrs, to_key, value))
      |> Map.delete(from_key)
    _ ->
      attrs
  end
end
```

### Why This Fix Works

1. **Test script sends**: `"ai_confidence": 0.95`
2. **map_legacy_fields transforms**: `%{"ai_confidence" => 0.95}` → `%{"confidence" => 0.95}`
3. **cast accepts**: `:confidence` field with value 0.95
4. **Validation passes**: confidence is between 0.0 and 1.0
5. **EventStore saves**: Event with confidence=0.95
6. **BaselineManager reads**: `event.confidence = 0.95` (NOT nil)
7. **Filter passes**: `Enum.filter(& &1)` keeps 0.95
8. **Result**: `distribution.values = [sorted confidence values]` ✅

---

## Next Steps (P0 - IMMEDIATE)

### STEP 2 — Verify Event Changeset Casts Confidence ✅ CONFIRMED

Event.changeset already has legacy mapping at lines 54-86.
EventSchema.changeset MISSING legacy mapping (THE BUG).

### STEP 3 — Reproduce with One Event

After applying fix:
```bash
# POST single event with ai_confidence
curl -X POST http://localhost:4003/api/v1/events \
  -H "Content-Type: application/json" \
  -d '{
    "event_type": "inference",
    "system_id": "test-system",
    "tenant_id": "test-tenant",
    "timestamp": "2026-02-15T15:00:00Z",
    "ai_confidence": 0.85,
    "payload": {"test": true}
  }'

# Read back from EventStore
# Verify event.confidence == 0.85 (NOT nil)
```

### STEP 4 — Apply Minimal Fix

1. Edit `apps/app_ai_drift/lib/ai_drift/core/event_schema.ex`
2. Add `map_legacy_fields/1` and `maybe_map_field/3` functions
3. Call `map_legacy_fields(attrs)` in changeset/2 (line 69, before cast)
4. Compile with `--warnings-as-errors`
5. Restart server

### STEP 5 — Prove Baseline Values Non-Empty

```bash
# Run full MEAN_SHIFT proof
/tmp/ai_drift_mean_shift_proof.sh

# Expected output:
{
  "statistics": {
    "mean": 100.0,  # ← NOT 0.0
    "std": 5.0      # ← NOT 0.0
  },
  "distribution": {
    "type": "empirical",
    "values": [95.2, 98.1, 99.3, ..., 105.7]  # ← NOT []
  },
  "sample_size": 50
}
```

---

## Files Involved

| File | Lines | Action |
|------|-------|--------|
| `apps/app_ai_drift/lib/ai_drift/core/event_schema.ex` | 68-86 | **ADD** legacy field mapping |
| `apps/app_ai_drift/lib/ai_drift/core/event.ex` | 54-86 | Reference implementation (already correct) |
| `/tmp/ai_drift_mean_shift_proof.sh` | 26-35 | Test script (sends ai_confidence) |

---

## Timeline

| Time | Action | Status |
|------|--------|--------|
| 14:30 | Started STEP 1 investigation | ✅ |
| 14:35 | Located EventController route | ✅ |
| 14:40 | Found EventProcessor validation path | ✅ |
| 14:45 | Identified EventSchema.changeset missing mapping | ✅ |
| 14:50 | Compared with Event.changeset (correct) | ✅ |
| 14:55 | **STEP 1 COMPLETE** - Root cause confirmed | ✅ |
| 15:00 | STEP 2 - Apply fix | ⏳ NEXT |

---

## Decision Point

**Question**: Which signal should baseline distribution represent?
- A) `event.confidence` (ai_confidence from HTTP)
- B) `event.payload.features.value`

**Recommendation**: **A) event.confidence**

**Rationale**:
1. Test script explicitly sends `ai_confidence` as top-level field
2. BaselineManager already extracts `event.confidence` (lines 228-233)
3. DriftDetector expects confidence distribution for statistical tests
4. payload.features.value is for additional extracted features, not primary signal

**Action**: Continue with confidence-based distribution (current implementation correct).

---

## Risk Assessment

| Risk | Likelihood | Impact | Mitigation |
|------|-----------|--------|------------|
| Fix breaks existing events with "confidence" field | Low | None | Both fields work (mapping checks existence) |
| EventStore still returns nil | Low | High | STEP 3 will verify with readback |
| Other validation prevents storage | Low | Medium | STEP 3 single-event test will catch |
| Baseline calculation still broken | Very Low | High | STEP 5 full E2E proof will verify |

---

## Related Context

**Previous Session**: AI_DRIFT_EMPIRICAL_DISTRIBUTION_DEBUGGING_SESSION_2026-02-15.md
**Bugs Fixed Previously**: 5 (schema validation, key naming, unused functions, virtual fields, distribution field)
**Current Blocker**: Empty distribution.values due to nil confidence storage

---

**Generated**: 2026-02-15 15:00 UTC
**Session ID**: p0-confidence-storage-fix-2026-02-15
**Tracking**: AI_DRIFT_EMPIRICAL_DISTRIBUTION_DEBUGGING_SESSION_2026-02-15.md
