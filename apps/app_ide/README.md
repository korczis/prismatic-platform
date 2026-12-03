# Aplikace Prismatic IDE — Vývojové prostředí v prohlížeči (Prismatic IDE)

[![Status](https://img.shields.io/badge/status-Foundation-orange.svg)]()
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)]()
[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

## 🇨🇿 Manažerské shrnutí

`app_ide` poskytuje vývojářské prostředí Claude Code dostupné přímo v prohlížeči, postavené na Phoenix LiveView. Místo přímého shellového přístupu zavádí zabezpečenou architekturu řízenou jobs — všechny operace běží jako supervidované úlohy s úplným auditním záznamem. Uživatel získává procházení adresářů workspace v postranním panelu, čtení obsahu souborů v hlavní editorové oblasti, integraci Claude Code přes process manager a stream parser, gitové operace s klient/server architekturou a skenování AIAD artefaktů (Quality DNA, registry, session context).

Bezpečnostní model je vrstvený: workspace allowlist umožňuje přístup pouze k předem schváleným adresářům, Path Validator blokuje path traversal, citlivé soubory a únik přes symbolické odkazy, Rate Limiter aplikuje per-session sliding window (výchozí 60 operací za minutu) a Job Isolation zajišťuje běh všech operací jako supervidovaných tasků. Audit trail je neměnný a implementovaný přes telemetrické události. Idle session se automaticky uklízejí (výchozí timeout 1 hodina).

V rámci Prismatic Platform je `app_ide` mountován jako LiveView route v `prismatic_web` na portu 4000 (vlastní endpoint na portu 4006), využívá `prismatic_kernel` pro feature gating přes ProductGate, `prismatic_safety` pro circuit breakers a quality floor, integruje se s `prismatic_labs` jako sandboxovaným cílem pro testování kódu, a podporuje katas a cvičení z `prismatic_academy`. Auditní stopy jsou emitovány přes `prismatic_telemetry`, autorizace probíhá přes `prismatic_auth` s RBAC pro řízení přístupu k workspace.

Architektura supervizního stromu pokrývá Phoenix.PubSub pro distribuci událostí, Telemetry.Supervisor s telemetry_pollerem pro periodická měření, Session.Registry jako GenServer spravující session, Jobs.Supervisor s Task.Supervisorem pro vykonávání úloh a Jobs.Registry pro sledování životního cyklu úloh, AuditLogger jako GenServer pro neměnný auditní záznam a samotný AppIdeWeb.Endpoint pro Phoenix webový endpoint. Konfigurace umožňuje nastavit allowlist pracovních prostorů, maximální počet sessions, timeout idle session, maximální dobu trvání jobu, maximální počet souběžně běžících jobů a aktivaci auditního logování.

Prismatic IDE je určeno pro vývojáře pracující v týmech, kde musí být zachována striktní bezpečnostní hygiena — žádný přímý shellový přístup, žádné neošetřené spouštění příkazů, žádné nesledované úpravy souborů. Místo toho jsou všechny operace zapouzdřeny do supervidovaných jobs s ověřenou cestou, kvótami na rychlost a stopou v auditním logu. Tato vrstva odpovědnosti je důležitá pro nasazení v regulovaných prostředích a pro tým s mnoha vývojáři pracujícími paralelně na stejném umbrella projektu, kde nekontrolovaný shellový přístup představuje riziko.

## Original English content

**Browser-based Claude Code IDE -- Secure job-based interface for AI-assisted development.**

## Navigation

| Link | Description |
|------|-------------|
| [Apps Overview](../README.md) | All applications |
| [Platform Root](../../README.md) | Main documentation |
| [CLAUDE.md](./CLAUDE.md) | Architecture and development guide |
| [Prismatic Web](../prismatic_web/README.md) | Main web interface |
| [AIAD Standard](../../.aiad/README.md) | AI-Assisted Development |

---

## Overview

Prismatic IDE is a browser-based development interface built on Phoenix LiveView. It provides secure, job-based architecture for AI-assisted development -- no direct shell access, all operations run through supervised jobs with audit logging. The IDE enables file exploration, code viewing, Claude Code integration, git operations, and AIAD management through the browser.

### Key Features

| Feature | Description | Status |
|---------|-------------|--------|
| File Exploration | Navigate workspace directories in the sidebar | Implemented |
| Code Viewing | Read file contents in the main editor area | Implemented |
| Job-Based Execution | All operations run as supervised, audited jobs | Implemented |
| Session Management | Isolated sessions with workspace allowlisting | Implemented |
| Security-First | Path validation, rate limiting, audit logging | Implemented |
| Claude Code Relay | Process manager and stream parsing for Claude integration | Implemented |
| Git Integration | Client/server architecture for git operations | Implemented |
| AIAD Scanner | Quality DNA, registry, session context scanning | Implemented |

## Architecture

```
lib/
├── app_ide.ex                # Main module
├── app_ide/
│   ├── application.ex        # OTP Application with ProductGate
│   ├── device.ex             # Device detection
│   ├── aiad/
│   │   ├── quality_dna.ex    # Quality DNA inspection
│   │   ├── registry.ex       # AIAD registry scanning
│   │   ├── scanner.ex        # AIAD artifact scanner
│   │   ├── session_context.ex # Session context management
│   │   └── watcher.ex        # File system watcher
│   ├── claude/
│   │   ├── job_types.ex      # Claude-specific job types
│   │   ├── process_manager.ex # Claude process lifecycle
│   │   ├── relay.ex          # Claude Code relay
│   │   └── stream_parser.ex  # Output stream parsing
│   ├── git/
│   │   ├── client.ex         # Git client operations
│   │   └── server.ex         # Git server GenServer
│   ├── jobs/
│   │   ├── executor.ex       # Secure job execution with path validation
│   │   ├── registry.ex       # ETS-backed job lifecycle tracking
│   │   └── supervisor.ex     # Task.Supervisor for job execution
│   ├── security/
│   │   ├── path_validator.ex # Path traversal and sensitive file blocking
│   │   └── rate_limiter.ex   # Per-session sliding window rate limiting
│   ├── session/
│   │   └── registry.ex       # Session management with ETS and auto-cleanup
│   ├── telemetry/
│   │   ├── supervisor.ex     # Telemetry metrics and periodic measurements
│   │   └── audit_logger.ex   # Immutable audit trail via telemetry events
│   └── tunnel/               # SSH/tunnel support
├── app_ide_web.ex            # Web module
└── app_ide_web/
    ├── endpoint.ex           # Phoenix endpoint on configurable port
    ├── router.ex             # /ide routes
    ├── components/           # IDE-specific UI components
    ├── controllers/          # Health and error controllers
    └── live/
        └── ide_live.ex       # Main IDE LiveView
```

### Supervision Tree

```
AppIde.Supervisor
├── Phoenix.PubSub (AppIde.PubSub)
├── AppIde.Telemetry.Supervisor
│   └── telemetry_poller
├── AppIde.Session.Registry        # GenServer: session management
├── AppIde.Jobs.Supervisor
│   ├── Task.Supervisor            # Job execution
│   └── AppIde.Jobs.Registry       # GenServer: job lifecycle
├── AppIde.Telemetry.AuditLogger   # GenServer: audit trail
└── AppIdeWeb.Endpoint             # Phoenix web endpoint
```

### Security Model

| Layer | Mechanism |
|-------|-----------|
| Workspace Allowlist | Only pre-approved directories accessible |
| Path Validation | Blocks traversal, sensitive files, symlink escape |
| Rate Limiting | Per-session sliding window (60 ops/min default) |
| Job Isolation | All operations run as supervised tasks |
| Audit Logging | Telemetry-based immutable audit trail |
| Session Timeout | Auto-cleanup of idle sessions (1hr default) |

## Quick Start

### Installation

```elixir
# In mix.exs
{:app_ide, in_umbrella: true}
```

### Mount in Router

```elixir
# in prismatic_web/lib/prismatic_web/router.ex
scope "/ide", AppIdeWeb do
  pipe_through :browser
  live "/", IdeLive, :index
end
```

### Configuration

```elixir
config :app_ide,
  workspace_allowlist: ["/Users/dev/projects"],
  max_sessions: 10,
  session_timeout_ms: 3_600_000,
  max_job_duration_ms: 300_000,
  max_concurrent_jobs: 5,
  audit_enabled: true

config :app_ide, AppIdeWeb.Endpoint,
  url: [host: "localhost"],
  http: [port: 4006],
  secret_key_base: "...",
  pubsub_server: AppIde.PubSub,
  live_view: [signing_salt: "..."]
```

### Stylesheet

The pages are styled by a compiled Tailwind 3 stylesheet with the Flowbite plugin, not by the
Tailwind Play CDN, and load the Flowbite script locally. Both come from `assets/` (Tailwind
3.4.13 and Flowbite 2.5.2 pinned in `package.json`): `tailwind.config.js` scans
`lib/**/*.{ex,heex}` and the npm scripts write `priv/static/assets/app.css` and
`flowbite.min.js`, which the root layout links. The release image builds them in the
`assets` stage of the `Dockerfile`.

```bash
cd apps/app_ide
mix assets.setup    # npm ci in assets/
mix assets.build    # npm run build (assets.deploy: --minify + phx.digest)
```

The umbrella `mix assets.*` aliases include these steps. In dev the endpoint runs
`npm run watch` once `node_modules` exists. Browser check, with the endpoint running:
`APP_IDE_URL=http://127.0.0.1:4007 npx playwright test --project=app-ide` in `e2e-playwright/`
(`APP_IDE_CHANNEL=chrome` uses the installed Chrome).

## Routes

| Route | Method | Description |
|-------|--------|-------------|
| `/ide` | GET | Workspace selector (session start) |
| `/ide/session/:id` | GET | Active IDE session |
| `/ide/api/health` | GET | Health check endpoint |
| `/ide/dev/dashboard` | GET | LiveDashboard (dev only) |

## Key Modules

| Module | Purpose |
|--------|---------|
| `AppIde` | Main API module |
| `AppIde.Jobs.Executor` | Secure job execution with path validation |
| `AppIde.Jobs.Registry` | ETS-backed job lifecycle tracking |
| `AppIde.Security.PathValidator` | Path traversal and sensitive file blocking |
| `AppIde.Security.RateLimiter` | Per-session sliding window rate limiting |
| `AppIde.Session.Registry` | Session management with ETS and auto-cleanup |
| `AppIde.Claude.ProcessManager` | Claude Code process lifecycle management |
| `AppIde.Claude.Relay` | Bidirectional Claude Code relay |
| `AppIde.Git.Client` | Git operations (status, diff, commit, push) |
| `AppIde.Aiad.Scanner` | AIAD artifact scanning |

## Dependencies

| Package | Purpose |
|---------|---------|
| `prismatic_kernel` | ProductGate for app gating |
| `prismatic_core` | Core traits and utilities |
| `prismatic_telemetry` | Telemetry integration |
| `phoenix` ~> 1.8 | Web framework |
| `phoenix_live_view` ~> 1.1 | Real-time UI |
| `bandit` ~> 1.5 | HTTP server |

## Testing

```bash
# Run all tests
mix test apps/app_ide

# Run specific test categories
mix test apps/app_ide/test/app_ide/jobs/registry_test.exs
mix test apps/app_ide/test/app_ide/security/path_validator_test.exs
mix test apps/app_ide/test/app_ide/security/rate_limiter_test.exs

# Run with coverage
mix test apps/app_ide --cover

# Quality checks
mix compile --warnings-as-errors --force
mix credo --strict
```

## Platform Integration

This application is integrated into the Prismatic Platform ecosystem:

- **[Full Documentation](CLAUDE.md)** -- Architecture, security model, and development guide
- **[Prismatic Web](../prismatic_web/README.md)** -- Main web interface that hosts the IDE
- **[Prismatic Core](../prismatic_core/README.md)** -- Core traits and utilities

## Doctrine Compliance

- **NO MERCY, NO DOUBTS** -- Universal execution doctrine enforced
- **Security-First** -- All operations sandboxed through job system
- **Quality Gates** -- 100/100 quality score maintained

---

## Cross-References

### Related Applications

| App | Relationship | Link |
|-----|-------------|------|
| **Prismatic Labs** | Sandboxed execution target -- code written in the IDE is tested and validated in Labs sandboxes | [prismatic_labs](../prismatic_labs/README.md) |
| **Prismatic Academy** | Learning integration -- Academy katas and coding exercises launch in the IDE; IDE is the primary development interface for Academy case completion | [prismatic_academy](../prismatic_academy/README.md) |
| **Prismatic API** | REST gateway -- IDE operations are exposed via auto-discovered API endpoints on port 4004 | [prismatic_api](../prismatic_api/README.md) |
| **Prismatic Auth** | Authorization -- IDE sessions use platform authentication and RBAC for workspace access control | [prismatic_auth](../prismatic_auth/README.md) |
| **Prismatic Safety** | Safety guardrails -- circuit breakers, rate limiting, quality floor enforcement protect IDE operations | [prismatic_safety](../prismatic_safety/README.md) |
| **Prismatic Web** | Host application -- IDE is mounted as a LiveView route within the web interface on port 4000 | [prismatic_web](../prismatic_web/README.md) |
| **Prismatic Telemetry** | Observability -- IDE operations emit telemetry events for monitoring and audit trails | [prismatic_telemetry](../prismatic_telemetry/README.md) |
| **Prismatic Core** | Core traits -- provides fundamental traits, protocols, and utilities used across IDE modules | [prismatic_core](../prismatic_core/README.md) |
| **Prismatic Kernel** | ProductGate -- application gating and feature flag support for IDE feature rollout | [prismatic_kernel](../prismatic_kernel/README.md) |
| **Prismatic Blackboard** | Shared memory -- IDE sessions can leverage the blackboard architecture for multi-agent coordination | [prismatic_blackboard](../prismatic_blackboard/README.md) |

### Architecture Documentation

| Document | Description | Link |
|----------|-------------|------|
| IDE LiveView Architecture | Prompt and design for the IDE LiveView implementation | [docs/architecture/prompt-ide-liveview.md](../../docs/architecture/prompt-ide-liveview.md) |
| Cross-Component Integration | Integration patterns across platform components | [docs/architecture/cross-component-integration.md](../../docs/architecture/cross-component-integration.md) |
| Labs Architecture Summary | Architecture of the Labs sandbox system the IDE integrates with | [docs/architecture/LABS-ARCHITECTURE-SUMMARY.md](../../docs/architecture/LABS-ARCHITECTURE-SUMMARY.md) |
| Labs Technical Specifications | Technical specs for Labs execution environments | [docs/architecture/LABS-TECHNICAL-SPECIFICATIONS.md](../../docs/architecture/LABS-TECHNICAL-SPECIFICATIONS.md) |
| Labs Framework Architecture | Detailed framework design for sandboxed execution | [docs/architecture/LABS-FRAMEWORK-ARCHITECTURE.md](../../docs/architecture/LABS-FRAMEWORK-ARCHITECTURE.md) |
| Labs Implementation Roadmap | Phased implementation plan for Labs features | [docs/architecture/LABS-IMPLEMENTATION-ROADMAP.md](../../docs/architecture/LABS-IMPLEMENTATION-ROADMAP.md) |

### Glossary Terms

| Term | Definition Link |
|------|----------------|
| LiveView | [sites/promo/content/glossary/liveview.md](../../sites/promo/content/glossary/liveview.md) |
| Phoenix | [sites/promo/content/glossary/phoenix.md](../../sites/promo/content/glossary/phoenix.md) |
| OTP | [sites/promo/content/glossary/otp.md](../../sites/promo/content/glossary/otp.md) |
| GenServer | [sites/promo/content/glossary/genserver.md](../../sites/promo/content/glossary/genserver.md) |
| Process Isolation | [sites/promo/content/glossary/process-isolation.md](../../sites/promo/content/glossary/process-isolation.md) |
| Supervision Tree | [sites/promo/content/glossary/supervision-tree.md](../../sites/promo/content/glossary/supervision-tree.md) |
| Audit Trail | [sites/promo/content/glossary/audit-trail.md](../../sites/promo/content/glossary/audit-trail.md) |
| ETS | [sites/promo/content/glossary/ets.md](../../sites/promo/content/glossary/ets.md) |
| PubSub | [sites/promo/content/glossary/pubsub.md](../../sites/promo/content/glossary/pubsub.md) |
| Telemetry | [sites/promo/content/glossary/telemetry.md](../../sites/promo/content/glossary/telemetry.md) |
| Circuit Breaker | [sites/promo/content/glossary/circuit-breaker.md](../../sites/promo/content/glossary/circuit-breaker.md) |
| Rate Limiting | [sites/promo/content/glossary/rate-limiting.md](../../sites/promo/content/glossary/rate-limiting.md) |
| Platform Glossary | [docs/PLATFORM_GLOSSARY.md](../../docs/PLATFORM_GLOSSARY.md) |

### Platform Resources

| Resource | Link |
|----------|------|
| Platform Documentation | [CLAUDE.md](../../CLAUDE.md) |
| Apps Overview | [apps/README.md](../README.md) |
| Agent Registry | [.claude/AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md) |
| Command Registry | [.claude/COMMAND_REGISTRY.md](../../.claude/COMMAND_REGISTRY.md) |
| AIAD Standard | [.aiad/README.md](../../.aiad/README.md) |
| Quality DNA | [.claude/quality-dna/](../../.claude/quality-dna/) |
| Knowledge Index | [.claude/KNOWLEDGE_INDEX.md](../../.claude/KNOWLEDGE_INDEX.md) |

---

**Built with Elixir/OTP** | **Powered by Phoenix LiveView** | **Security-First Design**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Supplementary Trees

- [`config/`](./config/README.md)

## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `AppIde`
- `AppIde.AIAD.QualityDNA`
- `AppIde.AIAD.Registry`
- `AppIde.AIAD.Scanner`
- `AppIde.AIAD.SessionContext`
- `AppIde.AIAD.Watcher`
- `AppIde.Application`
- `AppIde.Claude.JobTypes`
- `AppIde.Claude.ProcessManager`
- `AppIde.Claude.Relay`
- `AppIde.Claude.StreamParser`
- `AppIde.Device`
- `AppIde.Git.Client`
- `AppIde.Git.Server`
- `AppIde.Jobs.Executor`
- `AppIde.Jobs.Registry`
- `AppIde.Jobs.Supervisor`
- `AppIde.Security.PathValidator`
- `AppIde.Security.RateLimiter`
- `AppIde.Session.Registry`
- `AppIde.Telemetry.AuditLogger`
- `AppIde.Telemetry.Supervisor`
- `AppIde.Tunnel.Auth`
- `AppIde.Tunnel.CertificateManager`
- `AppIde.Tunnel.Config`
- `AppIde.Tunnel.HealthMonitor`
- `AppIdeWeb`
- `AppIdeWeb.AIADController`
- `AppIdeWeb.AIADLive`
- `AppIdeWeb.CoreComponents`
- `AppIdeWeb.Endpoint`
- `AppIdeWeb.ErrorHTML`
- `AppIdeWeb.ErrorJSON`
- `AppIdeWeb.HealthController`
- `AppIdeWeb.IdeLive`
- `AppIdeWeb.Layouts`
- `AppIdeWeb.MobileComponents`
- `AppIdeWeb.Router`
<!-- /RDME:MODULE-INDEX -->
