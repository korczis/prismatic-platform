# Prismatic Audit

> Native Ecto change tracking and versioning system providing comprehensive audit trail capabilities.

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-compliance-blue.svg)]()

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
| [prismatic_core](../prismatic_core/) | Dependency | Core platform utilities |
| [prismatic_compliance](../prismatic_compliance/) | Sibling | Compliance framework |
| [prismatic_storage_ecto](../prismatic_storage_ecto/) | Sibling | Database storage |

---

## Overview

`prismatic_audit` provides comprehensive audit trail capabilities by intercepting Ecto operations and creating immutable version records. It tracks all changes to monitored entities with full attribution and metadata.

**Absorption Origin**: Core patterns absorbed from paper_trail following the ABSORB > ADAPT > WRAP doctrine.

### Key Features

- **Changeset Interception** - Transparent wrapping of Ecto CRUD operations
- **Atomic Version Tracking** - Automatic version creation in database transactions
- **Change Capture** - Detailed diff tracking of all attribute changes
- **Originator Tracking** - Links changes to users, systems, or API clients
- **Version History Queries** - Rich querying by model, time, originator, or event type
- **Data Restoration** - Point-in-time restore functionality

---

## Quick Start

### Insert with Audit

```elixir
{:ok, %{model: user, version: v}} =
  PrismaticAudit.insert(changeset, originator: current_user)
```

### Update with Audit

```elixir
{:ok, %{model: user, version: v}} =
  PrismaticAudit.update(changeset,
    originator: admin_user,
    origin: "admin_panel",
    meta: %{ip: "192.168.1.1"}
  )
```

### Delete with Audit

```elixir
{:ok, %{model: user, version: v}} =
  PrismaticAudit.delete(user, originator: admin_user)
```

### Query History

```elixir
# Get all versions for a record
versions = PrismaticAudit.get_versions(user)

# Get versions with filters
versions = PrismaticAudit.get_versions(user,
  event: :update,
  originator_id: admin_id,
  after: ~U[2025-01-01 00:00:00Z]
)
```

### Restore Previous Version

```elixir
{:ok, restored} = PrismaticAudit.restore(user, version_id, originator: admin)
```

### Compare Versions

```elixir
diff = PrismaticAudit.diff(version1, version2)
# => %{name: {old: "John", new: "Jane"}, email: {old: "john@...", new: "jane@..."}}
```

---

## Data Model

The `audit_versions` table stores:

| Column | Type | Description |
|--------|------|-------------|
| `event` | string | insert, update, delete, restore |
| `item_type` | string | Schema module name |
| `item_id` | integer | Record primary key |
| `item_changes` | jsonb | Changed attributes |
| `originator_id` | integer | User/system that made the change |
| `origin` | string | Change source (api, admin_panel, migration) |
| `meta` | jsonb | Custom metadata (IP, reason, request_id) |
| `inserted_at` | datetime | When the version was created |

---

## Testing

```bash
cd apps/prismatic_audit
mix test
```

---

## Configuration

```elixir
config :prismatic_audit,
  repo: Prismatic.Repo
```

---

## Dependencies

- `prismatic_core` - Core types and utilities
- `ecto_sql` - Database abstraction
- `postgrex` - PostgreSQL driver
- `jason` - JSON encoding

---

## Links

- **[Development Guide](./CLAUDE.md)** - Architecture and development details
- **[Agent Deployment](./AGENTS.md)** - Agent coordination patterns
- **[Platform Documentation](../../CLAUDE.md)** - Main platform docs

---

**Part of the [Prismatic Platform](../../README.md)** - Enterprise-grade unified intelligence operations platform.
