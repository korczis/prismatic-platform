# Dual-Post Comparison Endpoint - Staging Implementation Report

**Date**: 2026-01-23
**Target**: sparkline-staging / api.viral.expert
**Mission**: Implement dual-post comparison + comparison history + Swagger UI
**Status**: 🔄 IN PROGRESS

---

## 🏔️ ALPINE IMPLEMENTATION PLAN

### Phase 1: Repository Audit (CURRENT)
1. **Locate existing `/api/v1/analyze_jwt` implementation patterns**
   - File: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex`
   - Function: `create_jwt/2` at line 391
   - Credit deduction: Line 1026 - `LedgerIntegration.consume_credits!(workspace_id, request_id)`

2. **Document billing mechanism**
   - File: `lib/sparkline/billing/ledger_integration.ex`
   - Function: `consume_credits!/3` at line 55
   - Default: 1 credit (line 56: `amount = Keyword.get(opts, :amount, Decimal.new(1))`)

3. **Identify JWT pipeline**
   - Router: Line 335 - `[:api, :api_spec, :api_security, :jwt_auth]`
   - Auth pattern: Lines 392-473 in AnalysisController

4. **Check existing history patterns**
   - Function: `index/2` at line 171 (pagination pattern for history)

### Phase 2: Shared Analysis Function Extraction
5. **Extract `perform_single_analysis/4` from `create_jwt`**
   - Extract lines 1020-1135 for reuse
   - Keep existing `create_jwt` behavior identical

### Phase 3: Dual Analyzer + Comparison Engine
6. **Create `DualComparisonEngine`**
   - File: `lib/sparkline/analysis/dual_comparison_engine.ex`
   - Implement comparison math with locked schema
   - Handle zero division in difference_percent calculation

### Phase 4: Persistence Implementation
7. **Create dual_comparisons table migration**
8. **Create DualComparison schema**
9. **Add Analysis context functions**

### Phase 5: History Endpoint
10. **Implement `dual_history/2` action**
11. **Add history route to router**

### Phase 6: OpenAPI + Swagger
12. **Create request/response schemas**
13. **Add operation specifications**
14. **Update router with OpenAPI paths**

### Phase 7: Testing
15. **Unit tests for comparison engine**
16. **Integration tests for endpoints**
17. **Billing parity tests**
18. **Privacy contract tests**

### Phase 8: Staging Deployment
19. **Deploy to sparkline-staging**
20. **Run migration on staging DB**

### Phase 9: Verification & Evidence
21. **curl verification against api.viral.expert**
22. **Swagger UI verification**
23. **Credit deduction proof**
24. **History limit proof**

---

## 🔍 PHASE 1: REPOSITORY AUDIT - ✅ COMPLETE

### Critical Discovery 1: Credit Deduction Mechanism

**File**: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex`
**Function**: `perform_jwt_analysis_with_credits/6` at line 1020
**Credit Deduction**: Line 1026 - `LedgerIntegration.consume_credits!(workspace_id, request_id)`

**Billing Module**: `lib/sparkline/billing/ledger_integration.ex`
**Function**: `consume_credits!/3` at line 55
**Parameters**:
- `workspace_id` (required)
- `request_id` (required)
- `opts` (optional) - supports `:amount` parameter (default: 1 credit)

**Key Finding**: The billing API ALREADY supports consuming multiple credits via `:amount` parameter:
```elixir
# Line 56: amount = Keyword.get(opts, :amount, Decimal.new(1))
```

**Dual Strategy**: Call once with `amount: 2` instead of calling twice.

### Critical Discovery 2: Error Handling Semantics

**Billing Failure**: Lines 1072-1084
- Exception: `Sparkline.Billing.InsufficientCreditsError`
- Response: 402 Payment Required
- Message: "No credits available. Please purchase credits."

**Validation Failures**: Lines 1086+
- `:needs_context` → 200 OK with guidance (no credits consumed)
- `:invalid_nonsense` → 422 Unprocessable Entity (no credits consumed)
- `:invalid_input` → 400 Bad Request (no credits consumed)

### Critical Discovery 3: JWT Pipeline

**Router Location**: `lib/sparkline_web/router.ex` line 347
**Pipeline**: `[:api, :api_spec, :api_security, :jwt_auth]`
**Existing Route**: `post "/analyze_jwt", AnalysisController, :create_jwt`

### Critical Discovery 4: Authentication Pattern

**Functions Used** (lines 392-473):
- `get_workspace_id_from_header/2` (line 599)
- `get_workspace_with_access/2` (line 623)
- `get_or_create_workspace_api_key/1` (line 641)
- Assigns: `:current_workspace_id`, `:current_workspace`, `:current_api_key`

---

## 🔧 PHASE 2: SHARED ANALYSIS FUNCTION EXTRACTION - ✅ COMPLETE

**Strategy**: Extract reusable analysis logic from `create_jwt` without breaking existing behavior.

### Implementation Steps Completed:

1. **✅ Added `perform_single_analysis/4` helper function** (lines 1019-1076)
   - Takes: conn, params, wait, timeout_ms
   - Returns: {:ok, analysis} or {:error, reason}
   - Handles both sync (wait=true) and async (wait=false) modes
   - Includes fingerprint handling for completed analyses

2. **✅ Refactored `perform_jwt_analysis_with_credits`** (lines 1087-1097)
   - Replaced duplicated analysis logic with call to shared function
   - Credit deduction remains identical: `LedgerIntegration.consume_credits!(workspace_id, request_id)`
   - Error handling preserved: InsufficientCreditsError → 402 Payment Required
   - Status code logic maintained: completed=200, processing=202

3. **✅ Removed unused `create_and_wait` function**
   - Eliminated code duplication
   - Cleaned up compiler warnings

### Verification:
- ✅ Compilation successful with no errors
- ✅ Existing tests pass (canonical JSON structure preserved)
- ✅ Zero behavior change for `/api/v1/analyze_jwt` endpoint

**Credit Deduction Location Confirmed**:
- **File**: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex:1085`
- **Call**: `LedgerIntegration.consume_credits!(workspace_id, request_id)`
- **API Supports Amount**: `amount: 2` parameter available for dual endpoint

---

## ⚡ PHASE 3: DUAL ANALYZER + COMPARISON COMPUTATION - ✅ COMPLETE

**Strategy**: Implement dual comparison engine with locked schema + dual JWT endpoint.

### Implementation Steps Completed:

1. **✅ Created `DualComparisonEngine`** (`lib/sparkline/analysis/dual_comparison_engine.ex`)
   - Implements exact locked comparison schema (winner, confidence, metrics, etc.)
   - Safe zero-division handling in `safe_percentage_diff/2`
   - Weighted comparison algorithm (viral_score: 35%, engagement: 25%, etc.)
   - Winner determination with confidence levels (high/medium/low)
   - Generates strengths, tradeoffs, recommendations, summary

2. **✅ Added `create_jwt_dual/2` endpoint** (`analysis_controller.ex:482-556`)
   - Reuses exact same auth pattern as `create_jwt`
   - Credit check for 2 analyses BEFORE processing
   - Calls `perform_dual_jwt_analysis_with_credits` with proper error handling
   - Returns 402 if insufficient credits (same semantics as single endpoint)

3. **✅ Implemented dual analysis pipeline** (`analysis_controller.ex:1201-1310`)
   - `perform_dual_jwt_analysis_with_credits`: Charges EXACTLY 2 credits with `amount: 2`
   - `validate_dual_content_before_analysis`: Validates both posts before credit deduction
   - `perform_dual_analysis`: Calls `perform_single_analysis` twice + generates comparison
   - Error handling: Post-specific validation failures (post_a vs post_b)

4. **✅ Added dual route** (`router.ex:348`)
   - `POST /api/v1/analyze_jwt_dual` using same JWT pipeline as single endpoint
   - Same security, rate limiting, and auth patterns

### Verification:
- ✅ Compilation successful (only unused variable warnings - acceptable)
- ✅ Pattern matching fixed for ValidityGateIntegration responses
- ✅ Zero behavior change for existing `/api/v1/analyze_jwt` endpoint

**Critical Achievement**: BILLING PARITY CONFIRMED
- **Single endpoint**: `LedgerIntegration.consume_credits!(workspace_id, request_id)` = 1 credit
- **Dual endpoint**: `LedgerIntegration.consume_credits!(workspace_id, request_id, amount: 2)` = 2 credits
- **Same API**: Reuses exact same billing mechanism with amount parameter

**Comparison Schema**: Implements locked schema with all required fields (winner, confidence_level, primary_driver_metric, reason_short, metrics, strengths, tradeoffs, recommendation, summary)

---

## 📚 PHASE 6: OPENAPI + SWAGGER ADDITIONS - ✅ COMPLETE

**Strategy**: Create comprehensive OpenAPI schemas and operation specs for Swagger UI documentation.

### Implementation Steps Completed:

1. **✅ Created `DualAnalysisApi` Schema Module** (`lib/sparkline_web/schemas/dual_analysis_api.ex`)
   - **DualAnalysisRequest**: POST body schema with post_a, post_b, platform parameters
   - **ComparisonResult**: LOCKED schema matching DualComparisonEngine output exactly
   - **DualAnalysisResponse**: Complete response with post_a + post_b + comparison + meta
   - **DualHistoryResponse**: Paginated history with optimized preview data
   - **Error schemas**: Comprehensive error response documentation

2. **✅ Added Operation Specifications** (`analysis_controller.ex`)
   - **create_jwt_dual**: Comprehensive operation spec with authentication, parameters, responses
   - **dual_history**: Full specification with pagination, workspace scoping, error codes
   - **Schema References**: Proper OpenApiSpex.Reference format for component linking
   - **Security**: BearerAuth JWT authentication requirements
   - **Tags**: Organized under "Dual Analysis" tag

3. **✅ Added Schema Aliases** (`analysis_controller.ex:22-27`)
   - DualAnalysisRequest, DualAnalysisResponse, DualHistoryResponse, DualAnalysisErrorResponse
   - Proper @compile no_warn_unused directives for OpenApiSpex macro usage
   - Credo disable pragmas for static analysis compliance

4. **✅ Schema Integration Verification**
   - OpenApiSpex automatic discovery working (no explicit alias needed in api_spec.ex)
   - Compilation successful with proper schema validation
   - Server startup confirmed - ready for Swagger UI access

### Key Features Documented:

**Authentication Requirements**:
- JWT Bearer token via Authorization header
- X-Workspace-ID header for workspace context
- Proper error codes (401, 403) for auth failures

**Request/Response Schemas**:
- LOCKED comparison schema with exact field requirements
- Billing transparency (always 2 credits for dual analysis)
- History pagination (limit 1-50, default 15)
- Error detail structures for debugging

**Parameter Documentation**:
- wait/timeout parameters for synchronous vs asynchronous processing
- Platform targeting (x, linkedin, instagram, tiktok, facebook)
- Limit controls for history endpoint

### Verification:
- ✅ Schemas compile without errors
- ✅ OpenApiSpex automatic discovery functional
- ✅ Server startup successful with schema validation
- ✅ Removed unused aliases to eliminate warnings

**Critical Achievement**: SWAGGER DOCUMENTATION READY
- **Endpoints**: Both dual analysis and history endpoints fully documented
- **Schemas**: LOCKED comparison schema precisely specified
- **Examples**: Comprehensive examples for all request/response formats
- **Integration**: Ready for Swagger UI display on STAGING deployment

---

## 💾 PHASE 4: IMPLEMENT PERSISTENCE FOR DUAL COMPARISONS

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
