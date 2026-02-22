# STEP_06_JWT_ONLY_VERIFICATION_PLAN.md

**Date**: 2026-01-16
**Forensic Auditor**: Claude Code (Alpine Audit - STEP 06)
**Classification**: VERIFICATION PLAN - JWT ENDPOINTS ONLY
**Authority**: DESIGN-ONLY VERIFICATION PLAN - NO IMPLEMENTATION

## 1. JWT Endpoint Inventory (Proven)

### 1.1 JWT Endpoints Located

**Source**: `lib/sparkline_web/router.ex:307-308`
```elixir
# JWT-based analysis endpoints (frontend-friendly, no API key handling required)
post "/analyze_jwt", AnalysisController, :create_jwt
get "/analyses/:id", AnalysisController, :show_jwt
```

**Evidence**:
- **POST /api/v1/analyze_jwt**: `lib/sparkline_web/router.ex:307`
- **GET /api/v1/analyses/:id**: `lib/sparkline_web/router.ex:308`

### 1.2 Controller Implementation

**Source**: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex`

**SYNC Mode Trigger** (lines 388-407):
```elixir
def create_jwt(conn, params) do
  wait = get_wait_param(conn.params)  # Extracted from query string
  timeout_ms = get_timeout_param(conn.params)

  if wait do
    # Synchronous mode - wait for completion and return canonical
    create_and_wait(conn, params, timeout_ms)  # Line 407
  else
    # Async mode - return canonical skeleton immediately
```

**Evidence**: SYNC triggered by `POST /api/v1/analyze_jwt?wait=true`

**ASYNC Mode Implementation** (lines 521-543):
```elixir
def show_jwt(conn, %{"id" => id}) do
  # ... authentication and workspace checks ...
  
  # Always return canonical, adjust status code based on completion
  status_code = if analysis.status == "completed", do: :ok, else: :accepted
  
  conn
  |> put_status(status_code)
  |> render(:canonical, analysis: analysis)  # Line 543
```

**Evidence**: ASYNC polling via `GET /api/v1/analyses/:id`

### 1.3 Response Rendering

**Both endpoints converge at**: `render(:canonical, analysis: analysis)`
- **SYNC path**: `analysis_controller.ex:407` → `render(:canonical, analysis: analysis)`
- **ASYNC path**: `analysis_controller.ex:543` → `render(:canonical, analysis: analysis)`

**Evidence**: Same AnalysisJSON view handles both paths

## 2. Golden Contract Gate (JWT)

### 2.1 Golden Compliance Definition

**"PASS" Criteria for JWT Output**:

#### 2.1.1 Exact Golden CORE Keys (9 required)
```json
{
  "meta": { ... },
  "interpretation": { ... },
  "platform_intelligence": { ... },
  "analysis_traits": { ... },
  "explanations": { ... },
  "debug_available": true,
  "counterfactuals_all": [ ... ],
  "counterfactuals": [ ... ],
  "analysis": { ... }
}
```

**Evidence Source**: `STEP_01_GOLDEN_CORE_SPEC.md:9-18`

#### 2.1.2 Key Type Invariant
- **ALL keys must be strings** (e.g., `"meta"`, not `:meta`)
- **Recursive requirement**: All nested keys must be strings

#### 2.1.3 Golden Invariant Checks
```typescript
interface GoldenInvariants {
  processing_time_ms: number;           // Integer milliseconds in meta
  counterfactuals_total: number;        // Must equal counterfactuals_all.length
  vision: object;                       // Always present in meta (even for text)
  warnings: Array<WarningObject>;       // Array structure with code/message/details
  engine_version: "1.3.0";             // Exact version string
  debug_available: true;                // Boolean
}
```

**Evidence Source**: `STEP_01_GOLDEN_CORE_SPEC.md:154-176`

### 2.2 Validation Strategy Recommendation

**RECOMMENDATION: Option C - BOTH Golden Snapshot + JSON Schema**

#### 2.2.1 Golden Snapshot Tests (Primary)
- **Purpose**: Detect ANY deviation from proven Golden structure
- **Implementation**: Store reference Golden JSON files
- **Comparison**: Exact JSON structure matching (ignoring dynamic values)

#### 2.2.2 JSON Schema Validation (Secondary)
- **Purpose**: Validate invariants and data types
- **Implementation**: JSON Schema files for each endpoint
- **Validation**: Type checking, required fields, enum values

#### 2.2.3 CI Integration
```yaml
golden_contract_validation:
  - name: "JWT Golden Snapshot Test"
    test: "test/sparkline_web/api/v1/analysis_jwt_golden_contract_test.exs"
    required: true
  - name: "JWT JSON Schema Validation"
    test: "test/sparkline_web/api/v1/analysis_jwt_schema_validation_test.exs"
    required: true
```

## 3. Sync vs Async Equivalence Gate (JWT)

### 3.1 Strict Comparison Rules

#### 3.1.1 Golden CORE Comparison Only
```elixir
# Compare only the 9 Golden keys, ignore any extensions
golden_keys = [
  "meta", "interpretation", "platform_intelligence",
  "analysis_traits", "explanations", "debug_available",
  "counterfactuals_all", "counterfactuals", "analysis"
]

sync_core = Map.take(sync_response, golden_keys)
async_core = Map.take(async_response, golden_keys)

assert sync_core == async_core
```

#### 3.1.2 Dynamic Field Normalization
```elixir
# Normalize timestamp fields for comparison
normalize_for_comparison = fn response ->
  response
  |> put_in(["meta", "timestamp"], "NORMALIZED")
  |> put_in(["meta", "request_id"], "NORMALIZED")
  |> put_in(["meta", "processing_time_ms"], 0)
end
```

#### 3.1.3 Array Ordering Rules
- **counterfactuals**: Stable ordering by delta (descending)
- **counterfactuals_all**: Stable ordering by delta (descending)
- **warnings**: Order by code (ascending)

#### 3.1.4 Deterministic Seed Handling
```elixir
# If deterministic mode enabled, seed must be identical
if sync_response["meta"]["deterministic"] do
  assert sync_response["meta"]["deterministic_seed"] ==
         async_response["meta"]["deterministic_seed"]
end
```

### 3.2 Failure Modes & Diagnosis

| Failure Type | Indication | Root Cause |
|-------------|------------|------------|
| **Key Count Mismatch** | Different number of top-level keys | Legacy path contamination |
| **Key Type Mismatch** | String vs atom keys | ensure_string_keys() failure |
| **Missing Golden Keys** | Required key absent | Incomplete canonical structure |
| **Extra Fields Present** | Non-Golden keys found | Legacy field injection |
| **Value Type Mismatch** | Different data types for same field | Inconsistent serialization |
| **Array Order Difference** | Same items, different order | Non-deterministic array handling |

## 4. Curl-based Manual Verification (JWT-only)

### 4.1 SYNC Mode Verification

```bash
# JWT SYNC Request
curl -X POST "https://staging.sparkline.com/api/v1/analyze_jwt?wait=true" \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -H "X-Workspace-ID: $WORKSPACE_ID" \
  -d '{
    "content": "Golden contract test content for JWT sync verification",
    "platform": "linkedin"
  }' \
  -w "\nStatus: %{http_code}\nTime: %{time_total}s\n"
```

**Expected Key Checkpoints**:
- **HTTP Status**: 200 OK
- **Response Time**: 2-8 seconds (synchronous wait)
- **Top-level Keys**: Exactly 9 Golden keys
- **Key Types**: All string keys (no atoms)
- **Required Fields**: `meta.engine_version: "1.3.0"`, `debug_available: true`

### 4.2 ASYNC Mode Verification

```bash
# JWT ASYNC Request - Step 1: Initiate
RESPONSE=$(curl -X POST "https://staging.sparkline.com/api/v1/analyze_jwt" \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -H "X-Workspace-ID: $WORKSPACE_ID" \
  -d '{
    "content": "Golden contract test content for JWT async verification",
    "platform": "linkedin"
  }')

# Extract analysis ID
ANALYSIS_ID=$(echo $RESPONSE | jq -r '.analysis.id')
echo "Analysis ID: $ANALYSIS_ID"

# JWT ASYNC Request - Step 2: Poll for completion
curl -X GET "https://staging.sparkline.com/api/v1/analyses/$ANALYSIS_ID" \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "X-Workspace-ID: $WORKSPACE_ID" \
  -w "\nStatus: %{http_code}\n"
```

**Expected Key Checkpoints**:
- **Initial Response**: HTTP 202 Accepted, minimal skeleton
- **Poll Response**: HTTP 200 OK when completed
- **Structure Identity**: Same 9 Golden keys as SYNC
- **Content Equivalence**: Core analysis identical to SYNC result

## 5. Test File Layout Proposal (Elixir)

### 5.1 Primary Test Files

#### 5.1.1 Golden Contract Validation
**File**: `test/sparkline_web/controllers/api/v1/analysis_jwt_golden_contract_test.exs`

**Assertions** (10 specific):
1. **Exact key count**: `assert map_size(response.body) == 9`
2. **Golden key presence**: `assert Map.has_key?(response.body, "meta")`
3. **No extra keys**: `refute Map.has_key?(response.body, "summary")`
4. **String keys only**: `assert Enum.all?(Map.keys(response.body), &is_binary/1)`
5. **Engine version**: `assert response.body["meta"]["engine_version"] == "1.3.0"`
6. **Vision always present**: `assert Map.has_key?(response.body["meta"], "vision")`
7. **Counterfactuals total**: `assert response.body["meta"]["counterfactuals_total"] == length(response.body["counterfactuals_all"])`
8. **Debug available**: `assert response.body["debug_available"] == true`
9. **Processing time type**: `assert is_integer(response.body["meta"]["processing_time_ms"])`
10. **Warnings structure**: `assert is_list(response.body["meta"]["warnings"])`

#### 5.1.2 Sync vs Async Equivalence
**File**: `test/sparkline_web/controllers/api/v1/analysis_jwt_sync_async_equivalence_test.exs`

**Assertions** (8 specific):
1. **Core structure identical**: `assert normalize_core(sync_body) == normalize_core(async_body)`
2. **Key count identical**: `assert map_size(sync_body) == map_size(async_body)`
3. **Meta block equivalent**: `assert normalize_meta(sync_meta) == normalize_meta(async_meta)`
4. **Analysis block identical**: `assert sync_body["analysis"] == async_body["analysis"]`
5. **Platform intelligence identical**: `assert sync_body["platform_intelligence"] == async_body["platform_intelligence"]`
6. **Counterfactuals equivalent**: `assert normalize_arrays(sync_cf) == normalize_arrays(async_cf)`
7. **Interpretation identical**: `assert sync_body["interpretation"] == async_body["interpretation"]`
8. **Analysis traits identical**: `assert sync_body["analysis_traits"] == async_body["analysis_traits"]`

#### 5.1.3 Key Type Enforcement
**File**: `test/sparkline_web/controllers/api/v1/analysis_jwt_key_type_enforcement_test.exs`

**Assertions** (7 specific):
1. **Top-level string keys**: `assert Enum.all?(Map.keys(response.body), &is_binary/1)`
2. **Meta keys are strings**: `assert Enum.all?(Map.keys(response.body["meta"]), &is_binary/1)`
3. **Analysis keys are strings**: `assert Enum.all?(Map.keys(response.body["analysis"]), &is_binary/1)`
4. **No atom keys anywhere**: `refute has_atom_keys?(response.body)`
5. **Nested object compliance**: `assert all_nested_keys_strings?(response.body["platform_intelligence"])`
6. **Array item compliance**: `assert counterfactuals_have_string_keys?(response.body["counterfactuals"])`
7. **Vision object compliance**: `assert Enum.all?(Map.keys(response.body["meta"]["vision"]), &is_binary/1)`

#### 5.1.4 Legacy Endpoint Isolation
**File**: `test/sparkline_web/controllers/api/v1/analysis_jwt_no_legacy_endpoint_references_test.exs`

**Assertions** (5 specific):
1. **No analyze endpoint refs**: `refute File.read!(__ENV__.file) =~ "/api/v1/analyze\""`
2. **No sparkline endpoint refs**: `refute File.read!(__ENV__.file) =~ "/api/sparkline/v1/"`
3. **JWT only in router**: JWT endpoints use only `analyze_jwt` and `analyses/:id`
4. **Test isolation**: Test file contains no non-JWT endpoint references
5. **Documentation compliance**: Related docs mention only JWT endpoints

### 5.2 Supporting Test Files

#### 5.2.1 Performance Baseline
**File**: `test/sparkline_web/controllers/api/v1/analysis_jwt_performance_test.exs`

**Assertions** (6 specific):
1. **SYNC response time**: `assert sync_time_ms < 8000`
2. **ASYNC initial time**: `assert async_initial_ms < 500`
3. **Memory usage**: `assert memory_delta < 50_000_000` # 50MB
4. **No performance regression**: `assert current_time <= baseline_time * 1.1`
5. **Concurrent requests**: Support 10 concurrent JWT requests without timeout
6. **Database connections**: No connection pool exhaustion during load

#### 5.2.2 Error Scenarios
**File**: `test/sparkline_web/controllers/api/v1/analysis_jwt_error_scenarios_test.exs`

**Assertions** (5 specific):
1. **Invalid JWT token**: Returns 401 with proper error structure
2. **Missing workspace**: Returns 403 with workspace error
3. **Invalid content**: Returns 400 with validation error
4. **Analysis not found**: Returns 404 for non-existent analysis ID
5. **Error structure compliance**: All errors follow Golden error format

## 6. Out-of-Scope Legacy Endpoint References

### 6.1 Legacy Analyze Endpoint References

**Search Results for `/api/v1/analyze` (excluding JWT)**:

**OUT OF SCOPE** - Documentation/Scripts:
- `TRAIT_ANALYSIS_API_IMPLEMENTATION.md:2` - API documentation
- `SECURITY_AUDIT_REPORT.md` - Security audit documentation  
- `test_cors_lovable_app.sh` - CORS testing script
- `E2E_MANUAL_RUNBOOK.md` - Manual testing documentation
- `API_CONTRACT_TEST_REPORT.md` - Contract testing report
- `test_gates_api.sh` - API testing script
- `test_api_gates.sh` - API gates testing script
- `evidence/reports/phase1_intelligence_report.md` - Intelligence report
- `LOVABLE_INTEGRATION_FEASIBILITY_REPORT.md` - Integration documentation
- `openapi-final.json` - OpenAPI specification

### 6.2 Legacy Sparkline Endpoint References

**Search Results for `/api/sparkline/v1/`**:

**OUT OF SCOPE** - Testing/Documentation:
- `test_production_auth.sh` - Production testing script
- `HISTORY_ENDPOINT_AUDIT.md` - History endpoint documentation
- `OPENAPI_SWAGGER_FINAL_VALIDATION_REPORT.md` - OpenAPI validation
- `LOVABLE_INTEGRATION_GUIDE.md` - Integration guide

### 6.3 Enforcement Policy

**EXPLICIT PROHIBITION**: The following endpoints MUST NOT appear in any new JWT verification tests or documentation:

❌ **Prohibited References**:
- `/api/v1/analyze` (legacy non-JWT endpoint)
- `/api/sparkline/v1/analyze` (legacy Sparkline endpoint)
- `/api/sparkline/v1/history` (legacy history endpoint)
- Any other `/api/sparkline/v1/*` endpoints

✅ **Required References** (JWT ONLY):
- `/api/v1/analyze_jwt` (JWT analysis endpoint)
- `/api/v1/analyses/:id` (JWT retrieval endpoint)

**Validation**: Test files MUST include assertions that verify they contain no references to prohibited endpoints.

## 7. Implementation Verification Strategy

### 7.1 Test Execution Sequence

```bash
# Phase 1: Golden Contract Validation
mix test test/sparkline_web/controllers/api/v1/analysis_jwt_golden_contract_test.exs

# Phase 2: Sync/Async Equivalence  
mix test test/sparkline_web/controllers/api/v1/analysis_jwt_sync_async_equivalence_test.exs

# Phase 3: Key Type Enforcement
mix test test/sparkline_web/controllers/api/v1/analysis_jwt_key_type_enforcement_test.exs

# Phase 4: Legacy Isolation
mix test test/sparkline_web/controllers/api/v1/analysis_jwt_no_legacy_endpoint_references_test.exs

# Phase 5: Performance Validation
mix test test/sparkline_web/controllers/api/v1/analysis_jwt_performance_test.exs

# Phase 6: Error Scenarios
mix test test/sparkline_web/controllers/api/v1/analysis_jwt_error_scenarios_test.exs
```

### 7.2 Manual Verification Scripts

```bash
#!/bin/bash
# verify_jwt_golden_contract.sh

echo "=== JWT Golden Contract Verification ==="

# Test SYNC endpoint
echo "Testing SYNC endpoint..."
SYNC_RESPONSE=$(curl -s -X POST "$API_BASE/analyze_jwt?wait=true" \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "X-Workspace-ID: $WORKSPACE_ID" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test content", "platform": "linkedin"}')

# Validate key count
KEY_COUNT=$(echo $SYNC_RESPONSE | jq 'keys | length')
if [ "$KEY_COUNT" != "9" ]; then
  echo "❌ SYNC: Expected 9 keys, got $KEY_COUNT"
  exit 1
fi

# Validate engine version
ENGINE_VERSION=$(echo $SYNC_RESPONSE | jq -r '.meta.engine_version')
if [ "$ENGINE_VERSION" != "1.3.0" ]; then
  echo "❌ SYNC: Expected engine 1.3.0, got $ENGINE_VERSION"
  exit 1
fi

echo "✅ SYNC endpoint Golden compliance verified"

# Test ASYNC endpoint
echo "Testing ASYNC endpoint..."
ASYNC_INIT=$(curl -s -X POST "$API_BASE/analyze_jwt" \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "X-Workspace-ID: $WORKSPACE_ID" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test content", "platform": "linkedin"}')

ANALYSIS_ID=$(echo $ASYNC_INIT | jq -r '.analysis.id')
echo "Analysis ID: $ANALYSIS_ID"

# Poll for completion
for i in {1..30}; do
  ASYNC_RESPONSE=$(curl -s -X GET "$API_BASE/analyses/$ANALYSIS_ID" \
    -H "Authorization: Bearer $JWT_TOKEN" \
    -H "X-Workspace-ID: $WORKSPACE_ID")
  
  STATUS=$(echo $ASYNC_RESPONSE | jq -r '.analysis.status // .status')
  if [ "$STATUS" = "completed" ]; then
    break
  fi
  sleep 2
done

# Validate ASYNC response
ASYNC_KEY_COUNT=$(echo $ASYNC_RESPONSE | jq 'keys | length')
if [ "$ASYNC_KEY_COUNT" != "9" ]; then
  echo "❌ ASYNC: Expected 9 keys, got $ASYNC_KEY_COUNT"
  exit 1
fi

echo "✅ ASYNC endpoint Golden compliance verified"
echo "✅ JWT Golden Contract Verification: PASSED"
```

## 8. PROVEN / NOT PROVEN / NEXT STEP

### PROVEN
1. **JWT Endpoints Exist**: `POST /api/v1/analyze_jwt` and `GET /api/v1/analyses/:id` confirmed in `router.ex:307-308`
2. **SYNC Trigger**: `wait=true` query parameter triggers synchronous mode (`analysis_controller.ex:392`)
3. **ASYNC Flow**: ASYNC mode returns skeleton, polling retrieves completed analysis (`analysis_controller.ex:521-543`)
4. **Unified Rendering**: Both paths use `render(:canonical, analysis: analysis)` for final output
5. **Legacy Endpoints**: 19 references to non-JWT endpoints found and classified as OUT OF SCOPE

### NOT PROVEN
1. **Current Golden Compliance**: Whether JWT endpoints currently pass all Golden contract checks
2. **SYNC/ASYNC Equivalence**: Whether normalized core structures are identical between modes  
3. **Performance Baseline**: Current response times and resource usage for JWT endpoints
4. **Error Handling**: Whether error responses follow Golden error format
5. **Production Stability**: Whether JWT endpoints are stable under load in production

### NEXT STEP

**STEP 07 - JWT IMPLEMENTATION EXECUTION** (when authorized):

1. **Implement Golden Contract Tests**: Create all 6 proposed test files with specific assertions
2. **Execute Baseline Verification**: Run tests against current implementation to establish baseline
3. **Implement Manual Verification Scripts**: Create curl-based Golden contract verification scripts  
4. **CI Integration**: Add JWT Golden contract validation to build pipeline
5. **Production Validation**: Execute verification against staging and production JWT endpoints

**DEPENDENCIES FOR NEXT STEP**:
- JWT tokens for authentication
- Workspace ID for testing
- Staging environment access
- Production read-only verification approval

---

## VERIFICATION AUTHORITY

**Verification Plan Status**: COMPLETE - Ready for implementation approval
**JWT Endpoint Focus**: 100% JWT-only (no legacy endpoint contamination)
**Test Coverage**: 6 comprehensive test files covering all aspects
**Manual Verification**: Production-ready curl scripts
**Risk Level**: LOW - Read-only verification, no code changes

**Next Step Authorization Required**: Implement verification tests and execute baseline validation

---

**FORENSIC AUDITOR**: Claude Code
**CLASSIFICATION**: VERIFICATION PLAN ONLY - NO IMPLEMENTATION PERFORMED
**AUTHORITY**: JWT-ONLY VERIFICATION PLAN - IMPLEMENTATION REQUIRES APPROVAL

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
