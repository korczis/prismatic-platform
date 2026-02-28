# Prismatic Convergence (`prismatic_convergence`)

[![Status](https://img.shields.io/badge/status-Development-orange.svg)]()
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)]()
[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Domain](https://img.shields.io/badge/Domain-convergence-blue.svg)]()

**Cross-domain convergence pipelines -- orchestrates data flow between Perimeter, Due Diligence, Academy, and API to produce unified intelligence outputs.**

## Navigation

| Link | Description |
|------|-------------|
| [Apps Overview](../README.md) | All applications |
| [Platform Root](../../README.md) | Main documentation |
| [Prismatic Perimeter](../prismatic_perimeter/README.md) | EASM input source |
| [Prismatic DD](../prismatic_dd/README.md) | Due diligence input source |
| [Prismatic Academy](../prismatic_academy/README.md) | Learning target generation |
| [Prismatic API](../prismatic_api/README.md) | API endpoint verification |
| [AIAD Standard](../../.aiad/README.md) | AI-Assisted Development |

---

## Overview

`prismatic_convergence` orchestrates data flow between Perimeter (EASM), Due Diligence, Academy (learning), and the API gateway to produce unified intelligence outputs. It executes a 7-stage pipeline that transforms a domain name into a comprehensive security assessment with compliance, due diligence, learning targets, and API verification -- all in a single coordinated execution.

### Key Features

| Feature | Description | Status |
|---------|-------------|--------|
| 7-Stage Pipeline | DISCOVER, RATE, COMPLY, DD_GENERATE, LEARN_BIND, API_VERIFY, COMPLETE | Implemented |
| Cross-Domain Orchestration | Combines Perimeter, DD, Academy, and API data sources | Implemented |
| DynamicSupervisor | On-demand pipeline processes with automatic cleanup | Implemented |
| Telemetry Integration | Observability for pipeline execution metrics | Implemented |
| Configurable Compliance | Selectable frameworks (NIS2, ZKB) per run | Implemented |
| Health Monitoring | Active process tracking and system health checks | Implemented |

## Architecture

```
lib/prismatic_convergence/
├── application.ex     # OTP Application
├── pipeline.ex        # GenServer executing 7-stage convergence pipeline
├── pipeline/
│   └── state.ex       # Immutable state accumulator across stages
└── telemetry.ex       # Observability for pipeline execution metrics
```

### Supervision Tree

```
PrismaticConvergence.Application
└── PrismaticConvergence.Supervisor (:one_for_one)
    ├── PrismaticConvergence.Telemetry
    └── PrismaticConvergence.PipelineSupervisor (DynamicSupervisor)
        └── [Pipeline processes -- started on demand]
```

### Pipeline Stages

| Stage | Name | Description |
|-------|------|-------------|
| 1 | DISCOVER | DNS-based attack surface discovery via Perimeter |
| 2 | RATE | Security rating calculation (A-F grade) |
| 3 | COMPLY | NIS2/ZKB compliance assessment |
| 4 | DD_GENERATE | Due diligence case creation |
| 5 | LEARN_BIND | Academy LearnTarget generation |
| 6 | API_VERIFY | API endpoint availability verification |
| 7 | COMPLETE | Final result assembly |

### Data Flow

```
Domain Input -> DISCOVER -> RATE -> COMPLY -> DD_GENERATE -> LEARN_BIND -> API_VERIFY -> COMPLETE
                  |           |        |           |               |            |
                  v           v        v           v               v            v
             Perimeter   Perimeter  Perimeter  PrismaticDD    Academy     PrismaticAPI
```

## Quick Start

### Installation

```elixir
# In mix.exs
{:prismatic_convergence, in_umbrella: true}
```

### Execute a Convergence Pipeline

```elixir
# Run the full pipeline for a domain
{:ok, result} = PrismaticConvergence.run("example.com")

# With specific compliance frameworks
{:ok, result} = PrismaticConvergence.run("example.com", frameworks: [:nis2])

# With discovery options and timeout
{:ok, result} = PrismaticConvergence.run("example.com",
  frameworks: [:nis2, :zkb],
  discovery_opts: [depth: :deep],
  timeout: 120_000
)

# Check result status
result.status  # => :completed | :partial | :failed
```

### Named Pipeline Execution

```elixir
# Execute using named pipeline interface
{:ok, result} = PrismaticConvergence.run_pipeline(:convergence_point, %{
  domain: "example.com",
  frameworks: [:nis2]
})
```

### List Pipelines

```elixir
PrismaticConvergence.list_pipelines()
# => [%{name: :convergence_point, stages: [...], description: "7-stage cross-domain convergence pipeline"}]
```

### Health Check

```elixir
{:ok, health} = PrismaticConvergence.health()
# => %{status: :healthy, pipelines: 1, active_processes: 0, timestamp: ~U[...]}
```

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticConvergence` | Main API facade -- `run/2`, `list_pipelines/0`, `health/0` |
| `PrismaticConvergence.Pipeline` | GenServer executing the 7-stage pipeline |
| `PrismaticConvergence.Pipeline.State` | Immutable state accumulator across pipeline stages |
| `PrismaticConvergence.Telemetry` | Pipeline execution metrics and observability |

## Configuration

```elixir
config :prismatic_convergence,
  # Default compliance frameworks
  default_frameworks: [:nis2, :zkb],
  # Pipeline execution timeout (ms)
  default_timeout: 60_000,
  # Maximum concurrent pipelines
  max_concurrent_pipelines: 10
```

## Dependencies

| Package | Purpose |
|---------|---------|
| `prismatic_perimeter` | EASM data source (umbrella) |
| `prismatic_dd` | Due diligence integration (umbrella) |
| `prismatic_academy` | Learning target generation (umbrella) |
| `prismatic_api` | API endpoint verification (umbrella) |
| `telemetry` ~> 1.2 | Telemetry events |
| `jason` ~> 1.4 | JSON encoding |
| `stream_data` ~> 1.0 | Property-based testing (dev/test) |

## Testing

```bash
# Run all tests
mix test apps/prismatic_convergence

# Run with coverage
mix test apps/prismatic_convergence --cover

# Quality checks
mix compile --warnings-as-errors --force
mix credo --strict
```

## Platform Integration

This application is integrated into the Prismatic Platform ecosystem:

- **[Prismatic Perimeter](../prismatic_perimeter/README.md)** -- Provides EASM discovery, security ratings, and compliance data
- **[Prismatic DD](../prismatic_dd/README.md)** -- Due diligence case generation and evidence aggregation
- **[Prismatic Academy](../prismatic_academy/README.md)** -- Learning target binding for remediation education
- **[Prismatic API](../prismatic_api/README.md)** -- API endpoint availability verification

## Doctrine Compliance

- **NO MERCY, NO DOUBTS** -- Universal execution doctrine enforced
- **Pipeline Isolation** -- Each pipeline runs in its own supervised process
- **Quality Gates** -- 100/100 quality score maintained

---

| Navigation | Link |
|------------|------|
| Platform Documentation | [../../CLAUDE.md](../../CLAUDE.md) |
| Agent Registry | [../../.claude/AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md) |
| Command Registry | [../../.claude/COMMAND_REGISTRY.md](../../.claude/COMMAND_REGISTRY.md) |
| AIAD Standard | [../../.aiad/README.md](../../.aiad/README.md) |

---

**Built with Elixir/OTP** | **Cross-Domain Intelligence** | **Pipeline Architecture**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
