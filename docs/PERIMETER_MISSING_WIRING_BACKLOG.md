# Perimeter Missing Wiring Backlog

## Prioritized Backlog for Full MVP

### BACKLOG-001: Enable Phase 2-5 in Configuration
**What is missing**: Phases 2-5 are compile-time disabled
**Why it matters for MVP**: Without these phases, NO business logic endpoints work
**Proof**: EVID-008, EVID-018 show 404s for all /api/v1/* endpoints
**Code Pointers**:
- Configuration: `apps/prismatic_perimeter_web/lib/perimeter_web/phase_guard.ex:28`
- Router conditionals: `apps/prismatic_perimeter_web/lib/perimeter_web/router.ex:60-98`
**Acceptance Criteria**:
- `curl -X POST http://localhost:4001/api/v1/asset-discovery -d '{"domain":"example.com"}'` returns 201 or 424
- `curl http://localhost:4001/api/v1/discoveries` returns 200
- Routes appear in `mix phx.routes` output

### BACKLOG-002: Fix MCP Connector Disable Logic
**What is missing**: MCP connector ignores PRISMATIC_MCP_DISABLED=1
**Why it matters for MVP**: Generates noise in logs, wastes resources
**Proof**: EVID-010 shows continuous connection refused errors
**Code Pointers**:
- Module: `PrismaticClaude.Bridges.McpConnector`
- Function: `handle_info/2` at line 252
**Acceptance Criteria**:
- No "Failed to connect" messages in logs when PRISMATIC_MCP_DISABLED=1
- Process doesn't start when disabled

### BACKLOG-003: Replace Mock Implementations in Dashboard
**What is missing**: Executive dashboard uses mock data
**Why it matters for MVP**: Dashboard shows fake metrics, not real discovery data
**Proof**: EVID-014 "Mock implementation - would fetch from database"
**Code Pointers**:
- Module: `PrismaticPerimeterWeb.Dashboard.ExecutiveDashboard`
- Functions: Multiple marked with "Mock implementation"
**Acceptance Criteria**:
- Dashboard displays actual count from perimeter_discoveries table
- Metrics reflect real asset counts

### BACKLOG-004: Implement Real Audit Signing
**What is missing**: Audit signer returns mock certificates
**Why it matters for MVP**: Cannot produce verifiable audit reports
**Proof**: EVID-014 "return mock certificate data"
**Code Pointers**:
- Module: `PrismaticPerimeterWeb.Reporting.AuditSigner`
- Functions: `get_signing_certificate/0`, `create_timestamp_token/1`
**Acceptance Criteria**:
- Generated reports contain valid digital signatures
- Timestamps are RFC 3161 compliant

### BACKLOG-005: Create Security Rating Tables
**What is missing**: Database tables for security ratings don't exist
**Why it matters for MVP**: Cannot persist security rating calculations
**Proof**: EVID-013 shows no security rating tables
**Code Pointers**:
- Migration needed in: `priv/repo/migrations/`
- Schema expected at: `PrismaticPerimeter.SecurityRating`
**Acceptance Criteria**:
- Table `perimeter_security_ratings` exists
- POST /api/v1/security-ratings persists to database

### BACKLOG-006: Create Compliance Tables
**What is missing**: Database tables for compliance assessments don't exist
**Why it matters for MVP**: Cannot track NIS2/ZKB compliance status
**Proof**: EVID-013 shows no compliance tables
**Code Pointers**:
- Migration needed in: `priv/repo/migrations/`
- Schema expected at: `PrismaticPerimeter.Compliance`
**Acceptance Criteria**:
- Table `perimeter_compliance_assessments` exists
- POST /api/v1/compliance persists assessments

### BACKLOG-007: Wire OSINT Providers (Shodan)
**What is missing**: Shodan integration referenced but not implemented
**Why it matters for MVP**: Limited asset discovery without OSINT enrichment
**Proof**: EVID-015 shows references, EVID-016 shows no API key
**Code Pointers**:
- Adapter stub: `PrismaticOsintSources.Adapters.Global.Shodan`
- Integration point: `NetworkAnalyzer.analyze_dns/2`
**Acceptance Criteria**:
- SHODAN_API_KEY environment variable is read
- Discovery includes Shodan-sourced IP/port data
- Graceful degradation if API key missing

### BACKLOG-008: Implement Evidence Replay
**What is missing**: Evidence packager returns `:replay_not_implemented`
**Why it matters for MVP**: Cannot demonstrate compliance through evidence replay
**Proof**: EVID-014 `{:error, :replay_not_implemented}`
**Code Pointers**:
- Module: `PrismaticPerimeterWeb.Reporting.EvidencePackager`
- Function: `replay_evidence/1`
**Acceptance Criteria**:
- Can replay packaged evidence to reproduce discovery
- Hash verification passes

### BACKLOG-009: Fix Quality Health Check Timeout
**What is missing**: Quality health check times out after 10 seconds
**Why it matters for MVP**: Health endpoint reports warnings instead of healthy
**Proof**: EVID-010 "Health check :quality timed out after 10000ms"
**Code Pointers**:
- Module: `PrismaticKernel.Health.Monitor`
- Function: `run_diagnostic_checks/1` at line 304
**Acceptance Criteria**:
- GET /health completes in under 1 second
- Health score is 100 when all services running

### BACKLOG-010: Add OpenAPI Spec for Business Endpoints
**What is missing**: OpenAPI spec only includes /health endpoint
**Why it matters for MVP**: SwaggerUI cannot test business logic endpoints
**Proof**: EVID-006 shows only GET /health in OpenAPI
**Code Pointers**:
- Spec module: `PrismaticPerimeterWeb.ApiSpec`
- Controllers need `operation` definitions
**Acceptance Criteria**:
- GET /api/perimeter/openapi.json includes all /api/v1/* endpoints
- SwaggerUI can execute discovery requests

### BACKLOG-011: Implement Vulnerability Tracking
**What is missing**: Vulnerability endpoints exist but no backing implementation
**Why it matters for MVP**: Cannot track CVEs for discovered assets
**Proof**: Phase 4 endpoints defined but no implementation found
**Code Pointers**:
- Controller needed: `PrismaticPerimeterWeb.VulnerabilityController`
- Schema needed: vulnerability tracking tables
**Acceptance Criteria**:
- GET /api/v1/vulnerabilities returns list
- Vulnerabilities linked to discovered assets

### BACKLOG-012: Implement Risk Scoring Engine
**What is missing**: Risk scoring endpoint exists but no calculation engine
**Why it matters for MVP**: Cannot provide risk scores for discovered assets
**Proof**: Router defines endpoint but no implementation
**Code Pointers**:
- Controller needed: `PrismaticPerimeterWeb.RiskScoringController`
- Module referenced: `PrismaticPerimeter.Risk.UnifiedScorer`
**Acceptance Criteria**:
- POST /api/v1/risk-score returns calculated score
- Score based on real asset/vulnerability data

## Configuration-Only Fixes (No Code Changes)

These can be fixed purely through configuration:

1. **Enable Phases**: Add to config/dev.exs:
   ```elixir
   config :prismatic_perimeter_web, :enabled_phases, [1, 2, 3, 4, 5]
   ```

2. **Add OSINT API Keys**: Set environment variables:
   ```bash
   export SHODAN_API_KEY=your_key_here
   export VIRUSTOTAL_API_KEY=your_key_here
   ```

## Code-Required Fixes

These require code changes:

- BACKLOG-002 through BACKLOG-012 all require code modifications
- Most critical: BACKLOG-002 (MCP fix), BACKLOG-003 (remove mocks)
- Database migrations needed: BACKLOG-005, BACKLOG-006

## Test Commands for Verification

After fixes, these commands should work:

```bash
# Discovery should work (201 or 424)
curl -X POST http://localhost:4001/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"domain":"example.com"}'

# List discoveries (200)
curl http://localhost:4001/api/v1/discoveries

# Security rating (201)
curl -X POST http://localhost:4001/api/v1/security-ratings \
  -H "Content-Type: application/json" \
  -d '{"domain":"example.com"}'

# Health check fast (200 in <1s)
time curl http://localhost:4001/health
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
