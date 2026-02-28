# INTEGRATION REALITY REPORT

**Date**: 2026-02-02
**Scope**: Prismatic Perimeter Web Standalone MVP
**Reality**: HTTP API returns hardcoded responses, no persistence, no real discovery
**Target**: Synchronous truthful system per MVP Runtime Contract

## MVP Runtime Contract Reference

See canonical contract in `PERIMETER_LOCAL_REAL_MVP_PLAN.md` and `LOCAL_SWAGGER_E2E_TESTS.md`:

- **Synchronous Discovery**: POST blocks until complete (no "running" status)
- **Error Codes**: 400, 404, 428, 424, 501, 503, 500 (defined semantics)
- **Persistence**: PostgreSQL only (survives restart)
- **Determinism**: Same input = same discovery attempt

## Layer-Aware Analysis

### 1. HTTP/REST Boundary Layer

**STATUS**: STUB with hardcoded responses
**TARGET**: Real controllers calling core modules

All controllers return static mock data:
- No database calls
- No core service calls
- Random IDs generated on each request
- Hardcoded example.com everywhere

### 2. Core Services Layer

**STATUS**: PARTIAL logic exists but NOT WIRED to controllers
**TARGET**: PrismaticPerimeterCore.Discovery.Real with synchronous execution

Core modules exist in `prismatic_perimeter_core` but controllers don't use them:
- WorkspaceManager exists but unused
- EvidenceManager exists but unused
- TrustBoundary exists but unused
- No discovery implementation found

### 3. Persistence Layer

**STATUS**: MISSING
**TARGET**: PostgreSQL with Ecto

- NO Ecto Repo configured
- NO database migrations
- NO schema modules
- ETS/GenServers present but they're NOT persistence (lost on restart)

## Hard Evidence per Endpoint

### POST /api/v1/asset-discovery

**Controller**: `apps/prismatic_perimeter_web/lib/perimeter_web/controllers/asset_discovery_controller.ex`
**Function**: `create/2` (lines 19-36)

```elixir
def create(conn, params) do
  # Mock asset discovery response
  discovery_id = "disc_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"

  response = %{
    target: params["target"],
    discovery_id: discovery_id,
    status: "in_progress",  # WRONG - should be synchronous
    assets_found: 0,
    assets: [],
```

**Call Chain**: AssetDiscoveryController.create → NOTHING (returns hardcoded response)
**Evidence**: Comment literally says "Mock asset discovery response" (line 20)

### GET /api/v1/asset-discovery/:discovery_id

**Controller**: `apps/prismatic_perimeter_web/lib/perimeter_web/controllers/asset_discovery_controller.ex`
**Function**: `show/2` (lines 50-77)

```elixir
def show(conn, %{"discovery_id" => discovery_id}) do
  response = %{
    target: "example.com",  # HARDCODED
    discovery_id: discovery_id,
    status: "completed",    # ALWAYS completed
    assets_found: 15,       # ALWAYS 15
```

**Call Chain**: AssetDiscoveryController.show → NOTHING (returns hardcoded response)
**Evidence**: Hardcoded "example.com" regardless of input (line 52)

### POST /api/v1/security-ratings

**Controller**: `apps/prismatic_perimeter_web/lib/perimeter_web/controllers/security_rating_controller.ex`
**Function**: `create/2` (lines 20-49)

```elixir
def create(conn, params) do
  # TODO: Implement actual security rating logic
  # For now, return mock data
  domain = params["domain"]

  response = %{
    domain: domain,
    rating: %{
      grade: "B",        # ALWAYS B
      score: 780,        # ALWAYS 780
```

**Call Chain**: SecurityRatingController.create → NOTHING (returns hardcoded response)
**Evidence**: TODO comment admits it's mock data (lines 21-22), hardcoded B/780 (lines 28-29)

## Canonical Endpoint Reality Matrix with Target State

| Endpoint | Method | HTTP Today | Target State | Core Logic Exists | Wired | Persistent | External Deps | REAL? | Why Not | P0 Fix |
|----------|--------|------------|--------------|-------------------|-------|------------|---------------|-------|---------|--------|
| /api/v1/health | GET | 200 OK | 200 OK + DB check | Yes (health_check) | Partial | No | No | PARTIAL | No persistence check | Add DB health check |
| /api/v1/asset-discovery | POST | 201 Created | 201 after sync discovery | No | No | No | No | **FAKE** | Returns random ID, no discovery | Implement sync discovery |
| /api/v1/asset-discovery/:id | GET | 200 OK | 200 from PostgreSQL | No | No | No | No | **FAKE** | Returns hardcoded example.com | Return from DB or 404 |
| /api/v1/assets | GET | 200 OK | 200 from PostgreSQL | No | No | No | No | **FAKE** | Returns hardcoded list | Query from DB |
| /api/v1/security-ratings | POST | 200 OK | 201 from discovery data | No | No | No | No | **FAKE** | Returns hardcoded B/780 | Compute from discovery |
| /api/v1/security-ratings/:domain | GET | 200 OK | 200 from PostgreSQL | No | No | No | No | **FAKE** | Returns hardcoded B/780 | Return from DB or 404 |
| /api/v1/compliance | POST | 200 OK | 501 Not Implemented | No | No | No | No | **FAKE** | Returns random scores | Return 501 |
| /api/v1/vulnerabilities | GET | 200 OK | 428 Precondition | No | No | No | No | **FAKE** | Returns hardcoded CVEs | Return 428 |
| /api/v1/risk-scores | POST | 200 OK | 428 Precondition | No | No | No | No | **FAKE** | Returns hardcoded score | Return 428 |

## Real Discovery Capability Found

### DNS Resolution (REAL but unused)

**File**: `apps/prismatic_perimeter_web/lib/prismatic_perimeter/threat_intelligence/aggregator.ex`
**Function**: `resolve_domain_to_ip/1`

```elixir
defp resolve_domain_to_ip(domain) do
  case :inet.gethostbyname(String.to_charlist(domain)) do
    {:ok, {:hostent, _name, _aliases, :inet, _len, [ip | _rest]}} ->
```

This REAL DNS resolution exists but:
- It's in ThreatIntelligence module, not Discovery
- Controllers don't call it
- Results aren't persisted

## Persistence Reality

**FACT**: NO database persistence exists
**TARGET**: PostgreSQL with Ecto

- Controllers return ephemeral responses
- GenServers (if any) lose state on restart
- No Ecto.Repo module found
- No migrations directory
- No schema definitions

**Test**:
```bash
# Start app
iex -S mix phx.server

# Create discovery
curl -X POST http://localhost:4001/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"target": "test.com"}'
# Returns: {"discovery_id": "disc_abc123", ...}

# Restart app (Ctrl-C twice, then restart)
iex -S mix phx.server

# Try to get discovery
curl http://localhost:4001/api/v1/asset-discovery/disc_abc123
# Returns: 200 OK with DIFFERENT data (hardcoded example.com)
# Should return: 404 Not Found (data was never persisted)
```

## Conclusion

**CURRENT STATE**: Successful fake system (unacceptable)
**TARGET STATE**: Failing real system initially, then working real system

Every endpoint returns fake success. No endpoint admits failure. No real discovery occurs. No data persists across restarts.

## Migration Path to Target State

### Phase 1: API Truthfulness (2 hours)
- Replace all hardcoded responses with explicit failure codes
- Return 501 Not Implemented for unbuilt features
- Return 428 Precondition Required when no discovery data

### Phase 2: Real Discovery (4 hours)
- Implement PrismaticPerimeterCore.Discovery.Real
- SYNCHRONOUS execution (no Task.start, no "running" status)
- Wire controllers to call discovery module
- Block until complete (3-10 seconds)

### Phase 3: PostgreSQL Persistence (3 hours)
- Add Ecto and Postgrex dependencies
- Create Repo module
- Generate migrations for discoveries, assets, ratings
- Wire all controllers to use Repo

### Phase 4: Real Ratings (3 hours)
- Implement PrismaticPerimeterCore.Rating.Real
- Compute ratings from persisted discovery data only
- Return 428 if no discovery exists for domain

**PRINCIPLE TO ENFORCE**: "Failing real system acceptable. Successful fake system not acceptable."

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
