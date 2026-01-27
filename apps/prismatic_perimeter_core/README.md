# Prismatic Perimeter Core

> Core components for External Attack Surface Management (EASM) including workspaces, evidence chains, and audit infrastructure.

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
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
```

### Record Evidence

```elixir
{:ok, evidence} = PrismaticPerimeterCore.Evidence.record(%{
  workspace_id: workspace.id,
  type: :vulnerability,
  source: :shodan,
  data: %{cve: "CVE-2024-1234", severity: :high}
})
```

### Calculate Risk

```elixir
{:ok, risk} = PrismaticPerimeterCore.Risk.calculate(workspace.id)
# => %{score: 0.45, level: :medium}
```

---

## Architecture

```
lib/prismatic_perimeter_core/
├── application.ex      # OTP Application
├── workspace.ex        # Workspace management
├── evidence.ex         # Evidence chains
├── audit.ex            # Audit infrastructure
├── risk.ex             # Risk calculations
└── discovery/
    └── base.ex         # Base discovery
```

---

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
