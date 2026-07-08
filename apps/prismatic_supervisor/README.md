# PrismaticSupervisor — Kompoziční supervisorní framework (Compositional Supervision Framework)

## 🇨🇿 Manažerské shrnutí

Tato aplikace poskytuje pokročilý supervisorní framework pro Prismatic Platform — abstrakci nad standardním OTP Supervisor, která zajišťuje dependency-aware startup ordering přes topological sort, doménové grupování aplikací (core, storage, web, AI, atd.), pravidelný health monitoring, a pluggable registry backend (ETS pro vývoj, Horde pro distribuovanou produkci) napříč 100+ umbrella aplikacemi.

V praxi: napříč 92 umbrella aplikacemi platforma startuje aplikace v správném pořadí (žádné race conditions na missing dependencies), monitoruje jejich zdraví v 30s intervalu, a v případě výpadku Tier 1/Tier 2 kritické služby okamžitě alertuje. Platform health score je vážený průměr (Tier 1 50%, Tier 2 35%, Tier 3 15%) a slouží jako deployment gate — žádný deploy s health score pod 0.85.

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)]()

Dependency-aware startup orchestration with domain-based supervision, pluggable registry backends (ETS/Horde), auto-discovery across umbrella apps, and comprehensive health monitoring.

## Navigation

- **[<- Apps Overview](../README.md)** - All applications
- **[<- Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Overview

`prismatic_supervisor` solves the orchestration challenge of starting 106 umbrella apps with complex interdependencies. It uses Kahn's algorithm for topological sorting, classifies apps into 8 domain categories, and starts them in dependency-safe order with `rest_for_one` strategy ensuring cascading restarts when a foundation app crashes.

### Key Design Decisions

- **rest_for_one Strategy** - If a domain crashes, all domains that started after it restart (dependency safety)
- **Pluggable Backends** - ETS for development, Horde for distributed production clusters
- **8 Domain Classifications** - storage, web, intelligence, ai, security, compliance, infrastructure, utility
- **Auto-Discovery** - Scans all umbrella apps at boot, classifies by module naming patterns

## Key Features

- **Dependency Resolution** - Kahn's algorithm topological sort with cycle detection
- **Domain Supervisors** - Per-domain supervision with independent restart policies
- **Auto-Discovery** - Scans umbrella apps, classifies into domains, builds dependency graph
- **Health Monitoring** - GenServer tracking app health with periodic checks
- **App Registry** - Pluggable backend (ETS dev / Horde prod) for app metadata
- **Mix Tasks** - `mix supervisor`, `mix supervisor.discover`, `mix supervisor deps --cycles`

## Architecture

### Supervision Tree

```
PrismaticSupervisor (rest_for_one)
+-- AppRegistry (GenServer, pluggable ETS/Horde backend)
+-- DependencyResolver (compile-time topological sort)
+-- DomainSupervisor[:storage] (one_for_one)
+-- DomainSupervisor[:web] (one_for_one)
+-- DomainSupervisor[:intelligence] (one_for_one)
+-- DomainSupervisor[:ai] (one_for_one)
+-- DomainSupervisor[:security] (one_for_one)
+-- DomainSupervisor[:compliance] (one_for_one)
+-- DomainSupervisor[:infrastructure] (one_for_one)
+-- DomainSupervisor[:utility] (one_for_one)
+-- HealthMonitor (GenServer, periodic checks)
```

### Module Map

| Module | Purpose |
|--------|---------|
| `PrismaticSupervisor` | Public facade - `start/0`, `status/0`, `health/0` |
| `PrismaticSupervisor.DependencyResolver` | Kahn's algorithm topological sort with cycle detection |
| `PrismaticSupervisor.DomainSupervisor` | Per-domain supervisor with configurable strategy |
| `PrismaticSupervisor.HealthMonitor` | GenServer for periodic health checks |
| `PrismaticSupervisor.AppRegistry` | App metadata registry with pluggable backends |
| `PrismaticSupervisor.Registry.Behaviour` | Backend trait for ETS/Horde |
| `PrismaticSupervisor.Registry.ETS` | ETS backend (development) |
| `PrismaticSupervisor.Registry.Horde` | Horde backend (production, distributed) |
| `PrismaticSupervisor.AutoDiscovery` | Umbrella app scanner and domain classifier |

### Domain Classification

| Domain | Pattern | Example Apps |
|--------|---------|-------------|
| `:storage` | `prismatic_storage_*` | storage_core, storage_ets, storage_ecto |
| `:web` | `prismatic_web`, `*_web` | prismatic_web, prismatic_perimeter_web |
| `:intelligence` | `prismatic_osint_*` | osint_core, osint_sources, osint_monitoring |
| `:ai` | `prismatic_ai_*`, `app_ai_*` | ai_alignment_core, app_ai_value_align |
| `:security` | `prismatic_security_*` | prismatic_auth, prismatic_safety |
| `:compliance` | `prismatic_compliance*` | prismatic_compliance |
| `:infrastructure` | `prismatic_telemetry*` | prismatic_telemetry, prismatic_mcp |
| `:utility` | _(default)_ | prismatic_core, prismatic_agents |

## Quick Start

```bash
mix deps.get && mix compile
mix test apps/prismatic_supervisor/test
mix supervisor                     # Show startup order
mix supervisor.discover            # Auto-discover apps
mix supervisor deps --cycles       # Check for dependency cycles
```

```elixir
# Start supervision
{:ok, pid} = PrismaticSupervisor.start_link([])

# Check status
PrismaticSupervisor.status()
# => %{domains: 8, apps: 106, healthy: 104, degraded: 2}

# Health check
PrismaticSupervisor.health()
# => %{overall: :healthy, domains: %{storage: :healthy, web: :healthy, ...}}
```

## Cross-References

### Related Apps

| App | Relationship |
|-----|-------------|
| [prismatic_core](../prismatic_core/README.md) | Direct dependency - core platform primitives |
| [prismatic_web](../prismatic_web/README.md) | Supervised web interface in `:web` domain |
| [prismatic_agents](../prismatic_agents/README.md) | Agent runtime supervised under `:ai` domain |
| [prismatic_storage_core](../prismatic_storage_core/README.md) | Storage adapters supervised under `:storage` domain |

### Glossary

| Term | Definition |
|------|-----------|
| [GenServer](../../sites/promo/content/glossary/genserver.md) | OTP generic server - AppRegistry, HealthMonitor are GenServers |
| [Supervisor](../../sites/promo/content/glossary/supervisor.md) | OTP supervision trees - core abstraction this app implements |
| [OTP](../../sites/promo/content/glossary/otp.md) | Open Telecom Platform - foundation for fault-tolerant design |
| [BEAM](../../sites/promo/content/glossary/beam.md) | Erlang virtual machine powering process isolation |
| [Application](../../sites/promo/content/glossary/application.md) | OTP application behaviour used for startup |
| [ETS](../../sites/promo/content/glossary/ets.md) | Erlang Term Storage - default registry backend |
| [Behaviour](../../sites/promo/content/glossary/behaviour.md) | Elixir behaviour trait for pluggable registry backends |

### Academy Courses

| Course | Relevance |
|--------|----------|
| [OTP Fundamentals](../../sites/promo/content/academy/otp-fundamentals.md) | Supervision trees, GenServers, and application lifecycle |
| [Development Workflow](../../sites/promo/content/academy/development-workflow.md) | Platform development patterns and tooling |
| [Quality Standards](../../sites/promo/content/academy/quality-standards.md) | Quality gates enforced by this supervision system |

### Lab Experiments

| Lab | Description |
|-----|-------------|
| [Architecture Validation](../../sites/promo/content/lab/architecture-validation.md) | Validating supervision tree design and dependency graphs |
| [Multi-Agent Coordination](../../sites/promo/content/lab/multi-agent-coordination.md) | Agent coordination depends on domain supervision |
| [Session Lifecycle](../../sites/promo/content/lab/session-lifecycle.md) | Session management interacts with health monitoring |

### AIAD Resources

| Resource | Type | Description |
|----------|------|-------------|
| [Elixir Architect](../../.aiad/agents/elixir-architect.agent.md) | Agent | Enforces OTP best practices in supervision design |
| [Elixir Best Practices](../../.aiad/policies/elixir-best-practices.policy.md) | Policy | Mandatory policy for all Elixir code |
| [NM/ND Doctrine](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md) | Doctrine | Zero-tolerance quality enforcement |

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

[GHL License](../../docs/ghl/README.md)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_core`](../prismatic_core/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_health`](../prismatic_health/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Mix.Tasks.Supervisor.Tier2`
- `PrismaticSupervisor`
- `PrismaticSupervisor.AppRegistry`
- `PrismaticSupervisor.Application`
- `PrismaticSupervisor.AutoDiscovery`
- `PrismaticSupervisor.DependencyResolver`
- `PrismaticSupervisor.DomainSupervisor`
- `PrismaticSupervisor.HealthMonitor`
- `PrismaticSupervisor.PlatformCoordinator`
- `PrismaticSupervisor.Registry.Behaviour`
- `PrismaticSupervisor.Registry.ETS`
- `PrismaticSupervisor.Tier2HealthChecks`
<!-- /RDME:MODULE-INDEX -->
