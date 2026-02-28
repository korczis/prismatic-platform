# CLAUDE.md - Prismatic Perimeter Core

**Version**: 0.1.0
**Status**: Production
**Domain**: OSINT
**App Type**: Library

---

## Quick Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Main platform documentation |
| **Agents** | [AGENTS.md](../../AGENTS.md) | Platform agent ecosystem |
| **Knowledge** | [KNOWLEDGE_INDEX.md](../../.claude/KNOWLEDGE_INDEX.md) | Documentation cross-reference |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview |
| [CLAUDE.md](./CLAUDE.md) | Development guide (this file) |
| [AGENTS.md](./AGENTS.md) | Agent deployment patterns |

---

## Overview

`prismatic_perimeter_core` provides foundational components for External Attack Surface Management (EASM), including workspace management, evidence chains, and audit infrastructure.

### Purpose

- **Workspace Management** - Multi-tenant workspace isolation
- **Evidence Chains** - Cryptographic evidence tracking
- **Audit Infrastructure** - Complete audit trail
- **Asset Discovery Core** - Base asset discovery capabilities
- **Risk Calculation** - Core risk scoring algorithms

---

## Architecture

### Directory Structure

```
apps/prismatic_perimeter_core/
├── lib/
│   ├── prismatic_perimeter_core.ex    # Main module
│   └── prismatic_perimeter_core/
│       ├── application.ex             # OTP Application
│       ├── workspace.ex               # Workspace management
│       ├── evidence.ex                # Evidence chains
│       ├── audit.ex                   # Audit infrastructure
│       ├── risk.ex                    # Risk calculations
│       └── discovery/
│           └── base.ex                # Base discovery
├── test/
└── mix.exs
```

### Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticPerimeterCore` | Main API |
| `PrismaticPerimeterCore.Workspace` | Workspace management |
| `PrismaticPerimeterCore.Evidence` | Evidence chains |
| `PrismaticPerimeterCore.Audit` | Audit trail |
| `PrismaticPerimeterCore.Risk` | Risk scoring |

---

## API Reference

### Workspace Management

```elixir
# Create workspace
{:ok, workspace} = PrismaticPerimeterCore.Workspace.create(%{
  name: "Client A",
  domain: "client-a.com",
  tenant_id: "tenant_123"
})

# Get workspace
{:ok, workspace} = PrismaticPerimeterCore.Workspace.get(workspace_id)

# List workspaces
workspaces = PrismaticPerimeterCore.Workspace.list(tenant_id: "tenant_123")
```

### Evidence Chains

```elixir
# Record evidence
{:ok, evidence} = PrismaticPerimeterCore.Evidence.record(%{
  workspace_id: workspace.id,
  type: :vulnerability,
  source: :shodan,
  data: %{cve: "CVE-2024-1234", severity: :high}
})

# Get evidence chain
{:ok, chain} = PrismaticPerimeterCore.Evidence.get_chain(evidence_id)

# Verify chain integrity
{:ok, :valid} = PrismaticPerimeterCore.Evidence.verify(chain)
```

### Risk Calculation

```elixir
# Calculate risk
{:ok, risk} = PrismaticPerimeterCore.Risk.calculate(workspace_id)
# => %{score: 0.45, level: :medium, factors: [...]}

# Get risk history
history = PrismaticPerimeterCore.Risk.history(workspace_id, days: 30)
```

---

## Dependencies

### Internal Dependencies

```elixir
{:prismatic_core, in_umbrella: true}
{:prismatic_storage, in_umbrella: true}
{:prismatic_3nl, in_umbrella: true}
{:prismatic_safety, in_umbrella: true}
```

### External Dependencies

```elixir
{:jason, "~> 1.4"}
{:telemetry, "~> 1.3"}
{:gen_stage, "~> 1.2"}
{:flow, "~> 1.2"}
{:broadway, "~> 1.1"}
{:uuid, "~> 1.1"}
```

---

## Configuration

```elixir
config :prismatic_perimeter_core,
  # Workspace settings
  max_workspaces_per_tenant: 100,

  # Evidence settings
  evidence_retention_days: 365,

  # Risk calculation
  risk_recalculation_interval: 3600
```

---

## Testing

```bash
# Run all tests
cd apps/prismatic_perimeter_core && mix test

# Run with coverage
mix test --cover

# Run without app start
mix test --no-start
```

---

## Quality Requirements

```bash
mix compile --warnings-as-errors --force
mix credo --strict
mix quality.gates
mix test
```

---

## Related Documentation

- **[App README](./README.md)** - User-facing documentation
- **[Perimeter](../prismatic_perimeter/CLAUDE.md)** - Main perimeter app
- **[Compliance](../prismatic_compliance/CLAUDE.md)** - Compliance framework
- **[Platform CLAUDE.md](../../CLAUDE.md)** - Platform documentation

---

**Template Version**: 2.0.0
**Doctrine**: [No Mercy No Doubts](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
