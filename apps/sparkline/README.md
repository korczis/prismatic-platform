# Sparkline — Platforma pro analýzu obsahu (Content Analysis Platform)

## 🇨🇿 Manažerské shrnutí

Sparkline je samostatná SaaS aplikace běžící na portu 4002 (vedle hlavního Prismatic webu na 4000). Specializuje se na sofistikovanou analýzu obsahu — virality scoring, engagement analysis, security risk assessment, business intelligence. Slouží jako standalone servis pro klienty, kteří potřebují content analytics bez plné Prismatic suite.

Architektonicky Sparkline využívá Phoenix Umbrella umbrella + LiveView, multi-tenant architekturu s workspace isolation a RBAC, multi-provider billing (Stripe, LemonSqueezy, Dodo), a security perimeter pro risk assessment a CVE tracking. Klíčové funkce: epistemická virality engine s Monte Carlo confidence intervaly (90/95/99% CI), vision analysis pipeline s multi-provider image classification, a comprehensive security middleware (API auth, JWT, rate limiting, quota enforcement, audit logging).

## Abstract

Content virality analysis platform providing sophisticated scoring, engagement prediction, and multi-tenant business intelligence.



**Version**: 0.1.0
**Status**: PRODUCTION READY (Phase 1 Complete)
**Migration**: COMPLETED 2026-01-27

## Overview

Sparkline is a Phoenix-based content analysis platform integrated into the Prismatic Platform umbrella. It provides sophisticated content virality analysis, engagement scoring, and business intelligence capabilities.

## Migration Status

**Phase 1: Move As-Is** - COMPLETED
- Full migration from standalone `/sparkline` to `apps/sparkline/` umbrella app
- All dependencies converted to `in_umbrella: true` pattern
- Compilation verified and operational
- 569 modules compiled successfully

**Phase 2: Future Refactoring** - NOT STARTED (Not in MVP scope)
- Consider splitting into multiple apps if needed
- Extract shared components to separate umbrella apps
- Improve module boundaries and dependencies

## Core Features

### Analysis Engine
- Content virality scoring (algorithmic + ML hybrid)
- Engagement prediction and interpretation
- Multi-platform content analysis (social media, web)
- Monte Carlo simulation for confidence intervals
- Epistemic framework with uncertainty quantification

### Business Logic
- User accounts and workspaces
- API key management and rate limiting
- Billing integration (Stripe, Dodo, LemonSqueezy)
- Credit-based usage accounting
- Subscription management

### Security & Perimeter
- Risk assessment engine with evidence caching
- Continuous monitoring system
- CVE inference and breach detection
- Compliance reporting

## Architecture

```elixir
apps/sparkline/
|-- lib/
|   |-- sparkline/              # Business logic (569 modules)
|   |   |-- accounts/           # User/workspace management
|   |   |-- analysis/           # Core analysis engine
|   |   |-- auth/               # Authentication (Guardian JWT)
|   |   |-- billing/            # Payment providers
|   |   |-- perimeter/          # Security monitoring
|   |   `-- services/           # Core services
|   |-- sparkline_web/          # Phoenix web layer
|   |   |-- controllers/        # API controllers
|   |   |-- live/               # LiveView components
|   |   |-- plugs/              # Request pipeline
|   |   `-- views/              # JSON views
|   `-- mix/tasks/              # Mix tasks
|-- priv/
|   |-- repo/                   # Migrations and seeds
|   `-- static/                 # Static assets
|-- assets/                     # Frontend (TailwindCSS + esbuild)
|-- config/                     # App-specific configs
|-- benchmarks/                 # Performance benchmarks
|-- docs/                       # Documentation
|-- load_tests/                 # Load testing scripts
`-- test/                       # Tests
```text

## Infrastructure

### Core Services
- **Sparkline.Repo**: PostgreSQL database
- **SparklineWeb.Endpoint**: Phoenix endpoint (port 4000)
- **Sparkline.PubSub**: Phoenix PubSub
- **Sparkline.Registry**: Process registry
- **SparklineFinch**: HTTP client for external services

### Background Jobs
- **Oban**: Background job processing
- UsageAggregator: Usage metrics collection
- SubscriptionSync: Subscription state synchronization
- ProductMappingSeeder: Billing product synchronization

### Caching
- **Nebulex**: Distributed cache for risk assessments
- **ETS**: Local caching for performance data

## Configuration

### Environment Variables
```bash
PRISMATIC_MODE          # Runtime mode (hawkeye|sparkline|full)
DATABASE_URL            # PostgreSQL connection
GUARDIAN_SECRET_KEY     # JWT signing key
DODO_API_KEY           # Dodo payments
STRIPE_SECRET_KEY      # Stripe payments
LEMON_SQUEEZY_API_KEY  # LemonSqueezy payments
```text

### Config Files
- `config/config.exs` - Base configuration
- `config/dev.exs` - Development settings
- `config/test.exs` - Test settings
- `config/prod.exs` - Production settings
- `config/runtime.exs` - Runtime configuration
- `config/billing_providers.exs` - Payment provider config

## Development

### Setup
```bash
# From umbrella root
mix deps.get
mix ecto.setup --app sparkline
mix phx.server --app sparkline
```elixir

#
---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Testing
```bash
# Run all tests
mix test --app sparkline

# Run with coverage
mix test --app sparkline --cover

# Run specific test types
mix test --app sparkline --only unit
mix test --app sparkline --only integration
```text

### Quality
```bash
# Format check
mix format --check-formatted

# Credo analysis
mix credo --app sparkline

# Compile with warnings as errors
mix compile --app sparkline --warnings-as-errors
```elixir

### Benchmarking
```bash
mix benchmark                    # All benchmarks
mix benchmark.api               # API benchmarks
mix benchmark.analysis          # Analysis benchmarks
mix benchmark.db                # Database benchmarks
```

## API Documentation

OpenAPI spec generated at runtime:
- Development: http://localhost:4000/api/swagger
- Production: https://sparkline.fly.dev/api/swagger

## Integration with Prismatic Platform

Sparkline operates as an umbrella app with the following integrations:

### Dependencies (in_umbrella)
- `prismatic` - Main platform coordination

### Shared Services
- Authentication infrastructure
- OSINT data sources
- Agent coordination
- Telemetry and monitoring

### Mode-Aware Startup
The application adapts based on `PRISMATIC_MODE`:
- `hawkeye`: Skipped entirely (not needed)
- `sparkline`: Full startup with all services
- UI Preview: Minimal startup for landing page

## Performance Metrics

### Compilation
- 569 modules
- ~4,071 lines in core modules
- Full umbrella integration

### Runtime
- Sub-second analysis response time
- Concurrent analysis support (configurable)
- Rate limiting per API key

## Roadmap

### Current (MS-52: SPARKLINE NEXT)
- Contract lock implementation
- Enhanced billing features
- API versioning

### Future (Phase 2)
- Module splitting consideration
- Performance optimization
- Extended ML capabilities

## Documentation

- [Original README](README_original.md) - Pre-migration documentation
- [Migration Report](docs/MERGE_GATE_REPORT_FINAL.md) - Migration completion report
- [Tech Debt](TECH_DEBT.md) - Known technical debt items
- [API Spec](priv/static/openapi.json) - OpenAPI specification

## License

Proprietary - Prismatic Platform

---

*Sparkline - Making content intelligence accessible*
*Part of the Prismatic Platform umbrella*

---
---
---
---
---

**[Back to Apps Overview](../README.md)**

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Supplementary Trees

- [`config/`](./config/README.md)

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_core`](../prismatic_core/README.md)
- [`prismatic_kernel`](../prismatic_kernel/README.md)

### Used By

Apps that depend on this one:

- [`prismatic`](../prismatic/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

