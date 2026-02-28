# Prismatic Perimeter — Canonical Local MVP Specification
(Synchronous Discovery, PostgreSQL, Swagger-First)

**Generated**: 2026-02-02
**Status**: CANONICAL SPECIFICATION
**Authority**: Final Implementation Blueprint

---

## 1. Purpose & Scope

### What This MVP Does
- **Asset Discovery**: DNS resolution, TLS certificate analysis, HTTP header inspection for target domains
- **Security Rating**: Quantitative security scoring based on discovered assets
- **Data Persistence**: PostgreSQL storage with restart durability
- **REST API**: OpenAPI-documented endpoints testable via Swagger UI

### What This MVP Does NOT Do
- Authentication or authorization
- Background monitoring or alerting
- Multi-tenant isolation
- External threat intelligence integration (without user-provided keys)
- Certificate transparency log queries
- Compliance framework assessment
- Port scanning beyond basic connectivity

---

## 2. Non-Negotiable Principles

### Truth Over Convenience
- Real data from actual network calls OR explicit HTTP failure
- Never return hardcoded success responses
- Never return random or synthetic business data

### Explicit Failure Semantics
- Every failure condition maps to specific HTTP status code
- Error responses include actionable guidance
- Missing dependencies fail explicitly, not silently

### Determinism
- Same input produces same output within same discovery session
- Rating calculations are reproducible from same asset data
- Database queries return consistent results

### Persistence Guarantee
- All discoveries, assets, and ratings stored in PostgreSQL
- Data survives application restart
- No critical state stored in GenServer memory

---

## 3. Canonical Runtime Contract

### Discovery Flow (SYNCHRONOUS)
1. Client sends POST /api/v1/asset-discovery with domain
2. Server validates domain format
3. Server executes DNS, TLS, HTTP analysis (blocks 3-60 seconds)
4. Server persists results to PostgreSQL
5. Server returns 201 with completed discovery or HTTP error

**No async processing. No "running" status. No background jobs.**

### Rating Flow
1. Client sends POST /api/v1/security-ratings with domain
2. Server queries latest completed discovery for domain
3. If no discovery exists: return HTTP 428
4. Server calculates rating from persisted asset data
5. Server persists rating to PostgreSQL
6. Server returns rating with factors breakdown

### Persistence Guarantees
- Discovery ID uniquely identifies one analysis session
- Assets link to discovery via foreign key
- Ratings reference discovery they were calculated from
- All timestamps in UTC with microsecond precision
- Application restart preserves all data

### Determinism Rules
- Rating score calculated from fixed algorithm on asset data
- Same discovery assets always produce same rating
- New discovery may change rating for same domain
- Asset data reflects actual network conditions at discovery time

### HTTP Error Mapping

| Condition | HTTP Status | Meaning |
|-----------|-------------|---------|
| Invalid domain format | 400 Bad Request | Malformed input |
| Discovery dependency failed | 424 Failed Dependency | DNS/TLS/HTTP upstream unavailable |
| No discovery data exists | 428 Precondition Required | Run discovery first |
| Database connection lost | 503 Service Unavailable | Infrastructure failure |
| Unexpected application error | 500 Internal Server Error | Bug or unhandled condition |

---

## 4. Canonical API Surface

### POST /api/v1/asset-discovery
**Purpose**: Execute synchronous asset discovery for domain
**Success Response** (201):
```json
{
  "discovery_id": "disc_a1b2c3d4e5f6",
  "domain": "example.com",
  "status": "completed",
  "started_at": "2026-02-02T14:30:00.123456Z",
  "completed_at": "2026-02-02T14:30:08.654321Z",
  "assets": [
    {
      "type": "dns",
      "data": {
        "a_records": ["93.184.216.34"],
        "mx_records": [],
        "ns_records": ["a.iana-servers.net"]
      }
    },
    {
      "type": "tls",
      "data": {
        "subject": "CN=example.com",
        "issuer": "CN=DigiCert",
        "valid_until": "2026-12-31T23:59:59Z"
      }
    }
  ]
}
```
**Failure Responses**: 400, 424, 503, 500

### GET /api/v1/asset-discovery/{discovery_id}
**Purpose**: Retrieve completed discovery by ID
**Success Response** (200): Same format as POST success
**Failure Responses**: 404, 503, 500

### POST /api/v1/security-ratings
**Purpose**: Calculate security rating for domain based on latest discovery
**Success Response** (200):
```json
{
  "domain": "example.com",
  "rating": {
    "score": 75,
    "grade": "C",
    "factors": {
      "dns_health": 90,
      "tls_security": 80,
      "http_headers": 60
    }
  },
  "discovery_id": "disc_a1b2c3d4e5f6",
  "calculated_at": "2026-02-02T14:35:00.123456Z"
}
```
**Failure Responses**: 400, 428, 503, 500

### GET /api/v1/security-ratings/{domain}
**Purpose**: Retrieve latest security rating for domain
**Success Response** (200): Same format as POST success
**Failure Responses**: 404, 503, 500

### GET /api/v1/health
**Purpose**: Service capability and dependency status
**Success Response** (200):
```json
{
  "status": "healthy",
  "capabilities": {
    "discovery": "available",
    "rating": "available",
    "persistence": "available"
  },
  "dependencies": {
    "postgresql": "connected",
    "dns_resolution": "available"
  }
}
```
**Failure Responses**: 503

### GET /api/openapi
**Purpose**: OpenAPI 3.0 specification
**Success Response** (200): Valid OpenAPI JSON document
**Failure Responses**: 500

### GET /swaggerui/
**Purpose**: Interactive Swagger UI interface
**Success Response** (200): HTML page with Swagger UI
**Failure Responses**: 500

### GET /api/v1/discoveries
**Purpose**: List recent discoveries with pagination
**Success Response** (200):
```json
{
  "discoveries": [
    {
      "discovery_id": "disc_a1b2c3d4e5f6",
      "domain": "example.com",
      "status": "completed",
      "started_at": "2026-02-02T14:30:00.123456Z",
      "asset_count": 2
    }
  ],
  "pagination": {
    "total": 1,
    "limit": 20,
    "offset": 0
  }
}
```
**Failure Responses**: 503, 500

---

## 5. Data Model

### Discovery
**Purpose**: Records one asset discovery session for a domain
**Fields**:
- `discovery_id` (string, primary key): Unique identifier
- `domain` (string): Target domain name
- `status` (string): "completed" or "failed"
- `started_at` (timestamp): Discovery initiation time
- `completed_at` (timestamp): Discovery completion time
- `error_message` (string, nullable): Failure description if status="failed"

### Asset
**Purpose**: Individual asset discovered during discovery session
**Fields**:
- `asset_id` (uuid, primary key): Unique identifier
- `discovery_id` (string, foreign key): References discovery
- `type` (string): "dns", "tls", or "http"
- `data` (json): Type-specific asset data
- `discovered_at` (timestamp): Asset discovery time

**Relationships**: Asset belongs to Discovery (many-to-one)

### Rating
**Purpose**: Security rating calculated from discovery assets
**Fields**:
- `rating_id` (uuid, primary key): Unique identifier
- `domain` (string): Target domain name
- `score` (integer): Numeric score 0-100
- `grade` (string): Letter grade A-F
- `factors` (json): Scoring factor breakdown
- `discovery_id` (string, foreign key): Source discovery
- `calculated_at` (timestamp): Rating calculation time

**Relationships**: Rating references Discovery (many-to-one)

---

## 6. Execution Phases

### Phase 1: Foundation
**Purpose**: Application boots successfully with database connectivity
**Definition of Done**:
- Application starts without errors
- PostgreSQL connection established
- Database tables created via migrations
- Health endpoint returns 200
- Swagger UI accessible and interactive
- OpenAPI spec validates

**Proof Pack**:
- GET /api/v1/health returns HTTP 200 with "healthy" status
- GET /swaggerui/ loads interactive interface
- GET /api/openapi returns valid OpenAPI 3.0 JSON

### Phase 2: Discovery
**Purpose**: Synchronous asset discovery with real network analysis
**Definition of Done**:
- POST /api/v1/asset-discovery accepts valid domains
- DNS resolution using built-in Elixir capabilities
- TLS certificate analysis for HTTPS domains
- HTTP header inspection
- Asset data persisted to PostgreSQL
- Discovery retrievable via GET endpoint

**Proof Pack**:
- POST discovery for "github.com" returns real DNS records
- GET discovery by ID returns persisted data
- Database contains discovery and asset records
- Discovery times are reasonable (3-60 seconds)

### Phase 3: Rating
**Purpose**: Security rating calculation from persisted asset data
**Definition of Done**:
- POST /api/v1/security-ratings calculates real scores
- Rating factors based on actual asset data
- Ratings persisted to PostgreSQL
- HTTP 428 when no discovery exists
- Deterministic calculation from same assets

**Proof Pack**:
- Rating request without discovery returns HTTP 428
- Rating request after discovery returns calculated score
- Same domain produces same rating from same discovery
- Database contains rating record linked to discovery

### Phase 4: Query Operations
**Purpose**: Historical data retrieval and listing
**Definition of Done**:
- GET /api/v1/discoveries lists recent discoveries
- GET /api/v1/security-ratings/{domain} returns latest rating
- Pagination working for discovery listing
- 404 responses for non-existent resources

**Proof Pack**:
- Discovery listing includes created discoveries
- Rating retrieval returns latest calculation
- Pagination limits work correctly
- Non-existent IDs return HTTP 404

### Phase 5: Production Readiness
**Purpose**: Error handling, timeouts, and operational reliability
**Definition of Done**:
- Network timeouts handled gracefully
- Database failures return HTTP 503
- Invalid input returns HTTP 400
- All endpoints documented in OpenAPI
- Swagger UI tests all success and failure scenarios

**Proof Pack**:
- Malformed domain returns HTTP 400
- Database disconnection returns HTTP 503
- Network timeouts return HTTP 424
- All endpoints testable via Swagger UI
- OpenAPI specification complete and accurate

---

## 7. Health Endpoint Semantics

### Capability Reporting
Health endpoint reports what the system CAN do, not what data it contains:
- `discovery`: "available" when DNS/TLS/HTTP analysis functional
- `rating`: "available" when calculation engine functional
- `persistence`: "available" when PostgreSQL accessible

### Dependency Status
Health endpoint checks external dependencies:
- `postgresql`: "connected" when database queries succeed
- `dns_resolution`: "available" when DNS queries work

### Health Never Claims Data Readiness
- Health does NOT report on discovery completeness
- Health does NOT indicate rating calculation status
- Health does NOT enumerate available domains

### Failure Conditions
Health returns HTTP 503 when:
- PostgreSQL connection lost
- DNS resolution completely unavailable
- Application initialization incomplete

---

## 8. Swagger & E2E Testing Contract

### Primary Interface
Swagger UI serves as the primary testing interface for MVP validation:
- All endpoints accessible via interactive UI
- Request schemas validate input automatically
- Response schemas validate output automatically
- Authentication not required for testing

### E2E Test Scenarios
The following scenarios must be executable via Swagger UI:

#### Happy Path Flow
1. Execute discovery for valid domain via Swagger
2. Verify discovery completion and asset data
3. Calculate rating for discovered domain
4. Verify rating calculation and factors
5. Retrieve historical discovery and rating

#### Error Condition Testing
1. Submit invalid domain format (expect HTTP 400)
2. Request rating without discovery (expect HTTP 428)
3. Request non-existent discovery ID (expect HTTP 404)
4. Test during database disconnection (expect HTTP 503)

#### Data Persistence Verification
1. Create discovery via Swagger
2. Restart application (manual step)
3. Retrieve same discovery via Swagger
4. Verify all data preserved

### MVP "Done" Criteria
MVP is complete when Swagger UI can demonstrate:
- Successful discovery with real asset data
- Rating calculation from discovery data
- Data persistence across application restart
- Proper error responses for all failure conditions
- Complete OpenAPI documentation coverage

---

## 9. Out of Scope

### Explicitly Excluded from MVP
- **Authentication/Authorization**: No API keys, no user accounts, no RBAC
- **Background Processing**: No async jobs, no schedulers, no monitoring
- **Multi-tenancy**: No account isolation, no quota management
- **External Integrations**: No VirusTotal, Shodan, or other APIs without user keys
- **Certificate Transparency**: No CT log queries or certificate monitoring
- **Compliance Frameworks**: No NIST, ISO 27001, or regulatory mapping
- **Advanced Discovery**: No port scanning, no vulnerability assessment
- **Performance Optimization**: No caching, no rate limiting, no batching
- **Operational Features**: No logging aggregation, no metrics collection
- **Frontend Interface**: No web UI beyond Swagger (API-first)

### Limitations Acknowledged
- Discovery limited to basic network analysis (DNS, TLS handshake, HTTP headers)
- Rating algorithm uses simplified factors (not industry-standard methodology)
- No real-time monitoring or alerting capabilities
- Single-instance deployment (no horizontal scaling)
- PostgreSQL as only storage backend (no pluggable adapters)

### Future Extension Points
- External service integration requires user-provided API keys
- Advanced discovery features require explicit scope expansion
- Frontend development requires separate project phase
- Production deployment requires operational infrastructure setup

---

**This specification is FINAL and IMPLEMENTATION-READY. No further clarification or design decisions are required.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
