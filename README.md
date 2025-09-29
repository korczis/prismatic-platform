# Prismatic - Unified Storage Abstraction

[![Elixir CI](https://github.com/korczis/prismatic/workflows/Elixir%20CI/badge.svg)](https://github.com/korczis/prismatic/actions)
[![Hex Version](https://img.shields.io/hexpm/v/prismatic.svg)](https://hex.pm/packages/prismatic)
[![Documentation](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/prismatic/)

A unified, trait-based storage abstraction layer for Elixir applications, inspired by Rust's trait system. Prismatic provides a consistent API across multiple storage backends while maintaining compile-time safety and performance optimization capabilities.

## Features

### Core Storage Features
- **🔄 Unified API** - Single interface for all storage operations across multiple backends
- **⚡ High Performance** - Zero-overhead trait dispatch with compile-time verification
- **🏗️ Extensible Architecture** - Rust-inspired trait system using Elixir behaviors
- **📊 Multiple Backends** - ETS, PostgreSQL, Meilisearch, KuzuDB, Redis, and more
- **🌊 Streaming Support** - Handle large datasets efficiently with backpressure
- **🔄 Data Migration** - Safe migration between storage backends
- **🧪 Contract Testing** - Ensure all adapters behave consistently

### Web Interface & Monitoring
- **📈 Real-time Dashboards** - System Health (CPU, Memory, Storage) with Chart.js integration
- **📊 Business Intelligence Analytics** - Operations and latency dashboards with BI patterns
- **🎨 Flowbite UI Integration** - Modern, consistent design system with best practices
- **⚡ Interactive Charts** - Real-time data visualization with JavaScript hooks
- **🔧 Adapter Management** - Visual configuration and monitoring interfaces
- **📱 Responsive Design** - Mobile-friendly dashboards and management tools
- **🔔 Alert System** - Real-time notifications and health monitoring
- **🔍 Data Explorer** - Interactive data browsing and querying tools

## Quick Start

### Installation

Add `prismatic` to your list of dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:prismatic, "~> 0.1.0"}
  ]
end
```

### Basic Usage

#### Storage API

```elixir
# Configure adapters
config :prismatic, :adapters,
  cache: {PrismaticStorageEts, []},
  database: {PrismaticStorageEcto, [repo: MyApp.Repo]}

# Use unified API
PrismaticStorage.put(:cache, "user:123", user_data)
{:ok, user_data} = PrismaticStorage.get(:database, "user:123")
PrismaticStorage.delete(:cache, "user:123")

# Multi-adapter operations
PrismaticStorage.put_all([:cache, :database], "key", value)
{:ok, value} = PrismaticStorage.get_from_any([:cache, :database], "key")
```

#### Web Interface

```bash
# Start the Phoenix server
mix phx.server

# Visit the web interface
open http://localhost:4000
```

**Key Routes:**
- `/` - Landing page with feature overview
- `/dashboard` - Real-time system monitoring with BI analytics
- `/system/cpu`, `/system/memory`, `/system/storage` - Detailed system health dashboards
- `/analytics/operations`, `/analytics/latency` - Performance analytics dashboards
- `/adapters` - Adapter management interface
- `/migrations` - Data migration console

## Architecture

```
prismatic/                          # Root umbrella project
├── apps/
│   ├── prismatic_storage_core/     # Core traits, protocols, behaviors
│   ├── prismatic_storage/          # Main API and coordination layer
│   ├── prismatic/                  # Application integration layer
│   ├── prismatic_web/              # Phoenix web interface
│   ├── prismatic_storage_ets/      # In-memory ETS adapter
│   ├── prismatic_storage_ecto/     # PostgreSQL/database adapter
│   ├── prismatic_storage_meilisearch/ # Full-text search adapter
│   ├── prismatic_storage_kuzudb/   # Graph database adapter
│   └── prismatic_storage_redis/    # Redis caching adapter
├── config/                         # Configuration files
├── docs/                          # Documentation and examples
└── .claude/                       # AI assistant configuration and knowledge base
```

### Project Documentation Structure

#### Core Documentation
- **[Project Overview](./CLAUDE.md)** - Comprehensive system architecture and philosophy
- **[Applications Guide](./apps/README.md)** - Overview of all umbrella applications
- **[Knowledge Base](./.claude/knowledge/README.md)** - Structured knowledge repository
- **[Documentation Index](./docs/README.md)** - Complete documentation hierarchy

#### Application Documentation
- **[Storage Core](./apps/prismatic_storage_core/README.md)** - Trait system foundation ([CLAUDE.md](./apps/prismatic_storage_core/CLAUDE.md))
- **[Storage Layer](./apps/prismatic_storage/README.md)** - Unified storage API ([CLAUDE.md](./apps/prismatic_storage/CLAUDE.md))
- **[Main Application](./apps/prismatic/README.md)** - Integration layer ([CLAUDE.md](./apps/prismatic/CLAUDE.md))
- **[Web Interface](./apps/prismatic_web/README.md)** - Phoenix LiveView dashboards ([CLAUDE.md](./apps/prismatic_web/CLAUDE.md))

#### Storage Adapters
- **[ETS Adapter](./apps/prismatic_storage_ets/README.md)** - In-memory cache ([CLAUDE.md](./apps/prismatic_storage_ets/CLAUDE.md))
- **[Ecto Adapter](./apps/prismatic_storage_ecto/README.md)** - PostgreSQL integration ([CLAUDE.md](./apps/prismatic_storage_ecto/CLAUDE.md))
- **[Meilisearch Adapter](./apps/prismatic_storage_meilisearch/README.md)** - Full-text search ([CLAUDE.md](./apps/prismatic_storage_meilisearch/CLAUDE.md))
- **[KuzuDB Adapter](./apps/prismatic_storage_kuzudb/README.md)** - Graph database ([CLAUDE.md](./apps/prismatic_storage_kuzudb/CLAUDE.md))
- **[Redis Adapter](./apps/prismatic_storage_redis/README.md)** - Distributed cache ([CLAUDE.md](./apps/prismatic_storage_redis/CLAUDE.md))

## Available Adapters

| Adapter | Purpose | Use Cases | Web Interface |
|---------|---------|----------|---------------|
| **ETS** | In-memory cache | Session storage, temporary data, high-performance caching | Real-time monitoring dashboard |
| **Ecto** | Relational database | User data, business logic, ACID transactions | Query interface, health monitoring |
| **Meilisearch** | Full-text search | Product search, document indexing, typo-tolerant search | Search analytics, index management |
| **KuzuDB** | Graph database | Social networks, recommendations, relationship queries | Graph visualization, relationship explorer |
| **Redis** | Distributed cache | Multi-node caching, pub/sub, session sharing | Cache hit rates, memory usage tracking |

## Real-World Examples

### E-commerce Platform

```elixir
# Product data in database for consistency
PrismaticStorage.put(:database, product_id, product_data)

# Search index for customer-facing search
PrismaticStorage.put(:search, product_id, search_data)

# Cache frequently accessed items
PrismaticStorage.put(:cache, "hot:#{product_id}", product_data)

# Recommendation graph
PrismaticStorage.put(:graph, product_id, recommendation_edges)
```

### Data Migration

```elixir
# Migrate data between storage backends
PrismaticStorage.migrate(
  from: :old_storage,
  to: :new_storage,
  filter: {:users, active: true},
  batch_size: 1000
)
```

### Streaming Processing

```elixir
# Handle large datasets with proper backpressure
PrismaticStorage.stream(:database, {:events, date_range: last_30_days})
|> Flow.from_enumerable(stages: 8)
|> Flow.map(&process_event/1)
|> Flow.into(PrismaticStorage.stream_sink(:analytics_db))
```

## Benefits

### Architectural Flexibility

- **No vendor lock-in** - Switch storage backends with configuration changes
- **Gradual migration** - Move data incrementally without downtime
- **Multi-backend** - Use optimal storage for each use case simultaneously

### Performance Optimization

- **Adapter-specific optimizations** - Each backend leverages its strengths
- **Streaming processing** - Handle large datasets efficiently
- **Concurrent operations** - Parallel processing across multiple backends

### Developer Experience

- **Consistent API** - Learn once, use everywhere
- **Compile-time safety** - Catch errors before deployment
- **Rich documentation** - Comprehensive docs with executable examples
- **Contract testing** - Ensure all adapters behave consistently

## Development

### Requirements

- Elixir 1.15+
- OTP 25+
- PostgreSQL (for Ecto adapter)
- Meilisearch (for search adapter)
- Redis (for Redis adapter)

### Setup

```bash
# Clone the repository
git clone https://github.com/korczis/prismatic.git
cd prismatic

# Install dependencies
mix deps.get

# Run tests
mix test

# Run quality checks
mix quality

# Start interactive shell
iex -S mix
```

### Testing

```bash
# Run all tests
mix test

# Run tests for specific adapter
mix test apps/prismatic_storage_ets

# Run integration tests
mix test --include integration

# Run property-based tests
mix test --include property
```

### Quality Tools

```bash
# Code formatting
mix format

# Static analysis
mix credo --strict

# Type checking
mix dialyzer

# Documentation
mix docs

# All quality checks
mix quality
```

## Configuration

### Basic Configuration

```elixir
# config/config.exs
config :prismatic, :adapters,
  cache: {PrismaticStorageEts, [max_size: 100_000]},
  database: {PrismaticStorageEcto, [repo: MyApp.Repo]},
  search: {PrismaticStorageMeilisearch, [
    host: "localhost:7700",
    index: "main"
  ]}
```

### Production Configuration

```elixir
config :prismatic,
  adapters: [
    primary_db: {PrismaticStorageEcto, [
      repo: MyApp.Repo,
      pool_size: 20
    ]},
    cache: {PrismaticStorageEts, [
      max_size: 1_000_000,
      ttl: :timer.hours(1)
    ]},
    search: {PrismaticStorageMeilisearch, [
      host: System.get_env("MEILISEARCH_HOST"),
      api_key: System.get_env("MEILISEARCH_API_KEY")
    ]}
  ],
  routing: [
    read_preference: [:cache, :primary_db],
    write_targets: [:primary_db, :cache, :search]
  ]
```

## Monitoring

### Health Checks

```elixir
# Check all adapters
PrismaticStorage.health_check()

# Check specific adapter
PrismaticStorage.health_check(:database)

# Get metrics
PrismaticStorage.metrics()
```

### Telemetry Events

- `[:prismatic_storage, :operation, :start | :stop | :exception]`
- `[:prismatic_storage, :migration, :start | :progress | :complete]`
- `[:prismatic_storage, :adapter, :health_check]`

## Documentation

### External Resources
- **[API Documentation](https://hexdocs.pm/prismatic/)** - Complete API reference (HexDocs)
- **[GitHub Repository](https://github.com/korczis/prismatic)** - Source code and issues
- **[GitLab Repository](https://gitlab.com/korczis/prismatic-platform)** - Development repository

### Core Guides
- **[Architecture Guide](./CLAUDE.md)** - Detailed system architecture and philosophy
- **[Adapter Development](./apps/prismatic_storage_core/CLAUDE.md)** - Building custom storage adapters
- **[Migration Guide](./docs/guides/migration/README.md)** - Migrating from other storage solutions
- **[Getting Started](./docs/guides/getting-started/README.md)** - Quick start and tutorials
- **[Deployment Guide](./docs/guides/deployment/README.md)** - Production deployment strategies

### Developer Resources
- **[Development Workflow](./.claude/knowledge/01-core/workflow-standards.md)** - Development standards and practices
- **[TODO Tracking System](./.claude/todos/README.md)** - Mandatory TODO tracking for all work
- **[ADRs (Architecture Decision Records)](./docs/adrs/README.md)** - Architectural decisions
- **[API Reference](./docs/api/README.md)** - Detailed API documentation
- **[Troubleshooting Guide](./docs/guides/troubleshooting/README.md)** - Common issues and solutions

### Knowledge Base
- **[Core Concepts](./.claude/knowledge/01-core/README.md)** - Project vision, mission, identity
- **[System Architecture](./.claude/knowledge/02-architecture/README.md)** - Architecture patterns and decisions
- **[Documentation System](./.claude/knowledge/03-documentation-system/README.md)** - Documentation standards
- **[Core System Implementation](./.claude/knowledge/04-core-system/README.md)** - Technical implementation details
- **[CI/CD Pipeline](./.claude/knowledge/05-ci-cd/README.md)** - Continuous integration and deployment
- **[OSINT Capabilities](./.claude/knowledge/06-osint/README.md)** - Intelligence gathering features
- **[Application Domains](./.claude/knowledge/07-applications/README.md)** - Domain-specific applications

## Contributing

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Write tests and ensure they pass (`mix test`)
4. Run quality checks (`mix quality`)
5. Commit your changes (`git commit -m 'Add amazing feature'`)
6. Push to the branch (`git push origin feature/amazing-feature`)
7. Open a Pull Request

### Development Guidelines

- Follow Elixir style guide and conventions
- Write comprehensive documentation with examples
- Include doctests for all public functions
- Maintain test coverage above 95%
- Add typespecs for all public functions
- Update CHANGELOG.md for notable changes

### Mandatory TODO Tracking

**CRITICAL: All development work and AI agent operations MUST create timestamped tracking files in `.claude/todos/` hierarchy after completing each task.**

This requirement is **STRICTLY ENFORCED** for all contributors, development work, and project management activities. No exceptions.

#### Structure

```
.claude/todos/%Y/%m/%d/%Y-%m-%d-%H-%M-slug.md
```

**Example**: `.claude/todos/2025/01/29/2025-01-29-18-30-feature-implementation.md`

#### Required Sections

Every TODO file MUST contain these 9 sections:

1. **Header** - Date, Status, Priority, Category
2. **What Was Completed** - Detailed list with checkboxes (✅)
3. **What Is Next** - Immediate actions with time estimates
4. **Dependencies & Blockers** - Critical path identification
5. **Decisions Made** - What, why, alternatives, impact
6. **Risks & Mitigation** - Impact, probability, mitigation strategy
7. **Metrics** - Progress, quality, performance metrics
8. **Next Session Actions** - Immediate, short-term, medium-term
9. **Notes** - Additional context and observations

#### When to Create TODO Files

- ✅ After completing each TODO step (mandatory)
- ✅ At major milestones (phase completions, feature implementations)
- ✅ When context switches (pausing work, switching between tasks)
- ✅ After significant decisions (architectural, technology choices)
- ✅ When encountering blockers (document attempts and resolution needs)

**Full Documentation**: See [`.claude/todos/README.md`](.claude/todos/README.md) and [`CLAUDE.md`](CLAUDE.md) for complete specifications.

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Acknowledgments

- Inspired by Rust's trait system and type safety
- Built on Elixir's powerful actor model and fault tolerance
- Influenced by the BEAM ecosystem's battle-tested patterns

---

_Built with ❤️ in Elixir_
