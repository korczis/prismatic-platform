# Prismatic Platform - OTP Supervision Tree Architecture

**Version**: 2.0.0
**Last Updated**: 2025-01-28
**Status**: Production-Ready

## Overview

The Prismatic Platform uses a **hierarchical supervision tree architecture** designed for optimal fault isolation, proper dependency management, and improved system resilience. The architecture reduces the blast radius from process failures and ensures that failures in one domain don't cascade to unrelated components.

## Architecture Diagram

```
Prismatic.Supervisor (:rest_for_one)
│
├── Prismatic.Supervisors.InfrastructureSupervisor (:rest_for_one)
│   ├── Prismatic.Repo
│   ├── DNSCluster
│   ├── Req.Finch (conditional)
│   ├── Phoenix.PubSub (conditional)
│   ├── Prismatic.FeatureFlagsServer
│   ├── Prismatic.Cache.Redis (non-test)
│   ├── Prismatic.NanoPubSub
│   ├── Prismatic.ReferenceData.Cache
│   └── Prismatic.ReferenceData.Loader
│
├── Prismatic.Supervisors.MCPSupervisor (:one_for_one)
│   ├── Prismatic.MCP.RateLimiter
│   ├── Prismatic.LLM.ProviderProfiles
│   ├── Prismatic.MCP.ConnectionPool
│   ├── Prismatic.MCP.Exec.Server
│   ├── Prismatic.MCP.Introspection
│   ├── :sse_connections_registry
│   ├── Prismatic.MCP.Events.SSESupervisor
│   ├── Prismatic.MCP.Session
│   └── Durable Executor Workers (non-test)
│
├── Prismatic.Supervisors.OSINTSupervisor (:one_for_one)
│   ├── Prismatic.OSINT.SourcesInitializer
│   ├── Prismatic.OSINT.InvestigationOrchestrator
│   ├── PrismaticOsintCore.Infrastructure.RateLimiter (facade: Prismatic.OSINT.RateLimiter)
│   ├── Prismatic.OSINT.CircuitBreaker
│   ├── Prismatic.CzechCrawler.RateLimiter
│   ├── Prismatic.AutoCrawler.Planner
│   ├── Prismatic.AutoCrawler.EvidenceLedger
│   ├── Prismatic.AutoCrawler.FetchSupervisor
│   ├── Prismatic.DataSources.Registry
│   └── Prismatic.Crawler.Worker
│
├── Prismatic.Supervisors.ConsciousnessSupervisor (:rest_for_one)
│   ├── Prismatic.Consciousness.EntropyDampening
│   ├── Prismatic.Consciousness.EpistemicIsolation
│   ├── Prismatic.Consciousness.ModalitySandboxing
│   ├── Prismatic.Consciousness.RecursionGuards
│   ├── Prismatic.Consciousness.MCPDecoupling
│   ├── Prismatic.Consciousness.PurificationCoordinator
│   ├── Prismatic.Mycelium.EpistemicGraph.CoherenceLoop
│   ├── Prismatic.Mycelium.EpistemicGraph.TemporalDecay
│   ├── Prismatic.Mycelium.StartupValidator
│   ├── Prismatic.Mycelium.MCPCoordinator
│   ├── Prismatic.FormalVerification.Supervisor
│   ├── Prismatic.SafetyTheorems.TheoremValidator
│   ├── Prismatic.Consciousness.MultiDimensional
│   └── Prismatic.Mycelium.Supervisor
│
├── Prismatic.Supervisors.RuntimeSupervisor (:one_for_one)
│   ├── Task.Supervisor
│   ├── Prismatic.PubSub.Bridge
│   ├── PrismaticAgents.Orchestrator
│   ├── Prismatic.Agents.Mendel
│   ├── Prismatic.Orchestration.UnifiedOrchestrator
│   ├── Prismatic.SocietyRegistry
│   ├── Prismatic.StackMode.Registry
│   ├── Prismatic.AgentRegistry
│   ├── Prismatic.StackMode.Supervisor
│   ├── Prismatic.CrossDomain.Supervisor
│   ├── Prismatic.Investigations.Supervisor
│   ├── Prismatic.VisitorIntelligence.Supervisor
│   ├── Prismatic.SessionContext.Store
│   ├── Orchestration ETS Storage Tasks
│   ├── Prismatic.Societies.RepairQueue
│   ├── Prismatic.Societies.RepairSociety
│   ├── :society_registry
│   ├── Prismatic.Societies.Runtime.SocietySupervisor
│   ├── Prismatic.Societies.Runtime.Router
│   ├── Prismatic.Agents.Registry
│   ├── Prismatic.Agents.Supervisor
│   ├── Prismatic.Runtime.Coordinator (non-test)
│   └── Prismatic.Runtime.ReplayManager (non-test)
│
└── Prismatic.Supervisors.ApplicationSupervisor (:one_for_one)
    ├── Prismatic.ApplicationRegistry
    ├── Prismatic.HealthMonitor
    ├── Prismatic.Search.EventHandler
    ├── Prismatic.Analytics.TelemetryAggregator
    ├── Prismatic.PromptEngine.Registry
    ├── Prismatic.PromptEngine.ResultStore
    ├── Prismatic.Social.Loaders.LoadersSupervisor
    ├── Prismatic.IntelligenceSupervisor
    ├── Prismatic.Issues.Tracker
    ├── Prismatic.Issues.CommitLinker
    ├── Prismatic.Issues.AutoSync
    ├── Prismatic.ADR.Orchestrator
    ├── Prismatic.Core.SelfTestAdapter
    ├── Prismatic.Audio.Supervisor
    ├── PrismaticWeb.LLM.ChatRegistry
    ├── Prismatic.Production.Supervisor
    ├── Prismatic.Storage.Supervisor
    ├── Prismatic.EvoStats.Supervisor
    ├── Prismatic.Database.ConnectionPoolOptimizer
    ├── Prismatic.Database.QueryCache
    ├── Prismatic.Cache.Intelligence
    ├── Prismatic.Database.PerformanceMonitor
    ├── Prompt System (non-test)
    ├── Prismatic.Healing.WarningSupervisor (non-test)
    ├── Prismatic.StreamProcessing.Supervisor (non-test)
    ├── Societies (non-test)
    ├── Prismatic.Enforcement.Supervisor
    ├── Prismatic.Integration.TrinitySupervisor (conditional)
    └── Prismatic.SEADF.Application (conditional)
```

## Supervision Strategies

### Main Supervisor (`:rest_for_one`)

The main `Prismatic.Supervisor` uses `:rest_for_one` strategy. This means:

- If Infrastructure fails, ALL subsequent domain supervisors restart
- Ensures proper initialization order is maintained
- Infrastructure is the foundation - if it fails, everything needs to restart

### Domain Supervisors

| Supervisor | Strategy | Rationale |
|------------|----------|-----------|
| **InfrastructureSupervisor** | `:rest_for_one` | Repo must start before PubSub; FeatureFlags before consumers |
| **MCPSupervisor** | `:one_for_one` | MCP components are independent; rate limiter failure shouldn't affect connection pool |
| **OSINTSupervisor** | `:one_for_one` | OSINT sources independent of crawlers; crawler failure shouldn't affect source loading |
| **ConsciousnessSupervisor** | `:rest_for_one` | Purification protocols have dependencies; safety validators depend on formal verification |
| **RuntimeSupervisor** | `:one_for_one` | Runtime components independent; agent failures shouldn't affect orchestration |
| **ApplicationSupervisor** | `:one_for_one` | Application services independent; registry failures shouldn't affect analytics |

## Benefits

### 1. Reduced Blast Radius

With the old flat structure (80+ direct children), a single process crash could potentially affect many unrelated processes. With hierarchical supervision:

- **MCP crash** → Only MCP domain affected
- **OSINT crash** → Only OSINT domain affected
- **Consciousness crash** → Only consciousness domain affected

### 2. Proper Fault Isolation

Failures are contained within their domain:

```
Before: Process A crashes → 80+ siblings potentially affected
After:  Process A crashes → Only sibling processes in same domain affected
```

### 3. Clear Dependency Management

The hierarchy makes dependencies explicit:

1. **Infrastructure** must start first (database, PubSub, feature flags)
2. **MCP** depends on Infrastructure (Finch, PubSub)
3. **OSINT** depends on Infrastructure (Repo, Meilisearch)
4. **Consciousness** depends on Infrastructure and MCP
5. **Runtime** depends on all previous layers
6. **Application** is the top-level business logic

### 4. Improved Resilience

- Domain supervisors can restart independently
- Infrastructure problems trigger appropriate cascading restarts
- Business logic failures don't affect core infrastructure

### 5. Better Observability

Each domain supervisor provides health checks:

```elixir
{:ok, health} = Prismatic.Supervisors.MCPSupervisor.health_check()
# => %{status: :healthy, running: 8, total: 8, components: [...]}

{:ok, health} = Prismatic.Application.domain_health()
# => %{overall: :healthy, domains: %{infrastructure: :healthy, mcp: :healthy, ...}}
```

## API

### Health Checks

```elixir
# Check all domain supervisors
{:ok, health} = Prismatic.Application.domain_health()
# => %{
#   overall: :healthy,
#   domains: %{
#     infrastructure: :healthy,
#     mcp: :healthy,
#     osint: :healthy,
#     consciousness: :healthy,
#     runtime: :healthy,
#     application: :healthy
#   },
#   healthy: 6,
#   total: 6
# }

# Check specific domain
{:ok, health} = Prismatic.Supervisors.MCPSupervisor.health_check()
{:ok, health} = Prismatic.Supervisors.OSINTSupervisor.health_check()
{:ok, health} = Prismatic.Supervisors.ConsciousnessSupervisor.health_check()
{:ok, health} = Prismatic.Supervisors.RuntimeSupervisor.health_check()
{:ok, health} = Prismatic.Supervisors.ApplicationSupervisor.health_check()
```

### Supervision Tree Structure

```elixir
tree = Prismatic.Application.supervision_tree()
# => %{
#   name: Prismatic.Supervisor,
#   strategy: :rest_for_one,
#   children: [
#     %{name: Prismatic.Supervisors.InfrastructureSupervisor, ...},
#     %{name: Prismatic.Supervisors.MCPSupervisor, ...},
#     ...
#   ]
# }
```

## Operation Modes

The application supports three operation modes:

### 1. Full Mode (default)

All 6 domain supervisors with full functionality.

```bash
export PRISMATIC_MODE=full  # or don't set it
```

### 2. Dashboard Mode

Minimal components for dashboard-only operation.

```elixir
config :prismatic, dashboard_mode: true
```

### 3. HAWKEYE Mode

Visitor Intelligence subsystem isolation.

```bash
export PRISMATIC_MODE=hawkeye
```

## Migration from Flat Structure

### Before (v1.x)

```elixir
# 80+ direct children, all :one_for_one
children = [
  Prismatic.Repo,
  DNSCluster,
  Phoenix.PubSub,
  Prismatic.FeatureFlagsServer,
  Prismatic.Cache.Redis,
  Prismatic.MCP.RateLimiter,
  # ... 75+ more children
]

Supervisor.start_link(children, strategy: :one_for_one)
```

### After (v2.x)

```elixir
# 6 domain supervisors, :rest_for_one for proper dependency management
children = [
  {Prismatic.Supervisors.InfrastructureSupervisor, [env: env]},
  {Prismatic.Supervisors.MCPSupervisor, [env: env]},
  {Prismatic.Supervisors.OSINTSupervisor, [env: env]},
  {Prismatic.Supervisors.ConsciousnessSupervisor, [env: env]},
  {Prismatic.Supervisors.RuntimeSupervisor, [env: env]},
  {Prismatic.Supervisors.ApplicationSupervisor, [env: env]}
]

Supervisor.start_link(children, strategy: :rest_for_one)
```

## Testing

The test suite verifies:

1. All domain supervisors start correctly
2. Health checks return accurate status
3. Fault tolerance within domains (process crash -> restart)
4. Fault isolation between domains (process crash in MCP doesn't affect OSINT)
5. Proper child counts for each domain

Run tests:

```bash
mix test apps/prismatic/test/prismatic/application_test.exs
```

## Files Changed

### New Files

- `lib/prismatic/supervisors/infrastructure_supervisor.ex`
- `lib/prismatic/supervisors/mcp_supervisor.ex`
- `lib/prismatic/supervisors/osint_supervisor.ex`
- `lib/prismatic/supervisors/consciousness_supervisor.ex`
- `lib/prismatic/supervisors/runtime_supervisor.ex`
- `lib/prismatic/supervisors/application_supervisor.ex`

### Modified Files

- `lib/prismatic/application.ex` - Refactored to use hierarchical supervisors

## References

- [Elixir Supervisor Docs](https://hexdocs.pm/elixir/Supervisor.html)
- [OTP Supervision Design Principles](https://www.erlang.org/doc/design_principles/sup_princ.html)
- [Fault Tolerant Elixir](https://learnyousomeerlang.com/supervisors)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
