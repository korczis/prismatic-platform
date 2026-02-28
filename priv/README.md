# priv/ - Private Resources Directory

**Platform**: Prismatic Platform
**Purpose**: Non-code resources required at runtime
**Last Updated**: 2026-01-02

---

## Overview

The `priv/` directory contains private resources that are not Elixir source code but are required at runtime. This includes database migrations, static assets, templates, documentation, and other compiled resources.

---

## Directory Structure

```
priv/
├── docs/           # Generated documentation
├── kuzudb/         # KuzuDB graph database files
├── lean4/          # Lean4 formal verification resources
├── messages/       # Message templates and translations
├── ops/            # Operations resources
├── plts/           # Dialyzer PLT cache files
├── repo/           # Database migrations
├── source_templates/ # Source code generation templates
├── event_store.log # Event store persistence
└── mcp_state_store.dets # MCP state persistence
```

---

## Subdirectories

### `repo/`

Database migrations for Ecto repositories.

```
priv/repo/
└── migrations/
    ├── 20240101000000_create_users.exs
    ├── 20240201000000_create_tenants.exs
    └── ...
```

**Usage**:
```bash
mix ecto.migrate        # Run pending migrations
mix ecto.rollback       # Rollback last migration
mix ecto.gen.migration  # Generate new migration
```

### `plts/`

Dialyzer Persistent Lookup Tables (PLT) cache.

| File | Purpose |
|------|---------|
| `dialyzer.plt` | Main Dialyzer PLT file |
| `*.plt` | Additional PLT caches |

**Note**: PLT files are regenerated automatically and should not be manually modified.

### `kuzudb/`

KuzuDB graph database storage files.

| Contents | Purpose |
|----------|---------|
| `catalog.kz` | Database catalog |
| `*.kz` | Graph data files |

### `lean4/`

Lean4 formal verification resources for NABLA epistemic engine.

| Contents | Purpose |
|----------|---------|
| `*.lean` | Lean4 proof files |
| `*.olean` | Compiled Lean objects |

### `docs/`

Generated documentation assets.

### `messages/`

Internationalization and message templates.

### `ops/`

Operations and monitoring resources.

### `source_templates/`

Templates for code generation tools.

---

## Runtime Files

### `event_store.log`

Event sourcing persistence log for the event store system.

### `mcp_state_store.dets`

DETS-based persistence for MCP (Model Context Protocol) state.

---

## Best Practices

1. **Never modify PLT files manually** - They are auto-generated
2. **Use migrations for schema changes** - Never modify database directly
3. **Version control migrations** - Always commit migration files
4. **Keep templates up to date** - Update templates when patterns change
5. **Clean up unused migrations** - Archive old migrations periodically

---

## Build Integration

The `priv/` directory is included in releases:

```elixir
# In mix.exs
def project do
  [
    ...
    releases: [
      prismatic: [
        include_executables_for: [:unix],
        applications: [runtime_tools: :permanent]
      ]
    ]
  ]
end
```

---

## App-Specific Priv Directories

Each umbrella app has its own `priv/` directory:

```
apps/
├── prismatic/priv/
├── prismatic_web/priv/
│   └── static/           # Web assets
├── prismatic_storage_ecto/priv/
│   └── repo/migrations/  # App-specific migrations
└── ...
```

---

## Related Documentation

- [CLAUDE.md](../CLAUDE.md) - Main project documentation
- [Ecto Migrations](https://hexdocs.pm/ecto_sql/Ecto.Migrator.html) - Migration docs
- [Dialyzer](https://hexdocs.pm/dialyxir/readme.html) - Dialyzer usage

---

*Private resources are the backbone of runtime operations.*

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
