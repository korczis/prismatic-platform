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

Erlang Term Storage (ETS) is a built-in in-memory storage system in the BEAM VM that provides constant-time key-value operations for Erlang terms. ETS tables support concurrent read access, configurable write concurrency, and multiple table types (set, ordered_set, bag, duplicate_bag). Tables are owned by processes and destroyed when the owning process terminates.

## Context

Within the Prismatic Platform, ETS serves as the primary caching and fast-lookup layer. The Prismatic API uses ETS to cache discovered endpoint registries at boot time. StackConversation uses ETS-backed frame storage with disk persistence. The AIAD agent registry is ETS-cached for O(1) lookup. The platform's storage adapter pattern includes a dedicated ETS adapter (`prismatic_storage_ets`) alongside Ecto, Meilisearch, KuzuDB, and DuckDB adapters.

## See Also

- [GenServer](/glossary/genserver/) - Processes that own ETS tables
- [Adapter Pattern](/glossary/adapter-pattern/) - Storage abstraction including ETS
- [OTP](/glossary/otp/) - Framework providing ETS
- [Connection Pooling](/glossary/connection-pooling/) - Complementary performance pattern
