# PrismaticNexus

Unified Entity Resolution engine for the Prismatic Platform. Provides a canonical entity model with full provenance tracking, cross-source deduplication, and entity relationship mapping.

## Usage

```elixir
{:ok, entity} = PrismaticNexus.resolve(source_records)
```

## Testing

```bash
mix test --app prismatic_nexus
```
