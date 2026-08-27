---
name: supervisor-ops
description: Inspect and manage OTP supervision via PrismaticSupervisor - domain grouping, dependency-aware startup, Tier-2 health monitoring across the 90+ umbrella apps. Use when a supervision tree, app startup order, or domain-health question comes up.
argument-hint: [status | domains | tier2 status|register|test|breakdown|score]
---

# /supervisor-ops — OTP Supervision Management

Compositional supervision for the Prismatic Platform umbrella via `PrismaticSupervisor`
(`apps/prismatic_supervisor/`): dependency-aware startup, domain-based grouping, and
periodic health monitoring across 90+ umbrella apps.

## Architecture

```
PrismaticSupervisor (Facade)
├── AppRegistry (GenServer + ETS backend)
│   └── Registry.Behaviour -> Registry.ETS   (only backend implemented today)
├── DomainSupervisor (GenServer)
│   └── Domain.{core,storage,web,...} (Supervisors)
├── HealthMonitor (GenServer, periodic checks)
├── DependencyResolver (pure functions, topological sort)
├── AutoDiscovery (pure functions, app scanning)
└── PlatformCoordinator
```

The registry backend is pluggable by design (`Registry.Behaviour`), but only
`PrismaticSupervisor.Registry.ETS` ships today — there is no distributed backend in the
tree yet, so don't assume one is configured.

## Programmatic API

```elixir
PrismaticSupervisor.status()          # apps_registered, per-domain state, health_summary
PrismaticSupervisor.list_domains()
PrismaticSupervisor.health()
PrismaticSupervisor.get_domain(:storage)
```

```elixir
# config/config.exs
config :prismatic_supervisor,
  registry_backend: PrismaticSupervisor.Registry.ETS,
  health_check_interval: 30_000,
  apps_directory: "apps"
```

## Tier-2 health monitoring (real Mix task)

The only shipped supervisor Mix task is `mix supervisor.tier2`
(`apps/prismatic_supervisor/lib/mix/tasks/supervisor/tier2.ex`):

```bash
mix supervisor.tier2 status       # current Tier-2 health status
mix supervisor.tier2 register     # register all Tier-2 health checks
mix supervisor.tier2 test         # exercise the registered checks
mix supervisor.tier2 breakdown    # detailed status by category
mix supervisor.tier2 score        # platform health score from the supervision layer
```

Tier-2 covers critical intelligence/OSINT apps (`prismatic_osint_core`,
`prismatic_osint_sources`, `prismatic_osint_monitoring`, `prismatic_osint_czech_legal`,
`prismatic_osint_business_financial`, `prismatic_osint_network`,
`prismatic_osint_social_media`, `prismatic_osint_eu_institutions`) plus feature apps
including `prismatic_perimeter`.

There is no bare `mix supervisor` or `mix supervisor.discover` task in the tree — use
the programmatic API (`PrismaticSupervisor.status/0`, `.list_domains/0`) via
`mix run -e` or an IEx session for anything `supervisor.tier2` doesn't cover.

## Dependency graph and cycle detection

`PrismaticSupervisor.DependencyResolver` does topological sort over the app graph as
pure functions — there's no dedicated CLI wrapper for it yet. Reach it via IEx:

```elixir
iex> alias PrismaticSupervisor.{AutoDiscovery, DependencyResolver}
iex> {:ok, graph} = AutoDiscovery.build_graph()
iex> DependencyResolver.startup_order(graph)     # {:ok, [atom()]}
iex> DependencyResolver.detect_cycles(graph)      # :no_cycles | {:cycles, [[atom()]]}
```

## Key paths

- App: `apps/prismatic_supervisor/` (facade + `AppRegistry`, `DomainSupervisor`,
  `HealthMonitor`, `DependencyResolver`, `AutoDiscovery`, `PlatformCoordinator`,
  `Tier2HealthChecks`)
- Registry backend: `apps/prismatic_supervisor/lib/prismatic_supervisor/registry/ets.ex`
- Config: `config/config.exs` (`registry_backend`, `health_check_interval`, `apps_directory`)

## Rules

- Check `mix supervisor.tier2 status` before assuming a domain outage is code, not
  supervision configuration.
- Don't invent CLI subcommands — if `tier2` doesn't cover it, use the programmatic API.
- Cross-reference with the `health` skill for HTTP-level and log-based diagnosis once
  supervision-tree state looks healthy but the symptom persists.
