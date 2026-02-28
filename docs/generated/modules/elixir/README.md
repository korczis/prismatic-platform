# Platform Module Documentation

**Generated**: 2026-02-24T10:45:00.000000Z
**Umbrella Apps**: 115

## Overview

The Prismatic Platform consists of 115 umbrella applications, each implementing specific domain functionality:

| Application | Description |
|-------------|-------------|
| **prismatic** | Core coordination and business logic, main API interface |
| **prismatic_web** | Phoenix web interface with LiveView dashboards and real-time UI |
| **prismatic_api** | Auto-introspecting REST API gateway with OpenAPI 3.0 specs |
| **prismatic_storage_core** | Core storage traits, protocols, and behaviors |
| **prismatic_storage_ets** | In-memory ETS storage adapter |
| **prismatic_storage_ecto** | PostgreSQL storage adapter via Ecto |
| **prismatic_storage_meilisearch** | Full-text search adapter |
| **prismatic_storage_kuzu** | Graph database adapter |
| **prismatic_agents** | AI agent runtime with 530+ specialized agents |
| **prismatic_osint_core** | OSINT tools core with 127+ intelligence adapters |
| **prismatic_dd** | Due diligence entity loading pipeline |
| **prismatic_perimeter** | External attack surface management (EASM) |
| **prismatic_supervisor** | Compositional supervision with dependency resolution |
| **prismatic_safety** | Quality floor guardian and safety systems |

## Architecture Patterns

### OTP Supervision Trees

All applications follow OTP best practices with hierarchical supervision:

```
Application
├── Core Supervisor
│   ├── Domain Supervisors
│   │   ├── GenServer Workers
│   │   └── Task Supervisors
│   └── Registry Processes
└── Telemetry Supervisor
```

### Behaviour-Based Design

- **Storage Adapters**: Implementing `PrismaticStorage.Adapter` behaviour
- **LLM Clients**: Implementing `Prismatic.LLM.Behaviour`
- **Agent Types**: Implementing `Prismatic.Agent.Behaviour`
- **OSINT Sources**: Implementing standardized source behaviours

### Event-Driven Communication

- **Phoenix.PubSub** for real-time event broadcasting
- **Telemetry** for metrics collection and monitoring
- **MCP (Model Control Protocol)** for agent coordination

## Module Categories

### Core

- `prismatic`
- `prismatic_storage_core`

### Web Interface

- `prismatic_web`
- `prismatic_api`

### Storage

- `prismatic_storage_core`
- `prismatic_storage_ets`
- `prismatic_storage_ecto`
- `prismatic_storage_meilisearch`
- `prismatic_storage_kuzu`

### Intelligence

- `prismatic_osint_core`
- `prismatic_agents`
- `prismatic_dd`

### Infrastructure

- `prismatic_supervisor`
- `prismatic_safety`
- `prismatic_plugin_kit`

### Security

- `prismatic_perimeter`
- `prismatic_visitor_intelligence`

## Usage Patterns

### Starting Services

```elixir
# Start specific application
Application.start(:prismatic_web)

# Start with dependencies
Application.ensure_all_started(:prismatic)
```

### Configuration

```elixir
# Application-specific configuration
config :prismatic_web,
  endpoint: [
    url: [host: "localhost"],
    secret_key_base: "...",
    render_errors: [view: PrismaticWeb.ErrorView]
  ]

# Cross-application configuration
config :prismatic,
  adapters: [:ets, :ecto, :meilisearch]
```

### Inter-Application Communication

```elixir
# Via Phoenix.PubSub
Phoenix.PubSub.broadcast(Prismatic.PubSub, "topic", message)

# Via direct module calls
Prismatic.Storage.put(:cache, "key", value)
```

## Testing Strategy

### Unit Testing

Each application includes comprehensive ExUnit tests:

```bash
# Run tests for specific app
cd apps/prismatic_web && mix test

# Run all tests with coverage
mix test --cover

# Property-based testing
mix test --only property
```

### Integration Testing

Cross-application integration testing via shared test utilities:

```elixir
defmodule IntegrationTest do
  use ExUnit.Case
  use PrismaticStorage.AdapterContractTest

  test "cross-adapter consistency" do
    # Test operations across multiple adapters
  end
end
```

### Performance Testing

Built-in benchmarking with Benchee:

```bash
# Run performance benchmarks
mix benchmark

# Load testing
mix test --only load_test
```

## Performance Characteristics

### Latency Characteristics

| Operation Type | P50 Latency | P95 Latency | P99 Latency |
|---------------|-------------|-------------|-------------|
| **Storage Operations** | <1ms | <5ms | <10ms |
| **LLM Requests** | <2s | <5s | <10s |
| **OSINT Queries** | <5s | <15s | <30s |
| **Agent Interactions** | <100ms | <500ms | <1s |

### Throughput

| Service | Requests/Second | Concurrent Users |
|---------|----------------|------------------|
| **Web Interface** | 1,000+ | 100+ |
| **API Gateway** | 5,000+ | 500+ |
| **Storage Layer** | 10,000+ | 1,000+ |

### Resource Usage

- **Memory**: ~500MB baseline, scales with data
- **CPU**: ~10% baseline on 4-core system
- **Storage**: Configurable (in-memory to persistent)
- **Network**: Minimal for local operations

---

For detailed documentation of each application, see the individual app documentation below.