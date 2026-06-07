# Prismatic Perimeter Core — Jádro správy vnějšího útočného povrchu

## Manažerské shrnutí

`prismatic_perimeter_core` poskytuje základní stavební bloky pro External Attack Surface Management (EASM, správa vnějšího útočného povrchu) v rámci platformy Prismatic. Jde o knihovní aplikaci (library app), která implementuje multi-tenantní izolaci pracovních prostorů (workspace), kryptograficky podepsané evidenční řetězce (evidence chains), kompletní auditní stopu, základní mechanismy objevování aktiv (asset discovery) a algoritmy pro výpočet rizikového skóre.

### Klíčové schopnosti

- **Workspace management** — multi-tenantní izolace klientských prostředí s tenant_id a doménovou separací
- **Evidence chains** — kryptografické sledování důkazního materiálu s ověřitelnou integritou řetězce
- **Audit infrastructure** — kompletní auditní stopa všech operací nad aktivy
- **Asset discovery core** — základní vrstva pro objevování domén, IP adres, certifikátů a cloudových zdrojů
- **Risk calculation** — jádro skórovacích algoritmů (rizikové úrovně low/medium/high/critical)

### Pozice v ekosystému

Tato aplikace tvoří dependency-vrstvu pro `prismatic_perimeter` (hlavní EASM aplikace) a `prismatic_perimeter_web` (LiveView frontend). Sama závisí na `prismatic_core` (utility), `prismatic_storage` (úložná abstrakce), `prismatic_3nl` (jazyková analýza) a `prismatic_safety` (bezpečnostní guardrails). Streamingové zpracování dat probíhá přes Broadway/GenStage/Flow.

### Typické použití

Vytvoření workspace pro klienta, záznam zranitelnosti z OSINT zdroje (např. Shodan), výpočet aktuálního rizikového skóre — vše s plnou auditní stopou a kryptografickým ověřením evidence chain.

---

# Prismatic Perimeter Core
## Abstract

Foundational components for External Attack Surface Management (EASM) including workspace and evidence chain management.



> Core components for External Attack Surface Management (EASM) including workspaces, evidence chains, and audit infrastructure.

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-osint-blue.svg)]()

---

## Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Complete platform documentation |
| **Repository** | [README.md](../../README.md) | Development setup and quick start |
| **Agents** | [AGENTS.md](../../AGENTS.md) | Platform agent ecosystem |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview (this file) |
| [CLAUDE.md](./CLAUDE.md) | Development and architecture guide |
| [AGENTS.md](./AGENTS.md) | Agent deployment patterns |

### Related Applications

| App | Relationship | Description |
|-----|--------------|-------------|
| [prismatic_perimeter](../prismatic_perimeter/) | Consumer | Main perimeter app |
| [prismatic_core](../prismatic_core/) | Dependency | Core utilities |
| [prismatic_storage](../prismatic_storage/) | Dependency | Storage abstraction |
| [prismatic_3nl](../prismatic_3nl/) | Dependency | Language processing |
| [prismatic_safety](../prismatic_safety/) | Dependency | Safety infrastructure |

---

## Overview

`prismatic_perimeter_core` provides the foundational components for the Prismatic Perimeter EASM system.

### Key Features

- **Workspace Management** - Multi-tenant workspace isolation
- **Evidence Chains** - Cryptographic evidence tracking
- **Audit Infrastructure** - Complete audit trail
- **Asset Discovery Core** - Base asset discovery capabilities
- **Risk Calculation** - Core risk scoring algorithms

---

## Quick Start

### Create Workspace

```elixir
{:ok, workspace} = PrismaticPerimeterCore.Workspace.create(%{
  name: "Client A",
  domain: "client-a.com",
  tenant_id: "tenant_123"
})
```elixir

### Record Evidence

```elixir
{:ok, evidence} = PrismaticPerimeterCore.Evidence.record(%{
  workspace_id: workspace.id,
  type: :vulnerability,
  source: :shodan,
  data: %{cve: "CVE-2024-1234", severity: :high}
})
```text

### Calculate Risk

```elixir
{:ok, risk} = PrismaticPerimeterCore.Risk.calculate(workspace.id)
# => %{score: 0.45, level: :medium}
```text

---

## Architecture

```elixir
lib/prismatic_perimeter_core/
├── application.ex      # OTP Application
├── workspace.ex        # Workspace management
├── evidence.ex         # Evidence chains
├── audit.ex            # Audit infrastructure
├── risk.ex             # Risk calculations
└── discovery/
    └── base.ex         # Base discovery
```text

---


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Testing

```bash
cd apps/prismatic_perimeter_core
mix test
```

---

## Dependencies

- `prismatic_core` - Core utilities
- `prismatic_storage` - Storage abstraction
- `prismatic_3nl` - Language processing
- `prismatic_safety` - Safety infrastructure
- `broadway` / `gen_stage` / `flow` - Streaming

---

## Links

- **[Development Guide](./CLAUDE.md)** - Architecture and development details
- **[Agent Deployment](./AGENTS.md)** - Agent coordination patterns
- **[Platform Documentation](../../CLAUDE.md)** - Main platform docs

---

**Part of the [Prismatic Platform](../../README.md)** - Enterprise-grade unified intelligence operations platform.

---
---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Supplementary Trees

- [`bench/`](./bench/README.md)

## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticPerimeterCore`
- `PrismaticPerimeterCore.Application`
- `PrismaticPerimeterCore.AuditTrail`
- `PrismaticPerimeterCore.CoreServicesSupervisor`
- `PrismaticPerimeterCore.EvidenceManager`
- `PrismaticPerimeterCore.Telemetry`
- `PrismaticPerimeterCore.TrustBoundary`
- `PrismaticPerimeterCore.WorkspaceManager`
<!-- /RDME:MODULE-INDEX -->
