# CLAUDE.md - Prismatic Storage Ecto Adapter

## Overview

`prismatic_storage_ecto` is a PostgreSQL-backed persistent storage adapter for Prismatic Storage, built on Ecto ORM. It provides ACID-compliant database storage with advanced querying, relationships, and transaction support.

## Purpose

- **ACID Transactions** - Full database consistency guarantees
- **Complex Queries** - SQL-based querying with Ecto query DSL
- **Relationships** - Support for associations and foreign keys
- **Schema Migrations** - Version-controlled database evolution
- **Connection Pooling** - Efficient connection management
- **Type Safety** - Ecto changesets and schema validation

## Implemented Traits

| Trait | Functions |
|-------|-----------|
| **Storable** | `get/3`, `put/3`, `delete/3` |
| **Identifiable** | `validate_key/1`, `normalize_key/1`, `generate_key/0` |
| **Queryable** | `query/2`, `count/2` |
| **Streamable** | `stream/2`, `stream_into/3` |
| **Transactional** | `transaction/3` |

## Usage

```elixir
# Create adapter
adapter = PrismaticStorageEcto.new(repo: MyApp.Repo)

# Basic operations
:ok = PrismaticStorageEcto.put(adapter, "user:123", %{name: "John"})
{:ok, user} = PrismaticStorageEcto.get(adapter, "user:123")
:ok = PrismaticStorageEcto.delete(adapter, "user:123")

# Queries
{:ok, all} = PrismaticStorageEcto.query(adapter, :all, limit: 100)

# Transactions
{:ok, result} = PrismaticStorageEcto.transaction(adapter, fn ->
  PrismaticStorageEcto.put(adapter, "key1", %{data: "value1"})
  PrismaticStorageEcto.put(adapter, "key2", %{data: "value2"})
  {:ok, "completed"}
end)

# Streaming
PrismaticStorageEcto.stream(adapter)
|> Enum.each(fn {key, value} -> process(key, value) end)
```

## Dependencies

- `prismatic_storage_core` - Core traits and protocols
- `ecto_sql` - Ecto SQL integration
- `postgrex` - PostgreSQL driver
- `jason` - JSON encoding

## Configuration

```elixir
config :prismatic_storage_ecto, PrismaticStorageEcto,
  repo: MyApp.Repo,
  table_name: "prismatic_storage",
  pool_size: 10,
  timeout: 15_000
```

## Testing

```bash
cd apps/prismatic_storage_ecto
mix test
```

## Performance

- **Read/Write**: ~5-50ms (depends on network/DB load)
- **Concurrent ops**: Scales with connection pool
- **Bulk inserts**: ~10,000-50,000 rows/second

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
