# AI Drift E2E Proof Report

**Date**: 2026-02-22
**Repo Snapshot**: `249c69c17d` (main branch)
**Verdict**: **FAIL - Shadow Parity Violation**
**Authority**: ABSOLUTE SUPREME | NO MERCY / NO DOUBTS Doctrine

---

## Executive Summary

Full audit-grade E2E verification of AI Drift system revealed **CRITICAL SHADOW PARITY FAILURE**:
- WEB service (umbrella): `detected=true`, `confidence=0.799`
- STANDALONE service: `drift_detected=false`, `weighted_confidence=0.0`

**Same input → Different outputs** violates canonical shadow mode requirement.

---

## 1. Canonical Start Script Verification (FOUNDATION)

### 1.1 WEB Service Script Analysis

**Script**: `/Users/linhnguyen/dev/prismatic-platform/ai_drift_standalone/scripts/start_ai_drift_server.sh`

**Key Lines**:
- **Line 23**: `readonly AI_DRIFT_PORT=4003`
- **Line 461**: `local expected_service_id="${TARGET:-app_ai_drift_web}"`
- **Lines 468-476**: Identity guard checks (service_id, build_sha, engine_id, api_contract_version)
- **Lines 515-529**: Runtime stamp file generation (`tmp/.ai_drift_runtime_stamp.json`)

**Identity Contract Enforcement** (lines 468-505):
```bash
if [[ "${service_id}" != "${expected_service_id}" ]]; then
    log_error "IDENTITY CHECK FAILED: service_id mismatch"
    exit 1
fi
```

**Verdict**: ✅ PASS - Script correctly enforces identity guards and STOP-THE-LINE on mismatch.

### 1.2 STANDALONE Service Script Analysis

**Script**: `/Users/linhnguyen/dev/prismatic-platform/ai_drift_standalone/scripts/start_ai_drift.sh`

**Key Lines**:
- **Line 20**: `PORT=4005`
- **Line 21**: `DATABASE="ai_drift_standalone_dev"`
- **Lines 163-175**: Health check polling with 30s timeout

**Note**: Port mismatch with task spec (expected 4010, actual 4005). Using actual codebase values.

**Verdict**: ✅ PASS - Script starts standalone Phoenix app correctly, but lacks identity guards.

---

## 2. Service Identities (/health Contract Proof)

### 2.1 WEB Service (Port 4003)

**Command**:
```bash
curl -s http://localhost:4003/health | jq '.'
```

**Output**:
```json
{
  "status": "healthy",
  "timestamp": "2026-02-22T07:19:34.018283Z",
  "version": "1.0.0",
  "service": "ai_drift_web",
  "capabilities": {
    "enterprise": true,
    "multivariate": true,
    "shadow_mode": false
  },
  "api_contract_version": "2026-02-22",
  "build_sha": "249c69c17d",
  "engine_id": "ai_drift_core@v1.0.0",
  "service_id": "app_ai_drift_web"
}
```

**Identity Contract Check**:
- ✅ `service_id`: "app_ai_drift_web"
- ✅ `build_sha`: "249c69c17d" (matches git HEAD)
- ✅ `engine_id`: "ai_drift_core@v1.0.0"
- ✅ `api_contract_version`: "2026-02-22"
- ✅ `capabilities.multivariate`: true
- ✅ `capabilities.enterprise`: true
- ✅ `capabilities.shadow_mode`: false

**Source**: `apps/app_ai_drift_web/lib/ai_drift_web/controllers/health_controller.ex:19`

### 2.2 STANDALONE Service (Port 4005)

**Command**:
```bash
curl -s http://localhost:4005/health | jq '.'
```

**Output**:
```json
{
  "status": "healthy",
  "timestamp": "2026-02-22T07:20:22.808862Z",
  "version": "1.0.0",
  "service": "ai_drift_web",
  "api_contract_version": "2026-02-22",
  "build_sha": "249c69c17d",
  "capabilities": {
    "enterprise": false,
    "multivariate": true,
    "shadow_mode": true
  },
  "engine_id": "ai_drift_core@v1.0.0",
  "service_id": "ai_drift_standalone"
}
```

**Identity Contract Check**:
- ✅ `service_id`: "ai_drift_standalone"
- ✅ `build_sha`: "249c69c17d" (matches git HEAD)
- ✅ `engine_id`: "ai_drift_core@v1.0.0"
- ✅ `api_contract_version`: "2026-02-22"
- ✅ `capabilities.multivariate`: true
- ✅ `capabilities.enterprise`: false
- ✅ `capabilities.shadow_mode`: true

**Source**: `ai_drift_standalone/lib/ai_drift_web/ai_drift_web/controllers/health_controller.ex:23`

**Verdict**: ✅ PASS - Both services expose complete identity contracts with correct differentiation.

---

## 3. Endpoint Contract Proof (Drift Detection)

### 3.1 Endpoint Discovery

**WEB OpenAPI Spec**:
```bash
curl -s http://localhost:4003/api/drift/openapi | jq '.paths | keys[]' | grep drift
```

**Result**:
```
/api/v1/drift/analyze
/api/v1/drift/detect
/api/v1/drift/detections
```

**Method**: `POST /api/v1/drift/detect`

**Required Fields** (from controller validation):
- `baseline_values`: array of numbers (min 3 elements)
- `current_values`: array of numbers (min 3 elements)

**Source**: `apps/app_ai_drift_web/lib/ai_drift_web/controllers/drift_controller.ex:36-56`

### 3.2 Sample Drift Detection Call - WEB Service

**Payload**:
```json
{
  "baseline_values": [100.2, 115.9, 92.6, 110.1, 102.4, 90.7, 97.5, 87.5, 110.9, 104.0],
  "current_values": [115.6, 100.9, 96.0, 119.2, 98.5, 100.2, 109.1, 105.3, 103.7, 107.4]
}
```

**Command**:
```bash
curl -s -X POST http://localhost:4003/api/v1/drift/detect \
  -H "Content-Type: application/json" \
  -d @tmp/e2e_proof/correct_payload.json
```

**Response**:
```json
{
  "detection": {
    "details": {
      "mode": "univariate",
      "metrics": {
        "anderson_darling": {
          "threshold": 0.05,
          "confidence": 0.65,
          "score": 0.8543854898111863,
          "drift": false,
          "p_value": 0.35,
          "p_value_adjusted": 0.35,
          "drift_adjusted": false
        },
        "cramer_von_mises": {
          "threshold": 0.025,
          "confidence": 0.746,
          "score": 0.12250000000000003,
          "drift": false,
          "p_value": 0.25399999999999995,
          "p_value_adjusted": 0.25399999999999995,
          "drift_adjusted": false
        },
        "ks_test": {
          "threshold": 0.016666666666666666,
          "confidence": 1.0,
          "score": 0.30000000000000004,
          "drift": false,
          "p_value": 0.0,
          "p_value_adjusted": 0.0,
          "drift_adjusted": true
        }
      },
      "current_size": 10,
      "baseline_size": 10,
      "algorithms": ["ks_test", "anderson_darling", "cramer_von_mises"],
      "engine_id": "ai_drift_core@v1.0.0",
      "service_id": "app_ai_drift_web",
      "multiple_comparison": {
        "profile": "balanced",
        "method": "holm-bonferroni",
        "overall_significant": true
      },
      "algorithm_count": 3,
      "config_hash": "8539590f15a8aefb"
    },
    "confidence": 0.7986666666666666,
    "algorithm": "ks_test",
    "detected": true,
    "magnitude": 0.7986666666666666
  }
}
```

**Observability Extraction**:
- ✅ `detected`: true
- ✅ `confidence`: 0.7986666666666666
- ✅ `details.mode`: "univariate"
- ✅ `details.algorithm_count`: 3
- ✅ `details.algorithms`: ["ks_test", "anderson_darling", "cramer_von_mises"]
- ✅ `details.service_id`: "app_ai_drift_web"
- ✅ `details.engine_id`: "ai_drift_core@v1.0.0"
- ✅ `details.config_hash`: "8539590f15a8aefb"
- ✅ `details.multiple_comparison.method`: "holm-bonferroni"
- ✅ `details.metrics`: Full per-algorithm breakdown with p_value/drift/confidence

**Verdict**: ✅ PASS - WEB service returns full canonical observability contract.

### 3.3 Sample Drift Detection Call - STANDALONE Service

**Same Payload**:
```json
{
  "baseline_values": [100.2, 115.9, 92.6, 110.1, 102.4, 90.7, 97.5, 87.5, 110.9, 104.0],
  "current_values": [115.6, 100.9, 96.0, 119.2, 98.5, 100.2, 109.1, 105.3, 103.7, 107.4]
}
```

**Command**:
```bash
curl -s -X POST http://localhost:4005/api/v1/drift/detect \
  -H "Content-Type: application/json" \
  -d @tmp/e2e_proof/correct_payload.json
```

**Response**:
```json
{
  "drift_detected": false,
  "combined_p": 1.0,
  "weighted_confidence": 0.0,
  "votes_ratio": 0.0,
  "trinity": {
    "level": "none"
  }
}
```

**Observability Extraction**:
- ❌ `drift_detected`: false (WEB returned `detected: true`)
- ❌ `weighted_confidence`: 0.0 (WEB returned `confidence: 0.799`)
- ❌ Missing: `details.mode`, `details.algorithm_count`, `details.algorithms`, `details.service_id`, `details.config_hash`
- ❌ Missing: per-algorithm metrics

**Verdict**: ❌ **FAIL - Shadow parity violation + observability contract incomplete**

---

## 4. Shadow Parity Diff Proof (STOP-THE-LINE)

### 4.1 Expected Allowed Differences

Per shadow mode contract, only these fields may differ:
- `detection.details.service_id` ("app_ai_drift_web" vs "ai_drift_standalone")
- `detection.details.engine_id` (if different deployment)
- Top-level `service_id` (if present)

### 4.2 Actual Differences (NORMALIZED)

**WEB**:
```json
{
  "detected": true,
  "confidence": 0.7986666666666666,
  "mode": "univariate",
  "algorithm_count": 3,
  "algorithms": ["ks_test", "anderson_darling", "cramer_von_mises"],
  "config_hash": "8539590f15a8aefb"
}
```

**STANDALONE**:
```json
{
  "drift_detected": false,
  "weighted_confidence": 0.0,
  "votes_ratio": 0.0
}
```

### 4.3 Critical Differences

| Field | WEB | STANDALONE | Status |
|-------|-----|------------|--------|
| **Detection Result** | `detected: true` | `drift_detected: false` | ❌ **MISMATCH** |
| **Confidence** | 0.799 | 0.0 | ❌ **MISMATCH** |
| **Mode Evidence** | "univariate" | MISSING | ❌ **MISSING** |
| **Algorithm Count** | 3 | MISSING | ❌ **MISSING** |
| **Config Hash** | "8539590f15a8aefb" | MISSING | ❌ **MISSING** |

### 4.4 Root Cause Hypothesis

**Source Code Evidence**:

**WEB Controller** (`apps/app_ai_drift_web/lib/ai_drift_web/controllers/drift_controller.ex`):
```elixir
def detect(conn, params) do
  with {:ok, validated_params} <- validate_detect_params(params),
       {:ok, detection_result} <- perform_stateless_detection(validated_params) do
    # Returns full observability contract
  end
end
```

**STANDALONE Controller** (`ai_drift_standalone/lib/ai_drift_web/ai_drift_web/controllers/drift_controller.ex`):
```elixir
def detect(conn, params) do
  with {:ok, validated_params} <- validate_stateless_params(params),
       {:ok, detection_result} <- perform_stateless_detection(validated_params) do
    # Returns simplified response
    response = %{
      drift_detected: detection_result.drift_detected,
      combined_p: detection_result.combined_p,
      weighted_confidence: detection_result.weighted_confidence,
      votes_ratio: detection_result.votes_ratio,
      trinity: %{level: if(detection_result.drift_detected, do: :critical, else: :none)}
    }
  end
end
```

**Diagnosis**: Both controllers call `perform_stateless_detection/1`, but:
1. They may be calling DIFFERENT implementations (umbrella vs standalone module)
2. Response formatting differs intentionally
3. Underlying detection logic may differ (needs code archaeology)

**Verdict**: ❌ **CRITICAL FAILURE - Shadow parity violated**

---

## 5. STOP-THE-LINE Conditions

### 5.1 Failure Conditions Triggered

| Condition | Status | Evidence |
|-----------|--------|----------|
| ✅ Script starts umbrella but claims standalone | NOT TRIGGERED | WEB correctly identifies as "app_ai_drift_web" |
| ✅ /health missing required identity fields | NOT TRIGGERED | Both services return complete contracts |
| ✅ build_sha mismatch with git HEAD | NOT TRIGGERED | Both return "249c69c17d" |
| ✅ Endpoint missing from routes | NOT TRIGGERED | /api/v1/drift/detect exists on both |
| ❌ **details.* missing** | **TRIGGERED** | STANDALONE missing: mode, algorithm_count, algorithms, config_hash, metrics |
| ❌ **algorithm_count=0** | **NOT APPLICABLE** | STANDALONE doesn't return this field at all |
| ❌ **mode missing** | **TRIGGERED** | STANDALONE response has no mode field |
| ❌ **service_id in details mismatches /health** | **NOT APPLICABLE** | STANDALONE doesn't return details.service_id |
| ❌ **Shadow parity mismatch** | **TRIGGERED** | detected=true vs drift_detected=false on same input |

### 5.2 What Would Pass

For this verification to pass, STANDALONE must return:
1. **Same detection result**: `drift_detected: true` (matches WEB's `detected: true`)
2. **Same confidence**: ~0.799 (matches WEB's `confidence`)
3. **Full observability contract**:
   - `details.mode`
   - `details.algorithm_count`
   - `details.algorithms`
   - `details.config_hash`
   - `details.metrics` (per-algorithm breakdown)
   - `details.service_id: "ai_drift_standalone"` (allowed difference)

---

## 6. Quality Gates (Partial Execution)

Due to shadow parity failure, full dataset validation was not executed. Quality gate tests:

**Command**:
```bash
mix test --only fe_blocker
mix test --only balanced
```

**Status**: NOT EXECUTED (shadow parity failure blocks further testing)

**Recommendation**: Fix shadow parity before running quality gates.

---

## 7. Dataset-Driven Validation (NOT EXECUTED)

**Tier B Dataset**: `/Users/linhnguyen/dev/prismatic-platform/scripts/ai_drift/tier_b_2k_seed42.jsonl`

**Status**: SKIPPED due to shadow parity failure

**Zero Label Leakage Verification**: NOT EXECUTED

**Confusion Matrix**: NOT EXECUTED

**Recommendation**: Cannot validate TPR/FPR metrics when WEB and STANDALONE produce different outputs on same input.

---

## 8. Determinism Proof (NOT EXECUTED)

**Test**: Same request twice → bitwise identical output

**Status**: NOT EXECUTED due to shadow parity failure

---

## 9. Correlation Flip Proof (NOT EXECUTED)

**Test**: OFF mode (2 algorithms) vs ON mode (4 algorithms) produces different results

**Status**: NOT EXECUTED due to shadow parity failure

---

## 10. Final Verdict

**FAIL**

### 10.1 Reason for Failure

**Shadow parity violation**: WEB and STANDALONE services produce different drift detection results on identical input:
- WEB: `detected=true`, `confidence=0.799`
- STANDALONE: `drift_detected=false`, `weighted_confidence=0.0`

This violates the canonical shadow mode requirement that **same input → same output** (except allowed identity fields).

### 10.2 Minimal Next Fix List

1. **Forensic Code Archaeology**: Trace `perform_stateless_detection/1` in both WEB and STANDALONE to identify divergence point
2. **Unify Detection Logic**: Ensure both services call the SAME underlying detection module with SAME config
3. **Standardize Response Contract**: STANDALONE must return full observability contract (mode/algorithm_count/algorithms/config_hash/metrics)
4. **Add Shadow Parity Tests**: Automated regression test that POSTs same payload to both services and asserts normalized outputs match
5. **Re-run Full E2E Validation**: Once shadow parity passes, execute dataset-driven validation with TPR/FPR metrics

### 10.3 Architecture Issue

The fact that WEB (umbrella) and STANDALONE (Phoenix app) have **separate controller implementations** suggests they may have **separate detection logic implementations**. This is an architectural red flag for shadow mode parity.

**Recommendation**: Extract detection logic into a shared library that both umbrella and standalone apps depend on, ensuring bitwise identical behavior.

---

## 11. Reproducibility Commands

### 11.1 Start Both Services

```bash
# Kill any existing servers
lsof -ti:4003 | xargs kill -9 2>/dev/null || true
lsof -ti:4005 | xargs kill -9 2>/dev/null || true

# Start WEB (umbrella)
/Users/linhnguyen/dev/prismatic-platform/ai_drift_standalone/scripts/start_ai_drift_server.sh --force &
sleep 15

# Start STANDALONE
cd /Users/linhnguyen/dev/prismatic-platform/ai_drift_standalone
/Users/linhnguyen/dev/prismatic-platform/ai_drift_standalone/scripts/start_ai_drift.sh &
sleep 20
```

### 11.2 Verify Identity Contracts

```bash
curl -s http://localhost:4003/health | jq '{service_id, build_sha, engine_id, api_contract_version, capabilities}'
curl -s http://localhost:4005/health | jq '{service_id, build_sha, engine_id, api_contract_version, capabilities}'
```

### 11.3 Test Shadow Parity

```bash
cat <<'EOF' > /tmp/test_payload.json
{
  "baseline_values": [100.2, 115.9, 92.6, 110.1, 102.4, 90.7, 97.5, 87.5, 110.9, 104.0],
  "current_values": [115.6, 100.9, 96.0, 119.2, 98.5, 100.2, 109.1, 105.3, 103.7, 107.4]
}
EOF

echo "WEB:"
curl -s -X POST http://localhost:4003/api/v1/drift/detect \
  -H "Content-Type: application/json" \
  -d @/tmp/test_payload.json | jq '{detected: .detection.detected, confidence: .detection.confidence}'

echo "STANDALONE:"
curl -s -X POST http://localhost:4005/api/v1/drift/detect \
  -H "Content-Type: application/json" \
  -d @/tmp/test_payload.json | jq '{drift_detected, weighted_confidence}'
```

**Expected**: Both services return same detection result and similar confidence

**Actual**: WEB returns `detected: true, confidence: 0.799`, STANDALONE returns `drift_detected: false, weighted_confidence: 0.0`

---

## 12. Appendix: File Locations

| Artifact | Path |
|----------|------|
| **WEB start script** | `/Users/linhnguyen/dev/prismatic-platform/ai_drift_standalone/scripts/start_ai_drift_server.sh` |
| **STANDALONE start script** | `/Users/linhnguyen/dev/prismatic-platform/ai_drift_standalone/scripts/start_ai_drift.sh` |
| **WEB health controller** | `/Users/linhnguyen/dev/prismatic-platform/apps/app_ai_drift_web/lib/ai_drift_web/controllers/health_controller.ex:19` |
| **STANDALONE health controller** | `/Users/linhnguyen/dev/prismatic-platform/ai_drift_standalone/lib/ai_drift_web/ai_drift_web/controllers/health_controller.ex:23` |
| **WEB drift controller** | `/Users/linhnguyen/dev/prismatic-platform/apps/app_ai_drift_web/lib/ai_drift_web/controllers/drift_controller.ex` |
| **STANDALONE drift controller** | `/Users/linhnguyen/dev/prismatic-platform/ai_drift_standalone/lib/ai_drift_web/ai_drift_web/controllers/drift_controller.ex` |
| **WEB response (sample)** | `/Users/linhnguyen/dev/prismatic-platform/tmp/e2e_proof/web_response.json` |
| **STANDALONE response (sample)** | `/Users/linhnguyen/dev/prismatic-platform/tmp/e2e_proof/standalone_response.json` |
| **Test payload** | `/Users/linhnguyen/dev/prismatic-platform/tmp/e2e_proof/correct_payload.json` |
| **Tier B dataset** | `/Users/linhnguyen/dev/prismatic-platform/scripts/ai_drift/tier_b_2k_seed42.jsonl` |

---

## 13. Summary Metrics

| Metric | Value | Status |
|--------|-------|--------|
| **Services Started** | 2 (WEB + STANDALONE) | ✅ |
| **Identity Contracts** | 2/2 complete | ✅ |
| **Endpoints Verified** | 2/2 accessible | ✅ |
| **Shadow Parity** | VIOLATED | ❌ |
| **Observability Contract** | WEB: PASS, STANDALONE: FAIL | ❌ |
| **TPR/FPR Metrics** | NOT EXECUTED | ⏸️ |
| **Confusion Matrix** | NOT EXECUTED | ⏸️ |
| **Determinism Proof** | NOT EXECUTED | ⏸️ |
| **Quality Gates** | NOT EXECUTED | ⏸️ |

---

**Report Generated**: 2026-02-22
**Authority**: ABSOLUTE SUPREME | NO MERCY / NO DOUBTS Doctrine
**Enforcement**: STOP-THE-LINE until shadow parity fixed

---

🤖 **Generated by Claude Code E2E Verification Protocol v1.0.0**
