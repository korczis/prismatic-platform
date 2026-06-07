# Aplikace prismatic_storage_core — Základní vrstva úložiště (Prismatic Storage Core - Foundation Layer)

## 🇨🇿 Manažerské shrnutí

`prismatic_storage_core` je **kořenová abstrakce úložiště** Prismatic Platformy — definuje jednotný systém vlastností (traits), protokolů a behaviour, který umožňuje vyměnit konkrétní backend (PostgreSQL, ETS, Meilisearch, KuzuDB, DuckDB) bez dopadu na zbytek systému. Inspirováno trait systémem jazyka Rust: každá vlastnost (`Storable`, `Identifiable`, `Queryable`, `Streamable`, `Transactional`, `Observable`) deklaruje úzký kontrakt, který adaptér musí splnit. Adapter, který slíbí `Streamable`, ale nedodá streamovací funkce, **selže už při kompilaci** — ne až za běhu v produkci.

Tento přístup řeší klasický problém heterogenních úložných technologií ("nejnižší společný jmenovatel" vs. dynamická dispatch s režií). Místo toho **nulová běhová režie** — všechna kontrola typů a kontraktu se odehrává v době kompilace přes makro systém Elixiru. Výsledkem je polymorfní úložná vrstva, kde Postgres může držet auditní záznamy s ACID transakcemi, ETS poskytuje sub-mikrosekundový cache pro horká data, Meilisearch obsluhuje fulltext a KuzuDB ukládá grafové vztahy — to vše za jediným, kompilačně ověřeným rozhraním.

Pro provozovatele to znamená: jednu testovací sadu na všechny backendy (contract testing), jednotnou observabilitu (`Observable` trait emituje telemetrii bez ohledu na backend) a možnost optimalizovat každou doménu na míru bez fragmentace API. `prismatic_storage_core` záměrně nemá žádné externí závislosti — je to čisté "jádro" abstrakce, na které se napojují všechny ostatní úložné aplikace v ekosystému (`prismatic_storage_postgres`, `prismatic_storage_ets`, `prismatic_storage_meilisearch`, `prismatic_storage_kuzu` aj.).

---

## Original English content

# Prismatic Storage Core - Foundation Layer

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

## Abstract

Prismatic Storage Core is the foundational component of the Prismatic Storage ecosystem. It defines a formal system of traits, protocols, and behaviors that implement a Rust-inspired abstraction layer for persistence in Elixir. By establishing a rigorous interface contract, it enables compile-time verification of storage adapter implementations, ensuring architectural consistency and type safety across diverse backends such as PostgreSQL, ETS, Meilisearch, and KuzuDB. This layer provides the essential infrastructure for unified data management, transactional integrity, and event-driven observation within the Prismatic Platform.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Providing a unified interface for wildly different storage technologies (SQL, NoSQL, In-memory, Graph) is a classic challenge in system design. Traditional approaches often suffer from "lowest common denominator" syndrome or rely on runtime dynamic dispatch that incurs performance overhead. Prismatic Storage Core addresses this using established computer science paradigms:

- **Trait-Based Abstraction:** Inspired by Rust's trait system, this module uses Elixir behaviors to define granular capabilities (traits) that an adapter can implement. This allows for both common operations and specialized features (like streaming or transactions) to be expressed formally.
- **Formal Verification at Compile Time:** By leveraging Elixir's macro system, the library can verify that an adapter correctly implements all required callbacks for its declared traits before the code ever runs.
- **Algebraic Data Types for Commands:** Storage operations are modeled as clean data structures, enabling consistent transformations and easier reasoning about data flow.

---

## 2. Architecture & Design

### 2.1 System Composition

Storage Core acts as the "kernel" of the storage subsystem, defining the rules that all adapters must follow.

```mermaid
graph TD
    subgraph "Storage Core"
        A[Trait Registry] --> B[Protocol Engine]
        B --> C[Contract Verifier]
    end
    subgraph "Adapters"
        D[PostgreSQL Adapter] -. implements .-> C
        E[ETS Adapter] -. implements .-> C
        F[KuzuDB Adapter] -. implements .-> C
    end
    subgraph "Applications"
        G[Prismatic Core] --> F
        H[Prismatic agents] --> E
    end
```elixir

### 2.2 Core Traits

- **Storable**: Basic CRUD operations for all adapters.
- **Identifiable**: Key management and validation logic.
- **Queryable**: Advanced filtering and counting capabilities.
- **Streamable**: High-throughput streaming operations.
- **Transactional**: ACID compliance for multi-step operations.
- **Observable**: Real-time event monitoring for data changes.

---

## 3. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

---

## 4. Implementation & Usage

### 4.1 Installation

```elixir
def deps do
  [
    {:prismatic_storage_core, "~> 0.1.0"}
  ]
end
```text

### 4.2 Basic Adapter Implementation

```elixir
defmodule MySimpleAdapter do
  use PrismaticStorageCore.Adapter,
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Identifiable
    ]

  # Implementation includes required trait functions
end
```elixir

### 4.3 Configuration

```elixir
config :prismatic_storage_core,
  verify_contracts_at_compile: true,
  enable_telemetry: true
```text

---

## 5. Testing & Verification

### 5.1 Contract Testing

Adapters are automatically verified against their declared traits:

```elixir
defmodule MyAdapterTest do
  use ExUnit.Case
  use PrismaticStorageCore.ContractTest,
    adapter_module: MyAdapter,
    traits: [Storable, Identifiable]
end
```

### 5.2 Property-Based Testing

We use `PropCheck` to ensure storage consistency across all internal state changes and edge cases.

---

## 6. References

- [Rust Traits Documentation](https://doc.rust-lang.org/book/ch10-02-traits.html)
- [Elixir Protocols & Behaviors](https://elixir-lang.org/getting-started/protocols.html)
- **[Back to Apps Overview](../README.md)**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Supplementary Trees

- [`bench/`](./bench/README.md)

## Related Applications

### Used By

Apps that depend on this one:

- [`ai_compliance_audit`](../ai_compliance_audit/README.md)
- [`prismatic`](../prismatic/README.md)
- [`prismatic_academy`](../prismatic_academy/README.md)
- [`prismatic_blackboard`](../prismatic_blackboard/README.md)
- [`prismatic_czech_autocrawler`](../prismatic_czech_autocrawler/README.md)
- [`prismatic_czech_courts`](../prismatic_czech_courts/README.md)
- [`prismatic_detection_engine`](../prismatic_detection_engine/README.md)
- [`prismatic_intelligence_fusion`](../prismatic_intelligence_fusion/README.md)
- [`prismatic_logic_prolog`](../prismatic_logic_prolog/README.md)
- [`prismatic_manipulation`](../prismatic_manipulation/README.md)
- [`prismatic_nabla`](../prismatic_nabla/README.md)
- [`prismatic_perimeter`](../prismatic_perimeter/README.md)
- [`prismatic_perimeter_web`](../prismatic_perimeter_web/README.md)
- [`prismatic_power_graph`](../prismatic_power_graph/README.md)
- [`prismatic_storage`](../prismatic_storage/README.md)
- [`prismatic_storage_duckdb`](../prismatic_storage_duckdb/README.md)
- [`prismatic_storage_ecto`](../prismatic_storage_ecto/README.md)
- [`prismatic_storage_ets`](../prismatic_storage_ets/README.md)
- [`prismatic_storage_kuzudb`](../prismatic_storage_kuzudb/README.md)
- [`prismatic_storage_meilisearch`](../prismatic_storage_meilisearch/README.md)
- [`prismatic_storage_redis`](../prismatic_storage_redis/README.md)
- [`prismatic_tracking`](../prismatic_tracking/README.md)
- [`prismatic_transcendence`](../prismatic_transcendence/README.md)

### Sibling Apps — Storage Adapters

- `prismatic_storage_core` _(this app)_
- [`prismatic_storage`](../prismatic_storage/README.md)
- [`prismatic_storage_duckdb`](../prismatic_storage_duckdb/README.md)
- [`prismatic_storage_ecto`](../prismatic_storage_ecto/README.md)
- [`prismatic_storage_ets`](../prismatic_storage_ets/README.md)
- [`prismatic_storage_kuzudb`](../prismatic_storage_kuzudb/README.md)
- [`prismatic_storage_meilisearch`](../prismatic_storage_meilisearch/README.md)
- [`prismatic_storage_redis`](../prismatic_storage_redis/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticStorage.Core.DeterministicIds`
- `PrismaticStorageCore`
- `PrismaticStorageCore.Adapter`
- `PrismaticStorageCore.Adapters.OsintReports`
- `PrismaticStorageCore.Application`
- `PrismaticStorageCore.Canonical`
- `PrismaticStorageCore.Canonical.BusinessProfile`
- `PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence`
- `PrismaticStorageCore.Canonical.DomainIntelligence`
- `PrismaticStorageCore.Canonical.EmailIntelligence`
- `PrismaticStorageCore.Canonical.OsintReport`
- `PrismaticStorageCore.CanonicalMigration`
- `PrismaticStorageCore.ContractTest`
- `PrismaticStorageCore.Contracts.ArtifactContract`
- `PrismaticStorageCore.Contracts.AssertionContract`
- `PrismaticStorageCore.Health`
- `PrismaticStorageCore.Traits`
- `PrismaticStorageCore.Traits.CanonicalStorable`
- `PrismaticStorageCore.Traits.Exportable`
- `PrismaticStorageCore.Traits.Identifiable`
- `PrismaticStorageCore.Traits.Observable`
- `PrismaticStorageCore.Traits.Queryable`
- `PrismaticStorageCore.Traits.Storable`
- `PrismaticStorageCore.Traits.Streamable`
- `PrismaticStorageCore.Traits.Transactional`
<!-- /RDME:MODULE-INDEX -->
