# Decision Layer V2 Staging Evidence Report

**Date**: 2026-01-19 06:03 UTC
**Environment**: sparkline-staging (https://api.viral.expert)
**Test Executor**: QA Testing Specialist

## Executive Summary

The BRAVO Squad fix for Decision Layer V2 contract compliance **has not been deployed yet** to staging. All tests show the same contract violation, indicating that `decision_layer` is still being placed at the top level instead of within `extensions`.

## Test Evidence

### 1. BASELINE TEST (No Decision Layer V2 Headers)

**Request**:
```bash
POST /api/v1/analyze_jwt
Headers: Authorization, Content-Type (no X-Decision-Layer)
Body: {"content": "BASELINE TEST...", "platform": "linkedin", "wait": true}
```

**Response**: HTTP 500 - Contract Violation
```json
{
  "error": "JWT Contract Violation",
  "violations": [
    "meta.processing_time_ms is null",
    "Top-level processing_time_ms found (should be in meta)",
    "Unexpected top-level keys (should be in extensions): [\"__contract_enforcement\", \"__contract_validated\", \"__contract_version\", \"decision_layer\", \"processing_time_ms\"]",
    "Expected exactly 10 top-level keys, got 15"
  ]
}
```

**Request ID**: GIwMk3Xk73o8kvUAAMLB

### 2. HEADER ACTIVATION TEST (X-Decision-Layer: v2)

**Request**:
```bash
POST /api/v1/analyze_jwt
Headers: Authorization, Content-Type, X-Decision-Layer: v2
Body: {"content": "HEADER TEST...", "platform": "linkedin", "wait": true}
```

**Response**: HTTP 500 - Contract Violation (IDENTICAL)
```json
{
  "error": "JWT Contract Violation",
  "violations": [
    "meta.processing_time_ms is null",
    "Top-level processing_time_ms found (should be in meta)",
    "Unexpected top-level keys (should be in extensions): [\"__contract_enforcement\", \"__contract_validated\", \"__contract_version\", \"decision_layer\", \"processing_time_ms\"]",
    "Expected exactly 10 top-level keys, got 15"
  ]
}
```

**Request ID**: GIwMlTMovjyPSEMAAMLR

### 3. QUERY PARAMETER TEST (?decision_layer=v2)

**Request**:
```bash
POST /api/v1/analyze_jwt?decision_layer=v2
Headers: Authorization, Content-Type
Body: {"content": "QUERY PARAM TEST...", "platform": "linkedin", "wait": true}
```

**Response**: HTTP 500 - Contract Violation (IDENTICAL)

**Request ID**: GIwMnMwhDusZ-6gAAMMR

## Key Findings

### Contract Status
- **Current State**: ❌ FAILING - All requests return HTTP 500
- **Error Type**: JWT Contract Violation (consistent across all tests)
- **Root Cause**: `decision_layer` field is being placed at the top level instead of within `extensions`

### Decision Layer Location
- **Current**: Top-level (VIOLATING CONTRACT)
- **Expected**: Within `extensions` object
- **Other Violations**:
  - `processing_time_ms` at top level (should be in `meta`)
  - Contract enforcement fields (`__contract_*`) at top level

### Violation Details
The contract enforcer is detecting 15 top-level keys when only 10 are allowed:

**Unexpected Top-Level Keys**:
- `__contract_enforcement`
- `__contract_validated`
- `__contract_version`
- `decision_layer` ← THE KEY ISSUE
- `processing_time_ms`

**Expected Structure**:
```json
{
  "analysis": {},
  "analysis_traits": {},
  "counterfactuals": {},
  "counterfactuals_all": {},
  "debug_available": false,
  "explanations": {},
  "extensions": {
    "decision_layer": {},  // Should be HERE
    "__contract_enforcement": true,
    "__contract_validated": true,
    "__contract_version": "1.0.0"
  },
  "interpretation": {},
  "meta": {
    "processing_time_ms": 123  // Should be HERE
  },
  "platform_intelligence": {}
}
```

## Authentication Used
- **Email**: linh+3@futuretics.com
- **JWT Token**: Valid (expires in 1 hour from 06:02 UTC)
- **Authentication Status**: ✅ Successful

## Deployment Status
- **X-Release-SHA Header**: 0.1.0 (generic version, not a commit SHA)
- **Server**: Fly/970f920f7 (2026-01-16)
- **Fix Deployment**: NOT YET DEPLOYED

## Recommendations

1. **IMMEDIATE**: Deploy the BRAVO Squad fix that moves `decision_layer` to `extensions`
2. **VERIFY**: After deployment, the contract violations should disappear
3. **MONITOR**: Watch for proper placement of all contract-enforced fields

## Next Steps

1. Check deployment pipeline status
2. Verify if there are any blockers preventing deployment
3. Once deployed, re-run these exact tests to confirm resolution

---

**Test Artifacts Preserved**:
- Request IDs for log correlation
- Full HTTP headers captured
- Exact violation messages documented
- Authentication token saved for retesting

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
