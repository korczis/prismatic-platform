+++
title = "Umbrella Architecture"
weight = 7
[extra]
icon = "cpu"
color = "cyan"
description = "90 modular applications in a single coordinated monorepo"
+++

## Overview

Prismatic Platform is organized as an Elixir umbrella project with 90 applications. This architecture combines the benefits of microservices (modularity, isolation) with monorepo advantages (atomic changes, shared tooling).

## Project Structure

```
prismatic-platform/
├── apps/
│   ├── prismatic/                 # Core coordination
│   ├── prismatic_api/             # REST API gateway
│   ├── prismatic_web/             # LiveView dashboards
│   ├── prismatic_agents/          # Agent runtime
│   ├── prismatic_perimeter/       # EASM module
│   ├── prismatic_storage_core/    # Storage protocols
│   ├── prismatic_storage_ets/     # ETS adapter
│   ├── prismatic_storage_ecto/    # PostgreSQL adapter
│   ├── prismatic_storage_kuzu/    # Graph adapter
│   └── ... (80+ more apps)
├── config/                        # Shared configuration
├── mix.exs                        # Umbrella config
└── rel/                           # Release configuration
```

## Application Categories

| Category | Count | Purpose |
|----------|-------|---------|
| Core | 5 | Coordination, routing, events |
| Storage | 8 | Adapters and protocols |
| Intelligence | 12 | OSINT, analysis, discovery |
| Security | 6 | Scanning, compliance, ratings |
| Agents | 10 | Agent types and runtime |
| Web | 4 | LiveView, API, GraphQL |
| Integration | 15 | External service adapters |
| Testing | 8 | Contract tests, fixtures |
| Tooling | 22 | Mix tasks, generators |

## Dependency Management

### Internal Dependencies

```elixir
# apps/prismatic_perimeter/mix.exs
defp deps do
  [
    {:prismatic_storage_core, in_umbrella: true},
    {:prismatic_storage_ecto, in_umbrella: true},
    {:prismatic_agents, in_umbrella: true}
  ]
end
```

### Dependency Graph

```
prismatic_web ───→ prismatic_perimeter ───→ prismatic_storage_core
      │                   │                         │
      │                   ↓                         ↓
      └───────→ prismatic_agents ←──── prismatic_storage_ecto
```

## Benefits

### Modularity

Each app has clear boundaries:

```elixir
# Public API only through facade modules
defmodule PrismaticPerimeter do
  @moduledoc "Public API for Perimeter functionality"

  defdelegate discover(domain), to: PrismaticPerimeter.Discovery
  defdelegate security_rating(domain), to: PrismaticPerimeter.Rating
end
```

### Independent Testing

```bash
# Test single app
cd apps/prismatic_perimeter && mix test

# Test with dependencies
mix test --only prismatic_perimeter

# Full test suite
mix test
```

### Compilation Isolation

Changes compile only affected apps:

```
$ mix compile
Compiling 3 files (.ex)
Generated prismatic_perimeter app
```

## Configuration

### Shared Configuration

```elixir
# config/config.exs
import_config "../apps/*/config/config.exs"

config :prismatic_platform,
  ecto_repos: [PrismaticStorage.Repo],
  generators: [timestamp_type: :utc_datetime_usec]
```

### Environment-Specific

```elixir
# config/prod.exs
config :prismatic_perimeter,
  scan_concurrency: 50,
  rate_limit: 100

config :prismatic_web,
  cache_static_manifest: "priv/static/cache_manifest.json"
```

## Release Building

### Single Release

All apps in one deployable:

```elixir
# rel/config.exs
release :prismatic_platform do
  set applications: [
    :prismatic,
    :prismatic_web,
    :prismatic_api,
    :prismatic_agents,
    :prismatic_perimeter
  ]
end
```

### Selective Release

Deploy specific modules:

```elixir
release :prismatic_perimeter_standalone do
  set applications: [
    :prismatic_perimeter,
    :prismatic_storage_core,
    :prismatic_storage_ecto
  ]
end
```

## Cross-App Communication

### PubSub

```elixir
# Publisher (prismatic_perimeter)
Phoenix.PubSub.broadcast(
  PrismaticPubSub,
  "assets:discovered",
  {:asset, asset}
)

# Subscriber (prismatic_web)
Phoenix.PubSub.subscribe(PrismaticPubSub, "assets:discovered")
```

### Process Naming

```elixir
# Global process registration
:global.register_name({:agent, agent_id}, self())

# Lookup from any app
:global.whereis_name({:agent, agent_id})
```

## Quality Metrics

| Metric | Value |
|--------|-------|
| Total apps | 90 |
| Total modules | 2,500+ |
| Lines of code | ~280K |
| Test coverage | 85%+ |
| Cyclomatic complexity | < 10 avg |
