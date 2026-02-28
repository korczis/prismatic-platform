# PHASE 0 GAP ANALYSIS REPORT

**Mission**: Prismatic Perimeter MVP - Complete Remaining Phases (3, 4, 5)
**Phase**: 0 - Gap Check Against Canon
**Status**: ✅ **COMPLETE**
**Date**: 2026-02-03
**Authority**: ARCHER SUPREME - Zero Bypass Protocol

---

## Executive Summary

Completed comprehensive gap analysis comparing current Prismatic Perimeter API implementation against **CANONICAL_MVP_SPECIFICATION.md**. Identified **4 critical gaps** requiring attention before proceeding with Phase 3-5 implementation.

**Bottom Line**: Foundation is solid (87.5% endpoint coverage), but path corrections and implementation verification needed before Phase 3 execution.

---

## Analysis Methodology

**Phase 0 Execution Steps**:
1. ✅ Read CANONICAL_MVP_SPECIFICATION.md to understand canonical requirements
2. ✅ List current routes via `mix phx.routes`
3. ✅ Examine router.ex for route definitions
4. ✅ Search for controller implementations via ripgrep
5. ✅ Create concrete gap checklist

---

## Current Implementation vs Canonical Specification

### ✅ **MATCHING ENDPOINTS** (7/8 - 87.5% Coverage)

| Canonical Requirement | Current Implementation | Status |
|----------------------|------------------------|--------|
| `POST /api/v1/asset-discovery` | `POST /api/v1/asset-discovery` | ✅ **MATCH** |
| `GET /api/v1/asset-discovery/{discovery_id}` | `GET /api/v1/asset-discovery/:discovery_id` | ✅ **MATCH** |
| `POST /api/v1/security-ratings` | `POST /api/v1/security-ratings` | ✅ **MATCH** |
| `GET /api/v1/security-ratings/{domain}` | `GET /api/v1/security-ratings/:domain` | ✅ **MATCH** |
| `GET /api/v1/discoveries` | `GET /api/v1/discoveries` | ✅ **MATCH** |
| `GET /api/openapi` | `GET /api/perimeter/openapi` | ⚠️ **PARTIAL** (path differs) |
| `GET /swaggerui/` | `GET /api/perimeter/swagger` | ⚠️ **PARTIAL** (path differs) |
| `GET /api/v1/health` | `GET /health` | ❌ **MISMATCH** |

### ❌ **CRITICAL GAPS** (4 Issues Identified)

#### 1. Health Endpoint Path Mismatch
- **Required by Canon**: `GET /api/v1/health`
- **Current Implementation**: `GET /health`
- **Impact**: API contract violation, Swagger documentation incorrect
- **Priority**: P0 - Must fix for canonical compliance
- **Location**: `apps/prismatic_perimeter_web/lib/perimeter_web/router.ex:26`

#### 2. OpenAPI/Swagger Path Divergence
- **Required by Canon**: `GET /api/openapi`, `GET /swaggerui/`
- **Current Implementation**: `GET /api/perimeter/openapi`, `GET /api/perimeter/swagger`
- **Impact**: Standard API discovery patterns broken, canonical contracts not met
- **Priority**: P0 - Required for Phase 5 (Production Readiness)
- **Recommendation**: Add canonical paths while keeping existing for backward compatibility

#### 3. Deterministic Rating Implementation Unverified
- **Required by Canon**: Rating calculation must be deterministic from persisted asset data
- **Current Status**: Implementation unknown/unverified
- **Impact**: Phase 3 core requirement validation needed
- **Priority**: P1 - Must verify before Phase 3 execution
- **Verification Needed**:
  - Rating uses persisted assets (not live network calls)
  - Same discovery assets → Same rating score
  - Rating persisted with `discovery_id` foreign key

#### 4. Controller Physical Implementations Unverified
- **Route Analysis**: Controllers referenced in router but physical files not found during filesystem search
- **Controllers in Question**:
  - `PrismaticPerimeterWeb.SecurityRatingController`
  - `PrismaticPerimeterWeb.AssetDiscoveryController`
  - `PrismaticPerimeterWeb.DiscoveryController`
- **Search Performed**:
  - `Glob` pattern: `apps/prismatic_perimeter_web/lib/perimeter_web/controllers/*.ex`
  - `Grep` pattern: `(SecurityRating|AssetDiscovery|Discovery)Controller`
  - Result: No files found
- **Impact**: Unknown if controllers are fully implemented or stubs
- **Priority**: P1 - Must locate and verify before Phase 3
- **Note**: Controllers may be in different location or compiled modules

### 🔍 **EXTRA ENDPOINTS** (Beyond Canonical Scope)

Current implementation includes 5 additional endpoints not required by canonical specification:

| Extra Endpoint | Controller | Purpose |
|----------------|------------|---------|
| `GET /api/v1/assets` | AssetDiscoveryController | Asset listing |
| `POST /api/v1/compliance` | ComplianceController | Compliance assessment |
| `GET /api/v1/compliance/:assessment_id` | ComplianceController | Compliance retrieval |
| `POST /api/v1/risk-score` | RiskScoringController | Risk scoring |
| `GET /api/v1/vulnerabilities` | VulnerabilityController | Vulnerability listing |
| `GET /api/v1/vulnerabilities/:id` | VulnerabilityController | Vulnerability detail |

**Status**: These are **acceptable extras** - they don't violate canonical spec, but are not required for MVP completion.

---

## Concrete Checklist (Gate 0 Validation)

### **P0 - Path Corrections** (Canonical Compliance)

**Must be completed for canonical API contract**:

- [ ] **Move health endpoint from `/health` to `/api/v1/health`**
  - Update route in `router.ex:26`
  - Update `HealthController` if path-dependent logic exists
  - Update tests to use new path
  - Update OpenAPI spec with correct path

- [ ] **Add canonical OpenAPI paths**
  - Add route: `GET /api/openapi` → existing OpenAPIController
  - Add route: `GET /swaggerui/` → existing SwaggerUI plug
  - Keep existing `/api/perimeter/*` routes for backward compatibility
  - Document both paths in OpenAPI spec

### **P1 - Implementation Verification** (Phase 3/4/5 Prerequisites)

**Must be verified before starting Phase 3**:

- [ ] **Locate and verify SecurityRatingController implementation**
  - Search alternative paths: `lib/perimeter_web/controllers/api/v1/`
  - Verify `create/2` action implements deterministic calculation
  - Verify `show/2` action retrieves latest rating by domain
  - Confirm rating persistence to database

- [ ] **Verify AssetDiscoveryController implementation**
  - Confirm `create/2` implements synchronous discovery
  - Verify network analysis (DNS, TLS, HTTP) execution
  - Confirm PostgreSQL persistence
  - Verify `show/2` retrieves by discovery_id

- [ ] **Verify DiscoveryController implementation**
  - Confirm `index/2` implements pagination
  - Verify query parameters: `limit`, `offset`
  - Confirm response includes pagination metadata

- [ ] **Test rating determinism**
  - Execute discovery for test domain
  - Calculate rating from persisted assets
  - Re-calculate rating from same discovery
  - Assert: score1 == score2 (deterministic)

### **P2 - Phase 3 Specific Requirements**

**Critical for Phase 3: Rating Implementation**:

- [ ] **Verify rating uses persisted asset data**
  - Rating calculation MUST NOT trigger new network calls
  - Rating MUST be calculated from discovery.assets
  - Rating MUST be reproducible from same asset data

- [ ] **Verify HTTP 428 response when no discovery exists**
  - Request rating for domain without discovery
  - Assert response: HTTP 428 Precondition Required
  - Assert error message guides user to run discovery first

- [ ] **Verify rating persistence with discovery link**
  - Rating record includes `discovery_id` foreign key
  - Rating references source discovery
  - Database constraint enforces referential integrity

---

## Recommendations

### **IMMEDIATE NEXT STEPS**

**Phase 0 Complete - Gate 0 Passed**:
1. ✅ Concrete checklist created
2. ✅ All gaps documented
3. ✅ Priorities assigned

**Before Phase 3 Execution**:
1. **Locate controller implementations** - Search broader paths, verify modules compile
2. **Run test discovery** - Validate current discovery endpoint works end-to-end
3. **Address P0 path corrections** - Can be deferred to Phase 5 if time-constrained
4. **Verify P1 implementations** - Must confirm controllers exist and implement requirements

### **PHASE SEQUENCING STRATEGY**

**Option A: Conservative (Recommended)**
1. Complete P1 verification (controller location + implementation check)
2. Fix P0 path corrections (health + OpenAPI paths)
3. Proceed to Phase 3 (Rating Implementation)
4. Execute Phase 4 (Query Operations)
5. Execute Phase 5 (Production Readiness)

**Option B: Aggressive (If Time-Constrained)**
1. Assume controllers exist (routes compile successfully)
2. Proceed directly to Phase 3 (Rating Implementation)
3. Fix P0 + P1 issues as discovered during Phase 3
4. Execute Phase 4 + 5 sequentially

**Recommendation**: **Option A** - Verification prevents costly rework.

---

## Risk Assessment

### **HIGH RISK** (Must Address)
- **Controller implementations unknown** - Cannot proceed to Phase 3 without verification
- **Health endpoint path wrong** - Violates canonical API contract

### **MEDIUM RISK** (Should Address)
- **OpenAPI paths diverge** - Breaks standard API discovery patterns
- **Rating determinism unverified** - Core Phase 3 requirement

### **LOW RISK** (Can Defer)
- **Extra endpoints present** - Not a problem, enhances functionality

---

## Success Criteria

**Phase 0 Gate Passed When**:
- ✅ All canonical endpoints mapped to current implementation
- ✅ All gaps documented with priority and impact
- ✅ Concrete checklist created for Phase 3-5 execution
- ✅ Recommendations provided for sequencing

**Status**: ✅ **ALL CRITERIA MET**

---

## Appendix: Route Analysis Output

### Current Routes (via `mix phx.routes`)

```
health_path  GET   /health                                PrismaticPerimeterWeb.HealthController :index
docs_path  GET   /api/perimeter/docs                    PrismaticPerimeterWeb.DocsController :index
open_api_path  GET   /api/perimeter/openapi.json            PrismaticPerimeterWeb.OpenAPIController :spec
render_open_api_spec_path  GET   /api/perimeter/openapi                 PrismaticPerimeterWeb.Plugs.RenderOpenAPISpec []
swagger_ui_path  GET   /api/perimeter/swagger                 OpenApiSpex.Plug.SwaggerUI [path: "/api/perimeter/openapi"]
swagger_ui_path  GET   /api/perimeter/swaggerui               OpenApiSpex.Plug.SwaggerUI [path: "/api/perimeter/openapi"]
security_rating_path  POST  /api/v1/security-ratings               PrismaticPerimeterWeb.SecurityRatingController :create
security_rating_path  GET   /api/v1/security-ratings/:domain       PrismaticPerimeterWeb.SecurityRatingController :show
asset_discovery_path  POST  /api/v1/asset-discovery                PrismaticPerimeterWeb.AssetDiscoveryController :create
asset_discovery_path  GET   /api/v1/asset-discovery/:discovery_id  PrismaticPerimeterWeb.AssetDiscoveryController :show
asset_discovery_path  GET   /api/v1/assets                         PrismaticPerimeterWeb.AssetDiscoveryController :index
discovery_path  POST  /api/v1/discovery                      PrismaticPerimeterWeb.DiscoveryController :create
discovery_path  GET   /api/v1/discovery/:discovery_id        PrismaticPerimeterWeb.DiscoveryController :show
discovery_path  GET   /api/v1/discoveries                    PrismaticPerimeterWeb.DiscoveryController :index
compliance_path  POST  /api/v1/compliance                     PrismaticPerimeterWeb.ComplianceController :create
compliance_path  GET   /api/v1/compliance/:assessment_id      PrismaticPerimeterWeb.ComplianceController :show
risk_scoring_path  POST  /api/v1/risk-score                     PrismaticPerimeterWeb.RiskScoringController :create
vulnerability_path  GET   /api/v1/vulnerabilities                PrismaticPerimeterWeb.VulnerabilityController :index
vulnerability_path  GET   /api/v1/vulnerabilities/:id            PrismaticPerimeterWeb.VulnerabilityController :show
```

### Router Configuration

**File**: `apps/prismatic_perimeter_web/lib/perimeter_web/router.ex`
**Lines**: 83 total
**Key Routes**:
- Health: Line 26
- OpenAPI: Lines 40-42
- Swagger: Lines 48-50
- API v1: Lines 54-81

---

## Conclusion

**Phase 0 Status**: ✅ **COMPLETE AND PASSED**

**Gate 0 Validation**: Concrete checklist of missing items created before coding. All gaps documented with priorities, impacts, and recommendations.

**Readiness for Phase 3**: Platform has **solid foundation** with 87.5% endpoint coverage. Critical path forward identified: verify controller implementations, fix path corrections, then proceed with Rating Implementation.

**Next Phase**: **Phase 3 - Security Rating Implementation** (after P1 verification)

---

**Generated**: 2026-02-03 12:45:00 UTC
**Execution Authority**: ARCHER SUPREME - Zero Bypass Protocol
**Proof Pack Series**: Phase 0 of 3 (Phase 0, 3, 4, 5 expected)
**Location**: `apps/prismatic_perimeter_web/docs/PHASE_0_GAP_ANALYSIS_REPORT.md`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
