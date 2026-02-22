# EPISTEMIC ENGINE — CANONICAL OUTPUT EXPOSURE HOTFIX

**CANONICAL DATE**: 2026-02-10
**STATUS**: FINAL — ACCEPTED
**AUTHORITY**: ARCHER SUPREME
**ROLE**: FIELD MAPPING RESOLUTION FOR STEP 2

**EXTENDS**:
- EPISTEMIC_ENGINE_CANONICAL_IMPLEMENTATION_2026-02-05.md
- EPISTEMIC_ENGINE_CANONICAL_OUTPUT_EXPOSURE_2026-02-09.md

**SUPERSEDES**: EPISTEMIC_ENGINE_CANONICAL_OUTPUT_EXPOSURE_2026-02-09.md (field mapping section ONLY)

**BINDING RULE**:
This document is canonically bound to the date 2026-02-10.
It overrides 2026-02-09 ONLY for field mapping/availability.
All other requirements from 2026-02-09 remain unchanged.

---

## PURPOSE OF THIS HOTFIX

Resolve blocking issue: database schema field mismatch vs canonical external field names.
Unblock STEP 2 implementation immediately.
No other scope or changes.

---

## CANONICAL RESOLUTION: FIELD MAPPING (EXPLICIT)

### Source of Truth

SOURCE TABLE (unchanged):
- ai_drift_epistemic_states

### Database to API Field Mapping (CANONICAL)

This mapping is **CANONICALLY AUTHORIZED** for external exposure.
This is NOT considered "rename/transform" violation.
This is explicit projection mapping for API contract compliance.

**CANONICAL FIELD MAPPINGS** (REQUIRED):

| API Field Name (External) | Database Column | Mapping Type |
|---------------------------|-----------------|--------------|
| epistemic_status | state_type | Direct |
| confidence_score | confidence | Direct |
| uncertainty_score | uncertainty | Direct |
| bifurcation_detected | (computed) | Computed |

### Bifurcation Field Resolution (CANONICAL)

**SELECTED OPTION**: Computed from existing data

**CANONICAL COMPUTATION**:
```
bifurcation_detected := (state_type == "bifurcating")
```

**JUSTIFICATION**:
- No database field `bifurcation_detected` exists in ai_drift_epistemic_states table
- `state_type` column CAN have value "bifurcating" per schema definition
- Computation is deterministic and side-effect free
- No joins required (preserves read-only contract)
- Preserves data integrity (derived from single source of truth)

**TYPE**: boolean (true if state_type is "bifurcating", false otherwise)

### All Other Fields (Unchanged)

**Identity Fields** (Direct mapping, no changes):
- tenant_id → tenant_id
- system_id → system_id
- bucket_start → bucket_start
- bucket_size_sec → bucket_size_sec
- engine_version → engine_version
- ruleset_hash → ruleset_hash

**Metadata Fields** (Direct mapping, no changes):
- observed_at → observed_at
- last_event_at → last_event_at
- inserted_at → inserted_at

---

## ALL OTHER REQUIREMENTS FROM 2026-02-09 (UNCHANGED)

The following remain exactly as specified in 2026-02-09:

- **Endpoints**: `GET /api/v1/epistemic/states` and `GET /api/v1/epistemic/states/{id}`
- **Request Parameters**: tenant_id (required), system_id, bucket_start, limit, offset
- **Response Format**: JSON structure with data array and pagination
- **Authentication**: API key in Authorization header
- **Authorization**: Tenant isolation enforced
- **Rate Limiting**: 1000 requests/hour per API key
- **Error Handling**: 400, 401, 403, 404, 429, 500, 503 codes
- **Pagination**: LIMIT/OFFSET with defaults
- **Ordering**: by inserted_at ASC
- **Implementation Boundary**: STEP 2 only

---

## IMPLEMENTATION GUIDANCE

### Field Projection (Controller Level)

When querying ai_drift_epistemic_states:
1. SELECT all required columns from database
2. Project to external API field names in controller/view
3. Compute bifurcation_detected from state_type
4. Return JSON with canonical field names

### Example Transformation

**Database Row**:
```elixir
%AppAiDrift.Epistemic.State{
  state_type: "bifurcating",
  confidence: 0.85,
  uncertainty: 0.15,
  # ... other fields
}
```

**API Response**:
```json
{
  "epistemic_status": "bifurcating",
  "confidence_score": 0.85,
  "uncertainty_score": 0.15,
  "bifurcation_detected": true,
  ...
}
```

### No Schema Changes Required

- NO database migrations needed
- NO Ecto schema modifications needed
- Mapping happens at serialization layer only
- Source of truth table unchanged

---

## CANONICAL LOCK

This document becomes CANONICAL upon:

1. ✅ Signed by ARCHER SUPREME (HEREBY SIGNED)
2. ✅ Assigned canonical date: 2026-02-10
3. ✅ Reviewed for contradiction with 2026-02-05 and 2026-02-09 canon (NO CONFLICTS)
4. ✅ Explicitly states it unblocks STEP 2 only (CONFIRMED)

After lock:
- STEP 2 may proceed immediately
- Field mapping is canonically authorized
- No other steps are implied or authorized

---

## STEP 2 IMPLEMENTATION AUTHORIZATION

**HEREBY AUTHORIZED**: Implementation of STEP 2 (Canonical Output Exposure) with field mapping

**EXECUTION MODE**: ALPINE STYLE (minimal, explicit, fail-closed)

**DELIVERABLES REQUIRED**:
1. REST endpoint implementation per 2026-02-09 specification
2. Field mapping layer per this hotfix (2026-02-10)
3. Authentication integration with existing system
4. Response serialization in canonical JSON format
5. Integration tests verifying all endpoints and field mappings

**BLOCKING RESOLUTION**: The blocking verdict "database schema field mismatch" is hereby RESOLVED. STEP 2 may proceed immediately.

---

## SIGNATURE AND AUTHORIZATION

**Canonical Authority**: ARCHER SUPREME
**Date**: 2026-02-10
**Mission**: COSMIC CLEARANCE FIELD MAPPING HOTFIX
**Document Status**: FINAL AND BINDING

**Scope Authorization**: STEP 2 ONLY - Canonical Output Exposure with Field Mapping
**Implementation Authority**: IMMEDIATE
**Compliance**: ALPINE STYLE + NO MERCY, NO DOUBTS doctrine

**ARCHER SUPREME SIGNATURE**: CANONICALLY APPROVED ✅

---

**END OF CANONICAL HOTFIX DOCUMENT**

This document represents the complete canonical field mapping resolution for Epistemic Engine output exposure. Implementation may proceed immediately under ARCHER SUPREME authority with COSMIC CLEARANCE.

🏹 **BLOCKING RESOLVED. FIELD MAPPING CANONICALLY AUTHORIZED. STEP 2 UNBLOCKED.** 🎯

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
