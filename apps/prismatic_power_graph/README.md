# Prismatický PowerGraph

## 🇨🇿 Manažerské shrnutí

`prismatic_power_graph` je vysoce výkonný, verzovaný grafový úložný engine překlenující propast mezi rychlostí transakčního in-memory zpracování a perzistentními analytickými možnostmi grafových databází. Implementuje dvouvrstvou architekturu: nízkolatenční konkurentní in-memory store (založený na ETS) pro real-time operace, a mechanismus eventuální konzistence se synchronizací do KuzuDB pro komplexní traversal a analytické dotazy. Tento hybridní přístup umožňuje platformě udržet vysokou propustnost při ingesci entit a zároveň podporovat hluboké link analysis a rekonstrukci historického stavu.

Konkrétně řeší problém českých a EU veřejných napájecích sítí (power networks): poskytuje verzované úložiště entit s kompletní historií, atomické souborové operace pomocí tmp+rename pattern a obousměrnou synchronizaci s KuzuDB pro analýzu vztahů. Entitní typy zahrnují české firmy (podle IČO), české fyzické osoby a EU instituce; vztahy pokrývají vlastnictví, členství v představenstvu a další korporátní vazby.

Klíčové moduly: `VersionedStore` (centrální GenServer pro versionování a konkurentní přístup), `VersionedStore.Coordinator` (koordinace entitních procesů), `KuzuSync` (mapování objektově orientovaných struktur Elixiru na property-graph model KuzuDB) a `AtomicWriter` (zaručení integrity dat přes temporary files a atomický rename). Algoritmicky využívá MVCC vzor s nemožnými verzovými ukazateli a delta synchronizaci pro minimalizaci write amplification. Závisí na `prismatic_storage_core` a `prismatic_storage_kuzudb`.

## Original English content

# Prismatic PowerGraph

## Abstract

Prismatic PowerGraph is a high-performance, versioned graph storage engine designed to bridge the gap between in-memory transactional speed and persistent graph analytical capabilities. It implements a dual-layer architecture: a low-latency, concurrent in-memory store (ETS-based) for real-time operations, and an eventual consistency synchronization mechanism with KuzuDB for complex graph traversal and analytical queries. This hybrid approach enables the Prismatic Platform to maintain high throughput for entity ingestion while supporting deep link analysis and historical state reconstruction.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Modern intelligence platforms require two distinct data access patterns that often conflict:

1. **High-velocity ingestion**: Real-time entities and relationships must be written with minimal latency and high concurrency (ACID-like properties).
2. **Complex Graph Traversal**: Deep queries (e.g., "Find all indirect paths between Entity A and Entity B") require a specialized graph database structure (OLAP-like properties).

Traditional databases often trade one for the other. PowerGraph solves this by decoupling the **Operational Store** from the **Analytical Store** using an eventually consistent synchronization model.

### 1.2 Algorithmic Approach

- **Versioned State Storage**: Implements a Multi-Version Concurrency Control (MVCC) pattern using atomic file swaps and immutable version pointers.
- **Delta Synchronization**: Tracks changes (deltas) in the operational store and batches them for efficient bulk-loading into KuzuDB, minimizing write amplification.

---

## 2. Architecture & Design

### 2.1 System Composition

```mermaid
graph TD
    Client[Client Application] -->|Read/Write| VS[Versioned Store]
    VS -->|Atomic Write| FS[One-File Store]
    VS -->|Delta Event| KS[Kuzu Sync]
    KS -->|Cypher Query| Kuzu[KuzuDB]
    
    subgraph "Operational Layer"
    VS
    FS
    end
    
    subgraph "Analytical Layer"
    KS
    Kuzu
    end
```elixir

### 2.2 Supervision Tree

The `PrismaticPowerGraph.Application` starts a supervision tree managing:

- `VersionedStore`: The central GenServer managing state versions and concurrent access.
- `KuzuSync`: A worker process subscribing to changes and managing KuzuDB connection.
- `AtomicWriter`: A helper for safe file I/O operations.

### 2.3 Data Flow

1. **Ingestion**: Client submits an Entity or Relationship.
2. **Operational Commit**: `VersionedStore` writes to the active file segment and updates the in-memory index.
3. **Broadcasting**: A notification is sent via `Phoenix.PubSub`.
4. **Synchronization**: `KuzuSync` receives the update and queues a Cypher query execution against KuzuDB.

---

## 3. Implementation Details

### 3.1 Key Modules

- `PrismaticPowerGraph.VersionedStore`: The core engine handling data persistence, versioning, and file rotation. It acts as the single source of truth for the latest state.
- `PrismaticPowerGraph.KuzuSync`: Handles the impedance mismatch between the object-oriented Elixir internal representation and the property graph model of KuzuDB. Responsible for schema mapping and query execution.
- `PrismaticPowerGraph.AtomicWriter`: Ensures data integrity during file writes using temporary files and atomic renames (`mv`).

### 3.2 State Management

PowerGraph utilizes a custom file layout (`FileLayout`) for the operational store, optimized for append-only operations and fast sequential reads. This file-based backing allows for instant crash recovery without full database overhead.

---

## 4. API Specification

### 4.1 Public Interface

```elixir
@spec put_entity(entity :: Entity.t()) :: {:ok, Entity.t()} | {:error, term()}
@spec put_relationship(rel :: Relationship.t()) :: {:ok, Relationship.t()} | {:error, term()}
@spec get_entity(id :: String.t()) :: {:ok, Entity.t()} | {:error, :not_found}
```text

### 4.2 Query Interface (KuzuDB)

Direct Cypher queries can be executed via the sync layer for analytical needs:

```elixir
@spec query(cypher :: String.t()) :: {:ok, ResultSet.t()} | {:error, term()}
```text

---

## 5. Usage & Integration

### 5.1 Installation

Add to your umbrella `mix.exs`:

```elixir
{:prismatic_power_graph, in_umbrella: true}
```text

### 5.2 Configuration

Configure the storage paths and KuzuDB connection:

```elixir
config :prismatic_power_graph,
  root_dir: "data/power_graph",
  kuzu_db_path: "data/kuzu"
```text

### 5.3 Examples

**Storing an Entity:**

```elixir
entity = %PrismaticPowerGraph.Entity{id: "user_123", type: "person", properties: %{name: "Alice"}}
PrismaticPowerGraph.put_entity(entity)
```text

**Creating a Relationship:**

```elixir
rel = %PrismaticPowerGraph.Relationship{
  from: "user_123",
  to: "doc_456",
  type: "CREATED",
  properties: %{timestamp: 1234567890}
}
PrismaticPowerGraph.put_relationship(rel)
```

---
---
---
---
---

**[Back to Apps Overview](../README.md)**

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_osint_core`](../prismatic_osint_core/README.md)
- [`prismatic_storage_core`](../prismatic_storage_core/README.md)
- [`prismatic_storage_kuzudb`](../prismatic_storage_kuzudb/README.md)

### Used By

Apps that depend on this one:

- [`prismatic`](../prismatic/README.md)
- [`prismatic_dd`](../prismatic_dd/README.md)
- [`prismatic_web`](../prismatic_web/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticPowerGraph`
- `PrismaticPowerGraph.Application`
- `PrismaticPowerGraph.AtomicWriter`
- `PrismaticPowerGraph.DdCrossReference`
- `PrismaticPowerGraph.Entity`
- `PrismaticPowerGraph.FileLayout`
- `PrismaticPowerGraph.GraphAnalytics`
- `PrismaticPowerGraph.KuzuSync`
- `PrismaticPowerGraph.OsintEntityMapper`
- `PrismaticPowerGraph.OsintIngestion`
- `PrismaticPowerGraph.Relationship`
- `PrismaticPowerGraph.VersionedStore`
- `PrismaticPowerGraph.VersionedStore.Coordinator`
<!-- /RDME:MODULE-INDEX -->
