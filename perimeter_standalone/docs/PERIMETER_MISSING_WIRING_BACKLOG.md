# PERIMETER MISSING WIRING BACKLOG - IMPLEMENTATION GAPS

**Date**: 2026-02-04
**Scope**: Features routed but not wired to real implementation

---

## EXECUTIVE SUMMARY

**Total Gaps Identified**: 7 items across 3 categories
**Priority P0 (Blocking)**: 1 item
**Priority P1 (Should Fix)**: 3 items
**Priority P2 (Nice to Have)**: 3 items

---

## CATEGORY 1: ERROR HANDLING GAPS (P0)

### GAP-001: SecurityRatingController 404 Handling
**Priority**: 🔴 P0 - BLOCKING PRODUCTION
**Current State**: Returns 500 Internal Server Error (CaseClauseError)
**Expected State**: Returns 404 Not Found per canonical spec
**Evidence**: EVID-011
**Location**: `lib/perimeter_web/controllers/security_rating_controller.ex`
**Function**: `show/2`

**Current Implementation**:
```elixir
def show(conn, %{"domain" => domain}) do
  case PerimeterStandalone.SecurityRatingService.get_latest_rating(domain) do
    {:ok, rating} -> json(conn, %{domain: domain, rating: rating})
    # MISSING: {:error, :not_found} case clause
  end
end
```

**Missing Wiring**:
```elixir
def show(conn, %{"domain" => domain}) do
  case PerimeterStandalone.SecurityRatingService.get_latest_rating(domain) do
    {:ok, rating} ->
      json(conn, %{domain: domain, rating: rating})

    {:error, :not_found} ->
      conn
      |> put_status(:not_found)
      |> json(%{
        error: "not_found",
        message: "No security rating found for this domain",
        domain: domain
      })
  end
end
```

**Fix Effort**: 15-30 minutes
**Testing Required**: Unit test for 404 case + integration test
**Blocking**: YES - breaks API contract

---

## CATEGORY 2: VALIDATION GAPS (P1)

### GAP-002: Domain Format Validation
**Priority**: 🟡 P1 - SHOULD FIX
**Current State**: No validation for domain format
**Expected State**: Returns 400 Bad Request for invalid domain format
**Evidence**: Not tested (assumed missing based on canonical spec section 4)
**Location**: `lib/perimeter_web/controllers/discovery_controller.ex`, `lib/perimeter_web/controllers/security_rating_controller.ex`

**Missing Wiring**:
```elixir
defp validate_domain(domain) do
  # Basic domain format validation
  regex = ~r/^([a-z0-9]+(-[a-z0-9]+)*\.)+[a-z]{2,}$/i

  if Regex.match?(regex, domain) do
    {:ok, domain}
  else
    {:error, :invalid_domain}
  end
end

def create(conn, %{"domain" => domain}) do
  case validate_domain(domain) do
    {:ok, valid_domain} ->
      # Proceed with discovery
      ...

    {:error, :invalid_domain} ->
      conn
      |> put_status(:bad_request)
      |> json(%{
        error: "bad_request",
        message: "Invalid domain format",
        domain: domain
      })
  end
end
```

**Fix Effort**: 1-2 hours (validation + tests)
**Testing Required**: Unit tests for valid/invalid domains
**Blocking**: NO - edge case handling

---

### GAP-003: Request Parameter Validation
**Priority**: 🟡 P1 - SHOULD FIX
**Current State**: No validation for query parameters (limit, offset, etc.)
**Expected State**: Returns 400 Bad Request for invalid parameters
**Evidence**: Not tested
**Location**: `lib/perimeter_web/controllers/discovery_controller.ex:index/2`

**Missing Wiring**:
```elixir
defp validate_limit(nil), do: {:ok, 20}  # default
defp validate_limit(limit) when is_integer(limit) and limit > 0 and limit <= 100 do
  {:ok, limit}
end
defp validate_limit(_), do: {:error, :invalid_limit}

def index(conn, %{"domain" => domain, "limit" => limit_str}) do
  with {:ok, domain} <- validate_domain(domain),
       limit <- String.to_integer(limit_str || "20"),
       {:ok, valid_limit} <- validate_limit(limit) do
    # Proceed with query
    ...
  else
    {:error, :invalid_domain} ->
      conn |> put_status(:bad_request) |> json(%{error: "invalid_domain"})

    {:error, :invalid_limit} ->
      conn |> put_status(:bad_request) |> json(%{error: "invalid_limit", message: "Limit must be between 1 and 100"})
  end
end
```

**Fix Effort**: 2-3 hours (validation + tests)
**Testing Required**: Unit tests for limit ranges
**Blocking**: NO - functional but unsafe

---

### GAP-004: Database Error Handling
**Priority**: 🟡 P1 - SHOULD FIX
**Current State**: No explicit handling for database connection failures
**Expected State**: Returns 503 Service Unavailable per canonical spec
**Evidence**: Not tested
**Location**: All controllers

**Missing Wiring**:
```elixir
# In each controller action
case PerimeterStandalone.Discovery.create(attrs) do
  {:ok, discovery} ->
    # Success path
    ...

  {:error, :database_unavailable} ->
    conn
    |> put_status(:service_unavailable)
    |> json(%{
      error: "service_unavailable",
      message: "Database connection failed. Please try again later."
    })

  {:error, changeset} ->
    # Validation errors
    ...
end
```

**Fix Effort**: 3-4 hours (error wrapping + tests)
**Testing Required**: Integration tests with database shutdown
**Blocking**: NO - operational resilience

---

## CATEGORY 3: FEATURE COMPLETENESS GAPS (P2)

### GAP-005: OpenAPI Response Examples
**Priority**: 🟢 P2 - NICE TO HAVE
**Current State**: OpenAPI spec has schemas but no response examples
**Expected State**: Each endpoint has example request/response in spec
**Evidence**: OpenAPI spec generated (EVID-002) but incomplete
**Location**: `lib/perimeter_web/api_spec.ex`, controller OpenApiSpex annotations

**Missing Wiring**:
```elixir
@doc """
OpenApiSpex operation for asset discovery creation.
"""
@doc tags: ["Asset Discovery"]
@doc parameters: []
@doc request_body: {"Discovery request", "application/json", DiscoveryRequest}
@doc responses: [
  ok: {"Discovery created", "application/json", DiscoveryResponse,
    example: %{
      status: "completed",
      domain: "example.com",
      discovery_id: "disc_abc123",
      assets_discovered: 3,
      started_at: "2026-02-04T12:00:00Z",
      completed_at: "2026-02-04T12:00:01Z"
    }
  }
]
```

**Fix Effort**: 4-6 hours (all endpoints)
**Testing Required**: OpenAPI spec validation
**Blocking**: NO - documentation quality

---

### GAP-006: Request Timeout Configuration
**Priority**: 🟢 P2 - NICE TO HAVE
**Current State**: Hardcoded timeouts in network analyzers
**Expected State**: Configurable timeouts via application config
**Evidence**: Code inspection
**Location**: `lib/perimeter_web/discovery/network_analyzer.ex`

**Missing Wiring**:
```elixir
# config/dev.exs
config :prismatic_perimeter_web, :network_analysis,
  dns_timeout: 5_000,
  tls_timeout: 10_000,
  http_timeout: 15_000

# network_analyzer.ex
@dns_timeout Application.compile_env(:prismatic_perimeter_web, [:network_analysis, :dns_timeout], 5_000)
@tls_timeout Application.compile_env(:prismatic_perimeter_web, [:network_analysis, :tls_timeout], 10_000)
@http_timeout Application.compile_env(:prismatic_perimeter_web, [:network_analysis, :http_timeout], 15_000)
```

**Fix Effort**: 1-2 hours
**Testing Required**: Config override tests
**Blocking**: NO - operational flexibility

---

### GAP-007: Request ID Correlation
**Priority**: 🟢 P2 - NICE TO HAVE
**Current State**: Request IDs exist but not propagated to logs/errors
**Expected State**: All log entries include request_id for correlation
**Evidence**: Phoenix assigns request_id (x-request-id header)
**Location**: All controller actions, logger configuration

**Missing Wiring**:
```elixir
# In each controller
require Logger

def create(conn, params) do
  request_id = conn.assigns[:request_id] || "unknown"
  Logger.metadata(request_id: request_id)

  Logger.info("Starting discovery", domain: params["domain"], request_id: request_id)
  ...
end

# config/config.exs
config :logger, :console,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id, :domain, :discovery_id]
```

**Fix Effort**: 2-3 hours (all controllers + logger config)
**Testing Required**: Log inspection during requests
**Blocking**: NO - observability enhancement

---

## SYNTHETIC DATA ENDPOINTS - DECISION REQUIRED

### DECISION-001: Compliance Endpoints
**Endpoints**:
- POST /api/v1/compliance
- GET /api/v1/compliance/{id}

**Current State**: Return hardcoded NIS2/ZKB compliance data (EVID-014, EVID-015)
**Options**:
1. **Remove**: Delete from router, return 404
2. **Stub**: Return 501 Not Implemented
3. **Warning**: Add `"warning": "synthetic_data_preview"` to response
4. **Implement**: Wire to real compliance engine (out of MVP scope)

**Recommendation**: **Option 2** (501 Not Implemented)
**Effort**: 30 minutes
**Blocking**: NO - but misleading to clients

---

### DECISION-002: Risk Scoring Endpoint
**Endpoint**: POST /api/v1/risk-score

**Current State**: Returns fabricated CVEs and vulnerability data (EVID-016)
**Options**:
1. **Remove**: Delete from router
2. **Stub**: Return 501 Not Implemented
3. **Warning**: Add synthetic data warning
4. **Implement**: Wire to real vulnerability scanner (out of MVP scope)

**Recommendation**: **Option 2** (501 Not Implemented)
**Effort**: 15 minutes
**Blocking**: NO - but misleading to clients

---

### DECISION-003: Vulnerability Endpoints
**Endpoints**:
- GET /api/v1/vulnerabilities
- GET /api/v1/vulnerabilities/{id}

**Current State**: Return hardcoded vulnerability list (EVID-017, EVID-018)
**Options**:
1. **Remove**: Delete from router
2. **Stub**: Return 501 Not Implemented
3. **Warning**: Add synthetic data warning
4. **Implement**: Wire to real vulnerability database (out of MVP scope)

**Recommendation**: **Option 2** (501 Not Implemented)
**Effort**: 30 minutes
**Blocking**: NO - but misleading to clients

---

## IMPLEMENTATION PRIORITY MATRIX

| Gap | Priority | Blocking | Effort | Risk if Unfixed |
|-----|----------|----------|--------|-----------------|
| GAP-001 (404 handling) | P0 | YES | 30min | HIGH - Breaks API contract |
| GAP-002 (Domain validation) | P1 | NO | 2h | MEDIUM - Edge case failures |
| GAP-003 (Param validation) | P1 | NO | 3h | MEDIUM - Invalid input accepted |
| GAP-004 (DB error handling) | P1 | NO | 4h | MEDIUM - Poor failure behavior |
| GAP-005 (OpenAPI examples) | P2 | NO | 6h | LOW - Documentation incomplete |
| GAP-006 (Timeout config) | P2 | NO | 2h | LOW - Operational flexibility |
| GAP-007 (Request correlation) | P2 | NO | 3h | LOW - Harder debugging |
| DECISION-001 (Compliance) | P1 | NO | 30min | MEDIUM - Misleading clients |
| DECISION-002 (Risk) | P1 | NO | 15min | MEDIUM - Misleading clients |
| DECISION-003 (Vulnerabilities) | P1 | NO | 30min | MEDIUM - Misleading clients |

**TOTAL EFFORT**: ~21 hours (all gaps)
**P0 EFFORT**: 30 minutes (blocking only)
**P0+P1 EFFORT**: ~12 hours (production-ready)

---

## RECOMMENDED FIX ORDER

### Sprint 1: Production Blocker (30 minutes)
1. GAP-001: Fix SecurityRatingController 404 handling
2. Deploy to staging
3. Verify fix with integration tests

### Sprint 2: Production Hardening (1 week)
1. GAP-002: Domain validation
2. GAP-003: Parameter validation
3. GAP-004: Database error handling
4. DECISION-001, 002, 003: Stub synthetic endpoints with 501

### Sprint 3: Operational Excellence (1 week)
1. GAP-005: OpenAPI response examples
2. GAP-006: Configurable timeouts
3. GAP-007: Request ID correlation
4. Add monitoring/telemetry

---

## UNTESTED FUNCTIONALITY BACKLOG

These features are routed but untested:

1. **Database Disconnection**: No tests verify 503 behavior
2. **DNS Timeout**: No tests verify timeout handling
3. **TLS Timeout**: No tests verify timeout handling
4. **HTTP Timeout**: No tests verify timeout handling
5. **Invalid Domain Format**: No tests verify 400 response
6. **Malicious Redirects**: No tests verify redirect limit
7. **Large Payloads**: No tests verify content-length limits

**Recommendation**: Add integration test suite for failure scenarios

---

## COMPLETION CHECKLIST

### Before Production Deployment
- [ ] GAP-001 (404 handling) FIXED ✅
- [ ] DECISION-001, 002, 003 RESOLVED (stub or remove)
- [ ] Database disconnection tested
- [ ] Invalid domain format tested
- [ ] OpenAPI spec verified accurate
- [ ] Health check covers all dependencies
- [ ] All P0 gaps resolved

### Post-MVP Enhancements
- [ ] GAP-002, 003, 004 (validation + error handling)
- [ ] GAP-005 (OpenAPI examples)
- [ ] GAP-006, 007 (operational features)
- [ ] Failure scenario test suite
- [ ] Monitoring/telemetry integration

---

**BACKLOG COMPILED**: 2026-02-04 12:00 UTC
**CRITICAL PATH**: 30 minutes to fix P0 bug
**PRODUCTION-READY PATH**: ~12 hours to fix P0+P1 gaps
**FULL BACKLOG EFFORT**: ~21 hours

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
