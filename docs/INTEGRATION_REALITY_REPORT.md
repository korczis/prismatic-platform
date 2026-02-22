# Prismatic Perimeter MVP - Integration Reality Report

**Generated**: 2026-02-02
**Platform**: Prismatic Perimeter EASM MVP
**Analysis Type**: Evidence-Based Runtime Integration Assessment

---

## Executive Summary

### Layer-Aware Architecture State

| Layer | Implementation State | Description |
|-------|---------------------|-------------|
| **HTTP/REST Controllers** | 100% STUB | All endpoints return hardcoded JSON responses |
| **Service Layer** | PARTIAL REAL | Real GenServer processes with actual business logic (Monitor, Aggregator, etc.) |
| **Wiring** | 0% CONNECTED | Controllers never call service modules |
| **Persistence** | EPHEMERAL ONLY | GenServer state used as runtime-only storage, lost on restart |
| **External Deps** | NOT CONFIGURED | OSINT API keys missing, DNS integration exists but not fully wired |

**Critical Finding**: System has REAL service implementations but HTTP layer returns 100% hardcoded responses. Services use ephemeral GenServer state as de facto storage with no persistence layer.

---

## Phase 1: Endpoint Implementation Evidence

### Security Ratings Controller

**POST `/api/v1/security-ratings`**
- **File**: `apps/prismatic_perimeter_web/lib/perimeter_web/controllers/security_rating_controller.ex`
- **Function**: `create/2` (lines 20-49)
- **Evidence**:
```elixir
response = %{
  domain: domain,
  rating: %{
    grade: "B",
    score: 780,  # HARDCODED
    industry_percentile: 72,  # HARDCODED
```
- **Real Service Available**: YES - `PrismaticPerimeterWeb.Reporting.SecurityRating.calculate/2`
- **Wired**: NO
- **Storage**: NONE

**GET `/api/v1/security-ratings/:domain`**
- **File**: Same as above
- **Function**: `show/2` (lines 68-83)
- **Evidence**:
```elixir
response = %{
  domain: domain,
  rating: %{
    grade: "B",  # HARDCODED regardless of domain
    score: 780,  # HARDCODED
```
- **Real Service Available**: YES - Same as above
- **Wired**: NO
- **Storage**: NONE

### Asset Discovery Controller

**POST `/api/v1/asset-discovery`**
- **File**: `apps/prismatic_perimeter_web/lib/perimeter_web/controllers/asset_discovery_controller.ex`
- **Function**: `create/2` (lines 19-35)
- **Evidence**:
```elixir
discovery_id = "disc_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"
# ...
assets_found: 0,  # ALWAYS ZERO
assets: [],       # ALWAYS EMPTY
```
- **Real Service Available**: YES - `PrismaticPerimeterWeb.AttackSurface.Monitor.discover/2`
- **Wired**: NO
- **Storage**: NONE - discovery_id generated but not stored anywhere

**GET `/api/v1/asset-discovery/:discovery_id`**
- **File**: Same as above
- **Function**: `show/2` (lines 50-76)
- **Evidence**:
```elixir
assets: [
  %{
    id: "asset_123",  # HARDCODED
    type: "domain",
    value: "api.example.com",  # HARDCODED
```
- **Real Service Available**: YES - Monitor GenServer with real DNS discovery via `PrismaticOsintNetwork.DNS`
- **Wired**: NO
- **Storage**: NONE - ignores discovery_id parameter

### Compliance Controller

**POST `/api/v1/compliance`**
- **File**: `apps/prismatic_perimeter_web/lib/perimeter_web/controllers/compliance_controller.ex`
- **Function**: `create/2` (lines 19-58)
- **Evidence**: Uses `Enum.random(70..95)` for scores (verified in original report)
- **Real Service Available**: YES - `PrismaticPerimeterWeb.Compliance.Assessor`
- **Wired**: NO
- **Storage**: NONE

### Risk Scoring Controller

**POST `/api/v1/risk-score`**
- **File**: `apps/prismatic_perimeter_web/lib/perimeter_web/controllers/risk_scoring_controller.ex`
- **Function**: `create/2` (lines 19-60)
- **Evidence**: Hardcoded risk score of 68 (verified in original report)
- **Real Service Available**: YES - `PrismaticPerimeterWeb.Risk.UnifiedScorer`
- **Wired**: NO
- **Storage**: NONE

### Vulnerabilities Controller

**GET `/api/v1/vulnerabilities`**
- **File**: `apps/prismatic_perimeter_web/lib/perimeter_web/controllers/vulnerability_controller.ex`
- **Function**: `index/2` (lines 24-60)
- **Evidence**: Single hardcoded CVE-2023-12345 example (verified in original report)
- **Real Service Available**: PARTIAL - CVE.Inference module exists
- **Wired**: NO
- **Storage**: NONE

---

## Phase 2: Service Layer Analysis

### AttackSurface.Monitor (`apps/prismatic_perimeter_web/lib/prismatic_perimeter/attack_surface/monitor.ex`)

**Real Implementation**: YES
- **Lines 389-451**: `do_discovery/2` function with actual DNS discovery
- **Line 469**: Integration with `NetworkDNS.analyze(domain, dns_opts)`
- **Lines 207-211**: Calls `PrismaticOsintNetwork.DNS` for real DNS analysis
- **Storage**: GenServer state only (lines 74-83 defstruct)
- **Registry**: Uses `PrismaticPerimeterWeb.TenantRegistry` for process lookup
- **DynamicSupervisor**: Spawns monitor processes under `MonitorSupervisor`

### ThreatIntelligence.Aggregator (`apps/prismatic_perimeter_web/lib/prismatic_perimeter/threat_intelligence/aggregator.ex`)

**Real Implementation**: YES
- **Lines 117-126**: Configured with 8 real OSINT adapters
```elixir
@feeds [
  {:virustotal, PrismaticOsintSources.Adapters.Global.VirusTotal, 1800},
  {:shodan, PrismaticOsintSources.Adapters.Global.Shodan, 3600},
  # ... 6 more real adapters
]
```
- **Storage**: GenServer state with TTL-based cache (line 128: `@cache_ttl_seconds 1800`)
- **External Dependencies**: Requires API keys for VirusTotal, Shodan, etc.

### Reporting.SecurityRating (`apps/prismatic_perimeter_web/lib/prismatic_perimeter/reporting/security_rating.ex`)

**Real Implementation**: YES
- **Line 207**: `AttackSurface.Monitor.get_current(domain)`
- **Line 215**: `ThreatIntelligence.Aggregator.query(domain)`
- **Lines 232-249**: Real scoring logic based on open ports
- **Storage**: NONE - calculates on demand

### MockScanner (`apps/prismatic_perimeter_web/lib/prismatic_perimeter/attack_surface/mock_scanner.ex`)

**Purpose**: Test data generator
- **Lines 32-46**: `generate_surface_data/2` creates realistic but fake data
- **Available**: YES
- **Used by Controllers**: NO

---

## Phase 3: Critical Integration Table

| Endpoint | HTTP Returns | Core Logic Exists | Wired | Persistent | External Deps | REAL? | Why Not Real |
|----------|--------------|-------------------|-------|------------|---------------|-------|--------------|
| POST /security-ratings | Hardcoded B/780 | ✅ SecurityRating.calculate | ❌ | ❌ | OSINT APIs | ❌ | Controller never calls service |
| GET /security-ratings/:domain | Hardcoded B/780 | ✅ Same as above | ❌ | ❌ | OSINT APIs | ❌ | Controller ignores domain param |
| POST /asset-discovery | Empty assets | ✅ Monitor.discover | ❌ | ❌ | DNS | ❌ | Controller never calls Monitor |
| GET /asset-discovery/:id | Single fake asset | ✅ Monitor.get_current | ❌ | ❌ | DNS | ❌ | No discovery state stored |
| GET /assets | Single fake asset | ✅ Monitor processes | ❌ | ❌ | None | ❌ | No query to real data |
| POST /compliance | Random scores | ✅ Assessor.assess | ❌ | ❌ | Frameworks | ❌ | Uses Enum.random instead |
| GET /compliance/:id | Static data | ✅ Assessor.get | ❌ | ❌ | None | ❌ | No assessment storage |
| POST /risk-score | Hardcoded 68 | ✅ UnifiedScorer | ❌ | ❌ | Multiple | ❌ | Controller returns static |
| GET /vulnerabilities | One fake CVE | ⚠️ CVE.Inference | ❌ | ❌ | CVE feeds | ❌ | Hardcoded example |
| GET /vulnerabilities/:id | Same fake CVE | ⚠️ CVE.Inference | ❌ | ❌ | CVE feeds | ❌ | Ignores ID parameter |

---

## Phase 4: Storage Mechanisms Analysis

| Method | Location | Usage | Persistence |
|--------|----------|-------|-------------|
| **GenServer State** | Monitor (line 66-83), Aggregator (line 112-114) | Runtime cache for discoveries, threat intel | Lost on process restart |
| **Registry** | TenantRegistry for monitor lookup | Process discovery only | Ephemeral |
| **DynamicSupervisor** | MonitorSupervisor | Process management | Ephemeral |
| **Process.put/get** | NONE FOUND | Not used | N/A |
| **ETS Tables** | NOT IMPLEMENTED | Would provide crash-safe storage | Not used |
| **PostgreSQL** | NOT CONNECTED | No Ecto repos defined | Not available |
| **Controller Hardcoding** | All controllers | 100% of HTTP responses | Static in code |

**Critical Issue**: GenServer state is being used as de facto storage but provides no persistence. System restart = total data loss.

---

## Phase 5: Blocking Dependencies for Fly.io

### P0 - Critical Blockers

1. **No Persistence Layer**
   - No database connections
   - No ETS tables configured
   - GenServer state lost on restart
   - Discovery IDs not stored

2. **Zero Controller-Service Wiring**
   - Controllers have the service modules aliased but never call them
   - 100% of responses are hardcoded in controller functions

3. **Missing API Configuration**
   - VirusTotal, Shodan, AlienVault OTX keys required
   - No environment variable loading
   - Services will fail silently without keys

4. **Umbrella Dependencies**
   - Requires `prismatic_osint_network` for DNS
   - Requires `prismatic_osint_sources` for threat intel
   - Not configured for standalone deployment

5. **No State Recovery**
   - No supervision tree restart strategies for data recovery
   - No checkpoint/restore mechanisms
   - No audit trail persistence

---

## Deployment Readiness Assessment

### What Works Today
- Health check endpoint
- OpenAPI/Swagger documentation
- Professional JSON response structures
- Supervision tree architecture

### What's Real But Not Connected
- AttackSurface.Monitor with DNS discovery
- ThreatIntelligence.Aggregator with 8 OSINT sources
- SecurityRating calculation logic
- Compliance assessment framework
- MockScanner for testing

### What Will Fail on Fly.io
1. **Every business endpoint** - returns static data only
2. **State persistence** - all data lost on restart
3. **External integrations** - no API keys configured
4. **Discovery tracking** - IDs generated but not stored
5. **Monitoring continuity** - GenServer state ephemeral

---

## Truth Statement

The Prismatic Perimeter MVP has **sophisticated service implementations** that are **NOT CONNECTED** to the HTTP layer. The system would deploy to Fly.io successfully but would only serve **hardcoded mock responses** with no real functionality. Real services exist but operate in isolation with ephemeral state.

**Time to Real MVP**:
- Minimum wiring (fail-fast): 1-2 days
- Basic persistence (ETS): 2-3 days
- Full integration with PostgreSQL: 1 week
- Production-ready with external services: 2 weeks

The fastest path to truth is:
1. Wire controllers to real services
2. Let endpoints fail explicitly when dependencies missing
3. Add minimal ETS persistence for discovery state
4. Configure API keys via environment variables
5. Deploy with explicit failure semantics

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
