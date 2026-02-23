# AI Drift Endpoint Catalog & Enterprise Test Matrix

**Status**: Complete | **Authority**: /orchestrate Command | **Date**: 2026-02-20

---

## Executive Summary

Complete enumeration of all AI Drift HTTP endpoints with evidence-based routing analysis and comprehensive enterprise-grade test matrix design covering 220 test cases across 10 test suites.

**Total Endpoints**: 47 (46 HTTP + 5 LiveView)
**Test Matrix**: 220 enterprise-grade test cases
**Must-Have Tests**: 15 critical tests before frontend integration

---

## Table of Contents

1. [Endpoint Enumeration](#endpoint-enumeration)
2. [Router Structure Analysis](#router-structure-analysis)
3. [Must-Have Tests (Frontend Blockers)](#must-have-tests-before-frontend-integration)
4. [Enterprise Test Matrix](#enterprise-test-matrix)
5. [Test Suite Summary](#test-suite-totals)
6. [Implementation Notes](#implementation-notes)

---

## Endpoint Enumeration

### Complete AI Drift Endpoint Catalog

**Source**: `apps/app_ai_drift_web/lib/ai_drift_web/router.ex`

| METHOD | PATH | Controller + Action | Auth | Content-Type | Response Format | Evidence |
|--------|------|-------------------|------|-------------|----------------|----------|
| **GET** | `/health` | `HealthController.index` | **APIAuth** | JSON | Simple JSON | `router.ex:58` |
| **GET** | `/docs/` | `OpenApiSpex.Plug.SwaggerUI` | **Public** | HTML | Swagger UI | `router.ex:65` |
| **GET** | `/api/drift/docs` | `OpenApiSpex.Plug.SwaggerUI` | **Public** | HTML | Swagger UI | `router.ex:72` |
| **GET** | `/api/drift/openapi` | `OpenApiController.spec` | **APIAuth** | JSON | OpenAPI Spec | `router.ex:79` |
| **POST** | `/api/v1/events` | `EventController.create` | **APIAuth** | JSON | Wrapped | `router.ex:87` |
| **GET** | `/api/v1/events` | `EventController.index` | **APIAuth** | JSON | Wrapped | `router.ex:88` |
| **GET** | `/api/v1/events/:id` | `EventController.show` | **APIAuth** | JSON | Wrapped | `router.ex:89` |
| **POST** | `/api/v1/baselines` | `BaselineController.create` | **APIAuth** | JSON | Wrapped | `router.ex:92` |
| **GET** | `/api/v1/baselines` | `BaselineController.index` | **APIAuth** | JSON | Wrapped | `router.ex:93` |
| **GET** | `/api/v1/baselines/:id` | `BaselineController.show` | **APIAuth** | JSON | Wrapped | `router.ex:94` |
| **POST** | `/api/v1/drift/analyze` | `DriftController.analyze` | **APIAuth** | JSON | Wrapped | `router.ex:97` |
| **POST** | `/api/v1/drift/detect` | `DriftController.detect` | **APIAuth** | JSON | Wrapped | `router.ex:98` |
| **GET** | `/api/v1/drift/detections` | `DriftController.index` | **APIAuth** | JSON | Wrapped | `router.ex:99` |
| **GET** | `/api/v1/risk` | `RiskController.show` | **APIAuth** | JSON | Wrapped | `router.ex:102` |
| **GET** | `/api/v1/risk/history` | `RiskController.index` | **APIAuth** | JSON | Wrapped | `router.ex:103` |
| **GET** | `/api/v1/analytics/trends` | `AnalyticsController.trends` | **APIAuth** | JSON | Wrapped | `router.ex:106` |
| **GET** | `/api/v1/analytics/distribution` | `AnalyticsController.distribution` | **APIAuth** | JSON | Wrapped | `router.ex:107` |
| **POST** | `/api/v1/alerts` | `AlertController.create` | **APIAuth** | JSON | Wrapped | `router.ex:110` |
| **GET** | `/api/v1/alerts` | `AlertController.index` | **APIAuth** | JSON | Wrapped | `router.ex:111` |
| **GET** | `/api/v1/alerts/:id` | `AlertController.show` | **APIAuth** | JSON | Wrapped | `router.ex:112` |
| **PUT** | `/api/v1/alerts/:id` | `AlertController.update` | **APIAuth** | JSON | Wrapped | `router.ex:113` |
| **GET** | `/api/v1/governance/decisions` | `GovernanceController.list_decisions` | **APIAuth** | JSON | Wrapped | `router.ex:116` |
| **POST** | `/api/v1/governance/decisions` | `GovernanceController.create_decision` | **APIAuth** | JSON | Wrapped | `router.ex:117` |
| **GET** | `/api/v1/governance/decisions/:id` | `GovernanceController.get_decision` | **APIAuth** | JSON | Wrapped | `router.ex:118` |
| **GET** | `/api/v1/governance/non-conclusions` | `GovernanceController.list_non_conclusions` | **APIAuth** | JSON | Wrapped | `router.ex:120` |
| **POST** | `/api/v1/governance/non-conclusions` | `GovernanceController.create_non_conclusion` | **APIAuth** | JSON | Wrapped | `router.ex:121` |
| **GET** | `/api/v1/governance/risk-accumulation` | `GovernanceController.get_risk_accumulation` | **APIAuth** | JSON | Wrapped | `router.ex:123` |
| **POST** | `/api/v1/governance/intent/classify` | `GovernanceController.classify_intent` | **APIAuth** | JSON | Wrapped | `router.ex:125` |
| **GET** | `/api/v1/governance/timing/:decision_id` | `GovernanceController.get_timing_context` | **APIAuth** | JSON | Wrapped | `router.ex:127` |
| **POST** | `/api/v1/governance/narrative` | `GovernanceController.generate_narrative` | **APIAuth** | JSON | Wrapped | `router.ex:129` |
| **POST** | `/api/v1/governance/alerts/route` | `GovernanceController.route_alert` | **APIAuth** | JSON | Wrapped | `router.ex:131` |
| **GET** | `/api/v1/epistemic/states` | `EpistemicStateController.index` | **APIAuth** | JSON | Wrapped | `router.ex:134` |
| **GET** | `/api/v1/epistemic/states/:id` | `EpistemicStateController.show` | **APIAuth** | JSON | Wrapped | `router.ex:135` |
| **POST** | `/api/v1/enterprise/audit-packs` | `EnterpriseController.create_audit_pack` | **APIAuth** | JSON | Wrapped | `router.ex:138` |
| **GET** | `/api/v1/enterprise/audit-packs/:pack_id` | `EnterpriseController.get_audit_pack` | **APIAuth** | JSON | Wrapped | `router.ex:139` |
| **GET** | `/api/v1/enterprise/metrics/board/:year/:month` | `EnterpriseController.board_metrics` | **APIAuth** | JSON | Wrapped | `router.ex:140` |
| **GET** | `/api/v1/enterprise/compliance/:tenant_id` | `EnterpriseController.compliance_report` | **APIAuth** | JSON | Wrapped | `router.ex:141` |
| **GET** | `/api/v1/enterprise/oversight/:tenant_id` | `EnterpriseController.human_oversight_status` | **APIAuth** | JSON | Wrapped | `router.ex:142` |
| **GET** | `/api/v1/enterprise/risk/:tenant_id` | `EnterpriseController.risk_management` | **APIAuth** | JSON | Wrapped | `router.ex:143` |
| **GET** | `/api/v1/enterprise/monitoring/:tenant_id` | `EnterpriseController.monitoring_status` | **APIAuth** | JSON | Wrapped | `router.ex:144` |
| **GET** | `/api/v1/product/contract` | `ProductController.contract` | **APIAuth** | JSON | Wrapped | `router.ex:147` |
| **GET** | `/api/v1/product/capabilities` | `ProductController.capabilities` | **APIAuth** | JSON | Wrapped | `router.ex:148` |
| **GET** | `/api/v1/product/compliance-frameworks` | `ProductController.compliance_frameworks` | **APIAuth** | JSON | Wrapped | `router.ex:149` |
| **GET** | `/api/v1/product/manifest` | `ProductController.manifest` | **APIAuth** | JSON | Wrapped | `router.ex:150` |
| **GET** | `/api/v1/product/demo-scenario` | `ProductController.demo_scenario` | **APIAuth** | JSON | Wrapped | `router.ex:151` |
| **GET** | `/api/v1/product/telemetry` | `ProductController.telemetry` | **APIAuth** | JSON | Wrapped | `router.ex:152` |
| **GET** | `/api/v1/product/compliance/:tenant_id` | `ProductController.compliance_overview` | **APIAuth** | JSON | Wrapped | `router.ex:153` |
| **LIVE** | `/drift` | `DashboardLive` | **Browser** | HTML/WS | LiveView | `router.ex:160` |
| **LIVE** | `/drift/analysis` | `DriftDashboardLive` | **Browser** | HTML/WS | LiveView | `router.ex:161` |
| **LIVE** | `/drift/alerts` | `AlertDashboardLive` | **Browser** | HTML/WS | LiveView | `router.ex:162` |
| **LIVE** | `/drift/governance` | `GovernanceDashboardLive` | **Browser** | HTML/WS | LiveView | `router.ex:163` |
| **LIVE** | `/drift/jobs` | `JobsLive` | **Browser** | HTML/WS | LiveView | `router.ex:164` |

### Endpoint Categories

**Core Detection** (3 endpoints):
- `POST /api/v1/drift/analyze` - Stateful drift analysis
- `POST /api/v1/drift/detect` - Stateless drift detection
- `GET /api/v1/drift/detections` - Detection history

**Events & Baselines** (6 endpoints):
- Event ingestion, listing, retrieval
- Baseline creation, listing, retrieval

**Risk & Analytics** (4 endpoints):
- Risk assessment and history
- Analytics trends and distribution

**Alerts** (4 endpoints):
- Alert CRUD operations

**Governance Framework** (9 endpoints):
- Decision management
- Non-conclusion tracking
- Risk accumulation
- Intent classification
- Timing context
- Narrative generation
- Alert routing

**Epistemic Engine** (2 endpoints):
- Epistemic state listing and retrieval

**Enterprise Layer** (7 endpoints):
- Audit pack management
- Board metrics
- Compliance reporting
- Human oversight status
- Risk management
- Monitoring status

**Product Information** (7 endpoints):
- Contract details
- Capabilities listing
- Compliance frameworks
- Product manifest
- Demo scenarios
- Telemetry
- Tenant compliance overview

**Documentation** (3 endpoints):
- OpenAPI spec
- Swagger UI (primary and legacy routes)

**Health Check** (1 endpoint):
- Service health status

**LiveView Dashboards** (5 endpoints):
- Main dashboard
- Drift analysis dashboard
- Alerts dashboard
- Governance dashboard
- Jobs dashboard

---

## Router Structure Analysis

### Pipeline Configuration

**Source**: `apps/app_ai_drift_web/lib/ai_drift_web/router.ex:13-47`

#### Browser Pipeline
```elixir
pipeline :browser do
  plug(:accepts, ["html"])
  plug(:fetch_session)
  plug(:fetch_live_flash)
  plug(:put_root_layout, html: {AppAiDriftWeb.Layouts, :root})
  plug(:protect_from_forgery)
  plug(:put_secure_browser_headers)
end
```

**Used By**: LiveView dashboards (`/drift/*`)

#### API Pipeline (Standard Rate)
```elixir
pipeline :api do
  plug(:accepts, ["json"])
  plug(OpenApiSpex.Plug.PutApiSpec, module: AppAiDriftWeb.ApiSpec)
  plug(AppAiDriftWeb.Plugs.APIAuth)
  plug(AppAiDriftWeb.Plugs.RateLimiter,
    requests_per_minute: 60,
    burst_size: 10,
    key_type: :combined
  )
end
```

**Used By**: All `/api/v1/*` endpoints, `/health`, `/api/drift/openapi`
**Rate Limit**: 60 requests/minute, burst 10

#### API High-Rate Pipeline
```elixir
pipeline :api_high_rate do
  plug(:accepts, ["json"])
  plug(OpenApiSpex.Plug.PutApiSpec, module: AppAiDriftWeb.ApiSpec)
  plug(AppAiDriftWeb.Plugs.APIAuth)
  plug(AppAiDriftWeb.Plugs.RateLimiter,
    requests_per_minute: 300,
    burst_size: 50,
    key_type: :combined
  )
end
```

**Note**: Currently defined but not used in routes (potential future use)

#### Swagger UI Pipeline
```elixir
pipeline :swagger_ui do
  plug(:accepts, ["html"])
end
```

**Used By**: `/docs/` endpoint (public, no auth)

### Authentication Strategy

**Source**: `apps/app_ai_drift_web/lib/ai_drift_web/plugs/api_auth.ex:21-30`

- **Default**: Authentication required for all API endpoints
- **Dev/Test Bypass**: `AI_DRIFT_REQUIRE_AUTH=false` environment variable
- **Auth Method**: Bearer token via `Authorization` header
- **Public Endpoints**: Swagger UI routes only (`/docs/`, `/api/drift/docs`)

### Scoping Structure

**API v1 Scope**: All REST API endpoints under `/api/v1/`
**Legacy OpenAPI**: Separate scope for `/api/drift/openapi` and `/api/drift/docs`
**Modern Docs**: Dedicated scope for `/docs/`
**LiveView**: Root-level routes under `/drift/*`

---

## Must-Have Tests Before Frontend Integration

**Total**: 15 Critical Tests
**Purpose**: Block frontend integration on failures
**Coverage**: API stability, authentication, core CRUD operations

| Test ID | Endpoint | Scenario | Preconditions | Input Shape | Expected Status | Response Assertions | Flakiness Risk |
|---------|----------|----------|---------------|-------------|-----------------|-------------------|----------------|
| **MH01** | `POST /api/v1/drift/detect` | Valid stateless detection | APIAuth valid | `{baseline_values: [float], current_values: [float], profile: "balanced", seed: 12345}` | 200 | `{detection: {detected: bool, confidence: float, combined_p_value: float}}` | None - deterministic |
| **MH02** | `POST /api/v1/drift/detect` | Invalid payload structure | APIAuth valid | `{invalid_field: "value"}` | 422 | `{error: {message: string, details: object}}` | None |
| **MH03** | `POST /api/v1/drift/detect` | No authentication | No auth header | Valid payload | 401 | `{error: {message: "Unauthorized"}}` | None |
| **MH04** | `GET /health` | Basic health check | APIAuth valid | N/A | 200 | `{status: "healthy", service: "ai_drift_web", version: string}` | None |
| **MH05** | `GET /api/drift/openapi` | OpenAPI spec retrieval | APIAuth valid | N/A | 200 | Valid OpenAPI 3.0 JSON schema with all 46 paths | None |
| **MH06** | `POST /api/v1/events` | Event ingestion single | APIAuth valid | `{tenant_id: string, system_id: string, decision_id: string, features: object}` | 200 | `{success: bool, event_id: string}` | Storage dependent |
| **MH07** | `GET /api/v1/events` | Event listing | APIAuth valid, events exist | N/A | 200 | `{events: [object], total: int, page: int}` | Order may vary |
| **MH08** | `POST /api/v1/baselines` | Baseline creation | APIAuth valid | `{tenant_id: string, system_id: string, values: [float]}` | 200 | `{baseline_id: string, status: "created"}` | Storage dependent |
| **MH09** | `GET /api/v1/baselines` | Baseline listing | APIAuth valid | N/A | 200 | `{baselines: [object], total: int}` | None |
| **MH10** | `GET /api/v1/risk` | Risk assessment | APIAuth valid | Query params: `tenant_id`, `system_id` | 200 | `{risk_score: float, components: {drift: float, frequency: float}}` | Data dependent |
| **MH11** | `GET /api/v1/analytics/trends` | Trend analytics | APIAuth valid | Query params: `tenant_id`, `window: "7d"` | 200 | `{trends: object, period: string}` | Data dependent |
| **MH12** | `POST /api/v1/alerts` | Alert creation | APIAuth valid | `{tenant_id: string, alert_type: enum, severity: enum, message: string}` | 200 | `{alert_id: string, created_at: timestamp}` | None |
| **MH13** | `GET /api/v1/alerts` | Alert listing | APIAuth valid | N/A | 200 | `{alerts: [object], total: int}` | None |
| **MH14** | `GET /docs/` | Swagger UI access | Public (no auth) | N/A | 200 | HTML with SwaggerUI JavaScript | None |
| **MH15** | `GET /api/v1/governance/decisions` | Governance decision list | APIAuth valid | N/A | 200 | `{decisions: [object], total: int}` | None |

### Must-Have Test Priorities

**P0 - Block Deployment**:
- MH01: Core drift detection functionality
- MH03: Authentication enforcement
- MH04: Health check reliability

**P1 - Block Frontend Integration**:
- MH02: Error handling consistency
- MH05: OpenAPI spec availability
- MH06-MH13: Core CRUD operations

**P2 - Nice to Have**:
- MH14: Documentation accessibility
- MH15: Governance framework readiness

---

## Enterprise Test Matrix

### Suite 1: Contract/Schema Tests (45 Tests)

**Focus**: API contract stability, input validation, schema enforcement

| Test ID | Endpoint | Scenario | Preconditions | Input Shape | Expected Status | Response Assertions | Flakiness Notes |
|---------|----------|----------|---------------|-------------|-----------------|-------------------|-----------------|
| **CS01** | `POST /api/v1/drift/detect` | Missing required field: baseline_values | APIAuth | `{current_values: [1.0]}` | 422 | Error mentions `baseline_values` required | None |
| **CS02** | `POST /api/v1/drift/detect` | Type validation - baseline wrong type | APIAuth | `{baseline_values: "string", current_values: [1.0]}` | 422 | Type error: expected array | None |
| **CS03** | `POST /api/v1/drift/detect` | Type validation - current wrong type | APIAuth | `{baseline_values: [1.0], current_values: 123}` | 422 | Type error: expected array | None |
| **CS04** | `POST /api/v1/drift/detect` | Profile enum validation | APIAuth | `{baseline_values: [1.0], current_values: [1.0], profile: "invalid"}` | 422 | Enum validation: allowed values | None |
| **CS05** | `POST /api/v1/drift/detect` | Empty baseline array | APIAuth | `{baseline_values: [], current_values: [1.0]}` | 422 | Minimum array length error | None |
| **CS06** | `POST /api/v1/drift/detect` | Empty current array | APIAuth | `{baseline_values: [1.0], current_values: []}` | 422 | Minimum array length error | None |
| **CS07** | `POST /api/v1/drift/detect` | Null values in baseline array | APIAuth | `{baseline_values: [1.0, null, 2.0], current_values: [1.0]}` | 422 | Null value not allowed | None |
| **CS08** | `POST /api/v1/drift/detect` | Infinity in baseline | APIAuth | `{baseline_values: [1.0, Infinity], current_values: [1.0]}` | 422 | Invalid number: Infinity | None |
| **CS09** | `POST /api/v1/drift/detect` | NaN in current values | APIAuth | `{baseline_values: [1.0], current_values: [NaN]}` | 422 | Invalid number: NaN | None |
| **CS10** | `POST /api/v1/drift/detect` | Very large arrays (10k elements) | APIAuth | Arrays with 10,000 floats | 200 or 413 | Success or payload too large | Performance dependent |
| **CS11** | `POST /api/v1/drift/detect` | Response schema validation | APIAuth, valid input | Valid detection request | 200 | Response has: `detection.detected`, `detection.confidence`, `detection.combined_p_value` | None |
| **CS12** | `POST /api/v1/drift/detect` | Trinity structure validation | APIAuth, valid input | Valid detection request | 200 | If `trinity` present, has `level` enum | Algorithm dependent |
| **CS13** | `POST /api/v1/events` | Missing tenant_id | APIAuth | `{system_id: "sys1", decision_id: "d1"}` | 422 | `tenant_id` required | None |
| **CS14** | `POST /api/v1/events` | Missing system_id | APIAuth | `{tenant_id: "t1", decision_id: "d1"}` | 422 | `system_id` required | None |
| **CS15** | `POST /api/v1/events` | Invalid features type | APIAuth | `{tenant_id: "t1", system_id: "s1", features: "string"}` | 422 | `features` must be object | None |
| **CS16** | `POST /api/v1/events` | Batch events validation | APIAuth | `{events: [{valid}, {invalid}]}` | 422 | Batch validation errors with indices | None |
| **CS17** | `POST /api/v1/baselines` | Missing tenant_id | APIAuth | `{system_id: "s1", values: [1.0]}` | 422 | `tenant_id` required | None |
| **CS18** | `POST /api/v1/baselines` | Values not array | APIAuth | `{tenant_id: "t1", system_id: "s1", values: 123}` | 422 | `values` must be array | None |
| **CS19** | `POST /api/v1/baselines` | Empty values array | APIAuth | `{tenant_id: "t1", system_id: "s1", values: []}` | 422 | Minimum array length | None |
| **CS20** | `POST /api/v1/alerts` | Missing alert_type | APIAuth | `{tenant_id: "t1", message: "msg"}` | 422 | `alert_type` required | None |
| **CS21** | `POST /api/v1/alerts` | Invalid alert_type enum | APIAuth | `{tenant_id: "t1", alert_type: "invalid", message: "msg"}` | 422 | Enum validation error | None |
| **CS22** | `POST /api/v1/alerts` | Missing message | APIAuth | `{tenant_id: "t1", alert_type: "drift"}` | 422 | `message` required | None |
| **CS23** | `POST /api/v1/governance/decisions` | Missing decision_id | APIAuth | `{tenant_id: "t1"}` | 422 | `decision_id` required | None |
| **CS24** | `POST /api/v1/governance/narrative` | Missing required fields | APIAuth | `{}` | 422 | Multiple field requirements | None |
| **CS25** | `GET /api/v1/events` | Response array consistency | APIAuth | N/A | 200 | All events have consistent schema | Data dependent |
| **CS26** | `GET /api/v1/baselines` | Response array consistency | APIAuth | N/A | 200 | All baselines have consistent schema | Data dependent |
| **CS27** | `GET /api/v1/alerts` | Response array consistency | APIAuth | N/A | 200 | All alerts have consistent schema | Data dependent |
| **CS28** | `GET /api/v1/governance/decisions` | Response array consistency | APIAuth | N/A | 200 | All decisions have consistent schema | Data dependent |
| **CS29** | `GET /api/v1/epistemic/states` | Response schema validation | APIAuth | N/A | 200 | Epistemic states have required fields | Data dependent |
| **CS30** | `GET /api/v1/enterprise/audit-packs/:pack_id` | UUID validation | APIAuth | Invalid UUID format | 422 or 400 | Invalid UUID error | None |
| **CS31** | `GET /api/v1/product/contract` | Contract schema stability | APIAuth | N/A | 200 | Known contract structure | None |
| **CS32** | `GET /api/v1/product/capabilities` | Capabilities array schema | APIAuth | N/A | 200 | Array of capability objects | None |
| **CS33** | `GET /api/v1/product/compliance-frameworks` | Frameworks array schema | APIAuth | N/A | 200 | Array of framework objects | None |
| **CS34** | `POST /api/v1/drift/detect` | Additional properties rejection | APIAuth | Valid payload + `{extra_field: "value"}` | 422 or 200 | Depends on OpenAPI `additionalProperties` | Schema dependent |
| **CS35** | All GET endpoints | Pagination schema consistency | APIAuth | `?page=1&limit=10` | 200 | Consistent pagination metadata | Implementation dependent |
| **CS36** | All POST endpoints | Error response schema consistency | APIAuth | Various invalid inputs | 422 | All errors have `{error: {message, details}}` | None |
| **CS37** | `POST /api/v1/drift/detect` | Seed parameter validation | APIAuth | `{..., seed: "not_a_number"}` | 422 | Seed must be integer | None |
| **CS38** | `POST /api/v1/drift/detect` | Negative seed handling | APIAuth | `{..., seed: -1}` | 422 or 200 | Seed validation or acceptance | Implementation dependent |
| **CS39** | `GET /api/v1/analytics/trends` | Time window validation | APIAuth | `?window=invalid` | 422 | Invalid time window enum | None |
| **CS40** | `GET /api/v1/analytics/distribution` | Distribution type validation | APIAuth | `?type=invalid` | 422 | Invalid distribution type | None |
| **CS41** | `GET /api/v1/risk/history` | Date range validation | APIAuth | `?start=invalid_date` | 422 | Invalid date format | None |
| **CS42** | `PUT /api/v1/alerts/:id` | Update payload validation | APIAuth | `{invalid_field: "value"}` | 422 | Unknown field or validation error | None |
| **CS43** | `POST /api/v1/governance/intent/classify` | Intent text validation | APIAuth | `{text: ""}` | 422 | Non-empty text required | None |
| **CS44** | `POST /api/v1/enterprise/audit-packs` | Audit pack schema validation | APIAuth | Missing required fields | 422 | Field requirements | None |
| **CS45** | `GET /api/drift/openapi` | OpenAPI spec completeness | APIAuth | N/A | 200 | All 46 endpoints documented | None |

---

### Suite 2: Auth/RBAC Tests (25 Tests)

**Focus**: Security, access control, token management

| Test ID | Endpoint | Scenario | Preconditions | Expected Status | Response Assertions | Flakiness Notes |
|---------|----------|----------|---------------|-----------------|-------------------|-----------------|
| **AR01** | `POST /api/v1/drift/detect` | No Authorization header | None | 401 | `{error: {message: "Unauthorized"}}` | None |
| **AR02** | `POST /api/v1/drift/detect` | Invalid Bearer token format | Malformed token | 401 | `{error: {message: "Invalid token"}}` | None |
| **AR03** | `POST /api/v1/drift/detect` | Expired token | Expired token | 401 | `{error: {message: "Token expired"}}` | Time dependent |
| **AR04** | `POST /api/v1/drift/detect` | Valid API key | Valid APIAuth | 200 | Success response | None |
| **AR05** | `GET /health` | Health with valid auth | Valid APIAuth | 200 | Health data | None |
| **AR06** | `GET /health` | Health without auth (dev bypass) | No auth, `AI_DRIFT_REQUIRE_AUTH=false` | 200 | Health data | Env dependent |
| **AR07** | `GET /docs/` | Swagger UI public access | No auth | 200 | HTML response | None |
| **AR08** | `GET /api/drift/docs` | Legacy Swagger public access | No auth | 200 | HTML response | None |
| **AR09** | `POST /api/v1/events` | Events endpoint auth enforcement | No auth | 401 | Unauthorized | None |
| **AR10** | `POST /api/v1/baselines` | Baselines endpoint auth enforcement | No auth | 401 | Unauthorized | None |
| **AR11** | `GET /api/v1/risk` | Risk endpoint auth enforcement | No auth | 401 | Unauthorized | None |
| **AR12** | `GET /api/v1/analytics/trends` | Analytics endpoint auth enforcement | No auth | 401 | Unauthorized | None |
| **AR13** | `POST /api/v1/alerts` | Alerts endpoint auth enforcement | No auth | 401 | Unauthorized | None |
| **AR14** | `GET /api/v1/governance/decisions` | Governance endpoint auth enforcement | No auth | 401 | Unauthorized | None |
| **AR15** | `GET /api/v1/epistemic/states` | Epistemic endpoint auth enforcement | No auth | 401 | Unauthorized | None |
| **AR16** | `POST /api/v1/enterprise/audit-packs` | Enterprise endpoint auth enforcement | No auth | 401 | Unauthorized | None |
| **AR17** | `GET /api/v1/product/contract` | Product endpoint auth enforcement | No auth | 401 | Unauthorized | None |
| **AR18** | `GET /api/drift/openapi` | OpenAPI spec auth enforcement | No auth | 401 | Unauthorized | None |
| **AR19** | Various endpoints | Token blacklist validation | Blacklisted token | 401 | Token revoked message | Implementation dependent |
| **AR20** | Various endpoints | Multi-tenant isolation | Valid auth, wrong tenant | 403 or 404 | Forbidden or not found | UNKNOWN - requires middleware inspection |
| **AR21** | Various endpoints | Rate limit per API key | Valid auth, excessive requests | 429 | Rate limit exceeded | Time dependent |
| **AR22** | Various endpoints | Concurrent token usage | Valid token, parallel requests | 200 | All succeed | None |
| **AR23** | Various endpoints | Token refresh flow | Refresh token | 200 | New access token | UNKNOWN - requires auth system inspection |
| **AR24** | Various endpoints | API key rotation | Old key after rotation | 401 | Key no longer valid | Implementation dependent |
| **AR25** | Various endpoints | RBAC role enforcement | Valid auth, insufficient role | 403 | Forbidden | UNKNOWN - requires RBAC inspection |

---

### Suite 3: Happy Path Tests (30 Tests)

**Focus**: Core functionality, user workflows, end-to-end flows

| Test ID | Endpoint | Scenario | Preconditions | Input Shape | Expected Status | Response Assertions | Flakiness Notes |
|---------|----------|----------|---------------|-------------|-----------------|-------------------|-----------------|
| **HP01** | `POST /api/v1/drift/detect` | No drift scenario (identical data) | APIAuth | `{baseline_values: [1,2,3,4,5], current_values: [1,2,3,4,5], seed: 12345}` | 200 | `detection.detected: false, confidence > 0.9` | Algorithm dependent |
| **HP02** | `POST /api/v1/drift/detect` | Clear drift (mean shift) | APIAuth | `{baseline_values: [1,2,3], current_values: [10,11,12], seed: 12345}` | 200 | `detection.detected: true, confidence > 0.9` | Algorithm dependent |
| **HP03** | `POST /api/v1/drift/detect` | Clear drift (variance shift) | APIAuth | `{baseline_values: [1,2,3], current_values: [1,2,100], seed: 12345}` | 200 | `detection.detected: true, confidence > 0.5` | Algorithm dependent |
| **HP04** | `POST /api/v1/drift/detect` | Edge case: subtle drift | APIAuth | Slight distribution shift | 200 | Valid confidence score [0,1] | Algorithm dependent |
| **HP05** | `POST /api/v1/drift/detect` | Large sample size (1000+ points) | APIAuth | 1000-element arrays | 200 | Detection with high confidence | Performance dependent |
| **HP06** | `POST /api/v1/events → GET /api/v1/events` | Event creation and retrieval | APIAuth | Valid event data | 200 → 200 | Posted event appears in listing | Storage dependent |
| **HP07** | `POST /api/v1/events/:id → GET /api/v1/events/:id` | Event ID retrieval | APIAuth, event exists | N/A | 200 | Event details match posted data | Storage dependent |
| **HP08** | `POST /api/v1/baselines → GET /api/v1/baselines` | Baseline round-trip | APIAuth | Valid baseline data | 200 → 200 | Baseline stored and retrievable | Storage dependent |
| **HP09** | `POST /api/v1/baselines/:id → GET /api/v1/baselines/:id` | Baseline ID retrieval | APIAuth, baseline exists | N/A | 200 | Baseline details match posted | Storage dependent |
| **HP10** | `POST /api/v1/alerts → GET /api/v1/alerts` | Alert creation and listing | APIAuth | Valid alert data | 200 → 200 | Alert appears in listing | Storage dependent |
| **HP11** | `POST /api/v1/alerts → GET /api/v1/alerts/:id` | Alert retrieval by ID | APIAuth, alert exists | N/A | 200 | Alert details correct | Storage dependent |
| **HP12** | `POST /api/v1/alerts → PUT /api/v1/alerts/:id` | Alert update flow | APIAuth, alert exists | Update payload | 200 → 200 | Alert updated successfully | Storage dependent |
| **HP13** | `GET /api/v1/risk` | Risk calculation with events | APIAuth, events ingested | Query params | 200 | Risk score calculated with components | Data dependent |
| **HP14** | `GET /api/v1/risk/history` | Risk history over time | APIAuth, historical data | Date range query | 200 | Time series risk data | Data dependent |
| **HP15** | `GET /api/v1/analytics/trends` | Trend calculation | APIAuth, historical detections | `?window=7d` | 200 | Trend data with time buckets | Data dependent |
| **HP16** | `GET /api/v1/analytics/distribution` | Distribution analysis | APIAuth, detection data | Distribution query | 200 | Distribution metrics | Data dependent |
| **HP17** | `POST /api/v1/governance/decisions` | Decision creation | APIAuth | Valid decision payload | 200 | Decision ID returned | None |
| **HP18** | `POST /api/v1/governance/decisions → GET /api/v1/governance/decisions/:id` | Decision retrieval | APIAuth, decision exists | N/A | 200 | Decision details correct | Storage dependent |
| **HP19** | `POST /api/v1/governance/non-conclusions` | Non-conclusion creation | APIAuth | Valid non-conclusion | 200 | Non-conclusion ID returned | None |
| **HP20** | `GET /api/v1/governance/risk-accumulation` | Risk accumulation query | APIAuth, decisions exist | Query params | 200 | Accumulation metrics | Data dependent |
| **HP21** | `POST /api/v1/governance/intent/classify` | Intent classification | APIAuth | `{text: "sample decision text"}` | 200 | Intent classification result | AI service dependent |
| **HP22** | `GET /api/v1/governance/timing/:decision_id` | Timing context retrieval | APIAuth, decision exists | N/A | 200 | Timing context data | Data dependent |
| **HP23** | `POST /api/v1/governance/narrative` | Narrative generation | APIAuth | Narrative request payload | 200 | Generated narrative text | AI service dependent |
| **HP24** | `POST /api/v1/governance/alerts/route` | Alert routing | APIAuth | Alert routing payload | 200 | Routing result | None |
| **HP25** | `GET /api/v1/epistemic/states` | Epistemic states listing | APIAuth | N/A | 200 | Array of epistemic states | Data dependent |
| **HP26** | `POST /api/v1/enterprise/audit-packs` | Audit pack creation | APIAuth | Valid audit pack request | 200 | Audit pack ID returned | None |
| **HP27** | `GET /api/v1/enterprise/audit-packs/:pack_id` | Audit pack retrieval | APIAuth, pack exists | N/A | 200 | Complete audit pack data | Storage dependent |
| **HP28** | `GET /api/v1/enterprise/metrics/board/:year/:month` | Board metrics query | APIAuth | Valid year/month | 200 | Monthly board metrics | Data dependent |
| **HP29** | `GET /api/v1/product/contract` | Product contract retrieval | APIAuth | N/A | 200 | Contract details | None |
| **HP30** | `GET /api/v1/product/capabilities` | Capabilities listing | APIAuth | N/A | 200 | Array of capabilities | None |

---

### Suite 4: Error Path Tests (35 Tests)

**Focus**: Error handling, edge cases, resilience

| Test ID | Endpoint | Scenario | Preconditions | Input Shape | Expected Status | Response Assertions | Flakiness Notes |
|---------|----------|----------|---------------|-------------|-----------------|-------------------|-----------------|
| **EP01** | `POST /api/v1/drift/detect` | Malformed JSON | APIAuth | `{invalid json syntax}` | 400 | JSON parse error message | None |
| **EP02** | `POST /api/v1/drift/detect` | Content-Type mismatch | APIAuth, `Content-Type: text/plain` | Valid JSON | 415 | Unsupported media type | None |
| **EP03** | `POST /api/v1/drift/detect` | Payload too large | APIAuth | Massive JSON payload (>10MB) | 413 | Request entity too large | Server config dependent |
| **EP04** | `POST /api/v1/drift/detect` | Empty request body | APIAuth | Empty body | 400 or 422 | Missing body error | None |
| **EP05** | `GET /api/v1/events/:id` | Non-existent event ID | APIAuth | Invalid UUID | 404 | Event not found | None |
| **EP06** | `GET /api/v1/events/:id` | Malformed UUID | APIAuth | `invalid-uuid-format` | 400 or 422 | Invalid UUID format | None |
| **EP07** | `GET /api/v1/baselines/:id` | Non-existent baseline | APIAuth | Valid UUID, doesn't exist | 404 | Baseline not found | None |
| **EP08** | `GET /api/v1/alerts/:id` | Non-existent alert | APIAuth | Valid UUID, doesn't exist | 404 | Alert not found | None |
| **EP09** | `PUT /api/v1/alerts/:id` | Update non-existent alert | APIAuth | Valid update data | 404 | Alert not found | None |
| **EP10** | `GET /api/v1/governance/decisions/:id` | Non-existent decision | APIAuth | Valid ID, doesn't exist | 404 | Decision not found | None |
| **EP11** | `GET /api/v1/epistemic/states/:id` | Non-existent epistemic state | APIAuth | Valid ID, doesn't exist | 404 | State not found | None |
| **EP12** | Various endpoints | Database connection failure | APIAuth, DB unreachable | Valid requests | 503 | Service unavailable | Infrastructure dependent |
| **EP13** | Various endpoints | Database timeout | APIAuth, DB slow | Valid requests | 504 | Gateway timeout | Infrastructure dependent |
| **EP14** | Various endpoints | Internal server error | APIAuth | Edge case triggering 500 | 500 | Generic error response | Hard to reproduce |
| **EP15** | `POST /api/v1/events` | Duplicate event ID | APIAuth | Same event_id twice | 409 or 422 | Conflict or validation error | Implementation dependent |
| **EP16** | `POST /api/v1/baselines` | Duplicate baseline | APIAuth | Same tenant/system baseline | 409 or 422 | Conflict or validation error | Implementation dependent |
| **EP17** | `GET /api/v1/events` | Invalid pagination params | APIAuth | `?page=-1` | 422 | Invalid page number | None |
| **EP18** | `GET /api/v1/events` | Excessive limit param | APIAuth | `?limit=100000` | 422 | Limit exceeds maximum | None |
| **EP19** | `GET /api/v1/analytics/trends` | Invalid date format | APIAuth | `?start=not-a-date` | 422 | Invalid date format | None |
| **EP20** | `GET /api/v1/analytics/trends` | Future date range | APIAuth | `?start=2030-01-01` | 422 or 200 | Error or empty data | Implementation dependent |
| **EP21** | `GET /api/v1/risk` | Missing required query params | APIAuth | No tenant_id | 422 | Required parameter missing | None |
| **EP22** | `POST /api/v1/drift/detect` | Array size limit exceeded | APIAuth | 100k+ element arrays | 413 or 422 | Payload/validation error | Performance dependent |
| **EP23** | `POST /api/v1/events` | Invalid JSON in features field | APIAuth | `{features: "malformed"}` | 422 | Invalid features structure | None |
| **EP24** | Various POST endpoints | SQL injection attempt | APIAuth | Malicious SQL in string fields | 422 | Validation error (not SQL error) | None |
| **EP25** | Various POST endpoints | XSS injection attempt | APIAuth | `<script>` tags in strings | 422 or 200 | Sanitized or rejected | Security dependent |
| **EP26** | Various endpoints | Unicode handling | APIAuth | Unicode characters in text | 200 | Proper Unicode support | None |
| **EP27** | Various endpoints | Special characters | APIAuth | Special chars in strings | 200 | Proper escaping/handling | None |
| **EP28** | `GET /api/v1/enterprise/audit-packs/:pack_id` | Access to other tenant's pack | APIAuth, wrong tenant | Valid pack_id | 403 or 404 | Forbidden or not found | UNKNOWN - tenant isolation |
| **EP29** | Various endpoints | Concurrent resource modification | APIAuth | Parallel updates to same resource | 409 or 200 | Conflict detection or last-write-wins | Implementation dependent |
| **EP30** | `POST /api/v1/drift/detect` | Floating point precision edge case | APIAuth | Very small differences (<1e-10) | 200 | Deterministic behavior | Algorithm dependent |
| **EP31** | `POST /api/v1/drift/detect` | Very large numbers | APIAuth | Arrays with values >1e100 | 200 or 422 | Handled or validation error | None |
| **EP32** | `POST /api/v1/drift/detect` | Very small numbers | APIAuth | Arrays with values <1e-100 | 200 | Handled correctly | None |
| **EP33** | Various endpoints | Request without required headers | APIAuth, missing headers | Valid payload | 400 or 422 | Missing header error | None |
| **EP34** | Various endpoints | Unsupported HTTP method | APIAuth | DELETE on POST-only endpoint | 405 | Method not allowed | None |
| **EP35** | Various endpoints | CORS preflight handling | OPTIONS request | N/A | 200 or 204 | CORS headers present | CORS config dependent |

---

### Suite 5: Async Lifecycle Tests (20 Tests)

**Focus**: Asynchronous operations, job management, polling, idempotency

| Test ID | Endpoint | Scenario | Preconditions | Expected Behavior | Success Criteria | Flakiness Notes |
|---------|----------|----------|---------------|------------------|------------------|-----------------|
| **AL01** | `POST /api/v1/events` | Async event processing status | APIAuth | Event queued for processing | Event status queryable | Queue dependent |
| **AL02** | `POST /api/v1/drift/analyze` | Analysis job creation | APIAuth | Analysis job created | Job ID returned | Job system dependent |
| **AL03** | `POST /api/v1/drift/analyze` | Job status polling | APIAuth, job running | Poll job status | Status updates correctly | Job system dependent |
| **AL04** | `POST /api/v1/drift/analyze` | Job completion detection | APIAuth, job running | Wait for completion | Final status received | Job system dependent |
| **AL05** | `POST /api/v1/governance/narrative` | Async narrative generation | APIAuth | Narrative generation queued | Generation completes | AI service dependent |
| **AL06** | Various POST endpoints | Request timeout handling | APIAuth | Slow backend processing | Graceful timeout response | Network/server dependent |
| **AL07** | Various POST endpoints | Retry logic on transient failure | APIAuth | Temporary failure, then success | Request eventually succeeds | Infrastructure dependent |
| **AL08** | `POST /api/v1/events` | Idempotency - duplicate POST | APIAuth | Same request twice with idempotency key | Same result, no duplicate | Implementation dependent |
| **AL09** | `POST /api/v1/baselines` | Idempotency - baseline creation | APIAuth | Same baseline POST twice | Idempotent behavior | Implementation dependent |
| **AL10** | `POST /api/v1/alerts` | Idempotency - alert creation | APIAuth | Same alert POST twice | Idempotent or conflict | Implementation dependent |
| **AL11** | Various endpoints | Long-running request cancellation | APIAuth | Cancel in-progress request | Request terminated | Implementation dependent |
| **AL12** | `POST /api/v1/drift/analyze` | Job timeout handling | APIAuth | Job exceeds time limit | Timeout status returned | Job system dependent |
| **AL13** | `POST /api/v1/drift/analyze` | Job failure handling | APIAuth | Job fails mid-execution | Failure status with reason | Job system dependent |
| **AL14** | Various async endpoints | Polling with exponential backoff | APIAuth | Gradual polling interval increase | Efficient polling pattern | Client-side behavior |
| **AL15** | Various async endpoints | WebHook callback support | APIAuth | Async completion notification | Callback received | UNKNOWN - webhook system inspection |
| **AL16** | `POST /api/v1/events` | Batch event processing order | APIAuth | Multiple events in sequence | Order preserved or documented | Queue dependent |
| **AL17** | Various async endpoints | Job result expiration | APIAuth | Old job result retrieval | Expiration policy enforced | UNKNOWN - job system inspection |
| **AL18** | Various endpoints | Request deduplication | APIAuth | Identical concurrent requests | Deduplication works | Implementation dependent |
| **AL19** | `POST /api/v1/drift/analyze` | Job priority handling | APIAuth | Multiple jobs with priorities | Priority respected | UNKNOWN - job system inspection |
| **AL20** | Various async endpoints | Async error propagation | APIAuth | Error in async processing | Error properly surfaced | Job system dependent |

---

### Suite 6: Concurrency Tests (15 Tests)

**Focus**: Race conditions, parallel processing, load handling

| Test ID | Endpoint | Scenario | Preconditions | Test Setup | Success Criteria | Flakiness Notes |
|---------|----------|----------|---------------|------------|------------------|-----------------|
| **CC01** | `POST /api/v1/drift/detect` | Parallel identical requests (determinism) | APIAuth, same seed | 10 simultaneous identical requests | All return identical responses | Rate limiting possible |
| **CC02** | `POST /api/v1/drift/detect` | Parallel different requests | APIAuth | 10 simultaneous different requests | All succeed independently | Rate limiting possible |
| **CC03** | `POST /api/v1/events` | Concurrent event ingestion | APIAuth | Parallel event streams (100 events/sec) | No data corruption, all processed | Storage contention |
| **CC04** | `POST /api/v1/events` | High-volume event burst | APIAuth | 1000 events in 1 second | All accepted or rate limited | Performance dependent |
| **CC05** | `POST /api/v1/baselines` | Concurrent baseline creation | APIAuth | Multiple baseline POSTs for different systems | All succeed | Storage dependent |
| **CC06** | `POST /api/v1/baselines` | Same baseline concurrent creation | APIAuth | Same baseline POST from multiple clients | One succeeds or both with idempotency | Race condition |
| **CC07** | `PUT /api/v1/alerts/:id` | Concurrent alert updates | APIAuth | Parallel updates to same alert | Last-write-wins or conflict | Race condition |
| **CC08** | `GET /api/v1/events` | Concurrent reads during writes | APIAuth | Read while writing events | Consistent reads (eventual or strong) | Consistency model dependent |
| **CC09** | Mixed endpoints | Mixed read/write load | APIAuth | Parallel GETs and POSTs | System remains stable | Performance dependent |
| **CC10** | Mixed endpoints | Load test - sustained throughput | APIAuth | 500 req/sec for 60 seconds | Throughput maintained, low error rate | Infrastructure dependent |
| **CC11** | Mixed endpoints | Load test - spike traffic | APIAuth | Normal load → 10x spike → normal | Graceful degradation during spike | Infrastructure dependent |
| **CC12** | Various endpoints | Connection pool exhaustion | APIAuth | Excessive concurrent connections | Proper connection management | Infrastructure dependent |
| **CC13** | Various endpoints | Thread safety validation | APIAuth | Concurrent requests triggering shared state | No race conditions | Implementation dependent |
| **CC14** | `POST /api/v1/drift/detect` | Memory leak check under load | APIAuth | 10k requests over time | Memory usage stable | Performance dependent |
| **CC15** | Various endpoints | Deadlock detection | APIAuth | Concurrent requests on related resources | No deadlocks occur | Implementation dependent |

---

### Suite 7: Determinism Tests (10 Tests)

**Focus**: Reproducibility, algorithmic consistency, seed behavior

| Test ID | Endpoint | Scenario | Preconditions | Test Setup | Success Criteria | Flakiness Notes |
|---------|----------|----------|---------------|------------|------------------|-----------------|
| **DT01** | `POST /api/v1/drift/detect` | Same input with seed → same output | APIAuth, explicit seed | Identical requests 10 times with `seed: 12345` | All 10 responses identical | Algorithm dependent |
| **DT02** | `POST /api/v1/drift/detect` | Cross-session consistency | APIAuth, same config | Same request across different sessions | Consistent results every time | Config dependent |
| **DT03** | `POST /api/v1/drift/detect` | Different seeds → different randomness | APIAuth | Same data, different seeds | Different intermediate randomness (if applicable) | Algorithm dependent |
| **DT04** | `POST /api/v1/drift/detect` | No seed provided → non-deterministic | APIAuth | Same request without seed, multiple times | Results may vary | Algorithm dependent |
| **DT05** | `POST /api/v1/drift/detect` | Seed reproducibility across restarts | APIAuth, server restart | Same request before/after restart | Identical results | None |
| **DT06** | `POST /api/v1/drift/detect` | Floating-point determinism | APIAuth, seed set | Same floating-point data | Bit-exact results | Platform dependent |
| **DT07** | `POST /api/v1/drift/analyze` | Stateful analysis determinism | APIAuth, seed set | Same analysis request multiple times | Reproducible analysis results | Algorithm/storage dependent |
| **DT08** | `POST /api/v1/governance/intent/classify` | Intent classification determinism | APIAuth | Same text multiple times | Consistent classification | AI model dependent |
| **DT09** | `POST /api/v1/governance/narrative` | Narrative generation determinism | APIAuth, seed if available | Same narrative request | Deterministic or documented variance | AI model dependent |
| **DT10** | Various GET endpoints | Query result determinism | APIAuth | Same query multiple times | Consistent ordering (or documented) | Storage/indexing dependent |

---

### Suite 8: Observability Tests (12 Tests)

**Focus**: Monitoring, logging, telemetry, correlation IDs

| Test ID | Endpoint | Scenario | Preconditions | Expected Telemetry | Success Criteria | Flakiness Notes |
|---------|----------|----------|---------------|-------------------|------------------|-----------------|
| **OB01** | All endpoints | Request ID propagation | APIAuth, `X-Request-ID` header | Request ID in logs/responses | Request ID echoed in response headers | Logging config dependent |
| **OB02** | All endpoints | Correlation ID support | APIAuth | Correlation ID traceable | End-to-end tracing works | Tracing system dependent |
| **OB03** | All endpoints | Response time metrics | APIAuth | Performance telemetry emitted | Metrics collected (p50, p95, p99) | Monitoring dependent |
| **OB04** | All endpoints | Error rate metrics | Various error states | Error count telemetry | Error rates tracked by endpoint | Monitoring dependent |
| **OB05** | Error scenarios | Error logging verification | Various error states | Error logs generated with context | Logs contain stack traces, context | Logging dependent |
| **OB06** | `POST /api/v1/drift/detect` | Detection event telemetry | APIAuth, valid detection | Detection events logged | Event metadata captured | Logging dependent |
| **OB07** | `POST /api/v1/events` | Event ingestion telemetry | APIAuth | Ingestion metrics emitted | Volume, latency tracked | Monitoring dependent |
| **OB08** | Various endpoints | Slow query logging | APIAuth | Queries exceeding threshold | Slow queries logged with details | Database logging dependent |
| **OB09** | Various endpoints | Audit trail logging | APIAuth | Security-sensitive operations | Audit logs created | Audit system dependent |
| **OB10** | Various endpoints | User action tracking | APIAuth | User actions logged | Action logs with tenant/user ID | Logging dependent |
| **OB11** | Various endpoints | Resource utilization metrics | APIAuth, load testing | CPU, memory, DB metrics | Resource metrics collected | Monitoring dependent |
| **OB12** | Various endpoints | Distributed tracing spans | APIAuth | Trace spans created | Spans have correct parent/child relationships | Tracing system dependent |

---

### Suite 9: Rate Limiting/Abuse Tests (8 Tests)

**Focus**: DoS protection, abuse prevention, quota enforcement

| Test ID | Endpoint | Scenario | Preconditions | Test Setup | Expected Behavior | Flakiness Notes |
|---------|----------|----------|---------------|------------|-------------------|-----------------|
| **RL01** | `/api/v1/*` endpoints (standard pipeline) | Standard rate limit enforcement | APIAuth | Send 61 requests within 1 minute | 429 after 60th request | Time dependent |
| **RL02** | High-rate endpoints (if any) | High rate limit enforcement | APIAuth | Send 301 requests within 1 minute | 429 after 300th request | Time dependent, none currently in use |
| **RL03** | Various endpoints | Rate limit recovery | APIAuth, after rate limit hit | Wait for rate limit window to reset | Requests succeed after cooldown | Time dependent |
| **RL04** | Various endpoints | Rate limit headers | APIAuth | Check response headers | `X-RateLimit-*` headers present | None |
| **RL05** | Various endpoints | Per-API-key rate limiting | Multiple API keys | Different keys have independent limits | Each key gets full quota | Implementation dependent |
| **RL06** | Various endpoints | Burst capacity handling | APIAuth | Burst of 10 requests instantly | Burst allowed within limits | Time dependent |
| **RL07** | Various endpoints | Rate limit bypass attempts | APIAuth | Rotate IPs, change headers | Rate limit still enforced | Implementation dependent |
| **RL08** | Various endpoints | Distributed rate limiting | APIAuth, multiple servers | Requests across load balancer | Global rate limit enforced | Redis/distributed cache dependent |

---

### Suite 10: Backward Compatibility Tests (5 Tests)

**Focus**: API versioning, legacy support, migration paths

| Test ID | Endpoint | Scenario | Preconditions | Test Setup | Success Criteria | Flakiness Notes |
|---------|----------|----------|---------------|------------|------------------|-----------------|
| **BC01** | `/api/drift/docs` vs `/docs/` | Legacy vs modern Swagger route | Public | Access both routes | Both serve Swagger UI with same spec | None |
| **BC02** | All `/api/v1/*` endpoints | API version stability | APIAuth | Use v1 endpoints as documented | All documented endpoints work | None |
| **BC03** | `POST /api/v1/drift/detect` | Accept legacy field names | APIAuth | Use old field name (`p_value` vs `combined_p`) | Backward compatible acceptance | Implementation dependent |
| **BC04** | Various endpoints | Response format consistency | APIAuth | Check response wrapper format | Consistent `{data, error, metadata}` structure | None |
| **BC05** | OpenAPI spec | Schema version consistency | APIAuth | Retrieve OpenAPI spec | Version matches documented version | None |

---

## Test Suite Totals

### Summary by Suite

| Suite | Test Count | Focus Area | Priority |
|-------|------------|------------|----------|
| **Must-Have Tests** | **15** | **Frontend integration blockers** | **P0** |
| **Contract/Schema Tests** | 45 | API contract stability, input validation | P1 |
| **Auth/RBAC Tests** | 25 | Security, access control, token management | P0 |
| **Happy Path Tests** | 30 | Core functionality, user workflows | P1 |
| **Error Path Tests** | 35 | Error handling, edge cases, resilience | P1 |
| **Async Lifecycle Tests** | 20 | Asynchronous operations, job management | P2 |
| **Concurrency Tests** | 15 | Race conditions, parallel processing | P2 |
| **Determinism Tests** | 10 | Reproducibility, algorithmic consistency | P1 |
| **Observability Tests** | 12 | Monitoring, logging, telemetry | P2 |
| **Rate Limiting/Abuse Tests** | 8 | DoS protection, abuse prevention | P1 |
| **Backward Compatibility Tests** | 5 | API versioning, legacy support | P2 |

### **GRAND TOTAL: 220 Enterprise-Grade Test Cases**

### Priority Breakdown

- **P0 (Critical - Block Deployment)**: 40 tests (Must-Have 15 + Auth 25)
- **P1 (High - Block Release)**: 120 tests (Contract 45 + Happy Path 30 + Error 35 + Determinism 10)
- **P2 (Medium - Nice to Have)**: 60 tests (Async 20 + Concurrency 15 + Observability 12 + Rate 8 + Compatibility 5)

---

## Implementation Notes

### Test Environment Requirements

**Infrastructure**:
- AI Drift API server (apps/app_ai_drift_web)
- PostgreSQL database for persistence
- Redis for rate limiting state (inferred from rate limiter)
- Background job system (if async endpoints exist - UNKNOWN)
- Monitoring/telemetry collection system (optional for observability tests)

**Configuration**:
- API key/token management system for authentication
- Environment variables: `AI_DRIFT_REQUIRE_AUTH`, `MIX_ENV`
- Multi-tenant configuration (tenant isolation - UNKNOWN implementation details)
- Rate limiter settings (60 req/min standard, 300 req/min high-rate)

**Test Data**:
- Synthetic drift detection datasets (no-drift, mean-shift, variance-shift)
- Event fixtures with various feature schemas
- Baseline datasets for CRUD operations
- Alert fixtures with different types/severities
- Governance decision fixtures
- Multi-tenant test data for isolation testing

### UNKNOWN Items Requiring Code Inspection

**Async Operations**:
- Job status polling endpoints not evident in router - requires controller inspection of `/api/v1/drift/analyze`
- WebHook/callback support for async completions - requires implementation inspection
- Job priority and expiration policies - requires job system inspection

**Multi-Tenancy**:
- Tenant isolation mechanisms - requires middleware/plug inspection
- Cross-tenant access controls - requires RBAC system inspection
- Tenant-scoped queries - requires controller/context inspection

**Advanced Features**:
- WebSocket/SSE support - LiveView uses WebSockets but API endpoints unclear
- Real-time updates/subscriptions - requires PubSub system inspection
- Distributed rate limiting implementation - requires RateLimiter plug inspection

**Security**:
- RBAC role definitions and enforcement - requires auth system inspection
- Token blacklisting mechanism - mentioned in APIAuth plug, requires implementation details
- CORS configuration - requires endpoint module inspection
- Input sanitization details - requires controller validation inspection

### Risk Mitigation Strategies

**Storage Dependencies**:
- Use isolated test databases with cleanup procedures
- Implement database transaction rollback for each test
- Use database sandboxing (Ecto.Sandbox)

**Time Dependencies**:
- Mock time for rate limiting tests using test adapters
- Use deterministic timestamps in fixtures
- Fast-forward time in test environment for timeout tests

**Algorithm Dependencies**:
- Use fixed seeds for all drift detection tests
- Create predictable test data with known statistical properties
- Document expected algorithm behavior ranges

**Performance Dependencies**:
- Set reasonable timeouts (30s for standard, 120s for load tests)
- Isolate parallel tests to avoid resource contention
- Use performance test markers to run separately

**Environment Dependencies**:
- Use feature flags to enable dev/test bypasses
- Mock external services (AI models for narrative/intent)
- Provide test doubles for async job system

**Flakiness Mitigation**:
- Retry transient failures (network, DB connections) with exponential backoff
- Use eventually assertions for async operations (max wait 30s)
- Implement proper test isolation and cleanup
- Run flaky tests multiple times in CI to identify instability

---

## Appendix: Test Implementation Examples

### Example: Must-Have Test MH01

```elixir
test "MH01: Valid stateless drift detection" do
  conn = auth_conn() # Helper to add valid API key

  payload = %{
    baseline_values: [1.0, 2.0, 3.0, 4.0, 5.0],
    current_values: [1.0, 2.0, 3.0, 4.0, 5.0],
    profile: "balanced",
    seed: 12345
  }

  conn = post(conn, "/api/v1/drift/detect", payload)

  assert json_response(conn, 200)
  response = json_response(conn, 200)

  assert Map.has_key?(response, "detection")
  assert Map.has_key?(response["detection"], "detected")
  assert is_boolean(response["detection"]["detected"])
  assert Map.has_key?(response["detection"], "confidence")
  assert is_float(response["detection"]["confidence"])
  assert response["detection"]["confidence"] >= 0.0
  assert response["detection"]["confidence"] <= 1.0
end
```

### Example: Schema Test CS01

```elixir
test "CS01: Missing required field baseline_values" do
  conn = auth_conn()

  invalid_payload = %{
    current_values: [1.0, 2.0, 3.0]
    # Missing baseline_values
  }

  conn = post(conn, "/api/v1/drift/detect", invalid_payload)

  assert json_response(conn, 422)
  response = json_response(conn, 422)

  assert Map.has_key?(response, "error")
  assert String.contains?(response["error"]["message"], "baseline_values")
end
```

### Example: Determinism Test DT01

```elixir
test "DT01: Same input with seed produces identical output" do
  conn = auth_conn()

  payload = %{
    baseline_values: [1.0, 2.0, 3.0, 4.0, 5.0],
    current_values: [6.0, 7.0, 8.0, 9.0, 10.0],
    profile: "balanced",
    seed: 12345
  }

  responses = Enum.map(1..10, fn _ ->
    conn = post(auth_conn(), "/api/v1/drift/detect", payload)
    json_response(conn, 200)
  end)

  # All responses should be identical
  first_response = List.first(responses)
  assert Enum.all?(responses, fn resp -> resp == first_response end)
end
```

---

**Authority**: /orchestrate Strategic Command | **Classification**: Enterprise-Grade Test Design
**Status**: Complete | **Date**: 2026-02-20

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
