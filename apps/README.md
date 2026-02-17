# 📦 Prismatic Platform Applications

This directory contains all the umbrella applications that make up the Prismatic Platform. Each application serves a specific purpose within the overall architecture.

## 📑 Navigation

- **[← Back to Root](../README.md)** - Project root documentation
- **[Project Overview](../CLAUDE.md)** - Comprehensive architecture guide
- **[Knowledge Base](../.claude/knowledge/README.md)** - Structured knowledge repository
- **[Documentation](../docs/README.md)** - Complete documentation hierarchy

## 🏗️ Application Architecture

```
Apps Directory Structure:
├── prismatic/                     # Main API and coordination layer
├── prismatic_storage_core/        # Core traits and protocols
├── prismatic_storage_ets/         # In-memory ETS adapter
├── prismatic_storage_ecto/        # PostgreSQL database adapter
├── prismatic_storage_meilisearch/ # Full-text search adapter
├── prismatic_storage_kuzudb/      # Graph database adapter
├── prismatic_storage_redis/       # Redis cache adapter
├── prismatic_web/                 # Phoenix web interface
└── prismatic_crawler/             # OSINT data collection service
```

## 🔧 Core Applications

### [prismatic](./prismatic/)
**Main API and Coordination Layer**
- Business logic orchestration
- Agent coordination and management
- Workflow execution engine
- Integration point for all storage adapters

**Key Features:**
- Unified storage API
- Agent registry and deployment
- Real-time event processing
- Performance monitoring

### [prismatic_storage_core](./prismatic_storage_core/)
**Foundation Layer - Traits and Protocols**
- Core trait definitions (Storable, Queryable, Streamable)
- Protocol implementations
- Compile-time safety mechanisms
- Type definitions and contracts

**Key Features:**
- Rust-inspired trait system
- Compile-time verification
- Generic programming support
- Default implementations

### [prismatic_web](./prismatic_web/)
**Phoenix Web Interface**
- Real-time dashboards with Chart.js
- Agent management interface
- System monitoring and analytics
- API endpoints and documentation

**Key Features:**
- Phoenix LiveView dashboards
- Flowbite UI components
- Real-time metrics visualization
- Mobile-responsive design

## 🗄️ Storage Adapters

### [prismatic_storage_ets](./prismatic_storage_ets/)
**In-Memory Storage Adapter**
- High-performance caching
- Session storage
- Temporary data management
- Concurrent read/write operations

**Use Cases:**
- Application caching
- Session management
- Real-time data buffers
- Performance optimization

### [prismatic_storage_ecto](./prismatic_storage_ecto/)
**PostgreSQL Database Adapter**
- Persistent data storage
- ACID transactions
- Complex queries and relationships
- Data integrity and consistency

**Use Cases:**
- User data and profiles
- Business logic storage
- Audit trails and logging
- Structured data with relationships

### [prismatic_storage_meilisearch](./prismatic_storage_meilisearch/)
**Full-Text Search Adapter**
- Instant search capabilities
- Typo tolerance and fuzzy matching
- Faceted search and filtering
- Multi-language support

**Use Cases:**
- Document search
- Product catalogs
- User-facing search interfaces
- Content discovery

### [prismatic_storage_kuzudb](./prismatic_storage_kuzudb/)
**Graph Database Adapter**
- Relationship modeling
- Graph traversal queries
- Network analysis
- Connected data insights

**Use Cases:**
- Social networks
- Recommendation systems
- Fraud detection networks
- Knowledge graphs

### [prismatic_storage_redis](./prismatic_storage_redis/)
**Redis Cache Adapter**
- Distributed caching
- Pub/sub messaging
- Rate limiting
- Session sharing

**Use Cases:**
- Distributed caching
- Real-time messaging
- Rate limiting
- Cross-instance coordination

## 🕷️ Specialized Services

### [prismatic_crawler](./prismatic_crawler/)
**OSINT Data Collection Service**
- Automated web crawling
- Data extraction and processing
- Source reliability assessment
- Compliance and rate limiting

**Key Features:**
- Multi-source data collection
- Real-time processing pipeline
- Quality assessment
- Data enrichment

## 🔄 Inter-Application Communication

### Event Bus
Applications communicate through a centralized event bus:

```elixir
# Event publishing
PrismaticPlatform.EventBus.publish(:data_updated, %{
  adapter: :database,
  key: "user:123",
  action: :create
})

# Event subscription
PrismaticPlatform.EventBus.subscribe(:data_updated)
```

### Shared Services
Common services available to all applications:

- **Telemetry**: Metrics collection and monitoring
- **Logging**: Centralized logging with structured data
- **Configuration**: Environment-specific settings
- **Health Checks**: Application health monitoring

## 🚀 Development Workflow

### Running Individual Applications

```bash
# Start specific application
mix run --app prismatic_web

# Test specific application
mix test apps/prismatic_storage_core

# Compile specific application
mix compile apps/prismatic
```

### Development Commands

```bash
# Start all applications in development
mix phx.server

# Run tests for all applications
mix test

# Format code across all applications
mix format

# Generate documentation for all applications
mix docs
```

### Adding New Applications

```bash
# Generate new application
mix new apps/my_new_app --umbrella

# Add to mix.exs dependencies
{:my_new_app, in_umbrella: true}
```

## 📊 Application Metrics

### Performance Monitoring
Each application exposes metrics for monitoring:

- **Response Times**: Average, P95, P99 latencies
- **Throughput**: Requests/operations per second
- **Error Rates**: Success/failure percentages
- **Resource Usage**: Memory, CPU, connections

### Health Checks
All applications implement health check endpoints:

```bash
# Check all applications
curl http://localhost:4000/health

# Check specific application
curl http://localhost:4000/health/prismatic_storage_ets
```

## 🛠️ Configuration

### Application-Specific Configuration

Each application has its own configuration in `config/`:

```elixir
# config/config.exs
config :prismatic_storage_ets,
  table_options: [:set, :public, :named_table],
  cleanup_interval: 60_000

config :prismatic_web, PrismaticWebWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter
```

### Environment-Specific Settings

```elixir
# config/dev.exs - Development settings
# config/test.exs - Test environment
# config/prod.exs - Production configuration
```

## 🧪 Testing Strategy

### Unit Tests
Each application has comprehensive unit tests:

```bash
# Test specific application
mix test apps/prismatic_storage_core

# Test with coverage
mix test apps/prismatic_web --cover
```

### Integration Tests
Cross-application integration testing:

```bash
# Test storage adapter integration
mix test test/integration/storage_adapters_test.exs

# Test web interface integration
mix test test/integration/web_interface_test.exs
```

### Contract Tests
Storage adapters must pass standardized contract tests:

```elixir
defmodule MyAdapterTest do
  use PrismaticStorage.AdapterContractTest,
    adapter_module: MyAdapter
end
```

## 📚 Documentation

Each application maintains comprehensive documentation with both README and CLAUDE.md files:

### Core Applications
- **[prismatic](./prismatic/README.md)** - Main API and coordination layer
  - **[Detailed Architecture](./prismatic/CLAUDE.md)** - In-depth implementation guide
- **[prismatic_storage_core](./prismatic_storage_core/README.md)** - Foundation traits and protocols
  - **[Trait System Guide](./prismatic_storage_core/CLAUDE.md)** - Trait implementation details
- **[prismatic_web](./prismatic_web/README.md)** - Phoenix LiveView web interface
  - **[Web Architecture](./prismatic_web/CLAUDE.md)** - Frontend and LiveView patterns

### Storage Adapters
- **[prismatic_storage_ets](./prismatic_storage_ets/README.md)** - In-memory ETS adapter
  - **[ETS Implementation](./prismatic_storage_ets/CLAUDE.md)** - ETS-specific optimizations
- **[prismatic_storage_ecto](./prismatic_storage_ecto/README.md)** - PostgreSQL database adapter
  - **[Ecto Integration](./prismatic_storage_ecto/CLAUDE.md)** - Database patterns and queries
- **[prismatic_storage_meilisearch](./prismatic_storage_meilisearch/README.md)** - Full-text search
  - **[Search Implementation](./prismatic_storage_meilisearch/CLAUDE.md)** - Search optimization
- **[prismatic_storage_kuzudb](./prismatic_storage_kuzudb/README.md)** - Graph database
  - **[Graph Queries](./prismatic_storage_kuzudb/CLAUDE.md)** - Graph traversal and analysis
- **[prismatic_storage_redis](./prismatic_storage_redis/README.md)** - Redis cache adapter
  - **[Redis Patterns](./prismatic_storage_redis/CLAUDE.md)** - Caching strategies

### Specialized Services
- **[prismatic_crawler](./prismatic_crawler/README.md)** - OSINT data collection
  - **[Crawler Architecture](./prismatic_crawler/CLAUDE.md)** - Crawling patterns and compliance
- **[prismatic_property_intelligence](./prismatic_property_intelligence/README.md)** - Property intelligence
  - **[Property Analysis](./prismatic_property_intelligence/CLAUDE.md)** - Real estate analysis

### API Documentation

Generate comprehensive API docs:

```bash
# Generate docs for all applications
mix docs

# View documentation
open doc/index.html
```

## 🔐 Security Considerations

### Inter-Application Security
- **Process Isolation**: Each application runs in separate processes
- **Data Validation**: Input validation at application boundaries
- **Access Control**: Role-based access across applications
- **Audit Logging**: Cross-application activity tracking

### Secrets Management
- Environment-specific secrets
- Runtime configuration
- Credential rotation
- Secure communication

## 🚢 Deployment

### Production Deployment
Applications are deployed together as a single release:

```bash
# Build production release
MIX_ENV=prod mix release

# Deploy release
_build/prod/rel/prismatic_platform/bin/prismatic_platform start
```

### Container Deployment
All applications packaged in Docker containers:

```bash
# Build multi-app container
docker build -t prismatic-platform .

# Deploy with Docker Compose
docker-compose up -d
```

---

**For detailed information about each application, see their individual README.md files in their respective directories.**

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
