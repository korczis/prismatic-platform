# CLAUDE.md - PrismaticPowerGraph

## Overview

Versioned entity storage and graph analysis system for Czech and EU public power networks. Provides complete version history for all entities, atomic file operations with tmp+rename pattern, and bidirectional KuzuDB graph synchronization for relationship analysis.

**Status**: Active
**Architecture**: Elixir/OTP (GenServer coordinator + DynamicSupervisor + KuzuDB sync)

## Key Modules

- `PrismaticPowerGraph` - Main facade: entity CRUD, batch ops, sync, statistics
- `PrismaticPowerGraph.Entity` - Entity type definitions (Czech companies, persons, EU institutions)
- `PrismaticPowerGraph.VersionedStore` - Version-controlled entity storage with disk persistence
- `PrismaticPowerGraph.VersionedStore.Coordinator` - GenServer coordinating entity store processes
- `PrismaticPowerGraph.KuzuSync` - Bidirectional synchronization with KuzuDB graph database
- `PrismaticPowerGraph.Relationship` - Relationship types (ownership, board membership, etc.)

## Entity Types

- Czech companies (by ICO), Czech persons, EU institutions
- Full version history with diff comparison
- Batch get/put operations for bulk processing

## Usage

```elixir
{:ok, {version, entity}} = PrismaticPowerGraph.create_czech_company("12345678", %{nazev: "ACME s.r.o."})
{:ok, entity} = PrismaticPowerGraph.get_entity(entity_id)
{:ok, stats} = PrismaticPowerGraph.get_statistics()
{:ok, _} = PrismaticPowerGraph.full_sync_to_kuzu()
```

## Dependencies

- `prismatic_storage_core` - Storage traits and protocols
- `prismatic_storage_kuzudb` - KuzuDB adapter for graph operations

## Testing

```bash
mix test --app prismatic_power_graph
```

## Related

- [Main Project](../../CLAUDE.md)
- [Prismatic Storage KuzuDB](../prismatic_storage_kuzudb/CLAUDE.md)
- [Prismatic Storage Core](../prismatic_storage_core/CLAUDE.md)
