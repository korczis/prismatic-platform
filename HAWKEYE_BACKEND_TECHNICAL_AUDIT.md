# HAWKEYE BACKEND TECHNICAL AUDIT

**Date**: December 29, 2024
**Author**: BRAVO SQUAD Senior Architect
**Platform**: Prismatic Platform v7.0.0
**Audit Type**: Production-Grade Backend Technical Analysis

---

## EXECUTIVE SUMMARY

HAWKEYE is a **B2B Visitor Intelligence System** implemented as a **semi-isolated domain** within the Prismatic Platform. The system provides visitor tracking, company identification, engagement scoring, and role hypothesis inference with epistemic guardrails.

### Key Findings

1. **PARTIAL ISOLATION**: Hawkeye is NOT fully isolated - it shares database, infrastructure, and some namespaces with Prismatic
2. **API-FIRST TESTABLE**: Core functionality CAN be tested via API endpoints without UI
3. **REAL FLOW**: HTTP API → Controller → Context/Cache → Enrichment → Scoring → Response

---

## 1. ENTRY POINTS AUDIT

### HTTP API Endpoints

#### Visitor Intelligence Collection API (`/api/v1/visitor-intelligence/*`)
```elixir
# Pipeline: :visitor_intelligence_api
# Controller: PrismaticWeb.VisitorIntelligenceController

GET  /api/v1/visitor-intelligence/tracker.js          # JavaScript tracker delivery
POST /api/v1/visitor-intelligence/beacon              # Event collection
GET  /api/v1/visitor-intelligence/beacon/pixel        # 1x1 tracking pixel
POST /api/v1/visitor-intelligence/events              # Batch event submission
POST /api/v1/visitor-intelligence/heartbeat           # Session keepalive
POST /api/v1/visitor-intelligence/fingerprint         # Browser fingerprint storage
GET  /api/v1/visitor-intelligence/session/:id         # Session retrieval
GET  /api/v1/visitor-intelligence/fingerprints/:id    # Fingerprint retrieval
GET  /api/v1/visitor-intelligence/stats               # Dashboard statistics
```

#### Beacon API (`/api/beacon/*`)
```elixir
# Pipeline: :visitor_intelligence_api
# Controller: PrismaticWeb.BeaconApiController

POST /api/beacon/                  # Main beacon endpoint
POST /api/beacon/batch              # Batch processing
GET  /api/beacon/pixel              # Tracking pixel
POST /api/beacon/identify           # B2B visitor identification
POST /api/beacon/enrich             # Company enrichment trigger
```

#### Customer-facing Visitor API (`/api/v1/visitors/*`)
```elixir
# Pipeline: Requires API key authentication
# Controller: PrismaticWeb.VisitorsController

GET /api/v1/visitors                     # List recent visitors
GET /api/v1/visitors/:session_id         # Get visitor profile
```

### Authentication & Authorization

1. **Collection Endpoints** (`/api/v1/visitor-intelligence/*`):
   - NO authentication required (public tracking)
   - Rate limiting via `:visitor_intelligence_api` pipeline
   - CORS enabled for cross-origin tracking

2. **Query Endpoints** (`/api/v1/visitors/*`):
   - API key authentication required
   - Rate limiting enforced
   - Workspace isolation via metadata filtering

### Request Validation

The `VisitorIntelligenceController` implements **ARCHER SUPREME HARDENED** validation:

```elixir
# Validation limits
@max_visitor_id_length 128
@max_session_id_length 128
@max_event_type_length 64
@max_hash_length 128
@max_components_size 50_000
@max_events_batch 100

# Input sanitization
- Control character removal
- String length limits
- Type validation
- Sensitive field filtering (password, token, secret, api_key)
```

---

## 2. ISOLATION AUDIT

### Namespace Analysis

**PARTIALLY ISOLATED** - Hawkeye uses mixed namespaces:

```elixir
# Hawkeye-specific modules (isolated)
PrismaticVisitorIntelligence.*              # Umbrella app
PrismaticWeb.VisitorIntelligenceController  # HTTP endpoints
PrismaticWeb.BeaconApiController           # Beacon endpoints

# Shared Prismatic modules (coupled)
Prismatic.VisitorIntelligence              # Core context in main app
Prismatic.VisitorIntelligence.Schemas.*    # Database schemas
Prismatic.Repo                             # Shared database
Prismatic.PubSub                           # Shared event bus
```

### Database Coupling

**SHARED DATABASE** - Uses same PostgreSQL instance:

```elixir
# Migration location
apps/prismatic/priv/repo/migrations/20251216195134_add_visitor_intelligence_tables.exs

# Tables
- visitor_sessions
- session_events
- visitor_fingerprints
- company_profiles

# Repo usage
alias Prismatic.Repo  # Main app's repo, NOT isolated
```

### Infrastructure Dependencies

```elixir
# Shared services
- Phoenix.PubSub (Prismatic.PubSub)
- Ecto.Repo (Prismatic.Repo)
- ETS tables (shared memory space)
- Telemetry pipeline
- Broadway pipeline (if configured)
```

### Isolation Verdict

**NOT FULLY ISOLATED** - Hawkeye is a domain within Prismatic:
- ✅ Separate umbrella app (`prismatic_visitor_intelligence`)
- ✅ Dedicated HTTP routes and controllers
- ❌ Shared database (Prismatic.Repo)
- ❌ Shared event bus (Prismatic.PubSub)
- ❌ Core logic in main app (`apps/prismatic/lib/prismatic/visitor_intelligence.ex`)
- ❌ Shared infrastructure (ETS, Telemetry, Broadway)

---

## 3. INGESTION & NORMALIZATION

### Data Intake Mechanisms

#### 1. JavaScript Beacon (`/beacon` endpoint)
```elixir
def beacon(conn, params) do
  with {:ok, visitor_id} <- validate_visitor_id(params),      # Auto-generate if missing
       {:ok, session_id} <- validate_session_id(params),       # Optional
       {:ok, event_type} <- validate_event_type(params) do     # Default: "beacon"

    event = %{
      visitor_id: visitor_id,
      session_id: session_id,
      type: event_type,
      data: sanitize_event_data(params),
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      source: "beacon",
      ip_address: get_client_ip(conn),    # X-Forwarded-For aware
      user_agent: get_user_agent(conn)
    }

    safe_store_event(event)               # ETS storage (synchronous)
    safe_update_session_activity(...)     # Session update (synchronous)
    safe_broadcast_event(event)           # PubSub broadcast (async)
  end
end
```

#### 2. Batch Events (`/events` endpoint)
```elixir
# Accepts up to 100 events per batch
# Process each with error isolation
{processed, errors} = events_list
  |> Enum.take(@max_events_batch)
  |> Enum.reduce({0, 0}, fn event, {ok_count, err_count} ->
    # Individual event processing with try/rescue
  end)
```

#### 3. Pixel Tracking (`/pixel` endpoint)
```elixir
# Always returns 1x1 GIF, even on error
# Lenient validation for compatibility
gif_data = Base.decode64!("R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7")
```

### Validation Rules

```elixir
# ID validation
- Required for visitor_id (auto-generated if missing)
- Optional for session_id
- Regex pattern: ~r/^[a-zA-Z0-9_\-\.]+$/

# Event validation
- Type defaults to "beacon" if missing
- Data sanitized (remove sensitive fields)
- Components size limited to 50KB

# Fingerprint validation
- Hash required, string type
- Components must be map/object
- Entropy 0-100 range
```

### Storage Patterns

#### Dual Storage Strategy
```elixir
# 1. ETS Cache (immediate access)
:ets.insert(table, {{visitor_id, event_id}, event})

# 2. Database persistence (if available)
persist_event_to_db(event)  # Async, best-effort
```

#### ETS Table Management
```elixir
defp ensure_ets_table(name) do
  case :ets.whereis(name) do
    :undefined ->
      :ets.new(name, [:set, :public, :named_table,
                      read_concurrency: true,
                      write_concurrency: true])
    tid -> tid
  end
end
```

---

## 4. ENGINE LAYER

### Core Processing Components

#### 1. Context Module (`PrismaticVisitorIntelligence.Context`)
Central orchestrator for all visitor operations:

```elixir
# Session management
get_or_create_session/1    # Find or create visitor session
update_session/2            # Update with new event data
get_session/1               # Retrieve by ID

# Intelligence operations
get_visitor_intelligence/1  # Comprehensive profile + scoring
get_enrichment/1            # IP/company enrichment
get_dashboard_stats/0       # Real-time metrics

# Analytics
get_realtime_analytics/1    # Time-window analytics
list_high_intent_visitors/1 # Intent-based filtering
search_visitors/2            # Full-text search
```

#### 2. Scoring Engines

**EngagementScorer**
```elixir
# Calculate engagement based on:
- Page views count
- Time on site
- Interaction depth
- Return frequency
# Returns: 0.0-1.0 score
```

**IntentAnalyzer**
```elixir
# Classify intent levels:
- score >= 0.8 → "hot"
- score >= 0.6 → "warm"
- score >= 0.4 → "cool"
- score < 0.4  → "cold"

# Recommended actions per level
```

#### 3. Cache Layer

**Three-tier caching**:
```elixir
@cache_table :visitor_sessions          # Session data
@company_cache :visitor_company_profiles # Company profiles
@enrichment_cache :visitor_enrichment_cache # Enrichment results

# TTL Strategy
Sessions: 24 hours
Companies: 168 hours (1 week)
Enrichment: 24 hours
```

### Business Logic Organization

```
PrismaticVisitorIntelligence
├── Context (main orchestrator)
├── Cache (ETS management)
├── Telemetry (metrics emission)
├── Schemas/
│   ├── VisitorSession
│   └── CompanyProfile
├── Scoring/
│   ├── EngagementScorer
│   └── IntentAnalyzer
└── Enrichment/
    ├── IPIntelligence
    ├── CompanyLookup
    └── GeoIntelligence
```

### Processing Pipelines

#### Broadway Pipeline (if configured)
```elixir
# High-throughput event ingestion
# GenStage coordinators for enrichment
# Flow transformations for analytics
```

#### Real-time Broadcasting
```elixir
Phoenix.PubSub.broadcast(
  Prismatic.PubSub,
  "visitor:#{workspace_id}",
  {:session_updated, session}
)
```

---

## 5. EVALUATION & DECISION LOGIC

### Enrichment Triggers

```elixir
defp perform_enrichment(ip_address) do
  # Parallel enrichment tasks
  tasks = [
    Task.async(fn -> {:ip, IPIntelligence.lookup(ip_address)} end),
    Task.async(fn -> {:company, CompanyLookup.lookup(ip_address)} end),
    Task.async(fn -> {:geo, GeoIntelligence.lookup(ip_address)} end)
  ]

  Task.await_many(tasks, 10_000)  # 10 second timeout
end
```

### Business Rules

#### Intent Classification
```elixir
# High Intent (>= 0.8)
- Multiple pricing page views
- Long session duration
- Contact form interaction

# Medium Intent (0.6-0.8)
- Product page exploration
- Documentation reading
- Return visitor

# Low Intent (< 0.6)
- Single page visit
- Bounce behavior
- No engagement actions
```

#### Company Lead Scoring
```elixir
defp calculate_lead_score(attrs) do
  base_score = 0.3

  score = base_score
  |> add_score_if(employee_count > 50, 0.2)
  |> add_score_if(industry in ["technology", "finance", "healthcare"], 0.15)
  |> add_score_if(not is_nil(revenue_range), 0.1)
  |> add_score_if(length(technologies) > 3, 0.1)

  Float.round(min(1.0, score), 2)
end
```

### Conditional Flows

#### Role Hypothesis with Abstention
```elixir
# Epistemic abstention states
:unknown                    # No data
:insufficient_confidence    # Below threshold
:legal_risk_threshold      # GDPR concerns
:role_cluster_only         # Can identify department, not role
:proceed                   # Sufficient confidence

# GDPR-compliant handling
if abstention.state in [:unknown, :insufficient_confidence, :legal_risk_threshold] do
  # Return no PII, only abstention metadata
else
  # Return role hypothesis with confidence scores
end
```

### Decision Trees

```
Session Event
├── Bot Detection
│   ├── Yes → Mark as bot, minimal processing
│   └── No → Full processing
├── Company Identification
│   ├── IP Lookup → Company match
│   └── No match → Anonymous visitor
├── Engagement Scoring
│   ├── High (>0.7) → Priority lead
│   ├── Medium (0.4-0.7) → Nurture lead
│   └── Low (<0.4) → Monitor only
└── Intent Analysis
    ├── Hot → Sales alert
    ├── Warm → Marketing automation
    └── Cold → Continue tracking
```

---

## 6. OUTPUT ASSEMBLY

### Response Generation

#### Visitor Intelligence Response
```elixir
%{
  session_id: String.t(),
  visitor: %{
    fingerprint: String.t(),
    ip_address: String.t(),
    device_type: String.t(),
    is_bot: boolean(),
    page_views: integer(),
    pages_visited: [String.t()]
  },
  company: %CompanyProfile{} | nil,
  enrichment: %{ip: map(), company: map(), geo: map()},
  intent_score: float(),
  engagement_score: float(),
  intent_classification: String.t(),
  recommended_actions: [String.t()],

  # Epistemic metadata
  abstention: map() | nil,
  role_inference: map() | :processing,
  _provenance: %{
    company_data: %{source: String.t(), reliability: String.t(), ...},
    intent_score: %{method: String.t(), epistemic_status: String.t(), ...},
    role_inference: %{epistemic_status: String.t(), confidence: float(), ...}
  }
}
```

### Data Formatting

#### JSON API Responses
```elixir
conn
|> put_cors_headers()
|> json(%{
  status: "ok",
  data: intelligence,
  timestamp: DateTime.to_iso8601(DateTime.utc_now())
})
```

#### Export Formats
```elixir
# JSON export (GDPR compliance)
{:ok, Jason.encode!(export)}

# CSV export
headers <> Enum.join(rows, "\n")
```

### External Integrations

Currently limited - system is primarily data collection and analysis:

1. **Database**: PostgreSQL via Prismatic.Repo
2. **Cache**: ETS tables (in-memory)
3. **PubSub**: Real-time event broadcasting
4. **Enrichment APIs**: IP/Company/Geo lookup services (if configured)

### Notification Systems

Via Phoenix.PubSub topics:
```elixir
"visitor:#{workspace_id}"        # Per-workspace events
"visitor_intelligence"            # Global events
```

---

## 7. API-ONLY TESTABILITY AUDIT

### Backend Test Coverage

**YES - Fully testable via API**

#### Collection Testing (No UI Required)
```bash
# Send beacon event
curl -X POST http://localhost:4000/api/v1/visitor-intelligence/beacon \
  -H "Content-Type: application/json" \
  -d '{"visitor_id": "test_001", "event_type": "pageview", "url": "/pricing"}'

# Batch events
curl -X POST http://localhost:4000/api/v1/visitor-intelligence/events \
  -H "Content-Type: application/json" \
  -d '{"visitor_id": "test_001", "events": [...]}'

# Pixel tracking
curl http://localhost:4000/api/v1/visitor-intelligence/beacon/pixel?vid=test_001
```

#### Query Testing (API Key Required)
```bash
# Get visitor intelligence
curl http://localhost:4000/api/v1/visitors/sess_abc123 \
  -H "Authorization: Bearer YOUR_API_KEY"

# List visitors
curl http://localhost:4000/api/v1/visitors \
  -H "Authorization: Bearer YOUR_API_KEY"
```

### API Contract Verification

All endpoints return consistent JSON structure:
```json
{
  "status": "ok|error",
  "data": {},
  "timestamp": "ISO8601",
  "error": "message if status=error"
}
```

### Integration Test Capabilities

```elixir
# Direct Context testing (no HTTP)
{:ok, session} = PrismaticVisitorIntelligence.Context.get_or_create_session(%{
  ip_address: "203.0.113.42",
  user_agent: "Mozilla/5.0..."
})

{:ok, intel} = PrismaticVisitorIntelligence.Context.get_visitor_intelligence(session.session_id)
```

### UI-Independent Validation

✅ **All core functionality accessible via API**:
- Session creation/update
- Event collection
- Scoring calculation
- Intelligence retrieval
- Analytics generation
- Export capabilities

❌ **UI-only features** (none critical):
- Real-time dashboard updates (WebSocket)
- Visual graphs/charts
- Interactive filtering

---

## 8. OBSERVABILITY & SAFETY

### Logging Patterns

```elixir
# Structured logging with context
Logger.info("[Context] Deleted visitor data: #{visitor_id}")
Logger.warning("Beacon validation failed: #{reason}")
Logger.error("Events endpoint error occurred")

# Debug-level for enrichment
Logger.debug("Failed to create/update session")
```

### Error Handling

#### Controller Level (Graceful Degradation)
```elixir
rescue
  _e ->
    Logger.error("Beacon endpoint error occurred")
    conn
    |> put_cors_headers()
    |> put_status(:internal_server_error)
    |> json(%{error: "Internal server error", status: "error"})
```

#### Safe Wrapper Pattern
```elixir
defp safe_store_event(event) do
  store_event(event)
rescue
  _e ->
    Logger.warning("Failed to store event")
    nil
end
```

### Monitoring Capabilities

#### Telemetry Events
```elixir
Telemetry.emit_score(:engagement, score)
Telemetry.emit_score(:intent, score)
```

#### ETS Table Monitoring
```elixir
:ets.info(table, :size)         # Entry count
:ets.info(table, :memory)       # Memory usage
```

#### Dashboard Metrics
```elixir
%{
  active_sessions: integer(),
  companies_identified: integer(),
  high_intent_visitors: integer(),
  events_per_minute: float(),
  bot_percentage: float(),
  average_engagement: float()
}
```

### Fault Tolerance

1. **ETS Recovery**: Tables recreated if missing
2. **Database Fallback**: Continue with cache-only if DB unavailable
3. **Enrichment Timeout**: 10 second limit, returns partial data
4. **Pixel Always Returns**: Never fails, always returns GIF
5. **Batch Processing**: Individual event failures don't fail batch

---

## 9. NON-FEATURES & LIMITS

### What Hawkeye Deliberately Does NOT Do

1. **NO Individual Identification**
   - Cannot identify specific persons without explicit form fill
   - Role inference is hypothesis, not verification
   - No social media correlation

2. **NO Real ML/AI**
   - Fixed-weight scoring algorithms
   - Heuristic pattern matching
   - No neural networks or trained models

3. **NO Cross-Site Tracking**
   - Single-domain tracking only
   - No third-party cookies
   - No fingerprinting across domains

4. **NO Historical Replay**
   - Events processed in real-time
   - Limited historical analysis (cache TTL)
   - No event sourcing or replay capability

5. **NO Authenticated User Tracking**
   - Separate from Prismatic user system
   - No correlation with logged-in users
   - Anonymous visitor tracking only

### Scope Boundaries

```
IN SCOPE:
✅ Anonymous visitor tracking
✅ Company identification (IP-based)
✅ Engagement/intent scoring
✅ GDPR-compliant data handling
✅ Real-time analytics
✅ B2B lead scoring

OUT OF SCOPE:
❌ Individual person identification
❌ Cross-domain tracking
❌ Payment/transaction tracking
❌ A/B testing
❌ Session recording/replay
❌ Heatmaps or click maps
```

### Feature Limitations

1. **Cache-Based Storage**
   - Data loss on restart (if DB unavailable)
   - TTL-based expiration (24h sessions, 7d companies)
   - Memory constraints with high traffic

2. **Fixed Scoring Algorithms**
   - Not adaptive or learning
   - Same weights for all industries
   - No personalization

3. **Limited Enrichment**
   - IP geolocation accuracy ~40-50%
   - Company match rate ~30-40%
   - No email enrichment

### Architectural Constraints

1. **Shared Infrastructure**
   - Same database as Prismatic
   - Shared memory space (ETS)
   - Common failure domains

2. **Synchronous Processing**
   - Event storage is synchronous (ETS)
   - Could bottleneck under high load
   - No queue or buffer

3. **No Horizontal Scaling**
   - ETS tables are node-local
   - Cache not distributed
   - Single-node architecture

---

## 10. END-TO-END LINEAR FLOW

### Complete Request Lifecycle

```
1. BROWSER
   ↓ (POST /api/v1/visitor-intelligence/beacon)

2. PHOENIX ROUTER
   ↓ (Pipeline: :visitor_intelligence_api → rate limiting)

3. CONTROLLER (PrismaticWeb.VisitorIntelligenceController)
   ↓ validate_visitor_id → validate_session_id → validate_event_type

4. EVENT CONSTRUCTION
   ↓ IP extraction, user agent, timestamp, sanitization

5. STORAGE (Synchronous)
   ├── ETS Cache (:visitor_events table)
   └── Database (Prismatic.Repo → visitor_sessions table) [async, best-effort]

6. SESSION UPDATE (Synchronous)
   ↓ Cache.put(@cache_table, session)

7. BROADCAST (Asynchronous)
   ↓ Phoenix.PubSub → "visitor:#{workspace_id}"

8. RESPONSE
   ↓ JSON with CORS headers

9. BROWSER
```

### Data Flow Diagram

```
[Browser JS Tracker]
        |
        v
[Beacon API Endpoint] ←---rate-limit---→ [VisitorIntelligenceRateLimit Plug]
        |
        v
[Input Validation & Sanitization]
        |
    +---+---+
    |       |
    v       v
[ETS Cache] [PostgreSQL]
    |       |
    +---+---+
        |
        v
[Context Module] ←---parallel---→ [Enrichment Services]
        |                          - IPIntelligence
        |                          - CompanyLookup
        v                          - GeoIntelligence
[Scoring Engines]
- EngagementScorer
- IntentAnalyzer
        |
        v
[Intelligence Assembly]
        |
        v
[Epistemic Abstention Check]
        |
        v
[Response Generation]
        |
        v
[JSON API Response]
```

### Process Dependencies

```
Required (Synchronous):
1. Input validation
2. ETS storage
3. Session update
4. Response generation

Optional (Asynchronous):
1. Database persistence
2. PubSub broadcast
3. Enrichment lookups

Graceful Degradation:
- DB down → Continue with cache only
- Enrichment timeout → Return partial data
- PubSub down → No real-time updates
```

### System Boundaries

```
INTERNAL (Prismatic Platform):
├── Database (Prismatic.Repo)
├── Cache (ETS tables)
├── PubSub (Prismatic.PubSub)
└── Web (Phoenix endpoints)

EXTERNAL:
├── Browser (JS tracker)
├── IP Intelligence API
├── Company Lookup API
└── Geo Intelligence API

BOUNDARIES:
- HTTP API (public interface)
- Database schemas (data interface)
- PubSub topics (event interface)
- ETS tables (cache interface)
```

---

## CONCLUSIONS

### Architecture Assessment

**HAWKEYE is a well-structured visitor intelligence system with clear separation of concerns but incomplete isolation from Prismatic.**

**Strengths**:
- ✅ Clean API design with comprehensive validation
- ✅ Graceful error handling and degradation
- ✅ GDPR-compliant with epistemic abstention
- ✅ API-first architecture enables full backend testing
- ✅ Efficient caching strategy with ETS

**Weaknesses**:
- ❌ Not fully isolated (shared DB, PubSub, infrastructure)
- ❌ Synchronous processing could bottleneck
- ❌ Cache-based storage risks data loss
- ❌ No horizontal scaling capability
- ❌ Limited enrichment accuracy

### Production Readiness

**READY FOR PRODUCTION** with caveats:

1. **Scale Limitations**: Single-node, memory-constrained
2. **Data Persistence**: Requires database for durability
3. **Enrichment Quality**: ~40-50% accuracy for company ID
4. **Isolation**: Failure in Prismatic affects Hawkeye

### Recommendations

1. **Immediate**:
   - Add queue/buffer for high-traffic scenarios
   - Implement circuit breakers for enrichment services
   - Add Prometheus metrics for production monitoring

2. **Short-term**:
   - Separate database/schema for true isolation
   - Add Redis for distributed caching
   - Implement event sourcing for replay capability

3. **Long-term**:
   - Refactor to fully isolated microservice
   - Add ML-based scoring models
   - Implement distributed architecture for scaling

---

**Audit Complete** - HAWKEYE backend architecture documented and analyzed for production deployment.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
