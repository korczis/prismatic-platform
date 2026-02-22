# CLAUDE.md - Prismatic Audit

## Overview

`prismatic_audit` is a native Ecto change tracking and versioning system providing comprehensive audit trail capabilities by intercepting Ecto operations and creating immutable version records.

**Absorption Origin**: Core patterns absorbed from paper_trail following the ABSORB > ADAPT > WRAP doctrine.

## Purpose

- **Changeset Interception** - Transparent wrapping of Ecto CRUD operations
- **Atomic Version Tracking** - Automatic version creation in database transactions
- **Change Capture** - Detailed diff tracking of all attribute changes
- **Originator Tracking** - Links changes to users, systems, or API clients
- **Version History Queries** - Rich querying by model, time, originator, or event type
- **Data Restoration** - Point-in-time restore functionality

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticAudit` | Main API - `insert/2`, `update/2`, `delete/2`, `get_versions/1` |
| `PrismaticAudit.Version` | Version schema and queries |
| `PrismaticAudit.Changeset.Interceptor` | Transaction handling |

## Usage

```elixir
# Insert with audit
{:ok, %{model: user, version: v}} =
  PrismaticAudit.insert(changeset, originator: current_user)

# Update with audit and metadata
{:ok, %{model: user, version: v}} =
  PrismaticAudit.update(changeset,
    originator: admin_user,
    origin: "admin_panel",
    meta: %{ip: "203.0.113.1"}
  )

# Get version history
versions = PrismaticAudit.get_versions(user)

# Restore to previous version
{:ok, restored} = PrismaticAudit.restore(user, version_id, originator: admin)

# Compare versions
diff = PrismaticAudit.diff(version1, version2)
```

## Data Model

The `audit_versions` table stores:
- `event` - insert, update, delete, restore
- `item_type` - Schema module name
- `item_id` - Record primary key
- `item_changes` - JSONB of changed attributes
- `originator_id` - User/system that made the change
- `origin` - Change source (api, admin_panel, migration)
- `meta` - Custom metadata (IP, reason, request_id)

## Dependencies

- `prismatic_core` - Core types and utilities
- `ecto_sql` - Database abstraction
- `postgrex` - PostgreSQL driver
- `jason` - JSON encoding

## Testing

```bash
cd apps/prismatic_audit
mix test
```

## Configuration

```elixir
config :prismatic_audit,
  repo: Prismatic.Repo
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
