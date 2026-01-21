# Prismatic Web - Management & Monitoring Interface

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Phoenix Version](https://img.shields.io/badge/phoenix-1.7+-blue.svg)](https://phoenixframework.org/)
[![LiveView](https://img.shields.io/badge/liveview-enabled-green.svg)](https://hexdocs.pm/phoenix_live_view/)

A Phoenix LiveView-based web interface for monitoring, managing, and interacting with the Prismatic Storage system. Provides real-time dashboards, administrative tools, and interactive data exploration capabilities.

## 📑 Navigation

- **[← Apps Overview](../README.md)** - All applications
- **[← Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Overview

Prismatic Web provides a comprehensive web-based management interface for the Prismatic Storage ecosystem, featuring real-time monitoring, administrative controls, and interactive data exploration tools.

## Key Features

- **📈 Real-time Dashboards** - Live system health and performance monitoring
- **⚙️ Adapter Management** - Configure and monitor storage adapters
- **🚀 Migration Console** - Web-based data migration management
- **🔍 Data Explorer** - Interactive data browsing and querying
- **🔔 Alert System** - Real-time notifications and health alerts
- **📉 Performance Analytics** - Detailed metrics and trend analysis
- **🔒 Access Control** - Role-based authentication and authorization
- **📊 API Interface** - RESTful API for programmatic access

## Quick Start

### Prerequisites

- Elixir 1.15+
- Phoenix 1.7+
- Node.js 18+ (for asset compilation)
- PostgreSQL (for session storage)

### Development Setup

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
```

Now you can visit [`localhost:4000`](http://localhost:4000) from your browser.

#### Live Routes (✅ Implemented)
- `/` - Modern landing page with feature overview and navigation
- `/dashboard` - Real-time BI dashboard with Chart.js integration
- `/system/cpu` - CPU usage, load average, temperature monitoring
- `/system/memory` - Memory usage, allocation, garbage collection metrics
- `/system/storage` - Disk usage, I/O performance, capacity planning
- `/analytics/operations` - Operations per second analysis with adapter breakdown
- `/analytics/latency` - Response time distribution and performance trends

#### Planned Routes (🚧 In Development)
- `/adapters` - Adapter management interface
- `/migrations` - Data migration console
- `/flowbite-ai` - AI assistant integration

### Production Setup

```bash
# Build production assets
mix assets.deploy

# Create production release
MIX_ENV=prod mix release

# Run the release
_build/prod/rel/prismatic_web/bin/prismatic_web start
```

## Configuration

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
```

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
```

## Features

### Dashboard Overview

#### System Health Monitor
- Real-time adapter health status
- Performance metrics and trends
- Error rates and alerts
- Capacity utilization tracking
- Network and connection status

#### Performance Analytics
- Operations per second charts
- Latency distribution graphs
- Error rate trending
- Historical performance data
- Custom metric dashboards

### Adapter Management

#### Configuration Interface
- Visual adapter configuration editor
- Real-time configuration validation
- Connection testing tools
- Performance tuning recommendations
- Configuration backup and restore

#### Monitoring Tools
- Live adapter health checks
- Connection pool monitoring
- Query performance analysis
- Resource utilization tracking
- Custom alert configuration

### Data Migration Console

#### Migration Planning
- Visual migration workflow designer
- Data mapping and transformation tools
- Migration impact analysis
- Resource requirement estimation
- Risk assessment and recommendations

#### Execution Monitoring
- Real-time migration progress
- Data integrity verification
- Performance monitoring
- Error handling and recovery
- Rollback capabilities

### Data Explorer

#### Interactive Querying
- Visual query builder interface
- Real-time query execution
- Result visualization and export
- Query performance analysis
- Saved query management

#### Data Visualization
- Interactive charts and graphs
- Data relationship mapping
- Custom dashboard creation
- Export to various formats
- Collaborative data exploration

## API Reference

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
```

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
```

### Metrics and Analytics

```http
# Get system metrics
GET /api/metrics?timeframe=1h&granularity=1m

# Get adapter-specific metrics
GET /api/adapters/:adapter_name/metrics

# Get custom metrics
GET /api/metrics/custom/:metric_name
```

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
  "ttl": 3600
}
```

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
```

## User Interface

### Navigation Structure

```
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
```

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
```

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
```

## Security

### Authentication

- **Session-based authentication** - Secure session management
- **Password hashing** - Bcrypt password protection
- **CSRF protection** - Cross-site request forgery prevention
- **Rate limiting** - Brute force protection
- **Session timeout** - Automatic session expiration

### Authorization

- **Role-based access control** - Admin, operator, and viewer roles
- **Resource-level permissions** - Granular access to adapters and operations
- **API key management** - Secure programmatic access
- **Audit logging** - Complete action audit trail

### Data Protection

- **Input validation** - Comprehensive request validation
- **Output encoding** - XSS prevention
- **Secure headers** - Security-focused HTTP headers
- **Content Security Policy** - Additional XSS protection

## Development

### Asset Development

```bash
# Watch for asset changes during development
mix assets.watch

# Build assets for production
mix assets.deploy

# Run CSS/JS linting
cd assets && npm run lint
```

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
```

## Deployment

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
```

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
```

### Health Checks

```bash
# Health check endpoint for load balancers
curl http://localhost:4000/health

# Detailed health check
curl http://localhost:4000/api/health
```

## Monitoring and Observability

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
```

### Error Reporting

```elixir
# Error tracking integration
config :prismatic_web, :error_reporting,
  service: :sentry,  # or :rollbar, :bugsnag
  dsn: System.get_env("SENTRY_DSN")
```

## Performance Optimization

### Frontend Optimization

- **Asset optimization** - Minified and compressed assets
- **Code splitting** - Lazy-loaded JavaScript modules
- **Image optimization** - WebP format with fallbacks
- **CDN integration** - Static asset delivery optimization

### Backend Optimization

- **Connection pooling** - Efficient database connections
- **Query optimization** - Optimized database queries
- **Caching layers** - Multi-level caching strategy
- **Background processing** - Non-blocking operations

### Real-time Features

- **WebSocket optimization** - Efficient LiveView updates
- **Message batching** - Reduced network overhead
- **Client-side caching** - Reduced server requests
- **Delta updates** - Only send changed data

## Troubleshooting

### Common Issues

#### LiveView Connection Problems

```bash
# Check WebSocket connectivity
# In browser developer tools, look for WebSocket connections
# Verify signing salt configuration
```

#### Asset Build Failures

```bash
# Clean and rebuild assets
rm -rf priv/static
mix assets.build

# Check Node.js version
node --version  # Should be 18+

# Reinstall Node dependencies
cd assets && rm -rf node_modules && npm install
```

#### Database Connection Issues

```bash
# Test database connectivity
mix ecto.setup

# Check database configuration
cat config/dev.exs | grep -A 10 "Repo"
```

#### Performance Issues

```elixir
# Enable detailed logging
config :logger, level: :debug

# Check for slow queries
config :prismatic_web, PrismaticWeb.Repo, log: :debug

# Monitor memory usage
:observer.start()
```

## Dependencies

### Core Dependencies

- `phoenix` - Web framework
- `phoenix_live_view` - Real-time interactive UI
- `ecto_sql` - Database wrapper and query generator
- `postgrex` - PostgreSQL adapter
- `jason` - JSON library

### UI Dependencies

- `phoenix_html` - HTML helpers
- `tailwind` - CSS framework
- `heroicons` - Icon library
- `phoenix_live_dashboard` - System monitoring

### Storage Integration

- `prismatic_storage` - Main storage API (in umbrella)
- `prismatic_storage_core` - Core trait system (in umbrella)

## Links

- **[Main Documentation](../../CLAUDE.md)** - Overall project architecture
- **[Storage API Documentation](../prismatic_storage/CLAUDE.md)** - Backend storage API
- **[Core Foundation Documentation](../prismatic_storage_core/CLAUDE.md)** - Trait system
- **[Phoenix Documentation](https://hexdocs.pm/phoenix/)** - Phoenix framework docs
- **[LiveView Documentation](https://hexdocs.pm/phoenix_live_view/)** - Phoenix LiveView docs

## AIAD Integration

This application provides the **web interface layer** for the AIAD (AI-Assisted Development) ecosystem, enabling visual monitoring and management of platform operations.

### Related Agents

| Agent | Purpose | Authority |
|-------|---------|-----------|
| **ui-enhance-specialist** | UX improvement with Flowbite design | Tactical |
| **dashboard-architect** | Dashboard design and implementation | Specialized |
| **analytics-visualizer** | Chart.js and data visualization | Specialized |

### Related Commands

| Command | Purpose |
|---------|---------|
| `/ui-enhance` | UX improvement with Flowbite compliance |
| `/svihadlo` | Rapid UI feature implementation |
| `/dashboard` | Dashboard management operations |

### Doctrine Compliance

This application enforces **NO MERCY, NO DOUBTS** doctrine:
- All UI components must follow Flowbite design system
- Real-time updates must be accurate and performant
- Zero tolerance for broken navigation or user experience issues

---

## License

This project is licensed under the MIT License - see the [LICENSE](../../LICENSE) file for details.

---

_Prismatic Web provides a comprehensive web interface for managing and monitoring your Prismatic Storage infrastructure with real-time insights and powerful administrative tools._
