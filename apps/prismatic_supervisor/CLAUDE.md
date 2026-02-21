# CLAUDE.md - PrismaticSupervisor

## Overview

Compositional supervision system for the Prismatic Platform umbrella. Provides dependency-aware startup ordering via topological sort, domain-based application grouping, periodic health monitoring, and pluggable registry backends (ETS for dev, Horde for distributed prod) across 100+ umbrella applications.

**Status**: Active
**Architecture**: Elixir/OTP (GenServer registry + DynamicSupervisor domains + Horde-ready)

## Key Modules

- `PrismaticSupervisor` - Public facade (status, health, domains, discovery, startup order)
- `PrismaticSupervisor.AppRegistry` - Application registry with ETS/Horde backend via `Registry.Behaviour`
- `PrismaticSupervisor.DomainSupervisor` - Domain-based grouping (core, storage, web, ai, etc.)
- `PrismaticSupervisor.DependencyResolver` - Topological sort, cycle detection (pure functions)
- `PrismaticSupervisor.AutoDiscovery` - Umbrella app scanning and domain classification
- `PrismaticSupervisor.HealthMonitor` - Periodic health checks across all registered apps

## Mix Tasks

```bash
mix supervisor              # Platform status
mix supervisor.discover     # Discover all umbrella apps
mix supervisor deps --cycles # Detect dependency cycles
```

## Configuration

```elixir
config :prismatic_supervisor,
  registry_backend: PrismaticSupervisor.Registry.ETS,  # or Registry.Horde
  health_check_interval: 30_000,
  apps_directory: "apps"
```

## Testing

```bash
mix test --app prismatic_supervisor
```

## Related

- [Main Project](../../CLAUDE.md)
- [PrismaticCore](../prismatic_core/CLAUDE.md)
