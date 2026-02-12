+++
title = "Meilisearch"
weight = 47
[extra]
description = "Full-text search engine with typo tolerance and instant results"
category = "storage"
related_terms = ["adapter-pattern", "ets", "kuzudb", "osint", "elixir"]
+++

## Definition

Meilisearch is an open-source, full-text search engine designed for instant, typo-tolerant search experiences. It provides sub-50ms search responses, automatic language detection, faceted search, and customizable ranking rules. Meilisearch indexes documents and returns ranked results based on relevance scoring, making it ideal for user-facing search interfaces and fuzzy entity matching.

## Context in Prismatic

Within the Prismatic Platform, Meilisearch is integrated through the `prismatic_storage_meilisearch` adapter. It powers full-text search across agent documentation (11,308 docs), OSINT intelligence products, asset inventories in Prismatic Perimeter, and platform-wide content discovery. Meilisearch's typo tolerance is particularly valuable for OSINT entity matching where name variations and transliterations are common. It complements PostgreSQL for structured queries and KuzuDB for relationship queries.

## Key Characteristics

- **Typo Tolerance**: Automatic fuzzy matching handles misspellings, transliterations, and name variations
- **Sub-50ms Responses**: Instant search results even across large document collections
- **Adapter Integration**: Accessed through the platform's unified storage adapter pattern alongside ETS, Ecto, and KuzuDB
- **Faceted Search**: Built-in support for filtering, sorting, and categorizing search results

## Related Terms

- [Adapter Pattern](@/glossary/adapter-pattern.md) - Unified storage interface including Meilisearch adapter
- [ETS](@/glossary/ets.md) - Complementary in-memory caching layer
- [OSINT](@/glossary/osint.md) - Domain benefiting from typo-tolerant entity search
- [Elixir](@/glossary/elixir.md) - Platform language with native Meilisearch client integration
- [EASM](@/glossary/easm.md) - Asset inventories searchable through Meilisearch

## See Also

- [Technologies](@/technologies/_index.md) - Technology stack details
- [Architecture](@/architecture/_index.md) - Platform architecture overview
