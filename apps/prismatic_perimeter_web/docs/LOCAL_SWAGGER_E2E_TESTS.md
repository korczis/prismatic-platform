# LOCAL SWAGGER E2E TESTS

**Purpose**: Verify Prismatic Perimeter API behaves truthfully per MVP Runtime Contract
**Requirement**: Real responses or explicit failures, never fake success

## MVP Runtime Contract

**Synchronous Discovery**: POST /asset-discovery blocks until discovery completes or fails (max 30s timeout). No "running" status exists. Response contains either completed data or error.

**Error Code Mapping**:
| Code | Meaning | When Returned |
|------|---------|---------------|
| 400 | Bad Request | Malformed input, invalid domain format |
| 404 | Not Found | Resource doesn't exist (GET only) |
| 428 | Precondition Required | No discovery data exists for requested operation |
| 424 | Failed Dependency | Discovery failed due to target unreachability |
| 501 | Not Implemented | Feature not yet available |
| 503 | Service Unavailable | System not ready, DB unavailable |
| 500 | Internal Server Error | Unexpected failure |

**Persistence Guarantees**: All data stored in PostgreSQL. Data survives application restart. No in-memory state for primary data.

**Determinism Rules**: Same domain input produces identical discovery attempt. Ratings computed deterministically from discovery data. No randomization in core logic.

## Prerequisites

```bash
# Start PostgreSQL
postgres -D /usr/local/var/postgres

# Create database
createdb prismatic_perimeter_dev

# Run migrations (after Phase 3)
cd apps/prismatic_perimeter_web
mix ecto.migrate

# Start server on port 4001
PORT=4001 iex -S mix phx.server
# Should see: "Running PrismaticPerimeterWeb.Endpoint at http://localhost:4001"
```

## Test 1: Health Check (Should Work Immediately)

```bash
# Basic health
curl -i http://localhost:4001/api/v1/health

# Expected: 200 OK
# Response:
{
  "status": "healthy",
  "timestamp": "2026-02-02T10:00:00Z"
}
```

## Test 2: OpenAPI Spec Access

```bash
# Get OpenAPI JSON
curl http://localhost:4001/api/openapi

# Expected: 200 OK with full OpenAPI 3.0 spec

# Access Swagger UI
open http://localhost:4001/api/swaggerui

# Expected: Interactive Swagger UI loads
```

## Test 3: Asset Discovery - Before Implementation (Phase 1)

```bash
# Attempt discovery (Phase 1 - should fail honestly)
curl -i -X POST http://localhost:4001/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"target": "example.com"}'

# PHASE 1 Expected: 501 Not Implemented
{
  "error": "Not Implemented",
  "message": "Asset discovery not yet available"
}

# NOT ACCEPTABLE: 201 Created with fake discovery_id
```

## Test 4: Asset Discovery - After Phase 2 (SYNCHRONOUS)

```bash
# Start real SYNCHRONOUS discovery (blocks until complete)
time curl -i -X POST http://localhost:4001/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"target": "google.com"}'

# Expected: 201 Created after 3-10 seconds (NOT immediate)
{
  "discovery_id": "550e8400-e29b-41d4-a716-446655440000",
  "status": "completed",  # NEVER "running"
  "target": "google.com",
  "assets": [
    {
      "type": "dns_record",
      "value": "172.217.16.142",
      "metadata": {"record_type": "A"}
    },
    {
      "type": "tls_cert",
      "value": "CN=*.google.com",
      "metadata": {"issuer": "GTS CA 1P5", "expires": "2026-04-01"}
    }
  ],
  "started_at": "2026-02-02T10:00:00Z",
  "completed_at": "2026-02-02T10:00:05Z"
}

# Check retrieval by ID
curl -i http://localhost:4001/api/v1/asset-discovery/550e8400-e29b-41d4-a716-446655440000

# Expected: 200 OK with SAME data (from PostgreSQL)
{
  "discovery_id": "550e8400-e29b-41d4-a716-446655440000",
  "target": "google.com",
  "status": "completed",
  "assets": [...same as above...]
}

# Check non-existent discovery
curl -i http://localhost:4001/api/v1/asset-discovery/fake-id-12345

# Expected: 404 Not Found
{
  "error": "Not Found",
  "message": "Discovery not found"
}
```

## Test 5: Security Rating - Without Discovery

```bash
# Attempt rating without discovery data
curl -i -X POST http://localhost:4001/api/v1/security-ratings \
  -H "Content-Type: application/json" \
  -d '{"domain": "never-discovered.com"}'

# Expected: 428 Precondition Required
{
  "error": "Precondition Required",
  "message": "No discovery data available. Run asset discovery first."
}

# NOT ACCEPTABLE: 200 OK with hardcoded B/780
```

## Test 6: Security Rating - With Discovery

```bash
# First run discovery (synchronous, blocks)
curl -X POST http://localhost:4001/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"target": "github.com"}'

# After discovery completes, request rating
curl -i -X POST http://localhost:4001/api/v1/security-ratings \
  -H "Content-Type: application/json" \
  -d '{"domain": "github.com"}'

# Expected: 201 Created with REAL computed rating
{
  "domain": "github.com",
  "discovery_id": "550e8400-e29b-41d4-a716-446655440001",
  "grade": "A",  # Based on actual TLS, headers, DNS
  "score": 850,  # Computed from real factors
  "factors": {
    "tls_valid": true,
    "security_headers": ["strict-transport-security", "x-frame-options"],
    "dns_records": ["A", "AAAA", "MX", "TXT"]
  },
  "computed_at": "2026-02-02T10:05:00Z"
}

# Retrieve existing rating
curl -i http://localhost:4001/api/v1/security-ratings/github.com

# Expected: 200 OK with SAME rating (from PostgreSQL)
```

## Test 7: Persistence Test (CRITICAL)

```bash
# Create a discovery (synchronous)
curl -X POST http://localhost:4001/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"target": "test.com"}' | jq

# Save the discovery_id from response
DISCOVERY_ID=550e8400-e29b-41d4-a716-446655440002

# Verify data exists
curl http://localhost:4001/api/v1/asset-discovery/$DISCOVERY_ID | jq

# RESTART THE SERVER
# Press Ctrl-C twice in the iex session
# Start again: PORT=4001 iex -S mix phx.server

# Retrieve same discovery after restart
curl -i http://localhost:4001/api/v1/asset-discovery/$DISCOVERY_ID

# Expected: 200 OK with EXACT SAME DATA
# Data must come from PostgreSQL, not regenerated

# NOT ACCEPTABLE: Different data or 404
```

## Test 8: List Assets

```bash
# Without any discoveries
curl -i http://localhost:4001/api/v1/assets

# Expected: 200 OK with empty list
{
  "assets": [],
  "meta": {
    "total": 0,
    "page": 1,
    "per_page": 20
  }
}

# After discoveries (filter by target)
curl -i "http://localhost:4001/api/v1/assets?target=github.com"

# Expected: 200 OK with REAL discovered assets
{
  "assets": [
    {
      "id": "asset-uuid-1",
      "type": "ip_address",
      "value": "140.82.112.4",
      "discovery_id": "550e8400-e29b-41d4-a716-446655440001",
      "discovered_at": "2026-02-02T10:00:00Z"
    }
  ],
  "meta": {
    "total": 5,
    "page": 1,
    "per_page": 20
  }
}
```

## Test 9: Compliance Assessment (Phase 1)

```bash
# Phase 1 - Not implemented
curl -i -X POST http://localhost:4001/api/v1/compliance \
  -H "Content-Type: application/json" \
  -d '{"domain": "example.com", "frameworks": ["nis2"]}'

# Expected: 501 Not Implemented
{
  "error": "Not Implemented",
  "message": "Compliance assessment not yet available"
}
```

## Test 10: Failed Discovery Handling

```bash
# Attempt discovery of unreachable domain
curl -i -X POST http://localhost:4001/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"target": "this-domain-definitely-does-not-exist-12345.com"}'

# Expected: 424 Failed Dependency (after timeout)
{
  "error": "Failed Dependency",
  "message": "Discovery failed: DNS resolution failed",
  "discovery_id": "550e8400-e29b-41d4-a716-446655440003"
}

# Failed discovery should be retrievable
curl http://localhost:4001/api/v1/asset-discovery/550e8400-e29b-41d4-a716-446655440003

# Expected: 200 OK showing failed status
{
  "discovery_id": "550e8400-e29b-41d4-a716-446655440003",
  "target": "this-domain-definitely-does-not-exist-12345.com",
  "status": "failed",
  "error_message": "DNS resolution failed",
  "assets": []
}
```

## Test 11: Database Verification

```bash
# Connect to PostgreSQL
psql prismatic_perimeter_dev

# Verify tables exist (after Phase 3)
\dt

# Expected:
#  Schema |     Name      | Type  | Owner
# --------+---------------+-------+-------
#  public | assets        | table | user
#  public | discoveries   | table | user
#  public | ratings       | table | user

# Check discovery data (only "completed" or "failed")
SELECT id, target, status FROM discoveries;

# Check assets
SELECT type, value FROM assets WHERE discovery_id = '550e8400...';

# Check ratings
SELECT domain, grade, score FROM ratings;
```

## Success Criteria Summary

| Test | Phase 1 Result | Phase 4 Result | Acceptable? |
|------|---------------|----------------|-------------|
| Discovery POST | 501 Not Implemented | 201 with real ID + assets | ✅ Both |
| Discovery GET (exists) | 404 Not Found | 200 with real data | ✅ Both |
| Discovery GET (missing) | 404 Not Found | 404 Not Found | ✅ Both |
| Discovery blocks until done | N/A | 3-10s blocking | ✅ Required |
| Rating without discovery | 428 Precondition | 428 Precondition | ✅ Both |
| Rating with discovery | 428 Precondition | 201 with computed score | ✅ Both |
| Rating GET by domain | 404 Not Found | 200 with saved rating | ✅ Both |
| Assets list | 200 empty list | 200 with real assets | ✅ Both |
| Data after restart | N/A | Same data from DB | ✅ Required |
| Failed discovery | 501 Not Implemented | 424 with error saved | ✅ Both |
| Hardcoded responses | NONE | NONE | ✅ Required |

## Unacceptable Responses (MUST FIX)

❌ 201 Created with immediate response (should block 3-10s)
❌ Any "running" status (MVP is synchronous)
❌ 200 OK with hardcoded "example.com"
❌ 200 OK with static B/780 rating
❌ 200 OK with random scores
❌ Any success without real underlying data
❌ Data loss after restart
❌ Different data after restart

## HTTPie Alternative Commands

```bash
# Install HTTPie if preferred
brew install httpie

# Health check
http GET localhost:4001/api/v1/health

# Start discovery (blocks)
http POST localhost:4001/api/v1/asset-discovery target=google.com

# Get discovery
http GET localhost:4001/api/v1/asset-discovery/550e8400-e29b-41d4-a716-446655440000

# Request rating
http POST localhost:4001/api/v1/security-ratings domain=github.com

# Get rating by domain
http GET localhost:4001/api/v1/security-ratings/github.com

# List assets
http GET localhost:4001/api/v1/assets target==github.com
```

## Debugging Commands

```bash
# Check server logs
tail -f apps/prismatic_perimeter_web/log/dev.log

# Check PostgreSQL logs
tail -f /usr/local/var/log/postgresql@14.log

# Monitor database connections
psql prismatic_perimeter_dev -c "SELECT pid, state, query FROM pg_stat_activity WHERE datname='prismatic_perimeter_dev';"

# Check Ecto migrations status
cd apps/prismatic_perimeter_web && mix ecto.migrations
```

## Final Validation Checklist

Run all tests in sequence. Every response must be either:

1. ✅ Real data from actual synchronous discovery/computation
2. ✅ Explicit error code per MVP Runtime Contract

Key validations:
- [ ] POST /asset-discovery blocks 3-10 seconds (synchronous)
- [ ] No "running" status ever appears
- [ ] Data persists across server restarts
- [ ] Failed discoveries saved with "failed" status
- [ ] Ratings computed from real discovery data only
- [ ] All endpoints return proper HTTP codes per contract

NO fake success responses allowed. Period.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
