# Platform Architecture Overview

## System Architecture

The Prismatic Platform implements a **microservices-like umbrella architecture** using Elixir/OTP, providing scalable, fault-tolerant intelligence and automation capabilities.

### High-Level Architecture

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Web Interface │    │   API Gateway   │    │  External APIs  │
│   (Phoenix)     │    │  (REST/GraphQL) │    │ (Integrations)  │
└─────────┬───────┘    └─────────┬───────┘    └─────────┬───────┘
          │                      │                      │
          └──────────────────────┼──────────────────────┘
                                 │
┌─────────────────────────────────┼─────────────────────────────────┐
│                    Core Platform                                  │
├─────────────────┬─────────────────┬─────────────────┬─────────────┤
│  Agent System   │ Storage Layer   │  OSINT Engine   │ Intelligence│
│   (530+ AI)     │ (Multi-adapter) │  (127+ tools)   │   Analysis  │
└─────────────────┴─────────────────┴─────────────────┴─────────────┘
```

### Core Design Principles

#### 1. **Umbrella Application Structure**

```
prismatic_platform/
├── apps/
│   ├── prismatic/              # Core coordination
│   ├── prismatic_web/          # Phoenix web interface
│   ├── prismatic_api/          # REST API gateway
│   ├── prismatic_storage_*/    # Storage adapters
│   ├── prismatic_agents/       # AI agent runtime
│   ├── prismatic_osint_core/   # OSINT tools
│   └── ...                     # Domain-specific apps
```

#### 2. **OTP Supervision Trees**

Each application implements fault-tolerant supervision:

```elixir
Application.Supervisor
├── Core.Supervisor (:one_for_one)
│   ├── Domain.Supervisor (:one_for_one)
│   │   ├── Worker.GenServer (:permanent)
│   │   └── Task.Supervisor (:transient)
│   └── Registry (:permanent)
└── Telemetry.Supervisor (:one_for_one)
```

#### 3. **Event-Driven Communication**

- **Phoenix.PubSub**: Real-time event broadcasting
- **Telemetry**: Metrics and monitoring
- **MCP Protocol**: Agent coordination

#### 4. **Multi-Adapter Storage**

```elixir
Storage.Interface
├── ETS.Adapter (in-memory)
├── Ecto.Adapter (PostgreSQL)
├── Meilisearch.Adapter (full-text search)
└── KuzuDB.Adapter (graph database)
```

## Component Architecture

### Web Layer (Phoenix LiveView)

```elixir
PrismaticWeb
├── Router (:web pipeline)
├── LiveView.Pages
│   ├── Investigation.Live
│   ├── Agent.Management.Live
│   └── OSINT.Dashboard.Live
├── Components (reusable UI)
└── Channels (WebSocket)
```

**Features**:
- Server-side rendered
- Real-time updates via WebSocket
- Component-based architecture
- TailwindCSS styling

### API Gateway

```elixir
PrismaticAPI
├── Auto-Discovery (Code introspection)
├── OpenAPI.Spec (Generated)
├── Controllers (Generic dispatch)
└── Auth (API keys, JWT)
```

**Auto-Discovery Process**:
1. Boot-time scan of all `Prismatic*` modules
2. Extract function signatures via `Code.Typespec`
3. Generate OpenAPI schemas automatically
4. Expose via REST endpoints

### Agent System

```elixir
Agent.Architecture
├── Registry (1,090+ agents)
├── Orchestrator (coordination)
├── Memory.Manager (multi-tier)
└── Session.Supervisor (per-conversation)
```

**Agent Types**:
- **Intelligence**: OSINT, threat analysis
- **Specialized**: Domain experts (legal, finance, tech)
- **Operational**: Task automation, workflow
- **Meta**: Coordination, quality assurance

### Storage Layer

```elixir
Storage.Architecture
├── Core.Traits (behaviour definitions)
├── Adapter.Registry (runtime registration)
├── Operation.Coordinator (multi-adapter)
└── Migration.Engine (data movement)
```

**Adapter Capabilities**:
- **CRUD**: Basic operations
- **Query**: Complex queries
- **Stream**: Large dataset handling
- **Transaction**: ACID operations

## Data Flow Architecture

### Request Flow

```
User Request → Router → Controller → Service → Storage → Response
                 ↓
      LiveView → PubSub → Real-time Updates
```

### Investigation Pipeline

```
Target Input → Case Creation → Agent Selection → OSINT Collection
     ↓              ↓              ↓              ↓
Report Export ← Analysis ← Data Processing ← Raw Results
```

### Event Flow

```
Event Source → Telemetry → PubSub → Subscribers → Actions
                  ↓           ↓         ↓
              Metrics → Monitoring → Alerting
```

## Scalability Architecture

### Horizontal Scaling

```
Load Balancer
├── App Instance 1 (Node 1)
├── App Instance 2 (Node 2)
└── App Instance N (Node N)
        ↓
Shared Database Cluster
```

### Process Scaling

```elixir
# Per-user processes
Session.Supervisor (DynamicSupervisor)
├── Chat.Session.1 (GenServer)
├── Chat.Session.2 (GenServer)
└── Chat.Session.N (GenServer)

# Per-investigation processes
Investigation.Supervisor
├── Case.Worker.1
├── Case.Worker.2
└── Case.Worker.N
```

### Resource Management

- **Connection Pooling**: Database connections via Ecto
- **HTTP Pools**: External API connections via Finch
- **Backpressure**: GenStage for data processing
- **Rate Limiting**: Per-service and per-user limits

## Security Architecture

### Authentication & Authorization

```
Request → API Auth → Role-Based Access → Resource Access
           ↓              ↓                    ↓
       JWT/API Key → Permissions → Allow/Deny
```

### Data Security

- **Encryption**: At rest and in transit
- **Access Control**: Role-based permissions
- **Audit Logging**: All operations logged
- **Input Validation**: All data validated

### Network Security

- **TLS**: All external communications
- **Firewall**: Network-level protection
- **VPC**: Isolated network environment
- **Monitoring**: Intrusion detection

## Deployment Architecture

### Development Environment

```
Local Machine
├── Elixir/Phoenix (mix phx.server)
├── PostgreSQL (local)
├── Meilisearch (Docker)
└── External APIs (sandbox)
```

### Production Environment

```
Fly.io Platform
├── App Instances (multiple regions)
├── PostgreSQL Cluster (managed)
├── Redis Cluster (caching)
├── CDN (static assets)
└── Load Balancer
```

### CI/CD Pipeline

```
Git Push → GitLab CI → Tests → Build → Deploy → Health Check
             ↓            ↓       ↓       ↓         ↓
        Quality Gates → Docker → Staging → Production
```

## Performance Architecture

### Caching Strategy

```
Request → L1 Cache (ETS) → L2 Cache (Redis) → Database
            ↓                 ↓                ↓
        Sub-ms           <10ms            <100ms
```

### Async Processing

```elixir
# Background jobs
Task.Supervisor
├── OSINT.Collection.Task
├── Report.Generation.Task
└── Data.Export.Task

# Stream processing
GenStage.Pipeline
├── Producer (data source)
├── ProcessorStage (transformation)
└── Consumer (output)
```

### Monitoring & Observability

```
Application → Telemetry → Metrics Collection → Dashboards
                 ↓              ↓                ↓
             Logs → Log Aggregation → Alerting
```

## Technology Stack

### Core Technologies

- **Runtime**: Elixir 1.17 / Erlang OTP 27
- **Framework**: Phoenix 1.7 with LiveView
- **Database**: PostgreSQL 16
- **Search**: Meilisearch
- **Graph**: KuzuDB

### Supporting Technologies

- **Frontend**: TailwindCSS, Alpine.js, Flowbite
- **Containerization**: Docker
- **Deployment**: Fly.io, GitLab CI
- **Monitoring**: Telemetry, Custom dashboards

## Design Patterns

### OTP Patterns

- **GenServer**: Stateful processes
- **Supervisor**: Fault tolerance
- **Task**: Async operations
- **Registry**: Process discovery
- **DynamicSupervisor**: Runtime process creation

### Domain Patterns

- **Behaviour**: Pluggable interfaces
- **Protocol**: Type-based dispatch
- **Adapter**: Storage abstraction
- **Facade**: Unified APIs
- **Observer**: Event handling

### Data Patterns

- **CQRS**: Command-query separation
- **Event Sourcing**: State from events
- **Repository**: Data access abstraction
- **Unit of Work**: Transaction boundaries

## Quality Attributes

### Reliability

- **MTBF**: >99.9% uptime target
- **Recovery**: <5 minute RTO
- **Data**: Zero data loss (RPO = 0)

### Scalability

- **Horizontal**: Linear scaling to 100+ nodes
- **Vertical**: Efficient resource utilization
- **Data**: Petabyte-scale capability

### Performance

- **Latency**: <100ms P95 for web requests
- **Throughput**: >10k requests/second
- **Concurrency**: >10k concurrent users

### Security

- **Authentication**: Multi-factor support
- **Authorization**: Fine-grained permissions
- **Encryption**: AES-256 at rest, TLS 1.3 in transit
- **Compliance**: SOC2, GDPR ready

---

**Related**: [OTP Supervision](otp-supervision.md) | [Storage Architecture](storage-layer.md)