# Prismatic Platform — zpravodajská platforma pro náročnou DD a OSINT práci

**Podniková zpravodajská platforma postavená na Elixir/OTP**

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple)](https://elixir-lang.org/)
[![Phoenix](https://img.shields.io/badge/Phoenix-1.7+-orange)](https://phoenixframework.org/)
[![License](https://img.shields.io/badge/License-GHL-blue)](LICENSE)
[![CI/CD](https://img.shields.io/badge/CI%2FCD-GitLab-orange)](https://gitlab.com/korczis/prismatic-platform/-/pipelines)

---

## 🇨🇿 Co je Prismatic?

Prismatic je monorepo zpravodajská platforma se **95 OTP aplikacemi** v jediném Elixir umbrella projektu. Pokrývá oblasti OSINT (open-source intelligence), due-diligence vyšetřování, bezpečnostní analýzu a AI-orchestrovaný vývoj. Pro reálné dashboardy používá Phoenix LiveView, pro odolnost vůči chybám OTP supervisory stromy, a každý commit prochází automatickým systémem čtyřiadvaceti doktrínních pilířů, který kontroluje kvalitu, bezpečnost a konzistenci.

Platforma slouží jako zázemí pro investigativní pracoviště, kde se kombinují české zdroje (ARES, ČÚZK, ISIR, Sbírka listin, justice.cz) s mezinárodními (sankce, korporátní rejstříky, soudní databáze). Jádrem je rozhodovací engine, který na základě sebraných dat skóruje rizika, generuje kalibrované odhady pravděpodobnosti a vede operativní reporty pro klienty z oblasti M&A, ochrany kritické infrastruktury a profesionální due-diligence.

### Hlavní stavební kameny

Platforma je rozdělena do logických domén, každá doména má vlastní umbrella aplikaci s nezávislou supervizí. Důležité oblasti zahrnují: OSINT jádro s více než 128 adaptéry zdrojů, decision engine s deterministickým bodováním, kalibrační smyčku pro průběžnou validaci predikcí, due-diligence pracovní prostor pro investigativní záležitosti, akademickou doménu pro výuku a knihovnu kompendií, systém M&A pro řízení transakcí, a frontend webovou aplikaci s LiveView dashboardy.

### Doktrinální zázemí

Platforma vynucuje dvacet tři doktrínních pilířů na úrovni pre-commit hooků a CI gateways. Mezi nejdůležitější patří NMND (žádná milost, žádné pochyby — nulová tolerance k zástupným implementacím), NWB (žádná cesta zpět — permanentní řešení bez zpětných kompatibilních hacků), ZERO (prevence pádových chyb v běhu), SEAL (bezpečnostní invarianty), PERF (výkonnostní zábrany), TACH (povinná testová pokrytí) a nově **FAST — Flow Acceleration & Slowdown Termination**, který zajišťuje invarianty rychlosti cyklu vývoje.

### English summary

Prismatic is a monorepo intelligence platform built as a single Elixir umbrella of OTP applications, covering OSINT, due diligence, security analysis, and AI-orchestrated development. It uses Phoenix LiveView for real-time dashboards, OTP supervision trees for fault tolerance, and a 23-pillar automated governance system that validates every commit. The newest pillar (FAST — Flow Acceleration & Slowdown Termination) enforces development cycle speed invariants while preserving previous pillars (TEAM, SCTX, etc.) for operational discipline.

### At a Glance

<!-- Counts are measured, never hand-written: they go stale within days, and
     `mix prismatic.stats.validate` fails CI on any that drift. -->

| Metric | Where the current value comes from |
|--------|------------------------------------|
| **Umbrella applications** | `mix git_trees apps` or `mix truth.report` |
| **Source and test files** | `mix truth.report` |
| **AIAD agents and commands** | `mix truth.report` |
| **Mix task files, pre-commit hooks, Hex dependencies** | `mix truth.report` |
| **Elixir** | 1.19+ / OTP 28 |
| **Health Score** | `mix health.score` |

---

## Quick Start

### Prerequisites

- Elixir 1.19+ / OTP 28+
- PostgreSQL 14+
- Node.js 22+
- [Just](https://github.com/casey/just) command runner

### Setup

```bash
git clone https://gitlab.com/korczis/prismatic-platform.git
cd prismatic-platform

# Complete setup (deps, database, hooks, MCP)
just setup

# Start development server
just serve
# → http://localhost:4000
```

### Manual Setup

```bash
mix deps.get
mix ecto.setup
mix phx.server
```

---

## Architecture

### Technology Stack

```
Frontend : Phoenix LiveView, TailwindCSS, Flowbite, Alpine.js, Chart.js, Cytoscape.js
Backend  : Elixir 1.19, Phoenix 1.7, OTP 28, GenServer, Supervision Trees
Storage  : PostgreSQL, ETS, Meilisearch, KuzuDB (graph), DuckDB
AI/ML    : AIAD agents, MCP servers, Ollama, Claude integration
DevOps   : GitLab CI/CD, GitHub Actions, Fly.io, Docker
```

### Umbrella Structure

The platform is organized as an Elixir umbrella whose applications are grouped by domain:

```
apps/
├── prismatic/                    # Core business logic
├── prismatic_web/                # Phoenix LiveView dashboards
├── prismatic_api/                # REST API with OpenAPI auto-discovery
├── prismatic_agents/             # Agent runtime and coordination
├── prismatic_academy/            # Interactive learning platform
├── prismatic_dd/                 # Due diligence investigation system
│
├── prismatic_osint_core/         # OSINT framework
├── prismatic_osint_sources/      # 123+ OSINT adapters (self-registering)
├── prismatic_osint_network/      # Network reconnaissance tools
├── prismatic_osint_eu_institutions/ # EU institutional data
│
├── prismatic_perimeter/          # External attack surface management
├── prismatic_perimeter_web/      # EASM web interface
├── prismatic_hawkeye/            # Visitor intelligence
├── prismatic_visitor_intelligence/ # Analytics and tracking
│
├── prismatic_storage_core/       # Storage trait system
├── prismatic_storage_ecto/       # PostgreSQL adapter
├── prismatic_storage_ets/        # In-memory adapter
├── prismatic_storage_meilisearch/ # Full-text search adapter
├── prismatic_storage_kuzudb/     # Graph database adapter
│
├── prismatic_auth/               # Authentication and authorization
├── prismatic_compliance/         # NIS2/CER compliance
├── prismatic_cer/                # Czech critical entity resilience
├── prismatic_safety/             # Quality prediction and self-healing
├── prismatic_disaster_recovery/  # Backup and recovery
│
├── prismatic_supervisor/         # Compositional OTP supervision
├── prismatic_health/             # System health monitoring
├── prismatic_telemetry/          # Observability and metrics
├── prismatic_credo/              # Custom Credo checks
│
└── ... (the rest: `mix git_trees apps` lists every app)
```

### Key Design Patterns

- **Metaprogramming Self-Registration**: OSINT tools, Academy topics, and DD sources register themselves at compile time via `@after_compile` hooks into ETS registries
- **Behaviour-Based Abstractions**: Pluggable backends for storage, auth, and AI providers
- **GenServer State Machines**: Fault-tolerant stateful processes with OTP supervision
- **PubSub Event Streaming**: Real-time dashboard updates via Phoenix PubSub
- **ETS High-Performance Caches**: Sub-millisecond lookups with `read_concurrency: true`

---

## Core Features

### OSINT Intelligence

123+ self-registering OSINT adapters across 7 categories:

| Category | Count | Examples |
|----------|-------|---------|
| **Czech** | 28 | ARES, Justice, ISIR, Commercial Register, Land Registry |
| **Global** | 84 | Shodan, VirusTotal, Censys, Hunter.io, SecurityTrails |
| **Sanctions** | 3 | EU, OFAC SDN, UN |
| **EU** | 4 | Parliament, Commission, ECJ, EUR-Lex |
| **UK** | 1 | Companies House |
| **US** | 1 | SEC EDGAR |
| **Universal** | 2 | Email Intelligence |

Routes: `/osint/toolbox`, `/hub/osint`

### Due Diligence Platform

Entity-centric investigation system with:
- Two-phase Client/Loader pipeline with diff detection
- Self-registering data sources via metaprogramming
- Cytoscape.js graph visualization
- Chart.js analytics dashboards
- Real-time PubSub pipeline streaming

Routes: `/hub/dd`, `/hub/dd/pipeline`, `/hub/dd/cases`

### Interactive Academy

Metaprogramming-driven learning platform:
- Topics self-register via `use PrismaticAcademy.Topic` macro
- Semantic interconnection engine using Erlang `:digraph`
- Collaborative filtering recommendations
- Full-text search via ETS index

Routes: `/hub/academy`, `/hub/academy/cases/:slug`

### External Attack Surface Management (EASM)

- Asset discovery and DNS enumeration
- Certificate monitoring
- Security rating engine
- NIS2/ZKB compliance reporting
- Vulnerability scanning

Routes: `/perimeter`

### LiveView Dashboards

All dashboards are server-rendered with WebSocket real-time updates:

| Route | Feature |
|-------|---------|
| `/` | Landing page with platform overview |
| `/hub/dashboard` | System overview with BI metrics |
| `/hub/agents` | Agent registry browser |
| `/hub/kernel` | System kernel status |
| `/hub/health-dashboard` | Health monitoring |
| `/hub/ops/center` | Operations center |
| `/labs` | Interactive labs |
| `/glossary` | 889-term glossary with hover cards |

---

## Development

### Commands

```bash
just setup              # Full environment setup
just serve              # Dev server (port 4000)
just quality            # Quality gates (compilation + credo + tests)
just test               # Full test suite
just validate-doctrine  # 23-pillar doctrine validation
```

### Quality Gates

Every commit passes through pre-commit hooks enforcing 9 blocking doctrine pillars (24 total, 17 in CI):

| Pillar | What It Enforces |
|--------|-----------------|
| **3NL** | Three-nested-loops architecture |
| **NMND** | No shortcuts, no placeholders in lib/ |
| **NWB** | Permanent solutions only, no backwards compatibility |
| **FLLM** | Flowbite design system compliance |
| **M5M** | Max 5-minute task granularity |
| **NCLB** | Evidence-backed claims only |
| **TACH** | Test coverage (unit + property + integration + E2E) |
| **ZERO** | No `String.to_atom`, no bare rescue, structured errors |
| **PERF** | No N+1 queries, no unbounded `Repo.all` |
| **SEAL** | No SQL injection, no hardcoded secrets |
| **DEPS** | Version constraints, no unstable git deps |
| **DOCS** | `@moduledoc` + `@doc` + `@spec` on all public functions |
| **OTEL** | GenServer telemetry, controller logging |
| **GITL** | Commit-issue linkage |
| **KNOW** | Academy/glossary coverage for new features |

### Banned Code Patterns

```elixir
# ZERO doctrine
String.to_atom(input)           # ❌ → String.to_existing_atom(input)
rescue _                        # ❌ → rescue e in [SpecificError]
Process.sleep(100)              # ❌ → receive do after 100 -> :ok end

# PERF doctrine
length(list) == 0               # ❌ → list == []
Repo.all(query)                 # ❌ → Repo.all(query |> limit(1000))

# SEAL doctrine
fragment("col = '#{val}'")      # ❌ → fragment("col = ?", ^val)
api_key = "sk-123..."           # ❌ → System.get_env("API_KEY")
```

### Testing

```bash
just test                       # Full suite
mix test apps/prismatic_academy # Single app
mix test --only integration     # Integration tests only
```

Test infrastructure:
- **ExUnit** for unit tests
- **ExUnitProperties** / **StreamData** for property-based testing
- **Wallaby** for E2E browser testing
- **Benchee** for performance benchmarks

---

## AI Agent Ecosystem

### AIAD Standard

The platform uses [AIAD (AI-Assisted Development)](.aiad/README.md) — a vendor-neutral standard for organizing AI agents, commands, and workflows:

```
.aiad/
├── agents/     # Agent specifications (.agent.md)
├── commands/   # Command definitions (.md)
├── doctrine/   # Enforcement doctrines
├── policies/   # Quality and compliance policies
├── workflows/  # Workflow definitions
└── README.md   # AIAD standard documentation
```

### Key Commands

```bash
/orchestrate "task"         # AI-powered multi-agent routing
/archer-supreme "mission"   # Ultimate authority for impossible tasks
/investigate "target"       # Multi-domain OSINT investigation
/fix "error description"    # Root cause analysis + solution
/code "feature request"     # Implementation with quality assurance
/deploy                     # Production deployment with validation
/test                       # Intelligent test generation
```

### MCP Integration

The platform integrates with Model Context Protocol for tool access:

```json
// .mcp.json - Auto-loaded servers
{
  "prismatic-mcp": { "command": "..." },
  "context7": { "type": "sse", "url": "..." },
  "github": { "type": "sse", "url": "..." },
  "postgres": { "command": "..." }
}
```

---

## Deployment

### Fly.io

```bash
just deploy                     # Full deployment pipeline
just deploy-production          # Production with health validation
just smoke-test production      # Quick 4-endpoint health check
just production-recover         # Emergency recovery to previous release
```

### Docker

Local Docker daemon backend is [Colima](docs/development/colima-setup.md), not Docker Desktop —
the `docker`/`docker-compose` CLI commands below are unchanged either way.

```bash
brew install colima docker docker-compose   # one-time
colima start                                # start the backend

docker build -t prismatic .
docker run -p 4000:4000 prismatic
```

### Environment Variables

| Variable | Purpose | Required |
|----------|---------|----------|
| `DATABASE_URL` | PostgreSQL connection | Yes |
| `SECRET_KEY_BASE` | Phoenix secret | Yes |
| `MEILISEARCH_URL` | Search engine | No |
| `MEILISEARCH_API_KEY` | Search auth | No |
| `PHX_HOST` | Hostname | Production |

---

## Project Structure

```
prismatic-platform/
├── apps/                       # Umbrella applications
├── config/                     # Shared configuration
├── priv/                       # Static assets and migrations
├── .aiad/                      # AIAD agent ecosystem
│   ├── agents/                 # Agent specs
│   ├── commands/               # Commands
│   ├── policies/               # Quality policies
│   └── doctrine/               # Enforcement doctrines
├── .claude/                    # Claude Code integration
│   ├── modules/                # Modular documentation
│   ├── skills/                 # Slash-command skills
│   ├── workflows/              # Workflows
│   └── AGENT_REGISTRY.md       # Agent catalog
├── .githooks/                  # Pre-commit hooks (9 blocking, 24 total pillars)
│   └── pre-commit.d/           # Hook scripts
├── docs/                       # Developer documentation
│   ├── development/            # Best practices guide
│   └── adrs/                   # Architecture decision records
├── scripts/                    # Automation scripts
├── sites/promo/                # Promotional site (Zola)
├── garden/                     # Reference repositories
├── justfile                    # Task runner commands
├── mix.exs                     # Umbrella project config
├── CLAUDE.md                   # AI session instructions
├── AGENTS.md                   # Agent navigation hub
└── README.md                   # This file
```

---

## Documentation

| Resource | Description |
|----------|-------------|
| [CLAUDE.md](CLAUDE.md) | AI agent development guide + doctrine enforcement |
| [AGENTS.md](AGENTS.md) | Agent ecosystem navigation hub |
| [.claude/AGENT_REGISTRY.md](.claude/AGENT_REGISTRY.md) | 552-agent searchable catalog |
| [.claude/COMMAND_REGISTRY.md](.claude/COMMAND_REGISTRY.md) | Complete command reference |
| [.aiad/README.md](.aiad/README.md) | AIAD standard specification |
| [docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md](docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md) | Elixir/Phoenix/LiveView best practices |

---

## Contributing

```bash
# Fork and clone
git clone https://gitlab.com/korczis/prismatic-platform.git
cd prismatic-platform

# Setup
just setup

# Create branch
git checkout -b feature/your-feature

# Make changes, then verify
just quality                    # Must pass
mix test                        # Must pass

# Commit (pre-commit hooks enforce 9 blocking pillars; CI enforces 24 total pillars)
git commit -m "feat(scope): description"
```

### Commit Format

```
type(scope): description

Co-Authored-By: Claude <noreply@anthropic.com>
```

Types: `feat`, `fix`, `refactor`, `docs`, `test`, `chore`, `perf`

---

## License

[GHL License](LICENSE)

---

**Created by [Tomas Korcak](https://github.com/korczis)**

[GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis)
