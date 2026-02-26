# CLAUDE.md - PrismaticSupervisor

## Overview

Compositional supervision system for the Prismatic Platform umbrella. Provides dependency-aware startup ordering via topological sort, domain-based application grouping, periodic health monitoring, and pluggable registry backends (ETS for dev, Horde for distributed prod) across 100+ umbrella applications.

**Status**: Active
**Architecture**: Elixir/OTP (GenServer registry + DynamicSupervisor domains + Horde-ready)

## Key Modules

- `PrismaticSupervisor` - Public facade (status, health, domains, discovery, startup order, platform health scores)
- `PrismaticSupervisor.AppRegistry` - Application registry with ETS/Horde backend via `Registry.Behaviour`
- `PrismaticSupervisor.DomainSupervisor` - Domain-based grouping (core, storage, web, ai, etc.)
- `PrismaticSupervisor.DependencyResolver` - Topological sort, cycle detection (pure functions)
- `PrismaticSupervisor.AutoDiscovery` - Umbrella app scanning and domain classification
- `PrismaticSupervisor.HealthMonitor` - Periodic health checks across all registered apps
- `PrismaticSupervisor.PlatformCoordinator` - Orchestrates tiered health monitoring and platform scoring
- `PrismaticSupervisor.Tier2HealthChecks` - Specialized health checks for 22 Tier 2 critical services

## Mix Tasks

```bash
mix supervisor                # Platform status
mix supervisor.discover      # Discover all umbrella apps
mix supervisor deps --cycles # Detect dependency cycles

# Tier 2 Health Monitoring
mix supervisor.tier2 status     # Show Tier 2 health status
mix supervisor.tier2 register   # Register all Tier 2 health checks
mix supervisor.tier2 test       # Test Tier 2 health checks
mix supervisor.tier2 breakdown  # Detailed breakdown by category
mix supervisor.tier2 score      # Platform health score
```

## Configuration

```elixir
config :prismatic_supervisor,
  registry_backend: PrismaticSupervisor.Registry.ETS,  # or Registry.Horde
  health_check_interval: 30_000,
  apps_directory: "apps"
```

## Tier 2 Health Monitoring

Comprehensive health monitoring for 22 critical Tier 2 applications across three categories:

### Intelligence & OSINT (8 apps)
- prismatic_osint_core, prismatic_osint_sources, prismatic_osint_monitoring
- prismatic_osint_czech_legal, prismatic_osint_business_financial
- prismatic_osint_network, prismatic_osint_social_media, prismatic_osint_eu_institutions

### Feature Applications (6 apps)
- prismatic_perimeter, prismatic_perimeter_web, prismatic_hawkeye
- prismatic_hawkeye_web, prismatic_competitive_intelligence, prismatic_visitor_intelligence

### Platform Services (8 apps)
- prismatic_agents, prismatic_claude, prismatic_telemetry
- prismatic_mcp, prismatic_ollama, prismatic_performance, prismatic_tracking, prismatic_audit

### Platform Health Scoring

The system calculates a weighted platform health score:
- **Tier 1** (Core Infrastructure): 50% weight
- **Tier 2** (Critical Services): 35% weight
- **Tier 3** (Supporting Apps): 15% weight

```elixir
# Get comprehensive platform health score
score = PrismaticSupervisor.platform_health_score()
# => %{overall_score: 0.92, tier_scores: %{tier1: 0.95, tier2: 0.89}, ...}

# Get tier breakdown
tiers = PrismaticSupervisor.tier_breakdown()
# => %{tier1: [:prismatic, :prismatic_core, ...], tier2: [...]}
```

## Testing

```bash
mix test --app prismatic_supervisor
mix test test/prismatic_supervisor/tier2_health_checks_test.exs
mix test test/prismatic_supervisor/platform_coordinator_test.exs
```

## Related

- [Main Project](../../CLAUDE.md)
- [PrismaticCore](../prismatic_core/CLAUDE.md)
