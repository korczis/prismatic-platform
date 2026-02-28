---
name: supervisor-ops
description: OTP supervision management - dependency graphs, domain supervisors, health monitoring, topology visualization
argument-hint: [OPERATION] [--domain=name] [--deps] [--health] [--discover]
model: claude-sonnet-4-20250514
allowed-tools: Task, Bash, Grep, Glob, Read, Edit, Write
version: 1.0.0
category: intelligence
---

## OTP Supervision Management via PrismaticSupervisor

Compositional supervision with dependency-aware startup and pluggable backends.

## Core Operations

### View Supervision Tree
```bash
# Show supervision topology
/supervisor-ops tree

# Show dependencies
/supervisor-ops deps

# Check for dependency cycles
/supervisor-ops deps --cycles

# Health monitoring
/supervisor-ops health
```

### Auto-Discovery
```bash
/supervisor-ops discover
```

Scans all umbrella apps, classifies into domains, builds dependency graph.

### Domain Management
```bash
# List domain supervisors
/supervisor-ops domains

# Status of specific domain
/supervisor-ops --domain=osint

# Restart domain
/supervisor-ops restart --domain=storage
```

### Mix Tasks

```bash
mix supervisor                  # Overview
mix supervisor.discover         # Auto-discover apps
mix supervisor deps             # Dependency graph
mix supervisor deps --cycles    # Cycle detection
```

## Architecture

### Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticSupervisor` | Main supervisor entry |
| `DependencyResolver` | Dependency graph and ordering |
| `DomainSupervisor` | Per-domain supervision |
| `HealthMonitor` | Process health tracking |
| `AppRegistry` | Application registration |

### Backends

| Backend | Environment | Module |
|---------|-------------|--------|
| **ETS** | Development | `Registry.ETS` |
| **Horde** | Production | `Registry.Horde` |

Switching via config:
```elixir
# config/config.exs
config :prismatic_supervisor, registry_backend: PrismaticSupervisor.Registry.ETS

# config/prod.exs
config :prismatic_supervisor, registry_backend: PrismaticSupervisor.Registry.Horde
```

## Key Paths

- **App**: `apps/prismatic_supervisor/` (13 source files, 9 test files)
- **Config**: `config/config.exs` (ETS), `config/prod.exs` (Horde)
- **AIAD agent**: `prismatic-supervisor-architect.agent.md`
- **AIAD command**: `supervisor.cmd.md`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
