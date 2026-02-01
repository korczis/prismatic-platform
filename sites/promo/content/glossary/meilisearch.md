+++
title = "Meilisearch"
weight = 47
[extra]
description = "Full-text search engine with typo tolerance and instant results"
category = "storage"
related_terms = ["adapter-pattern", "ets", "kuzudb"]
+++

## Definition

Meilisearch is an open-source, full-text search engine designed for instant, typo-tolerant search experiences. It provides sub-50ms search responses, automatic language detection, faceted search, and customizable ranking rules. Meilisearch indexes documents and returns ranked results based on relevance scoring.

## Context

Within the Prismatic Platform, Meilisearch is integrated through the `prismatic_storage_meilisearch` adapter. It powers full-text search across agent documentation (11,308 docs), OSINT intelligence products, asset inventories in Prismatic Perimeter, and platform-wide content discovery. Meilisearch's typo tolerance is particularly valuable for OSINT entity matching where name variations and transliterations are common. It complements PostgreSQL for structured queries and KuzuDB for relationship queries.

## See Also

- [Adapter Pattern](/glossary/adapter-pattern/) - Unified storage interface including Meilisearch
- [KuzuDB](/glossary/kuzudb/) - Complementary graph query capability
- [ETS](/glossary/ets/) - Complementary in-memory caching
- [OSINT](/glossary/osint/) - Domain benefiting from typo-tolerant search
