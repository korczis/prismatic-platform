# schema/storage/ - Storage Domain Schemas

Ecto schemas for storage adapter configuration.

## Modules

| Module | Purpose |
|--------|---------|
| `adapter.ex` | Storage adapter configuration schema -- backend type, connection params, pool settings |

## Adapter Schema

Configures storage backend instances:

- `name` -- Adapter identifier
- `backend` -- Implementation type (`:ets`, `:ecto`, `:meilisearch`, `:kuzu`)
- `config` -- Backend-specific configuration (connection string, pool size, etc.)
- `status` -- Current adapter state (`:active`, `:degraded`, `:offline`)
- `health_check_interval` -- Monitoring frequency

## Supported Backends

| Backend | Module | Use Case |
|---------|--------|----------|
| ETS | `PrismaticStorageEts` | Fast in-memory, development |
| Ecto | `PrismaticStorageEcto` | PostgreSQL persistence |
| Meilisearch | `PrismaticStorageMeilisearch` | Full-text search |
| KuzuDB | `PrismaticStorageKuzu` | Graph database queries |
