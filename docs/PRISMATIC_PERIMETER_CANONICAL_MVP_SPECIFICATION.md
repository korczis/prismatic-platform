# Prismatic Perimeter — Canonical Local MVP Specification (Synchronous Discovery, PostgreSQL, Swagger-First)

**Version**: 1.0.0 Final
**Date**: 2026-02-02
**Status**: Locked Specification for Implementation

---

## 1. Purpose & Scope

### Purpose
Prismatic Perimeter provides External Attack Surface Management (EASM) capabilities as a local REST API service. The MVP delivers security ratings (A-F grades), asset discovery, and risk assessment for external domains through a synchronous HTTP API with PostgreSQL persistence.

### What This MVP Does
- Discovers external assets (domains, subdomains, IPs, DNS records) for any given domain
- Calculates security ratings (A-F grades with 300-900 scores) based on discovered assets
- Persists all discoveries and ratings in PostgreSQL for historical tracking
- Provides synchronous REST API endpoints with deterministic responses
- Returns real discovery data or explicit failures (never fake success)

### What This MVP Does NOT Do
- Authentication/authorization (open API for local testing)
- Real-time monitoring or webhooks
- Active vulnerability scanning or port scanning
- Certificate discovery via CT logs
- Cloud resource discovery (AWS/Azure/GCP)
- Compliance assessments (NIS2/ZKB)
- Threat intelligence correlation
- Multi-tenant isolation
- Background jobs or async processing

---

## 2. Non-Negotiable Principles

### P1: No Mock Data
Every response contains real discovered data or an explicit error. No placeholder values, no fake success responses, no synthetic data generation.

### P2: Explicit Failure
When discovery fails, the API returns HTTP error codes with detailed error messages. Partial failures are communicated with partial data and error details.

### P3: Determinism
Same input produces same output within the same time window. Discovery results are cacheable for 1 hour. Security ratings are recalculated on each request using current data.

### P4: Persistence
All discoveries and ratings are persisted to PostgreSQL with timestamps. Data survives application restarts. Historical data is queryable.

### P5: Synchronous Execution
All operations complete within the HTTP request/response cycle. No background jobs, no polling, no webhooks. Client waits for completion.

---

## 3. Canonical Runtime Contract

### 3.1 Discovery Flow

```
POST /api/v1/asset-discovery
    → DNS resolution begins
    → Subdomain enumeration (if depth > shallow)
    → All DNS record types collected (A, AAAA, MX, TXT, NS, SOA)
    → DNSSEC status checked
    → Risk indicators calculated
    → Results persisted to PostgreSQL
    → Complete response returned (or error)
```

**Execution Time**: 5-60 seconds depending on depth
**Timeout**: 60 seconds hard limit
**Success**: Returns discovered assets with metadata
**Failure**: Returns HTTP error with reason

### 3.2 Rating Flow

```
POST /api/v1/security-ratings
    → Check for existing discovery data
    → If no data: trigger discovery first
    → Calculate scores across 7 categories
    → Weight and aggregate to final score
    → Map score to grade (A-F)
    → Persist rating to PostgreSQL
    → Return complete rating
```

**Execution Time**: 1-5 seconds (or +discovery time if needed)
**Success**: Returns grade, score, breakdown
**Failure**: Returns HTTP error with reason

### 3.3 Persistence Contract

**Discovery Records**:
- Unique by domain + timestamp
- Immutable once created
- Contains: domain, discovered_at, depth, assets (JSONB), metadata
- Indexed on: domain, discovered_at

**Rating Records**:
- Unique by domain + calculated_at
- References discovery record
- Contains: domain, grade, score, breakdown (JSONB), calculated_at
- Indexed on: domain, calculated_at, grade

### 3.4 Determinism Rules

- Discovery results cached for 1 hour (by domain + depth)
- Subsequent requests within cache window return same discovery data
- Ratings always recalculated using latest logic but same input data
- Cache invalidated on new discovery request

### 3.5 HTTP Error Table

| Condition | HTTP Status | Error Response |
|-----------|-------------|----------------|
| Invalid domain format | 400 | `{"error": "invalid_domain", "message": "Domain format invalid"}` |
| DNS resolution failure | 404 | `{"error": "dns_not_found", "message": "Domain does not resolve"}` |
| Discovery timeout | 504 | `{"error": "discovery_timeout", "message": "Discovery exceeded 60s limit"}` |
| Database unavailable | 503 | `{"error": "database_unavailable", "message": "PostgreSQL connection failed"}` |
| Internal error | 500 | `{"error": "internal_error", "message": "Unexpected error occurred"}` |
| Resource not found | 404 | `{"error": "not_found", "message": "No discovery data for domain"}` |

---

## 4. Canonical API Surface

### 4.1 Health Check
**Method**: GET
**Path**: `/health`
**Purpose**: Service health verification
**Response**: `{"status": "healthy", "database": "connected", "version": "1.0.0"}`

### 4.2 Asset Discovery
**Method**: POST
**Path**: `/api/v1/asset-discovery`
**Purpose**: Discover external assets for a domain
**Request Body**:
```json
{
  "domain": "example.com",
  "depth": "standard"  // shallow|standard|deep
}
```
**Success Response** (200):
```json
{
  "discovery_id": "disc_abc123",
  "domain": "example.com",
  "discovered_at": "2026-02-02T10:30:00Z",
  "depth": "standard",
  "assets": {
    "domains": ["example.com"],
    "subdomains": ["www.example.com", "mail.example.com"],
    "ips": ["192.0.2.1", "2001:db8::1"],
    "dns_records": {
      "a": ["192.0.2.1"],
      "aaaa": ["2001:db8::1"],
      "mx": [{"priority": 10, "value": "mail.example.com"}],
      "txt": ["v=spf1 include:_spf.google.com ~all"],
      "ns": ["ns1.example.com", "ns2.example.com"],
      "soa": {"primary": "ns1.example.com", "email": "admin.example.com"}
    }
  },
  "metadata": {
    "dnssec_enabled": true,
    "discovery_duration_ms": 3500,
    "record_count": 15
  }
}
```

### 4.3 Get Discovery
**Method**: GET
**Path**: `/api/v1/asset-discovery/{discovery_id}`
**Purpose**: Retrieve specific discovery by ID
**Success Response**: Same as discovery creation

### 4.4 List Assets
**Method**: GET
**Path**: `/api/v1/assets?domain={domain}`
**Purpose**: List discovered assets for a domain
**Success Response** (200):
```json
{
  "domain": "example.com",
  "discoveries": [
    {
      "discovery_id": "disc_abc123",
      "discovered_at": "2026-02-02T10:30:00Z",
      "asset_count": 15
    }
  ]
}
```

### 4.5 Create Security Rating
**Method**: POST
**Path**: `/api/v1/security-ratings`
**Purpose**: Calculate security rating for a domain
**Request Body**:
```json
{
  "domain": "example.com"
}
```
**Success Response** (200):
```json
{
  "rating_id": "rate_xyz789",
  "domain": "example.com",
  "grade": "B",
  "score": 780,
  "calculated_at": "2026-02-02T10:35:00Z",
  "breakdown": {
    "network_security": 750,
    "dns_health": 800,
    "email_security": 700,
    "ssl_tls": 850,
    "infrastructure": 800,
    "configuration": 750,
    "exposure": 790
  },
  "risk_indicators": [
    {
      "type": "missing_dmarc",
      "severity": "medium",
      "impact": -50
    }
  ]
}
```

### 4.6 Get Security Rating
**Method**: GET
**Path**: `/api/v1/security-ratings/{domain}`
**Purpose**: Get latest security rating for a domain
**Success Response**: Same as rating creation

### 4.7 OpenAPI Specification
**Method**: GET
**Path**: `/api/perimeter/openapi.json`
**Purpose**: OpenAPI 3.0 specification
**Response**: Complete OpenAPI JSON spec

### 4.8 Swagger UI
**Method**: GET
**Path**: `/api/perimeter/swagger`
**Purpose**: Interactive API documentation
**Response**: HTML page with Swagger UI

---

## 5. Data Model (Conceptual)

### Discovery Entity
- **discovery_id**: Unique identifier (UUID)
- **domain**: Target domain (string, indexed)
- **discovered_at**: Timestamp (UTC)
- **depth**: Discovery depth (enum: shallow|standard|deep)
- **assets**: Discovered assets (JSONB)
- **metadata**: Discovery metadata (JSONB)
- **created_at**: Record creation time

### Security Rating Entity
- **rating_id**: Unique identifier (UUID)
- **domain**: Rated domain (string, indexed)
- **discovery_id**: Reference to discovery (FK)
- **grade**: Letter grade (enum: A|B|C|D|F)
- **score**: Numeric score (integer: 300-900)
- **breakdown**: Category scores (JSONB)
- **risk_indicators**: Identified risks (JSONB)
- **calculated_at**: Calculation timestamp
- **created_at**: Record creation time

### Relationships
- One domain can have many discoveries (time series)
- One discovery can have many ratings (recalculation)
- Latest discovery is used for current rating

---

## 6. Execution Phases

### Phase 1: Foundation (Definition of Done + Proof Pack)
**Deliverables**:
- Phoenix app boots on port 4002
- PostgreSQL schema migrated
- Health endpoint returns 200
- Swagger UI accessible

**Definition of Done**:
- `mix phx.server` starts without errors
- `curl http://localhost:4002/health` returns `{"status": "healthy"}`
- PostgreSQL tables created via migration
- Swagger UI loads at `/api/perimeter/swagger`

**Proof Pack**:
- Screenshot of health endpoint response
- Database schema via `\d discoveries` and `\d security_ratings`
- Swagger UI screenshot showing all endpoints

### Phase 2: Discovery Implementation (Definition of Done + Proof Pack)
**Deliverables**:
- POST /api/v1/asset-discovery works
- Real DNS resolution occurs
- Results persisted to database
- Error cases handled

**Definition of Done**:
- Discovery of valid domain returns real DNS data
- Discovery of invalid domain returns 404
- Database contains discovery records
- Swagger UI can execute discovery

**Proof Pack**:
- Successful discovery response for "google.com"
- Database query showing persisted discovery
- Failed discovery response for "invalid.domain"
- Network trace showing actual DNS queries

### Phase 3: Rating Calculation (Definition of Done + Proof Pack)
**Deliverables**:
- POST /api/v1/security-ratings works
- Scores calculated from discovery data
- Grades assigned correctly
- Ratings persisted

**Definition of Done**:
- Rating request triggers discovery if needed
- Score breakdown shows all 7 categories
- Grade matches score range (A=850-900, etc.)
- Database contains rating records

**Proof Pack**:
- Rating response showing B grade for test domain
- Database query showing rating with breakdown
- Different grades for different domains
- Rating using existing discovery data

### Phase 4: Query Operations (Definition of Done + Proof Pack)
**Deliverables**:
- GET endpoints functional
- List operations work
- Historical data queryable

**Definition of Done**:
- Can retrieve discovery by ID
- Can get latest rating by domain
- Can list all discoveries for domain
- All GET operations in Swagger work

**Proof Pack**:
- GET discovery by ID response
- GET rating by domain response
- List of discoveries for domain with multiple entries
- Swagger UI executing all GET operations

### Phase 5: Production Readiness (Definition of Done + Proof Pack)
**Deliverables**:
- All error cases handled
- Timeouts enforced
- Database connections pooled
- Comprehensive Swagger tests

**Definition of Done**:
- 60-second timeout enforced on discovery
- Database connection errors return 503
- All endpoints documented in OpenAPI spec
- Swagger UI can test all success and error paths

**Proof Pack**:
- Timeout error after 60 seconds
- 503 response with database stopped
- Complete OpenAPI spec JSON
- Swagger test collection with 20+ test cases

---

## 7. Health Endpoint Semantics

The `/health` endpoint reports service capability, not data state.

**Healthy Response**:
```json
{
  "status": "healthy",
  "database": "connected",
  "version": "1.0.0",
  "capabilities": {
    "discovery": true,
    "rating": true,
    "persistence": true
  }
}
```

**Degraded Response** (503):
```json
{
  "status": "degraded",
  "database": "disconnected",
  "version": "1.0.0",
  "capabilities": {
    "discovery": false,
    "rating": false,
    "persistence": false
  }
}
```

**Health Check Rules**:
- Database connection required for "healthy" status
- No data assertions (never claims "we have data for X")
- Capability reporting only
- Fast response (<100ms)

---

## 8. Swagger & E2E Testing Contract

### Primary Interface
Swagger UI is the primary interface for testing the MVP. All functionality must be testable through Swagger UI without any additional tools.

### Test Scenarios via Swagger

**Scenario 1: Happy Path Discovery**
1. POST /api/v1/asset-discovery with domain "github.com"
2. Verify response contains real subdomains
3. Copy discovery_id from response
4. GET /api/v1/asset-discovery/{discovery_id}
5. Verify same data returned

**Scenario 2: Happy Path Rating**
1. POST /api/v1/security-ratings with domain "github.com"
2. Verify grade is A or B
3. Verify score is 750-900
4. Verify breakdown has all 7 categories
5. GET /api/v1/security-ratings/github.com
6. Verify same rating returned

**Scenario 3: Invalid Domain**
1. POST /api/v1/asset-discovery with domain "not-a-real-domain-xyz"
2. Verify 404 response
3. Verify error message mentions DNS

**Scenario 4: Discovery Then Rating**
1. POST /api/v1/asset-discovery with new domain
2. Wait for completion
3. POST /api/v1/security-ratings with same domain
4. Verify rating uses discovery data
5. Verify no duplicate discovery triggered

**Scenario 5: List Operations**
1. Perform 3 discoveries for same domain at different depths
2. GET /api/v1/assets?domain={domain}
3. Verify 3 discoveries listed
4. Verify timestamps are different

### What Proves "Done"
- All 5 scenarios pass via Swagger UI
- No manual database queries needed
- No command-line tools needed
- No code modifications needed
- Swagger UI is sufficient for all testing

---

## 9. Out of Scope

The following are explicitly excluded from the MVP:

### Security Features
- Authentication/authorization mechanisms
- API rate limiting
- Request signing or API keys
- IP allowlisting

### Discovery Features
- Active port scanning
- Service fingerprinting
- Certificate transparency log queries
- OSINT source integration
- Vulnerability scanning

### Advanced Features
- WebSocket real-time updates
- Webhook notifications
- Scheduled/recurring discoveries
- Background job processing
- Email alerts

### Compliance Features
- NIS2 assessment
- ZKB compliance checking
- Regulatory reporting
- Audit logging

### Infrastructure Features
- Multi-region support
- Horizontal scaling
- Redis caching
- CDN integration
- Metrics/monitoring endpoints

### Data Features
- Data export (CSV/PDF)
- Bulk operations
- Data retention policies
- GDPR compliance
- Soft deletes

These features may be added in future versions but are NOT part of the MVP deliverable.

---

**End of Specification**

This document represents the complete and final specification for the Prismatic Perimeter Local MVP. Implementation should follow this specification exactly, with no deviations or additions beyond what is explicitly defined here.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
