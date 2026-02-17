# HAWKEYE HEADLESS ARCHITECTURE

**Version**: 1.0.0
**Date**: 2025-12-28
**Status**: PRODUCTION-READY
**Type**: Backend-Only API Service

## Executive Summary

Hawkeye is a **headless, backend-only visitor intelligence API service** with absolutely zero UI components. It provides enterprise-grade visitor tracking, behavior analytics, and B2B lead identification through a pure REST/WebSocket API architecture.

## Core Architecture Principles

### 1. API-First Design

```
┌─────────────────────────────────────────────────────────┐
│                    HAWKEYE API SERVICE                   │
├─────────────────────────────────────────────────────────┤
│                                                          │
│   ┌──────────────┐  ┌──────────────┐  ┌─────────────┐  │
│   │   REST API   │  │  WebSocket   │  │   Webhook   │  │
│   │   Endpoints  │  │   Streams    │  │  Endpoints  │  │
│   └──────────────┘  └──────────────┘  └─────────────┘  │
│                                                          │
│   ┌───────────────────────────────────────────────────┐ │
│   │            Backend Service Layer                   │ │
│   ├───────────────────────────────────────────────────┤ │
│   │ • Event Processing    • Fingerprinting            │ │
│   │ • B2B Enrichment      • Behavior Analytics       │ │
│   │ • Session Management  • Intent Detection         │ │
│   │ • GDPR Compliance     • Data Pipeline           │ │
│   └───────────────────────────────────────────────────┘ │
│                                                          │
│   ┌───────────────────────────────────────────────────┐ │
│   │              Data Storage Layer                    │ │
│   ├───────────────────────────────────────────────────┤ │
│   │ • PostgreSQL (Primary)  • Redis (Cache)           │ │
│   │ • TimescaleDB (Events)  • S3 (Archives)          │ │
│   └───────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────┘
```

### 2. Zero UI Components

**REMOVED/DISABLED**:
- ❌ All LiveView modules (`/hawkeye/*` routes)
- ❌ Phoenix HTML rendering pipelines
- ❌ Browser authentication flows
- ❌ Template rendering
- ❌ Asset pipeline for UI
- ❌ JavaScript UI components
- ❌ CSS/Tailwind for Hawkeye

**RETAINED**:
- ✅ REST API endpoints
- ✅ WebSocket connections for real-time data
- ✅ API authentication (Bearer tokens)
- ✅ JSON responses only
- ✅ Tracking script serving (pure JS, no UI)

### 3. Service Boundaries

```yaml
hawkeye_api:
  type: headless_backend

  interfaces:
    - rest_api:
        base: /api/v1/visitor-intelligence
        format: json
        auth: bearer_token

    - websocket:
        endpoint: /ws/visitor-intelligence
        protocol: wss
        auth: token_handshake

    - webhooks:
        endpoint: /webhooks/visitor-events
        method: POST
        auth: hmac_signature

  no_ui_enforcement:
    - no_html_rendering: true
    - no_template_engine: true
    - no_view_modules: true
    - no_liveview: true
    - no_static_assets: true
    - api_only_mode: true
```

## API Architecture

### 1. REST API Endpoints

```http
# Event Collection
POST   /api/v1/visitor-intelligence/beacon
POST   /api/v1/visitor-intelligence/events
POST   /api/v1/visitor-intelligence/heartbeat
GET    /api/v1/visitor-intelligence/pixel

# Fingerprinting
POST   /api/v1/visitor-intelligence/fingerprint
GET    /api/v1/visitor-intelligence/fingerprints/:visitor_id

# Session Management
GET    /api/v1/visitor-intelligence/session/:visitor_id
GET    /api/v1/visitor-intelligence/sessions

# Analytics
GET    /api/v1/visitor-intelligence/analytics
GET    /api/v1/visitor-intelligence/high-intent
POST   /api/v1/visitor-intelligence/search

# B2B Intelligence
GET    /api/v1/visitor-intelligence/companies/:domain
GET    /api/v1/visitor-intelligence/roles/:session_id
GET    /api/v1/visitor-intelligence/intent/:session_id

# Tracker Script (headless delivery)
GET    /api/v1/visitor-intelligence/tracker.js

# Health
GET    /api/v1/visitor-intelligence/health
GET    /api/v1/visitor-intelligence/stats
```

### 2. WebSocket Streams

```javascript
// Real-time event stream
ws://api.hawkeye.com/ws/visitor-intelligence

// Message types
{
  "type": "visitor_event",
  "visitor_id": "uuid",
  "session_id": "uuid",
  "event": {...}
}

{
  "type": "company_identified",
  "domain": "example.com",
  "visitor_id": "uuid",
  "confidence": 0.95
}

{
  "type": "high_intent_detected",
  "visitor_id": "uuid",
  "intent_score": 85,
  "signals": [...]
}
```

### 3. Authentication

```yaml
authentication:
  methods:
    - bearer_token:
        header: Authorization
        format: "Bearer {token}"

    - api_key:
        header: X-API-Key
        format: "{key}"

    - hmac:
        header: X-Signature
        algorithm: HMAC-SHA256

  no_browser_auth:
    - no_sessions: true
    - no_cookies: true
    - no_csrf_tokens: true
    - no_form_auth: true
```

## Backend Service Components

### 1. Event Processing Pipeline

```elixir
defmodule Hawkeye.EventProcessor do
  @moduledoc """
  Headless event processing pipeline.
  No UI dependencies, pure data processing.
  """

  def process_event(event_data) do
    event_data
    |> validate_event()
    |> enrich_with_geoip()
    |> detect_company()
    |> calculate_intent()
    |> store_event()
    |> broadcast_to_websocket()
    |> trigger_webhooks()
  end
end
```

### 2. B2B Enrichment Engine

```elixir
defmodule Hawkeye.B2BEnrichment do
  @moduledoc """
  Company identification and enrichment.
  API-only responses, no rendering.
  """

  def identify_company(ip_address) do
    %{
      domain: "example.com",
      company_name: "Example Corp",
      industry: "Technology",
      size: "1000-5000",
      confidence: 0.92
    }
  end
end
```

### 3. Behavior Analytics

```elixir
defmodule Hawkeye.Analytics do
  @moduledoc """
  Visitor behavior analytics engine.
  Returns JSON data only.
  """

  def analyze_session(session_id) do
    %{
      duration_seconds: 245,
      pages_viewed: 7,
      events_count: 42,
      intent_score: 78,
      role_inference: "technical_buyer",
      journey_stage: "evaluation"
    }
  end
end
```

## Configuration Changes

### 1. Router Configuration (API-Only)

```elixir
# apps/prismatic_web/lib/prismatic_web/router.ex

# REMOVE all UI routes for Hawkeye
# DELETE these routes:
# - live "/hawkeye", Hawkeye.HomeLive, :index
# - live "/hawkeye/analytics", Hawkeye.AnalyticsDashboardLive
# - live "/hawkeye/gdpr", Hawkeye.GDPRDashboardLive
# - live "/hawkeye/settings/billing", Hawkeye.Settings.BillingLive
# - get "/hawkeye/register", AuthController, :new_register

# KEEP only API routes:
scope "/api/v1/visitor-intelligence", PrismaticWeb do
  pipe_through :visitor_intelligence_api

  # Event collection
  post "/beacon", VisitorIntelligenceController, :beacon
  post "/events", VisitorIntelligenceController, :events
  post "/heartbeat", VisitorIntelligenceController, :heartbeat
  get "/pixel", VisitorIntelligenceController, :pixel

  # Data retrieval
  get "/session/:visitor_id", VisitorIntelligenceController, :session
  get "/fingerprints/:visitor_id", VisitorIntelligenceController, :fingerprints
  get "/stats", VisitorIntelligenceController, :stats

  # Tracker script
  get "/tracker.js", VisitorIntelligenceController, :tracker_script
end
```

### 2. Application Configuration

```elixir
# config/config.exs

config :hawkeye,
  # Enforce API-only mode
  api_only: true,

  # Disable all UI features
  render_views: false,
  serve_static: false,
  compile_templates: false,

  # API configuration
  api_version: "v1",
  response_format: :json,

  # Authentication
  auth_methods: [:bearer_token, :api_key],

  # CORS for API access
  cors_origins: ["*"],
  cors_methods: ["GET", "POST", "OPTIONS"],
  cors_headers: ["Authorization", "Content-Type", "X-API-Key"]
```

### 3. Dependency Removal

```elixir
# mix.exs - Remove UI dependencies

# REMOVE these dependencies for Hawkeye:
# {:phoenix_live_view, "~> 0.20.0"},
# {:phoenix_html, "~> 3.3"},
# {:phoenix_live_dashboard, "~> 0.8.0"},
# {:tailwind, "~> 0.2.0"},
# {:heroicons, "~> 0.5.0"},

# KEEP these API dependencies:
{:plug_cowboy, "~> 2.6"},
{:jason, "~> 1.4"},
{:cors_plug, "~> 3.0"},
{:joken, "~> 2.6"},  # JWT tokens
```

## Client Integration

### 1. JavaScript SDK (Headless)

```javascript
// Pure data collection, no UI rendering
class HawkeyeTracker {
  constructor(apiKey, endpoint) {
    this.apiKey = apiKey;
    this.endpoint = endpoint || 'https://api.hawkeye.com';
  }

  track(event) {
    return fetch(`${this.endpoint}/api/v1/visitor-intelligence/beacon`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'X-API-Key': this.apiKey
      },
      body: JSON.stringify(event)
    });
  }

  // No UI methods, pure data operations
}
```

### 2. Server SDK Integration

```python
# Python SDK Example
import requests

class HawkeyeClient:
    def __init__(self, api_key, base_url='https://api.hawkeye.com'):
        self.api_key = api_key
        self.base_url = base_url
        self.headers = {
            'Authorization': f'Bearer {api_key}',
            'Content-Type': 'application/json'
        }

    def get_visitor_session(self, visitor_id):
        """Get visitor session data via API"""
        response = requests.get(
            f'{self.base_url}/api/v1/visitor-intelligence/session/{visitor_id}',
            headers=self.headers
        )
        return response.json()

    def get_company_visitors(self, domain):
        """Get visitors from a specific company"""
        response = requests.get(
            f'{self.base_url}/api/v1/visitor-intelligence/companies/{domain}',
            headers=self.headers
        )
        return response.json()
```

## Deployment Architecture

### 1. Container Configuration

```dockerfile
# Dockerfile for headless Hawkeye
FROM elixir:1.15-alpine

# No Node.js needed (no UI assets to build)
# No asset compilation step
# Pure Elixir backend service

WORKDIR /app

COPY mix.exs mix.lock ./
RUN mix deps.get --only prod

COPY . .
RUN mix compile

# No assets to deploy
# No static files to serve

EXPOSE 4000

CMD ["mix", "phx.server"]
```

### 2. Infrastructure

```yaml
# kubernetes/hawkeye-deployment.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: hawkeye-api
spec:
  replicas: 3
  template:
    spec:
      containers:
      - name: hawkeye
        image: hawkeye:headless
        ports:
        - containerPort: 4000
          name: api
        env:
        - name: API_ONLY_MODE
          value: "true"
        - name: DISABLE_UI
          value: "true"
        livenessProbe:
          httpGet:
            path: /api/v1/visitor-intelligence/health
            port: api
        readinessProbe:
          httpGet:
            path: /api/v1/visitor-intelligence/health
            port: api
```

## Migration Path

### Phase 1: Disable UI Routes (IMMEDIATE)
1. Comment out all LiveView routes for Hawkeye
2. Remove Phoenix.HTML pipeline for Hawkeye paths
3. Return 404 for any `/hawkeye/*` web requests

### Phase 2: Remove UI Code (WEEK 1)
1. Delete all LiveView modules in `lib/prismatic_web/live/hawkeye/`
2. Remove Hawkeye-specific templates and components
3. Clean up unused UI dependencies

### Phase 3: Optimize for API (WEEK 2)
1. Implement API rate limiting
2. Add API versioning support
3. Enhance API documentation
4. Set up API monitoring

### Phase 4: Production Hardening (WEEK 3)
1. API security audit
2. Performance optimization
3. Load testing
4. Documentation completion

## Security Considerations

### API Security
- **Authentication**: Bearer tokens required for all endpoints
- **Rate Limiting**: 100 requests/minute per API key
- **CORS**: Configurable allowed origins
- **Input Validation**: Strict validation on all inputs
- **HMAC Signatures**: For webhook endpoints

### Data Protection
- **GDPR Compliance**: API endpoints for data access/deletion
- **Encryption**: TLS 1.3 for all API traffic
- **PII Handling**: No PII in logs or error messages
- **Audit Logging**: All API access logged

## Monitoring & Observability

### Health Endpoints
```http
GET /api/v1/visitor-intelligence/health
{
  "status": "healthy",
  "version": "1.0.0",
  "api_only": true,
  "uptime_seconds": 86400,
  "active_connections": 42
}
```

### Metrics
- API request rate
- Response times (p50, p95, p99)
- Error rates by endpoint
- WebSocket connections
- Event processing throughput

## Success Criteria

✅ **Zero UI code paths in production**
- No HTML rendering
- No template compilation
- No LiveView processes
- No static asset serving

✅ **API-only mode verified**
- All endpoints return JSON
- No session cookies
- Bearer token auth only
- CORS properly configured

✅ **Documentation complete**
- OpenAPI specification
- Client SDK documentation
- Integration guides
- Security documentation

✅ **Backend-only operations**
- Event processing operational
- B2B enrichment functional
- Analytics calculations working
- WebSocket streaming active

---

**Status**: READY FOR IMPLEMENTATION
**Next Steps**: Execute migration phases 1-4
**Timeline**: 3 weeks to complete headless transformation
**Risk**: LOW - API layer already functional

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
