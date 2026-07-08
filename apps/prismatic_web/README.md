# Aplikace prismatic_web — Webové rozhraní platformy (Management & Monitoring Interface)

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Phoenix Version](https://img.shields.io/badge/phoenix-1.7+-blue.svg)](https://phoenixframework.org/)
[![LiveView](https://img.shields.io/badge/liveview-enabled-green.svg)](https://hexdocs.pm/phoenix_live_view/)

## 🇨🇿 Manažerské shrnutí

Aplikace `prismatic_web` je hlavní Phoenix LiveView frontend Prismatic Platform — konsolidované interaktivní rozhraní pro správu, monitoring a vizualizaci celého systému. Poskytuje real-time dashboardy postavené na WebSocket spojení (Phoenix LiveView), administrativní konzole pro storage adaptéry a migrace, interaktivní data exploration tools, OSINT toolbox s dynamicky generovanými formuláři pro 157 self-registering adaptérů, Due Diligence dashboard (`/hub/dd/*`) s case management workflow, M&A Risk Console, kalibrační dashboard pro decision engine, a Living Intelligence monitoring (`/mycelial/living`).

Architektonicky využívá tři klíčové sdílené utility patterns: **HierarchicalCache** (3-úrovňový ETS→Cachex→external pro sub-50ms response), **BulkOperations** (concurrent async pro 10-50× zrychlení) a **MarkdownRenderer** (cached rendering s 2000%+ gain). UI staví výhradně na Tailwind + Flowbite design systému (FLLM doctrine compliance — žádné inline styles, žádné custom CSS classes), Chart.js pro vizualizace, Alpine.js komponenty pro interaktivitu (interactive dashboards, advanced search, data tables, command palette, network graphs). Routes pokrývají `/dashboard`, `/system/*`, `/analytics/*`, `/hub/*` (admin), `/osint/*` (intelligence tools), `/admin/*` panely a auto-introspecting `/api/*` endpoints.

Typické use-cases: monitoring health adaptérů a load average serveru v reálném čase, spuštění OSINT investigace s živým streaming progressem přes PubSub, prohlížení DD case s entity grafem a timeline, generování NBS Reportu jedním klikem, kalibrace decision engine přes Brier/ECE metriky. Aplikace přímo integruje `prismatic` (core API), `prismatic_api` (REST gateway na portu 4004), `prismatic_dd` (DD backend), `prismatic_osint_core` (tool registry), `prismatic_auth` (autentizace), `prismatic_agents` (552 agentů) a všechny `prismatic_storage_*` adaptéry. Běží defaultně na portu 4000.

## Abstract

`prismatic_web` serves as the consolidated, interactive management and monitoring interface for the entire Prismatic Platform. Built on Phoenix LiveView, it provides real-time dashboards, administrative controls, and interactive data exploration capabilities, acting as the primary human-computer interface. This application facilitates direct interaction with autonomous agents, data stores, and analytical tools, embodying principles of responsive Human-Computer Interaction (HCI) and robust real-time information visualization to provide comprehensive operational oversight.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Managing a complex, distributed platform with autonomous agents and diverse data stores demands an interface that is not only intuitive but also reactive and resilient. Traditional request-response web applications often fall short in providing the real-time insights and interactive experience necessary for effective operational control. `prismatic_web` addresses these challenges by integrating advanced web technologies and HCI principles:

-   **Human-Computer Interaction (HCI):** The design prioritizes user cognitive load, task efficiency, and error prevention. Dashboards are crafted for rapid information assimilation, and administrative tools provide clear feedback loops.
-   **Reactive Programming & Real-time Systems:** Leveraging Phoenix LiveView, `prismatic_web` maintains a persistent, stateful connection between the server and the client, enabling instantaneous UI updates in response to backend events. This minimizes perceived latency and enhances the user's sense of control over a dynamic system.
-   **Information Visualization:** Dashboards and data exploration tools apply principles of effective data visualization to transform complex operational metrics and data sets into actionable insights. This includes dynamic charting, hierarchical navigation, and contextual drill-downs.

### 1.2 Algorithmic Approach

-   **Server-Side Rendering (SSR) with Client-Side Reactivity:** Phoenix LiveView renders HTML on the server and efficiently diffs changes, sending only minimal updates over WebSockets. This optimizes initial page load and provides a rich, app-like experience without complex client-side frameworks.
-   **PubSub Event Processing:** `prismatic_web` subscribes to system-wide events via Phoenix PubSub, allowing its LiveViews to react instantaneously to changes in agent status, data migrations, or performance alerts.

---

## 2. Architecture & Design

### 2.1 System Composition

`prismatic_web` acts as the primary user interface and gateway to the entire Prismatic Platform. It consumes data and exposes functionality from other core applications.

```mermaid
graph TD
    subgraph Browser
        A[User Interface] -- HTTP/WebSocket --> B[Phoenix LiveView Client];
    end
    subgraph "Prismatic Web"
        B -- Renders & Interacts --> C{Web Components};
        C -- Data Fetching --> D[Prismatic API (/api)];
        C -- Hosts --> E[Prismatic IDE (/ide)];
        C -- Hosts --> F[Prismatic Academy (/academy)];
        C -- Hosts --> G[Prismatic Labs (/labs)];
    end
    subgraph "Prismatic Platform Backend"
        D -- GraphQL/REST --> H[prismatic_api];
        E -- Uses --> I[app_ide];
        F -- Uses --> J[prismatic_academy];
        G -- Uses --> K[prismatic_labs];
    end
    H -- Provides Data From --> L[prismatic_core];
    H -- Provides Data From --> M[prismatic_storage_*];
    H -- Provides Data From --> N[prismatic_agents];
```elixir

### 2.2 Key Features

-   **📈 Real-time Dashboards**: Live system health and performance monitoring.
-   **⚙️ Adapter Management**: Configure and monitor storage adapters.
-   **🚀 Migration Console**: Web-based data migration management.
-   **🔍 Data Explorer**: Interactive data browsing and querying.
-   **🔔 Alert System**: Real-time notifications and health alerts.
-   **📉 Performance Analytics**: Detailed metrics and trend analysis.
-   **🔒 Access Control**: Role-based authentication and authorization.
-   **📊 API Interface**: RESTful API for programmatic access to `prismatic_web`'s specific features (e.g., UI preferences).

---

## 3. Platform Integration & Usage

`prismatic_web` is the central operational console for the Prismatic Platform, providing a unified access point for all developer and administrative activities.

-   **[Prismatic API (`/api`)]**: `prismatic_web` is a primary consumer of the `prismatic_api`. All dynamic data displayed in dashboards, administrative interfaces, and data explorers is fetched via GraphQL queries and mutations to the `/api`.
-   **[Prismatic IDE (`/ide`)]**: The interactive development environment is seamlessly integrated as a route within `prismatic_web`, accessible at `/ide`.
-   **[Prismatic Academy (`/academy`)]**: Educational content, tutorials, and interactive coding katas provided by `prismatic_academy` are hosted as routes within `prismatic_web`, accessible at `/academy`.
-   **[Prismatic Labs (`/labs`)]**: The sandboxed experimentation environment is exposed as a route within `prismatic_web`, accessible at `/labs`, allowing users to manage and monitor their experiments visually.
-   **[Prismatic Core (`prismatic_core`)]**: Through its consumption of `prismatic_api` and its direct integration with other platform applications, `prismatic_web` indirectly presents the functionalities and data models defined by `prismatic_core`.

### 3.1 Quick Start

#### Prerequisites

-   Elixir 1.15+
-   Phoenix 1.7+
-   Node.js 18+ (for asset compilation)
-   PostgreSQL (for session storage and internal state)

#### Development Setup

```bash
# Install dependencies
mix deps.get

# Install Node.js dependencies
cd assets && npm install && cd ..

# Set up database
mix ecto.setup

# Install and build assets
mix assets.setup
mix assets.build

# Start Phoenix server
mix phx.server
```elixir

Now you can visit [`localhost:4000`](http://localhost:4000) from your browser.

#### Live Routes (✅ Implemented)
-   `/` - Modern landing page with feature overview and navigation
-   `/dashboard` - Real-time BI dashboard with Chart.js integration
-   `/system/cpu` - CPU usage, load average, temperature monitoring
-   `/system/memory` - Memory usage, allocation, garbage collection metrics
-   `/system/storage` - Disk usage, I/O performance, capacity planning
-   `/analytics/operations` - Operations per second analysis with adapter breakdown
-   `/analytics/latency` - Response time distribution and performance trends
-   `/ide` - Prismatic IDE
-   `/academy` - Prismatic Academy
-   `/labs` - Prismatic Labs

---

## 4. Configuration

### Basic Configuration

```elixir
# config/config.exs
config :prismatic_web, PrismaticWebWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: PrismaticWebWeb.ErrorHTML, json: PrismaticWebWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: Prismatic.PubSub,
  live_view: [signing_salt: "your-secret-salt"]

# Authentication
config :prismatic_web, :authentication,
  enable_registration: false,
  admin_users: [
    {"admin", "$2b$12$...hashed_password..."}
  ]

# Storage integration
config :prismatic_web, :storage,
  adapters: [
    cache: {PrismaticStorageEts, []},
    database: {PrismaticStorageEcto, [repo: MyApp.Repo]}
  ]
```text

### Production Configuration

```elixir
# config/prod.exs
config :prismatic_web, PrismaticWebWeb.Endpoint,
  url: [host: System.get_env("HOST"), port: 80],
  check_origin: ["https://my-prismatic-app.com"],
  cache_static_manifest: "priv/static/cache_manifest.json",
  secret_key_base: System.get_env("SECRET_KEY_BASE")

# Database
config :prismatic_web, PrismaticWeb.Repo,
  url: System.get_env("DATABASE_URL"),
  pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10")

# SSL and security
config :prismatic_web, PrismaticWebWeb.Endpoint,
  force_ssl: [rewrite_on: [:x_forwarded_proto]],
  secure_cookies: true
```elixir

---

## 5. Features

### Dashboard Overview

#### System Health Monitor
-   Real-time adapter health status
-   Performance metrics and trends
-   Error rates and alerts
-   Capacity utilization tracking
-   Network and connection status

#### Performance Analytics
-   Operations per second charts
-   Latency distribution graphs
-   Error rate trending
-   Historical performance data
-   Custom metric dashboards

### Adapter Management

#### Configuration Interface
-   Visual adapter configuration editor
-   Real-time configuration validation
-   Connection testing tools
-   Performance tuning recommendations
-   Configuration backup and restore

#### Monitoring Tools
-   Live adapter health checks
-   Connection pool monitoring
-   Query performance analysis
-   Resource utilization tracking
-   Custom alert configuration

### Data Migration Console

#### Migration Planning
-   Visual migration workflow designer
-   Data mapping and transformation tools
-   Migration impact analysis
-   Resource requirement estimation
-   Risk assessment and recommendations

#### Execution Monitoring
-   Real-time migration progress
-   Data integrity verification
-   Performance monitoring
-   Error handling and recovery
-   Rollback capabilities

### Data Explorer

#### Interactive Querying
-   Visual query builder interface
-   Real-time query execution
-   Result visualization and export
-   Query performance analysis
-   Saved query management

#### Data Visualization
-   Interactive charts and graphs
-   Data relationship mapping
-   Custom dashboard creation
-   Export to various formats
-   Collaborative data exploration

---

## 6. API Reference

### Health Endpoints

```http
GET /api/health
Content-Type: application/json

{
  "status": "healthy",
  "adapters": {
    "cache": {"status": "healthy", "response_time": 1.2},
    "database": {"status": "healthy", "response_time": 15.8}
  },
  "system": {
    "uptime": 86400,
    "memory_usage": 0.65,
    "cpu_usage": 0.25
  }
}
```text

### Adapter Management

```http
# List all adapters
GET /api/adapters

# Get specific adapter details
GET /api/adapters/:adapter_name

# Update adapter configuration
PUT /api/adapters/:adapter_name
Content-Type: application/json

{
  "config": {
    "host": "localhost",
    "port": 6379,
    "pool_size": 10
  }
}

# Test adapter connectivity
POST /api/adapters/:adapter_name/test
```text

### Metrics and Analytics

```http
# Get system metrics
GET /api/metrics?timeframe=1h&granularity=1m

# Get adapter-specific metrics
GET /api/adapters/:adapter_name/metrics

# Get custom metrics
GET /api/metrics/custom/:metric_name
```text

### Data Operations

```http
# Query data across adapters
POST /api/query
Content-Type: application/json

{
  "adapter": "database",
  "query": {
    "type": "where",
    "conditions": {"status": "active"},
    "limit": 100
  }
}

# Get data by key
GET /api/data/:adapter/:key

# Store data
PUT /api/data/:adapter/:key
Content-Type: application/json

{
  "value": {"name": "John", "age": 30},
  "ttl": 3600}
```text

### Migration Management

```http
# Start a migration
POST /api/migrations
Content-Type: application/json

{
  "from": "old_database",
  "to": "new_database",
  "filter": {"type": "users", "active": true},
  "options": {
    "batch_size": 1000,
    "verify": true
  }
}

# Get migration status
GET /api/migrations/:migration_id

# Cancel migration
DELETE /api/migrations/:migration_id

# Rollback migration
POST /api/migrations/:migration_id/rollback
```text

---

## 7. User Interface

### Navigation Structure

```elixir
Dashboard
├── Overview                    # System health and key metrics
├── Adapters                   # Adapter management
│   ├── List                   # All configured adapters
│   ├── Configuration          # Adapter settings
│   └── Monitoring            # Real-time adapter monitoring
├── Migrations                 # Data migration management
│   ├── Active                # Currently running migrations
│   ├── History               # Past migration records
│   ├── Planner               # Create new migrations
│   └── Templates             # Migration templates
├── Data Explorer             # Interactive data browsing
│   ├── Query Builder         # Visual query construction
│   ├── Results               # Query results and visualization
│   ├── Saved Queries         # Manage saved queries
│   └── Export                # Data export utilities
├── Analytics                 # Performance analytics
│   ├── Performance           # System performance metrics
│   ├── Usage                 # Usage patterns and trends
│   ├── Alerts               # Alert configuration
│   └── Reports               # Custom reports
└── Settings                  # System configuration
    ├── Users                 # User management
    ├── Security              # Authentication settings
    ├── Monitoring            # Alert configuration
    └── System                # System-wide settings
```text

### Key Components

#### Real-time Metrics Widget

```elixir
defmodule PrismaticWebWeb.MetricsLive do
  use PrismaticWebWeb, :live_view

  def mount(_params, _session, socket) do
    if connected?(socket) do
      :timer.send_interval(1000, self(), :update_metrics)
    end

    {:ok, assign(socket, :metrics, get_current_metrics())}
  end

  def handle_info(:update_metrics, socket) do
    {:noreply, assign(socket, :metrics, get_current_metrics())}
  end

  def render(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
      <.metric_card
        title="Operations/sec"
        value={@metrics.ops_per_second}
        trend={@metrics.ops_trend}
        color="blue"
      />
      <.metric_card
        title="Avg Latency"
        value={"#{@metrics.avg_latency}ms"}
        trend={@metrics.latency_trend}
        color="green"
      />
      <.metric_card
        title="Error Rate"
        value={"#{@metrics.error_rate * 100}%"}
        trend={@metrics.error_trend}
        color="red"
      />
      <.metric_card
        title="Active Connections"
        value={@metrics.connections}
        trend={@metrics.connection_trend}
        color="purple"
      />
    </div>
    """
  end
end
```text

#### Migration Progress Component

```elixir
defmodule PrismaticWebWeb.MigrationProgressLive do
  use PrismaticWebWeb, :live_view

  def mount(%{"id" => migration_id}, _session, socket) do
    if connected?(socket) do
      PrismaticStorage.Migration.subscribe_progress(migration_id)
    end

    migration = get_migration_status(migration_id)
    {:ok, assign(socket, :migration, migration)}
  end

  def handle_info({:migration_progress, progress}, socket) do
    migration = Map.put(socket.assigns.migration, :progress, progress)
    {:noreply, assign(socket, :migration, migration)}
  end

  def render(assigns) do
    ~H"""
    <div class="bg-white shadow rounded-lg p-6">
      <h3 class="text-lg font-medium mb-4">Migration Progress</h3>

      <div class="mb-4">
        <div class="flex justify-between text-sm text-gray-600 mb-1">
          <span>Progress</span>
          <span><%= @migration.progress.migrated %> / <%= @migration.progress.total %></span>
        </div>
        <div class="w-full bg-gray-200 rounded-full h-2">
          <div
            class="bg-blue-600 h-2 rounded-full transition-all duration-300"
            style={"width: #{@migration.progress.percentage}%"}
          ></div>
        </div>
      </div>

      <.migration_stats migration={@migration} />
      <.migration_logs logs={@migration.logs} />
    </div>
    """
  end
end
```elixir

---

## 8. Security

### Authentication

-   **Session-based authentication** - Secure session management
-   **Password hashing** - Bcrypt password protection
-   **CSRF protection** - Cross-site request forgery prevention
-   **Rate limiting** - Brute force protection
-   **Session timeout** - Automatic session expiration

### Authorization

-   **Role-based access control** - Admin, operator, and viewer roles
-   **Resource-level permissions** - Granular access to adapters and operations
-   **API key management** - Secure programmatic access
-   **Audit logging** - Complete action audit trail

### Data Protection

-   **Input validation** - Comprehensive request validation
-   **Output encoding** - XSS prevention
-   **Secure headers** - Security-focused HTTP headers
-   **Content Security Policy** - Additional XSS protection

---

## 9. Development

### Asset Development

```bash
# Watch for asset changes during development
mix assets.watch

# Build assets for production
mix assets.deploy

# Run CSS/JS linting
cd assets && npm run lint
```text

### Testing

```bash
# Run all tests
mix test

# Run tests with coverage
mix test --cover

# Run specific test file
mix test test/prismatic_web_web/live/dashboard_live_test.exs

# Run integration tests
mix test --include integration
```elixir

### Benchmarks

Performance benchmarks in [`benchmarks/`](benchmarks/):

```bash
mix run benchmarks/metrics_collector_benchmark.exs
```

### Code Quality

```bash
# Format code
mix format

# Run static analysis
mix credo --strict

# Type checking
mix dialyzer

# All quality checks
mix quality
```text

---

## 10. Deployment

### Docker Deployment

```dockerfile
# Dockerfile
FROM elixir:1.15-alpine as builder

RUN apk add --no-cache build-base npm git

WORKDIR /app

COPY mix.exs mix.lock ./
RUN mix deps.get --only prod

COPY assets/package*.json assets/
RUN npm install --prefix assets

COPY . .
RUN mix assets.deploy
RUN mix release

FROM alpine:3.18
RUN apk add --no-cache openssl ncurses-libs

WORKDIR /app
COPY --from=builder /app/_build/prod/rel/prismatic_web ./

CMD ["bin/prismatic_web", "start"]
```elixir

### Environment Variables

```bash
# Required environment variables
SECRET_KEY_BASE=***REMOVED***-base
DATABASE_URL=postgresql://user:pass@host/db
PORT=4000
HOST=your-domain.com

# Optional configuration
POOL_SIZE=10
REDIS_URL=redis://localhost:6379
ADMIN_EMAIL=admin@example.com
ADMIN_PASSWORD=secure-password
```text

### Health Checks

```bash
# Health check endpoint for load balancers
curl http://localhost:4000/health

# Detailed health check
curl http://localhost:4000/api/health
```text

---

## 11. Monitoring and Observability

### Telemetry Integration

```elixir
# Custom telemetry events
:telemetry.execute(
  [:prismatic_web, :dashboard, :view],
  %{duration: duration},
  %{user_id: user_id, page: page}
)

# Phoenix LiveDashboard integration
config :prismatic_web, :live_dashboard,
  metrics: PrismaticWebWeb.Telemetry,
  additional_pages: [
    storage_overview: PrismaticWebWeb.StorageDashboard
  ]
```text

### Error Reporting

```elixir
# Error tracking integration
config :prismatic_web, :error_reporting,
  service: :sentry,  # or :rollbar, :bugsnag
  dsn: System.get_env("SENTRY_DSN")
```elixir

---

## 12. Performance Optimization

### Frontend Optimization

-   **Asset optimization** - Minified and compressed assets
-   **Code splitting** - Lazy-loaded JavaScript modules
-   **Image optimization** - WebP format with fallbacks
-   **CDN integration** - Static asset delivery optimization

### Backend Optimization

-   **Connection pooling** - Efficient database connections
-   **Query optimization** - Optimized database queries
-   **Caching layers** - Multi-level caching strategy
-   **Background processing** - Non-blocking operations

### Real-time Features

-   **WebSocket optimization** - Efficient LiveView updates
-   **Message batching** - Reduced network overhead
-   **Client-side caching** - Reduced server requests
-   **Delta updates** - Only send changed data

---

## 13. Troubleshooting

### Common Issues

#### LiveView Connection Problems

```bash
# Check WebSocket connectivity
# In browser developer tools, look for WebSocket connections
# Verify signing salt configuration
```text

#### Asset Build Failures

```bash
# Clean and rebuild assets
rm -rf priv/static
mix assets.build

# Check Node.js version
node --version  # Should be 18+

# Reinstall Node dependencies
cd assets && rm -rf node_modules && npm install
```text

#### Database Connection Issues

```bash
# Test database connectivity
mix ecto.setup

# Check database configuration
cat config/dev.exs | grep -A 10 "Repo"
```elixir

#### Performance Issues

```elixir
# Enable detailed logging
config :logger, level: :debug

# Check for slow queries
config :prismatic_web, PrismaticWeb.Repo, log: :debug

# Monitor memory usage
:observer.start()
```

---

## 14. References
-   [Human-Computer Interaction - Wikipedia](https://en.wikipedia.org/wiki/Human%E2%80%93computer_interaction)
-   [Phoenix LiveView Documentation](https://hexdocs.pm/phoenix_live_view/)
-   [Benchmarks](benchmarks/) - Performance benchmarks (Benchee)
- **[Back to Apps Overview](../README.md)**

---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Supplementary Trees

- [`bench/`](./bench/README.md)
- [`scripts/`](./scripts/README.md)

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`ai_drift`](../ai_drift/README.md)
- [`prismatic`](../prismatic/README.md)
- [`prismatic_academy`](../prismatic_academy/README.md)
- [`prismatic_agents`](../prismatic_agents/README.md)
- [`prismatic_audio`](../prismatic_audio/README.md)
- [`prismatic_browser_orchestrator`](../prismatic_browser_orchestrator/README.md)
- [`prismatic_cer`](../prismatic_cer/README.md)
- [`prismatic_claude`](../prismatic_claude/README.md)
- [`prismatic_core`](../prismatic_core/README.md)
- [`prismatic_crawler`](../prismatic_crawler/README.md)
- [`prismatic_dd`](../prismatic_dd/README.md)
- [`prismatic_hawkeye`](../prismatic_hawkeye/README.md)
- [`prismatic_health`](../prismatic_health/README.md)
- [`prismatic_kernel`](../prismatic_kernel/README.md)
- [`prismatic_labs`](../prismatic_labs/README.md)
- [`prismatic_manipulation`](../prismatic_manipulation/README.md)
- [`prismatic_mcp`](../prismatic_mcp/README.md)
- [`prismatic_meta_registry`](../prismatic_meta_registry/README.md)
- [`prismatic_nabla`](../prismatic_nabla/README.md)
- [`prismatic_osint_core`](../prismatic_osint_core/README.md)
- [`prismatic_osint_sources`](../prismatic_osint_sources/README.md)
- [`prismatic_patterns`](../prismatic_patterns/README.md)
- [`prismatic_perimeter`](../prismatic_perimeter/README.md)
- [`prismatic_perimeter_web`](../prismatic_perimeter_web/README.md)
- [`prismatic_power_graph`](../prismatic_power_graph/README.md)
- [`prismatic_safety`](../prismatic_safety/README.md)
- [`prismatic_storage_duckdb`](../prismatic_storage_duckdb/README.md)
- [`prismatic_storage_ecto`](../prismatic_storage_ecto/README.md)
- [`prismatic_system`](../prismatic_system/README.md)
- [`prismatic_telemetry`](../prismatic_telemetry/README.md)
- [`prismatic_tracking`](../prismatic_tracking/README.md)
- [`prismatic_transcendence`](../prismatic_transcendence/README.md)
- [`prismatic_visitor_intelligence`](../prismatic_visitor_intelligence/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_api`](../prismatic_api/README.md)
- [`prismatic_crawler`](../prismatic_crawler/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `AddMemberRequest`
- `Agent`
- `AgentsResponse`
- `Alert`
- `AnalyzeRequest`
- `AnalyzeResponse`
- `ApiError`
- `ApiMetadata`
- `ApiResponse`
- `ArtifactListResponse`
- `ArtifactResponse`
- `Asset`
- `AuditExportResponse`
- `BalanceResponse`
- `BatchScreeningRequest`
- `BatchScreeningResponse`
- `BeaconEvent`
- `BeneficialOwner`
- `BreachDetectionResponse`
- `BreachRecord`
- `BulkOperationResponse`
- `CVEInferenceResponse`
- `CVEMatch`
- `Calculations`
- `CalibrationEvent`
- `CalibrationSummary`
- `CerError`
- `ChartData`
- `ChartDataResponse`
- `ChartDataset`
- `ChartMetadata`
- `ChartOptions`
- `CheckoutStartRequest`
- `CheckoutStartResponse`
- `ColumnDefinition`
- `CompanyDetails`
- `CompanySummary`
- `ComplianceControl`
- `ComplianceRequest`
- `ComplianceResponse`
- `ContinuousRequest`
- `CreateInvestigationRequest`
- `CreateSocietyRequest`
- `CreditPackage`
- `CreditTransaction`
- `CreditWebhookRequest`
- `CreditWebhookResponse`
- `DashboardState`
- `DecisionInputSummary`
- `DecisionListItem`
- `DecisionRequest`
- `DecisionSummary`
- `DecisionTrace`
- `DiscoverRequest`
- `DiscoverResponse`
- `EntityNormalization`
- `EpistemicMetadata`
- `ErrorResponse`
- `EvaluationSummary`
- `EvolveRequest`
- `EvolveResponse`
- `Export`
- `ExportOptions`
- `ExportResponse`
- `ExposureResponse`
- `FilterQuery`
- `Finding`
- `FingerprintRequest`
- `FixRequest`
- `FixResponse`
- `Formatting`
- `GlossarySearchResponse`
- `GlossarySocketState`
- `GlossaryTerm`
- `GlossaryTermResponse`
- `GuestSessionResponse`
- `HawkeyeWeb`
- `HawkeyeWeb.LandingLive`
- `HealthResponse`
- `HistoryResponse`
- `HoverCardResponse`
- `HypothesisSummary`
- `InvestigationCompletedResponse`
- `InvestigationCreatedResponse`
- `InvestigationError`
- `InvestigationResponse`
- `InvestigationRunningResponse`
- `InvestigationSummary`
- `JobResponse`
- `JobStatusResponse`
- `LegalIssue`
- `LevelsResponse`
- `Location`
- `MCPError`
- `MCPExecRequest`
- `MCPExecResponse`
- `MCPExecutorEnvelope`
- `MCPManifest`
- `MCPResponse`
- `MCPState`
- `MCPStateParams`
- `MCPTool`
- `MCPToolMetadata`
- `MCPToolsRegistry`
- `MemberResponse`
- `MembersResponse`
- `MirrorError`
- `MirrorResponse`
- `Mix.Tasks.Benchmark.Validators`
- `Mix.Tasks.Blog.Lint`
- `Mix.Tasks.Blog.Stats`
- `Mix.Tasks.Check.RoutableTabs`
- `Mix.Tasks.Demo.OsintReports`
- `Mix.Tasks.GenerateEuropeanOsintProviders`
- `Mix.Tasks.GenerateEuropeanPromptLibrary`
- `Mix.Tasks.Llm.Chat`
- `Mix.Tasks.Llm.Health`
- `Mix.Tasks.Navigation.Validate`
- `Mix.Tasks.Prismatic.Audit.Export`
- `Mix.Tasks.Prismatic.Fraud.Investigate`
- `Mix.Tasks.Prismatic.Legal.CriminalComplaint`
- `Mix.Tasks.Prismatic.Legal.TestSuite`
- `Mix.Tasks.Prismatic.Osint.Czech.Business`
- `Mix.Tasks.Prismatic.Osint.Czech.Property`
- `Mix.Tasks.Prismatic.Osint.Email.Global`
- `Mix.Tasks.Prismatic.Osint.European.Deploy`
- `Mix.Tasks.Prismatic.Osint.Global.Deploy`
- `Mix.Tasks.Prismatic.Osint.Legal.Investigation`
- `Mix.Tasks.Prismatic.Osint.Status`
- `Mix.Tasks.Prismatic.Roles.Grant`
- `Mix.Tasks.Prismatic.Tokens.Issue`
- `Mix.Tasks.Prismatic.Users.CreateAdmin`
- `Mix.Tasks.Promo.BaselineImagesJson`
- `Mix.Tasks.Promo.CheckAnchors`
- `Mix.Tasks.Promo.FixLinks`
- `Mix.Tasks.Promo.Passes.AbsoluteStyle`
- `Mix.Tasks.Promo.Passes.AnchorMismatch`
- `Mix.Tasks.Promo.Passes.BrokenAtRef`
- `Mix.Tasks.Promo.Passes.BrokenImageAssetLink`
- `Mix.Tasks.Promo.Passes.Helpers`
- `Mix.Tasks.Promo.Passes.Pass`
- `Mix.Tasks.Promo.Passes.PhoenixRoute`
- `Mix.Tasks.Promo.Passes.RawHtmlBlankLine`
- `Mix.Tasks.Promo.Passes.SectionTypo`
- `Mix.Tasks.Promo.Validate`
- `Mix.Tasks.Quality.Enhanced`
- `Mix.Tasks.Realtime`
- `Mix.Tasks.Routes.Validate`
- `Mix.Tasks.Security.Setup`
- `Mix.Tasks.Users.CreateAdmin`
- `Mix.Tasks.ValidateRoutes`
- `MonitoringRequest`
- `MonitoringResponse`
- `OutcomeRequest`
- `OutcomeResponse`
- `OutcomeSummary`
- `P5Data`
- `P5Edge`
- `P5Node`
- `P5SketchConfig`
- `PackageListResponse`
- `PackageResponse`
- `PaginationMeta`
- `PaginationQuery`
- `Prismatic.LinkAnalysis.CaseStore.DevImpl`
- `Prismatic.PubSub`
- `PrismaticWeb`
- `PrismaticWeb.AI.DashboardLive`
- `PrismaticWeb.AIAssistant.AgentCoordinator`
- `PrismaticWeb.AIPersonalizationComponents`
- `PrismaticWeb.API.AcademyController`
- `PrismaticWeb.API.AiadController`
- `PrismaticWeb.API.AuditController`
- `PrismaticWeb.API.AuthController`
- `PrismaticWeb.API.AutoevolveController`
- `PrismaticWeb.API.AutohealController`
- `PrismaticWeb.API.BeaconController`
- `PrismaticWeb.API.BlackboardController`
- `PrismaticWeb.API.CandidatesController`
- `PrismaticWeb.API.CerController`
- `PrismaticWeb.API.CzechIntelligenceController`
- `PrismaticWeb.API.CzechLegalCacheController`
- `PrismaticWeb.API.DdController`
- `PrismaticWeb.API.DecisionCoreController`
- `PrismaticWeb.API.EpistemicDemoController`
- `PrismaticWeb.API.ErrorJSON`
- `PrismaticWeb.API.EvoStatsController`
- `PrismaticWeb.API.EvolutionController`
- `PrismaticWeb.API.EvolutionView`
- `PrismaticWeb.API.FallbackController`
- `PrismaticWeb.API.HealthController`
- `PrismaticWeb.API.IngestionController`
- `PrismaticWeb.API.LivingIntelligenceController`
- `PrismaticWeb.API.OrchestrationView`
- `PrismaticWeb.API.PerformanceController`
- `PrismaticWeb.API.Perimeter.Schemas`
- `PrismaticWeb.API.PerimeterController`
- `PrismaticWeb.API.QualityController`
- `PrismaticWeb.API.RedirectController`
- `PrismaticWeb.API.Schemas.HealthResponse`
- `PrismaticWeb.API.Schemas.SessionsResponse`
- `PrismaticWeb.API.Schemas.ValidationRequest`
- `PrismaticWeb.API.Schemas.ValidationResponse`
- `PrismaticWeb.API.Schemas.ValidationResult`
- `PrismaticWeb.API.SecurityController`
- `PrismaticWeb.API.SessionController`
- `PrismaticWeb.API.SessionJSON`
- `PrismaticWeb.API.SynapseController`
- `PrismaticWeb.API.V1.DdRuntimePipelineController`
- `PrismaticWeb.API.ValidationController`
- `PrismaticWeb.API.VisitorsController`
- `PrismaticWeb.AbResultsLive`
- `PrismaticWeb.Academy.CaseLive`
- `PrismaticWeb.Academy.CasesLive`
- `PrismaticWeb.Academy.DashboardLive`
- `PrismaticWeb.Academy.IntegrationLive`
- `PrismaticWeb.Academy.LabLive`
- `PrismaticWeb.Academy.LearnLive`
- `PrismaticWeb.Academy.P5DemoLive`
- `PrismaticWeb.AcademyComponents`
- `PrismaticWeb.AcademyHoverDemoLive`
- `PrismaticWeb.Accounts`
- `PrismaticWeb.Accounts.AccountLockout`
- `PrismaticWeb.Accounts.ApiToken`
- `PrismaticWeb.Accounts.ApiTokens`
- `PrismaticWeb.Accounts.Audit`
- `PrismaticWeb.Accounts.AuditEvent`
- `PrismaticWeb.Accounts.AuditExport`
- `PrismaticWeb.Accounts.MFA`
- `PrismaticWeb.Accounts.Permissions`
- `PrismaticWeb.Accounts.Policy`
- `PrismaticWeb.Accounts.Role`
- `PrismaticWeb.Accounts.RoleBinding`
- `PrismaticWeb.Accounts.Session`
- `PrismaticWeb.Accounts.Sessions`
- `PrismaticWeb.Accounts.TokenCleanup`
- `PrismaticWeb.Accounts.User`
- `PrismaticWeb.Accounts.UserCache`
- `PrismaticWeb.Accounts.UserNotifier`
- `PrismaticWeb.Accounts.UserToken`
- `PrismaticWeb.AdapterCreationLive`
- `PrismaticWeb.AdapterLive`
- `PrismaticWeb.AdapterManagementLive`
- `PrismaticWeb.Adapters.BackendIntegration`
- `PrismaticWeb.Admin.ChaosLive`
- `PrismaticWeb.Admin.DatabasePerformanceLive`
- `PrismaticWeb.Admin.DeployController`
- `PrismaticWeb.Admin.DeployLive`
- `PrismaticWeb.Admin.ErrorFeedLive`
- `PrismaticWeb.Admin.ErrorIntelligenceLive`
- `PrismaticWeb.Admin.HygieneLive`
- `PrismaticWeb.Admin.IntelligenceExportLive`
- `PrismaticWeb.Admin.LLMCostDashboardLive`
- `PrismaticWeb.Admin.LlmPvmReplLive`
- `PrismaticWeb.Admin.ModalitiesLive`
- `PrismaticWeb.Admin.ObservabilityLive`
- `PrismaticWeb.Admin.ObservabilityLogDetailLive`
- `PrismaticWeb.Admin.ObservabilityLogsLive`
- `PrismaticWeb.Admin.OpsLive`
- `PrismaticWeb.Admin.QualityGatesLive`
- `PrismaticWeb.Admin.RolloutLive`
- `PrismaticWeb.Admin.SafetyProofsLive`
- `PrismaticWeb.Admin.SupervisionTreeLive`
- `PrismaticWeb.Admin.TraitsLive`
- `PrismaticWeb.Admin.UnifiedConsoleLive`
- `PrismaticWeb.Adrs.RunLive`
- `PrismaticWeb.AgentBuilderLive`
- `PrismaticWeb.AgentCoordination`
- `PrismaticWeb.AgentCoordinationLive`
- `PrismaticWeb.AgentDetailLive`
- `PrismaticWeb.AgentDiscovery`
- `PrismaticWeb.AgentManagementLive`
- `PrismaticWeb.AgentMonitoringLive`
- `PrismaticWeb.AgentPerformanceLive`
- `PrismaticWeb.AgentRegistryController`
- `PrismaticWeb.AgentRegistryLive`
- `PrismaticWeb.AiAssistantLive`
- `PrismaticWeb.AiDrift.DashboardLive`
- `PrismaticWeb.AiDrift.HrDashboardLive`
- `PrismaticWeb.AiDrift.ProductionLive`
- `PrismaticWeb.AiSalesAcceleration.Engine`
- `PrismaticWeb.AiSalesAccelerationLive`
- `PrismaticWeb.AiadDashboardLive`
- `PrismaticWeb.Alerts.Alert`
- `PrismaticWeb.Alerts.AuthAlerts`
- `PrismaticWeb.Alerts.Engine`
- `PrismaticWeb.Alerts.Rule`
- `PrismaticWeb.Analytics.GoldenPathAnalytics`
- `PrismaticWeb.AnalyticsDashboardLive`
- `PrismaticWeb.AnalyticsLive`
- `PrismaticWeb.Api.EnrichmentController`
- `PrismaticWeb.Api.InvestigationsController`
- `PrismaticWeb.Api.SparklineController`
- `PrismaticWeb.Api.V1.CreditController`
- `PrismaticWeb.Api.V1.CreditWebhookController`
- `PrismaticWeb.ApiBaseController`
- `PrismaticWeb.ApiController`
- `PrismaticWeb.ApiDashboardLive`
- `PrismaticWeb.ApiSpec`
- `PrismaticWeb.ApiSpecs.PerimeterSpec`
- `PrismaticWeb.ApiSpecs.Schemas.Modality`
- `PrismaticWeb.ApiSpecs.Schemas.Trait`
- `PrismaticWeb.ApiSpecs.TraitModalityBrowserSpec`
- `PrismaticWeb.Application`
- `PrismaticWeb.Apps`
- `PrismaticWeb.Apps.AppLive`
- `PrismaticWeb.Apps.AppsLive`
- `PrismaticWeb.Apps.IndexLive`
- `PrismaticWeb.Apps.PubSub`
- `PrismaticWeb.Apps.Registry`
- `PrismaticWeb.Apps.SettingsLive`
- `PrismaticWeb.Apps.ShowLive`
- `PrismaticWeb.Apps.TelemetryLive`
- `PrismaticWeb.ArcherSupreme.CrisisManagementLive`
- `PrismaticWeb.ArcherSupreme.MissionOrchestrationLive`
- `PrismaticWeb.ArcherSupreme.MultiAgentCoordinationLive`
- `PrismaticWeb.ArcherSupreme.OptimizationDashboardLive`
- `PrismaticWeb.ArcherSupreme.OsintDashboardLive`
- `PrismaticWeb.ArcherSupreme.QualityGatesLive`
- `PrismaticWeb.ArcherSupreme.RiskMatrixLive`
- `PrismaticWeb.ArcherSupreme.StorageOperationsLive`
- `PrismaticWeb.ArcherSupreme.StrategicPlanningLive`
- `PrismaticWeb.Audio.Buffer`
- `PrismaticWeb.Audio.Transcriber`
- `PrismaticWeb.AudioTranscriptionLive`
- `PrismaticWeb.Auth`
- `PrismaticWeb.Auth.EnterpriseGuardian`
- `PrismaticWeb.Auth.Guardian`
- `PrismaticWeb.Auth.JWT`
- `PrismaticWeb.Auth.LoginLive`
- `PrismaticWeb.Auth.MfaSetupLive`
- `PrismaticWeb.Auth.MfaVerifyLive`
- `PrismaticWeb.Auth.RegisterLive`
- `PrismaticWeb.Auth.SSOProvider`
- `PrismaticWeb.Auth.Session`
- `PrismaticWeb.Auth.TokenBlacklist`
- `PrismaticWeb.Auth.User`
- `PrismaticWeb.AuthController`
- `PrismaticWeb.AuthHTML`
- `PrismaticWeb.AuthHealthController`
- `PrismaticWeb.AuthHooks`
- `PrismaticWeb.AutoCrawlerDashboardLive`
- `PrismaticWeb.AutoDashboardLive`
- `PrismaticWeb.AutoevolveDashboardLive`
- `PrismaticWeb.AutohealDashboardLive`
- `PrismaticWeb.BeaconApiController`
- `PrismaticWeb.Behaviours.LearnHandler`
- `PrismaticWeb.BifurcationDashboardLive`
- `PrismaticWeb.Billing`
- `PrismaticWeb.Billing.Analytics`
- `PrismaticWeb.Billing.AnalyticsLive`
- `PrismaticWeb.Billing.AuditLog`
- `PrismaticWeb.Billing.CheckoutController`
- `PrismaticWeb.Billing.Customer`
- `PrismaticWeb.Billing.DashboardLive`
- `PrismaticWeb.Billing.EventIdempotence`
- `PrismaticWeb.Billing.Notifier`
- `PrismaticWeb.Billing.PaymentEvent`
- `PrismaticWeb.Billing.PricingLive`
- `PrismaticWeb.Billing.Schemas.AuditLog`
- `PrismaticWeb.Billing.Schemas.BillingEvent`
- `PrismaticWeb.Billing.Schemas.Invoice`
- `PrismaticWeb.Billing.Schemas.PaymentMethod`
- `PrismaticWeb.Billing.Schemas.UsageRecord`
- `PrismaticWeb.Billing.StripeClient`
- `PrismaticWeb.Billing.StripeClientBehaviour`
- `PrismaticWeb.Billing.StripeContracts`
- `PrismaticWeb.Billing.Subscription`
- `PrismaticWeb.Billing.SubscriptionSyncWorker`
- `PrismaticWeb.Billing.SuccessLive`
- `PrismaticWeb.Billing.Supervisor`
- `PrismaticWeb.Billing.TelemetryReporter`
- `PrismaticWeb.Billing.UsageMeteringWorker`
- `PrismaticWeb.Billing.WebhookController`
- `PrismaticWeb.Billing.WebhookEvent`
- `PrismaticWeb.Billing.WebhookHandler`
- `PrismaticWeb.BillingHealthController`
- `PrismaticWeb.BiologicalSystemsLive`
- `PrismaticWeb.BlackboardDocsLive`
- `PrismaticWeb.BlackboardFramesLive`
- `PrismaticWeb.BlackboardLive`
- `PrismaticWeb.Blackboards.BoardLive`
- `PrismaticWeb.Blackboards.IndexLive`
- `PrismaticWeb.Blog.Articles`
- `PrismaticWeb.Blog.CategoryLive`
- `PrismaticWeb.Blog.ContentProcessor`
- `PrismaticWeb.Blog.IndexLive`
- `PrismaticWeb.Blog.PostsBatch1`
- `PrismaticWeb.Blog.PostsBatch2`
- `PrismaticWeb.Blog.PostsBatch3`
- `PrismaticWeb.Blog.ShowLive`
- `PrismaticWeb.Blog.TagLive`
- `PrismaticWeb.BlogComponents`
- `PrismaticWeb.BrowserTasksLive`
- `PrismaticWeb.Bulk.Operations`
- `PrismaticWeb.CIMetricsController`
- `PrismaticWeb.Cache.CacheService`
- `PrismaticWeb.Cache.HierarchicalCache`
- `PrismaticWeb.Cache.KeyDesign`
- `PrismaticWeb.Cache.RedisClient`
- `PrismaticWeb.CaseDetailLive`
- `PrismaticWeb.Cases.UnifiedCasesLive`
- `PrismaticWeb.CatchLive`
- `PrismaticWeb.Cer.EnhancedCerUX`
- `PrismaticWeb.CerDashboardLive`
- `PrismaticWeb.CerDashboardLive.VettingDataHelpers`
- `PrismaticWeb.CerResultsLive`
- `PrismaticWeb.CfoDemo.CyberRiskLive`
- `PrismaticWeb.ChangelogLive`
- `PrismaticWeb.ChangesetJSON`
- `PrismaticWeb.ChaosDashboardLive`
- `PrismaticWeb.ChartDataController`
- `PrismaticWeb.ChatLive`
- `PrismaticWeb.ClaudeImportLive`
- `PrismaticWeb.CognitionDashboardLive`
- `PrismaticWeb.CognitionEntityLive`
- `PrismaticWeb.CognitionModalitiesLive`
- `PrismaticWeb.CognitionTraitsLive`
- `PrismaticWeb.CognitiveChannel`
- `PrismaticWeb.CognitivePlaygroundLive`
- `PrismaticWeb.Commands.AiadLoader`
- `PrismaticWeb.Commands.DetailLive`
- `PrismaticWeb.Commands.IndexLive`
- `PrismaticWeb.Commits.CommitDetailLive`
- `PrismaticWeb.Commits.CommitsLive`
- `PrismaticWeb.Components.AcademyTopicHoverComponent`
- `PrismaticWeb.Components.Accessibility`
- `PrismaticWeb.Components.AdapterComponents`
- `PrismaticWeb.Components.Admin.SystemDashboards`
- `PrismaticWeb.Components.AiDriftComponents`
- `PrismaticWeb.Components.AnalyticsCharts`
- `PrismaticWeb.Components.AppsComponents`
- `PrismaticWeb.Components.BlackboardComponents`
- `PrismaticWeb.Components.CandidateShortlistPanel`
- `PrismaticWeb.Components.CaseBadges`
- `PrismaticWeb.Components.ChartCanvas`
- `PrismaticWeb.Components.ChatInput`
- `PrismaticWeb.Components.CommandPalette`
- `PrismaticWeb.Components.DD.ConfidenceLens`
- `PrismaticWeb.Components.DD.ConfidenceLens.Alert`
- `PrismaticWeb.Components.DD.ConfidenceLens.Brand`
- `PrismaticWeb.Components.DD.ConfidenceLens.Drift`
- `PrismaticWeb.Components.DD.ConfidenceLens.Gauge`
- `PrismaticWeb.Components.DD.ConfidenceLens.Helpers`
- `PrismaticWeb.Components.DD.ConfidenceLens.Hero`
- `PrismaticWeb.Components.DD.ConfidenceLens.Probe`
- `PrismaticWeb.Components.DD.NbsReport`
- `PrismaticWeb.Components.DD.NbsReport.Core`
- `PrismaticWeb.Components.DD.NbsReport.Evidence`
- `PrismaticWeb.Components.DD.NbsReport.Helpers`
- `PrismaticWeb.Components.DD.NbsReport.Scoring`
- `PrismaticWeb.Components.DD.RiskConsole`
- `PrismaticWeb.Components.DD.RiskConsole.Dimensions`
- `PrismaticWeb.Components.DD.RiskConsole.Feed`
- `PrismaticWeb.Components.DD.RiskConsole.Header`
- `PrismaticWeb.Components.DD.RiskConsole.Helpers`
- `PrismaticWeb.Components.DD.RiskConsole.Metrics`
- `PrismaticWeb.Components.DD.RiskConsole.Target`
- `PrismaticWeb.Components.DashboardCards`
- `PrismaticWeb.Components.DashboardComponents`
- `PrismaticWeb.Components.DataTables`
- `PrismaticWeb.Components.DecisionCoreComponents`
- `PrismaticWeb.Components.DegradedModeBanner`
- `PrismaticWeb.Components.Density`
- `PrismaticWeb.Components.Enterprise`
- `PrismaticWeb.Components.ExecutiveCommandCard`
- `PrismaticWeb.Components.ExperimentResults`
- `PrismaticWeb.Components.FeatureCards`
- `PrismaticWeb.Components.Flowbite`
- `PrismaticWeb.Components.Flowbite.AdvancedTable`
- `PrismaticWeb.Components.Flowbite.ChartContainer`
- `PrismaticWeb.Components.Flowbite.CircularProgress`
- `PrismaticWeb.Components.Flowbite.LoadingSkeleton`
- `PrismaticWeb.Components.Flowbite.ModalDrawer`
- `PrismaticWeb.Components.Flowbite.StatusBadge`
- `PrismaticWeb.Components.Flowbite.ToastNotification`
- `PrismaticWeb.Components.Footer`
- `PrismaticWeb.Components.GlossaryTermLink`
- `PrismaticWeb.Components.HeartbeatIndicator`
- `PrismaticWeb.Components.HeroSection`
- `PrismaticWeb.Components.HubLayout`
- `PrismaticWeb.Components.InferredRolesPanel`
- `PrismaticWeb.Components.InspectPanel`
- `PrismaticWeb.Components.InvestigationUI`
- `PrismaticWeb.Components.LandingSection`
- `PrismaticWeb.Components.LearnButton`
- `PrismaticWeb.Components.LlmComponents`
- `PrismaticWeb.Components.LlmIrcComponents`
- `PrismaticWeb.Components.Marketing`
- `PrismaticWeb.Components.ModalsAndForms`
- `PrismaticWeb.Components.MycelialComponents`
- `PrismaticWeb.Components.Navigation`
- `PrismaticWeb.Components.Ops.PlaybookRunRow`
- `PrismaticWeb.Components.Ops.StatsCard`
- `PrismaticWeb.Components.OpsComponents`
- `PrismaticWeb.Components.OsintInvestigationForm`
- `PrismaticWeb.Components.PageChrome`
- `PrismaticWeb.Components.PageHeader`
- `PrismaticWeb.Components.PageShell`
- `PrismaticWeb.Components.ParameterControl`
- `PrismaticWeb.Components.PlatformManagementComponents`
- `PrismaticWeb.Components.PlatformQuickLinks`
- `PrismaticWeb.Components.PrismaticLayout`
- `PrismaticWeb.Components.ProgressBar`
- `PrismaticWeb.Components.ReplayUIHook`
- `PrismaticWeb.Components.SidebarComponents`
- `PrismaticWeb.Components.SocietyForm`
- `PrismaticWeb.Components.StatTile`
- `PrismaticWeb.Components.SyncButton`
- `PrismaticWeb.Components.SystemStatusComponent`
- `PrismaticWeb.Components.Tabs`
- `PrismaticWeb.Components.Telemetry.AbStatisticsComponent`
- `PrismaticWeb.Components.Telemetry.ConnectionHeartbeatComponent`
- `PrismaticWeb.Components.Telemetry.RefreshControlComponent`
- `PrismaticWeb.Components.Telemetry.StoragePerformanceComponent`
- `PrismaticWeb.Components.Telemetry.ViolationMetricsComponent`
- `PrismaticWeb.Components.ThemeManagement`
- `PrismaticWeb.Components.TypographyComponents`
- `PrismaticWeb.Components.UIComponents`
- `PrismaticWeb.Components.UnifiedTable`
- `PrismaticWeb.Components.Visualizations.ChartJs`
- `PrismaticWeb.Components.VoiceIOComponent`
- `PrismaticWeb.Components.VoiceInput`
- `PrismaticWeb.ContactLive`
- `PrismaticWeb.ContactNotifier`
- `PrismaticWeb.Content.ContentLoader`
- `PrismaticWeb.Content.MarkdownRenderer`
- `PrismaticWeb.ContentLive`
- `PrismaticWeb.Contexts.AgentExecutionContext`
- `PrismaticWeb.Contexts.AgentExecutionHistory`
- `PrismaticWeb.Contexts.AgentExecutionTracker`
- `PrismaticWeb.Contexts.AgentManagement`
- `PrismaticWeb.Contexts.AgentRegistry`
- `PrismaticWeb.Contexts.AgentRegistryCache`
- `PrismaticWeb.Contexts.AgentResultsIntegrator`
- `PrismaticWeb.Contexts.AgentSearchIndex`
- `PrismaticWeb.Contexts.AgentWorkflowExecutor`
- `PrismaticWeb.Contexts.CriminalComplaintTemplate`
- `PrismaticWeb.Contexts.CzechLegal`
- `PrismaticWeb.Contexts.CzechLegalCache`
- `PrismaticWeb.Contexts.CzechLegalIntelligence`
- `PrismaticWeb.Contexts.Disclosure`
- `PrismaticWeb.Contexts.Enterprise`
- `PrismaticWeb.Contexts.EnterpriseAgents`
- `PrismaticWeb.Contexts.EuOsintProviders`
- `PrismaticWeb.Contexts.EuropeanOSINTProviderGenerator`
- `PrismaticWeb.Contexts.FinancialIntelligence`
- `PrismaticWeb.Contexts.FraudInvestigation`
- `PrismaticWeb.Contexts.GlossaryContext`
- `PrismaticWeb.Contexts.InvestigationPlatform`
- `PrismaticWeb.Contexts.Investigations`
- `PrismaticWeb.Contexts.LegalCaseManagement`
- `PrismaticWeb.Contexts.LegalCaseTestSuite`
- `PrismaticWeb.Contexts.Osint`
- `PrismaticWeb.Contexts.OsintEmailAnalysis`
- `PrismaticWeb.Contexts.OsintEmailPerformance`
- `PrismaticWeb.Contexts.OsintEmailStorage`
- `PrismaticWeb.Contexts.OsintPersistent`
- `PrismaticWeb.Contexts.PowerGraph`
- `PrismaticWeb.Contexts.PromptCollections`
- `PrismaticWeb.Contexts.PromptLibraryContext`
- `PrismaticWeb.Contexts.PromptRuns`
- `PrismaticWeb.Contexts.PromptVersions`
- `PrismaticWeb.Contexts.Prompts`
- `PrismaticWeb.Contexts.VasinaPavlikCaseTest`
- `PrismaticWeb.Contexts.VitKalvodaConsolidation`
- `PrismaticWeb.Conversation.Analyzer`
- `PrismaticWeb.Conversation.FallacyDetector`
- `PrismaticWeb.Conversation.SentimentAnalyzer`
- `PrismaticWeb.Core.AdaptiveSystemLive`
- `PrismaticWeb.Core.EvolutionControlLive`
- `PrismaticWeb.Core.QuantumOptimizerLive`
- `PrismaticWeb.Core.SystemControlLive`
- `PrismaticWeb.CoreComponents`
- `PrismaticWeb.Crawler.IdnerCzLive`
- `PrismaticWeb.CrawlerLive`
- `PrismaticWeb.Crisis.EmergencyResponseLive`
- `PrismaticWeb.Crisis.NegotiationTrainerLive`
- `PrismaticWeb.Crisis.SimulationLabLive`
- `PrismaticWeb.CrisisIntelligenceLive`
- `PrismaticWeb.CrossDomainCoordinator`
- `PrismaticWeb.CrossDomainPubSub`
- `PrismaticWeb.CustomerDiscovery.Calendar.CalendlyClient`
- `PrismaticWeb.CustomerDiscovery.Calendar.GoogleCalendarClient`
- `PrismaticWeb.CustomerDiscovery.CalendarService`
- `PrismaticWeb.CustomerDiscovery.EmailService`
- `PrismaticWeb.CustomerDiscovery.FollowUpRules`
- `PrismaticWeb.CustomerDiscovery.FollowUpScheduler`
- `PrismaticWeb.CustomerDiscovery.LinkedInService`
- `PrismaticWeb.CustomerDiscovery.Prospect`
- `PrismaticWeb.CustomerDiscovery.ProspectManager`
- `PrismaticWeb.CustomerDiscovery.ScheduledFollowUp`
- `PrismaticWeb.CustomerDiscovery.TemplateManager`
- `PrismaticWeb.CustomerDiscoveryLive`
- `PrismaticWeb.CzechCrawlerLive`
- `PrismaticWeb.CzechEntitiesController`
- `PrismaticWeb.CzechEntitiesLive`
- `PrismaticWeb.CzechLegal.CacheManager`
- `PrismaticWeb.CzechLegal.CircuitBreaker`
- `PrismaticWeb.CzechLegal.Clients.Ares`
- `PrismaticWeb.CzechLegal.Clients.Cuzk`
- `PrismaticWeb.CzechLegal.Clients.InfoSoud`
- `PrismaticWeb.CzechLegal.Clients.Isir`
- `PrismaticWeb.CzechLegal.Clients.JusticeCz`
- `PrismaticWeb.CzechLegal.Clients.Rzp`
- `PrismaticWeb.CzechLegal.Orchestrator`
- `PrismaticWeb.CzechLegal.RateLimiter`
- `PrismaticWeb.CzechLegal.Schema.CachedEntity`
- `PrismaticWeb.CzechLegal.SourceRegistry`
- `PrismaticWeb.CzechLegalOsintLive`
- `PrismaticWeb.CzechLegalResultsLive`
- `PrismaticWeb.CzechRegistriesLive`
- `PrismaticWeb.DD.BulkLive`
- `PrismaticWeb.DD.CalibrationLive`
- `PrismaticWeb.DD.Capital.FrameLive`
- `PrismaticWeb.DD.Capital.IntakeLive`
- `PrismaticWeb.DD.CaseStore`
- `PrismaticWeb.DD.Cases.Components.CaseTimeline`
- `PrismaticWeb.DD.Cases.Components.DigitalFootprintModal`
- `PrismaticWeb.DD.Cases.Components.EntitiesAddModal`
- `PrismaticWeb.DD.Cases.Components.EntitiesFilterBar`
- `PrismaticWeb.DD.Cases.Components.EntitiesTable`
- `PrismaticWeb.DD.Cases.Components.GraphTab`
- `PrismaticWeb.DD.Cases.Components.InvestigationsTab`
- `PrismaticWeb.DD.Cases.Components.List.CasesList`
- `PrismaticWeb.DD.Cases.Components.List.EmptyState`
- `PrismaticWeb.DD.Cases.Components.List.FilterBar`
- `PrismaticWeb.DD.Cases.Components.MarkdownTab`
- `PrismaticWeb.DD.Cases.Components.Overview.CaseInfoCard`
- `PrismaticWeb.DD.Cases.Components.Overview.DigitalFootprintPanel`
- `PrismaticWeb.DD.Cases.Components.Overview.EntityBreakdown`
- `PrismaticWeb.DD.Cases.Components.Overview.FootprintCards`
- `PrismaticWeb.DD.Cases.Components.Overview.InvestigationIdentifiers`
- `PrismaticWeb.DD.Cases.Components.Overview.InvestigationIntelligence`
- `PrismaticWeb.DD.Cases.Components.Overview.InvestigationNotes`
- `PrismaticWeb.DD.Cases.Components.Overview.QuickActions`
- `PrismaticWeb.DD.Cases.Components.Overview.RelationshipTypes`
- `PrismaticWeb.DD.Cases.Components.Overview.StatsGrid`
- `PrismaticWeb.DD.Cases.Components.Overview.Tags`
- `PrismaticWeb.DD.Cases.Components.Overview.TopEntitiesPreview`
- `PrismaticWeb.DD.Cases.Components.StatusWorkflowBar`
- `PrismaticWeb.DD.Cases.Components.TabHeader`
- `PrismaticWeb.DD.Cases.Components.TabNav`
- `PrismaticWeb.DD.Cases.EventHandlers`
- `PrismaticWeb.DD.Cases.Helpers`
- `PrismaticWeb.DD.Cases.Helpers.Badges`
- `PrismaticWeb.DD.Cases.Helpers.MarkdownRenderer`
- `PrismaticWeb.DD.Cases.Helpers.TabUtils`
- `PrismaticWeb.DD.Cases.Queries`
- `PrismaticWeb.DD.CasesLiveNew`
- `PrismaticWeb.DD.DDLayout`
- `PrismaticWeb.DD.DashboardLive`
- `PrismaticWeb.DD.Dataroom.DealLive`
- `PrismaticWeb.DD.Dataroom.DocumentsLive`
- `PrismaticWeb.DD.Dataroom.OverviewLive`
- `PrismaticWeb.DD.Dataroom.QADetailLive`
- `PrismaticWeb.DD.Dataroom.QALive`
- `PrismaticWeb.DD.DecisionDetailLive`
- `PrismaticWeb.DD.DecisionsLive`
- `PrismaticWeb.DD.EntitiesLive`
- `PrismaticWeb.DD.EntityProfileLive`
- `PrismaticWeb.DD.GraphLive`
- `PrismaticWeb.DD.IntakeCaseShowLive`
- `PrismaticWeb.DD.IntakeLive`
- `PrismaticWeb.DD.InvestigateLive`
- `PrismaticWeb.DD.PipelineLive`
- `PrismaticWeb.DD.PipelineRunLive`
- `PrismaticWeb.DD.QuickInvestigateLive`
- `PrismaticWeb.DD.ReportLive`
- `PrismaticWeb.DD.RuntimePipelineLive`
- `PrismaticWeb.DarkWebIntelligenceLive`
- `PrismaticWeb.Dashboard.MetricCalculator`
- `PrismaticWeb.DashboardComponents`
- `PrismaticWeb.DashboardComponents.Pipeline`
- `PrismaticWeb.DashboardComponents.Sparkline`
- `PrismaticWeb.DashboardLive`
- `PrismaticWeb.DashboardTheme`
- `PrismaticWeb.Dashboards.OrchestrateLive`
- `PrismaticWeb.Dashboards.PreviewLive`
- `PrismaticWeb.DdCasesApiController`
- `PrismaticWeb.DdSessionReportController`
- `PrismaticWeb.DdStaticCasesApiController`
- `PrismaticWeb.DecisionCore.DecisionCoreLive`
- `PrismaticWeb.DecisionInfrastructureLive`
- `PrismaticWeb.Demo`
- `PrismaticWeb.Demo.AgentsDemoLive`
- `PrismaticWeb.Demo.ArchitectureDemoLive`
- `PrismaticWeb.Demo.DdDemoLive`
- `PrismaticWeb.Demo.DecisionTraceLive`
- `PrismaticWeb.Demo.DemoHubLive`
- `PrismaticWeb.Demo.DemoRun`
- `PrismaticWeb.Demo.EndToEndStreamingLive`
- `PrismaticWeb.Demo.HealthDemoLive`
- `PrismaticWeb.Demo.OsintEmailDemoLive`
- `PrismaticWeb.DemoRunLive`
- `PrismaticWeb.Deploy`
- `PrismaticWeb.Dev.ConsoleLive`
- `PrismaticWeb.DevCodeLive`
- `PrismaticWeb.DevOps.ExcellenceLive`
- `PrismaticWeb.DevTool`
- `PrismaticWeb.DevToolEnhanced`
- `PrismaticWeb.DevTools.BenchmarkRunner`
- `PrismaticWeb.DevTools.Benchmarks.IndexLive`
- `PrismaticWeb.DevTools.BenchmarksLive`
- `PrismaticWeb.DevTools.Coverage`
- `PrismaticWeb.DevTools.Coverage.AppLive`
- `PrismaticWeb.DevTools.Coverage.DataLoader`
- `PrismaticWeb.DevTools.Coverage.IndexLive`
- `PrismaticWeb.DevTools.Coverage.ModuleLive`
- `PrismaticWeb.DevTools.CoverageLive`
- `PrismaticWeb.DevTools.DashboardLive`
- `PrismaticWeb.DevTools.DocBrowser`
- `PrismaticWeb.DevTools.DocBrowser.DocumentationGenerator`
- `PrismaticWeb.DevTools.DocBrowser.DocumentationParser`
- `PrismaticWeb.DevTools.DocBrowserTool`
- `PrismaticWeb.DevTools.Docs.IndexLive`
- `PrismaticWeb.DevTools.Docs.ModuleLive`
- `PrismaticWeb.DevTools.DocsLive`
- `PrismaticWeb.DevTools.EnhancedRegistry`
- `PrismaticWeb.DevTools.IndexLive`
- `PrismaticWeb.DevTools.PerformanceCache`
- `PrismaticWeb.DevTools.PerformanceMonitor`
- `PrismaticWeb.DevTools.Registry`
- `PrismaticWeb.DevTools.TestRunner`
- `PrismaticWeb.DevTools.TestRunnerTool`
- `PrismaticWeb.DevTools.Tests.IndexLive`
- `PrismaticWeb.DevTools.TestsLive`
- `PrismaticWeb.DevToolsComponents`
- `PrismaticWeb.Devcode.MyceliumRegistry`
- `PrismaticWeb.DeveloperPortalLive`
- `PrismaticWeb.DisclosureLive`
- `PrismaticWeb.Docs.HealthChecker`
- `PrismaticWeb.Docs.HealthController`
- `PrismaticWeb.Docs.HealthLive`
- `PrismaticWeb.Docs.LinkValidator`
- `PrismaticWeb.Docs.Scanner`
- `PrismaticWeb.EliminatorLive`
- `PrismaticWeb.EmailInvestigationLive`
- `PrismaticWeb.Endpoint`
- `PrismaticWeb.EnterpriseComponents`
- `PrismaticWeb.EnterpriseConsolidationLive`
- `PrismaticWeb.EnterpriseDependenciesLive`
- `PrismaticWeb.EnterpriseFinancialLive`
- `PrismaticWeb.EnterpriseIntelligenceLive`
- `PrismaticWeb.EnterpriseMarketLive`
- `PrismaticWeb.EnterpriseRevenueChannelLive`
- `PrismaticWeb.EnterpriseRevenueCohortLive`
- `PrismaticWeb.EnterpriseRevenueForecastLive`
- `PrismaticWeb.EnterpriseRevenueLive`
- `PrismaticWeb.EnterpriseRevenueMetricLive`
- `PrismaticWeb.EnterpriseRevenueStreamLive`
- `PrismaticWeb.EnterpriseRiskLive`
- `PrismaticWeb.ErrorController`
- `PrismaticWeb.ErrorHTML`
- `PrismaticWeb.ErrorIntelligenceController`
- `PrismaticWeb.ErrorJSON`
- `PrismaticWeb.EuOsintProviderApiController`
- `PrismaticWeb.EuOsintProviderShowLive`
- `PrismaticWeb.EuOsintProvidersLive`
- `PrismaticWeb.EvidenceLive`
- `PrismaticWeb.EvoStatsLive`
- `PrismaticWeb.ExecutiveDetailLive`
- `PrismaticWeb.ExecutiveLive`
- `PrismaticWeb.FacebookIntelligenceLive`
- `PrismaticWeb.FallbackController`
- `PrismaticWeb.FinancialIntelligenceLive`
- `PrismaticWeb.FlowDesignerLive`
- `PrismaticWeb.Flowbite.LLM`
- `PrismaticWeb.FlowbiteController`
- `PrismaticWeb.FlowbiteLive`
- `PrismaticWeb.Gettext`
- `PrismaticWeb.GlossaryController`
- `PrismaticWeb.GlossaryDemoLive`
- `PrismaticWeb.GlossaryHoverComponent`
- `PrismaticWeb.GlossaryHoverController`
- `PrismaticWeb.GlossaryHoverFallback`
- `PrismaticWeb.GlossaryJSON`
- `PrismaticWeb.GlossaryLive`
- `PrismaticWeb.GlossaryTermLive`
- `PrismaticWeb.GoldenPathAnalyticsLive`
- `PrismaticWeb.GoldenPathExportController`
- `PrismaticWeb.GoldenPathInvestigationLive`
- `PrismaticWeb.GoogleDorkLive`
- `PrismaticWeb.GoogleDorksLive`
- `PrismaticWeb.GraphAnalysisLive`
- `PrismaticWeb.GraphQL.Intelligence.Controller`
- `PrismaticWeb.GraphQL.Intelligence.DataSource`
- `PrismaticWeb.GraphQL.Intelligence.Resolvers`
- `PrismaticWeb.GraphQL.Intelligence.Schema`
- `PrismaticWeb.GraphQL.Intelligence.Serializer`
- `PrismaticWeb.GraphQL.Intelligence.Subscriptions`
- `PrismaticWeb.GraphQL.Intelligence.Types`
- `PrismaticWeb.Hawkeye.AnalyticsDashboardLive`
- `PrismaticWeb.Hawkeye.GDPRDashboardLive`
- `PrismaticWeb.Hawkeye.HomeLive`
- `PrismaticWeb.Hawkeye.SessionReplayLive`
- `PrismaticWeb.Hawkeye.Settings.BillingLive`
- `PrismaticWeb.HawkeyeLandingController`
- `PrismaticWeb.HawkeyeLandingHTML`
- `PrismaticWeb.HawkeyeLandingLive`
- `PrismaticWeb.Health`
- `PrismaticWeb.Health.PlatformLive`
- `PrismaticWeb.HealthController`
- `PrismaticWeb.HealthLive`
- `PrismaticWeb.HealthMonitor`
- `PrismaticWeb.Helpers.MCPExecution`
- `PrismaticWeb.Helpers.RoutableTabs`
- `PrismaticWeb.HomeLive`
- `PrismaticWeb.Hooks.EpistemicFilterHook`
- `PrismaticWeb.Hooks.ObservabilityHook`
- `PrismaticWeb.Hub.ObservabilityLive`
- `PrismaticWeb.Hub.QualityReportsLive`
- `PrismaticWeb.IdeLive`
- `PrismaticWeb.IdeLive.Browser`
- `PrismaticWeb.IdeLive.Inspector`
- `PrismaticWeb.IdeLive.Transcript`
- `PrismaticWeb.IdeLiveRevamped`
- `PrismaticWeb.IntelExportController`
- `PrismaticWeb.Intelligence.Aggregator`
- `PrismaticWeb.Intelligence.CommandCenterLive`
- `PrismaticWeb.Intelligence.CommandHandler`
- `PrismaticWeb.Intelligence.CosmicQualityAnalyzer`
- `PrismaticWeb.Intelligence.CrawlerMonitor`
- `PrismaticWeb.Intelligence.Exporter`
- `PrismaticWeb.Intelligence.Formatters.JSON`
- `PrismaticWeb.Intelligence.Formatters.LLMOptimized`
- `PrismaticWeb.Intelligence.Formatters.Markdown`
- `PrismaticWeb.Intelligence.FusionLive`
- `PrismaticWeb.Intelligence.IndexBuilder`
- `PrismaticWeb.Intelligence.InvestigationComponents`
- `PrismaticWeb.Intelligence.InvestigationLive`
- `PrismaticWeb.Intelligence.LiveCommandCenterLive`
- `PrismaticWeb.Intelligence.MultiCrawlerCoordinator`
- `PrismaticWeb.IntelligenceDashboardLive`
- `PrismaticWeb.IntelligenceLive.DebtLive`
- `PrismaticWeb.IntelligenceLive.HealingLive`
- `PrismaticWeb.IntelligenceLive.IntegrationLive`
- `PrismaticWeb.IntelligenceLive.QualityLive`
- `PrismaticWeb.Investigation.CaseDetailLive`
- `PrismaticWeb.Investigation.CasesLive`
- `PrismaticWeb.Investigation.Components.CaseForm`
- `PrismaticWeb.Investigation.ReportDetailLive`
- `PrismaticWeb.InvestigationConsoleLive`
- `PrismaticWeb.InvestigationDashboardLive`
- `PrismaticWeb.InvestigationExportController`
- `PrismaticWeb.InvestigationLive`
- `PrismaticWeb.InvestigationPipelineLive`
- `PrismaticWeb.InvestigationProgressLive`
- `PrismaticWeb.Investigations.DashboardLive`
- `PrismaticWeb.InvestigationsController`
- `PrismaticWeb.JobMonitoringLive`
- `PrismaticWeb.Kernel.AgentsProvider`
- `PrismaticWeb.Kernel.BlackboardProvider`
- `PrismaticWeb.Kernel.LLMProvider`
- `PrismaticWeb.Kernel.OverviewProvider`
- `PrismaticWeb.Kernel.SystemProvider`
- `PrismaticWeb.KernelAdrLive`
- `PrismaticWeb.KernelAgentsLive`
- `PrismaticWeb.KernelAiPlatformLive`
- `PrismaticWeb.KernelBlackboardLive`
- `PrismaticWeb.KernelDashboardEnhancedLive`
- `PrismaticWeb.KernelDashboardLive`
- `PrismaticWeb.KernelDiagnosticsEnhancedLive`
- `PrismaticWeb.KernelDiagnosticsLive`
- `PrismaticWeb.KernelLayout`
- `PrismaticWeb.KernelLlmDetailLive`
- `PrismaticWeb.KernelLlmLive`
- `PrismaticWeb.KernelOperationsLive`
- `PrismaticWeb.KernelOverviewLive`
- `PrismaticWeb.KernelSettingsLive`
- `PrismaticWeb.KernelSystemLive`
- `PrismaticWeb.KnowledgeApiController`
- `PrismaticWeb.KnowledgePerformanceLive`
- `PrismaticWeb.KnowledgeSearchLive`
- `PrismaticWeb.LLM.Behaviours.ChatLog`
- `PrismaticWeb.LLM.Behaviours.LLMClient`
- `PrismaticWeb.LLM.Behaviours.Presence`
- `PrismaticWeb.LLM.Behaviours.SocietyDirectory`
- `PrismaticWeb.LLM.BlackboardBridge`
- `PrismaticWeb.LLM.BlackboardBridge.Mock`
- `PrismaticWeb.LLM.BlackboardBridge.Real`
- `PrismaticWeb.LLM.CLI.BackendAdapter`
- `PrismaticWeb.LLM.CLI.Commands`
- `PrismaticWeb.LLM.CLI.Commands.Reload`
- `PrismaticWeb.LLM.CLI.Config`
- `PrismaticWeb.LLM.CLI.Session`
- `PrismaticWeb.LLM.CLI.Streamer`
- `PrismaticWeb.LLM.CLI.TaskHelpers`
- `PrismaticWeb.LLM.ChatLog.Stub`
- `PrismaticWeb.LLM.ChatRegistry`
- `PrismaticWeb.LLM.ChatSession`
- `PrismaticWeb.LLM.ChatSupervisor`
- `PrismaticWeb.LLM.CircuitBreaker`
- `PrismaticWeb.LLM.Client`
- `PrismaticWeb.LLM.Client.Behaviour`
- `PrismaticWeb.LLM.Client.CircuitBreaker`
- `PrismaticWeb.LLM.Client.Gateway`
- `PrismaticWeb.LLM.Client.LMStudio`
- `PrismaticWeb.LLM.Client.LMStudioOpenAI`
- `PrismaticWeb.LLM.Client.LlamaCPP`
- `PrismaticWeb.LLM.Client.Ollama`
- `PrismaticWeb.LLM.Client.OllamaOpenAI`
- `PrismaticWeb.LLM.Client.Stub`
- `PrismaticWeb.LLM.Config`
- `PrismaticWeb.LLM.CostTracker`
- `PrismaticWeb.LLM.DashboardLive`
- `PrismaticWeb.LLM.FlowbiteKnowledge`
- `PrismaticWeb.LLM.Gateway`
- `PrismaticWeb.LLM.Gateway.Errors`
- `PrismaticWeb.LLM.Graph.KuzuBridge`
- `PrismaticWeb.LLM.HubLive`
- `PrismaticWeb.LLM.IntelligentRouter`
- `PrismaticWeb.LLM.MemoryManager`
- `PrismaticWeb.LLM.ModelSelectorLive`
- `PrismaticWeb.LLM.Orchestrator`
- `PrismaticWeb.LLM.Presence.Stub`
- `PrismaticWeb.LLM.Presets`
- `PrismaticWeb.LLM.PricingTiers`
- `PrismaticWeb.LLM.ProviderDetector`
- `PrismaticWeb.LLM.ProviderManager`
- `PrismaticWeb.LLM.Providers.AnthropicAdapter`
- `PrismaticWeb.LLM.Providers.Behaviour`
- `PrismaticWeb.LLM.Providers.LMStudioAdapter`
- `PrismaticWeb.LLM.Providers.OllamaAdapter`
- `PrismaticWeb.LLM.Providers.OpenAIAdapter`
- `PrismaticWeb.LLM.Providers.OpenRouterAdapter`
- `PrismaticWeb.LLM.RateLimiter`
- `PrismaticWeb.LLM.RequestValidator`
- `PrismaticWeb.LLM.RetryPolicy`
- `PrismaticWeb.LLM.RoomLive`
- `PrismaticWeb.LLM.RoutingControlLive`
- `PrismaticWeb.LLM.Search.MeilisearchBridge`
- `PrismaticWeb.LLM.SocietyDirectory.Stub`
- `PrismaticWeb.LLM.StreamParser`
- `PrismaticWeb.LLM.TokenPool`
- `PrismaticWeb.Lab.GlossaryLive`
- `PrismaticWeb.Lab.GlossaryLiveComponents`
- `PrismaticWeb.Lab.GlossaryParser`
- `PrismaticWeb.Lab.GlossaryTest`
- `PrismaticWeb.Labs.DataAnalysisLive`
- `PrismaticWeb.Labs.ExecutorLive`
- `PrismaticWeb.Labs.ExperimentCatalogLive`
- `PrismaticWeb.Labs.ExperimentLive`
- `PrismaticWeb.Labs.IndexLive`
- `PrismaticWeb.Labs.NewLive`
- `PrismaticWeb.Labs.SessionsLive`
- `PrismaticWeb.Labs.ShowLive`
- `PrismaticWeb.Labs.VisitorIntelligenceDemoLive`
- `PrismaticWeb.Labs.VisitorIntelligenceDetailLive`
- `PrismaticWeb.Landing.ArchitectureGraph`
- `PrismaticWeb.Landing.CorporateDdLive`
- `PrismaticWeb.Landing.DecisionLandingLive`
- `PrismaticWeb.Landing.HrScreeningLive`
- `PrismaticWeb.Landing.LiveData`
- `PrismaticWeb.Landing.OsintDossierLive`
- `PrismaticWeb.Landing.PlatformTruthCache`
- `PrismaticWeb.LandingAI.RateLimiter`
- `PrismaticWeb.LandingAI.SessionManager`
- `PrismaticWeb.LandingAI.SessionManager.SessionContext`
- `PrismaticWeb.LandingAI.Telemetry`
- `PrismaticWeb.LandingController`
- `PrismaticWeb.LandingDemoSeed`
- `PrismaticWeb.LandingHTML`
- `PrismaticWeb.LandingLive`
- `PrismaticWeb.LandingLiveEnhanced`
- `PrismaticWeb.LandingLiveV2`
- `PrismaticWeb.Layouts`
- `PrismaticWeb.Leads.LeadStore`
- `PrismaticWeb.LearnRouterLive`
- `PrismaticWeb.LegalCasesLive`
- `PrismaticWeb.LegalComplianceLive`
- `PrismaticWeb.LegalDocumentsLive`
- `PrismaticWeb.LegalPerformanceAnalyticsLive`
- `PrismaticWeb.LinkAnalysisLive`
- `PrismaticWeb.Live.Commits.GitLog`
- `PrismaticWeb.Live.Components.AgentEnrichmentPanel`
- `PrismaticWeb.Live.Components.AgentExecutionMonitor`
- `PrismaticWeb.Live.Components.WorkflowExecutionMonitor`
- `PrismaticWeb.Live.DemoScenarios.Default`
- `PrismaticWeb.Live.Helpers.RBAC`
- `PrismaticWeb.Live.Helpers.VisibilityRefresh`
- `PrismaticWeb.Live.Hooks.PerformanceHook`
- `PrismaticWeb.Live.LLM.StreamingResponseComponent`
- `PrismaticWeb.Live.PatternPropagationLive`
- `PrismaticWeb.Live.System.MonitoringLive`
- `PrismaticWeb.Live.Tracking.DashboardLive`
- `PrismaticWeb.Live.VisitorIntelligence.DashboardLive`
- `PrismaticWeb.LiveSessionHook`
- `PrismaticWeb.LivingIntelligenceLive`
- `PrismaticWeb.LlmComparisonLive`
- `PrismaticWeb.LlmHubLive`
- `PrismaticWeb.LlmHubLiveComplete`
- `PrismaticWeb.LlmIrcDemoLive`
- `PrismaticWeb.LlmPromptLibraryLive`
- `PrismaticWeb.Locale`
- `PrismaticWeb.LocaleController`
- `PrismaticWeb.LocaleHook`
- `PrismaticWeb.Logger.FileBackend`
- `PrismaticWeb.MA.MADashboardLive`
- `PrismaticWeb.MCP.Auth`
- `PrismaticWeb.MCP.Helpers`
- `PrismaticWeb.MCP.Telemetry`
- `PrismaticWeb.MCP.Validation`
- `PrismaticWeb.MCP.WebhookController`
- `PrismaticWeb.MCPAgentController`
- `PrismaticWeb.MCPBlackboardController`
- `PrismaticWeb.MCPChatController`
- `PrismaticWeb.MCPDashboardLive`
- `PrismaticWeb.MCPDiagnosticsController`
- `PrismaticWeb.MCPMonitoringLive`
- `PrismaticWeb.MCPProtocolController`
- `PrismaticWeb.MCPPubSubController`
- `PrismaticWeb.Mailer`
- `PrismaticWeb.Manipulation.DashboardLive`
- `PrismaticWeb.Mcp.BlackboardLive`
- `PrismaticWeb.Mcp.ConfigLive`
- `PrismaticWeb.Mcp.CoordinationController`
- `PrismaticWeb.Mcp.EventsLive`
- `PrismaticWeb.Mcp.HealthLive`
- `PrismaticWeb.Mcp.LiveCoordinatorLive`
- `PrismaticWeb.Mcp.RunsLive`
- `PrismaticWeb.Mcp.ServerDetailLive`
- `PrismaticWeb.Mcp.ServerLive`
- `PrismaticWeb.Mcp.ServersLive`
- `PrismaticWeb.Mcp.ToolsLive`
- `PrismaticWeb.McpApiController`
- `PrismaticWeb.McpInfrastructureLive`
- `PrismaticWeb.McpLive`
- `PrismaticWeb.MendelDashboardLive`
- `PrismaticWeb.Meta.RegistryLive`
- `PrismaticWeb.MetaEvolutionLive`
- `PrismaticWeb.Metrics.Collector`
- `PrismaticWeb.Metrics.HealthMonitoring`
- `PrismaticWeb.Metrics.HistoryManager`
- `PrismaticWeb.Metrics.HistoryManagerOptimized`
- `PrismaticWeb.Metrics.MigrationFramework`
- `PrismaticWeb.Metrics.NablaInfinityEngine`
- `PrismaticWeb.Metrics.PerformanceMonitor`
- `PrismaticWeb.Metrics.PluginBehaviour`
- `PrismaticWeb.Metrics.PluginSystem`
- `PrismaticWeb.Metrics.ThreeNLEngine`
- `PrismaticWeb.Metrics.ThreeNLEngine.FusionLayer`
- `PrismaticWeb.Metrics.ThreeNLEngine.LinguisticLayer`
- `PrismaticWeb.Metrics.ThreeNLEngine.LogicLayer`
- `PrismaticWeb.Metrics.ThreeNLEngine.NeuralLayer`
- `PrismaticWeb.MetricsController`
- `PrismaticWeb.MetricsIntelligenceLive`
- `PrismaticWeb.MigrationLive`
- `PrismaticWeb.MirrorChannel`
- `PrismaticWeb.MirrorController`
- `PrismaticWeb.MirrorLive`
- `PrismaticWeb.Mock.RVEServer`
- `PrismaticWeb.Mock.RVEServer.HealthHandler`
- `PrismaticWeb.Mock.RVEServer.NotFoundHandler`
- `PrismaticWeb.Mock.RVEServer.ReportHandler`
- `PrismaticWeb.Mock.RVEServer.TestInjectHandler`
- `PrismaticWeb.Monitoring.AuthSecuritySetup`
- `PrismaticWeb.Monitoring.PerformanceDashboardLive`
- `PrismaticWeb.Monitoring.ProductionHealthLive`
- `PrismaticWeb.Monitoring.RouteDashboardLive`
- `PrismaticWeb.MonitoringLive`
- `PrismaticWeb.Monitors.ProductionRiskMonitor`
- `PrismaticWeb.MultiAgentChatLive`
- `PrismaticWeb.Mycelial.LLM.OrganicCoordinator`
- `PrismaticWeb.MycelialBridgeDashboardLive`
- `PrismaticWeb.MycelialDashboardLive`
- `PrismaticWeb.MycelialNetworkLive`
- `PrismaticWeb.MyceliumApiController`
- `PrismaticWeb.Nav`
- `PrismaticWeb.Navigation.Registry`
- `PrismaticWeb.Navigation.RouteGate`
- `PrismaticWeb.Navigation.RouteValidator`
- `PrismaticWeb.Navigation.SupremeTestCoordinator`
- `PrismaticWeb.Navigation.Telemetry`
- `PrismaticWeb.Navigation.TestingFramework`
- `PrismaticWeb.NavigationRedirectController`
- `PrismaticWeb.NmndDashboardLive`
- `PrismaticWeb.NotImplementedLive`
- `PrismaticWeb.OSINT.GraphLive`
- `PrismaticWeb.OSINTComponents`
- `PrismaticWeb.OSINTIntelligenceLive`
- `PrismaticWeb.Observability.SecurityIntegration`
- `PrismaticWeb.ObservabilityController`
- `PrismaticWeb.ObservabilityLive`
- `PrismaticWeb.OperationsCenterLive`
- `PrismaticWeb.OperationsLive`
- `PrismaticWeb.Ops`
- `PrismaticWeb.Ops.AuditEvent`
- `PrismaticWeb.Ops.AuditStore`
- `PrismaticWeb.Ops.BlackOps.AuthorizationFramework`
- `PrismaticWeb.Ops.BlackOps.ExecutionMonitor`
- `PrismaticWeb.Ops.BlackOps.Operations.AdvancedOSINTSurveillance`
- `PrismaticWeb.Ops.BlackOps.Operations.DeceptionMisdirection`
- `PrismaticWeb.Ops.BlackOps.Operations.DigitalInfiltration`
- `PrismaticWeb.Ops.BlackOps.Operations.PsychologicalWarfare`
- `PrismaticWeb.Ops.BlackOps.OperationsRegistry`
- `PrismaticWeb.Ops.BlackOps.ParameterValidation`
- `PrismaticWeb.Ops.BlackOpsAuditLive`
- `PrismaticWeb.Ops.BlackOpsAuthorizationLive`
- `PrismaticWeb.Ops.BlackOpsLive`
- `PrismaticWeb.Ops.CognitiveOps.AuthorizationFramework`
- `PrismaticWeb.Ops.CognitiveOps.ExecutionMonitor`
- `PrismaticWeb.Ops.CognitiveOps.Operations.CognitiveAnalysis`
- `PrismaticWeb.Ops.CognitiveOps.Operations.MLPipelines`
- `PrismaticWeb.Ops.CognitiveOps.Operations.MultiModelOrchestration`
- `PrismaticWeb.Ops.CognitiveOps.Operations.NeuralNetworks`
- `PrismaticWeb.Ops.CognitiveOps.OperationsRegistry`
- `PrismaticWeb.Ops.CognitiveOps.ParameterValidation`
- `PrismaticWeb.Ops.CognitiveOpsLive`
- `PrismaticWeb.Ops.Command`
- `PrismaticWeb.Ops.CommandBroker`
- `PrismaticWeb.Ops.CoreConsoleLive`
- `PrismaticWeb.Ops.Crypto`
- `PrismaticWeb.Ops.DashboardLive`
- `PrismaticWeb.Ops.DefensiveOpsLive`
- `PrismaticWeb.Ops.EvidenceVaultLive`
- `PrismaticWeb.Ops.Execution`
- `PrismaticWeb.Ops.GrayOpsLive`
- `PrismaticWeb.Ops.Metric`
- `PrismaticWeb.Ops.NavigationLive`
- `PrismaticWeb.Ops.Operation`
- `PrismaticWeb.Ops.OperationExecutionLive`
- `PrismaticWeb.Ops.OperationExecutorLive`
- `PrismaticWeb.Ops.OperationLive`
- `PrismaticWeb.Ops.OperationsDashboardLive`
- `PrismaticWeb.Ops.OperationsNavigatorLive`
- `PrismaticWeb.Ops.OpsLive`
- `PrismaticWeb.Ops.OversightBoardLive`
- `PrismaticWeb.Ops.Playbook`
- `PrismaticWeb.Ops.PolicyEngine`
- `PrismaticWeb.Ops.PsychologicalOps.AuthorizationFramework`
- `PrismaticWeb.Ops.PsychologicalOps.ExecutionMonitor`
- `PrismaticWeb.Ops.PsychologicalOps.Operations.BehavioralInfluence`
- `PrismaticWeb.Ops.PsychologicalOps.Operations.CognitiveBiasExploitation`
- `PrismaticWeb.Ops.PsychologicalOps.Operations.MassPsychology`
- `PrismaticWeb.Ops.PsychologicalOps.Operations.SocialEngineeringTactics`
- `PrismaticWeb.Ops.PsychologicalOps.OperationsRegistry`
- `PrismaticWeb.Ops.PsychologicalOps.ParameterValidation`
- `PrismaticWeb.Ops.PsychologicalOpsLive`
- `PrismaticWeb.Ops.PubSub`
- `PrismaticWeb.Ops.ReconOpsLive`
- `PrismaticWeb.Ops.StrategicOpsLive`
- `PrismaticWeb.Ops.SynthesisOpsLive`
- `PrismaticWeb.Ops.TacticalOpsLive`
- `PrismaticWeb.Ops.WhiteOpsLive`
- `PrismaticWeb.OpsDashboardLive`
- `PrismaticWeb.OpsLive`
- `PrismaticWeb.OptimizedAgentRegistryLive`
- `PrismaticWeb.OrchestrationSessionLive`
- `PrismaticWeb.OrchestratorComponents`
- `PrismaticWeb.OrchestratorDashboardLive`
- `PrismaticWeb.OrchestratorHealthController`
- `PrismaticWeb.Osint.CategoryLive`
- `PrismaticWeb.Osint.EvidenceExporter`
- `PrismaticWeb.Osint.InvestigationLive`
- `PrismaticWeb.Osint.InvestorDemoLive`
- `PrismaticWeb.Osint.PersonProfileLive`
- `PrismaticWeb.Osint.PublicDemoLive`
- `PrismaticWeb.Osint.PublicEmailInvestigationLive`
- `PrismaticWeb.Osint.SettingsLive`
- `PrismaticWeb.Osint.SourceHealthLive`
- `PrismaticWeb.Osint.ToolDetailLive`
- `PrismaticWeb.Osint.ToolboxLive`
- `PrismaticWeb.OsintAnalyticsLive`
- `PrismaticWeb.OsintAnalyzeLive`
- `PrismaticWeb.OsintApiController`
- `PrismaticWeb.OsintCaseDetailLive`
- `PrismaticWeb.OsintCasesLive`
- `PrismaticWeb.OsintGraphLive`
- `PrismaticWeb.OsintInvestigateLive`
- `PrismaticWeb.OsintLive`
- `PrismaticWeb.OsintPersonProfileLive`
- `PrismaticWeb.OsintRelationshipsLive`
- `PrismaticWeb.OsintReportsLive`
- `PrismaticWeb.OsintReportsLiveEnhanced`
- `PrismaticWeb.OsintRunProgressLive`
- `PrismaticWeb.OsintTimelineLive`
- `PrismaticWeb.PDF.GoldenPathPDF`
- `PrismaticWeb.PageController`
- `PrismaticWeb.PageHTML`
- `PrismaticWeb.PeopleIntelligence.CandidateAggregator`
- `PrismaticWeb.PeopleIntelligence.CandidateScorer`
- `PrismaticWeb.PerformanceDashboardLive`
- `PrismaticWeb.Perimeter.AssetDetailLive`
- `PrismaticWeb.Perimeter.AssetsLive`
- `PrismaticWeb.Perimeter.ComplianceLive`
- `PrismaticWeb.Perimeter.Components.ComplianceStatusComponent`
- `PrismaticWeb.Perimeter.Components.GradeBadgeComponent`
- `PrismaticWeb.Perimeter.Components.RiskSummaryComponent`
- `PrismaticWeb.Perimeter.DashboardLive`
- `PrismaticWeb.Perimeter.DataTransformer`
- `PrismaticWeb.Perimeter.EasmDashboardLive`
- `PrismaticWeb.Perimeter.SecurityRatingLive`
- `PrismaticWeb.PerimeterDocsController`
- `PrismaticWeb.Platform.HealthLive`
- `PrismaticWeb.PluginKitLive`
- `PrismaticWeb.Plugs.APIAuth`
- `PrismaticWeb.Plugs.ApiAuthPlug`
- `PrismaticWeb.Plugs.AssetPathResolver`
- `PrismaticWeb.Plugs.Auth`
- `PrismaticWeb.Plugs.AuthRateLimiter`
- `PrismaticWeb.Plugs.CORS`
- `PrismaticWeb.Plugs.CSPNonce`
- `PrismaticWeb.Plugs.CerApiAuth`
- `PrismaticWeb.Plugs.CerRateLimiter`
- `PrismaticWeb.Plugs.CerUploadAuth`
- `PrismaticWeb.Plugs.DemoModeGuard`
- `PrismaticWeb.Plugs.DevReloaders`
- `PrismaticWeb.Plugs.EnterpriseAuth`
- `PrismaticWeb.Plugs.EntitlementCheck`
- `PrismaticWeb.Plugs.EpistemicFilter`
- `PrismaticWeb.Plugs.ExDocStatic`
- `PrismaticWeb.Plugs.HealthCheck`
- `PrismaticWeb.Plugs.InputValidator`
- `PrismaticWeb.Plugs.LLMRateLimit`
- `PrismaticWeb.Plugs.LandingPageGuardian`
- `PrismaticWeb.Plugs.Locale`
- `PrismaticWeb.Plugs.Log406`
- `PrismaticWeb.Plugs.McpAuth`
- `PrismaticWeb.Plugs.OrchestrationAuth`
- `PrismaticWeb.Plugs.PerformanceMonitor`
- `PrismaticWeb.Plugs.PromoSite`
- `PrismaticWeb.Plugs.RBAC`
- `PrismaticWeb.Plugs.RateLimitStore`
- `PrismaticWeb.Plugs.RateLimiter`
- `PrismaticWeb.Plugs.RawBodyParser`
- `PrismaticWeb.Plugs.RequestLogger`
- `PrismaticWeb.Plugs.RequireAuthenticatedUser`
- `PrismaticWeb.Plugs.RequireMfa`
- `PrismaticWeb.Plugs.SecurityHeaders`
- `PrismaticWeb.Plugs.TenantPlug`
- `PrismaticWeb.Plugs.TrackingKeyAuth`
- `PrismaticWeb.Plugs.VisitorIntelligenceRateLimit`
- `PrismaticWeb.PowerGraph.KnowledgeGraphLive`
- `PrismaticWeb.PresalesPresentationLive`
- `PrismaticWeb.PrologLive`
- `PrismaticWeb.PromptAnalytics`
- `PrismaticWeb.PromptApiController`
- `PrismaticWeb.PromptEditorLive`
- `PrismaticWeb.PromptEditorLive.Components.PromptMetadataComponent`
- `PrismaticWeb.PromptEditorLive.Components.PromptPreviewComponent`
- `PrismaticWeb.PromptEditorLive.Components.VariableFormComponent`
- `PrismaticWeb.PromptIde.DiffPanelComponent`
- `PrismaticWeb.PromptIde.EditorComponent`
- `PrismaticWeb.PromptIde.EventsStreamComponent`
- `PrismaticWeb.PromptIde.PlanPanelComponent`
- `PrismaticWeb.PromptIde.ResultPanelComponent`
- `PrismaticWeb.PromptIde.TimelineComponent`
- `PrismaticWeb.PromptIdeLive`
- `PrismaticWeb.PromptIdeLiveSimple`
- `PrismaticWeb.PromptLibrary`
- `PrismaticWeb.PromptLibraryBrowseLive`
- `PrismaticWeb.PromptLibraryLive`
- `PrismaticWeb.PromptLibraryResultLive`
- `PrismaticWeb.PromptLibraryRunLive`
- `PrismaticWeb.PromptManagerLive`
- `PrismaticWeb.PromptQueueDashboardLive`
- `PrismaticWeb.PromptQueueExportController`
- `PrismaticWeb.Prompts.Adapters.AgentAdapter`
- `PrismaticWeb.Prompts.Adapters.ProviderAdapter`
- `PrismaticWeb.Prompts.Adapters.SocietyAdapter`
- `PrismaticWeb.Prompts.EexTransformer`
- `PrismaticWeb.Prompts.ExecutionSupervisor`
- `PrismaticWeb.Prompts.Executor`
- `PrismaticWeb.Prompts.ExecutorRegistry`
- `PrismaticWeb.Prompts.Renderer`
- `PrismaticWeb.Prompts.VariableParser`
- `PrismaticWeb.Prompts.VariableValidator`
- `PrismaticWeb.PublicCasesLive`
- `PrismaticWeb.QdpMonitoring.AlertManager`
- `PrismaticWeb.QdpMonitoring.Calculator`
- `PrismaticWeb.QdpMonitoring.TrendAnalyzer`
- `PrismaticWeb.QdpMonitoringLive`
- `PrismaticWeb.QualityReports.BencheeFormatter`
- `PrismaticWeb.QualityReports.ExUnitFormatter`
- `PrismaticWeb.QualityReports.Store`
- `PrismaticWeb.RateLimiter`
- `PrismaticWeb.Realtime.Supervisor`
- `PrismaticWeb.Redis`
- `PrismaticWeb.Redis.Cache`
- `PrismaticWeb.Redis.LLMCache`
- `PrismaticWeb.Redis.RateLimiter`
- `PrismaticWeb.Redis.SessionStore`
- `PrismaticWeb.Release`
- `PrismaticWeb.ReleasesLive`
- `PrismaticWeb.ReleasesLive.Components`
- `PrismaticWeb.ReplayTimelineLive`
- `PrismaticWeb.Repo`
- `PrismaticWeb.ReportController`
- `PrismaticWeb.ReportExportController`
- `PrismaticWeb.RevenueDashboardLive`
- `PrismaticWeb.RevenueEngine`
- `PrismaticWeb.RevenueEngine.ConversionEvent`
- `PrismaticWeb.RevenueEngine.ConversionOptimizer`
- `PrismaticWeb.RevenueEngine.CustomerLifecycleManager`
- `PrismaticWeb.RevenueEngine.PredictiveAnalytics`
- `PrismaticWeb.RevenueEngine.RevenueIntelligence`
- `PrismaticWeb.RouteStatusLive`
- `PrismaticWeb.Router`
- `PrismaticWeb.RoutesDiagnosticsLive`
- `PrismaticWeb.RoutingContext`
- `PrismaticWeb.RunOrchestratorLive`
- `PrismaticWeb.RunProgressLive`
- `PrismaticWeb.SEO.AnchorHelpers`
- `PrismaticWeb.SEO.ContentCache`
- `PrismaticWeb.SEO.StructuredData`
- `PrismaticWeb.SSEConsumer`
- `PrismaticWeb.Schemas.AgentExecution`
- `PrismaticWeb.Schemas.AgentRegistry`
- `PrismaticWeb.Schemas.AppRegistry`
- `PrismaticWeb.Schemas.AutoevolveSchemas`
- `PrismaticWeb.Schemas.AutohealSchemas`
- `PrismaticWeb.Schemas.CerSchemas`
- `PrismaticWeb.Schemas.ConsusConsensus`
- `PrismaticWeb.Schemas.DecisionCoreSchemas`
- `PrismaticWeb.Schemas.Deployment`
- `PrismaticWeb.Schemas.Disclosure`
- `PrismaticWeb.Schemas.EnterpriseConsolidation`
- `PrismaticWeb.Schemas.EnterpriseDependency`
- `PrismaticWeb.Schemas.EnterpriseEntity`
- `PrismaticWeb.Schemas.EnterpriseFinancial`
- `PrismaticWeb.Schemas.EnterpriseMarket`
- `PrismaticWeb.Schemas.EnterpriseRevenue`
- `PrismaticWeb.Schemas.EnterpriseRisk`
- `PrismaticWeb.Schemas.ErrorTrackerError`
- `PrismaticWeb.Schemas.GlossaryTerm`
- `PrismaticWeb.Schemas.Investigation`
- `PrismaticWeb.Schemas.InvestigationsSchemas`
- `PrismaticWeb.Schemas.Lean4Validation`
- `PrismaticWeb.Schemas.LlmAgents`
- `PrismaticWeb.Schemas.LlmConversations`
- `PrismaticWeb.Schemas.LlmCosts`
- `PrismaticWeb.Schemas.LlmMemories`
- `PrismaticWeb.Schemas.LlmPromptAnalytics`
- `PrismaticWeb.Schemas.LlmPromptTests`
- `PrismaticWeb.Schemas.LlmPromptUsage`
- `PrismaticWeb.Schemas.LlmPromptVersions`
- `PrismaticWeb.Schemas.LlmPrompts`
- `PrismaticWeb.Schemas.LlmRuns`
- `PrismaticWeb.Schemas.LlmSocieties`
- `PrismaticWeb.Schemas.LlmTelemetryEvents`
- `PrismaticWeb.Schemas.LlmThreads`
- `PrismaticWeb.Schemas.LlmTurns`
- `PrismaticWeb.Schemas.MCPSchemas`
- `PrismaticWeb.Schemas.MirrorSchemas`
- `PrismaticWeb.Schemas.NablaConfidenceScore`
- `PrismaticWeb.Schemas.OsintReport`
- `PrismaticWeb.Schemas.PrepaidCreditsSchemas`
- `PrismaticWeb.Schemas.PrologValidation`
- `PrismaticWeb.Schemas.Prompt`
- `PrismaticWeb.Schemas.PromptCollection`
- `PrismaticWeb.Schemas.PromptRun`
- `PrismaticWeb.Schemas.PromptVersion`
- `PrismaticWeb.Schemas.SessionSchemas`
- `PrismaticWeb.Schemas.SocietiesSchemas`
- `PrismaticWeb.Schemas.Society`
- `PrismaticWeb.Schemas.SocietyAgent`
- `PrismaticWeb.Schemas.SocietyCollaboration`
- `PrismaticWeb.Schemas.SocietyExecution`
- `PrismaticWeb.Schemas.SocietyTask`
- `PrismaticWeb.Schemas.SocietyWorkflow`
- `PrismaticWeb.Schemas.SparklineAnalyzeApi`
- `PrismaticWeb.Schemas.User`
- `PrismaticWeb.Schemas.ValidationAuditLog`
- `PrismaticWeb.Schemas.ValidationChain`
- `PrismaticWeb.Schemas.ValidationRequest`
- `PrismaticWeb.Schemas.ValidationResult`
- `PrismaticWeb.Schemas.ValidationSession`
- `PrismaticWeb.Schemas.ValidationSociety`
- `PrismaticWeb.Schemas.VisitorIntelligenceSchemas`
- `PrismaticWeb.SdkLive`
- `PrismaticWeb.SdkPlaygroundLive`
- `PrismaticWeb.SdkPlaygroundLive.ApiClient`
- `PrismaticWeb.SdkPlaygroundLive.AuthManager`
- `PrismaticWeb.SdkPlaygroundLive.CircuitBreakerMonitor`
- `PrismaticWeb.SdkPlaygroundLive.CodeGenerator`
- `PrismaticWeb.SdkPlaygroundLive.ErrorAnalyzer`
- `PrismaticWeb.SdkPlaygroundLive.PerformanceTracker`
- `PrismaticWeb.SdkPlaygroundLive.WebSocketManager`
- `PrismaticWeb.Security.AIProviderValidator`
- `PrismaticWeb.Security.AgentStatusValidator`
- `PrismaticWeb.Security.AnalysisTypeValidator`
- `PrismaticWeb.Security.AuthRateLimiter`
- `PrismaticWeb.Security.Authorization`
- `PrismaticWeb.Security.AuthorizationError`
- `PrismaticWeb.Security.BillingStatusValidator`
- `PrismaticWeb.Security.CategoryValidator`
- `PrismaticWeb.Security.ComplianceAutomation`
- `PrismaticWeb.Security.ContentSecurityPolicy`
- `PrismaticWeb.Security.DisclosureValidator`
- `PrismaticWeb.Security.DomainDetector`
- `PrismaticWeb.Security.EnhancedSecurityDashboardLive`
- `PrismaticWeb.Security.EntityTypeValidator`
- `PrismaticWeb.Security.FormFieldValidator`
- `PrismaticWeb.Security.GraphEntityTypeValidator`
- `PrismaticWeb.Security.HealthStatusValidator`
- `PrismaticWeb.Security.IncidentResponse`
- `PrismaticWeb.Security.InputValidation`
- `PrismaticWeb.Security.InvestigationValidator`
- `PrismaticWeb.Security.KernelLlmValidator`
- `PrismaticWeb.Security.MycelialValidator`
- `PrismaticWeb.Security.NamespaceValidator`
- `PrismaticWeb.Security.OperationsValidator`
- `PrismaticWeb.Security.PsychologicalOpsValidator`
- `PrismaticWeb.Security.SecurityDashboardLive`
- `PrismaticWeb.Security.SecurityMonitoring`
- `PrismaticWeb.Security.SettingValidator`
- `PrismaticWeb.Security.SocietyValidator`
- `PrismaticWeb.Security.TabValidator`
- `PrismaticWeb.Security.UIPanelValidator`
- `PrismaticWeb.SecurityFrameworkLive`
- `PrismaticWeb.SelfDevelopment.Analyzers.ErrorPatternAnalyzer`
- `PrismaticWeb.SelfDevelopment.Analyzers.PerformanceAnalyzer`
- `PrismaticWeb.SelfDevelopment.Engine`
- `PrismaticWeb.SelfDevelopment.Strategies.ADRSImprovement`
- `PrismaticWeb.SelfDevelopment.Strategies.DynamicConfigTuning`
- `PrismaticWeb.SelfDevelopment.Strategies.ModuleReloading`
- `PrismaticWeb.SelfHealing.ADRSEngine`
- `PrismaticWeb.SelfHealing.DiagnosticEngine`
- `PrismaticWeb.Services.EnterpriseDataService`
- `PrismaticWeb.Session.RedisStore`
- `PrismaticWeb.SessionCollaborationChannel`
- `PrismaticWeb.SessionCollaborationLive`
- `PrismaticWeb.SessionCollaborationPresence`
- `PrismaticWeb.SettingsLlmProvidersLive`
- `PrismaticWeb.SettingsSecurityLive`
- `PrismaticWeb.SettingsSystemLive`
- `PrismaticWeb.SettingsUsersLive`
- `PrismaticWeb.SingularityLive`
- `PrismaticWeb.SitemapController`
- `PrismaticWeb.Skills.DashboardLive`
- `PrismaticWeb.Skills.Skill`
- `PrismaticWeb.Skills.SkillParser`
- `PrismaticWeb.Skills.SkillRegistry`
- `PrismaticWeb.SocialIntelligenceLive`
- `PrismaticWeb.SocialMeta`
- `PrismaticWeb.SocialMetaHook`
- `PrismaticWeb.Societies.IndexLive`
- `PrismaticWeb.Societies.InvestigationLive`
- `PrismaticWeb.Societies.ShowLive`
- `PrismaticWeb.Societies.SocietyLive`
- `PrismaticWeb.SocietiesApiController`
- `PrismaticWeb.SocietiesApiJSON`
- `PrismaticWeb.SocietiesDashboardLive`
- `PrismaticWeb.SocietiesLive`
- `PrismaticWeb.SocietyChatLive`
- `PrismaticWeb.SourceTemplateDetailLive`
- `PrismaticWeb.SourceTemplateLibraryLive`
- `PrismaticWeb.SparklineAnalyzeController`
- `PrismaticWeb.StrategicPresentationController`
- `PrismaticWeb.StreamingChannel`
- `PrismaticWeb.StripeWebhookController`
- `PrismaticWeb.SwaggerUIController`
- `PrismaticWeb.SwaggerUIHTML`
- `PrismaticWeb.SyncManager`
- `PrismaticWeb.System.HealthLive`
- `PrismaticWeb.SystemCommandCenterLive`
- `PrismaticWeb.SystemHealthLive`
- `PrismaticWeb.SystemHealthPanelLive`
- `PrismaticWeb.SystemInfoLive`
- `PrismaticWeb.SystemMirrorLive`
- `PrismaticWeb.SystemOperations`
- `PrismaticWeb.Telemetry`
- `PrismaticWeb.Telemetry.AuthMetrics`
- `PrismaticWeb.Telemetry.AuthSecurityPage`
- `PrismaticWeb.Telemetry.CIMetrics`
- `PrismaticWeb.Telemetry.DashboardMetrics`
- `PrismaticWeb.Telemetry.Deployment`
- `PrismaticWeb.Telemetry.DocsHealth`
- `PrismaticWeb.Telemetry.ErrorMetrics`
- `PrismaticWeb.Telemetry.Observability`
- `PrismaticWeb.Telemetry.PrometheusExporter`
- `PrismaticWeb.Telemetry.SystemHealth`
- `PrismaticWeb.TelemetryDashboardLive`
- `PrismaticWeb.TelemetryMetricsLive`
- `PrismaticWeb.Tenants`
- `PrismaticWeb.Tenants.Tenant`
- `PrismaticWeb.TraitModalityBrowserController`
- `PrismaticWeb.TranscendenceLive`
- `PrismaticWeb.Types.ApiResponseTypes`
- `PrismaticWeb.Types.GlossaryTypes`
- `PrismaticWeb.Types.Validators.QueryParameterValidator`
- `PrismaticWeb.UiComponentsLive`
- `PrismaticWeb.UnauthorizedError`
- `PrismaticWeb.UserNotifier`
- `PrismaticWeb.UserSocket`
- `PrismaticWeb.ValidationOrchestratorLive`
- `PrismaticWeb.ValidationSessionLive`
- `PrismaticWeb.ValidationSessionsLive`
- `PrismaticWeb.VisitorChannel`
- `PrismaticWeb.VisitorIntelligenceApiController`
- `PrismaticWeb.VisitorIntelligenceController`
- `PrismaticWeb.VisitorIntelligenceLive`
- `PrismaticWeb.VisitorPresence`
- `PrismaticWeb.VisitorSocket`
- `PrismaticWeb.VisitorsDashboardLive`
- `PrismaticWeb.VoiceTestLive`
- `PrismaticWeb.Webhooks.DodoController`
- `PrismaticWeb.Webhooks.StripeController`
- `PrismaticWeb.Whisper.OpenAIAdapter`
- `PrismaticWeb.WorkflowMonitorLive`
- `PurchaseRequest`
- `PurchaseResponse`
- `RateLimitError`
- `RateLimitInfo`
- `RatingBreakdown`
- `RatingResponse`
- `RemediationItem`
- `RemediationResponse`
- `ReplayResponse`
- `ReportListResponse`
- `ReportRequest`
- `ReportResponse`
- `ReportStatusResponse`
- `RiskAssessmentRequest`
- `RiskAssessmentResponse`
- `RiskFactor`
- `RoleInference`
- `RouteInfo`
- `RouteTestingSupreme.TestNaming`
- `RuntimeResponse`
- `SafeCandidate`
- `ScanRequest`
- `ScanResponse`
- `ScreeningRequest`
- `ScreeningResponse`
- `SeadfResponse`
- `SearchQuery`
- `SearchState`
- `SessionDestroyedResponse`
- `SessionListResponse`
- `SessionResponse`
- `SnapshotResponse`
- `SocietiesResponse`
- `Society`
- `SocietyMember`
- `SocietyResponse`
- `SocietyTask`
- `SortQuery`
- `StandardError`
- `StartInvestigationRequest`
- `StatusResponse`
- `Stripe.Session`
- `TableConfig`
- `TasksResponse`
- `TermContent`
- `TermMetadata`
- `TermRelationships`
- `TermSlug`
- `TextQuery`
- `TransactionHistoryResponse`
- `TrinityResponse`
- `UpdateSocietyRequest`
- `UsageSummary`
- `UserSchema`
- `VettingRequest`
- `VettingResponse`
- `ViewState`
- `VisitorDetailResponse`
- `VisitorError`
- `VisitorSummary`
- `VisitorsListResponse`
- `WalletBalance`
- `WebSocketConnection`
- `WebhookAckResponse`
<!-- /RDME:MODULE-INDEX -->
