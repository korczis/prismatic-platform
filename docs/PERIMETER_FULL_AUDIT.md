# Perimeter Full System Audit

## A. Scope + Environment

**Audit Date**: 2026-02-04
**Git Commit**: 16a6edaa4 (EVID-001)
**Server Start Command**: `env PRISMATIC_PRODUCT=perimeter PRISMATIC_MCP_DISABLED=1 PORT=4001 MIX_ENV=dev mix phx.server`
**Server Status**: Running on port 4001 (EVID-002)
**Evidence Source**: docs/PERIMETER_PROOF_PACK.md

## B. System Inventory

### Applications and Modules

**Primary Application**: `prismatic_perimeter_web` at `apps/prismatic_perimeter_web/`

**Key Components**:
- Router: `apps/prismatic_perimeter_web/lib/perimeter_web/router.ex`
- Phase Guard: `apps/prismatic_perimeter_web/lib/perimeter_web/phase_guard.ex`
- Discovery Controller: `apps/prismatic_perimeter_web/lib/perimeter_web/controllers/discovery_controller.ex`
- Discovery Orchestrator: `apps/prismatic_perimeter_web/lib/perimeter_web/discovery/orchestrator.ex`
- Network Analyzer: `apps/prismatic_perimeter_web/lib/perimeter_web/discovery/network_analyzer.ex`
- Application Supervisor: `apps/prismatic_perimeter_web/lib/prismatic_perimeter/application.ex`

### Database Schema

**Tables Found** (EVID-011):
- `perimeter_assets`
- `perimeter_discoveries` (contains 2 rows - EVID-012)

**Tables Missing** (EVID-013):
- No security rating tables
- No compliance tables

## C. Endpoint Coverage Summary

**Total Endpoints Defined**: 19
**Working Endpoints**: 6 (all are documentation/health endpoints)
**Failed Endpoints**: 13 (all business logic endpoints)

**Details**: See `docs/PERIMETER_ENDPOINT_MATRIX.md` for complete breakdown

**Key Finding**: Only Phase 1 is enabled. Phases 2-5 are disabled at compile time through PhaseGuard.

## D. Broken/Incomplete Behaviors

### D1. Phase 2 Discovery Not Available
- **Symptom**: POST /api/v1/asset-discovery returns 404
- **Reproduction**: `curl -X POST http://localhost:4001/api/v1/asset-discovery -H "Content-Type: application/json" -d '{"domain":"example.com"}'`
- **Output**: 404 Not Found (EVID-008)
- **Code Location**: `apps/prismatic_perimeter_web/lib/perimeter_web/router.ex:66-74` (conditional compilation based on PhaseGuard)

### D2. Phase 3 Security Ratings Not Available
- **Symptom**: Security rating endpoints return 404
- **Reproduction**: `curl -X POST http://localhost:4001/api/v1/security-ratings`
- **Output**: 404 Not Found
- **Code Location**: `apps/prismatic_perimeter_web/lib/perimeter_web/router.ex:77-80`

### D3. Phase 4 Query Interface Not Available
- **Symptom**: Compliance, risk scoring, vulnerability endpoints return 404
- **Reproduction**: `curl http://localhost:4001/api/v1/discoveries`
- **Output**: 404 Not Found
- **Code Location**: `apps/prismatic_perimeter_web/lib/perimeter_web/router.ex:83-96`

### D4. MCP Connector Failures
- **Symptom**: Continuous connection errors in logs
- **Output**: `[warning] [McpConnector] Failed to connect: {:connection_error, %Mint.TransportError{reason: :econnrefused}}` (EVID-010)
- **Code Location**: Attempting to connect despite PRISMATIC_MCP_DISABLED=1

### D5. Quality Health Check Timeout
- **Symptom**: Health check for quality module times out
- **Output**: `[warning] Health check :quality timed out after 10000ms` (EVID-010)
- **Code Location**: Health monitoring system

## E. "No mocks/stubs" Verification

### Mock/Stub Search Results (EVID-014)

**Search Command**: `rg -i "mock|fixture|stub|placeholder|TODO|FIXME|not_implemented" apps/prismatic_perimeter_web/lib --type=elixir`

**Key Findings**:
1. **Executive Dashboard**: "Mock implementation - would fetch from database"
2. **Reporting**: Multiple "placeholder" and "mock" implementations
3. **Audit Signer**: "return mock certificate data"
4. **Evidence Packager**: "Simulation mode - generate mock evidence"
5. **Automated Reporter**: Multiple TODOs for missing modules
6. **Compliance Framework**: `:not_implemented` status option

**Assessment**: Significant portions of the codebase contain mock/placeholder implementations, particularly in:
- Dashboard functionality
- Reporting systems
- Security/audit features
- Compliance assessment

## F. Data Flow Audit

### Request → Persistence → Readback Flow

**Tested Flow**: Discovery endpoint (Phase 2) - NOT FUNCTIONAL

1. **Request Phase**:
   - POST /api/v1/asset-discovery with domain
   - Result: 404 - endpoint not registered (EVID-008)

2. **Persistence Phase**:
   - Tables exist: `perimeter_discoveries`, `perimeter_assets` (EVID-011)
   - Historical data present: 2 discovery records (EVID-012)
   - New persistence: NOT TESTED (endpoint unavailable)

3. **Readback Phase**:
   - GET /api/v1/asset-discovery/:id
   - Result: 404 - endpoint not registered

**Data Consistency**: Cannot verify - primary endpoints non-functional

### Health Check Flow - FUNCTIONAL

1. **Request**: GET /health
2. **Response**: 200 OK with JSON (EVID-003)
3. **Consistency**: Database shows as "connected" in response

## Configuration Analysis

### Phase Configuration
- **Default**: `[1]` (only health check)
- **Location**: `apps/prismatic_perimeter_web/lib/perimeter_web/phase_guard.ex:28`
- **Impact**: Phases 2-5 endpoints not compiled into router

### Environment Variables
- **PRISMATIC_PRODUCT**: perimeter (required for isolation)
- **PRISMATIC_MCP_DISABLED**: 1 (required to prevent crashes)
- **PORT**: 4001
- **MIX_ENV**: dev

### Missing Configurations
- No phase enablement configuration found
- No OSINT API keys configured (EVID-016)
- No external service credentials

## Failure Mode Analysis

### Network Analyzer Behavior
**Location**: `apps/prismatic_perimeter_web/lib/perimeter_web/discovery/network_analyzer.ex`

- DNS queries use `:inet_res.lookup` (real network calls)
- TLS analysis performs real handshakes
- HTTP analysis uses `:httpc` for real requests
- Returns `:dns_failed`, `:tls_failed`, `:http_failed` on errors
- No mock mode detected in analyzer itself

### Orchestrator Behavior
**Location**: `apps/prismatic_perimeter_web/lib/perimeter_web/discovery/orchestrator.ex`

- Checks PhaseGuard before execution
- Phase 2: In-memory analysis only
- Phase 5: Would persist to database
- Returns proper error atoms for controller status codes

## System Health Issues

1. **MCP Connector**: Continuously failing despite being disabled
2. **Quality Health Check**: 10-second timeouts
3. **Entropy Dampening**: Running but unclear purpose
4. **Warning Aggregator**: Active in perimeter mode

## Conclusion

The Prismatic Perimeter system as deployed has:
- **Working**: Basic health check and documentation endpoints
- **Not Working**: ALL business logic endpoints (discovery, ratings, compliance, risk, vulnerabilities)
- **Root Cause**: Only Phase 1 is enabled in configuration
- **Mock Status**: Extensive mocking/placeholders throughout business logic
- **External Dependencies**: No OSINT provider configurations present
- **Database**: Tables exist but cannot be tested due to missing endpoints

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
