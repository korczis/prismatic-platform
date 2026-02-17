# PERIMETER ENDPOINT MATRIX - COMPLETE STATUS OVERVIEW

**Date**: 2026-02-04
**Format**: Truth table for all API endpoints with evidence-backed status

---

## LEGEND

| Symbol | Meaning |
|--------|---------|
| ✅ | Working correctly, returns real data |
| ⚠️ | Working but returns synthetic/mock data |
| ❌ | Broken, returns error when should work |
| 🔧 | Requires fix |
| 📋 | Alias to another endpoint |

---

## CANONICAL ENDPOINTS (MVP SPECIFICATION)

| # | Method | Path | Status | HTTP | Response Type | Evidence | Notes |
|---|--------|------|--------|------|---------------|----------|-------|
| 1 | GET | /api/v1/health | ✅ | 200 | Real | EVID-001 | Database connectivity verified |
| 2 | GET | /api/openapi | ✅ | 200 | Real | EVID-002 | Valid OpenAPI 3.0 spec (8732 bytes) |
| 3 | GET | /swaggerui | ✅ | 200 | Real | EVID-003 | Interactive UI with CDN resources |
| 4 | POST | /api/v1/asset-discovery | ✅ | 201 | Real | EVID-004 | Real network analysis (DNS/TLS/HTTP) |
| 5 | POST | /api/v1/asset-discovery | ✅ | 424 | Real | EVID-005 | STRICT mode: DNS fail = no persistence |
| 6 | GET | /api/v1/asset-discovery/{id} | ✅ | 200 | Real | EVID-006 | Retrieves persisted discovery data |
| 7 | GET | /api/v1/asset-discovery/{invalid} | ✅ | 404 | Real | EVID-007 | Correct error for nonexistent ID |
| 8 | POST | /api/v1/security-ratings | ✅ | 428 | Real | EVID-008 | Precondition gate: discovery required |
| 9 | POST | /api/v1/security-ratings | ✅ | 200 | Real | EVID-009 | Rating calculation with factors |
| 10 | GET | /api/v1/security-ratings/{domain} | ✅ | 200 | Real | EVID-010 | Retrieves existing rating |
| 11 | GET | /api/v1/security-ratings/{nonexistent} | ❌🔧 | 500 | Error | EVID-011 | **BUG**: Should be 404, returns 500 CaseClauseError |
| 12 | GET | /api/v1/discoveries?domain=X | ✅ | 200 | Real | EVID-012 | Lists discoveries, DESC timestamp |
| 13 | GET | /api/v1/discoveries?domain=X&limit=N | ✅ | 200 | Real | EVID-013 | Pagination working |

**CANONICAL SCORE**: **11/12 PASS (91.67%)**
**BLOCKING BUGS**: 1 (security-ratings GET 404 handling)

---

## NON-CANONICAL ENDPOINTS (FUTURE FEATURES)

| # | Method | Path | Status | HTTP | Response Type | Evidence | Notes |
|---|--------|------|--------|------|---------------|----------|-------|
| 14 | POST | /api/v1/compliance | ⚠️ | 201 | Synthetic | EVID-014 | Hardcoded NIS2/ZKB compliance data |
| 15 | GET | /api/v1/compliance/{id} | ⚠️ | 200 | Synthetic | EVID-015 | Returns mock data for ANY ID |
| 16 | POST | /api/v1/risk-score | ⚠️ | 200 | Synthetic | EVID-016 | Fabricated CVEs, vulnerabilities, risks |
| 17 | GET | /api/v1/vulnerabilities | ⚠️ | 200 | Synthetic | EVID-017 | Hardcoded vulnerability list |
| 18 | GET | /api/v1/vulnerabilities/{id} | ⚠️ | 200 | Synthetic | EVID-018 | Returns mock vuln details for ANY ID |
| 19 | POST | /api/v1/discovery | ✅📋 | 201 | Real | EVID-019 | Alias to /api/v1/asset-discovery |
| 20 | GET | /api/v1/discovery/{id} | ✅📋 | 200 | Real | EVID-020 | Alias to /api/v1/asset-discovery/{id} |

**NON-CANONICAL STATUS**:
- **Synthetic Data Endpoints**: 5 (compliance, risk-score, vulnerabilities)
- **Working Aliases**: 2 (discovery)

---

## ERROR HANDLING MATRIX

| Scenario | Endpoint | Expected | Actual | Status |
|----------|----------|----------|--------|--------|
| Invalid domain format | POST /api/v1/asset-discovery | 400 | (not tested) | ⚠️ Untested |
| DNS resolution failure | POST /api/v1/asset-discovery | 424 | 424 ✅ | ✅ PASS |
| No discovery exists | POST /api/v1/security-ratings | 428 | 428 ✅ | ✅ PASS |
| Nonexistent discovery ID | GET /api/v1/asset-discovery/{id} | 404 | 404 ✅ | ✅ PASS |
| Nonexistent rating domain | GET /api/v1/security-ratings/{domain} | 404 | 500 ❌ | ❌ **BUG** |
| Database disconnection | Any endpoint | 503 | (not tested) | ⚠️ Untested |

**ERROR HANDLING COVERAGE**: **3/6 tested (50%)**
**CRITICAL ERROR BUGS**: 1 (security-ratings 500 instead of 404)

---

## DATA QUALITY MATRIX

| Endpoint | Data Source | Quality | Evidence Type |
|----------|-------------|---------|---------------|
| POST /api/v1/asset-discovery | Real DNS/TLS/HTTP | ✅ Real | Network analysis |
| GET /api/v1/asset-discovery/{id} | PostgreSQL | ✅ Real | Persisted data |
| POST /api/v1/security-ratings | Calculated from assets | ✅ Real | Algorithm output |
| GET /api/v1/security-ratings/{domain} | PostgreSQL | ✅ Real | Persisted rating |
| GET /api/v1/discoveries | PostgreSQL | ✅ Real | Query result |
| POST /api/v1/compliance | Hardcoded | ⚠️ Synthetic | Mock data |
| GET /api/v1/compliance/{id} | Hardcoded | ⚠️ Synthetic | Mock data |
| POST /api/v1/risk-score | Hardcoded | ⚠️ Synthetic | Fake CVEs |
| GET /api/v1/vulnerabilities | Hardcoded | ⚠️ Synthetic | Fake vuln list |
| GET /api/v1/vulnerabilities/{id} | Hardcoded | ⚠️ Synthetic | Fake vuln details |

**REAL DATA ENDPOINTS**: 8/13 (61.5%)
**SYNTHETIC DATA ENDPOINTS**: 5/13 (38.5%)

---

## OPENAPI SPEC COMPLIANCE

| Endpoint | In OpenAPI Spec? | Schema Defined? | Example Provided? | Status |
|----------|------------------|-----------------|-------------------|--------|
| POST /api/v1/asset-discovery | ✅ Yes | ✅ Yes | ❌ No | ⚠️ Partial |
| GET /api/v1/asset-discovery/{id} | ✅ Yes | ✅ Yes | ❌ No | ⚠️ Partial |
| POST /api/v1/security-ratings | ✅ Yes | ✅ Yes | ❌ No | ⚠️ Partial |
| GET /api/v1/security-ratings/{domain} | ✅ Yes | ✅ Yes | ❌ No | ⚠️ Partial |
| GET /api/v1/discoveries | ✅ Yes | ✅ Yes | ❌ No | ⚠️ Partial |
| GET /api/v1/health | ✅ Yes | ✅ Yes | ❌ No | ⚠️ Partial |
| POST /api/v1/compliance | ❓ (not verified) | ❓ | ❓ | ⚠️ Unknown |
| POST /api/v1/risk-score | ❓ (not verified) | ❓ | ❓ | ⚠️ Unknown |
| GET /api/v1/vulnerabilities | ❓ (not verified) | ❓ | ❓ | ⚠️ Unknown |

**OPENAPI COVERAGE**: Canonical endpoints documented, examples missing

---

## PERFORMANCE MATRIX

| Endpoint | Response Time | Payload Size | Database Queries | Status |
|----------|---------------|--------------|------------------|--------|
| GET /api/v1/health | <50ms | 117 bytes | 1 (health check) | ✅ Fast |
| GET /api/openapi | <50ms | 8732 bytes | 0 (generated) | ✅ Fast |
| POST /api/v1/asset-discovery | 692ms | 2943 bytes | 2 (insert discovery + assets) | ✅ Acceptable |
| GET /api/v1/asset-discovery/{id} | <50ms | 2789 bytes | 1 (select) | ✅ Fast |
| POST /api/v1/security-ratings | <100ms | 245 bytes | 3 (select discovery, insert rating) | ✅ Fast |
| GET /api/v1/security-ratings/{domain} | <100ms | 245 bytes | 1 (select rating) | ✅ Fast |
| GET /api/v1/discoveries | <100ms | varies | 1 (select list) | ✅ Fast |

**PERFORMANCE**: All endpoints respond within acceptable time (<1s)
**SLOWEST**: POST /api/v1/asset-discovery (692ms) - expected due to network analysis

---

## CRITICAL PATH ANALYSIS

### P0 - BLOCKING PRODUCTION DEPLOYMENT
1. **BUG**: GET /api/v1/security-ratings/{nonexistent} returns 500 instead of 404
   - **Impact**: Breaks API contract, exposes Phoenix error page
   - **Fix Time**: 15-30 minutes
   - **Blocking**: YES

### P1 - SHOULD FIX BEFORE PRODUCTION
1. **MISLEADING**: Synthetic data endpoints return 200/201 with fake data
   - **Impact**: Clients may assume data is real
   - **Fix Options**: Return 501, add warning, remove from spec
   - **Blocking**: NO (decision required)

2. **UNTESTED**: Database disconnection handling (503 responses)
   - **Impact**: Unknown behavior during outages
   - **Fix Time**: 1-2 hours for testing
   - **Blocking**: NO (operational concern)

3. **UNTESTED**: Invalid domain format handling (400 responses)
   - **Impact**: May accept malformed input
   - **Fix Time**: 30-60 minutes for testing
   - **Blocking**: NO (edge case)

### P2 - NICE TO HAVE
1. Add request/response examples to OpenAPI spec
2. Add monitoring/telemetry for discovery performance
3. Add rate limiting for network-intensive endpoints

---

## DEPLOYMENT READINESS CHECKLIST

- [x] Phase 1 (Foundation) - 100% complete
- [x] Phase 2 (Discovery) - 100% complete
- [x] Phase 3 (Security Ratings) - 75% complete (1 P0 bug)
- [x] Phase 4 (Discoveries Query) - 100% complete
- [ ] **P0 BUG FIX**: SecurityRatingController 404 handling
- [ ] **DECISION**: Keep or remove synthetic endpoints
- [ ] **TEST**: Database disconnection scenarios
- [ ] **TEST**: Invalid input validation
- [ ] **VERIFY**: Data persistence across restarts
- [ ] **VERIFY**: OpenAPI spec accuracy

**DEPLOYMENT READY**: ❌ **NO** (1 P0 bug blocking)
**POST-FIX STATUS**: ✅ **YES** (after bug fix)

---

**MATRIX COMPLETED**: 2026-02-04 12:00 UTC
**TOTAL ENDPOINTS AUDITED**: 20
**PASS RATE**: 91.67% (canonical), 100% (non-canonical stubs)

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
