# CLAUDE.md - Prismatic Hawkeye

**Version**: 0.1.0
**Status**: Production
**Domain**: Intelligence
**App Type**: Application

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

`prismatic_hawkeye` is the domain application for Hawkeye Visitor Intelligence, containing core business logic and domain models for B2B visitor tracking and analytics.

### Purpose

- Visitor tracking and analytics
- Session management
- Billing and subscription management
- Feature extraction and scoring
- Privacy-compliant visitor intelligence

### Scope

- Core domain models (Visitors, Sessions, Companies, Events)
- Business logic for intelligence scoring
- Subscription and billing domain
- GDPR-compliant data handling

### Non-Goals

- Web interface (see `prismatic_hawkeye_web`)
- Raw data storage (see `prismatic_storage`)
- Low-level visitor processing (see `prismatic_visitor_intelligence`)

---

## Architecture

### Directory Structure

```
apps/prismatic_hawkeye/
├── lib/
│   ├── prismatic_hawkeye.ex          # Main module
│   └── prismatic_hawkeye/
│       ├── application.ex            # OTP Application
│       ├── accounts/                 # Account domain
│       ├── analytics/                # Analytics domain
│       ├── billing/                  # Billing domain
│       ├── visitors/                 # Visitor domain
│       └── sessions/                 # Session domain
├── priv/
│   └── repo/                         # Migrations
├── test/
└── mix.exs
```

### Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticHawkeye` | Main API |
| `PrismaticHawkeye.Visitors` | Visitor context |
| `PrismaticHawkeye.Sessions` | Session context |
| `PrismaticHawkeye.Analytics` | Analytics context |
| `PrismaticHawkeye.Billing` | Billing context |

---

## Dependencies

### Internal Dependencies

```elixir
{:prismatic, in_umbrella: true}
```

### External Dependencies

```elixir
{:ecto_sql, "~> 3.13"}
{:postgrex, ">= 0.0.0"}
{:jason, "~> 1.2"}
{:bcrypt_elixir, "~> 3.0"}
```

---

## Configuration

```elixir
config :prismatic_hawkeye,
  ecto_repos: [PrismaticHawkeye.Repo]

config :prismatic_hawkeye, PrismaticHawkeye.Repo,
  database: "prismatic_hawkeye_dev",
  username: "postgres",
  password: "postgres",
  hostname: "localhost"
```

---

## Testing

```bash
# Run all tests
cd apps/prismatic_hawkeye && mix test

# Run with coverage
mix test --cover

# Setup database for tests
mix ecto.setup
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
- **[Hawkeye Web](../prismatic_hawkeye_web/CLAUDE.md)** - Web interface
- **[Visitor Intelligence](../prismatic_visitor_intelligence/CLAUDE.md)** - Processing engine
- **[Platform CLAUDE.md](../../CLAUDE.md)** - Platform documentation

---

**Template Version**: 2.0.0
**Doctrine**: [No Mercy No Doubts](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
