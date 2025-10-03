# CLAUDE.md - Prismatic Web Interface

## Overview

`prismatic_web` provides a Phoenix LiveView-based web interface for monitoring, managing, and interacting with the Prismatic Storage system. It features modern real-time dashboards with Flowbite UI integration, Chart.js visualizations, and comprehensive business intelligence analytics.

### Current Implementation Status

**✅ Completed Features:**
- **Real-time Dashboard** (`/dashboard`) with BI metrics and live charts
- **System Health Dashboards** - CPU (`/system/cpu`), Memory (`/system/memory`), Storage (`/system/storage`)
- **Performance Analytics** - Operations (`/analytics/operations`), Latency (`/analytics/latency`)
- **Flowbite UI Integration** - Consistent design system with best practices
- **Chart.js Integration** - Real-time data visualization with JavaScript hooks
- **Responsive Navigation** - Mobile-friendly design with proper breadcrumbs
- **Landing Page** - Modern feature overview with integrated links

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

### Interactive Features

#### Data Explorer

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
  pubsub_server: PrismaticWeb.PubSub,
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
└── Flowbite AI (/flowbite-ai) - AI assistant integration
```

### Key LiveView Components

#### Real-time Metrics Component

```elixir
defmodule PrismaticWebWeb.MetricsLive do
  use PrismaticWebWeb, :live_view

  def mount(_params, _session, socket) do
    # Subscribe to telemetry events
    PrismaticWeb.PubSub.subscribe("metrics")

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

- **[Main Project Documentation](../../CLAUDE.md)** - Overall project architecture
- **[Storage API Documentation](../prismatic/CLAUDE.md)** - Backend API reference
- **[Core Traits Documentation](../prismatic_storage_core/CLAUDE.md)** - Foundation layer
- **[ETS Adapter Documentation](../prismatic_storage_ets/CLAUDE.md)** - Storage implementation

## Troubleshooting

### Common Issues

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