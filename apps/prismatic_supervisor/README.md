[38;2;248;248;242m# PrismaticSupervisor - Compositional Supervision Framework[0m

[38;2;248;248;242m[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)[0m
[38;2;248;248;242m[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)[0m
[38;2;248;248;242m[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)]()[0m

[38;2;248;248;242mDependency-aware startup orchestration with domain-based supervision, pluggable registry backends (ETS/Horde), auto-discovery across umbrella apps, and comprehensive health monitoring.[0m

[38;2;248;248;242m## Navigation[0m

[38;2;248;248;242m- **[<- Apps Overview](../README.md)** - All applications[0m
[38;2;248;248;242m- **[<- Platform Root](../../README.md)** - Main documentation[0m
[38;2;248;248;242m- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide[0m
[38;2;248;248;242m- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development[0m

[38;2;248;248;242m---[0m

[38;2;248;248;242m## Overview[0m

[38;2;248;248;242m`prismatic_supervisor` solves the orchestration challenge of starting 106 umbrella apps with complex interdependencies. It uses Kahn's algorithm for topological sorting, classifies apps into 8 domain categories, and starts them in dependency-safe order with `rest_for_one` strategy ensuring cascading restarts when a foundation app crashes.[0m

[38;2;248;248;242m### Key Design Decisions[0m

[38;2;248;248;242m- **rest_for_one Strategy** - If a domain crashes, all domains that started after it restart (dependency safety)[0m
[38;2;248;248;242m- **Pluggable Backends** - ETS for development, Horde for distributed production clusters[0m
[38;2;248;248;242m- **8 Domain Classifications** - storage, web, intelligence, ai, security, compliance, infrastructure, utility[0m
[38;2;248;248;242m- **Auto-Discovery** - Scans all umbrella apps at boot, classifies by module naming patterns[0m

[38;2;248;248;242m## Key Features[0m

[38;2;248;248;242m- **Dependency Resolution** - Kahn's algorithm topological sort with cycle detection[0m
[38;2;248;248;242m- **Domain Supervisors** - Per-domain supervision with independent restart policies[0m
[38;2;248;248;242m- **Auto-Discovery** - Scans umbrella apps, classifies into domains, builds dependency graph[0m
[38;2;248;248;242m- **Health Monitoring** - GenServer tracking app health with periodic checks[0m
[38;2;248;248;242m- **App Registry** - Pluggable backend (ETS dev / Horde prod) for app metadata[0m
[38;2;248;248;242m- **Mix Tasks** - `mix supervisor`, `mix supervisor.discover`, `mix supervisor deps --cycles`[0m

[38;2;248;248;242m## Architecture[0m

[38;2;248;248;242m### Supervision Tree[0m

[38;2;248;248;242m```[0m
[38;2;248;248;242mPrismaticSupervisor (rest_for_one)[0m
[38;2;248;248;242m+-- AppRegistry (GenServer, pluggable ETS/Horde backend)[0m
[38;2;248;248;242m+-- DependencyResolver (compile-time topological sort)[0m
[38;2;248;248;242m+-- DomainSupervisor[:storage] (one_for_one)[0m
[38;2;248;248;242m+-- DomainSupervisor[:web] (one_for_one)[0m
[38;2;248;248;242m+-- DomainSupervisor[:intelligence] (one_for_one)[0m
[38;2;248;248;242m+-- DomainSupervisor[:ai] (one_for_one)[0m
[38;2;248;248;242m+-- DomainSupervisor[:security] (one_for_one)[0m
[38;2;248;248;242m+-- DomainSupervisor[:compliance] (one_for_one)[0m
[38;2;248;248;242m+-- DomainSupervisor[:infrastructure] (one_for_one)[0m
[38;2;248;248;242m+-- DomainSupervisor[:utility] (one_for_one)[0m
[38;2;248;248;242m+-- HealthMonitor (GenServer, periodic checks)[0m
[38;2;248;248;242m```[0m

[38;2;248;248;242m### Module Map[0m

[38;2;248;248;242m| Module | Purpose |[0m
[38;2;248;248;242m|--------|---------|[0m
[38;2;248;248;242m| `PrismaticSupervisor` | Public facade - `start/0`, `status/0`, `health/0` |[0m
[38;2;248;248;242m| `PrismaticSupervisor.DependencyResolver` | Kahn's algorithm topological sort with cycle detection |[0m
[38;2;248;248;242m| `PrismaticSupervisor.DomainSupervisor` | Per-domain supervisor with configurable strategy |[0m
[38;2;248;248;242m| `PrismaticSupervisor.HealthMonitor` | GenServer for periodic health checks |[0m
[38;2;248;248;242m| `PrismaticSupervisor.AppRegistry` | App metadata registry with pluggable backends |[0m
[38;2;248;248;242m| `PrismaticSupervisor.Registry.Behaviour` | Backend trait for ETS/Horde |[0m
[38;2;248;248;242m| `PrismaticSupervisor.Registry.ETS` | ETS backend (development) |[0m
[38;2;248;248;242m| `PrismaticSupervisor.Registry.Horde` | Horde backend (production, distributed) |[0m
[38;2;248;248;242m| `PrismaticSupervisor.AutoDiscovery` | Umbrella app scanner and domain classifier |[0m

[38;2;248;248;242m### Domain Classification[0m

[38;2;248;248;242m| Domain | Pattern | Example Apps |[0m
[38;2;248;248;242m|--------|---------|-------------|[0m
[38;2;248;248;242m| `:storage` | `prismatic_storage_*` | storage_core, storage_ets, storage_ecto |[0m
[38;2;248;248;242m| `:web` | `prismatic_web`, `*_web` | prismatic_web, prismatic_perimeter_web |[0m
[38;2;248;248;242m| `:intelligence` | `prismatic_osint_*` | osint_core, osint_sources, osint_monitoring |[0m
[38;2;248;248;242m| `:ai` | `prismatic_ai_*`, `app_ai_*` | ai_alignment_core, app_ai_value_align |[0m
[38;2;248;248;242m| `:security` | `prismatic_security_*` | prismatic_auth, prismatic_safety |[0m
[38;2;248;248;242m| `:compliance` | `prismatic_compliance*` | prismatic_compliance |[0m
[38;2;248;248;242m| `:infrastructure` | `prismatic_telemetry*` | prismatic_telemetry, prismatic_mcp |[0m
[38;2;248;248;242m| `:utility` | _(default)_ | prismatic_core, prismatic_agents |[0m

[38;2;248;248;242m## Quick Start[0m

[38;2;248;248;242m```bash[0m
[38;2;248;248;242mmix deps.get && mix compile[0m
[38;2;248;248;242mmix test apps/prismatic_supervisor/test[0m
[38;2;248;248;242mmix supervisor                     # Show startup order[0m
[38;2;248;248;242mmix supervisor.discover            # Auto-discover apps[0m
[38;2;248;248;242mmix supervisor deps --cycles       # Check for dependency cycles[0m
[38;2;248;248;242m```[0m

[38;2;248;248;242m```elixir[0m
[38;2;248;248;242m# Start supervision[0m
[38;2;248;248;242m{:ok, pid} = PrismaticSupervisor.start_link([])[0m

[38;2;248;248;242m# Check status[0m
[38;2;248;248;242mPrismaticSupervisor.status()[0m
[38;2;248;248;242m# => %{domains: 8, apps: 106, healthy: 104, degraded: 2}[0m

[38;2;248;248;242m# Health check[0m
[38;2;248;248;242mPrismaticSupervisor.health()[0m
[38;2;248;248;242m# => %{overall: :healthy, domains: %{storage: :healthy, web: :healthy, ...}}[0m
[38;2;248;248;242m```[0m

[38;2;248;248;242m## Cross-References[0m

[38;2;248;248;242m### Related Apps[0m

[38;2;248;248;242m| App | Relationship |[0m
[38;2;248;248;242m|-----|-------------|[0m
[38;2;248;248;242m| [prismatic_core](../prismatic_core/README.md) | Direct dependency - core platform primitives |[0m
[38;2;248;248;242m| [prismatic_web](../prismatic_web/README.md) | Supervised web interface in `:web` domain |[0m
[38;2;248;248;242m| [prismatic_agents](../prismatic_agents/README.md) | Agent runtime supervised under `:ai` domain |[0m
[38;2;248;248;242m| [prismatic_storage_core](../prismatic_storage_core/README.md) | Storage adapters supervised under `:storage` domain |[0m

[38;2;248;248;242m### Glossary[0m

[38;2;248;248;242m| Term | Definition |[0m
[38;2;248;248;242m|------|-----------|[0m
[38;2;248;248;242m| [GenServer](../../sites/promo/content/glossary/genserver.md) | OTP generic server - AppRegistry, HealthMonitor are GenServers |[0m
[38;2;248;248;242m| [Supervisor](../../sites/promo/content/glossary/supervisor.md) | OTP supervision trees - core abstraction this app implements |[0m
[38;2;248;248;242m| [OTP](../../sites/promo/content/glossary/otp.md) | Open Telecom Platform - foundation for fault-tolerant design |[0m
[38;2;248;248;242m| [BEAM](../../sites/promo/content/glossary/beam.md) | Erlang virtual machine powering process isolation |[0m
[38;2;248;248;242m| [Application](../../sites/promo/content/glossary/application.md) | OTP application behaviour used for startup |[0m
[38;2;248;248;242m| [ETS](../../sites/promo/content/glossary/ets.md) | Erlang Term Storage - default registry backend |[0m
[38;2;248;248;242m| [Behaviour](../../sites/promo/content/glossary/behaviour.md) | Elixir behaviour trait for pluggable registry backends |[0m

[38;2;248;248;242m### Academy Courses[0m

[38;2;248;248;242m| Course | Relevance |[0m
[38;2;248;248;242m|--------|----------|[0m
[38;2;248;248;242m| [OTP Fundamentals](../../sites/promo/content/academy/otp-fundamentals.md) | Supervision trees, GenServers, and application lifecycle |[0m
[38;2;248;248;242m| [Development Workflow](../../sites/promo/content/academy/development-workflow.md) | Platform development patterns and tooling |[0m
[38;2;248;248;242m| [Quality Standards](../../sites/promo/content/academy/quality-standards.md) | Quality gates enforced by this supervision system |[0m

[38;2;248;248;242m### Lab Experiments[0m

[38;2;248;248;242m| Lab | Description |[0m
[38;2;248;248;242m|-----|-------------|[0m
[38;2;248;248;242m| [Architecture Validation](../../sites/promo/content/lab/architecture-validation.md) | Validating supervision tree design and dependency graphs |[0m
[38;2;248;248;242m| [Multi-Agent Coordination](../../sites/promo/content/lab/multi-agent-coordination.md) | Agent coordination depends on domain supervision |[0m
[38;2;248;248;242m| [Session Lifecycle](../../sites/promo/content/lab/session-lifecycle.md) | Session management interacts with health monitoring |[0m

[38;2;248;248;242m### AIAD Resources[0m

[38;2;248;248;242m| Resource | Type | Description |[0m
[38;2;248;248;242m|----------|------|-------------|[0m
[38;2;248;248;242m| [Elixir Architect](../../.aiad/agents/elixir-architect.agent.md) | Agent | Enforces OTP best practices in supervision design |[0m
[38;2;248;248;242m| [Elixir Best Practices](../../.aiad/policies/elixir-best-practices.policy.md) | Policy | Mandatory policy for all Elixir code |[0m
[38;2;248;248;242m| [NM/ND Doctrine](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md) | Doctrine | Zero-tolerance quality enforcement |[0m

[38;2;248;248;242m---[0m

[38;2;248;248;242m**CONFIDENTIAL AND PROPRIETARY**[0m
[38;2;248;248;242m*Property of Prismatic Platform. Unauthorized distribution prohibited.*[0m

[38;2;248;248;242m[GHL License](../../docs/ghl/README.md)[0m
