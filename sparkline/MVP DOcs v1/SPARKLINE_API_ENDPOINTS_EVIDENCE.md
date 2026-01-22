# Sparkline API Endpoints - Comprehensive Evidence

Generated: 2026-01-21

## Executive Summary

Sparkline's API architecture consists of multiple analyze endpoints with distinct authentication mechanisms:

1. **Primary Analyze Endpoints**: 3 main endpoints (sync, async API key, JWT-based)
2. **Authentication**: API key (Bearer/ApiKey), JWT (Bearer), Basic Auth (admin)
3. **Response Formats**: Canonical JSON structure across all endpoints
4. **API Versioning**: v1 frozen, OpenAPI-documented
5. **Special Features**: Vision analysis, counterfactuals, platform intelligence

## 1. Main Analyze Endpoints

### 1.1 Synchronous CORE Analysis (API Key)
- **Path**: `/api/sparkline/v1/analyze`
- **Method**: POST
- **Auth**: API Key (`Authorization: Bearer sk_*` or `ApiKey sk_*` or `X-API-Key: sk_*`)
- **File**: `lib/sparkline_web/controllers/sparkline_analyze_controller.ex`
- **Router Lines**: 283-285
- **Key Features**:
  - Always uses CORE engine (no mode switching)
  - ~8 second processing (Monte Carlo simulation)
  - Optional LLM interpretation (`?interpret=true`)
  - Synchronous response with full analysis

### 1.2 Asynchronous Analysis (API Key)
- **Path**: `/api/v1/analyze`
- **Method**: POST
- **Auth**: API Key
- **File**: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex:56-86`
- **Router Lines**: 391
- **Key Features**:
  - Returns 202 Accepted with analysis ID
  - Async processing with polling via GET
  - Vision support (`image_url`, `caption`)
  - Workspace-scoped

### 1.3 JWT Analysis (Frontend-Friendly)
- **Path**: `/api/v1/analyze_jwt`
- **Method**: POST
- **Auth**: JWT Bearer token
- **File**: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex:389-538`
- **Router Lines**: 330-331
- **Query Parameters**:
  - `wait=true|false` (sync vs async mode)
  - `timeout_ms=5000` (max 30000ms)
- **Headers**:
  - `Authorization: Bearer <JWT>`
  - `X-Workspace-ID: <uuid>` (optional, uses default if omitted)
- **Key Features**:
  - Frontend-friendly (no API key management)
  - Sync/async modes via query param
  - Returns canonical JSON

## 2. Analysis Management Endpoints

### 2.1 Get Analysis Result (API Key)
- **Path**: `/api/v1/analyses/:id`
- **Method**: GET
- **Auth**: API Key
- **File**: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex:118-135`
- **Router Lines**: 394

### 2.2 Get Analysis Result (JWT)
- **Path**: `/api/v1/analyses/:id`
- **Method**: GET
- **Auth**: JWT Bearer
- **File**: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex:600+`
- **Router Lines**: 331
- **Query Parameters**: `format=canonical|wrapper`

### 2.3 List Analyses
- **Path**: `/api/v1/analyses`
- **Method**: GET
- **Auth**: API Key
- **File**: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex:170-187`
- **Router Lines**: 394

### 2.4 Delete Analysis
- **Path**: `/api/v1/analyses/:id`
- **Method**: DELETE
- **Auth**: API Key
- **File**: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex:217-229`

### 2.5 Retry Failed Analysis
- **Path**: `/api/v1/analyses/:id/retry`
- **Method**: POST
- **Auth**: API Key
- **File**: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex:267-290`

### 2.6 Analysis Statistics
- **Path**: `/api/v1/analyses/stats`
- **Method**: GET
- **Auth**: API Key
- **File**: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex:311-324`

## 3. Authentication Mechanisms

### 3.1 API Key Authentication
- **Plug**: `SparklineWeb.Plugs.ApiAuth`
- **File**: `lib/sparkline_web/plugs/api_auth.ex`
- **Accepted Headers**:
  - `Authorization: Bearer sk_*`
  - `Authorization: ApiKey sk_*`
  - `X-API-Key: sk_*`
- **Workspace Loading**: Automatic from API key
- **Rate Limiting**: Per-key limits enforced

### 3.2 JWT Authentication
- **Plug**: `SparklineWeb.Plugs.JwtAuthWithCORS`
- **File**: `lib/sparkline_web/plugs/jwt_auth_with_cors.ex`
- **Guardian Integration**: `Sparkline.Auth.Guardian`
- **CORS Support**: Handles preflight OPTIONS
- **Workspace Resolution**:
  - Via `X-Workspace-ID` header
  - Falls back to user's default workspace
  - Creates API key internally for tracking

### 3.3 Basic Auth (Admin/Swagger)
- **Plug**: `SparklineWeb.Plugs.SwaggerBasicAuth`
- **File**: `lib/sparkline_web/plugs/swagger_basic_auth.ex`
- **Used For**: Swagger UI, Admin Dashboard
- **Router Lines**: 70, 271

### 3.4 Staging Test Auth
- **Plug**: `SparklineWeb.Plugs.StagingTestAuth`
- **File**: `lib/sparkline_web/plugs/staging_test_auth.ex`
- **Purpose**: Test authentication in staging

## 4. API Pipeline Organization

### 4.1 Router Pipelines (router.ex)

```elixir
# Line 112-114: Basic API pipeline
pipeline :api do
  plug :accepts, ["json"]
end

# Line 116-120: API key authentication
pipeline :api_auth do
  plug SparklineWeb.Plugs.StagingTestAuth
  plug SparklineWeb.Plugs.ApiAuth
end

# Line 127-129: JWT authentication
pipeline :jwt_auth do
  plug SparklineWeb.Plugs.JwtAuthWithCORS
end

# Line 132-135: JWT with workspace
pipeline :jwt_auth_with_workspace do
  plug SparklineWeb.Plugs.JwtAuthWithCORS
  plug SparklineWeb.Plugs.LoadWorkspaceWithCORS
end

# Line 137-141: Security pipeline
pipeline :security do
  plug SparklineWeb.Plugs.RateLimiterPlug
  plug SparklineWeb.Plugs.RequestValidator
  plug SparklineWeb.Plugs.AuditLogger
end

# Line 145-148: API security (no body consumption)
pipeline :api_security do
  plug SparklineWeb.Plugs.RateLimiterPlug
  plug SparklineWeb.Plugs.AuditLogger
end
```

## 5. Deprecated/Legacy Endpoints

### 5.1 Legacy Browser Route
- **Path**: `/legacy`
- **Method**: GET
- **File**: router.ex:242
- **Status**: Kept for compatibility

### 5.2 Test Console (DEV ONLY)
- **Path**: `/test`, `/test/analyze`
- **Method**: GET/POST
- **File**: router.ex:203-207
- **Note**: "TODO: Remove these routes before deploying to production"

### 5.3 Temporary Webhook Test
- **Path**: `/webhooks/test-dodo-config`
- **Method**: GET
- **File**: router.ex:178-179
- **Note**: "TEMPORARY: Test endpoint to verify Dodo configuration (REMOVE AFTER TESTING)"

## 6. Request/Response Schemas

### 6.1 Request Schema (AnalysisCreateRequest)
**File**: `lib/sparkline_web/schemas/analysis_api.ex:30-99`

```elixir
{
  "content": "string (1-10000 chars)",
  "image_url": "https://...",
  "platform": "x|linkedin|instagram|tiktok|facebook",
  "caption": "string (max 1000)",
  "metadata": {},
  "title": "string (max 200)",
  "external_id": "string (max 100)"
}
```

### 6.2 Canonical Response Structure
**File**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex`

Core fields present in ALL responses:
- `analysis_id`: UUID
- `status`: pending|processing|completed|failed
- `created_at`: ISO 8601
- `message`: string
- `viral_score`: 0-100 (null if pending)
- `confidence`: float
- `engagement_prediction`: object
- `interpretation`: string
- `platform_intelligence`: object with decision gates
- `counterfactuals`: array

## 7. Internal API Calls

### 7.1 Core Analysis Chain
```elixir
# Main entry points
Analysis.create_analysis/1 -> async processing
Analyzer.analyze_core/1 -> CORE engine (~8s)
InterpretationLayer.process/2 -> LLM interpretation

# Vision support
VisionAnalyzer.analyze/1 -> image analysis
CloudinaryGateway.upload/1 -> image hosting

# Platform Intelligence
PlatformIntelligenceBuilder.build/2
CounterfactualEngine.generate/2

# Credit/Billing
LedgerIntegration.check_quota/3
LedgerIntegration.charge_credits/4
```

### 7.2 Validity Gate Integration
**File**: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex:421`
- Pre-analysis content validation
- Prevents credit consumption for invalid input
- Returns needs_clarification or invalid_input

## 8. Health & Monitoring Endpoints

### 8.1 Health Check Suite
- `/health` - Basic health (router.ex:154)
- `/health/ready` - Readiness probe (router.ex:155)
- `/health/live` - Liveness probe (router.ex:156)
- `/health/metrics` - Metrics endpoint (router.ex:157)
- `/health/version` - Version info (router.ex:158)

### 8.2 Version Discovery
- `/api/sparkline/versions` - List versions (router.ex:165)
- `/api/sparkline/versions/:version` - Version details (router.ex:166)
- `/api/sparkline/versions/:from/migrate/:to` - Migration guide (router.ex:167)

## 9. OpenAPI/Swagger Integration

### 9.1 Documentation Endpoints
- `/api/openapi` - OpenAPI spec JSON (router.ex:252)
- `/api/swaggerui` - Swagger UI (router.ex:259-266)

### 9.2 Contract Enforcement
- **Requirement**: ALL API controllers MUST use OpenApiSpex
- **File**: router.ex:7-54 (documentation block)
- **Pre-commit Hook**: `.githooks/pre-commit-api-contract`
- **Validation**: `mix sparkline.openapi.generate`

## 10. Special Purpose Endpoints

### 10.1 Webhook Endpoints
- `/webhooks/dodo` - Dodo webhooks (router.ex:174)
- `/webhooks/aiad` - AIAD webhooks (router.ex:175)
- `/api/v1/billing/webhooks/dodo` - Billing webhooks (router.ex:186)
- `/api/v1/credits/webhooks/credits` - Credit webhooks (router.ex:192)

### 10.2 Development Endpoints (DEV ONLY)
- `/dev/sparkline_console/*` - Development console (router.ex:423-429)
- `/dev/ui/*` - UI playground (router.ex:434-439)
- `/api/v1/dev/*` - Dev API tools (router.ex:444-451)
- `/api/v1/dev/billing/*` - Billing sandbox (router.ex:455-463)
- `/api/v1/dev/credits/grant` - Credit granting (router.ex:469-473)

### 10.3 Staging Endpoints
- `/api/v1/staging/mint_token` - Token minting (router.ex:313)

## 11. Authentication Flow Evidence

### JWT Authentication Flow
1. User logs in via `/api/v1/auth/login`
2. Receives JWT token
3. Includes `Authorization: Bearer <JWT>` in requests
4. Optionally includes `X-Workspace-ID` header
5. System resolves workspace membership
6. Creates internal API key for tracking

### API Key Authentication Flow
1. Workspace admin creates API key
2. Client includes key in headers
3. System validates key and loads workspace
4. Tracks usage per key
5. Enforces rate limits

## 12. Test Coverage Evidence

### Test Files for Analyze Endpoints
- `test/sparkline_web/controllers/api/v1/analysis_controller_test.exs`
- `test/sparkline_web/controllers/api/v1/jwt_analysis_test.exs`
- `test/sparkline_web/controllers/api/v1/analyze_jwt_golden_contract_*_test.exs`
- `test/sparkline_web/controllers/sparkline_analyze_controller_test.exs`
- `test/sparkline_web/controllers/api/v1/canonical_*_test.exs`
- 35+ test files with analyze-related tests

## Conclusion

This evidence demonstrates Sparkline's comprehensive API architecture with:
- **3 primary analyze endpoints** with different auth mechanisms
- **Canonical JSON response** structure across all endpoints
- **Dual authentication** supporting both API keys and JWT
- **Vision analysis** support throughout
- **OpenAPI documentation** and contract enforcement
- **Clear deprecation** markers for legacy endpoints
- **Comprehensive test coverage** ensuring reliability

All evidence includes specific file paths and line numbers for verification.