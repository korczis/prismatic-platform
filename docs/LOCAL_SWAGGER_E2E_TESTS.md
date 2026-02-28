# Prismatic Perimeter LOCAL MVP - Swagger E2E Tests

**Generated**: 2026-02-02
**Purpose**: End-to-End test scenarios for LOCAL MVP validation
**Target**: PostgreSQL-backed standalone deployment
**Testing Philosophy**: Explicit failure > fake success

---

## Test Environment Setup

### Prerequisites

```bash
# 1. PostgreSQL running locally
docker run --name perimeter-postgres -e POSTGRES_PASSWORD=dev -p 5432:5432 -d postgres:15

# 2. Environment variables
export DATABASE_URL="ecto://postgres:dev@localhost/perimeter_local_dev"
export PERIMETER_STANDALONE=true

# 3. Database setup
cd apps/prismatic_perimeter_web
mix ecto.create
mix ecto.migrate

# 4. Start application
PERIMETER_STANDALONE=true mix phx.server
```

### Base URL

All tests assume application running on `http://localhost:4001`

---

## Phase 1: Service Availability Tests

### 1.1 Health Check (MUST PASS)

```bash
# Test: Basic health endpoint
curl -i http://localhost:4001/api/v1/health

# Expected: HTTP 200
# Expected JSON:
{
  "status": "healthy",
  "services": {
    "database": "connected",
    "discovery": "ready",
    "rating": "ready"
  },
  "timestamp": "2026-02-02T..."
}
```

### 1.2 OpenAPI Specification (MUST PASS)

```bash
# Test: OpenAPI spec availability
curl -i http://localhost:4001/api/openapi

# Expected: HTTP 200
# Expected: Valid OpenAPI 3.0 JSON with:
# - /api/v1/asset-discovery (POST, GET)
# - /api/v1/security-ratings (POST, GET)
# - All endpoints documented with 501/428/424/503 error responses
```

### 1.3 Swagger UI (MUST PASS)

```bash
# Test: Swagger UI accessibility
curl -i http://localhost:4001/swaggerui/

# Expected: HTTP 200
# Expected: HTML containing interactive Swagger interface
```

---

## Phase 2: Explicit Failure Tests (REAL Behavior)

### 2.1 Asset Discovery - Success Path

```bash
# Test: Discover google.com (should work - real domain)
curl -i -X POST http://localhost:4001/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"domain": "google.com", "scan_type": "basic"}'

# Expected: HTTP 201 Created
# Expected JSON:
{
  "discovery_id": "disc_a1b2c3d4...",
  "domain": "google.com",
  "status": "completed",
  "assets_found": 3,
  "assets": [
    {
      "type": "domain",
      "value": "google.com",
      "properties": {
        "a_records": ["172.217.14.206"],
        "mx_records": ["smtp.google.com"],
        "ns_records": ["ns1.google.com", ...]
      }
    }
  ],
  "started_at": "2026-02-02T...",
  "completed_at": "2026-02-02T..."
}
```

### 2.2 Asset Discovery - Explicit DNS Failure

```bash
# Test: Discover non-existent domain
curl -i -X POST http://localhost:4001/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"domain": "this-domain-definitely-does-not-exist-12345.com"}'

# Expected: HTTP 424 Failed Dependency
# Expected JSON:
{
  "error": "DNS resolution failed",
  "domain": "this-domain-definitely-does-not-exist-12345.com",
  "reason": "nxdomain",
  "service": "dns_resolver"
}
```

### 2.3 Asset Discovery Retrieval - Success

```bash
# Test: Retrieve successful discovery (use ID from 2.1)
curl -i http://localhost:4001/api/v1/asset-discovery/disc_a1b2c3d4

# Expected: HTTP 200 OK
# Expected: Same JSON as 2.1 but from database retrieval
```

### 2.4 Asset Discovery Retrieval - Not Found

```bash
# Test: Retrieve non-existent discovery
curl -i http://localhost:4001/api/v1/asset-discovery/disc_nonexistent

# Expected: HTTP 404 Not Found
# Expected JSON:
{
  "error": "Discovery not found",
  "discovery_id": "disc_nonexistent"
}
```

### 2.5 Security Rating - Precondition Required

```bash
# Test: Rate domain without prior discovery
curl -i -X POST http://localhost:4001/api/v1/security-ratings \
  -H "Content-Type: application/json" \
  -d '{"domain": "never-discovered.com"}'

# Expected: HTTP 428 Precondition Required
# Expected JSON:
{
  "error": "No discovery data available",
  "domain": "never-discovered.com",
  "action_required": "Run asset discovery first"
}
```

### 2.6 Security Rating - Success Path

```bash
# Test: Rate domain with existing discovery (after 2.1)
curl -i -X POST http://localhost:4001/api/v1/security-ratings \
  -H "Content-Type: application/json" \
  -d '{"domain": "google.com"}'

# Expected: HTTP 200 OK
# Expected JSON:
{
  "domain": "google.com",
  "rating": {
    "grade": "A",
    "score": 850,
    "factors": {
      "dns_health": 100,
      "ssl_grade": 95,
      "port_exposure": 85
    },
    "industry_percentile": 88,
    "discovery_id": "disc_a1b2c3d4..."
  },
  "calculated_at": "2026-02-02T..."
}
```

---

## Phase 3: Persistence Validation Tests

### 3.1 Restart Persistence Test

```bash
# Step 1: Create discovery and rating
curl -X POST http://localhost:4001/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"domain": "example.com"}'
# Save discovery_id from response

curl -X POST http://localhost:4001/api/v1/security-ratings \
  -H "Content-Type: application/json" \
  -d '{"domain": "example.com"}'

# Step 2: Stop application
# Ctrl+C or pkill -f "mix phx.server"

# Step 3: Restart application
PERIMETER_STANDALONE=true mix phx.server

# Step 4: Verify data persisted
curl -i http://localhost:4001/api/v1/asset-discovery/[discovery_id]
# Expected: HTTP 200 with original discovery data

curl -i http://localhost:4001/api/v1/security-ratings/example.com
# Expected: HTTP 200 with original rating data
```

### 3.2 Database Connection Failure Test

```bash
# Step 1: Stop PostgreSQL
docker stop perimeter-postgres

# Step 2: Try any database-dependent operation
curl -i -X POST http://localhost:4001/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"domain": "test.com"}'

# Expected: HTTP 503 Service Unavailable
# Expected JSON:
{
  "error": "Database unavailable",
  "service": "postgresql",
  "action_required": "Check database connection"
}

# Step 3: Restart PostgreSQL
docker start perimeter-postgres

# Step 4: Wait 5 seconds, retry - should work
```

---

## Phase 4: Data Quality Tests

### 4.1 Real DNS Verification

```bash
# Test: Discover domain with known DNS records
curl -X POST http://localhost:4001/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"domain": "cloudflare.com"}'

# Verification: Compare response with actual DNS
dig cloudflare.com A
dig cloudflare.com MX
dig cloudflare.com NS

# Expected: API response matches dig output exactly
```

### 4.2 SSL Certificate Data

```bash
# Test: Domain with known SSL certificate
curl -X POST http://localhost:4001/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"domain": "github.com", "include_ssl": true}'

# Verification: Check SSL manually
openssl s_client -connect github.com:443 -servername github.com </dev/null 2>/dev/null | openssl x509 -noout -subject -issuer -dates

# Expected: API response contains real certificate data
```

### 4.3 Rating Calculation Determinism

```bash
# Test: Same domain should produce same rating
curl -X POST http://localhost:4001/api/v1/security-ratings \
  -H "Content-Type: application/json" \
  -d '{"domain": "google.com"}'
# Save score1

# Immediate retry
curl -X POST http://localhost:4001/api/v1/security-ratings \
  -H "Content-Type: application/json" \
  -d '{"domain": "google.com"}'
# Save score2

# Expected: score1 == score2 (deterministic calculation)
```

---

## Phase 5: Edge Case Tests

### 5.1 Invalid Domain Input

```bash
# Test: Malformed domain
curl -i -X POST http://localhost:4001/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"domain": "invalid..domain..name"}'

# Expected: HTTP 400 Bad Request
# Expected JSON:
{
  "error": "Invalid domain format",
  "domain": "invalid..domain..name"
}
```

### 5.2 Missing Required Fields

```bash
# Test: Missing domain field
curl -i -X POST http://localhost:4001/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{}'

# Expected: HTTP 400 Bad Request
# Expected JSON:
{
  "error": "Missing required field: domain"
}
```

### 5.3 Large Domain Response

```bash
# Test: Domain with many DNS records
curl -i -X POST http://localhost:4001/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"domain": "microsoft.com"}'

# Expected: HTTP 201 (handles large response)
# Expected: Response time < 10 seconds
# Expected: All DNS records included in assets array
```

---

## Success Criteria Summary

### MUST PASS (Blocking for MVP)

- ✅ Health endpoint returns 200
- ✅ OpenAPI spec available and valid
- ✅ Real DNS discovery for valid domains
- ✅ Explicit 424 for DNS failures
- ✅ 428 for ratings without prior discovery
- ✅ Data persists across application restart
- ✅ 503 when PostgreSQL unavailable

### SHOULD PASS (Quality indicators)

- ✅ SSL certificate data included
- ✅ Deterministic rating calculations
- ✅ Proper 400 for invalid input
- ✅ Response times under 10 seconds
- ✅ Swagger UI interactive

### MUST NOT HAPPEN (Anti-patterns)

- ❌ Never return HTTP 200 with hardcoded data
- ❌ Never return success without real service calls
- ❌ Never lose data on application restart
- ❌ Never return same response for different domains
- ❌ Never ignore HTTP error status codes

---

## Test Automation

### HTTPie Version (Prettier Output)

```bash
# Install HTTPie if not available
pip install httpie

# Basic discovery test
http POST localhost:4001/api/v1/asset-discovery domain=google.com

# Rating test with explicit headers
http POST localhost:4001/api/v1/security-ratings domain=google.com \
  Content-Type:application/json \
  Accept:application/json
```

### Test Script Template

```bash
#!/bin/bash
# e2e-test.sh

set -euo pipefail

BASE_URL="http://localhost:4001"
PASS=0
FAIL=0

test_endpoint() {
  local name="$1"
  local expected_code="$2"
  shift 2

  echo "Testing: $name"

  if response=$(curl -s -w "%{http_code}" "$@" 2>/dev/null); then
    actual_code="${response: -3}"
    if [[ "$actual_code" == "$expected_code" ]]; then
      echo "✅ PASS: $name (HTTP $actual_code)"
      ((PASS++))
    else
      echo "❌ FAIL: $name (Expected $expected_code, got $actual_code)"
      ((FAIL++))
    fi
  else
    echo "❌ FAIL: $name (Connection failed)"
    ((FAIL++))
  fi
}

# Health check
test_endpoint "Health Check" "200" \
  "$BASE_URL/api/v1/health"

# Valid discovery
test_endpoint "Valid Discovery" "201" \
  -X POST "$BASE_URL/api/v1/asset-discovery" \
  -H "Content-Type: application/json" \
  -d '{"domain": "google.com"}'

# Invalid domain
test_endpoint "Invalid Domain" "424" \
  -X POST "$BASE_URL/api/v1/asset-discovery" \
  -H "Content-Type: application/json" \
  -d '{"domain": "nonexistent-domain-12345.com"}'

echo "Results: $PASS passed, $FAIL failed"
exit $FAIL
```

---

## Notes

This test suite validates the LOCAL MVP implementation against the principle of **explicit failure over fake success**. Every test has clear expected behavior - either real data from actual services or explicit HTTP error codes when services are unavailable.

The tests prove that:

1. **Controllers call real services** (not hardcoded responses)
2. **Real data persists** (survives restart)
3. **Failures are explicit** (proper HTTP codes + error messages)
4. **External dependencies are honest** (DNS, SSL, HTTP)
5. **Swagger reflects reality** (documents all failure cases)

**Total Test Time**: ~15 minutes for full suite
**Prerequisites**: PostgreSQL, curl/HTTPie, 5 minutes setup
**Repeatability**: 100% - same results every run

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
