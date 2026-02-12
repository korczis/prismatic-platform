+++
title = "ETS"
weight = 39
[extra]
description = "Erlang Term Storage for high-performance in-memory key-value data"
category = "elixir"
abbreviation = "ETS"
related_terms = ["genserver", "otp", "adapter-pattern", "connection-pooling", "redis", "blackboard", "duckdb", "kuzudb", "meilisearch"]
+++

## Definition

Erlang Term Storage (ETS) is a built-in in-memory storage system in the BEAM VM that provides constant-time key-value operations for Erlang terms. ETS tables support concurrent read access, configurable write concurrency, and multiple table types (set, ordered_set, bag, duplicate_bag). Tables are owned by processes and destroyed when the owning process terminates, making process lifecycle management essential.

## Context in Prismatic

Within the Prismatic Platform, ETS serves as the primary caching and fast-lookup layer. The Prismatic API uses ETS to cache discovered endpoint registries at boot time. StackConversation uses ETS-backed frame storage with disk persistence. The AIAD agent registry is ETS-cached for O(1) lookup. The platform's storage adapter pattern includes a dedicated ETS adapter (`prismatic_storage_ets`) alongside Ecto, Meilisearch, KuzuDB, and DuckDB adapters.

## Key Characteristics

- **Constant-Time Access**: O(1) read and write operations for key-value lookups regardless of table size
- **Concurrent Reads**: Multiple processes can read simultaneously without contention or locking overhead
- **Process Ownership**: Tables are bound to owning processes with automatic cleanup on process termination
- **Multiple Table Types**: Supports set, ordered_set, bag, and duplicate_bag for different access patterns

## Related Terms

- [GenServer](@/glossary/genserver.md) - Processes that own and manage ETS tables
- [Adapter Pattern](@/glossary/adapter-pattern.md) - Storage abstraction including the ETS adapter
- [OTP](@/glossary/otp.md) - Framework providing ETS as a built-in capability
- [Meilisearch](@/glossary/meilisearch.md) - Full-text search engine complementing ETS caching
- [Elixir](@/glossary/elixir.md) - The language providing ETS access through native APIs

## See Also

- [Technologies](@/technologies/_index.md) - Technology stack details
- [Architecture](@/architecture/_index.md) - Platform architecture overview
