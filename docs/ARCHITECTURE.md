# Prismatic Platform Architecture

**Version**: 2.0.0
**Date**: 2026-01-27
**Status**: Living Document
**Generation**: 18 (Full Autonomy). Run `mix health.score` for current health.

## Overview

Prismatic is a complex Elixir/Phoenix/OTP system implementing an AI-assisted intelligence platform with autonomous operation capabilities. The platform consists of 77 umbrella applications coordinated through sophisticated supervision trees and cross-domain integration patterns. Features 393 AI agents, 202 commands, and achieves 100/100 quality score with 13/13 PERFECT domains.

## System Architecture

### Technology Foundation

- **Runtime**: Elixir 1.19.0-otp-28, Erlang/OTP 28.1
- **Framework**: Phoenix Framework with LiveView
- **Database**: PostgreSQL (primary), Redis (cache), Meilisearch (search), KuzuDB (graph)
- **Scale**: 2.3M lines of code, 12,674 Elixir files, 36,592 total files
- **AI Ecosystem**: 393 agents, 202 commands, 14+ MCP servers
- **Quality**: 100/100 score, 0 warnings, 5,864 test files
- **Deployment**: Fly.io with IPv6 networking

### Application Hierarchy

```
Prismatic Platform (Umbrella) - 77 Applications
├── Tier 1: Critical Core (10 apps)
│   ├── prismatic/                    # Main coordination & supervision
│   ├── prismatic_web/               # Web UI & LiveView dashboards
│   ├── prismatic_storage_core/      # Storage trait system
│   ├── prismatic_agents/            # 393 agent runtime
│   ├── prismatic_mcp/              # Multi-instance coordination
│   ├── prismatic_visitor_intelligence/  # HAWKEYE system
│   ├── prismatic_storage_ecto/     # PostgreSQL persistence
│   ├── prismatic_osint_core/       # OSINT investigation engine
│   ├── prismatic_deduction/        # Logic and reasoning engine
│   └── prismatic_mycelial_nx/      # Neural network integration
├── Tier 2: Business Logic (15 apps)
│   ├── prismatic_ir_pvm/           # Intelligence Reasoning + PVM
│   ├── prismatic_3nl/              # Three-Nested-Loops cognition
│   ├── prismatic_nabla/            # Epistemic reasoning engine
│   ├── prismatic_lean4/            # Formal verification (Lean 4)
│   ├── prismatic_algorithms/       # Algorithm library
│   └── prismatic_osint_*/          # Specialized OSINT (8 apps)
├── Tier 3: Infrastructure (18 apps)
│   └── Storage adapters, telemetry, audit, auth, compliance
└── Tier 4-5: Specialized (34 apps)
    └── Domain-specific, experimental, social media, M&A intelligence
```

## OTP Supervision Architecture

### Main Application Supervisor

**Location**: `apps/prismatic/lib/prismatic/application.ex` (689 lines)

The main supervision tree manages 50+ critical processes with `:one_for_one` strategy:

```elixir
Prismatic.Application (Supervisor)
├── Foundation Layer (CRITICAL - Never restart)
│   ├── Prismatic.Repo                      # PostgreSQL connection pool
│   ├── Phoenix.PubSub (Prismatic.PubSub)   # Event bus (SHARED RESOURCE)
│   └── DNSCluster                          # Service discovery
│
├── Core Services (Permanent restart)
│   ├── Prismatic.FeatureFlagsServer        # ETS-based feature flags (FIRST)
│   ├── Prismatic.Cache.Redis               # Distributed caching
│   ├── Prismatic.NanoPubSub               # High-performance coordination
│   └── Prismatic.ReferenceData.*           # Country/IP metadata
│
├── Business Logic (Restart allowed)
│   ├── Prismatic.OSINT.SourcesInitializer  # 27K+ sources (startup critical)
│   ├── Prismatic.OSINT.*                   # Investigation, rate limiting, circuit breaker
│   ├── Prismatic.AutoCrawler.*             # Evidence-ledger auto-crawler
│   ├── Prismatic.MCP.*                     # 6 MCP coordination services
│   ├── Prismatic.Societies.*               # 4 society runtime services
│   ├── Prismatic.Mycelium.*               # 3 epistemic graph services
│   ├── Prismatic.FormalVerification.*     # Lean4 + Prolog integration
│   └── Prismatic.Consciousness.*           # 6 consciousness purification protocols
│
├── Domain Services (Conditional startup)
│   ├── Prismatic.Runtime.*                # NOT in test environment
│   ├── Prismatic.SEADF.*                  # Disabled in dev/test
│   ├── Prismatic.StreamProcessing.*       # NOT in test environment
│   └── Prismatic.Integration.Trinity.*    # Optional based on trinity_enabled flag
│
└── Operations (Last to start)
    ├── Prismatic.HealthMonitor             # Health checking
    ├── Prismatic.Analytics.*              # Telemetry aggregation
    ├── Prismatic.Issues.*                 # GitLab integration
    └── Prismatic.Enforcement.*            # Quality enforcement
```

**Critical Dependencies**:

1. **FeatureFlags MUST start before everything else** - Controls feature availability
2. **Phoenix.PubSub is SHARED** - Used by web app and main app
3. **Conditional supervisors** - Some only start in production environments
4. **Order matters** - Reference data must load before dependent services

### Web Application Supervisor

**Location**: `apps/prismatic_web/lib/prismatic_web/application.ex` (319 lines)

```elixir
PrismaticWeb.Application (Supervisor)
├── Infrastructure
│   ├── PrismaticWeb.Telemetry              # Metrics collection
│   ├── Shared: PrismaticWeb.Repo           # SAME as Prismatic.Repo
│   ├── PrismaticWeb.Redis                  # Session storage
│   └── {Finch, name: PrismaticWeb.Finch}   # HTTP client for LLM providers
│
├── Authentication & Security
│   ├── PrismaticWeb.Accounts.*             # User cache, token cleanup
│   ├── PrismaticWeb.Auth.TokenBlacklist    # Revoked tokens
│   ├── PrismaticWeb.Security.*             # Rate limiting
│   └── RateLimitStore                      # Rate limit state
│
├── Business Services
│   ├── PrismaticWeb.LLM.*                  # 6 LLM coordination services
│   ├── PrismaticWeb.SyncManager            # Data synchronization
│   ├── PrismaticWeb.CrossDomain.*          # Cross-domain coordination
│   ├── PrismaticWeb.Metrics.*              # 4 metrics engines
│   ├── PrismaticWeb.Analytics.*            # Analytics processing
│   └── PrismaticWeb.Billing.*              # Revenue processing
│
└── Phoenix Endpoint (LAST)
    └── PrismaticWeb.Endpoint               # HTTP server (port 4000)
```

**Critical Notes**:
- **Shared Repo** - Web and main apps use same database connection
- **Endpoint starts LAST** - Services must be ready before accepting HTTP
- **LLM Circuit Breakers** - Prevent cascade failures to external APIs

## Module Boundaries & Data Contracts

### Storage Layer Contracts

**Core Trait**: `PrismaticStorage.Adapter`

```elixir
@callback put(adapter :: atom(), key :: term(), value :: term(), opts :: keyword()) ::
  :ok | {:error, term()}
@callback get(adapter :: atom(), key :: term(), opts :: keyword()) ::
  {:ok, term()} | {:error, :not_found} | {:error, term()}
@callback delete(adapter :: atom(), key :: term(), opts :: keyword()) ::
  :ok | {:error, term()}
@callback health_check(adapter :: atom()) :: :ok | {:error, term()}
```

**Implementations**:
- `PrismaticStorageEts` - In-process memory (sub-millisecond)
- `PrismaticStorageEcto` - PostgreSQL persistence
- `PrismaticStorageRedis` - Distributed cache
- `PrismaticStorageMeilisearch` - Full-text search
- `PrismaticStorageKuzudb` - Graph relationships

### Agent System Contracts

**Agent Behavior**: `Prismatic.Agents.Behaviour`

```elixir
@callback execute_task(task :: map(), context :: map()) ::
  {:ok, result :: map()} | {:error, reason :: term()}
@callback health_check() :: :ok | {:error, term()}
@callback get_capabilities() :: [atom()]
```

**Agent Registry**: 370 agents in `.aiad/agents/` with machine-readable specs:

```yaml
agent-spec:
  id: "storage-core-architect"
  name: "Storage Core Architect"
  authority: "domain-expertise"
  tools: [Read, Write, Edit, Bash, Grep, Glob, Task]
  capabilities: ["storage-design", "adapter-patterns", "performance-optimization"]
```

### MCP Protocol Contracts

**MCP Tool Interface**: JSON-RPC 2.0 over stdio/HTTP

```typescript
interface MCPTool {
  name: string;
  description: string;
  inputSchema: JSONSchema;
}

interface MCPRequest {
  jsonrpc: "2.0";
  id: string | number;
  method: string;
  params: object;
}

interface MCPResponse {
  jsonrpc: "2.0";
  id: string | number;
  result?: object;
  error?: {code: number, message: string, data?: any};
}
```

**Available Tools**: 27 production tools including:
- `read` - File system access
- `edit` - File modification
- `bash` - Shell command execution
- `blackboard.*` - Coordination state management
- `system.*` - Process and environment introspection

## System Invariants & Evolution Control

### Formal Invariant Kernel (FIK) Integration

**Status**: Production Ready (December 2025) | **Implementation**: Complete

The platform implements a **Formal Invariant Kernel** with three validation levels:
- **L0 (Kill-Switch)**: Critical system survival invariants
- **L1 (Block Evolution)**: Compatibility and stability preservation
- **L2 (Log Violation)**: Continuous improvement monitoring

```
┌─────────────────────────────────────────────────────────────┐
│                 FORMAL INVARIANT KERNEL                     │
├─────────────────────────────────────────────────────────────┤
│ L0: KILL_SWITCH     │ L1: BLOCK_EVOLUTION │ L2: LOG_ONLY    │
│ - Reproducibility   │ - Backward Compat   │ - Documentation │
│ - Health Monitoring │ - Test Coverage     │ - Code Style    │
│ - Identity Integrity│ - API Stability     │ - Performance   │
│ - Audit Chain       │ - Security Gates    │ - Metrics       │
├─────────────────────────────────────────────────────────────┤
│              Evolution Rate Controller (ERC)                │
│ λ = max(0.1, 1.0 - (failure_rate * 2.0))                  │
│ Rate bounds: [0.1, 1.0] | Kill-switch integration          │
└─────────────────────────────────────────────────────────────┘
```

### Critical Invariants (L0 - Kill Switch)

1. **Phoenix.PubSub Singleton**: Only one instance across all applications
2. **Repo Connection Pool**: Shared between web and main apps
3. **FeatureFlags First**: Must start before any feature-dependent service
4. **Endpoint Last**: Web endpoint starts only after all services ready
5. **MCP Connection Limit**: Max 50 concurrent connections per instance
6. **OSINT Source Count**: Must load all 27K+ sources at startup
7. **Quality Score**: Must maintain 100/100 across 13 domains
8. **Reproducibility**: `forall (commit, env): build(commit, env) -> artifact DETERMINISTIC`
9. **Health Monitoring**: `exists health_endpoint AND response_time(health_endpoint) < 5000ms`
10. **Identity Integrity**: `system_identity == "prismatic-platform-v7.1.0"`
11. **Audit Chain**: `forall change: exists(audit_record) AND cryptographic_hash(valid)`

### Evolution Blocking Invariants (L1)

- **Backward Compatibility**: `forall old_api_call: new_system.supports(old_api_call) == true`
- **Test Coverage**: `test_coverage >= 80% AND critical_paths == 100%`
- **API Stability**: `breaking_changes == false OR major_version_bump`
- **Security Gates**: `vulnerability_scan == PASS AND secret_scan == PASS`
- **Performance**: `response_time <= baseline * 1.2 AND throughput >= baseline * 0.8`

### Invariant Engine Integration

**Supervision Tree Addition**:
```elixir
# Added to Prismatic.Application
children = [
  # ... existing children ...
  {Prismatic.Evolution.InvariantEngine, []},
  {Prismatic.Evolution.EvolutionRateController, []},
  {Prismatic.Evolution.AIADValidator, []}
]
```

**Runtime Usage**:
```bash
# Check all invariants
mix invariants.check

# Validate AIAD DSL
mix aiad.validate --parse-only

# Evolution request with rate limiting
{:ok, allowed} = Prismatic.Evolution.EvolutionRateController.request_evolution(
  :genetic_improvement,
  %{target: :quality, scope: :localized}
)
```

**Files Implemented**:
- `.aiad/invariants/formal-invariants.json` - JSON schema (16 invariants)
- `.aiad/invariants/invariants.aiad.dsl` - Native DSL format
- `apps/prismatic/lib/prismatic/evolution/invariant_engine.ex` - Validation engine
- `apps/prismatic/lib/prismatic/evolution/evolution_rate_controller.ex` - Rate controller
- `apps/prismatic/lib/prismatic/evolution/aiad_parser.ex` - DSL parser
- `apps/prismatic/lib/prismatic/evolution/aiad_validator.ex` - AIAD interface
- `lib/mix/tasks/invariants.check.ex` - CLI for invariant checking
- `apps/prismatic/lib/mix/tasks/aiad.validate.ex` - AIAD validation task

### Performance Invariants

- **ETS Operations**: < 1ms for in-memory storage
- **PostgreSQL Queries**: < 100ms for simple reads
- **Redis Operations**: < 10ms for cache hits
- **MCP Tool Calls**: < 5 seconds per operation
- **Agent Task Execution**: < 30 seconds per task
- **LiveView Render**: < 100ms for dashboard updates

### Resource Invariants

- **Database Connections**: 15-20 in production pool
- **Memory Usage**: < 2GB per instance under normal load
- **CPU Usage**: < 80% sustained to allow for spikes
- **Disk Usage**: < 10GB for logs and temporary files
- **Network Connections**: < 1000 concurrent connections

## Data Flow Architecture

### Request Processing Flow

```
HTTP Request → Phoenix Endpoint → Router → LiveView/Controller
                     ↓
               Cross-Domain PubSub ← Phoenix.PubSub → Agent Coordination
                     ↓                                      ↓
              Storage Abstraction                    MCP Server
                     ↓                                      ↓
        [ETS|PostgreSQL|Redis|Meilisearch]         External Tools
```

### OSINT Investigation Flow

```
User Request → Investigation LiveView → OSINT Core → Source Registry (27K+)
                                            ↓
                                   Agent Orchestration → Specialized Agents
                                            ↓                    ↓
                               Result Aggregation ← Blackboard Coordination
                                            ↓
                                  LiveView Updates → User Dashboard
```

### MCP Coordination Flow

```
Client Request → MCP Server → Tool Router → [read|edit|bash|blackboard|system]
                     ↓              ↓                         ↓
              Connection Pool → Rate Limiter → Tool Execution Engine
                     ↓              ↓                         ↓
              Response Builder ← Result Validation ← Tool Result
```

## Deployment Architecture

### Production Environment (Fly.io)

```
Internet → Fly.io Load Balancer (IPv6)
              ↓
         Prismatic Instances (2+ regions)
              ↓
    [PostgreSQL Managed] [Redis Managed] [Meilisearch External]
```

### Environment Configuration

**Required Environment Variables** (22+ secrets):
- `DATABASE_URL` - PostgreSQL connection string
- `REDIS_URL` - Redis connection string
- `MEILISEARCH_URL` - Search service endpoint
- `SECRET_KEY_BASE` - Phoenix session encryption
- `MCP_TOKEN` - Inter-instance coordination
- `OPENAI_API_KEY` - LLM provider access
- Various service API keys for OSINT sources

### Service Dependencies

**External Services**:
- PostgreSQL (managed database)
- Redis (managed cache)
- Meilisearch (search service)
- MaxMind GeoIP2 (visitor intelligence)
- IP-API.com (IP enrichment)
- 50+ OSINT provider APIs

**Network Requirements**:
- IPv6 networking (Fly.io requirement)
- TLS 1.2+ for external APIs
- WebSocket support for LiveView
- JSON-RPC 2.0 for MCP protocol

## Security Architecture

### Authentication Flow

```
User Login → Phoenix Auth → Token Generation → Session Storage (Redis)
                ↓                    ↓                    ↓
         Rate Limiting → Token Blacklist → User Cache (ETS)
```

### Authorization Model

- **Role-based access control** via `PrismaticWeb.Auth`
- **Feature flag authorization** via `Prismatic.FeatureFlags`
- **API rate limiting** via `PrismaticWeb.Security.AuthRateLimiter`
- **Token blacklisting** for revoked sessions

### Security Boundaries

1. **Web Layer**: Phoenix auth, CSRF protection, rate limiting
2. **Application Layer**: Feature flags, user permissions
3. **Storage Layer**: Connection pooling, query validation
4. **External APIs**: Circuit breakers, timeout enforcement

## Monitoring & Observability

### Telemetry Events

**Phoenix Application**:
```elixir
[:phoenix, :endpoint, :start | :stop]
[:phoenix, :router_dispatch, :start | :stop]
[:phoenix, :live_view, :mount | :handle_event]
```

**Storage Operations**:
```elixir
[:prismatic_storage, :adapter, :operation, :start | :stop]
[:prismatic_storage, :health_check, :complete]
```

**Agent Execution**:
```elixir
[:prismatic, :agent, :task, :start | :stop | :exception]
[:prismatic, :agent, :coordination, :broadcast]
```

**MCP Protocol**:
```elixir
[:prismatic_mcp, :request, :start | :stop | :exception]
[:prismatic_mcp, :tool, :execution, :complete]
```

### Health Monitoring

**Health Endpoints**:
- `/health` - Basic application health
- `/health/deep` - Full dependency health check
- `/health/storage` - Storage adapter health
- `/health/agents` - Agent system health

**Monitoring Integration**:
- Telemetry → `PrismaticWeb.Telemetry` → External monitoring
- Custom metrics via `PrismaticWeb.Metrics.*`
- Error tracking via Phoenix error handling

## Development Architecture

### Development Environment Setup

1. **Prerequisites**: Elixir 1.19+, PostgreSQL 15+, Redis 6+, Node.js 20+
2. **Bootstrap**: `./scripts/bootstrap_osint_tools.sh` (OSINT initialization)
3. **Quality Setup**: `./scripts/battle-pack.sh` (quality enforcement)
4. **Database**: `mix ecto.setup` (schema + migrations + seeds)
5. **Dependencies**: `mix deps.get && cd assets && npm install`
6. **Start**: `mix phx.server` (development mode)

### Testing Architecture

**Test Categories**:
- **Unit Tests**: Individual module testing
- **Integration Tests**: Cross-app coordination (121 tests)
- **Contract Tests**: Storage adapter compliance
- **E2E Tests**: LiveView user flows
- **Property Tests**: Invariant validation

**Quality Gates**:
- **Compilation**: Zero warnings enforced
- **Credo**: All checks must pass
- **Dialyzer**: Type checking validation
- **Coverage**: Comprehensive test coverage
- **Quality Score**: Must maintain 100/100

### AIAD Integration

**Agent Development**: 370 agents with machine-readable specifications
**Command Registry**: 186 slash commands for complex operations
**Indexing**: `.aiad/bin/aiad index` for auto-discovery
**Coordination**: `/orchestrate` command for multi-agent missions

---

## Architectural Decision Records

See `docs/DECISIONS/` for formal ADRs documenting major architectural choices.

## Related Documents

- `docs/OPERATIONS.md` - Production operations guide
- `docs/ONBOARDING.md` - New developer onboarding
- `docs/FAILURE_MODES.md` - Common failures and recovery
- `.claude/AGENT_REGISTRY.md` - Complete agent catalog
- `.claude/COMMAND_REGISTRY.md` - Command reference

---

**Document Status**: LIVING DOCUMENT - Updated with each major architectural change
**Next Review**: 2025-01-28
**Maintainer**: Platform Architecture Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
