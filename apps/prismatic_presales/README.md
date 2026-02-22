# Prismatic Presales
## Abstract

[PROMPT: Describe this application.]



> Presales intelligence capabilities including competitive analysis, opportunity scoring, and deal qualification.

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-beta-yellow.svg)]()
[![Domain](https://img.shields.io/badge/Domain-intelligence-blue.svg)]()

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
| [prismatic](../prismatic/) | Dependency | Main application |
| [prismatic_storage](../prismatic_storage/) | Dependency | Storage abstraction |
| [prismatic_agents](../prismatic_agents/) | Dependency | Agent runtime |
| [prismatic_osint_business_financial](../prismatic_osint_business_financial/) | Sibling | Business OSINT |

---

## Overview

`prismatic_presales` provides presales intelligence capabilities for sales teams.

### Key Features

- **Competitive Analysis** - Track and analyze competitors
- **Opportunity Scoring** - Qualify and rank deals
- **Company Intelligence** - Gather prospect information
- **Deal Management** - Track presales activities
- **Proposal Generation** - Automated proposal support

---

## Quick Start

### Research a Company

```elixir
{:ok, company} = PrismaticPresales.research_company("Acme Corp")
# => %{name: "Acme Corp", size: :enterprise, revenue: 50_000_000, ...}
```elixir

### Score an Opportunity

```elixir
{:ok, score} = PrismaticPresales.score_opportunity(%{
  company: "Acme Corp",
  deal_size: 100_000,
  timeline: "Q1 2025"
})
# => %{score: 85, qualification: :hot, probability: 0.7}
```text

### Competitive Analysis

```elixir
{:ok, analysis} = PrismaticPresales.analyze_competitors("Acme Corp")
# => %{competitors: [...], positioning: [...], threats: [...]}
```text

### Generate Proposal

```elixir
{:ok, proposal} = PrismaticPresales.generate_proposal(deal_id)
# => %{path: "/proposals/acme-corp-2025.pdf"}
```text

---

## Scoring Factors

| Factor | Weight | Description |
|--------|--------|-------------|
| Company Size | 20% | Revenue and employee count |
| Technology Fit | 30% | Stack compatibility |
| Budget | 25% | Available budget indicators |
| Timeline | 25% | Decision timeline |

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
cd apps/prismatic_presales
mix test
```text

---

## Configuration

```elixir
config :prismatic_presales,
  scoring_weights: %{
    company_size: 0.2,
    technology_fit: 0.3,
    budget: 0.25,
    timeline: 0.25
  }
```

---

## Dependencies

- `prismatic` - Main application
- `prismatic_storage` - Storage abstraction
- `prismatic_agents` - Agent runtime
- `jason` / `yaml_elixir` - Serialization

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
