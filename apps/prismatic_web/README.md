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

