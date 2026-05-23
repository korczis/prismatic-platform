# CLAUDE.md - Prismatic Web Interface

---

## Navigation

### Platform

| Link | Description |
|------|-------------|
| [Main CLAUDE.md](../../CLAUDE.md) | Platform overview, doctrine, quality gates |
| [AGENTS.md](../../AGENTS.md) | Full agent registry (1,091 agents) |
| [Agent Registry](../../.claude/AGENT_REGISTRY.md) | Searchable agent index |
| [Command Registry](../../.claude/COMMAND_REGISTRY.md) | All 228 commands |
| [Knowledge Index](../../.claude/KNOWLEDGE_INDEX.md) | Platform knowledge base |
| [AIAD Standard](../../.aiad/README.md) | AI-Augmented Development standard |

### Backend Dependencies

| App | Link | Relationship |
|-----|------|-------------|
| **prismatic** | [CLAUDE.md](../prismatic/CLAUDE.md) | Core business logic, storage API |
| **prismatic_api** | [CLAUDE.md](../prismatic_api/CLAUDE.md) | REST API gateway (port 4004) |
| **prismatic_storage_core** | [CLAUDE.md](../prismatic_storage_core/CLAUDE.md) | Storage trait system |
| **prismatic_storage_ecto** | [CLAUDE.md](../prismatic_storage_ecto/CLAUDE.md) | PostgreSQL persistence |
| **prismatic_storage_ets** | [CLAUDE.md](../prismatic_storage_ets/CLAUDE.md) | In-memory cache |
| **prismatic_storage_meilisearch** | [CLAUDE.md](../prismatic_storage_meilisearch/CLAUDE.md) | Full-text search |
| **prismatic_storage_kuzudb** | [CLAUDE.md](../prismatic_storage_kuzudb/CLAUDE.md) | Graph database |
| **prismatic_auth** | [CLAUDE.md](../prismatic_auth/CLAUDE.md) | Authentication/authorization |
| **prismatic_telemetry** | [CLAUDE.md](../prismatic_telemetry/CLAUDE.md) | Metrics, telemetry events |
| **prismatic_agents** | [CLAUDE.md](../prismatic_agents/CLAUDE.md) | Agent runtime (1,091 agents) |
| **prismatic_claude** | [CLAUDE.md](../prismatic_claude/CLAUDE.md) | Claude integration |
| **prismatic_mcp** | [CLAUDE.md](../prismatic_mcp/CLAUDE.md) | Model Context Protocol |
| **prismatic_ollama** | [CLAUDE.md](../prismatic_ollama/CLAUDE.md) | Local AI integration |

### LiveView Feature Apps

| App | Link | Route | Feature |
|-----|------|-------|---------|
| **prismatic_perimeter_web** | [CLAUDE.md](../prismatic_perimeter_web/CLAUDE.md) | `/perimeter` | EASM dashboard |
| **prismatic_perimeter** | [CLAUDE.md](../prismatic_perimeter/CLAUDE.md) | - | EASM backend |
| **prismatic_hawkeye_web** | [CLAUDE.md](../prismatic_hawkeye_web/CLAUDE.md) | `/hawkeye` | Visitor intelligence |
| **prismatic_hawkeye** | [CLAUDE.md](../prismatic_hawkeye/CLAUDE.md) | - | Hawkeye backend |
| **prismatic_ir_pvm_web** | [CLAUDE.md](../prismatic_ir_pvm_web/CLAUDE.md) | `/investigations` | Investigation reports |
| **prismatic_ir_pvm** | [CLAUDE.md](../prismatic_ir_pvm/CLAUDE.md) | - | IR/PVM backend |
| **prismatic_tidewave** | [CLAUDE.md](../prismatic_tidewave/CLAUDE.md) | - | Tidewave integration |
| **sparkline** | [CLAUDE.md](../sparkline/CLAUDE.md) | port 4002 | Content analysis SaaS |

### Intelligence & OSINT

| App | Link | Domain |
|-----|------|--------|
| **prismatic_osint_core** | [CLAUDE.md](../prismatic_osint_core/CLAUDE.md) | OSINT framework |
| **prismatic_osint_sources** | [CLAUDE.md](../prismatic_osint_sources/CLAUDE.md) | 157 OSINT adapters (Self-Registering) |
| **prismatic_osint_monitoring** | [CLAUDE.md](../prismatic_osint_monitoring/CLAUDE.md) | Continuous monitoring |
| **prismatic_compliance** | [CLAUDE.md](../prismatic_compliance/CLAUDE.md) | NIS2/ZKB compliance |
| **prismatic_nabla** | [CLAUDE.md](../prismatic_nabla/CLAUDE.md) | Epistemic framework |
| **prismatic_safety** | [CLAUDE.md](../prismatic_safety/CLAUDE.md) | Quality floor guardian |
| **prismatic_quality_intelligence** | [CLAUDE.md](../prismatic_quality_intelligence/CLAUDE.md) | Quality analysis |

### AIAD Resources

| Resource | Link | Purpose |
|----------|------|---------|
| Archer Supreme | [Agent](../../.aiad/agents/archer-supreme.agent.md) | Supreme orchestrator |
| AIAD Dashboard | [Agent](../../.aiad/agents/aiad-dashboard-commander.agent.md) | Dashboard management |
| Health Monitor | [Agent](../../.aiad/agents/health-monitoring-specialist.agent.md) | Health checks |
| Deployment Monitor | [Agent](../../.aiad/agents/deployment-health-monitor.agent.md) | Deploy monitoring |
| Web App Security | [Agent](../../.aiad/agents/web-application-security-specialist.agent.md) | Web security |
| NM/ND Doctrine | [Doctrine](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md) | Core doctrine |
| Elixir Best Practices | [Policy](../../.aiad/policies/elixir-best-practices.policy.md) | Code standards |
| Quality Standard | [Policy](../../.aiad/policies/universal-app-quality-standard.policy.md) | App quality |
| `/deploy` | [Command](../../.aiad/commands/deploy.md) | Deployment |
| `/fix` | [Command](../../.aiad/commands/fix.md) | Bug fixing |
| `/test` | [Command](../../.aiad/commands/test.md) | Testing |
| `/quality-gates` | [Command](../../.aiad/commands/quality-gates.md) | Quality gates |

### Promo & Frontend

| Resource | Link |
|----------|------|
| Promo Site Source | [sites/promo/](../../sites/promo/) |
| Promo Templates | [sites/promo/templates/](../../sites/promo/templates/) |
| TailwindCSS Config | [sites/promo/tailwind.config.js](../../sites/promo/tailwind.config.js) |
| Capabilities | [sites/promo/content/capabilities/](../../sites/promo/content/capabilities/) |
| Content Enhancer | [Agent](../../.aiad/agents/promo-content-enhancer.agent.md) |

---

## Overview

`prismatic_web` provides a Phoenix LiveView-based web interface for monitoring, managing, and interacting with the Prismatic Storage system. It features modern real-time dashboards with Flowbite UI integration, Chart.js visualizations, comprehensive business intelligence analytics, and high-performance shared utilities extracted from the glossary system.

### Shared Utilities

Three reusable utility patterns provide the performance foundation for all domains:

- **[HierarchicalCache](SHARED_UTILITIES.md#1-hierarchicalcache)** - 3-level caching (ETS→Cachex→external) with sub-50ms response times
- **[BulkOperations](SHARED_UTILITIES.md#2-bulkoperations)** - Concurrent async operations with 10-50x performance improvements
- **[MarkdownRenderer](SHARED_UTILITIES.md#3-markdownrenderer)** - Cached markdown rendering with 2000%+ performance gains

**See [SHARED_UTILITIES.md](SHARED_UTILITIES.md) for complete usage guide and migration instructions.**

### Current Implementation Status

**✅ Completed Features:**
- **Real-time Dashboard** (`/dashboard`) with BI metrics and live charts
- **System Health Dashboards** - CPU (`/system/cpu`), Memory (`/system/memory`), Storage (`/system/storage`)
- **Performance Analytics** - Operations (`/analytics/operations`), Latency (`/analytics/latency`)
- **Flowbite UI Integration** - Consistent design system with best practices
- **Chart.js Integration** - Real-time data visualization with JavaScript hooks
- **Responsive Navigation** - Mobile-friendly design with proper breadcrumbs
- **Landing Page** - Modern feature overview with integrated links
- **Living Intelligence Dashboard** (`/mycelial/living`) with consciousness monitoring, subsystem control, and execution management
- **Living Intelligence REST API** (`/api/mycelial/living/*`) - 6 endpoints for status, consciousness, subsystems, execute, cycle, continuous

**🚧 In Development:**
- Adapter detail pages with consistent BI patterns
- Migration management console
- Flowbite AI assistant integration

## Purpose

This application provides:

- **Real-time monitoring** - Live dashboards with Chart.js integration for system health and performance
- **Business Intelligence Analytics** - Operations per second, latency distribution, system health metrics
- **Administrative interface** - Manage adapters, configurations, and migrations with Flowbite UI
- **Data exploration** - Interactive tools for querying and visualizing stored data
- **Migration management** - Web-based migration planning and execution
- **Performance analytics** - Detailed BI-pattern dashboards with historical trends
- **Modern UI/UX** - Flowbite design system with responsive mobile-first approach

## Architecture

### Key Components

#### 1. LiveView Dashboards

Real-time monitoring and management interfaces:

- **System Overview** - High-level health and performance metrics
- **Adapter Management** - Configure and monitor individual adapters
- **Migration Console** - Plan, execute, and monitor data migrations
- **Performance Analytics** - Detailed performance trends and analysis

#### 2. REST API

HTTP API for programmatic access:

- **Adapter endpoints** - CRUD operations for adapter configuration
- **Health endpoints** - System and adapter health checks
- **Metrics endpoints** - Performance and usage metrics
- **Migration endpoints** - Migration management and monitoring

#### 3. WebSocket Integration

Real-time data streaming:

- **Live metrics** - Real-time performance data
- **Event streams** - Live storage operation events
- **Migration progress** - Real-time migration status updates
- **Alert system** - Instant notifications for system issues

#### 4. Authentication & Authorization

Secure access control:

- **User management** - Admin user accounts and roles
- **Permission system** - Granular access control
- **API authentication** - Token-based API access
- **Audit logging** - Track all administrative actions

#### 5. OSINT LiveView Components

Self-Registering Intelligence Tool System with dynamic UI generation:

- **ToolboxLive** (`/osint/toolbox`) - Interactive tool catalog with 157 self-registering OSINT adapters
  - Real-time search across tool names and descriptions
  - Category-based filtering (Czech, Global, Sanctions, EU, UK, US, Universal)
  - Authentication status indicators and tool statistics
  - Grid/list/table view modes with responsive design

- **ToolDetailLive** (`/osint/tools/:slug`) - Individual tool execution interface
  - **Dynamic Form Generation**: Forms automatically generated from `input_fields` configuration
  - **Real-time Execution**: PubSub streaming with live progress updates
  - **Run History**: Complete audit trail of tool executions with results browser
  - **JSON Result Viewer**: Syntax-highlighted, formatted intelligence findings
  - **Input Validation**: Client-side and server-side validation based on field types

**Technical Architecture**:
```elixir
# Dynamic form rendering based on tool configuration
for field <- @tool.input_fields do
  case field.type do
    :text -> render_text_input(field)
    :email -> render_email_input(field)
    :ip -> render_ip_input(field)
    :domain -> render_domain_input(field)
    :url -> render_url_input(field)
    :hash -> render_hash_input(field)
  end
end

# Real-time execution with PubSub streaming
Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "osint:run:#{run_id}")
```

**Self-Registration Integration**:
- Tools automatically appear in UI upon compilation (metaprogramming via `@after_compile` hooks)
- No manual registration or hardcoded tool lists required
- Dynamic routing and component rendering based on ETS registry data

## Features

### Dashboard Views

#### System Overview

- **Health status** - Overall system health indicators
- **Adapter status** - Individual adapter health and availability
- **Performance metrics** - Real-time throughput and latency
- **Error rates** - System and adapter error statistics
- **Capacity utilization** - Storage usage across adapters

#### Adapter Management

- **Configuration editor** - Modify adapter settings
- **Health monitoring** - Real-time adapter health checks
- **Performance tuning** - Optimize adapter-specific settings
- **Connection testing** - Validate adapter connectivity
- **Log viewing** - Adapter-specific logs and events

#### Migration Console

- **Migration planner** - Visual migration planning interface
- **Progress monitoring** - Real-time migration progress
- **Data verification** - Compare data integrity across adapters
- **Rollback management** - Safe migration rollback procedures
- **History tracking** - Complete migration audit trail

### Advanced Alpine.js Components

**Interactive Components Library** - Comprehensive collection of sophisticated Alpine.js components for enhanced user experience:

#### Core Components

- **Interactive Dashboard** (`x-data="interactiveDashboard"`) - Real-time metrics with Chart.js integration, auto-refresh, and data visualization
- **Advanced Search** (`x-data="advancedSearch"`) - Comprehensive search with filtering, suggestions, keyboard navigation, and saved searches
- **Data Table** (`x-data="dataTable"`) - Sortable, filterable tables with pagination, bulk actions, and export functionality
- **Advanced Form** (`x-data="advancedForm"`) - Multi-step forms with validation, conditional fields, and real-time feedback

#### UI Interaction Components

- **Notification System** (`x-data="notificationSystem"`) - Toast notifications with animations, types (success/error/warning/info), and action buttons
- **Command Palette** (`x-data="commandPalette"`) - VS Code-style command interface with keyboard shortcuts (⌘K/Ctrl+K)
- **Context Menu** (`x-data="contextMenu"`) - Right-click context menus with dynamic items and permissions
- **Advanced Modal** (`x-data="advancedModal"`) - Feature-rich modals with animations, sizes, and lifecycle hooks
- **Drag & Drop** (`x-data="dragAndDrop"`) - Touch-friendly drag and drop with validation and visual feedback

#### Visualization Components

- **Real-time Chart** (`x-data="realTimeChart"`) - Chart.js integration with live data streams, multiple datasets, and export
- **Network Graph** (`x-data="networkGraph"`) - D3.js-powered interactive network visualization with force simulation
- **Heatmap** (`x-data="heatmapChart"`) - Data heatmaps with interactive tooltips and color schemes
- **Animation Manager** (`x-data="animationManager"`) - Performance-aware animation system with reduced motion support

#### Progressive Enhancement

- **Feature Detection** - Automatic capability detection (localStorage, WebSockets, touch support, etc.)
- **Device Adaptation** - Mobile/tablet/desktop optimization with touch-friendly interfaces
- **Accessibility Support** - Reduced motion, high contrast, and keyboard navigation
- **Performance Monitoring** - Memory usage tracking and performance-based feature reduction

#### Integration Examples

```html
<!-- Interactive Dashboard -->
<div x-data="interactiveDashboard({
  datasets: [{ label: 'Operations', borderColor: 'rgb(59, 130, 246)' }]
})">
  <canvas id="operations-chart"></canvas>
  <button @click="toggle()">Start/Pause</button>
</div>

<!-- Advanced Search -->
<div x-data="advancedSearch()">
  <input x-model="query" @input="search()" placeholder="Search everything...">
  <div x-show="showSuggestions" class="search-suggestions">
    <template x-for="suggestion in suggestions">
      <div @click="selectSuggestion(suggestion)" x-text="suggestion.text"></div>
    </template>
  </div>
</div>

<!-- Data Table -->
<div x-data="dataTable({ data: tableData, columns: columns })">
  <table class="data-table">
    <template x-for="row in paginatedData">
      <tr>
        <template x-for="column in columns">
          <td x-html="formatCellValue(row[column.key], column)"></td>
        </template>
      </tr>
    </template>
  </table>
</div>
```

#### Demo Routes

- **`/interactive-dashboard`** - Complete dashboard with real-time metrics, charts, search, notifications, and command palette
- **`/data-table-demo`** - Advanced data table with 100 sample records, sorting, filtering, pagination, and bulk actions

#### Documentation

- **[Alpine Components Guide](ALPINE_COMPONENTS.md)** - Comprehensive documentation with usage examples and API reference
- **Component Files**:
  - `assets/js/advanced_alpine_components.js` - Core interactive components
  - `assets/js/visualization_components.js` - Chart and graph components
  - `assets/js/ui_interaction_components.js` - UI interaction components
  - `assets/css/alpine_components.css` - Component-specific styles

#### LiveView Integration

```elixir
# Send data from LiveView to Alpine.js
socket = push_event(socket, "metrics-update", %{metrics: metrics})

# Listen for Alpine.js events in LiveView
def handle_event("chart-data-selected", %{"dataPoint" => data}, socket)
```

```javascript
// Listen for LiveView events in Alpine.js
document.addEventListener('phx:metrics-update', (event) => {
  dashboard.updateMetrics(event.detail.metrics);
});

// Send events to LiveView from Alpine.js
this.$dispatch('chart-data-selected', { dataPoint: data });
```

### Data Explorer (Legacy)

```elixir
# Interactive query builder with live results
query = Query.new()
|> Query.where(status: "active")
|> Query.limit(100)

# Results displayed with pagination and filtering
```

#### Real-time Metrics

- **Live charts** - Dynamic performance visualizations
- **Custom dashboards** - Configurable metric displays
- **Alert thresholds** - Configurable performance alerts
- **Historical trends** - Long-term performance analysis

#### Administrative Tools

- **Configuration management** - Visual configuration editor
- **User management** - Admin user and role management
- **System maintenance** - Scheduled maintenance tools
- **Backup management** - Automated backup configuration

## Technology Stack

### Frontend

- **Phoenix LiveView** - Real-time interactive UI with live chart updates
- **TailwindCSS** - Utility-first CSS framework
- **Flowbite** - Modern design system with pre-built components
- **Chart.js** - Interactive data visualizations with real-time streaming
- **JavaScript Hooks** - Custom hooks for chart management and updates
- **Heroicons** - Consistent icon library
- **Responsive Design** - Mobile-first approach with Flowbite best practices

### Backend

- **Phoenix Framework** - Web application framework
- **Ecto** - Database interaction and migrations
- **Phoenix PubSub** - Real-time event broadcasting
- **Telemetry** - Metrics collection and monitoring
- **Jason** - JSON encoding/decoding

### Integration

- **Prismatic** - Main storage API (in umbrella)
- **PrismaticStorageCore** - Core trait system (in umbrella)
- **Phoenix LiveDashboard** - System monitoring integration

## API Endpoints

### Health & Status

```http
GET /api/health                    # Overall system health
GET /api/adapters                  # List all adapters
GET /api/adapters/:id/health       # Specific adapter health
GET /api/metrics                   # Performance metrics
```

### Adapter Management

```http
GET /api/adapters/:id              # Get adapter configuration
PUT /api/adapters/:id              # Update adapter configuration
POST /api/adapters/:id/test        # Test adapter connectivity
GET /api/adapters/:id/logs         # Get adapter logs
```

### Migration Management

```http
POST /api/migrations               # Start new migration
GET /api/migrations/:id            # Get migration status
DELETE /api/migrations/:id         # Cancel migration
POST /api/migrations/:id/rollback  # Rollback migration
```

### Living Intelligence API

```http
GET /api/mycelial/living/status          # System status and health
GET /api/mycelial/living/consciousness   # Consciousness state and metrics
GET /api/mycelial/living/subsystems      # List all subsystem statuses
POST /api/mycelial/living/execute        # Execute a single intelligence cycle
POST /api/mycelial/living/cycle          # Trigger evolution cycle
POST /api/mycelial/living/continuous     # Start/stop continuous operation mode
```

### OSINT Tool API (PrismaticAPI Auto-Exposure)

All 157 self-registering OSINT tools are automatically exposed via PrismaticAPI at port 4004:

```http
GET /api/v1/osint/list_tools             # List all registered OSINT tools with metadata
POST /api/v1/osint/execute_tool          # Execute any OSINT tool by slug
GET /api/v1/osint/get_run                # Retrieve tool execution results by run ID
GET /api/v1/osint/search_tools           # Search tools by name, description, or tags
POST /api/v1/osint/filter_tools          # Filter tools by category, auth requirements, etc.
GET /api/v1/osint/get_statistics         # Registry statistics and tool counts
```

**Interactive Documentation**: Available at `/api/swaggerui` (OpenAPI 3.0 with full schemas)

**Example Usage**:
```bash
# List all Czech OSINT tools
curl -X POST http://localhost:4004/api/v1/osint/filter_tools \
  -H "Content-Type: application/json" \
  -d '{"category": "czech"}'

# Execute ARES business registry lookup
curl -X POST http://localhost:4004/api/v1/osint/execute_tool \
  -H "Content-Type: application/json" \
  -d '{"slug": "czech-ares", "input": {"query": "Navigara"}, "params": {}}'

# Get execution results
curl http://localhost:4004/api/v1/osint/get_run?run_id=550e8400-e29b-41d4-a716-446655440000
```

### Data Operations

```http
GET /api/data/:adapter/:key        # Get data by key
PUT /api/data/:adapter/:key        # Store data
DELETE /api/data/:adapter/:key     # Delete data
POST /api/query/:adapter           # Execute query
```

## Configuration

### Web Application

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
  live_view: [signing_salt: "secret"]

# Authentication
config :prismatic_web, :authentication,
  admin_users: [
    {"admin", "password_hash"}
  ]
```

### Live Dashboard Integration

```elixir
config :prismatic_web, :live_dashboard,
  metrics: PrismaticWebWeb.Telemetry,
  additional_pages: [
    storage_overview: PrismaticWebWeb.StorageDashboard,
    adapter_details: PrismaticWebWeb.AdapterDashboard
  ]
```

## User Interface

### Navigation Structure

```
Prismatic Web Interface
├── Landing Page (/) - Feature overview and navigation
├── Dashboard (/dashboard) - Real-time BI analytics with Chart.js
│   ├── Operations per Second - Live throughput monitoring
│   ├── System Health Overview - CPU, Memory, Storage summary
│   ├── Top Performers - Adapter performance rankings
│   └── Active Adapters - Real-time adapter status
├── System Health - Detailed monitoring dashboards
│   ├── CPU (/system/cpu) - Processor usage, load average, temperature
│   ├── Memory (/system/memory) - Usage, allocation, garbage collection
│   └── Storage (/system/storage) - Disk usage, I/O, capacity planning
├── Analytics - Performance analytics with BI patterns
│   ├── Operations (/analytics/operations) - Throughput analysis
│   └── Latency (/analytics/latency) - Response time distribution
├── Adapters (/adapters) - Adapter management and monitoring
│   ├── ETS Cache - In-memory cache status
│   ├── Database - PostgreSQL health and performance
│   ├── Search - Meilisearch indexing status
│   └── Graph - KuzuDB relationship data
├── Migrations (/migrations) - Data migration management
│   ├── Active - Currently running migrations
│   ├── History - Past migration records
│   └── Planner - Create new migrations
├── Investigations (/investigations) - Triple-verified investigation reports
│   ├── Dashboard - List view with statistics, filtering, sorting
│   ├── Detail View - Full investigation report with sources
│   ├── Filters - By type (legal/comprehensive/profile/email) and status
│   └── Triple-Verification Status - Visual indicators (✅/⚠️)
├── Living Intelligence (/mycelial/living) - Mycelial living intelligence system
│   ├── Status Overview - System health, consciousness level, uptime
│   ├── Consciousness Monitor - Real-time consciousness state and metrics
│   ├── Subsystems Panel - Individual subsystem status and control
│   └── Execution Controls - Execute cycles, continuous mode toggle
├── Due Diligence (/hub/dd) - Investigation case management
│   ├── Cases (/hub/dd/cases) - Case list with filtering, sorting
│   ├── Case Detail (/hub/dd/cases/:id) - Tabs: overview, entities, graph, timeline
│   ├── Investigate (/hub/dd/cases/:id/investigate) - Iterative investigation workflow
│   ├── Quick Investigate (/hub/dd/investigate) - Generic investigation entry
│   ├── Entities (/hub/dd/entities) - Entity management (person, company, domain)
│   ├── Graph (/hub/dd/graph) - Interactive relationship explorer
│   ├── Pipeline (/hub/dd/pipeline) - Client/Loader pipeline dashboard
│   │   ├── Source Group Grid - 10 groups with entity counts, color-coded
│   │   ├── Pipeline Controls - Fetch/Load/Full pipeline per group or all
│   │   ├── Scheduler Status - Pause/resume, next run times, active runs
│   │   └── Real-time Updates - PubSub "dd:pipeline" live event streaming
│   └── Bulk (/hub/dd/bulk) - Legacy bulk entity processing
└── Flowbite AI (/flowbite-ai) - AI assistant integration
```

### Key LiveView Components

#### Real-time Metrics Component

```elixir
defmodule PrismaticWebWeb.MetricsLive do
  use PrismaticWebWeb, :live_view

  def mount(_params, _session, socket) do
    # Subscribe to telemetry events
    Prismatic.PubSub.subscribe("metrics")

    {:ok, assign(socket, :metrics, get_current_metrics())}
  end

  def handle_info({:metrics_update, metrics}, socket) do
    {:noreply, assign(socket, :metrics, metrics)}
  end
end
```

#### Migration Progress Component

```elixir
defmodule PrismaticWebWeb.MigrationProgressLive do
  use PrismaticWebWeb, :live_view

  def mount(%{"id" => migration_id}, _session, socket) do
    # Subscribe to migration progress
    PrismaticStorage.Migration.subscribe(migration_id)

    {:ok, assign(socket, :migration, get_migration_status(migration_id))}
  end

  def handle_info({:migration_progress, progress}, socket) do
    {:noreply, update(socket, :migration, &Map.put(&1, :progress, progress))}
  end
end
```

## Security

### Authentication

- **Session-based auth** - Secure session management
- **CSRF protection** - Cross-site request forgery protection
- **Rate limiting** - API rate limiting and throttling
- **Input validation** - Comprehensive input sanitization

### Authorization

- **Role-based access** - Admin, operator, and viewer roles
- **Resource permissions** - Granular access to adapters and operations
- **API key management** - Secure API access tokens
- **Audit logging** - Complete action audit trail

### Data Protection

- **Encrypted sessions** - Session data encryption
- **Secure headers** - Security-focused HTTP headers
- **Content security policy** - XSS protection
- **Secure cookies** - HttpOnly and Secure cookie flags

## Performance Optimization

### Frontend Optimization

- **Lazy loading** - Progressive component loading
- **Code splitting** - Optimized JavaScript bundles
- **Asset compression** - Gzipped assets
- **CDN integration** - Static asset delivery

### Backend Optimization

- **Connection pooling** - Efficient database connections
- **Caching layers** - Multiple levels of caching
- **Background processing** - Non-blocking operations
- **Stream processing** - Efficient data handling

### Real-time Features

- **WebSocket optimization** - Efficient real-time updates
- **Message batching** - Reduced network overhead
- **Client-side caching** - Reduced server requests
- **Delta updates** - Only send changed data

## Development Setup

### Prerequisites

```bash
# Install Node.js dependencies
cd assets && npm install

# Install Elixir dependencies
mix deps.get

# Set up database
mix ecto.setup

# Install and build assets
mix assets.setup
mix assets.build
```

### Development Server

```bash
# Start Phoenix server with live reload
mix phx.server

# Or start with IEx for debugging
iex -S mix phx.server
```

### Asset Development

```bash
# Watch for asset changes
mix assets.watch

# Build production assets
mix assets.deploy
```

## Testing

### Unit Tests

```elixir
defmodule PrismaticWebWeb.AdapterControllerTest do
  use PrismaticWebWeb.ConnCase

  test "GET /api/adapters returns adapter list", %{conn: conn} do
    conn = get(conn, ~p"/api/adapters")
    assert json_response(conn, 200)
  end
end
```

### Integration Tests

```elixir
defmodule PrismaticWebWeb.MigrationLiveTest do
  use PrismaticWebWeb.ConnCase
  import Phoenix.LiveViewTest

  test "displays migration progress", %{conn: conn} do
    {:ok, view, html} = live(conn, ~p"/migrations/123")
    assert html =~ "Migration Progress"
  end
end
```

### End-to-End Tests

```elixir
# Using Wallaby for browser testing
defmodule PrismaticWebWeb.DashboardE2ETest do
  use PrismaticWebWeb.FeatureCase

  feature "dashboard displays system metrics", %{session: session} do
    session
    |> visit("/dashboard")
    |> assert_has(css("[data-test='health-status']"))
  end
end
```

## Deployment

### Production Build

```bash
# Build production assets
mix assets.deploy

# Create production release
mix release
```

### Environment Configuration

```elixir
# Production configuration
config :prismatic_web, PrismaticWebWeb.Endpoint,
  url: [host: System.get_env("HOST"), port: 80],
  check_origin: ["https://my-prismatic-app.com"],
  cache_static_manifest: "priv/static/cache_manifest.json"
```

### Monitoring Setup

```elixir
# Telemetry configuration
config :prismatic_web, :telemetry,
  reporters: [
    {PrismaticWebWeb.Telemetry.PrometheusReporter, []},
    {PrismaticWebWeb.Telemetry.StatsD, []}
  ]
```

## Links

| Category | Link | Description |
|----------|------|-------------|
| **Platform** | [Main CLAUDE.md](../../CLAUDE.md) | Overall platform architecture |
| **Platform** | [AGENTS.md](../../AGENTS.md) | Agent registry (1,091 agents) |
| **Platform** | [Command Registry](../../.claude/COMMAND_REGISTRY.md) | 228 commands |
| **Backend** | [Core](../prismatic/CLAUDE.md) | Core business logic, storage API |
| **Backend** | [REST API](../prismatic_api/CLAUDE.md) | Auto-introspecting API (port 4004) |
| **Backend** | [Auth](../prismatic_auth/CLAUDE.md) | Authentication/authorization |
| **Backend** | [Agents](../prismatic_agents/CLAUDE.md) | Agent runtime (1,091 agents) |
| **Storage** | [Storage Core](../prismatic_storage_core/CLAUDE.md) | Trait system foundation |
| **Storage** | [Storage ETS](../prismatic_storage_ets/CLAUDE.md) | In-memory adapter |
| **Storage** | [Storage Ecto](../prismatic_storage_ecto/CLAUDE.md) | PostgreSQL adapter |
| **Storage** | [Storage Meilisearch](../prismatic_storage_meilisearch/CLAUDE.md) | Full-text search |
| **Storage** | [Storage KuzuDB](../prismatic_storage_kuzudb/CLAUDE.md) | Graph database |
| **Features** | [Perimeter](../prismatic_perimeter/CLAUDE.md) | EASM dashboard at `/perimeter` |
| **Features** | [Hawkeye](../prismatic_hawkeye/CLAUDE.md) | Visitor intelligence at `/hawkeye` |
| **Features** | [IR/PVM](../prismatic_ir_pvm/CLAUDE.md) | Investigation reports |
| **Features** | [Sparkline](../sparkline/CLAUDE.md) | Content analysis SaaS (port 4002) |
| **OSINT** | [OSINT Sources](../prismatic_osint_sources/CLAUDE.md) | 157 OSINT adapters |
| **OSINT** | [Compliance](../prismatic_compliance/CLAUDE.md) | NIS2/ZKB frameworks |
| **AIAD** | [Archer Supreme](../../.aiad/agents/archer-supreme.agent.md) | Supreme orchestrator |
| **AIAD** | [NM/ND Doctrine](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md) | Core doctrine |
| **AIAD** | [Quality Standard](../../.aiad/policies/universal-app-quality-standard.policy.md) | Universal quality |

## Troubleshooting

### Common Issues

#### Multi-Address WebSocket Support

**Status**: Dev binds IPv6 wildcard (`::`) so both `localhost` and `127.0.0.1` reach the listener via dual-stack (2026-05-23).

- **Primary binding**: IPv6 wildcard `::` on port 4000 — reached by both `localhost:4000` (resolves to `::1` on modern macOS) and `127.0.0.1:4000` via the dual-stack socket.
- **Linux & macOS**: Native dual-stack — no auxiliary listener needed.
- **Per-env contract helper**: `PrismaticWeb.Endpoint.primary_bind_ip/1` documents the intended IP tuple per env (`:dev` → `::`, `:test` → `127.0.0.1`, `:prod` → `0.0.0.0`). The per-env config files (`config/dev.exs`, `config/prod.exs`) currently inline their tuples with rationale comments; migrating those to read from `primary_bind_ip/1` is a follow-up.

**Verification Commands**:
```bash
# Check IPv6 binding (both addresses route here)
lsof -nP -iTCP:4000 -sTCP:LISTEN
# Expected: beam.smp on [::]:4000

# Test WebSocket connectivity (both should work)
curl -i -H 'Connection: Upgrade' -H 'Upgrade: websocket' \
  -H 'Sec-WebSocket-Version: 13' -H 'Sec-WebSocket-Key: ***REMOVED***' \
  'http://127.0.0.1:4000/live/websocket?vsn=2.0.0'

curl -i -H 'Connection: Upgrade' -H 'Upgrade: websocket' \
  -H 'Sec-WebSocket-Version: 13' -H 'Sec-WebSocket-Key: ***REMOVED***' \
  'http://localhost:4000/live/websocket?vsn=2.0.0'
```

**Related Files**:
- `lib/prismatic_web/endpoint.ex` — `primary_bind_ip/1` helper + dual-stack rationale in `@moduledoc`
- `config/dev.exs` — dev binding config (currently `127.0.0.1` per inline historical rationale; intended end-state is `primary_bind_ip(:dev)` = `::`)
- `test/prismatic_web/endpoint_binding_test.exs` — unit pin for the `primary_bind_ip/1` contract

#### LiveView Connection Issues

```elixir
# Check WebSocket configuration
config :prismatic_web, PrismaticWebWeb.Endpoint,
  live_view: [signing_salt: "your-signing-salt"]
```

#### Asset Build Failures

```bash
# Reinstall Node.js dependencies
cd assets && rm -rf node_modules && npm install

# Clear asset cache
rm -rf priv/static
mix assets.build
```

#### Performance Issues

```elixir
# Enable detailed telemetry
config :prismatic_web, :telemetry, detailed: true

# Check database query performance
config :logger, level: :debug
```

---

_This documentation covers the web interface component of Prismatic Storage, providing monitoring, management, and administrative capabilities through a modern Phoenix LiveView application._

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
